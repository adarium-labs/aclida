# T3-3 layer 1 (ADR-0042, option E3): audit of the NEW findings

Scope: `tools/prove_diff.sh cli` after `tools/prove.sh cli -- -k` on the handle
design (Predicate_Handle, Callbacks as an Off procedure with a
`User_Code.World` In_Out contract, Callback_Raised outcome). Baseline:
`tools/proof_baseline/cli.txt` at main (db193dd), **not updated** (awaiting
maintainer OK).

## Numbers (both counting methods)

| | errors only | all findings (errors + medium/unproved checks) |
|---|---|---|
| in baseline | 3,150 | 3,150 |
| now | 102 | 147 |
| FIXED vs baseline | 3,062 | 3,062 |
| NEW vs baseline | 14 | 59 (14 errors + 45 checks) |
| kept from baseline | 88 | 88 |

Consistency: 88 kept + 3,062 FIXED = 3,150 baseline; 88 kept + 59 NEW = 147 now.

Compared with the earlier layer-1 table (102 / 3,062 / 14 errors; 59 NEW findings
of which 17 next-layer and 42 exposed), the error counts are unchanged. The 59
NEW total is the same number but a different set: 45 medium checks are now
generated because `Command`, `Command.Options` and `Context` became legal, and
the Off callback procedure no longer carries an illegal profile. None of the 45
was reachable before, because the units were illegal.

## NEW: legality errors (14), all predicted by the carrier study

| Count | Location | Message | Class |
|---|---|---|---|
| 12 | `aclida-cli-hooks.ads:273-275` (`Hooks_Equal`) | equality on access types is not allowed in SPARK | M2, legality. Not caused by this change. Fix is E4 (Off helper) or opaque handle equality, a separate step. |
| 1 | `aclida-cli-execution.adb:418` (call `Pre.Evaluate_All`) | "Evaluate_All" is not allowed in SPARK | T3-5. `Evaluate_All` names `Execution_Context` through `limited with`. Still open: it blocks the call from SPARK code, so the `User_Code.World` contract does not yet reach a SPARK caller. |
| 1 | `aclida-cli-execution.adb:337` (`Chain_State`) | access to subprogram with global effects is not allowed in SPARK | M3, the `Chain_State` package variable. Not part of this change. |

No SPARK-side *Global* error was raised for `Is_Satisfied` or `Evaluate`.
GNATprove required no explicit `Global` change beyond the `Callbacks.Evaluate`
contract itself.

## NEW: medium checks (45), now exposed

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
| 1 | `context.adb` 59 | discriminant check, `Ctx.Command_Path := Path` | **API misuse**. `Create_Context` accepts a `Command_Path` of any discriminant; a path whose discriminant differs from `Max_Path_Depth` raises Constraint_Error. Internal callers always pass `Max_Path_Depth` paths, so it is not reachable from argv. Follow-up: a precondition on `Create_Context`. |
| 1 | `command.ads` 308 (`Make_Topic`, `Get_Description`) | postcondition might fail | **unknown, to verify**. `Make_Topic` stores `Description` by construction and the tests exercise it, but the prover cannot relate the record field to the function. Needs a body review before waiving. |
| 1 | `command.ads` 429 (`Add_Exit_Code`, `Has_Exit_Code`) | postcondition might fail | **proof gap**. `Has_Exit_Code` is a loop, not an expression function; the postcondition follows from the first branch of `Add_Exit_Code`. Expression-function fix proposed. |
| 1 | `command.ads` 596 (`Add_Subcommand`, `Command_Count`) | postcondition might fail | **unknown, to verify**. The body increments the count and returns the new id; the proof cannot follow the registry update. Needs a body check. |
| 6 | `spark-containers-parameter_checks.ads` 42, in instances via `command-options.ads` and `command.ads` | postcondition of a `SPARK.Containers.Formal.Vectors` instance | **proof gap** in the library generic instance, on `"="` of `Extended_Options_Equal` / `Command`. Not an Aclida defect. |

**Summary (45 checks).** Real run-time error on end-user input: **no (0 of 45)**.
Real API-misuse error: **1** (`context.adb:59`, follow-up). Unknown, to verify before
waiving: **2** (`command.ads:308`, `command.ads:596`). Proof gaps: **42** (23 + 3 + 1 + 2 + 4 + 2 + 1 + 6 = 42).

## Still open (not waived)

* `command.ads:308`, `command.ads:596`: read the bodies and either fix the
  postcondition or record a proof of the field update. Not waived here.
* `context.adb:59`: add a precondition to `Create_Context` (path discriminant =
  `Max_Path_Depth`), or document it in the tech-spec.
* The 12 `Hooks_Equal` errors and the `Evaluate_All` / `Chain_State` errors are the
  M2, T3-5 and M3 legality items, not caused by this change, and they gate
  the next layers.

## Method

* Counts from `tools/prove_diff.sh cli` (findings keyed without positions), and
  from the `last-run.txt` capture for line numbers.
* Classification is by reading the code at each line, as above. The 45 medium checks
  were not run as tests, so the "proof gap" verdicts are arguments, not
  demonstrations.
