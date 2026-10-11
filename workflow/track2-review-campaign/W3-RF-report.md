# W3-RF report — N6, N7, N8, N11 (test-integrity remediation)

Worker: codeur-pi. Branch `track2/w3-rf` (from `track2/w2-integration` @ `f0f3743`).
Tests only: six files under `libs/cli/tests/src/`. No library, requirement or doc change.

## Items

### N6 (opus:F3) — `aclida_help_tests.adb`, `Test_Description_Preserves_Non_Latin1`
`--@covers llr_12_help.1` (kept).

Rewritten:
- Removed the `Length (Ellipsis) /= 1` early return (the one the finding flagged: it made
  the test pass trivially on the `standard` backend).
- Removed the `exception when Ada.IO_Exceptions.Data_Error => return;` handler.
- Removed the stale `XXX(t7-upstream-getters)` block (the getter is now
  `Get_Description (Cmd) return String_Type`) and the unused `with Ada.IO_Exceptions;`.
- Added the missing outcome assertions, searched directly in the rendered `String_Type`:
  - `Index (Help, E_Acute_S) > 0` — U+00E9 survives width-40 wrapping;
  - `Index (Help, Ellipsis) > 0` — U+2026 survives;
  - `Index (Help, Desc) > 0` — the full description appears verbatim;
  - `Index (Help, "?") = 0` — no `?` substitution on the description path.
- Fixed the expected U+00E9 value to be built through `From_UTF_8` (C3 A9) instead of
  `From_Character (16#E9#)`: on the byte-oriented `standard` backend the description carries
  the UTF-8 bytes, so the old single-byte expected value could never match. Intent and strength
  are unchanged (it still asserts U+00E9 survival); this is a like-for-like representation fix,
  not a weakening. See "Development-time failure" below.

Defect detected: a lossy Latin-1 round-trip in `Get_Description` / help layout, a `?`
substitution, or dropped non-Latin-1 content now fails the test on every backend.

### N7 (opus:F4) — `aclida_help_pipeline_tests.adb`
Added `Line_Fits_Width` (spec `llr_12_help.15`: a line fits `Width`, or is a single word wider
than `Width` emitted unbroken).

- `Test_Render_Width_Respected` (`--@covers llr_12_help.1`): `Len <= 80` → `Len <= 40`
  (single-word overrun only).
- `Test_Generate_Help_Width_Applied` (`--@covers llr_12_help.1`): same correction.
- `Test_Generate_Help_Custom_Order_Reflected` (`--@covers llr_12_help.3`): no longer asserts only
  non-empty; now asserts `Pos_Usage < Pos_Header < Pos_Description` for the requested order
  (Header before Description), a permutation not covered by `Test_Set_Section_Order_Honored`
  (which checks Usage < Description < Options). Kept rather than deleted as a duplicate.

Defect detected: a 2× width regression, or an ignored/reordered `Set_Section_Order`.

### N8 (terra:F5) — `aclida_root_command_tests.adb`
`Test_Set_Root_Handler` and `Test_Set_Subcommand_Handler`:

- Dropped `llr_12_help.9 llr_12_help.10` (the routines never render or assert help).
- Replaced the vacuous `Assert (True, ...)` with real outcome assertions: the app is run
  (`Root.Run`), and each asserts `Code = Root.Exit_Success` and that the handler actually ran
  exactly once (`Sample_Handler_Calls = 1`). `Sample_Handler` now counts invocations.
- Tag: `--@covers none: handler dispatch is governed by the review-verified llr_1_cmd.9, which a
  test may not cite` (a `test` citation of `llr_1_cmd.9` is rejected by `E-TRACE-METHOD`, its
  verification being `review`).

Defect detected: `Set_Handler` not registering a handler, or `Run` not dispatching it.

Observation: all 65 routines of this file carry the same blanket `--@covers llr_12_help.9
llr_12_help.10` line (census "inherited=65"). Only the two handler tests named by F5 were
retagged here; the remaining 63 routines still carry the blanket tag. De-tagging them would make
them untraced nodes (`E-TRACE-UNTRACED`) and would need each routine's real requirement, which is
outside this batch's scope.

### N11 (opus:F5)
- `aclida_validation_callback_arg_ref_tests.adb`: dropped the 6 tautological
  `Assert (Present_Fn /= null, ...)` / `Assert (Value_Fn /= null, ...)` lines (compile-time
  guaranteed by the constant initialised with `'Access`). Each routine keeps its real `Result`
  assertion. Tags unchanged (`llr_5_validation_callback_arg_ref.1/.2/.3/.4`).
- `aclida_help_topic_tests.adb`:
  - Deleted `Test_Topic_Mode_Is_Distinct_Literal` (declaration, registration, body) — it was a
    pure compile-time tautology (distinct enumeration literals) with no other assertion.
    `llr_13_help_topics.3` remains covered by `Test_Is_Topic_Mode_Across_Factories`.
  - Removed `Assert (Topic_Id /= Cmd.No_Command, ...)` from
    `Test_Add_Subcommand_Null_Handler_Accepts_Topic` — `Topic_Id : Cmd.Command_Id` is the subtype
    `range 1 .. Max_Commands`, so the comparison is always True. The routine's two real
    assertions remain.
- `aclida_error_tests.adb`, `Test_Help_Hint_Toggle`: made honest — asserts the toggle's only
  observable effect (flips the public `Show_Help_Hint` field in both directions) and that the
  formatter renders identically with and without the flag. The `--@covers none:` reason now
  states that `With_Help_Hint` is a retained no-op in the formatter (an API decision, not a test
  concern).

## With_Help_Hint observation
`With_Help_Hint` is a genuine no-op in the formatter: `Aclida.CLI.Errors.Build_Error_Buffer`
never reads `Show_Help_Hint`, so `Format_Error` output is identical for `Show => True` and
`Show => False`. The field is public and the setter does flip it, which is the only observable
effect the test now pins. Removing the API or giving the toggle a real effect is a library/API
decision, not a test edit.

## Code defect
None. The strengthened tests pass on all five backends against the current library.

## Gates (raw)
1. `cd libs/cli/tests && alr build` — `Success: Build finished successfully`. No new warning in
   the six touched files (only the established `--@covers` `-gnatyc` style warning that every test
   file already emits, and pre-existing unrelated warnings).
2. `gmake test` (exit 0):
   - libs/cli/tests — Total 2054, Failed Assertions 0, Unexpected Errors 0
   - libs/docgen/tests — 311 / 0 / 0
   - libs/style/tests — 182 / 0 / 0
   - libs/reflow/tests — 87 / 0 / 0
   - libs/common/tests — 90 / 0 / 0
   - libs/aclida_terminal/tests — 28 / 0 / 0
3. `libs/cli/tests/scripts/run-all-backends.sh` (all five, exit 0):
   - standard — 2054 tests passed, failed 0, errors 0
   - wide_string — 2054 / 0 / 0
   - wide_wide_string — 2054 / 0 / 0
   - vss — 2054 / 0 / 0
   - uxstring — 2054 / 0 / 0
   - help-surface probes passed on every backend.
4. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.

The suite total dropped 2055 → 2054 because `Test_Topic_Mode_Is_Distinct_Literal` (a pure
tautology) was deleted.

## Development-time failure (not a code defect)
The first strengthened `Test_Description_Preserves_Non_Latin1` failed on `standard` at:
```
    U+00E9 from command description must survive help wrapping at width 40 (T7 / ADR-0019)
    at aclida_help_tests.adb:621
```
Cause: the test's expected value `E_Acute_S := From_Character (Character_Type'Val (16#E9#))`
yields the single byte `16#E9#` on `standard`, while the description carries the UTF-8 bytes
`C3 A9`; the assertion could never match regardless of library correctness. Building the
expected value through `From_UTF_8` fixes the comparison; the description is confirmed present
verbatim (`Index (Help, Desc) > 0` passes) and no `?` is introduced. No library code was touched.

## W3-RF2 (A30 + A31 follow-ups)

### A30 — delete the no-op help-hint API (authorized library change)
**API removal list** (checked with `find_referencing_symbols` and an exhaustive repo grep; no
example, docgen or requirement referenced it):
- `libs/cli/src/aclida-cli-errors.ads`
  - record component `CLI_Error.Show_Help_Hint : Boolean` and its comment;
  - function `With_Help_Hint (Error : CLI_Error; Show : Boolean) return CLI_Error` + comment;
  - `No_Error` aggregate: `Show_Help_Hint => True` removed.
- `libs/cli/src/aclida-cli-errors.adb`
  - `Make_Error` aggregate: `Show_Help_Hint => True` removed;
  - `With_Help_Hint` body removed;
  - comment updated ("the message states the failure only").
- `libs/cli/tests/src/aclida_error_tests.adb`: `Test_Help_Hint_Toggle` deleted (declaration,
  registration, body). Suite total 2054 → 2053.
- `docs/features.md`: one-line migration note added in §9 (Error Handling) — replace
  `With_Help_Hint (E, B)` with `E`, drop record components naming `Show_Help_Hint`.
- Requirements: an exhaustive grep of `requirements/` and `docs/` for `Help_Hint`,
  `Show_Help_Hint`, `--help hint` and `help hint` found **no statement promising the toggle**, so
  no LLR/HLR amendment was needed (the only hit is a generic "env/help hints" phrase in the
  legacy lineage `docs/requirements/02-functional/cli/i18n.sdoc`, not this API).
- Behaviour unchanged: `Build_Error_Buffer` never read the field.
- i18n: the hint text was never a msgid (`libs/cli/po/aclida_cli.pot` has no hint entry), so no
  msgid was removed. Deleting the code shifted `aclida-cli-errors.adb` source lines by 2, so the
  `.pot` was regenerated and only its `#:` reference lines changed (no msgid/msgstr).

### RRF-1 — `Line_Fits_Width` measures the untrimmed line
Rewritten (llr_12_help.15): if the untrimmed `Line'Length <= Width` it fits; otherwise the line
is accepted only when it holds exactly one non-whitespace word whose own length exceeds `Width`.
Leading indentation no longer masks an over-width multi-word line, and indentation can no longer
make a fitting word pass. Both width tests (`Test_Render_Width_Respected`,
`Test_Generate_Help_Width_Applied`, `--@covers llr_12_help.1`) exercise the stricter helper.

### RRF-3 — `positional_args_demo` shell-integration test
**Root cause.** The test resolved the example directory and its scratch `obj/` dir from the
process's *current working directory* (`Tests_Dir := Current_Directory`, `Example_Dir :=
Containing_Directory (Tests_Dir) / "examples" / "positional_args_demo"`, `Obj_Dir := "obj"`).
That is only correct when the runner is launched from `libs/cli/tests`. Launched from the
worktree root (e.g. `./libs/cli/tests/bin/standard/aclida_cli_tests`), `Example_Dir` became
`<worktree>/examples/positional_args_demo` (missing the `libs/cli` segment), the generated bash
driver's `cd` failed, and the test reported the opaque `positional_args_demo validation driver
failed (exit 1)` without naming the missing artifact. The reviewer ran the binary outside
`libs/cli/tests` in a fresh worktree; because the example was not pre-built, the failure that
surfaced was the driver's rather than the build. My gate passed only because it always launches
from `libs/cli/tests`.

**Fix (no weakening).**
- Added `Find_Tests_Dir`, which locates the crate directory holding `aclida_cli_tests.gpr` by
  walking up from `Ada.Command_Line.Command_Name` (the executable path) and, failing that, from
  the current directory; the example and the scratch dir are derived from it. The test is now
  cwd-independent.
- `Obj_Dir` is now absolute and the generated script writes its outputs to absolute paths.
- Added a precondition that fails with a message naming the artifact when the example project is
  absent: `positional_args_demo shell-integration test requires the example project at
  '<Example_Dir>' …`.
- The driver-failure message now names `Example_Dir`, the expected binary
  `<Example_Dir>/bin/positional_args_demo` and the script path.
- Verified: passes launched from the worktree root and from `libs/cli/tests`, and from the root
  with the example's `bin/`, `obj/`, `config/` deleted (it rebuilds via `alr build` as before).

### W3-RF2 gates (raw)
1. `cd libs/cli && alr build` — Success, no error/warning from library sources;
   `alr build --release` — Success, zero compiler messages.
2. `gmake test` (exit 0) — cli 2053/0/0; docgen 311/0/0; style 182/0/0; reflow 87/0/0;
   common 90/0/0; aclida_terminal 28/0/0 (Total/Failed/Unexpected).
3. `libs/cli/tests/scripts/run-all-backends.sh` (all five, exit 0): standard 2053/0/0,
   wide_string 2053/0/0, wide_wide_string 2053/0/0, vss 2053/0/0, uxstring 2053/0/0; help-surface
   probes passed.
4. `TERM=dumb tools/run_e2e.sh` (exit 0) — 28/28 suites ok, 0 failed.
5. `gmake validate-reqs` (exit 0) — 707 statements, 0 violations; `gmake trace-check` (exit 0) —
   `52 file(s): 0 error(s), 0 warning(s)`.
6. `tools/i18n_extract/scripts/regen_pot.sh --check --no-build` (exit 0) — `.pot` up to date
   after regeneration (only `#:` references moved; no msgid removed).

### RRF-2
Not in this batch: the 63 blanket `llr_12_help.9/.10` tags remain for the R2 re-tagging batch.
