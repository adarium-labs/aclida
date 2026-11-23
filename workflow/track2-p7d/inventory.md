# KI-048 P7d: inventory of the non-exempted gnatcov violations

Lot: P7d-1 (tests only, no change under `libs/*/src`).

- Measured before the lot: `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` at HEAD `3ded8c76`.
- Measured after the lot: same command at HEAD `2e8b4701` (test commits up to there), reports under `reports/coverage/xml`.
- A violation is one `<message kind="violation">` in a file's gnatcov XML. The XML has no column data, so each row
  names the enclosing statement or decision line; the snippet is the first source line of that element.

Classes:
- **REACHABLE**: a test calling the public API drives the branch. The row names the LLR that the test asserts. The test is closed (see the test legend).
- **NO LLR**: reachable, but no LLR states the behaviour. No test is written; the human decides.
- **UNREACHABLE**: the code makes the branch impossible. The proposed disposition follows the SPARK rule (design out by a precondition, a subtype, a proved invariant, or a ghost function; no Assume, clamp or defensive guard). **To decide by the human.**

## Summary

| File | Baseline (`tools/coverage_baseline.json`) | Before lot | After lot | Closed | Remaining after lot |
|---|---|---|---|---|---|
| `aclida-cli-commands-root_command.adb` | 430 | 501 (XML extraction; brief said 499) | 499 | 2 (side effect; not targeted) | 499: see § root_command |
| `aclida-cli-execution_machine.adb` | 0 (not in baseline) | 12 | 3 | 9 | 2 UNREACHABLE, 1 NO LLR |
| `aclida-cli-execution_machine.ads` | 0 (not in baseline) | 5 | 2 | 3 | 2 NO LLR |
| `aclida-cli-hooks.adb` | 13 | 18 | 11 | 7 | 3 UNREACHABLE, 8 SPEC CONFLICT |
| `aclida-cli-validation-typed_constraints.adb` | 24 | 27 | 4 | 23 | 4 NO LLR |
| `aclida-cli-i18n-call_sites.adb` | 0 (not in baseline) | 1 | 0 | 1 | none |

Totals for the five small files: 43 REACHABLE violations closed (9 + 3 + 7 + 23 + 1); 20 remain, all classified above.

Other `libs/cli` files that grew against the baseline (key absent, so read as 0): `aclida-cli-recording.adb` 0 → 1 and
`aclida-cli-translator_failure.adb` 0 → 4. This lot changed no source and tests only add executed obligations, so these
violations were already present before the lot. They are an existing ratchet gap for the human to review; this lot does not touch them.

Test legend (test names in `libs/cli/tests/src/`):
- i18n: `Test_Contain_Bounds_Redacted_Expansion` (`aclida_i18n_failure_tests.adb`).
- hooks (`aclida_cli_hooks_tests.adb`): `Test_Legacy_Pre_Exit_Request_Short_Circuits`, `Test_On_Initialize_Rejection_Names_Point`, `Test_Validation_Failure_Event_Warns_With_Point`, `Test_Event_Error_Without_Message_Warns_With_Point`, `Test_Event_Errors_Run_Every_Hook`, `Test_Global_Registration_Needs_Point_And_Unscoped`.
- machine (`aclida_execution_machine_tests.adb`): `Test_Failure_Predicates_Truth_Table`, `Test_Stale_Generation_In_Same_Frame_Is_Not_Live`, `Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit`, `Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error`, `Test_Post_Hook_Error_After_Predicate_Raise_Keeps_Outcome`, `Test_Pre_Hook_Exit_Request_Is_Success`, `Test_Chain_End_After_Failure_Freezes_Exit`, `Test_Rejection_On_Error_State_Records_No_Text`.
- typed (`aclida_typed_constraints_tests.adb`): `Test_Boolean_Comparisons_On_Present_Option`, `Test_Outcome_Le_Ge_Ne_On_Present_Option`, `Test_Range_Evaluation_Bounds`. `Test_Conversion_Failure_Is_Unknown` (synthetic callbacks) is replaced by `Test_Range_Conversion_Blocks` (`aclida_constraint_diagnostics_tests.adb`, end-to-end). The absent-option rows are closed by `Test_Range_Rule_Presence_Sources` (`aclida_constraint_diagnostics_tests.adb`, end-to-end: CLI, environment, configuration provider, default); `Test_Requires_Presence_Sources` (same file) completes `llr_9_val.4` with its relationship example.

Commits of the lot: `10c3ad52` (i18n), `c4fddc52` and `0008db5b` (hooks), `edd86054` (machine), `a6bc3388` (typed), `01f07831` and `2e8b4701` (closing fixes).

Test-suite count: 2742 before, 2762 after (standard backend, 0 failed assertions).

## aclida-cli-i18n-call_sites.adb (1 → 0)

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| 46 | DECISION, FALSE never | `(if Length (Whole) <= Limit then Whole else Slice (Whole, 1, Limit))` | REACHABLE, closed | `llr_16_i18n.10` (observer text bounded to 200). GNAT caps `Exception_Message` at 200 (`s-parame.ads`: `Default_Exception_Msg_Max_Length = 200`), so a plain `raise` never reaches the `Slice`. Redaction of a registered sensitive value expands the text past 200; test `Test_Contain_Bounds_Redacted_Expansion`. |

Side note for the human: `Test_Fallback_Observer_Message_Is_Bounded` (`aclida_i18n_failure_tests.adb`) asserts length 200 for a 300-character raise. It passes because of the GNAT runtime cap, not the framework bound.

## aclida-cli-hooks.adb (18 → 11)

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| 179 | CONDITION, MC/DC | `Ctx.Has_Error (Context) or else Ctx.Should_Exit (Context)` | REACHABLE, closed | `llr_1_cmd.4` (legacy pre and post hooks around the handler) and `llr_1_cmd.44` (exit request with no failure is a success). `Test_Legacy_Pre_Exit_Request_Short_Circuits` asserts the pre/handler/post order, then that the exit request skips the handler and the run is a success with the requested `Execution_Result` code. It does not cover `llr_7_exit_codes.13` (propagation through `Root_Command.Run` to process termination; review-verified) nor `llr_3_hooks.4` (named hooks' `Hook_Result`). |
| 208 | STATEMENT | `return "On_Initialize";` | REACHABLE, closed | `llr_3_hooks.4` (the generic diagnostic names the point). `Test_On_Initialize_Rejection_Names_Point`. |
| 220 | STATEMENT | `return "On_Validation_Failure";` | REACHABLE, closed | `llr_3_hooks.12` (the event warning names the point; `.4` is the rejection diagnostic of lifecycle points and is not claimed). `Test_Validation_Failure_Event_Warns_With_Point`. |
| 223 | STATEMENT | `return "On_Command_Not_Found";` | REACHABLE, closed | `llr_3_hooks.12` (the event warning names the point; `.4` is not claimed). `Test_Event_Error_Without_Message_Warns_With_Point`. |
| 348 | DECISION, TRUE never | `Hook_Handle.Is_Null (E.Hook) and then ...` (all three handles null) | UNREACHABLE | Every `Register_*_In_Vector` sets exactly one non-null handle (`aclida-cli-hooks.adb:80-130`). Proposal: make the all-null entry impossible at insertion (a precondition on `Insert_Hook_Entry`, or a record invariant), then drop the skip. **To decide by the human.** |
| 352 | STATEMENT | `goto Continue;` | UNREACHABLE | As 348. |
| 382 | DECISION, TRUE never | `Length (Error_Msg) = 0` (lifecycle Error) | SPEC CONFLICT | `Rejection_Text` (l.287) already falls back to `Default_Hook_Error_Message`, which is never empty under the identity translator. The branch runs only if a translator returns `""` for `a hook stopped the run at {0}`. That conflicts: `llr_3_hooks.4` says a diagnostic is always printed; `llr_16_i18n.3` says a translation renders verbatim. Proposal: move the empty-to-default rule into the SPARK_Mode Off `Default_Hook_Error_Message` and drop the four call-site guards. **To decide by the human.** |
| 383 | STATEMENT | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | SPEC CONFLICT | As 382. |
| 393 | DECISION, TRUE never | `Length (Error_Msg) = 0` (lifecycle Short_Circuit) | SPEC CONFLICT | As 382. |
| 394 | STATEMENT | as 383 | SPEC CONFLICT | As 382. |
| 404 | CONDITION, MC/DC | `Result = Hook_Error and then Outcome = Outcome_Continue` (event) | REACHABLE, closed | `llr_3_hooks.12`. `Test_Event_Errors_Run_Every_Hook`. |
| 407 | DECISION, TRUE never | `Length (Error_Msg) = 0` (event Error) | SPEC CONFLICT | As 382. |
| 408 | STATEMENT | as 383 | SPEC CONFLICT | As 382. |
| 417 | DECISION, TRUE never | `Length (Error_Msg) = 0` (guaranteed Error) | SPEC CONFLICT | As 382. |
| 418 | STATEMENT | as 383 | SPEC CONFLICT | As 382. |
| 456 (C1, C2) | CONDITION, MC/DC | `E.Hook_Point = Hook_Point`; `E.Command_Id = Cmd.No_Command` | REACHABLE, closed | `llr_3_hooks.13`. `Test_Global_Registration_Needs_Point_And_Unscoped`. |
| 456 (C3) | CONDITION, MC/DC | `not Hook_Handle.Is_Null (E.Hook)` | UNREACHABLE | `Hook_Procedure` is a `not null access procedure` (`libs/cli/src/aclida-cli-hook_handle-callbacks.ads:42-43`, used by `hooks.ads:252`), so `Hook = null` is impossible and `Handle` is non-null. `E.Hook = Handle` then implies `not Is_Null (E.Hook)`, so C3 cannot vary independently. Disposition: drop the redundant clause in the P7e design-out lot. No contract change. **To decide by the human.** |

## aclida-cli-execution_machine.adb (12 → 3) and .ads (5 → 2)

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| .adb 37 | DECISION, TRUE never | `Has_Failure (Status)` in `Apply_Set_Error` | REACHABLE, closed | `llr_1_cmd.32` (raise with no error recorded and exit code 5: the code is kept, the raise recorded as an error). `Test_Predicate_Raise_Keeps_Recorded_Text_And_Exit`. |
| .adb 38 | DECISION (MC/DC), `or else` | `Status.Message_Recorded or else Text_Present` | REACHABLE, exercised, NO EM-LEVEL LLR | Exercised by `Test_Rejection_On_Error_State_Records_No_Text` (three cases: recorded and no text; no recorded and a text; neither), which cites only `llr_1_cmd.31` (prerequisite error, no pre-handler hook). The recorded-text rule is stated only at `Run` level (`llr_1_cmd.22`, rejection text after "; "), which this machine-level test does not verify, so it is not claimed. **To decide by the human**: an execution-machine LLR for the recorded-text bookkeeping, or an end-to-end test of that `llr_1_cmd.22` clause. |
| .adb 64 | DECISION, TRUE never | `Has_Failure (Status)` in `Apply_Record_Failure` | REACHABLE, closed | `llr_1_cmd.32` (raise with no error recorded and exit code 0: callback error, code 3; post-handler hooks selected). `Test_Predicate_Raise_On_Recorded_Text_Is_Callback_Error`. |
| .adb 65 | DECISION, FALSE never | `Status.Message_Recorded or else Text_Present` in `Apply_Record_Failure` | UNREACHABLE | `Apply_Record_Failure` is reached only from `Record_Raised (Callback_Error)`, which needs `Raised_Outcome = Callback_Error`: no error recorded, exit 0. Under `Has_Failure` that leaves `Message_Recorded = True`, so the `or else` is always True. Proposal: make the callback path state that the text is already recorded (remove the arm). **To decide by the human.** |
| .adb 233 | STATEMENT | `Emit_Hooks (Run, Point_Pre_Handler, Act);` in the `Stage_Pre_Hooks` arm of `Next` | UNREACHABLE | Stage `Stage_Pre_Hooks` with `Wait = Ready` never occurs: `Next` enters it and emits the hooks in one step (l.227-229); `Report_Hooks` always leaves it. Proposal: state this as a precondition of `Next` and remove the arm. **To decide by the human.** |
| .adb 301-303 | DECISION and STATEMENTS | Pre-hook Continue with `Should_Exit` | REACHABLE, closed | `llr_1_cmd.44`. `Test_Pre_Hook_Exit_Request_Is_Success`. |
| .adb 312 | CONDITION, MC/DC | `(Outcome = Hook_Error or else Outcome = Hook_Rejected_After_Failure) and then Run.Mw_Raised` | REACHABLE, closed | `llr_1_cmd.32`. `Test_Post_Hook_Error_After_Predicate_Raise_Keeps_Outcome`. |
| .adb 404 | CONDITION, MC/DC | `Run.Chain_Handler and then Run.Entered = Run.Chain_Count` in `Chain_Next` | NO LLR | Reached only by `Chain_Next` with the live token of the running handler frame. The driver gives the handler no continuation, and no LLR states the case. Not written. |
| .adb 414-415 | DECISION and STATEMENT | `Freeze_Due (Run, Caller)` at chain end | REACHABLE, closed | `llr_1_cmd.34`. `Test_Chain_End_After_Failure_Freezes_Exit`. |
| .ads 112 | CONDITION, MC/DC | `Status.Phase = Phase_Error or else Status.Message_Recorded` (`Has_Failure`) | REACHABLE, closed | `llr_1_cmd.34`. `Test_Failure_Predicates_Truth_Table`: the freeze flag comes from the machine (a Next with and without a recorded failure); the indication holds for the error phase alone and for a recorded message alone, not for a clean status. The in-hook operand of `Failure_Frozen` is not claimed (no execution-machine LLR states it). |
| .ads 116 | STATEMENT | `Has_Failure (Status) and then (In_Hook or else Frozen)` (`Failure_Frozen`) | REACHABLE, closed | `llr_1_cmd.34`. `Test_Failure_Predicates_Truth_Table`. |
| .ads 241 | DECISION, FALSE never | `F < Run.Entered` in `Well_Formed` | NO LLR | `Well_Formed` is the chain invariant, used only in contracts; no LLR states it. Proposal: make it a ghost function (proof-only). **To decide by the human.** |
| .ads 243 | DECISION, FALSE never | `Run.Raised` in `Well_Formed` | NO LLR | As 241. |
| .ads 248 | CONDITION, MC/DC | `Continuation.Frame = Run.Activation and then Continuation.Gen = Run.Gens (...)` (`Is_Live`) | REACHABLE, closed | `llr_1_cmd.26`. `Test_Stale_Generation_In_Same_Frame_Is_Not_Live`: a token of an earlier chain's frame 1 is not live while frame 1 is active again. |

## aclida-cli-validation-typed_constraints.adb (27 → 4)

The file is a generic body: each row is counted across the instances (Integer, Float, Fixed, Modular, Enumeration).

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| 49 | DECISION, TRUE never | `not Has_Typed_Value (Option_Ref)` in `Try_Get_Value` | NO LLR | Present without a typed value. Possible only for a value never converted, which the Boolean `Evaluate` does not guard with `Conversion_Failed`. No LLR says what the Boolean path does there. **To decide by the human.** |
| 50 | STATEMENT | `Present := False;` | NO LLR | As 49. |
| 51 | STATEMENT | `return;` | NO LLR | As 49. |
| 74, 80, 82, 85, 88, 91, 94, 97 | DECISION and STATEMENTS | Boolean `Evaluate`, comparison, present option | REACHABLE, closed | `llr_9_val.12`. `Test_Boolean_Comparisons_On_Present_Option`. |
| 115 | CONDITION, MC/DC | `Conversion_Failed /= null and then Conversion_Failed (Self.Option_Ref)` (comparison `Evaluate_Outcome`) | PARTLY REACHABLE | `llr_9_val.17`, end-to-end through `Root_Command`: `Test_Value_Comparison_Conversion_Blocks` (`--age not-a-number`, second operand True) and the comparison rules run on converted values (second operand False). The first operand (`Conversion_Failed = null`) is not reachable through `Root_Command`: `Typed_Rules` always passes the callback it receives from the validation pass. The synthetic test that passed callbacks by hand (`Test_Conversion_Failure_Is_Unknown`) is removed. **To decide by the human** (P7e design-out: a not-null callback). Not re-measured with gnatcov in this fix. |
| 129, 135, 141 | STATEMENTS | `Evaluate_Outcome` for `<=`, `>=`, `/=` | REACHABLE, closed | `llr_9_val.12`. `Test_Outcome_Le_Ge_Ne_On_Present_Option`. |
| 186, 187, 189, 190, 191, 194 | STATEMENTS and CONDITION | range Boolean `Evaluate` (declarations, `Try_Get_Value`, presence, bounds) | REACHABLE, closed | `llr_9_val.12`: `Test_Range_Evaluation_Bounds` (186-189, 194). 190-191 (`not Present`) are reached at run time only through `Or_Condition.Collect_Involved` (root_command.adb 4572), which evaluates each side as a Boolean when a rule fails; `llr_9_val.4`: `Test_Range_Rule_Presence_Sources`, third block (a range under an `Or`, run with `--vip` and the default age). Reached by reading the call path, not re-measured with gnatcov in this fix. |
| 209, 210 | DECISION and STATEMENT | range `Evaluate_Outcome`, conversion failed | REACHABLE, closed | `llr_9_val.17`. `Test_Range_Conversion_Blocks` (`aclida_constraint_diagnostics_tests.adb`, through `Root_Command`): a range rule on a conversion-failed value blocks; on a converted value it fails without blocking. Not re-measured with gnatcov in this fix. |
| 214, 215 | DECISION and STATEMENT | range `Evaluate_Outcome`, absent option | REACHABLE, closed | `llr_9_val.4`. `Test_Range_Rule_Presence_Sources`: through `Root_Command`, a declared default (option, environment variable, and an option whose configuration provider does not set it) does not make the range rule fire; a CLI value, an environment value and a configuration-provider value do. The other clauses of `llr_9_val.4` are verified by `Test_Requires_Presence_Sources` (the "`--port` requires `--use-cache`" example: default, bound environment variable, configuration provider, CLI) and `Test_Default_Not_Present` (the Forbids example); error rendering is `llr_15_diagnostics.7`, not claimed. Not re-measured with gnatcov in this fix. |
| 219 | CONDITION, MC/DC | `Actual_Value >= Self.Min_Value and then Actual_Value <= Self.Max_Value` (range `Evaluate_Outcome`) | REACHABLE, closed | `llr_9_val.12`. `Test_Range_Evaluation_Bounds` (inside, below, above). |
| 322 | DECISION, FALSE never | `Is_Present (Self.Option_Ref)` in range `Collect_Involved` | NO LLR | Involvement of an absent option. `llr_15_diagnostics.7` says conditions report the arguments they involve; it does not say whether an absent option counts. **To decide by the human.** |

## aclida-cli-commands-root_command.adb (501 before → 499 after)

Not in this lot's scope (the tests did not target it; the hook tests execute two more of its paths). Full per-row analysis with group tables: `workflow/track2-p7d/root-command-inventory.md` (170 lines). Classification comes from reading the code, not from running tests; rows marked (?) there are medium confidence.

Totals: 499 rows in the post-lot XML. The pre-lot extraction gave 501 (the brief said 499; the difference is the lot's test side effect, not a source change). The sub-agent's analysis used the 501-row extraction and counted 370 REACHABLE and 131 UNREACHABLE.

### Unreachable families (proposed dispositions, to decide by the human)

| Family | Rows | Proposed disposition (SPARK way) |
|---|---|---|
| `Current_Root = null` guards | 34 | Pass the root through the run state as a not-null access, or a `Pre => Current_Root /= null` that `Run_Core` proves; delete `No_Root_Error`. |
| Provider-null guards | 7 | Make `Current_Shortcut_Provider` a not-null access set once by `Register_Builtin_Shortcut_Command`; delete `No_Provider_Error`. |
| `Max_Custom_Args` capacity else-branches | 12 | Public `Add_*` already carry `Pre => Has_Declaration_Capacity`; prove the builtin headroom with a ghost lemma or a `Pre`; delete the `if Count < Max` guards. |
| Spelling/shape conflict re-checks | 10 | Registration already rejects them through its precondition; remove the re-check. |
| `when others` defect handlers | 26 | Delete under the AoRTE claim, or keep one re-raise in a `SPARK_Mode Off` wrapper and exempt it there. Human decision. |
| Pre/type/index guards | 42 | Remove via Pre, subtype or a proved invariant. |

Notes: an existing Xcov exemption at lines 4057-4067 is not honoured by the TSV (rows 4064-4065 still appear). `Handle_Shortcut_List` uses a fixed 1024-row buffer: reachable by a test, but in conflict with AoRTE; the human may prefer to design it out.

### Proposed sub-lot split (P7d-2, by subprogram region)

| Sub-lot | Lines | Subprograms | Reachable / unreachable |
|---|---|---|---|
| P7d-2a | 1-1170 | (start of file) | 32 / 12 |
| P7d-2b | 1171-2820 | | 25 / 32 |
| P7d-2c | 2821-2935 | `Handle_Shortcut_Add`, `Handle_Shortcut_Remove` | 27 / 6 |
| P7d-2d | 2936-3038 | `Handle_Shortcut_List` | 43 / 3 |
| P7d-2e | 3039-3960 | | 26 / 10 |
| P7d-2f | 4000-4530 | | 24 / 14 |
| P7d-2g | 4531-4900 | `Constraint_Diagnostic` | 27 / 0 |
| P7d-2h | 4901-5810 | | 26 / 6 |
| P7d-2i | 5811-6790 | | 21 / 2 |
| P7d-2j | 6791-7700 | `Builtin_Request_Exit`, first half of `Run_Core` | 31 / 5 |
| P7d-2k | 7701-8690 | second half of `Run_Core` | 35 / 6 |
| P7d-2l | 8691-9234 | | 19 / 16 |
| P7d-2m | 9235-9610 | | 26 / 10 |
| P7d-2n | 9611-10104 | | 8 / 9 |

Merges the agent suggests: 2c with 2d (70 reachable), 2m with 2n (34 reachable).

### No LLR (reachable, listed for the human)

`Options_Format_Config` and its validity check, `Get_Engine`, `Get_Path_String`, `Field_Loc`, `Typed_Name_Of`.

## Summary of decisions for the human

- UNREACHABLE dispositions: `execution_machine.adb` 65 and 233; `hooks.adb` 348, 352; `hooks.adb` 456-C3 (redundant clause, since `Hook_Procedure` is non-null; drop it in P7e); the root_command families above.
- SPEC CONFLICT: `hooks.adb` 382-418 (empty translation vs a guaranteed diagnostic).
- NO LLR: `execution_machine.adb` 404; `execution_machine.ads` 241, 243; `typed_constraints.adb` 49-51, 322; root_command's six helpers.
- Existing ratchet gap: `aclida-cli-recording.adb` and `aclida-cli-translator_failure.adb` are absent from the baseline.

## P7d-L1 result (2026-11-23)

Scope: requirements and tests only; no `libs/*/src` change, no exemption. Rows a)-c) of the 2026-11-22 decision.

| Row | Branch | Verdict | LLR (new) | Test | Closed |
|---|---|---|---|---|---|
| `execution_machine.adb` 38 | DECISION `Message_Recorded or else Text_Present` in `Apply_Set_Error` | REACHABLE (rejected prerequisite) | `llr_1_cmd.53` | `Test_Rejection_Records_Text_Flag` | yes. Asserts only the flag; `Test_Rejection_On_Error_State_Records_No_Text` keeps its uncited note. |
| `execution_machine.adb` 404 | CONDITION `Run.Chain_Handler and then Run.Entered = Run.Chain_Count` in `Chain_Next` | REACHABLE through the machine contract only: the live token of the running handler frame (`Is_Live`, `Chain_Next` precondition). The driver gives the handler no `Next` (`middleware_chain-callbacks.adb` `Run_Handler`: context only). | `llr_1_cmd.54` | `Test_Next_From_Running_Handler_Ends_Chain` | yes |
| `execution_machine.ads` 116 | `In_Hook` operand of `Failure_Frozen` (`Has_Failure and then (In_Hook or else Frozen)`) | REACHABLE: the machine's mirror of `Aclida.CLI.Context.Failure_Frozen`, which hooks reach through `Hooks` (`In_Hook` set around each hook). Machine-level statement, verified by the machine unit. | `llr_1_cmd.55` | `Test_Hook_Freezes_Recorded_Failure_Exit` | yes. The MC/DC pair with `Frozen` only is the existing truth table. |
| `typed_constraints.adb` 49-51 | `not Has_Typed_Value (Option_Ref)` in `Try_Get_Value` after `Is_Present` | REACHABLE through the public presence callback (`Condition_Interface`, caller-supplied `Is_Present`) that answers present for an argument with no typed value. Fix round 1 (Terra r1 P1) overturned the first "unreachable" reading, which only considered the root command's callback. | `llr_9_val.34` | `Test_Present_Without_Typed_Value_Is_Absent` (`aclida_typed_constraints_tests.adb`, public condition interface) | yes. Both paths asserted: Boolean `Evaluate` False; `Evaluate_Outcome` Condition_False without a conversion-failed callback or with one reporting no failure, Condition_Unknown with one reporting a failure (fix round 2); for every comparison and the range. |

**Reachability of 49-51 (revised in fix round 1).** The root-command path alone cannot reach it; the public callback can.
- `Try_Get_Value` returns early unless `Is_Present`. The only production instantiation is `root_command.adb` 8431, which passes `Rel_Is_Argument_Present` (`root_command.adb` 1320): `Args.Is_Set (Arg)` and the source is CLI, Environment or Configuration_Provider.
- Each typed kind defines `Is_Set` as typed values non-empty: integers (`.adb` 701, 773, 1086), enumerations (1029, 1112, 1394), fixed_point (699, 768, 1077), floats (721, 800, 1119), modular (648, 720, 1032), strings (1368, 1442, 2557).
- Each kind's `Has_Typed_Value` has the disjunct "typed values non-empty" first, so `Is_Set` implies `Has_Typed_Value`. Present therefore implies typed, and the branch cannot be entered.
- Public contract: `Condition_Interface` takes a caller-supplied `Is_Present`. A callback that answers present for an argument with no typed value reaches the guard. The guard is the Off-boundary check for that input (human decision, fix round 1). Covered by `llr_9_val.34`.
- P7e: keep the guard; it is not dead code.

**Gates.**

| # | Command | RC | Result |
|---|---|---|---|
| 1 | `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` | 0 | 2798 run, 0 failures, 0 unexpected errors (first lot). Fix round 1: 2799 run, 0 failures, 0 unexpected errors (BUILD_RC=0, RUN_RC=0). |
| 2 | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` | 0 | `ok` for uxstring, wide_wide_string, vss; `alire.toml` files restored |
| 3 | `gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli && gmake check-coverage ...` | 1 | ratchet: `execution_machine.adb` and `.ads` "grew 0 → 2" against `tools/coverage_baseline.json`, which has no entry for them. Before the lot the counts were 3 and 3, so the failure is inherited; the lot lowers both to 2. `root_command.adb` (430) and `typed_constraints.adb` (24) are not flagged. The two remaining `.adb` items are consistent with the out-of-scope 65 and 233 (not checked item by item: the xml gives no line numbers); the `.ads` items are presumably 241 and 243. No file grew. |
| 4 | `gmake validate-reqs` ; `gmake trace-check` | 0 ; 0 | 0 errors; migration map regenerated and committed with the LLRs |
| 5 | `git status`; `git log --oneline 0c674fcf..HEAD` | clean | see commits below |

**Commits.** `c04d1849` docs(requirements): add machine LLRs for the recorded-text flag, handler-frame Next and the hook freeze. `a62bc74b` test(cli): cover the machine's rejection text flag, handler-frame Next and the hook freeze.

**Fix round 1 (Terra r1 P1).** Row 49-51 is reachable through the public presence callback and is covered by `llr_9_val.34` and `Test_Present_Without_Typed_Value_Is_Absent` (2799 tests, 0 failures; `validate-reqs` and `trace-check` RC 0). `typed_constraints.adb` after the fix: 112/112 fully covered, down from 1 partial and 2 not covered; the ratchet no longer flags it. Still red: the two `execution_machine` ratchet entries (2 and 2, unchanged by this round). Commits: `88536e3b` docs(requirements) for `llr_9_val.34` with the regenerated map; `0e37c515` test(cli) for the test; this section's update is the next commit.

**Fix round 2 (Terra r2 P1).** `llr_9_val.34` said Condition_False for every present-without-typed-value argument, but `Evaluate_Outcome` reads the conversion-failed callback first (`typed_constraints.adb` ~115 comparison, ~209 range) and returns Condition_Unknown when it reports failure (consistent with `llr_9_val.17`); the Boolean `Evaluate` has no such callback. The LLR now scopes the outcome: Condition_False unless the callback reports a conversion failure for that argument, then Condition_Unknown; the Boolean evaluation stays False. The test header names the whole clause and the test adds the callback cases (no failure: False; failure: Unknown; comparison and range). `llr_1_cmd.53/.54/.55` and their tests re-read against `execution_machine.adb`: exact, unchanged. Gates: build RC 0, 2799 run, 0 failures, 0 unexpected; `validate-reqs` and `trace-check` RC 0.

**Open for the human.** The coverage ratchet needs a decision: either baseline the two `execution_machine` files, or keep the gate red until P7e.
