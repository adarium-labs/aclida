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

* **ADR-0042 World prototype gate: partly closed.** `Evaluate_All` is legal at
  `aclida-cli-execution.adb:418` (T3-5, see "Layer 1 fix — SPARK spec" below), and its
  `User_Code.World` In_Out contract now reaches a SPARK caller. `Execute_Command` is
  analysed through it with no alias, volatility or effective-read message.
* The 12 `Hooks_Equal` errors (M2) and the `Chain_State` access-to-subprogram error (M3)
  are not caused by this change and gate later layers.

## Layer 1 fix — SPARK spec

Defect (Codex Terra): `Aclida.CLI.Predicate_Handle.Callbacks` was `SPARK_Mode => Off`
for the whole spec, so no SPARK caller could name `Evaluate`. ADR-0042 boundary B-CB-1
needs a SPARK-visible spec and an Off body only.

**Cycle found while fixing it.** A SPARK-On Callbacks spec must `with` the full
`Aclida.CLI.Context` (`Evaluate` takes an `Execution_Context` object, so a `limited with`
view is not enough). That closes `Context -> Command -> Prerequisites -> Callbacks ->
Context`, and GNAT rejects it (`circular unit dependency`). Decision (human, A
generalised): the operations that need the full Context or the callbacks move to a child
package, so the parent does not depend on them.

Changes:

* `Predicate_Handle.Predicate_Status` moved to the SPARK-On parent `Aclida.CLI.Predicate_Handle`.
* `Predicate_Handle.Callbacks`: spec `SPARK_Mode` On, `with Context` and `with User_Code`;
  body Off (unchanged); B-CB-1 trust-premise comment kept. `Evaluate` keeps
  `Pre => not Is_Null (Item)` and `Global => (In_Out => User_Code.World)`.
* New child `Aclida.CLI.Prerequisites.Predicates` (`aclida-cli-prerequisites-predicates.ads`,
  SPARK On spec; body SPARK Off). It holds `Require_Predicate` (registration, still Off
  by aspect) and `Evaluate_All`, plus the helpers that only evaluation used (`Check`,
  `Callback_Message`, `Default_Message`, `Failure_Message`, `Path_Matches`,
  `Environment_Present`, `Environment_Equals`).
* `Aclida.CLI.Prerequisites` (parent) no longer `with`s `Callbacks`, `Context` or
  `Command`. It keeps the record types, the stored `Predicate_Handle.Handle`, the
  builders and `Prerequisites_Equal`.
* `Evaluate_All` is a procedure: `(Command_Definition, Context, Evaluation : out
  Evaluation_Result)` with `Global => (In_Out => Aclida.CLI.User_Code.World)`.
* Callers: `execution.adb:418` (`Pre.Predicates.Evaluate_All`); the prerequisites tests
  (7 `Evaluate_All`, 10 `Require_Predicate`); the i18n tests (5 `Evaluate_All`, 1
  `Require_Predicate`); `aclida_command_serialization_aclida2_tests.adb` (1
  `Require_Predicate`); `aclida_predicate_handle_tests.adb` (`Cbk` names moved to the
  parent). No example under `libs/cli/examples/` uses `Require_Predicate` or
  `Evaluate_All`; the `prerequisites` example and the other example scenarios passed `run_e2e.sh`.
* Elaboration: no `Elaborate` or `Elaborate_All` pragma is needed. `gnatbind` is clean
  in the default, release and backend builds.
* `Prerequisites_Equal` (the equality of the `Prerequisite_Vectors` instance) moved from the
  SPARK-Off body to an expression function in the SPARK-On spec, with the same semantics:
  kind, failure message, then every field of the active variant (LLR
  `llr_2_cmd_prerequisites.8`). This removes the three NEW checks of the previous run (below).
* Public API (pre-release, no shim): CHANGELOG `Changed` entry, no `!` or breaking
  wording. LLR 9 and LLR 10 `implemented_by` gain `Aclida.CLI.Prerequisites.Predicates`;
  LLR 9's ADR-0042 decision text records the split. `make migration-check` regenerated
  the map (one row changed); a second run leaves no diff.
* i18n: `regen_pot.sh --check` first failed on nine `#:` reference lines that moved to
  the child body. The catalogue was regenerated; the only change is those nine
  references, no msgid or msgstr changed; `--check` then passes.

Gates (after the `Prerequisites_Equal` change; numbers from these runs):

| Gate | Result |
|---|---|
| `alr build` (libs/cli) | success, zero source messages; one Alire notice `shared.gpr: no sources of language "Ada"` |
| `alr build --release` (libs/cli) | success, zero messages |
| Tests, standard | 2341 run, 2341 successful, 0 failed assertions, 0 unexpected errors |
| `run-all-backends.sh uxstring wide_wide_string` | uxstring 2341/2341, wide_wide_string 2341/2341, probes ok, exit 0 |
| `tools/run_e2e.sh` | exit 0, 33 scenarios ok (examples and docgen) |
| `tools/format_code.sh` | exit 0; no file touched outside the change set |
| `regen_pot.sh --check` | up to date |
| `make migration-check` | exit 0, violations 0, lost 0; map unchanged in this round |
| `tools/prove.sh cli -- -k` | exit 1 (expected: `libs/cli` does not pass GNATprove yet, KI-039) |
| `tools/prove_diff.sh cli` | baseline 146 (102 errors, 44 unproved); now 136 (92 errors, 44 unproved); FIXED 10; NEW 0 |

Prove, FIXED (10): `"Evaluate_All" is not allowed in SPARK` and its aspect violation at
`execution.adb`; four `consider restructuring code to avoid "limited with"` and four
`limited view of type ... is not yet supported` at `prerequisites.ads` (`Command`,
`Execution_Context`).

Prove, NEW: none (`prove_diff`: "no new finding in cli"). The three medium checks of the
previous run (`spark-containers-parameter_checks.ads:32,37,42`, "postcondition might fail",
instantiated at `aclida-cli-prerequisites.ads:94`) were the equivalence obligations of the
vector's `"="`: reflexivity, symmetry and transitivity of `Prerequisites_Equal`. That function
was in the SPARK-Off body, so GNATprove could not prove them. It is now an expression function
in the SPARK-On spec. In the unit run (`gnatprove -u aclida-cli-prerequisites.ads`), GNATprove
proves the three postconditions (`parameter_checks.ads:102` and the other two) and that the
function terminates. No check was assumed, suppressed or annotated.

Trust point for review (not an assumption added by this change). The `Custom_Predicate` branch
compares `Predicate` values of the private type `Handle`. Its full view, an access-to-function,
sits in the `SPARK_Mode` Off private part of `Aclida.CLI.Predicate_Handle`. GNATprove accepts the
comparison with no message and uses the predefined equality of `Handle` for the three
properties. Ada's predefined equality is an equivalence (RM 4.5.2), so no contract is added.
But the proof does not inspect the full view of `Handle`: the reflexivity, symmetry and
transitivity of handle equality rest on Ada semantics, not on a proof of the Off private part.
A reviewer may want this recorded in the boundary register (B-CB-1 or a new entry).

Step 5, GNATprove messages on the real types (captured run `last-run.txt`): no message
mentions aliasing, volatility or effective reads on `Evaluate`, `Evaluate_All`,
`Execute_Command` or `User_Code`. No message names `Predicate_Handle` or
`Predicate_Handle.Callbacks`. The remaining `execution.adb` errors are the baseline ones
for M3 (`access to subprogram with global effects`, line 338, `Chain_State`) and
`No_Handler_Message` (line 398, a SPARK-Off entity); they are not in the FIXED or NEW lists.

## Method

* Counts from `tools/prove_diff.sh cli` (findings keyed without positions), and
  from the `last-run.txt` capture for line numbers.
* Classification is by reading the code at each line, as above. The 44 medium checks
  were not run as tests, so the "proof gap" verdicts are arguments, not
  demonstrations.
