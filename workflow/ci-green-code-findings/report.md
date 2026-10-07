# Code task — Track 1 findings X1–X4 (CI green precondition)

Origin: `workflow/track1-docs-cleanup/staleness-map.md` §3 on branch
`track1-docs-cleanup`; human answer A2 (2026-10-06): separate immediate code
task, parallel with Track 1 pass-2/3, does not block Track 1's merge; a green
CI is a precondition for the Track 2 campaign. Branch
`fix/ci-green-code-findings`, off local `main` cf79393. Nothing merged.

## Commits

| Commit | Finding | Change |
|---|---|---|
| 3b3e1b8 | X1, X2 | `scripts/check-no-ada-text-io.sh` accepts the two ADR-0019 exception classes (Float_IO image by pattern; `aclida_docgen-writer.adb` by name); `aclida_docgen_main.adb` usage text goes through `Aclida.Terminal` (drops the spurious trailing blank line of `Ada.Text_IO` stream close, cf. FUNC-CMD-022); redundant `vaton`/`radix_literals` declarations and pins removed from cli, reflow, layout, aclida_terminal (they resolve transitively through `aclida_style`, which compiles `libs/common/src`) |
| b7703c6 | X3 | design proposal only: `x3-exception-error-channel.md` |
| 16a53e1 | X4 | reflow treats ANSI string sequences (OSC/DCS/SOS/PM/APC, ST or BEL for OSC) as one zero-width unbreakable token in its two scanners, never on the style stack; 5 new tests (`--@covers none: PENDING-REQ …`, to retag when the Track 1 backlog statement is promoted); wrong `@relation` tags removed (FUNC-REFLOW-029 on Indent, FUNC-REFLOW-026 on Dedent) |
| 6e4c3b9 | Q-R4 (a) | reflow drops functional, distance, termicap; layout drops functional, distance, termicap, umwi |

## Verification (re-run by the orchestrator, not taken from the workers)

| Check | Result |
|---|---|
| `scripts/check-no-ada-text-io.sh` (CI's first job) | exit 0 (was exit 1 on main) |
| `gmake test` | exit 0; cli 1938, docgen 310, style 172, reflow 87, common 78, aclida_terminal 28; 0 failed assertions, 0 unexpected errors |
| `tools/run_e2e.sh` (standard) | 28/28 ok, exit 0 |
| `tools/prove.sh reflow layout` | all proved, same as before the prune |
| `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | exit 0; 1938 tests on each backend |

Reflow's own test crate builds under `wide_wide_string` by default. Not run:
the full session-close tier (`run-all-backends.sh` on all five backends,
`tools/run_e2e.sh --all-backends`).

## Open items for the human

- **X3** (exceptions as the value-conversion error channel) needs an ADR and a
  decision: see `x3-exception-error-channel.md` (recommendation: option 2,
  check-then-add with a precondition, in the Track 3 band; option 3 —
  narrowing `when others` — as an interim defect fix after checking what
  validator callbacks may raise).
- **`aclida_style` as the provider of the root `Aclida` package.** reflow and
  layout must keep depending on `aclida_style` only because its project
  compiles `../common/src`, which holds `aclida.ads`; depending on
  `aclida_common` instead collides on the duplicated `sparklib.gpr` project
  name. A structural cleanup (one owner of `common/src`, crates depend on
  `aclida_common`) is a Track 2 W4 (build system) candidate.
- After both branches merge: promote the Track 1 backlog statement for reflow
  string sequences and retag the 5 `PENDING-REQ` tests.
