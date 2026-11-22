# KI-048 P7d: inventory of the non-exempted gnatcov violations

Lot: P7d-1 (tests only). Measured at HEAD `3ded8c76` with
`gmake all-coverage COVERAGE_CRATES=libs/cli/tests:aclida_cli` (XML 21:55).
Counts are the `kind="violation"` messages of each file's XML (one per
obligation). Rows give the enclosing statement or decision line, since the
XML carries no column data for messages.

Legend: REACHABLE = a public-API test drives the branch; the row names the LLR
whose behaviour the test asserts. NO LLR = reachable, but no LLR states the
behaviour, so no test is written (listed for the human). UNREACHABLE = the code
makes the branch impossible; the proposed disposition follows the SPARK rule
and is **to decide by the human**.

## Summary per file

| File | Baseline (main ratchet) | Measured (HEAD 3ded8c76) | REACHABLE (test in P7d-1) | NO LLR | UNREACHABLE (proposal) |
|---|---|---|---|---|---|
| `aclida-cli-commands-root_command.adb` | 430 (ratchet), 472 on main | 501 | see § root_command | see § root_command | see § root_command |
| `aclida-cli-execution_machine.adb` | 0 | 12 | 10 | 1 | 1 |
| `aclida-cli-execution_machine.ads` | 0 | 5 | 3 | 2 | 0 |
| `aclida-cli-hooks.adb` | 13 | 18 | 7 | 0 | 11 |
| `aclida-cli-validation-typed_constraints.adb` | 24 | 27 | 23 | 4 | 0 |
| `aclida-cli-i18n-call_sites.adb` | 0 | 1 | 1 | 0 | 0 |

Note: the brief quoted 499 for `root_command.adb`; the XML holds 501
violation messages. The gap is for the root-command lot to reconcile (see
§ root_command).

## aclida-cli-i18n-call_sites.adb (1)

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| 46 | DECISION, FALSE never | `(if Length (Whole) <= Limit then Whole else Slice (Whole, 1, Limit))` | REACHABLE | `llr_16_i18n.10` (observer text bounded to 200). GNAT caps `Exception_Message` at 200 (`s-parame.ads`: `Default_Exception_Msg_Max_Length = 200`), so a plain `raise` never reaches the `Slice`. The text must grow past 200 when redaction replaces a registered sensitive value by `<redacted>`. Test: sensitive value `a`, translator raising `a a a ...` (see P7d-1 test I1). |

Side note for the human: `Test_Fallback_Observer_Message_Is_Bounded`
(`aclida_i18n_failure_tests.adb:185`) asserts length 200 for a 300-char raise.
It passes because of the GNAT runtime cap, not the framework bound.

## aclida-cli-hooks.adb (18)

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| 179 | CONDITION, MC/DC | `Ctx.Has_Error (Context) or else Ctx.Should_Exit (Context)` | REACHABLE | `llr_3_hooks.4` (short-circuit on a legacy pre hook). Missing pair: a legacy pre hook that requests exit without an error. Test H1. |
| 208 | STATEMENT | `return "On_Initialize";` | REACHABLE | `llr_3_hooks.4`: the generic diagnostic names the point. Test H2 (On_Initialize Error without message). |
| 220 | STATEMENT | `return "On_Validation_Failure";` | REACHABLE | `llr_3_hooks.12` + `.4`: event Error warns with the point name. Test H3. |
| 223 | STATEMENT | `return "On_Command_Not_Found";` | REACHABLE | as 220. Test H3. |
| 348 | DECISION, TRUE never | `Hook_Handle.Is_Null (E.Hook) and then Legacy_Pre... and then Legacy_Post...` | UNREACHABLE | Every `Register_*_In_Vector` sets exactly one non-null handle (`aclida-cli-hooks.adb:80-130`). Proposal: make the all-null entry impossible at insertion (Pre on `Insert_Hook_Entry`, or a record invariant), then drop the test. To decide by the human. |
| 352 | STATEMENT | `goto Continue;` | UNREACHABLE | Same as 348. |
| 382 | DECISION, TRUE never | `Length (Error_Msg) = 0` (lifecycle Error) | UNREACHABLE (identity) / SPEC CONFLICT | `Rejection_Text` (l.287) falls back to `Default_Hook_Error_Message`, which is never empty under the identity translator. Reachable only when the translator returns `""` for `a hook stopped the run at {0}`. `llr_3_hooks.4` says a diagnostic is always printed, `llr_16_i18n.3` says a translation renders verbatim: the two conflict. Proposal: move the empty-to-default rule into the SPARK_Mode Off `Default_Hook_Error_Message`, drop the four call-site guards. To decide by the human. |
| 383 | STATEMENT | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 393 | DECISION, TRUE never | `Length (Error_Msg) = 0` (lifecycle Short_Circuit) | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 394 | STATEMENT | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 404 | CONDITION, MC/DC | `Result = Hook_Error and then Outcome = Outcome_Continue` (Event) | REACHABLE | `llr_3_hooks.12`: an event Error is recorded once, the run goes on. Missing pair: two event hooks that both return Error. Test H5. |
| 407 | DECISION, TRUE never | `Length (Error_Msg) = 0` (event Error) | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 408 | STATEMENT | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 417 | DECISION, TRUE never | `Length (Error_Msg) = 0` (guaranteed Error) | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 418 | STATEMENT | `Error_Msg := Default_Hook_Error_Message (Hook_Point);` | UNREACHABLE (identity) / SPEC CONFLICT | as 382. |
| 456 (C1) | CONDITION, MC/DC | `E.Hook_Point = Hook_Point` (global introspection) | REACHABLE | `llr_3_hooks.13`. Missing pair: a global hook of the same procedure registered at another point. Test H6. |
| 456 (C2) | CONDITION, MC/DC | `E.Command_Id = Cmd.No_Command` | REACHABLE | `llr_3_hooks.13`. Missing pair: the same hook at the same point, scoped to a command. Test H6. |
| 456 (C3) | CONDITION, MC/DC | `not Hook_Handle.Is_Null (E.Hook)` | UNREACHABLE (by contract) | `Is_Global_Hook_Registered_In_Vector` has no precondition, so `Hook = null` is legal: its handle is null, and `E.Hook = Handle` then implies `E.Hook` null, so C3 never flips with C4 true. Proposal: add `Pre => Hook /= null` (a public contract change), then drop the clause. To decide by the human. |

## aclida-cli-execution_machine.adb (12) and .ads (5)

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| .adb 37 | DECISION, TRUE never | `Has_Failure (Status)` in `Apply_Set_Error` | REACHABLE | `llr_1_cmd.22` (first failure wins): a second error keeps the exit code, text appended. Test M2. |
| .adb 38 | STATEMENT | `Status.Message_Recorded := ... or else Text_Present` | REACHABLE | as 37. Test M2. |
| .adb 64 | DECISION, TRUE never | `Has_Failure (Status)` in `Apply_Record_Failure` | REACHABLE | `llr_1_cmd.22`. Test M3. |
| .adb 65 | STATEMENT | `Status.Message_Recorded := ... or else Text_Present` | REACHABLE | as 64. Test M3. |
| .adb 233 | STATEMENT | `Emit_Hooks (Run, Point_Pre_Handler, Act);` in the `Stage_Pre_Hooks` arm of `Next` | UNREACHABLE | Stage `Stage_Pre_Hooks` with `Wait = Ready` never occurs: `Next` enters it and emits hooks in the same step (l.227-229), and `Report_Hooks` always leaves it (Stop or `Stage_Handler_Chain`). Proposal: state the invariant as a `Pre` of `Next` and remove the arm. To decide by the human. |
| .adb 301 | DECISION, TRUE never | `Run.Current.Status.Should_Exit` after a pre-hook Continue | REACHABLE | `llr_1_cmd.44` (stage ends with an exit request, no failure: success with the requested code). Test M4. |
| .adb 302 | STATEMENT | `Set_Phase (..., Phase_Completed)` | REACHABLE | as 301. Test M4. |
| .adb 303 | STATEMENT | `Stop (Run, Success, ...)` | REACHABLE | as 301. Test M4. |
| .adb 312 | CONDITION, MC/DC | `(Outcome = Hook_Error or else Outcome = Hook_Rejected_After_Failure) and then Run.Mw_Raised` | REACHABLE | `llr_1_cmd.32` (predicate raised: post hooks decide from the raise state). Missing pair: a post-hook Error after a raise. Test M5. |
| .adb 404 | CONDITION, MC/DC | `Run.Chain_Handler and then Run.Entered = Run.Chain_Count` in `Chain_Next` | NO LLR | Needs `Chain_Next` called with the live token of the running handler frame (`Entered = Count + 1`). The driver never gives the handler a continuation, so only the unit API reaches it, and no LLR states it. Not written. |
| .adb 414 | DECISION, TRUE never | `Freeze_Due (Run, Caller)` at chain end | REACHABLE | `llr_1_cmd.34` (Next called while a failure is recorded freezes the exit code). Test M6: last pre-stage middleware records an error, then calls Next. |
| .adb 415 | STATEMENT | `Run.Current.Frozen := True;` | REACHABLE | as 414. Test M6. |
| .ads 112 | CONDITION, MC/DC | `Status.Phase = Phase_Error or else Status.Message_Recorded` (`Has_Failure`) | REACHABLE | `llr_1_cmd.22`. Truth-table test M1. |
| .ads 116 | STATEMENT | `Has_Failure (Status) and then (In_Hook or else Frozen)` (`Failure_Frozen`, never called) | REACHABLE | `llr_1_cmd.34`. Truth-table test M1. |
| .ads 241 | DECISION, FALSE never | `F < Run.Entered` in `Well_Formed` | NO LLR | `Well_Formed` is the chain invariant, used in contracts only. No LLR states it. Proposal: make it a ghost function (proof-only); until then it stays unexempted. To decide by the human. |
| .ads 243 | DECISION, FALSE never | `Run.Raised` in `Well_Formed` | NO LLR | as 241. |
| .ads 248 | CONDITION, MC/DC | `Continuation.Frame = Run.Activation and then Continuation.Gen = Run.Gens (...)` (`Is_Live`) | REACHABLE | `llr_1_cmd.26` (a token of a returned frame is not live). The missing pair is a token of the active frame whose generation is stale: a frame of an earlier chain in the same run. Truth-table test M1. |

## aclida-cli-validation-typed_constraints.adb (27)

The file is a generic body: each row is measured across the instances
(Integer, Float, Fixed, Modular, Enumeration).

| file:line | kind | snippet | class | LLR / note |
|---|---|---|---|---|
| 49 | DECISION, TRUE never | `not Has_Typed_Value (Option_Ref)` in `Try_Get_Value` | NO LLR | Present but without a typed value: possible only when a value was never converted, and `Evaluate` (Boolean) does not pass `Conversion_Failed`. No LLR says what the Boolean path does there. Not written. |
| 50 | STATEMENT | `Present := False;` | NO LLR | as 49. |
| 51 | STATEMENT | `return;` | NO LLR | as 49. |
| 74 | DECISION, FALSE never | `not Present` in `Evaluate` (Boolean, comparison) | REACHABLE | `llr_9_val.12` (comparison operators). Test T1: present option through the Boolean `Evaluate`. |
| 80 | STATEMENT | `case Self.Comparison` (Boolean `Evaluate`) | REACHABLE | `llr_9_val.12`. Test T1. |
| 82 | STATEMENT | `return Actual_Value < Self.Value;` | REACHABLE | `llr_9_val.12`. Test T1. |
| 85 | STATEMENT | `return Actual_Value <= Self.Value;` | REACHABLE | `llr_9_val.12`. Test T1. |
| 88 | STATEMENT | `return Actual_Value > Self.Value;` | REACHABLE | `llr_9_val.12`. Test T1. |
| 91 | STATEMENT | `return Actual_Value >= Self.Value;` | REACHABLE | `llr_9_val.12`. Test T1. |
| 94 | STATEMENT | `return Actual_Value = Self.Value;` | REACHABLE | `llr_9_val.12`. Test T1. |
| 97 | STATEMENT | `return Actual_Value /= Self.Value;` | REACHABLE | `llr_9_val.12`. Test T1. |
| 115 | CONDITION, MC/DC | `Conversion_Failed /= null and then Conversion_Failed (Self.Option_Ref)` (comparison `Evaluate_Outcome`) | REACHABLE | `llr_9_val.17` (a value-dependent leaf that reads a conversion-failed argument gives Unknown). Missing pair: a non-null callback that returns False for a present option. Test T5. |
| 129 | STATEMENT | `Satisfied := Actual_Value <= Self.Value;` | REACHABLE | `llr_9_val.12`. Test T2 (`Evaluate_Outcome`, Le). |
| 135 | STATEMENT | `Satisfied := Actual_Value >= Self.Value;` | REACHABLE | `llr_9_val.12`. Test T2 (Ge). |
| 141 | STATEMENT | `Satisfied := Actual_Value /= Self.Value;` | REACHABLE | `llr_9_val.12`. Test T2 (Ne). |
| 186 | STATEMENT | `Actual_Value : T;` (range `Evaluate`, declaration) | REACHABLE | `llr_9_val.12`. Test T3 (the function runs). |
| 187 | STATEMENT | `Present : Boolean;` | REACHABLE | as 186. |
| 189 | STATEMENT | `Try_Get_Value (...)` (range `Evaluate`) | REACHABLE | `llr_9_val.12`. Test T3. |
| 190 | STATEMENT | `if not Present then` (range `Evaluate`) | REACHABLE | `llr_9_val.4` (presence, not a default). Test T3: a present value. |
| 191 | STATEMENT | `return False;` | REACHABLE | `llr_9_val.4`. Test T3 (absent option). |
| 194 | CONDITION, MC/DC | `Actual_Value >= Self.Min_Value and then Actual_Value <= Self.Max_Value` (range `Evaluate`) | REACHABLE | `llr_9_val.12` (range). Test T3: below the minimum, above the maximum, inside. |
| 209 | DECISION, TRUE never | `Conversion_Failed /= null and then Conversion_Failed (...)` (range `Evaluate_Outcome`) | REACHABLE | `llr_9_val.17`. Test T5. |
| 210 | STATEMENT | `return Cond_If.Condition_Unknown;` | REACHABLE | `llr_9_val.17`. Test T5. |
| 214 | DECISION, TRUE never | `not Present` (range `Evaluate_Outcome`) | REACHABLE | `llr_9_val.4`. Test T4 (absent option gives False). |
| 215 | STATEMENT | `return Cond_If.Condition_False;` | REACHABLE | `llr_9_val.4`. Test T4. |
| 219 | CONDITION, MC/DC | `Actual_Value >= Self.Min_Value and then Actual_Value <= Self.Max_Value` (range `Evaluate_Outcome`) | REACHABLE | `llr_9_val.12`. Test T6: value above the maximum (the upper half of the MC/DC pair). |
| 322 | DECISION, FALSE never | `Is_Present (Self.Option_Ref)` in range `Collect_Involved` | NO LLR | Involvement of an absent option. `llr_15_diagnostics.7` says conditions report the arguments they involve, but does not say whether an absent option counts. Not written; the human decides. |

## aclida-cli-commands-root_command.adb (501)

Full per-row analysis with group tables: `workflow/track2-p7d/root-command-inventory.md`
(170 lines). Classification by reading the code, not by running tests: rows
marked (?) there are medium confidence. Nothing in this lot is tested (brief:
root_command is out of scope for P7d-1).

Totals: 501 rows (251 statement, 163 decision, 87 MC/DC condition). The brief's
499 is not reproduced by the XML. 473 distinct lines; the 27 extra rows are
separate conditions of one decision (the TSV has no condition column), not
duplicates.

- REACHABLE: 370. UNREACHABLE-by-design: 131. All dispositions are to decide by the human.

### Unreachable families (proposed dispositions)

| Family | Rows | Proposed disposition (SPARK way) |
|---|---|---|
| `Current_Root = null` guards | 34 | Pass the root through the run state as a not-null access, or a `Pre => Current_Root /= null` that `Run_Core` proves; delete `No_Root_Error`. |
| Provider-null guards | 7 | Make `Current_Shortcut_Provider` a not-null access set once by `Register_Builtin_Shortcut_Command`; delete `No_Provider_Error`. |
| `Max_Custom_Args` capacity else-branches | 12 | Public `Add_*` already carry `Pre => Has_Declaration_Capacity`; prove the builtin headroom with a ghost lemma/`Pre`; delete the `if Count < Max` guards. |
| Spelling/shape conflict re-checks | 10 | Registration already rejects them through its precondition; remove the re-check. |
| `when others` defect handlers | 26 | Delete under the AoRTE claim, or keep one re-raise in a `SPARK_Mode Off` wrapper and exempt it there. Human decision. |
| Pre/type/index guards | 42 | Remove via Pre/subtype/proved invariant. |

Notes: an existing Xcov exemption at lines 4057-4067 is not honoured by the
TSV (rows 4064-4065 still appear). `Handle_Shortcut_List` uses a fixed
1024-row buffer: reachable by a test, but in conflict with AoRTE; the human may
prefer to design it out.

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

Merges the agent suggests: 2c + 2d (70 reachable), 2m + 2n (34 reachable).

### No LLR (reachable, listed for the human)

`Options_Format_Config` and its validity check, `Get_Engine`,
`Get_Path_String`, `Field_Loc`, `Typed_Name_Of`.
