# W4-RA report — C1 CI full parity (A60)

Branch `track2/w4-ra` (base `0a66e1f`). Owning batch: `.github/workflows/**` plus new
`tools/ci/*`. No Makefile change (W4-RB owns it), no `requirements/` write, no
`gmake signoff`.

## Cluster

| Id | Source | Change |
|---|---|---|
| C1 | terra:F1 | CI now provisions the six path-pinned siblings, installs the toolchain via Alire, and runs the **same gates as the local release gate**. Every `if: ${{ false }}` job is gone. |

## What changed

| File | Role |
|---|---|
| `.github/workflows/ci.yml` | Rewritten: 11 jobs, no disabled job, sibling setup + Alire cache in every toolchain job |
| `tools/ci/siblings.txt` | The six pins in one place (name / public remote / commit / fetch-ref / base / patch) |
| `tools/ci/checkout-siblings.sh` | Materialises the six checkouts next to the repo (or in a cache dir) at the pinned commits; idempotent |
| `tools/ci/patches/anystring.patch` | The one unpushed anystring commit, applied on its public base (same tree hash) |
| `tools/ci/build_all_crates.sh` | dev + release build of every first-party library crate |
| `tools/ci/prove_flow_baseline.txt` | The 300 unique error-only `(file, message)` pairs of the libs/cli flow run |
| `tools/ci/check_prove_flow.sh` | Fails only when the flow error set grows past the baseline |

The Makefile's `report` target does not depend on `check-coverage` yet (W4-RB), and
the `.pot` drift check has no make target: the workflow calls the underlying script
for both and lists the gap here (rule: call the script, list the gap).

## CI job layout

| Job | Runs |
|---|---|
| `text-io-gates` | `scripts/check-no-ada-text-io.sh`, `scripts/check-string-types-text-io.sh` |
| `requirements` | engine self-tests, `check-python`, `gmake validate-reqs`, migration-map diff, `gmake check-workflow` |
| `build-crates` | `tools/ci/build_all_crates.sh` — all 7 crates, debug + release, standard |
| `unit-tests` | `gmake test` (every AUnit suite) |
| `backend-gates` | `libs/cli/tests/scripts/run-all-backends.sh` — five backends + the three compiler probes |
| `e2e` (matrix `dumb`, `xterm-256color`) | `tools/run_e2e.sh --all-backends` |
| `format-check` | `gmake format && git diff --exit-code` |
| `pot-check` | `tools/i18n_extract/scripts/regen_pot.sh --check` |
| `trace-check` | `make build-tracer` then `gmake trace-check` |
| `report` | `gmake report`, then `gmake check-coverage` (the gap above), uploads `reports/report` |
| `prove-flow` | `tools/prove.sh cli -- -k --mode=flow`; green ⇒ pass, red ⇒ `tools/ci/check_prove_flow.sh` |

Every toolchain job restores `~/.local/share/alire`, the sibling checkouts
(`.ci-siblings`, keyed on `tools/ci/siblings.txt`) and, where the tracer is used,
`engine/ada_tracer/{obj,bin}`. `e2e` installs `bbt=0.3.0`; `report` installs
`gnatcov`; `format-check` installs `gnatformat`. The checkouts are cached under the
workspace and exposed at the Alire path pins (`<parent>/<name>`) as symlinks by
`checkout-siblings.sh`.

No job is disabled. `trace-check` is **expected red** on this baseline (the single
`llr_20_shell.32` gap the packet names); that is the point of F1 — the evidence is
now visible instead of green by omission. `prove-flow` is red by design (KI-039) but
bounded by the committed baseline.

## Sibling pins

| name | pinned commit | remote (public HTTPS) | reachable? |
|---|---|---|---|
| anystring | `648d2cfd99356fbf2ef6b6ac01f7efaa31a85d66` | Heziode/anystring | **no** — one unpushed local commit on public `57dc941`; reproduced as `57dc941` + `tools/ci/patches/anystring.patch` (tree hash `ce3ad09…` verified equal) |
| umwi | `b7b0e104ca9bb72833c367709c77ccc469a45044` | mosteo/umwi (upstream) | **fragile** — the origin `git@github.com:Heziode/umwi.git` is private ("not found"); the pin is public only as `refs/pull/1/head` (an unmerged PR) |
| radix_literals | `026e1badcaa44b0be0641a2d683deacb98f4149f` | adarium-labs/radix_literals | yes — current `main` |
| termicap | `2883ec6f3ba8fb2b5a9bf8d7c9ef3e9eebaa620d` | adarium-labs/termicap | yes — ancestor of `main` |
| functional | `9795914f8c0c3ad82921ddf2f589b8d5413a2014` | abitofhelp/functional | yes — ancestor of `main` |
| vss_text | `7dd4c487cac67b822104f65160c97aa252055c96` | AdaCore/vss-text | yes — ancestor of `main` |

Pins follow AGENTS.md/CLAUDE.md where documented (termicap `2883ec6`, functional
`9795914`, vss_text `7dd4c48`) and each local sibling's HEAD otherwise. **Discrepancy
to report:** the local termicap checkout is at `472f5e1`, six commits ahead of the
documented pin; those six commits touch only Windows console detection
(`src/windows/*`), so the Linux CI build is unaffected, and a build against the
pinned tree was exercised below.

## Validation

Tooling: `actionlint` was not installed; it was built from source for this run
(`go install …/actionlint@latest`, v1.7.12).

| # | Check | Result |
|---|---|---|
| 1 | `actionlint .github/workflows/ci.yml` | exit 0, no findings |
| 2 | YAML parse (`uv run --with pyyaml`) | parsed; 11 jobs |
| 3 | `tools/ci/checkout-siblings.sh` (fresh `SIBLINGS_DIR`) | exit 0; all six pins fetched; anystring tree = target tree `ce3ad09…`; second run idempotent |
| 4 | `tools/ci/build_all_crates.sh` (standard, local siblings) | exit 0; 7 crates × {debug, release} |
| 5 | isolated worktree + the **pinned** siblings (patch/PR-ref/2883ec6) | all 7 crates × {debug, release} build, exit 0 |
| 6 | `gmake test` (local tree) | exit 0 — cli **2163/2163**, docgen 311, style 182, reflow 87, common 90, terminal 28; 0 failed / 0 errors each |
| 7 | `gmake test` (isolated worktree, pinned siblings) | exit 0 — same counts |
| 8 | `gmake check-workflow` | exit 0 — 12 tasks, thin agents for 3 harnesses, `/dev` twins in step |
| 9 | `gmake validate-reqs` | exit 0 — 57 files, 0 errors, 1 pre-existing warning (`llr_1_cmd.17`); migration 0 violations; requirements trace 52 files, 0 errors |
| 10 | `gmake trace-check` | exit **2** — 52 files, 1 error: `llr_20_shell.32` (`E-TRACE-UNCOVERED`), exactly the packet's expectation |
| 11 | `gmake format` | exit 0, no Ada drift |
| 12 | `regen_pot.sh --check` | exit 0 — 229 framework entries, `libs/cli/po/aclida_cli.pot` up to date |
| 13 | `tools/prove.sh cli -- -k --mode=flow` (local) | exit 1 — 1305 diagnostics / 302 unique kind-inclusive / **300 unique error-only**; baseline written from this run |
| 14 | `check_prove_flow.sh` on the isolated pinned-sibling run | exit 0 — 300 vs 300, no new pair |

Zero first-party compiler messages in every build; the only build notes are the
pre-existing `shared.gpr: warning: there are no sources of language "Ada"` baseline
note from a generic subproject.

## Negative runs (rule 2)

```
$ : > /tmp/w4ra_empty.txt
$ tools/ci/check_prove_flow.sh /tmp/w4ra_empty.txt
check_prove_flow: no error diagnostic parsed from '/tmp/w4ra_empty.txt' —
  the capture failed or the gnatprove report format changed;
  refresh the baseline only after checking the raw output by hand.
exit 1

$ tools/ci/check_prove_flow.sh /tmp/w4ra_prove_flow_grown.txt   # raw + one fake pair
prove flow: 301 unique error(s) now, 300 in the baseline
prove flow: FAIL — 1 new error pair(s):
  + aclida-cli-fake.adb: brand new unproved thing
exit 1

$ tools/ci/check_prove_flow.sh /tmp/w4ra_prove_flow.txt /tmp/nonexistent.baseline
check_prove_flow: baseline '/tmp/nonexistent.baseline' not found
exit 1
```

The sibling script also fails closed on an unreachable pin (no public ref, no
patch fallback) instead of leaving the directory empty — the fresh/link-test runs
exercised the patch and PR-ref paths, and the `require .git`/`cat-file` guards make
a missing checkout a hard error before any build.

## Untested here (cannot run GitHub Actions)

- **No job was executed on a GitHub runner.** The workflow's YAML, shell steps and
  the local gate they mirror were validated, but `actions/checkout`,
  `setup-alire`, `actions/cache`, `alr install gnatcov/bbt/gnatformat`, the
  `GITHUB_PATH` behaviour of `alr exec`, and the symlink/`.ci-siblings` cache
  restore were not run under the runner. The sibling provisioning, the full
  build/test and the prove baseline **were** run in an isolated worktree against
  the exact pinned commits, which is the closest local reproduction.
- `backend-gates`, `e2e`, `report`/`check-coverage` and the `.pot` job were not run
  end-to-end for this batch (RA's GATE asks those of RC/RE1/RE2). The scripts they
  call exist and are unchanged.
- termicap is built at the documented `2883ec6`; the local sibling HEAD `472f5e1`
  was never the CI pin, so the Windows-only delta is not exercised (Linux runner).

## Gaps handed to the owner of the Makefile (W4-RB)

- `gmake report` should depend on `gmake check-coverage`; the workflow calls the
  gate explicitly until then.
- There is no make target for the `.pot` drift check; the workflow calls
  `tools/i18n_extract/scripts/regen_pot.sh --check`.
