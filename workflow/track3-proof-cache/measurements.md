# T3-1 measurements — incremental gnatprove

Machine: macOS (darwin 27.0.0), arm64, 18 cores, 128 GiB. Backend `standard`.
gnatprove 15.1.0 (`FSF 15.0`, Why3 1.7.1+git, Alt-Ergo 2.6.0, cvc5 1.2.1,
Z3 4.13.4), GNAT 15.1.2, all through `alr exec`.
Deterministic arguments: `-j0` (every core), `--output=oneline`,
`--memcached-server=file:<cache>/<gnatprove version>/<STRING_TYPE>/<crate>/vc`.

Series run sequentially, nothing else of ours running. Another project on the
same machine (a different worktree) was running its own proofs; its load had
decayed to a 1-minute average of 4.8 (load[1]) when the series started, and
each row records the load average measured at the end of that run. The timings
below are therefore upper bounds: the 1-minute average still contained that
other work (it climbs back to 120 in the first rows and decays to 30 by the
last).

## (a) Cold full — cache empty, `obj/` and `lib/` removed

| Crate | Wall time | load[1] at end |
|---|---|---|
| common | 122 s | 120.6 |
| style | 11 s | 109.7 |
| reflow | 4 s | 101.2 |
| layout | 4 s | 94.6 |
| aclida_terminal | 6 s | 88.5 |
| cli (exit 1, KI-039) | 32 s | 81.6 |
| docgen | 12 s | 64.7 |
| **total** | **191 s** | |

Cache after the run: 22 208 KiB (21.7 MiB) for all seven crates.

`common` is the cold floor: it is the first crate that compiles and translates
the whole `sparklib`/`anystrings` closure for proof. Proving `common` alone
from a tree where no dependency had ever been proved took 1 316 s; with the
dependency objects already present it is the 122 s above.

## (b) Warm full re-run, nothing changed

| Crate | Wall time | load[1] at end |
|---|---|---|
| common | 5 s | 60.7 |
| style | 5 s | 57.4 |
| reflow | 3 s | 57.4 |
| layout | 4 s | 53.1 |
| aclida_terminal | 4 s | 48.9 |
| cli (exit 1) | 11 s | 46.1 |
| docgen | 7 s | 42.5 |
| **total** | **39 s** | |

191 s → 39 s (**4.9×**). The residual cost is flow analysis and gnat2why's unit
translation, which the VC cache does not cover; every solver call that was
already answered comes back from the cache.

## (c) Warm single-unit re-prove (`gmake prove-unit UNIT=libs/common/src/aclida-conversion.adb`)

A blank comment line was appended to the unit, then reverted.

| Step | Wall time |
|---|---|
| after the edit | 4 s |
| after reverting the edit | 4 s |

The unit is the largest in `common` (1 349 lines, 139 subprograms); the whole
crate warm is 5 s, so `--unit` saves the analysis of the crate's other six
units, not wall time at this size. `-u` is confirmed in force: the run's report
says `in unit aclida-conversion`, and only `aclida-conversion.spark` is
rewritten (the per-unit freshness check `tools/prove.sh` now enforces).

## (d) Same as (c) after `--clean` of `obj/`, cache kept

| Step | Wall time |
|---|---|
| `prove.sh common -- --clean` | < 1 s |
| `prove-unit` after the clean, unit edited | 5 s |
| `prove-unit` after the clean, edit reverted | 4 s |

Identical to (c): the VCs came back from the cache, so the `--clean` cost only
the flow analysis it always costs. This is the property the cache exists for —
a CI job can wipe `obj/` and still not re-run a single solver it has already
run.

## Baseline

Built from the full `-- -k` run. One line per diagnostic, positions erased,
**duplicates kept** (the comparison is a multiset difference):

| Crate | Findings | SPARK errors | Unproved checks |
|---|---|---|---|
| common | 69 | 0 | 69 |
| style | 138 | 0 | 138 |
| reflow | 0 | 0 | 0 |
| layout | 0 | 0 | 0 |
| aclida_terminal | 0 | 0 | 0 |
| cli | 3 314 | 3 150 | 164 |
| docgen | 0 | 0 | 0 |
| **total** | **3 521** | **3 150** | **371** |

The warm run reports **zero** deltas (`gmake prove-diff`, exit 0).

### Why these counts are much larger than the first attempt's

The first baseline deduplicated findings (`sort -u`), so two identical
diagnostics in one file collapsed into one line and a *new* copy of a known
check was invisible: exactly the regression a baseline exists to catch. The
normaliser now keeps one line per diagnostic, so the counts are the number of
reported diagnostics, not the number of distinct messages.

- `cli`: 3 150 errors — the KI-039 legality errors, one per reported
  diagnostic; the flow-only capture of the same crate reports 3 150 error lines
  too, which is the cross-check that none of them is a duplicate of another.
- `common` 69 and `style` 138 unproved checks: the same check text reported
  from several call sites/instantiations counts once per report, which is what
  an added call site must show up as.

`STATUS.md`'s "44 unproved checks" is the **Functional Contracts** cell of
`libs/common`'s own SPARK summary table (that table totals 72 unproved entries
for the crate), not a workspace count.

## Reproducibility

Three independent runs, findings normalised per crate and compared byte for
byte (`cmp`):

| Comparison | common | style | reflow | layout | aclida_terminal | cli | docgen |
|---|---|---|---|---|---|---|---|
| warm run 1 vs warm run 2 | same (69) | same (138) | same (0) | same (0) | same (0) | same (3 314) | same (0) |
| warm run 1 vs `cli` after `--clean` of its obj (cache kept) | — | — | — | — | — | same (3 314) | — |

The normalised finding stream is therefore a pure function of the sources and
the gnatprove invocation: the VC cache answering a VC instead of the solver
does not change the report, and wiping `obj/` for one crate does not either.

## Known limitations

- A crate whose dependencies were never proved used to be analysed as nothing
  and still exit 0 ("no checks generated"). `tools/prove.sh` now proves the
  missing first-party dependencies first, and treats that output as a failure;
  `tools/prove_diff.sh` and `tools/ci/check_prove_flow.sh` refuse a capture
  without gnatprove's "Summary logged in" marker.
- `docgen` imports `aclida_cli.gpr`, so the crate order is
  `common style reflow layout aclida_terminal cli docgen`.
- `gnatprove.out` is cumulative: it keeps the sections of units a warm run did
  not re-analyse. Scope verification therefore reads the per-unit `.spark`
  files, which every analysis of that unit rewrites.
- `--clean` resets the crate's proof directory: cleaning a crate another one
  depends on leaves the dependent reading an incomplete closure until it is
  re-proved. Prove one crate at a time.
