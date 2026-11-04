# T3-3 layer 1 (ADR-0042, option E3): audit of the NEW findings

Accepted by the human 2026-11-04 (ADR-0042 gate procedure).

Scope: `tools/prove_diff.sh cli` after `tools/prove.sh cli -- -k` on the handle
design (Predicate_Handle, Callbacks as an Off procedure with a
`User_Code.World` In_Out contract, Callback_Raised outcome). Baseline:
`tools/proof_baseline/cli.txt` at main (db193dd), **not updated** (awaiting
maintainer OK).

## Numbers (both counting methods)

| | errors only | all findings (errors + medium/unproved checks) |
|---|---|---|
| in baseline | 3,150 | 3,150 |
| now | 102 | 146 |
| FIXED vs baseline | 3,062 | 3,062 |
| NEW vs baseline | 14 | 58 (14 errors + 44 checks) |
| kept from baseline | 88 | 88 |

Consistency: 88 kept + 3,062 FIXED = 3,150 baseline; 88 kept + 58 NEW = 146 now.

After the `Create_Context` precondition (follow-up), the `context.adb:59` check is gone:
the previous run had 147 findings and 59 NEW; this run has 146 and 58 NEW.

Compared with the earlier layer-1 table (102 / 3,062 / 14 errors; 59 NEW findings
of which 17 next-layer and 42 exposed), the error counts are unchanged. The NEW
set is different: 44 medium checks are now generated because `Command`,
`Command.Options` and `Context` became legal. None of them was reachable before,
because the units were illegal.

## NEW: legality errors (14), all predicted by the carrier study

| Count | Location | Message | Class |
|---|---|---|---|
| 12 | `aclida-cli-hooks.ads:273-275` (`Hooks_Equal`) | equality on access types is not allowed in SPARK | M2, legality. Not caused by this change. Fix is E4 (Off helper) or opaque handle equality, a separate step. |
| 1 | `aclida-cli-execution.adb:418` (call `Pre.Evaluate_All`) | "Evaluate_All" is not allowed in SPARK | T3-5. `Evaluate_All` names `Execution_Context` through `limited with`. Still open: it blocks the call from SPARK code, so the `User_Code.World` contract does not yet reach a SPARK caller. |
| 1 | `aclida-cli-execution.adb:337` (`Chain_State`) | access to subprogram with global effects is not allowed in SPARK | M3, the `Chain_State` package variable. Not part of this change. |

No SPARK-side *Global* error was raised for `Is_Satisfied` or `Evaluate`.
GNATprove required no explicit `Global` change beyond the `Callbacks.Evaluate`
contract itself.

## NEW: medium checks (44), now exposed

Reachability classes used below:
* **not end-user input**: the value comes from developer-declared commands, options or
  the vector API, never from argv.
* **proof gap**: the check fails because a loop invariant or an index fact is missing;
  the code is correct for the reason given.
* **API misuse**: a Constraint_Error reachable only by a library caller who passes
  arguments outside a documented contract.

| Count | Location | Check | Class and reason |
|---|---|---|---|
| 23 | `command.adb` 214, 218, 222, 228, 256, 281, 296, 297, 302, 306, 313, 422, 451, 531, 542, 553 (x2), 567, 608, 618, 631 (x2), 643 | precondition / range check on an `Element` or `Get_Command` index inside a `while` or `for` loop, or on a `Root_Id` lookup | **proof gap**. Indices start at `First_Index` (1) or at a checked `Root_Id`, and each loop guard keeps them in `1 .. Last`. The prover lacks loop invariants and the `Last_Index` / `Root_Id` facts. Not end-user input (registry and declared commands). |
| 3 | `command.adb` 255, 445, 548 | implicit `Always_Terminates` on `Has_Exit_Code`, `Has_Circular_Dependency`, `Resolve_Command` | **proof gap**. Each loop advances an index or `Depth` toward a fixed bound (`Last`, `Max_Path_Depth`, `Limit`). A loop variant discharges it. |
| 1 | `command.adb` 480 | discriminant check, `Path` in `Resolution_Success_Result` | **proof gap**. The path is built as `Command_Path (Max_Path_Depth)` by construction. |
| 2 | `command.adb` 645, 651 | overflow check on `I + 1` and `Natural (Length) + 1` | **proof gap**. Lengths are bounded by the vector capacity (`Max_Path_Depth` / the argument vector), far below `Natural'Last`. Argued, not proved. |
| 4 | `command-options.adb` 428, 443, 512, 537 | precondition on `Append` into a result vector | **proof gap**. The result is a subset of an input with the same capacity; no loop invariant relates the lengths. Not end-user input (declared options). |
| 2 | `command-options.adb` 460, 508 | precondition on `Element (Options, Index)` | **proof gap**. `Index > 0` is tested first, and `Find_By_Name` returns a valid index. |
| 1 | `context.adb` 59 | discriminant check, `Ctx.Command_Path := Path` | **API misuse, now closed**. `Create_Context` accepted a `Command_Path` of any capacity. Fixed by the precondition `Path.Capacity = Cmd.Max_Path_Depth` in `aclida-cli-context.ads`; every caller passes a path of that capacity (see Follow-up below). |
| 1 | `command.ads` 308 (`Make_Topic`, `Get_Description`) | postcondition might fail | **proof gap (true, unproved)**. `Make_Topic` = `Make_Command (Name, Description)` followed by assignments to `Long_Description` and `Mode` only. `Make_Command` returns an aggregate with `Description => Description`, and `Get_Description` returns `Cmd.Description`, so the value is `Description`. The prover cannot discharge it because the postcondition uses `"="` on `String_Type` (an anystrings abstract type with no equality axiom across the aggregate), not because the value differs. Not a defect. |
| 1 | `command.ads` 429 (`Add_Exit_Code`, `Has_Exit_Code`) | postcondition might fail | **proof gap**. `Has_Exit_Code` is a loop, not an expression function; the postcondition follows from the first branch of `Add_Exit_Code`. Expression-function fix proposed. |
| 1 | `command.ads` 596 (`Add_Subcommand`, `Command_Count`) | postcondition might fail | **proof gap (true, unproved)**. `Add_Subcommand` calls `Add_Command` (its contract gives `Command_Count = Old + 1` and `Child_Id = Command_Count`), then `Link_Subcommand`, then `Update_Command`, which is `Command_Vectors.Replace_Element (Registry.Commands, Id, Cmd)`. `Replace_Element` keeps the length, so the count is unchanged, but `Update_Command` has no postcondition, so the prover loses the length fact after the call. Adding `Post => Command_Count (Registry) = Command_Count (Registry)'Old` to `Update_Command` would discharge it. Not a defect. |
| 6 | `spark-containers-parameter_checks.ads` 42, in instances via `command-options.ads` and `command.ads` | postcondition of a `SPARK.Containers.Formal.Vectors` instance | **proof gap** in the library generic instance, on `"="` of `Extended_Options_Equal` / `Command`. Not an Aclida defect. |

**Summary (44 NEW checks).** Real run-time error on end-user input: **no (0 of 44)**.
Real defect: **0**. Proof gaps (true, unproved): **44**, as counted in the table (23 + 3 + 1 + 2 + 4 + 2 + 1 + 2 + 6 = 44; includes the two postconditions at `command.ads` 308 and 596). The `context.adb:59` API-misuse check (previously 45) is closed by the precondition and is no longer reported.

## Follow-up: the two postconditions and the Create_Context precondition

* `command.ads:308` and `command.ads:596` were read in their bodies; both are
  classified above as proof gaps. No defect was found, so nothing was fixed.
* `context.adb:59` (`Create_Context`): precondition `Path.Capacity = Cmd.Max_Path_Depth`
  added to `aclida-cli-context.ads`. Callers checked: the two in
  `aclida-cli-commands-root_command.adb` (6053 via `Fire_Error_Hooks`, whose `Path`
  defaults to `Empty_Vector (Max_Path_Depth)` and whose other callers pass
  `Resolution.Path`, a `Command_Path (Max_Path_Depth)`; 6656 via `Resolution.Path`),
  and the test helpers, which pass paths of the same capacity (the assignment already
  checked this at run time, and the suite passes).

## Still open (not waived)

* **ADR-0042 World prototype gate not exercised by layer 1.** The `User_Code.World`
  In_Out contract on `Callbacks.Evaluate` does not reach a SPARK caller yet:
  `Pre.Evaluate_All` is illegal in SPARK (`aclida-cli-execution.adb:418`, T3-5), so
  `Execute_Command` is not analysed through it. The contract exists and is consistent
  with the Off body, but no proof obligation uses it. The gate stays open until T3-5 is
  fixed.
* The 12 `Hooks_Equal` errors (M2) and the `Chain_State` access-to-subprogram error (M3)
  are not caused by this change and gate later layers.

## Method

* Counts from `tools/prove_diff.sh cli` (findings keyed without positions), and
  from the `last-run.txt` capture for line numbers.
* Classification is by reading the code at each line, as above. The 44 medium checks
  were not run as tests, so the "proof gap" verdicts are arguments, not
  demonstrations.
