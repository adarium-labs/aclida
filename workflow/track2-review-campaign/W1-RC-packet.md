# Remediation packet W1-RC — exact integer and fixed-point conversions

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w1-rc` (branch `track2/w1-rc-conversion`,
base `a32e61a`). ONE attempt: a gate still red after 3 local fix tries =
STOP and report; never loop.

## GOAL

`Aclida.Conversion` (libs/common) accepts every in-range integer literal for
the predefined integer targets and never raises from `To_Fixed`: a value
above `Fixed_Type'Last` (or below `'First`) returns `Failure`, and the exact
bounds succeed.

## CONTEXT — findings (full text in `workflow/track2-review-campaign/W1-review-sol.json`
F1, F2 and `W1-review-opus.json` F8; summary `W1-triage.md` B4, B5)

- B4 `libs/common/src/aclida-conversion.adb` ~196-208: `To_Long_Long_Integer`
  (and `To_Long_Integer`, and `To_Integer` if it shares the path) accept only
  `Vaton.Long_Long_Integer`; Vaton returns `Big_Integer` for 19+ digit
  integers (comment ~62-63), so `9223372036854775807` /
  `-9223372036854775808` are rejected on a 64-bit target. The generic signed
  path already range-checks `Big_Integer`/`Big_Real` exactly (comment ~70,
  `Convert_Exact` ~110-136) — reuse that approach.
- B5 same file ~404-423: `To_Fixed` converts to `Long_Float`, compares to
  `Long_Float (Fixed_Type'First/'Last)` (rounded), then
  `Fixed_Type (Float_Value)` can raise `Constraint_Error`. Example: fixed type
  `delta 2.0**(-32) range -2.0**31 .. 2.0**31 - 2.0**(-32)`, input
  "2147483648" passes the check and overflows. Fix: range-check and convert
  exactly (Big_Reals, as Convert_Exact does for floats), so both the exact
  `'Last` literal succeeds and anything above fails.
- Find the requirement statements via
  `grep -rn "Aclida.Conversion" requirements/llr/` (implemented_by); cite the
  matching one in the new tests' `--@covers`. No requirement text change is
  expected — these are code defects against existing statements; if no
  statement covers numeric conversion bounds, STOP and report rather than
  invent one.

## SPEC

1. Tests FIRST, in the existing conversion test package (libs/common tests
   and/or libs/cli tests — find where `Aclida.Conversion` is tested), each
   failing on the baseline (record how), then passing:
   - `To_Long_Long_Integer ("9223372036854775807")` = `Long_Long_Integer'Last`;
     `"-9223372036854775808"` = `'First`; `"9223372036854775808"` → Failure.
   - same for `To_Long_Integer` at `Long_Integer'Last/'First` (whatever its
     size on the target) and `To_Integer` boundary ±1.
   - `To_Fixed` on the `delta 2.0**(-32)` type above: its `'Last` image
     succeeds and equals `'Last`; "2147483648" → Failure, no exception.
   - one fixed type with `Small = 1.0`, range `-2**60 .. 2**60 - 1`
     (Sol F2): "1152921504606846975" succeeds, "1152921504606846976" → Failure.
2. Implement with exact arithmetic (`Ada.Numerics.Big_Numbers`), no new
   `with` beyond the standard library and what the crate already depends on.
3. Keep the public spec unchanged unless a Pre/Post must state the new
   guarantee; keep `SPARK_Mode` annotations as they are.

## GATE (from the worktree; paste the tail of each into the report)

1. `cd libs/common && alr build` — zero compiler messages (also
   `alr build --release`).
2. libs/common tests (find the test crate under `libs/common/tests`, build it,
   run its binary) — 0 failures.
3. `cd libs/cli && alr build` and `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
4. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
5. `gmake trace-check` — 0 errors.

Commit on `track2/w1-rc-conversion` (`fix(conversion): ...`, no
Co-Authored-By). Report → `workflow/track2-review-campaign/W1-RC-report.md`:
per finding (sol F1, sol F2, opus F8) reproduced? → fixed?; files changed;
gate outputs.

## DO NOT

- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles,
  `requirements/conops.md`.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks,
  `pragma Warnings (Off)`, or an exception handler that turns
  `Constraint_Error` into `Failure` (the fix is to not raise, not to catch).
- Touch the trimming difference between `To_Integer` and the generics
  (opus F9 — awaiting the human gate) or any file outside libs/common/src and
  the conversion tests.
- Delete, skip or weaken a test.
