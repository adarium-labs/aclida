# CI Build-Tree Caching

`.github/workflows/ci.yml` caches each crate's Ada build tree, per string
backend, in its own `actions/cache` entry. A warm run reuses the objects and
skips their compilation; a cold run builds everything. This page is the
reference for that scheme: what an entry covers, how its key is built, what a
change invalidates, how big the entries are, and how to force a cold run.

The mechanism is `.github/actions/cache-build/action.yml` plus the switches in
`tools/ci/ci_build_switches.sh`.

## Why a restored tree is not rebuilt

`actions/checkout` gives every file the checkout time. The restored `.ali`
files record the mtime each source had when it was compiled. gprbuild's
default up-to-date rule is *"is the source newer than its object?"*, so on a
warm runner it answers yes for everything and rebuilds the tree — the cache
would be pure download cost.

gprbuild's Ada recompilation switches replace that rule:

| Switch | Documented meaning | Effect here |
|---|---|---|
| `-m` | Do not recompile Ada code whose timestamps differ but whose checksums are the same | A checkout's fresh mtimes no longer force a rebuild |
| `-m2` | Recompile Ada code even if the timestamps are the same but the checksums differ | An edited source is still recompiled — and only it |
| `-s` | Recompile when the compiler switches changed | A tree restored from the wrong profile is rebuilt, never linked as is |

Together they make the decision content-based. Every CI build passes
`-- -s -m -m2` to `alr build`; `tools/ci/ci_build_switches.sh` supplies the
list (override with `ACLIDA_CI_BUILD_SWITCHES`, empty for gprbuild's default
rule), and the Makefile's `test` target and the CI scripts source it.

Measured on a 13-unit project (gprbuild 26.0.1, GNAT 15.1.2; historical measurement, taken before the library move to GNAT 16.1.0), counting
`[Ada]` compile lines and excluding the binder's `main.ali` line:

| Scenario | Compiles |
|---|---|
| cold build | 7 |
| warm: tree restored, every source `touch`ed (a checkout), no switches | 7 — the whole tree |
| warm: same tree and touches, `-s -m -m2` | **0** |
| warm again | 0 |
| one body edited (fresh mtime) | 1 |
| one *spec* edited | 2 — the unit and its `with`er |

Why `-s` is not optional. Alire builds the crate it was invoked for in the
**development** profile (`-Og -g`) and each dependency in **release**
(`-O3 -gnatn`), so one `obj/<backend>` path legitimately holds either:
`libs/common/obj/standard` is development after its own root build and release
after `libs/cli` builds it. A cached tree can therefore return in either
profile, and only `-s` guarantees a mismatch recompiles instead of linking
objects built with the other switches — measured on the same project with the
config's `Switches` flipped between `-Og` and `-O3`: with `-s` every flip
recompiled all 3 units; without it the ALI kept `-Og` while the config said
`-O3`, i.e. stale objects behind a fresh config. That is also why the profile
is not a key component: it cannot describe a tree whose paths hold both.

## What each job builds

| Job | Backends | Trees it builds | Cache role |
|---|---|---|---|
| `build-crates` | standard | every library crate, development then release, then a release pass over the whole closure from `libs/cli` (`tools/ci/build_all_crates.sh`) | **saves** the library closure entry |
| `unit-tests` | standard | the six AUnit test crates (`make test`), each its own root | **saves** one entry per test crate; restores the closure |
| `backend-gates` | all five + wide encodings | `libs/cli/tests` and its library closure, one after another (`run-all-backends.sh`) | **saves** the four non-standard entries; restores standard |
| `e2e` | all five | the 27 example programs + `aclida-doc` (`run_e2e.sh --all-backends`) | restores the closure and the four non-standard library trees (the example programs themselves are not cached) |
| `pot-check` | — | the Libadalang extractor (`tools/i18n_extract`) | saves its own entry |
| `trace-check` | — | the Libadalang tracer (`engine/ada_tracer`) | saves its own entry |
| `report` | standard | coverage-instrumented trees (`obj/coverage/…`) + the gnatcov runtime | restores the tracer only; saves nothing |
| `format-check` | — | gnatformat and its Libadalang/Langkit/GPR2 closure, into `.ci-tools` | saves/restores the tool entry |
| `prove-flow` | standard | gnatprove artefacts of `cli` and its proof dependencies | saves the `prove-` entry; restores the closure |

Entries, and which job owns each (one saver per entry):

| Entry (`prefix crate backend`) | Saver | Restorers |
|---|---|---|
| `build libs standard` (library closure) | `build-crates` | `unit-tests`, `backend-gates`, `e2e`, `prove-flow` |
| `build libs/cli/tests standard` | `unit-tests` | `backend-gates` |
| `build libs/cli/tests wide_string-utf_8` / `wide_wide_string-utf_8` / `vss` / `uxstring` | `backend-gates` | `e2e` |
| `build libs/<crate>/tests standard` (five crates) | `unit-tests` | — |
| `build engine/ada_tracer default` | `trace-check` | `report` |
| `build tools/i18n_extract default` | `pot-check` | — |
| `build tools/ci gnatformat` (tool prefix) | `format-check` | — |
| `prove libs/cli standard` | `prove-flow` | — |

Object-tree layout this mirrors (from the `.gpr` files and `run-all-backends.sh`):

- libraries: `libs/<crate>/obj/<STRING_TYPE>[/<encoding>]` and `lib/<STRING_TYPE>[/<encoding>]`;
- the `libs/cli` test suite: `libs/cli/tests/obj/<backend>[/<enc>]/<profile>` and `bin/<backend>[/<enc>]`;
- the other suites: `libs/<crate>/tests/obj` and `bin` (single tree, no backend split);
- examples and `aclida-doc`: `obj/<STRING_TYPE>`; `bin/` is shared and guarded by `bin/.string_type`;
- `sparklib`: `obj/sparklib` in each crate that pins it;
- gnatprove: `obj/<STRING_TYPE>/gnatprove` per crate, plus the VC/capture tree under
  `.proof-cache/<gnatprove-version-token>/<STRING_TYPE>/<crate>/` (`tools/prove_lib.sh`, `prove_cache_dir`).

## Key scheme

```
build-linux-<version>-<crate>-<backend>-<toolchain-hash>-<sources-hash>
prove-linux-<version>-<crate>-<backend>-<toolchain-hash>-<sources-hash>
```

| Component | Value |
|---|---|
| `os` | `linux`, passed explicitly by every call site. It is a constant, not `runner.os`: under act, `runner.os` came back as `Linux` in one job and `linux` in the next, silently splitting an entry in two and turning every cross-job restore into a miss. A literal makes the key identical everywhere, and the workflow is linux-only |
| `version` | `env.BUILD_CACHE_VERSION` (`v1`) — the schema/escape-hatch knob |
| `crate` | the crate directory (`libs/cli`), a `tests` directory (`libs/cli/tests`), `libs` for the whole library closure, or a tool (`engine/ada_tracer`) |
| `backend` | `STRING_TYPE`, with the wide encoding folded in (`wide_string-utf_8`); `default` for a crate with no backend split |
| `toolchain-hash` | sha256 of `tools/toolchain.expected` + `tools/ci/siblings.txt` + `env.ALIRE_VERSION` (the `alr` release) + the `toolchain` input (the compiler selection of the entry's job: `env.ALIRE_TOOLCHAIN`, `env.ALIRE_TOOLCHAIN_LIBADALANG` or `env.ALIRE_TOOLCHAIN_TRACER`) + the content of every **tracked** `**/alire.lock` |
| `sources-hash` | sha256 over `git ls-files` of the crate and of every crate in its `deps`, filtered to `*.ads`, `*.adb`, `*.gpr`, `alire.toml`, `*.c`, `*.h`, minus the `exclude` pathspecs; each line carries the path *and* its digest |

Restore-keys fall back **only** to the same `crate-backend-toolchain` prefix:

```
build-linux-<version>-<crate>-<backend>-<toolchain-hash>-
```

A stale-but-same-toolchain tree is a win: with `-m -m2` gprbuild recompiles
exactly the units whose sources changed. The fallback never crosses a
toolchain or a backend — a foreign compiler's `.ali` files must not be loaded,
and one backend's objects must never be offered to another.

## What invalidates what

The sources hash covers **tracked** files (`git ls-files`), never the
filesystem: build output, `lib/`, `bin/`, `obj/`, Alire's generated `config/`
and `alire/` are untracked, so they cannot enter the key. That matters because
`config/<crate>_config.gpr` carries the build profile (`-Og` vs `-O3`): hashing
it would make the key differ between the job that saves an entry and the job
that restores it, and the cache would silently never hit.

Two entries can overlap in the tree they cover, so each lists what it must
*not* see:

- the library closure hashes `libs` but excludes `libs/*/tests/*` and
  `libs/*/examples/*` — a test or example edit must not invalidate the
  libraries;
- every test-crate entry lists the libraries it compiles (`deps`), so a
  library edit does invalidate it, as it must.

| Change | Entries invalidated |
|---|---|
| a source under `libs/common` | the library closure, every test-crate entry, the prove entry, all four non-standard backend entries (each lists `libs/common` in `deps`) |
| a source under `libs/cli/tests` | the `libs/cli/tests` entries only — the closure excludes them (verified: a test edit leaves the closure key unchanged) |
| a source under `libs/cli/src` | closure, the cli test entries, prove entry — not `libs/style` or `libs/reflow` trees (verified: a `libs/docgen/src` edit leaves the cli-tests key unchanged) |
| `libs/aclida_terminal/tests/support/*` | **every test-crate entry that lists `libs/aclida_terminal`**: `aclida_cli_tests.gpr` also compiles `../../aclida_terminal/tests/support/`, so that crate must stay in the cli-tests `deps` even though it is "only" a test directory |
| `tools/toolchain.expected`, `tools/ci/siblings.txt` | **every** entry (toolchain hash) |
| `env.ALIRE_TOOLCHAIN` / `env.ALIRE_TOOLCHAIN_LIBADALANG` / `env.ALIRE_TOOLCHAIN_TRACER` | the entries built with that selection (library closure and test crates / `tools/ci` and `tools/i18n_extract` / `engine/ada_tracer`) |
| `BUILD_CACHE_VERSION` | every entry |
| a change that only affects the `vss` backend's job | only the `libs/cli/tests` + `vss` entry — the other backends' keys are untouched, because the backend is in the key |
| a workflow edit that changes a `dirs` list | the entry whose list changed, since the next restore no longer matches what was saved; review the edit as a cache decision |

## When an entry is written

A saving job restores its entries at the top and writes them from **explicit
steps after its build**, never from a post-job save.

That ordering is load-bearing. actions/cache's post-job save runs even when the
job failed, so a job that died before its build would publish an empty or
partial tree under the exact key — and an exact-key hit is served forever. This
was observed here: a failed run saved a 12 MB entry for the library closure,
and the next run restored it in place of the 431 MB closure, then rebuilt
everything while reporting a cache hit. A step placed after the build never
runs once an earlier step failed, so a saved entry always describes a
successful build. `mode: restore` (the default) consumes without writing;
`mode: save` is the owning job's write, and it still restores first so a warm
rerun stays warm.

## Size

Measured on a fully built checkout (macOS/arm64, `du -sk`, 2026-10-30), per
entry, after the first successful CI run rewrites it. The sizes exclude
`obj/gnatprove` and `obj/coverage` trees, which belong to other jobs.

| Entry | Size |
|---|---|
| library closure, standard (obj + lib of 7 crates + `obj/sparklib`) | 155 MB (919 MB if a `gnatprove/` tree happens to sit under those `dirs`; the saving job runs only `alr build`, so it never does — measured both ways) |
| `libs/cli/tests`, standard (suite obj/bin + the libraries on standard) | 221 MB |
| `libs/cli/tests`, `wide_string` / `wide_wide_string` / `uxstring` | 222 / 222 / 224 MB |
| `libs/cli/tests`, `vss` | 229 MB |
| the other five test crates (`common`, `style`, `reflow`, `layout`, `aclida_terminal`, `docgen`) | 73 MB together |
| `pot-check` extractor | 75 MB |
| `trace-check` tracer | 77 MB |
| `prove-` cli entry (whole `.proof-cache` + four `gnatprove/` dirs) | 695 MB, dominated by `libs/cli/obj/standard/gnatprove` (612 MB) |

The `report` job has no build-tree entry: `make report` instruments its own
trees under `obj/coverage/`, and its only reusable piece (`obj/gnatcov-rts`,
the gnatcov runtime) is ~700 KB — cheaper to regenerate than to key.

Total ≈ **2.1 GB** against GitHub's 10 GB per-repository limit (LRU
eviction). The margin is deliberate: several entries are rewritten on a busy
day, and eviction is silent. If the limit ever binds, drop in this order —
the four non-standard `libs/cli/tests` entries (fast to rebuild, 880 MB
together), then the small test-crate entries, then the extractor/tracer
entries. Never drop the library closure or the `prove-` entry: they are the
expensive ones, and the `prove-` entry is the difference between a two-minute
and a twenty-minute flow job.
The 27 example programs of `libs/cli` are **not** cached: their `obj/<backend>`
is ~0.5 MB and their `bin/` relinks in seconds, so caching them would add 27 ×
5 = 135 entries for little gain, and `run_e2e.sh` deletes `bin/` whenever
`bin/.string_type` disagrees with the backend anyway.

## Tool builds (`format-check`, `pot-check`, `trace-check`)

Three jobs are dominated not by this repository's Ada but by the tools they
need. `tools/ci/ci_tools.sh` installs them into a repo-local prefix
(`.ci-tools`, git-ignored) at pinned versions, which makes the build tree an
ordinary cache entry:

| Tool | What installing it costs | Cached |
|---|---|---|
| `gnatformat=26.0.0` | compiles AdaSAT, gnatcoll, Libadalang, Langkit and GPR2 — tens of minutes of OCaml and Ada | yes, `.ci-tools` under `tools/ci` / `gnatformat` |
| `gnatcov=26.2.1` | a prebuilt binary archive (a download) | no — cheaper to re-download than to restore |
| `bbt=0.3.0` | one small Ada crate | no |

The tool entries have no Ada sources to hash — the prefix holds binaries and
is git-ignored — so their key would be constant. `extra-sources` names a file
whose content *is* their identity: `tools/ci/ci_tools.sh`, the version table.
Bump a pin there and the entry is rebuilt; bump nothing and it is restored.

The two repository-side tool builds are cached the same way they always were
(their own crate entries): `pot-check` builds `tools/i18n_extract`, whose
Libadalang closure comes from the Alire build cache inside
`~/.local/share/alire`, and `trace-check` builds `engine/ada_tracer`.

## What a warm run still compiles

A warm run is not always zero compiles. Beyond the genuine edits of a change,
one third-party artefact recompiles on every run, and it is worth knowing so a
noisy log is not mistaken for a broken key:

- **18 `sparklib` units.** GNATprove's `sparklib` sources are copied into the
  build from `~/.local/share/alire/builds/sparklib_<ver>_<hash>/…`, and the
  `.ali` files this project's earlier builds wrote record timestamps that do
  not match those sources' current mtimes. gprbuild therefore rebuilds those
  units each time. Measured: with the sources' mtimes forced to the values
  their ALIs record, the same build compiles **0** units — so this is a
  property of the dependency's artefacts, not of the cache or of
  `-s -m -m2`. Its cost is a few seconds.

A warm `build-crates` also legitimately compiles some library units: the
development phase leaves them in the development profile and the closing
release pass rebuilds them (that is `-s` doing its job). The saving it must
deliver is the *libraries not being compiled from scratch by every consumer
job*, which is what the closure entry is for.

That is why `build_all_crates.sh` ends with `alr build --profiles='*=release'`
from `libs/cli` **and** `libs/docgen`: Alire gives the root crate of each
invocation the development profile and only its dependencies release, and
`docgen` is not in `cli`'s closure. Without those two passes the saved tree is
partly development, and every consumer would recompile the difference on every
run — measured: after the passes, a repeat build compiles nothing but the
`sparklib` units above.

## Forcing a cold run

| Scope | How |
|---|---|
| everything | bump `env.BUILD_CACHE_VERSION` in `ci.yml` (one PR, invalidates all keys) |
| one entry | `gh cache delete <key|prefix> --repo <owner>/<repo>`; `gh cache list` shows keys and sizes |
| one local run | `tools/ci/run-local.sh` — act keeps its cache server state under `/tmp/act-cache`; `rm -rf /tmp/act-cache` starts cold. The script binds the cache server to loopback: with act's default bridge address a host-network container cannot reach it, saves fail (`reserveCache failed: Request timeout`) and every run measures as cold |
| no cache at all | set `BUILD_CACHE_VERSION` to a fresh value and delete the old entries; nothing in the build depends on a hit |

A cold run is always correct, just slower: the restore step reports a miss and
the build proceeds as it did before caching existed.

## Reading a run

The restore step prints actions/cache's own line:

```
Cache restored from key: build-linux-v1-libs/cli/tests-standard-<toolchain>-<sources>
```

or `Cache not found for input keys: …` on a miss, followed by
`Cache saved with key: …` from the owning job's explicit save step once its
build finished.

To count what a warm run actually compiled, grep the step output for
`   [Ada]`; exclude lines ending in `.ali` (that is the binder regenerating
`b__main.ali`, not a compilation) and expect the ~18 `sparklib` units from
"What a warm run still compiles" above.

## Not cached yet

Third-party dependencies are compiled inside Alire's own build store
(`~/.local/share/alire/builds/<crate>_<version>_<hash>/`), not in this
repository, so none of the entries above covers them. On the standard backend
that store is shared across jobs and warm from the `alire-` entry; on the other
four backends it is not, which is why `backend-gates` keeps compiling `vss`,
`sparklib`, `spark` and `termicap` units after every entry it owns has been
restored. That is the largest remaining warm-run cost.

The shape a fix would take (not implemented):

- a **separate** entry per (dependency crate, backend, profile), keyed on the
  resolved dependency identity from Alire (`build_hash_inputs` in the build
  directory, which already encodes the resolved dependency set), plus the
  toolchain, the backend and the compiler switches — never on the broad
  `alire-` release key, and never shared with this repository's `build-*`
  entries, which describe different trees;
- restoring it into `~/.local/share/alire/builds` before the build, with the
  same `-s -m -m2` content-based rule (`-s` matters more here: the store mixes
  development and release objects across crates);
- guarding it against the same failure modes as the entries above: one saver,
  an explicit save after a successful build, and no restore-key fallback across
  a dependency resolution.

It is deliberately not part of this change: the build store is outside the
repository, sizeable (Libadalang alone is ~142 MB compressed), and shared with
every other project on the machine, so its eviction and lifetime need their own
decision.

## Limitations

- A cache is per-branch scope: a PR restores its own branch's entries and the
  default branch's, and can only save to its own.
- GitHub evicts LRU above 10 GB, silently; a miss is handled like a cold run.
- The key hashes sources, not sibling pins' *contents*: `tools/ci/siblings.txt`
  is in the toolchain hash, so moving a pin invalidates every entry.
- A crate's own `alire/` state (lockfile, flags) is not cached; `alr build`
  re-solves against the cached `~/.local/share/alire` store, which the
  existing `alire-` entry holds. A **tracked** lockfile is a different matter:
  its content is part of the toolchain hash, so committing or editing one
  invalidates the trees built from the previous resolution.
