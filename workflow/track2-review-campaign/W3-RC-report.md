# W3-RC report — two-origin Strict_Error, chain ordering, UTF-8 Run, parser recovery

Branch `track2/w3-rc`, base `track2/w2-integration` @ `f0f3743`. Worker
codeur-pi, one attempt. Batch W3-RC: T3-C3 (sol:F1) + N1 (sol:F3) + N2
(sol:F4) + N3 (sol:F6) + N4 (terra:F3).

## CODE DEFECT (rule 2 — item N2 stopped, failing test excluded from the commit)

N2 (sol:F4) required a `Last_Wins` case whose replaced value converts but fails
a registered validator, asserting the usage error and no handler run
(`llr_8_parse.32` / `.34`: "under `Last_Wins` replace all values of earlier
occurrences while still converting **and validating** the replaced values").
The strengthened test FAILS against the current code: the replaced value is
converted but never validated.

Evidence (unchanged library code):
- `aclida-cli-commands-root_command.adb:4459-4464` — a later `Last_Wins`
  occurrence calls `Args.Reset (Reg_Arg.all)`, discarding the earlier values.
- `aclida-cli-arguments.adb:301-304` — `Add_Value_From_String` appends only.
- `aclida-cli-commands-root_command.adb:6486-6496` — the only validator call,
  `Args.Validate (Reg_Arg)`, runs once on the surviving values, after the reset;
  the discarded occurrence is never validated.

Run captured (standard backend):
`FAIL Option arity per occurrence & required options (FUNC-PARSE-024/026) : 025-AC23: Last_Wins validates a replaced, converted value`
`    a replaced Last_Wins value that fails a validator is a usage error`
`    at aclida_option_arity_tests.adb:816`

The failing test verbatim (not committed):

```ada
   --  Custom validator: a count above 100 is rejected even when the value
   --  converts to a valid integer.
   function Reject_Above_Hundred (Value : Count_Value) return Aclida.CLI.Types.Validation_Result is
   begin
      if Value > 100 then
         return Aclida.CLI.Types.Validation_Failure (To_String_Type ("count must be at most 100"));
      end if;
      return Aclida.CLI.Types.Validation_Success;
   end Reject_Above_Hundred;

   --  AC23: under Last_Wins a replaced occurrence is still validated
   --  (llr_8_parse.32/.34): the first value converts but fails a validator.
   --  @relation(FUNC-PARSE-024) @relation(FUNC-PARSE-025)
   procedure Test_Last_Wins_Validates_Replaced_Value (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_8_parse.32 llr_8_parse.34
      pragma Unreferenced (T);
      App   : constant Root.Root_Command_Access := New_App;
      Count : constant Args.Argument_Access :=
        Int_Args.Create_Option (Long_Name => +"count", Description => +"count", Occurrences => Occ.Last_Wins);
   begin
      Int_Args.Add_Validator (Count, Reject_Above_Hundred'Access);
      Root.Add_Option (App, Count);
      --  The replaced occurrence (500) converts to a valid integer but must
      --  fail the validator; the surviving occurrence (5) passes.
      Assert
        (Root.Run (App, Argv ("--count 500 --count 5")) = Root.Exit_Usage_Error,
         "a replaced Last_Wins value that fails a validator is a usage error");
      Assert (No_Handler_Ran, "no handler may run when a replaced value fails validation");
   end Test_Last_Wins_Validates_Replaced_Value;
```

(`with Aclida.CLI.Types;` and the `Add_Routine` registration were also removed
with the test so the suite stays green.)

## Per item

### T3-C3 (sol:F1) — `Strict_Error` two-origin conflict returns no value

File: `libs/cli/tests/src/aclida_conflict_resolution_tests.adb` / `.ads`.
- Added `Test_Strict_Error_Multi_Level_Conflict` (registered in `Suite`):
  same option name at root and leaf origins, `Ctx.Get_Option (…, Opt.Strict_Error)`,
  assert `not Ctx.Has_Value (Result)`.
- `--@covers llr_8_parse.6` (conflict resolution incl. strict error mode).
- Detects the defect: removing the `Conflict` branch in
  `aclida-cli-context.adb:177-185` (return `No_Option` on differing origins)
  would make the test fail, because it would return one of the two values.

### T3-N1 (sol:F3) — exact lengths and root-to-leaf order

Files: `aclida_conflict_resolution_tests.adb`, `aclida_execution_context_narrow_tests.adb`.
- Rewritten `Test_Context_Get_Option_Chain` (`--@covers llr_8_parse.6`):
  fixtures inserted in **reverse level order** (leaf first, root second);
  assert exact length `= 2` and `chain[1] = "root-value"`,
  `chain[2] = "leaf-value"`.
- Rewritten `Test_Merge_Values_Combines` (`--@covers llr_8_parse.6`):
  reverse insertion, exact length `= 2`, exact ordered values.
- Rewritten `Test_Level_Aware_Get_Option_Chain_Returns_Values`
  (`--@covers` unchanged: FUNC-ECN-011 relation banner): exact length `= 1`
  and `Values[1] = "json"`.
- Detects the defect: `Get_Option_Chain` reversing, duplicating or dropping
  entries (`aclida-cli-context.adb:271-300`) now fails on the element checks,
  not only on a lower-bound length.

### T3-N2 (sol:F4) — `Last_Wins` validates replaced values

STOPPED — CODE DEFECT, see above. No change committed in
`aclida_option_arity_tests.adb`.

### T3-N3 (sol:F6) — UTF-8 `Run` returns success and runs exactly one handler

File: `libs/cli/tests/src/aclida_utf8_argv_tests.adb`.
- Replaced the no-op `Null_Handler` with a counting `Spy_Handler` and a
  package-level `Handler_Invocations`; each test resets it before `Root.Run`.
- All three tests (`Test_Option_Value_Non_ASCII`,
  `Test_Attached_Option_Value_Non_ASCII`,
  `Test_Positional_After_Delimiter_Non_ASCII`) now assert
  `Code = Root.Exit_Success` and `Handler_Invocations = 1`.
- `--@covers` unchanged: the three routines still carry
  `--@covers none: TAG-GAP, no requirement cited by the legacy test`; no
  retag was in scope for this batch.
- Detects the defect: a backend that binds `café` but then returns a
  non-success exit or skips the handler (e.g. an encoding failure after
  binding) now fails; previously `pragma Unreferenced (Code)` discarded it.

### T3-N4 (terra:F3) — `Test_Parser_Error_Recovery` asserts and is retagged

File: `libs/cli/tests/src/aclida_integration_tests.adb`.
- Rewritten `Test_Parser_Error_Recovery`, retagged from `llr_12_help.3`
  (unrelated help-customization) to `--@covers llr_8_parse.1` (tokenization):
  `"---invalid"` (third character a dash) is not a long-option token, so the
  parse succeeds, the tree holds exactly one positional, and its value is the
  original word.
- Detects the defect: a lexer/parser that dropped the malformed word, treated
  it as an option error, or changed its text now fails the three assertions.

## Files changed

- `libs/cli/tests/src/aclida_conflict_resolution_tests.adb` / `.ads`
- `libs/cli/tests/src/aclida_execution_context_narrow_tests.adb`
- `libs/cli/tests/src/aclida_utf8_argv_tests.adb`
- `libs/cli/tests/src/aclida_integration_tests.adb`

No library code, no requirement, no doc change.

## Gate (raw counts)

1. `cd libs/cli/tests && alr build` — rc 0; no error; no new warning in the
   touched files (only pre-existing warnings: redundant with-clause
   `aclida_execution_context_narrow_tests.adb:23`, anonymous access allocator
   `aclida_utf8_argv_tests.adb:187`, and the pre-existing `aclida_integration_tests.adb`
   ones outside the changed routine).
2. `gmake test` — rc 0.
   - cli: `Total Tests Run: 2056 / Successful: 2056 / Failed Assertions: 0 / Unexpected Errors: 0`
   - docgen: `311 / 311 / 0 / 0`; style: `182 / 182 / 0 / 0`; reflow: `87 / 87 / 0 / 0`;
     terminal: `90 / 90 / 0 / 0`; layout: `28 / 28 / 0 / 0`.
3. `libs/cli/tests/scripts/run-all-backends.sh` (ALL FIVE) — rc 0:
   `ok standard`, `ok wide_string`, `ok wide_wide_string`, `ok vss`,
   `ok uxstring`; each backend `2056 tests passed`, `Failed Assertions: 0`,
   `Unexpected Errors: 0`.
4. `gmake trace-check` — rc 0: `52 file(s): 0 error(s), 0 warning(s)`.

---

# W3-RC2 — human decisions A28 (code fix) + A31 (RC-R1 retag)

On top of `5243913` (`track2/w3-rc`).

## A28 — library fix: validate the replaced `Last_Wins` values before the reset

Decision A28 authorizes a library change for this item only, because the
stopped N2 test exposed a real defect
(`llr_8_parse.32`/`.34`: a replaced value is "discarded but still converted
and validated").

### Library diff summary (`libs/cli/src/aclida-cli-commands-root_command.adb`)

In `Sync_AST_To_Handles`, the `Last_Wins` branch of Step 7.4 now runs
`Args.Validate (Reg_Arg)` on the values accumulated by the earlier occurrence
**before** `Args.Reset (Reg_Arg.all)` discards them. A `Constraint_Error`
(the validation-failure signal already used by Step 7.6d) is turned into the
same `invalid-value` diagnostic via `Point_At_Argument (Root_Cmd, D, Target)`,
appended to `Diags` — so the run ends with the usage error and no handler
runs. No other policy branch, no conversion-failure path and no diagnostic
format was touched; `Args.Validate` is a no-op on empty typed vectors, so a
replaced occurrence that failed conversion behaves exactly as before.

```diff
                               when Aclida.CLI.Occurrences.Last_Wins  =>
                                  --  A later occurrence replaces every earlier
-                                 --  value (dispatching reset clears typed
+                                 --  value: validate the replaced values first
+                                 --  (llr_8_parse.32/.34, FUNC-PARSE-025), then
+                                 --  reset (dispatching reset clears typed
                                  --  vectors and flag state).
+                                 begin
+                                    Args.Validate (Reg_Arg);
+                                 exception
+                                    when E : Constraint_Error =>
+                                       declare
+                                          D : Diag.Diagnostic := Diag.Error ("invalid-value", Message_Of (E));
+                                       begin
+                                          Point_At_Argument (Root_Cmd, D, Target);
+                                          Diag.Append (Diags, D);
+                                       end;
+                                 end;
                                  Args.Reset (Reg_Arg.all);
```

### Red → green evidence

The previously excluded test `Test_Last_Wins_Validates_Replaced_Value`
(`--@covers llr_8_parse.32 llr_8_parse.34`, `libs/cli/tests/src/aclida_option_arity_tests.adb`)
is now committed verbatim and registered.

- Before the fix (W3-RC, standard backend):
  `Total Tests Run: 2057 / Successful: 2056 / Failed Assertions: 1 / Unexpected Errors: 0`

  ```
  FAIL Option arity per occurrence & required options (FUNC-PARSE-024/026) : 025-AC23: Last_Wins validates a replaced, converted value
      a replaced Last_Wins value that fails a validator is a usage error
      at aclida_option_arity_tests.adb:816
  ```

- After the fix (W3-RC2, standard backend):
  `Total Tests Run: 2057 / Successful: 2057 / Failed Assertions: 0 / Unexpected Errors: 0`,
  with `OK Option arity per occurrence & required options (FUNC-PARSE-024/026) : 025-AC23: Last_Wins validates a replaced, converted value`.

## A31 / RC-R1 — `Test_Parser_Error_Recovery` retagged as an untraced regression

The assertions are unchanged; the routine now carries the requested untraced
tag instead of `llr_8_parse.1`:

```ada
      --@covers none: TAG-GAP (---invalid classification not specified by any requirement; pins current lexer behavior)
```

## W3-RC2 gate (raw counts)

1. `cd libs/cli && alr build` and `alr build --release` — both rc 0; the only
   warning in either log is the pre-existing `shared.gpr:3 warning: there are
   no sources of language "Ada"`, i.e. no compiler message from the changed
   sources.
2. `gmake test` — rc 0: cli `2057/2057` 0 failed 0 errors; docgen `311/311`;
   style `182/182`; reflow `87/87`; terminal `90/90`; layout `28/28` (all 0
   failed / 0 errors).
3. `libs/cli/tests/scripts/run-all-backends.sh` (ALL FIVE) — rc 0:
   `ok standard`, `ok wide_string`, `ok wide_wide_string`, `ok vss`,
   `ok uxstring`; each backend `2057 tests passed`, `Failed Assertions: 0`,
   `Unexpected Errors: 0`.
4. `TERM=dumb tools/run_e2e.sh` — rc 0, all example/docgen e2e scenarios `ok`
   (28 lines: 25 cli examples + reflow + style + docgen).
5. `gmake trace-check` — rc 0: `52 file(s): 0 error(s), 0 warning(s)`
   (`test_inventory.json: 126 packages, 2610 checks`).
6. `gmake format && git diff --exit-code` — rc 0, no diff after the committed
   tree was formatted (the formatter also normalised three W3-RC lines; they
   are included in this commit).

---

# W3-RC3 — refactor: validation returns an explicit result (A34)

On top of `ba2845a` (`track2/w3-rc`).

## New `Validate` shape

`Validate` is no longer a procedure that raises `Constraint_Error` on a
validation failure. The abstract operation of `Aclida.CLI.Arguments` and every
override now return `Aclida.CLI.Types.Validation_Result`
(`Validation_Success` / `Validation_Failure (Message)`); the dependency graph
allows the reuse — `Aclida.CLI.Types` depends only on `Aclida.Errors`,
`Aclida.Results` and `String_Types`, so `Aclida.CLI.Arguments` can `with` it
with no cycle.

```ada
--  Aclida.CLI.Arguments
function Validate (Argument_Instance : access Abstract_Argument)
  return Aclida.CLI.Types.Validation_Result is abstract;
```

Every typed override returns the **first** failing value's result (its message
is `Validation_Failed_Message (Get_Message (Get_Error (Result)))`, identical to
the old exception text) and `Validation_Success` when the argument is clean.
The strings override also consumes the built-in constraint check, which is now
`function Check_String_Constraints (...) return Validation_Result` instead of
ten `raise Constraint_Error` sites. No caller catches anything: a genuinely
unexpected exception from a user validator still propagates. The conversion
channel (`Add_Value_From_String`, Track 3 X3) is untouched.

Both library call sites consume the result and keep the exact diagnostic
(text, `invalid-value` code, pointing):
- Step 7.4 `Last_Wins`, now guarded by `if not Run_Conversion_Failed (Target)`
  (RC2-001);
- Step 7.6d, unchanged guard, now reads the message from the result with
  `Aclida.Errors.Get_Message (Aclida.CLI.Types.Validation_Results.Get_Error (V_Result))`.

## Units changed

Library (`libs/cli/src/`):
- `aclida-cli-arguments.ads`, `aclida-cli-arguments.adb` — abstract + `Argument`
  + `Flag` `Validate` return the result; added `with Aclida.CLI.Types;`.
- `aclida-cli-commands-root_command.adb` — both call sites consume the result;
  added `with Aclida.CLI.Types;`.
- `aclida-cli-types-constrained-{integers,floats,fixed_point,modular,enumerations}.ads/.adb`
  — declarations and bodies: `function Validate (...) return Validation_Result`.
- `aclida-cli-types-constrained-strings.ads/.adb` — same, plus
  `Check_String_Constraints` converted to a result-returning function; dropped
  the now-unused `with Aclida.Errors;`.

Tests (`libs/cli/tests/src/`):
- `aclida_types_constrained_{integers,floats,fixed_point,modular,enumerations,strings}_tests.adb`
  — the `Constraint_Error` catches become result checks
  (`Validation_Results.Is_Failure`); in strings the helpers become
  `Validation_Fails` (renamed from `Validation_Raises`) and
  `Validation_Error_Message` reads the result's message.
- `aclida_i18n_tests.adb` — `Validate_Raised_Message` becomes
  `Validate_Failure_Message`; the golden string is unchanged.
- `aclida_option_arity_tests.adb` — new RC2-001 regression test and RC2-003
  positive test (below).

Docs: `docs/features.md` — migration note for the `Validate` signature change
(Track 2 A34). No LLR/ADR amendment was needed: `llr_9_val.yaml` already states
"Failures are result values, never exceptions used for control flow (CONOPS
§7.1)", and no LLR or ADR described `Validate` as raising.

## New tests and red → green evidence

- **RC2-003 positive** — `Test_Last_Wins_Positive_Custom_Validator`
  (`--@covers llr_8_parse.32 llr_8_parse.34`): `--count 100 --count 5` with
  `Reject_Above_Hundred` → `Assert_Ok` (`Exit_Success`, no arity/required
  error), `Root_Ran` true (handler ran), `Validator_Invocations >= 1`.
  Passes on the refactored tree.
- **RC2-001 regression** — `Test_Last_Wins_Conversion_Failure_Skips_Validation`
  (`--@covers llr_8_parse.32 llr_8_parse.34`): a multi-value `Last_Wins`
  option whose earlier occurrence has the validator-rejected 500 AND the
  conversion-failed `abc`; the test asserts usage error, no handler, and
  `Validator_Invocations = 0` (the replaced value is not re-validated).
  Red (guard temporarily replaced by `if Target >= 1 then`, then restored):
  `Total Tests Run: 2059 / Successful: 2058 / Failed Assertions: 1`,
  `FAIL … RC2-001: a conversion-failed replaced value is not re-validated …
  at aclida_option_arity_tests.adb:876`.
  Green (guard restored): `2059 / 2059 / 0 / 0`.

## W3-RC3 gate (raw counts)

1. `cd libs/cli && alr build` and `alr build --release` — both rc 0; no
   compiler message from the changed sources (only the pre-existing
   `shared.gpr` warning).
2. Every library crate and example builds: `gmake test` rc 0
   (cli `2059/2059`, docgen `311/311`, style `182/182`, reflow `87/87`,
   terminal `90/90`, layout `28/28`, all 0 failed / 0 errors);
   `TERM=dumb tools/run_e2e.sh` rc 0 builds and runs all 28 example/docgen
   scenarios.
3. `libs/cli/tests/scripts/run-all-backends.sh` (ALL FIVE) — rc 0:
   `ok standard`, `ok wide_string`, `ok wide_wide_string`, `ok vss`,
   `ok uxstring`; each backend `2059 tests passed`, `Failed Assertions: 0`,
   `Unexpected Errors: 0`.
4. `TERM=dumb tools/run_e2e.sh` — rc 0 with **no golden change** (no new
   modified/untracked file outside the intended edits after the run).
5. `gmake validate-reqs` — rc 0: `violations: 0`. `gmake trace-check` — rc 0:
   `52 file(s): 0 error(s), 0 warning(s)` (`test_inventory.json: 126 packages,
   2612 checks`).
6. `gmake format && git diff --exit-code` — rc 0, no diff on the committed
   tree (the formatter normalised the new call sites before the commit).
7. `tools/prove.sh cli -- -k --mode=flow` — rc 1 (the known KI-039 legality
   errors). Error set vs `ba2845a`: **not grown** — 1303 error lines on both
   sides; normalised sets differ only by a one-line shift of the same two
   `aclida-cli-commands-root_command.adb` instantiation errors (line 77 → 78,
   caused by the added `with Aclida.CLI.Types;`). No `pragma Assume`, no
   suppressed check.

## W3-RC3-001 (P2 follow-up)

The migrated non-string typed-validator failure tests in
`aclida_types_constrained_{integers,floats,fixed_point,modular,enumerations}_tests.adb`
no longer assert only `Is_Failure`. Each now stores the result, asserts
`Validation_Results.Is_Failure (Result)`, and asserts the preserved message
`Aclida.Errors.Get_Message (Validation_Results.Get_Error (Result))` equals the
validator's expected text (`Validation_Failed_Message` is identity in these
typed packages): `Test_Custom_Validator_Failure` in floats/fixed_point/modular/
enumerations, and in the integer suite `Test_Custom_Validator_Failure`
(first validator), `Test_Multiple_Validators` (one first-validator failure and
one later-validator failure: `Port 8080 is reserved for development`) and
`Test_Type_Validator` (type-level validator). Gate: tests build; `gmake test`
cli `2059/2059` 0 failed / 0 errors; `run-all-backends.sh uxstring
wide_wide_string` `2059 tests passed` each, 0 failed / 0 errors; `gmake
trace-check` `52 file(s): 0 error(s), 0 warning(s)` (2612 checks);
`gmake format && git diff --exit-code` clean.
