# E-pull migration: plan

Feature: move the `libs/cli` execution sequence (prerequisites, pre hooks, middleware frames,
handler, post hooks, finalization signal) to the E-pull shape of ADR-0042 § 4.
Study: `docs/plans/studies/s1-middleware-next-2026-11.md` (§ 6–11). Boundaries: `docs/proof/boundaries.md`
(B-CB-1 user code, B-CB-2 the Off driver).

Phase 1 is the proved core only. Nothing is wired into `Execute_Command`, so there is no behaviour change.

## Baseline facts (checked on `ebee6f4b`)

* The S1 spike predates first-failure-general. On `main`, a raised chain is decided on the state at the
  raise (`Raised_Outcome` in `aclida-cli-execution.adb`, `Raised_State`), not on the state at the end of the
  chain. The spike's `Stage_Done` / `Chain_Kind_Of` model is therefore stale for the raise path. The machine
  follows `main`, not the spike.
* `main` freezes a frame's exit code and failure state only for a failure written during that frame's `Next`
  (`Frozen_Below`, set in `Proceed`), and while a hook runs (`In_Hook`). A failure written before `Next` is not
  frozen. This is the source of the first known limitation below.
* Phase `Error` is cleared by any `Set_Phase`. `Has_Failure` is `Phase = Error` or a non-empty recorded message,
  so it depends on text. The machine carries a `Message_Recorded` bit for that.
* In `Execute_Command` the post-handler `Phase_Middleware` branch is unreachable. `Set_Phase (Post_Hooks)` runs
  before the test, so the status is `Exec_Middleware_Error` exactly when a handler-stage middleware exists.
  The machine encodes that rule and the plan records it as a dead branch to delete in step 3.
* The baseline `libs/cli` build passes (`alr build`, 47 s). Its one warning comes from `shared.gpr` ("no sources
  of language Ada") and predates this phase.

## Steps

Each step ends at its gate. A step does not start until the previous gate is green. Every step is its own commit.

| # | Step | Units | Gate |
|---|------|-------|------|
| 1 | **Machine (this phase).** Pure SPARK core. No text, no access, no package state. Plus AUnit traces. | new `Aclida.CLI.Execution_Machine` (spec and body), new test package `aclida_execution_machine_tests` | proof of the new unit: 0 unproved; `prove_diff cli` NEW 0; tests on standard and every backend |
| 2 | Observed summary. A SPARK-readable function gives the machine the context's `Phase`, `Exit_Code`, `Should_Exit`, `Error_Writes`, `Message_Recorded`. Mirror check in test builds. | `aclida-cli-context` (child or function) | mirror check on every existing test |
| 3+4 | **Merged (decision 2026-11-08, see "Step 3+4 decision").** `Execute_Command` runs the machine loop (Off driver, B-CB-2); `Proceed` is the Off driver over `Chain_Next` / `Frame_Returned` / `Stage_Done`; the continuation is the limited `Chain` value that holds the machine. Behaviour unchanged. | `aclida-cli-execution.adb`, `aclida-cli-middleware_chain*` | every existing execution, middleware, hook, predicate, captured-run and pin test passes unchanged; `llr_1_cmd.25` to `llr_1_cmd.49` flip from `approved` to `implemented`; `llr_1_cmd.50` stays `approved`; B-CB-2 in force; migration map regenerated |
| 4 | Merged into step 3+4 (decision below). Its content is in the row above. | | |
| 5 | **Done (2026-11-08).** Driver preconditions outside the chain (§ 8.2): only `Driver_Fault` propagates unchanged at a frame; a user assertion stays a callback error (orchestrator ruling, narrowing of the human decision). Deliberate change of the pinned test. Recording failures keep the `Recording` rule. | `middleware_chain-callbacks.adb`, pinned test | see the gate table; the pinned test is changed in this commit and nowhere else |
| 6 | **Done (2026-11-08).** Predicates through the machine (`Next` loop, B-CB-1 / B-CB-2): the driver evaluates the predicate at the index of each `Evaluate_Predicate` action; `Evaluate_All` removed. | `aclida-cli-prerequisites*`, `aclida-cli-execution.adb` | predicate tests; the `Callback_Raised` path |
| 7 | **Done (2026-11-08, see "Step 7").** Hooks and handler through the machine (pre, post, `In_Hook` per point). Finalization signal: the `Stop` action carries the result; finalizers stay in the root command. | `aclida-cli-execution.adb`, `middleware_chain-callbacks.adb` | hook tests; `llr_3_hooks.*` |
| 8 | **Done (2026-11-08, see "Step 8").** Known limitations (below): fixes as separate behaviour-change commits, each with a human decision and a flipped pin. | `middleware_chain-callbacks.adb`, `aclida-cli-context.adb` | the pins flip in the same commit as the fix |

### Step 2 (done): observed summary and mirror check

* `Aclida.CLI.Context.Observation` (child of `Aclida.CLI.Context`; `aclida-cli-context-observation.ads/.adb`).
  `Observe (Ctx) return Execution_Machine.Observed` reads the phase, exit code, should-exit, error write count and
  the recorded-message flag. `Run_Phase_Of` maps the context phases the machine sequences; every other phase is
  `Phase_Other`, and every literal is listed so a new context phase fails to compile until mapped. The postcondition
  states agreement with `Get_Phase`, `Get_Exit_Code`, `Should_Exit`, `Error_Write_Count`, `Get_Error_Message` and
  `Has_Failure`. SPARK On, `Global => null`, no text, no package state. It is a child, not a function in
  `Aclida.CLI.Context`, so the context does not depend on the machine.
* Mirror check (test builds only): `libs/cli/tests/src/aclida_execution_mirror` (`Execute_Checked`, both forms of
  `Execute_Command`). It runs the command and asserts the observation against the accessors. The 114 call sites in
  the eight suites that call `Execute_Command` now call it. Runs through `Run` (the root command) build their own
  context and are not mirror-checked at this step; step 3 reports after each call from the driver.
* No LLR at this step (none in the step table).

## Gate mapping (ADR-0042 § 4 migration gates, study § 11)

| ADR gate | Step | Concrete test or check |
|----------|------|------------------------|
| Driver precondition failures checked outside the chain (§ 8.2) | 5 | `Test_Precondition_Failure_In_Middleware_Is_Callback_Error` (pinned, `aclida_middleware_outcome_tests.adb:993`) changed deliberately in step 5. New test: a driver precondition failure is reported as a driver fault, not a callback error. Decision needed (see below). |
| Status corners (§ 8.6) | 1, 3 | machine traces: outer `Set_Error` after an inner raise (`Test_Outer_Error_After_Inner_Raise_Is_Kept` family); post hook rejects after a raise (`Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message`); the `Had_Error` / middleware-error rule. |
| Predicates (§ 8.5) | 1 (core), 6 | machine trace `Predicate_Raised_Skips_Pre_And_Handler`, `Predicate_Rejected_Stops`; then `aclida_cli_prerequisites_tests`. |
| String-backend matrix | 3, 4, 6, 7 | `libs/cli` tests on `standard`, `uxstring`, `wide_wide_string` (`run-all-backends.sh`). Machine has no text, so step 1 needs only the standard build; the matrix runs at every text-touching step. |
| Recording failures (ADR-0042 layer 4) | 4, 5 | new: a raise whose message construction fails propagates unchanged; the machine has no text, so this is driver-only. |
| Continuation lifetime for the chosen representation | 1 (shape), 4 | shape (a): the continuation is the limited `Chain` value, a local, so an escaped copy is a compile error and an escaped reference is an accessibility error. Machine trace `Stale_Token_Is_Rejected` (a token of a returned frame is not live). Spike tests `Test_Escaped_*` ported in step 4. |
| No package-level slot table | 1, 4 | the machine has no package variable (the spec has `Global => null` everywhere, and the test package asserts the machine runs twice in one process with independent results). The spike's `Max_Slots` table is not carried over. Cleanup on exception: the run record is a local in `Execute_Command` (step 3). |
| Checkpoints (§ 11.2 rows) | 4 | `Test_Middleware_Raise_Discards_Own_Effects_After_Next` (existing); new: checkpoint after two `Next` calls with a raise between them; a diagnostic reported before `Next` and kept after a raise below it. |

## Driver obligations for the wiring step (not claimed by the machine LLRs)

The machine decides; the driver and the context act. These obligations are checked at step 3 and step 4, not by
the machine LLRs (`llr_1_cmd.25` to `llr_1_cmd.49` state only what the machine decides).

* **Liveness before use** (llr_1_cmd.26): the driver checks `Is_Live` before it runs a continuation, and reports a
  stale one as a driver fault, not as a callback error.
* **Actual outcome reported** (ADR-0042 § 4, B-CB-2): the driver runs the action the machine returned and reports the
  real result of that call (the Boolean, the raise, the hook outcome), never a value it chose.
* **Freeze and hook flag enforced by the context** (llr_1_cmd.34, llr_1_cmd.46): the driver sets the context's
  `Frozen_Below` and `In_Hook` from the machine's indication before user code runs, and `Set_Exit_Code`,
  `Request_Exit` and `Clear_Error` consult them.
* **Messages and diagnostics stay with the driver** (llr_1_cmd.36, llr_1_cmd.40): the machine keeps no text; the
  driver keeps the failure text and the diagnostics it restores on a raise (checkpoint and snapshot).
* **Callback exclusivity** (llr_1_cmd.48): user code runs only through the driver's dispatch (B-CB-1, B-CB-2).
* **Reconcile the hook LLRs** (llr_1_cmd.35 to llr_1_cmd.39, llr_1_cmd.49 against `llr_3_hooks`): before the flip, the
  hook statements and the machine statements must agree on the rejection and raise rules.
* **Mirror check** in test builds: after each machine call, the driver compares the context's observed status with
  the machine's, as the spike's `Finish` did.

## Step 3+4 decision (orchestrator, 2026-11-08)

Steps 3 and 4 are one change. Evidence (`libs/cli` on `main` 7dbe038): every run enters a chain stage, and the
machine's `Next` returns `Run_Stage` for the pre-prerequisites stage and for the handler stage even with zero
middleware. The stage's actions (`Enter_Middleware`, `Run_Handler`, `Chain_End`) come only from `Chain_Next`, and a
middleware reaches the machine only through its continuation. So a loop without the chain protocol cannot run any
test. `Stage_Done` cannot stand in for a raise (it takes no raise information).

* `Proceed` (Off driver) runs the machine's chain: `Chain_Next` for the caller frame, then the frame (middleware or
  handler), then `Frame_Returned`, then `Settle`.
* The `Chain` value holds the run's `Machine` (`Chain.Run`). No access value, no table. `Chain_State` was already gone.
  `Chain` keeps only the driver's data: the stage's middleware, the handler, the raised message and state, the
  checkpoint and its diagnostics.
* `Execute_Command` is the loop: `Next`, then perform the action, then report, until `Stop`.
* Commit A (remove the dead `Phase_Middleware` branch) is **void**. The premise is wrong: `Proceed` sets
  `Phase_Middleware` before a middleware frame (`middleware_chain-callbacks.adb`), and a middleware that never calls
  `Next` leaves it in place, so the post hooks observe it (`execution.adb`, the comment at the post-hook point). The
  branch the plan named is the observed phase, not dead code. No code was removed for it.

## Driver obligations: mapping (step 3+4)

| Obligation (plan above) | Code | Test or check |
|---|---|---|
| Liveness before use (llr_1_cmd.26) | `Proceed` checks `Mach.Is_Live` before `Chain_Next`; a dead continuation is a `Driver_Fault` (driver fault, re-raised unchanged at the frame boundaries) | No test: user code cannot keep a continuation (the chain is limited, no access value). Decision by construction; the machine's `Stale_Token_Is_Rejected` trace covers the rule |
| Actual outcome reported (B-CB-2) | `Execute_Command`: `Predicate_Reported` takes the real `Evaluate_Predicate` result; `Pre_Hooks` / `Post_Hooks` take the real `Execute_Hooks_At_Point` outcome; a raise is the caught exception (`Frame_Raised`) | `Test_Predicate_Raise_Keeps_Exit_And_Is_Observed`, `Test_Predicate_Failure_Runs_Only_Pre_Stage_Middleware`, `Test_Predicate_Raise_Runs_Post_Hooks_Skips_Handler`; the hook suites |
| Freeze and hook flag enforced by the context (llr_1_cmd.34, .46) | `Settle`: `Context.State.Frozen_Below := Run.Current.Frozen` after every step. The hook flag is set by the hook engine around user code (`aclida-cli-hooks.adb`, `In_Hook`), which the machine mirrors | `Test_Middleware_Exit_After_Recorded_Failure_Is_Frozen`, `Test_Post_Hook_Exit_After_Recorded_Error_Is_Frozen` |
| Messages and diagnostics stay with the driver (llr_1_cmd.36, .40) | `Chain.Raised_Message` / `Raised_State` (first raise only, built under `Recording`), `Checkpoint_State` / `Checkpoint_Diag`; `Final` in `Execute_Command` | `Test_Second_Raise_Keeps_First_Message`, `Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message`, `Test_Raise_After_Next_Discards_Own_Error_Keeps_Handler_Exit` |
| Callback exclusivity (llr_1_cmd.48) | user code runs only through `Run_Middleware`, `Run_Handler` (both under `Proceed`), `Evaluate_Predicate` and `Execute_Hooks_At_Point`, all called from `Execute_Command` | structure (grep of the call sites); the existing suites |
| Reconcile the hook LLRs (llr_1_cmd.35 to .39, .49) | `Machine_Outcome` maps the hook outcomes; `Pre_Hooks` and `Post_Hooks` take the status from the machine's stop | `Test_Hook_Short_Circuit_Pre_Handler_Proceeds`; the hook suites; `Test_Raise_After_Next_Rejecting_Post_Hook_Keeps_Message` |
| Mirror check, after every step | `Settle`: `pragma Assert (Observe (Context) = Run.Current.Status)` | every test that runs a command (2473 per backend), including the Run-based tests |

Deviations, recorded here so the reviewer sees them:

* **Mirror check placement.** The plan asked for test builds only. The check is an explicit check in the driver
  (`Settle`), in every build; a mismatch raises `Driver_Fault`, not a callback error. This is what lets the Run-based
  tests be mirror-checked (a `Run` owns its context, so the test wrapper cannot see it).
  `Aclida_Execution_Mirror.Execute_Checked` (step 2) stays as a second, test-only check.
* **Predicates (superseded by step 6, 2026-11-08: one predicate per action, `Evaluate_All` removed).** At step 3+4 the driver answered each
  predicate action from that result: the predicates before the failing index hold, and the failing one is the
  rejection or the raise. `Evaluate_All` takes the context `in` and runs no context writes, so the single result is
  the real one.
* **Specs not ported.** `Test_Escaped_*` (the spike) cannot be expressed: a continuation cannot escape the stage in
  the limited `Chain` (a compile error or an accessibility error, ADR-0042 layer 2). The machine trace
  `Stale_Token_Is_Rejected` is the executable form of the rule.
* **`llr_1_cmd.50` stays `approved`.** Its only verification is a human review.

## Step 4 pins and step 5 (done, 2026-11-08)

Step-4 pins (commit `c3d2105f`, passing on the code they were written against): the chain's message-construction
failure propagates unchanged (`Test_Raise_Message_Failure_Propagates_Unchanged`; the seam is `Aclida.CLI.I18n.Activate`,
no production seam); the checkpoint of the latest `Next` with a raise between two `Next` calls
(`Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between`); a diagnostic reported before a `Next` kept after a raise below
it (`Test_Diagnostic_Before_Next_Survives_Raise_Below`). The `Test_Escaped_*` cases are not ported (ADR-0042 layer 2).

Step 5 (commit `5f8eae10`, narrowed by the orchestrator ruling of 2026-11-08, commit to follow), under the human's step-5
decision (option (a)): only `Middleware_Chain.Callbacks.Driver_Fault` is re-raised unchanged at a middleware or handler frame.
The driver's own checks raise it: the continuation check, the `Settle` mirror check (an explicit check, in every build), and
the conversion of a framework assertion that the driver's calls to the machine trigger (by the one-call wrappers `Drive_*` in `Middleware_Chain.Callbacks`, around each machine, observation and chain call). No wrapper covers user code: the translation seam and the raise-message construction keep a user exception's identity.
A user's `pragma Assert` or a library precondition violated by user code is a callback exception: a callback error, exit 3,
as before. The Recording rule is unchanged. The pinned test `Precondition_Failure_In_Middleware_Is_Callback_Error` is restored
to its earlier expectation. Pins added: a user assertion in a middleware and in the handler (callback error), and a driver
fault injected inside a frame propagating through an enclosing middleware. The message-construction pin now goes through an
enclosing frame. Hooks and predicates keep their own conversion (not in scope of this decision; the frame boundaries are).

## Proof of the wiring (2026-11-08, orchestrator decision)

* Driver-fault conversion (orchestrator ruling after the P1 review of `c5dbefb`): the broad `Assertion_Error` handlers of
  `Proceed` and `Execute_Command` are removed, because they also caught user exceptions raised during raise-message
  construction. The conversion is now one-call wrappers, `Drive_*` in `Middleware_Chain.Callbacks`: `Drive_Observe`,
  `Drive_Start`, `Drive_Next`, `Drive_Chain_Next`, `Drive_Frame_Returned`, `Drive_Stage_Done`, `Drive_Report_Predicate`,
  `Drive_Report_Hooks`, `Drive_Begin_Stage` and `Drive_Add`. `Settle` raises `Driver_Fault` explicitly. No wrapper encloses a
  callback, the translation seam, or a hook or predicate.

* `Execute_Command`: the body is `SPARK_Mode => Off`, as part of the B-CB-2 driver (`boundaries.md`). This removes the three
  legality errors of the body from the proof (FIXED in the baseline).
* `Insert_Middleware_Entry`: `Pre` (the registry is below `Max_Middleware`), `Post` (the count grows by one), and a loop
  invariant on the search position. The capacity check and the two `Register_*` postconditions that depend on it now prove
  (`execution.adb`, `execution.ads`).
* `Join_Failure_Message`: two NEW `precondition might fail` checks on the `String_Type` concatenation remain in SPARK. They are
  audited in `workflow/epull/join-failure-audit.md`, with the same reachability reasoning as the four accepted in
  `workflow/t3-3/first-failure-general-audit.md`. The root fix is the anystrings length postconditions.
* `prove_diff cli`: 81 findings now, 82 before; FIXED 3 (the legality errors), NEW 2 (audited). The baseline records exactly
  these.

## Step 7 (done, 2026-11-08): hooks and handler through the machine

What the step-3+4 driver already did, checked against the row: the handler runs as the last frame of the handler stage
(`Run_Handler` through `Proceed`); the pre and post handler points are answered from `Run_Hooks` with
`Execute_Hooks_At_Point` and `Report_Hooks`; the finalizers (`On_Finalize`) stay in the root command. The `llr_1_cmd.25`
to `.49` and `llr_3_hooks.*` statuses were already `implemented`. Not moved, by design: the other hook points (On_Initialize,
On_Parse_*, On_Validation_Failure, On_Command_Not_Found, On_Finalize) run in the root command, outside the execution
sequence; row 7 covers the pre and post handler points only.

What step 7 added:

* **In_Hook from the machine** (llr_1_cmd.46). `Pre_Hooks` and `Post_Hooks` set `Context.State.In_Hook` from the machine's
  flag (`Chain.Run.In_Hook`, set by `Emit_Hooks`) before the hook engine runs; `Settle` sets it back from the machine after
  the report. The hook engine still sets and restores the flag around each entry (it runs the non-machine points too), so
  the flag is held in both places. Test: `Test_Machine_Hook_Points_Hold_The_Flag` (`aclida_execution_tests`).
* **Stop mirror.** The loop keeps the `Stop` action's result (`Decided`). After the loop the driver's outcome must have the
  machine's status (`Machine_Status_Of`) and, where the status carries one, the machine's exit code; otherwise
  `Driver_Fault`. All existing suites pass, so the driver and the machine agree on every path they exercise.

Not needed: a machine change (the machine is unchanged by step 7); a new LLR (the statements are the existing ones).

## Step 8 (done, 2026-11-08): known limitations fixed; migration complete

Both limitations of the table below were decided by a human on 2026-11-08 and are fixed, one behaviour-change commit each:

* **Limitation 1, exit code** (commit `c3e985ec`, `fix(cli): a failure recorded before a Next freezes the exit code for the
  handler`). A failure recorded before a middleware's `Next` freezes the exit code for the handler and everything after it.
  Pins flipped: `Test_Outer_Error_Then_Handler_Exit_Is_Frozen` and the machine trace `Test_Outer_Error_Before_Next_Freezes_Exit`.
  `llr_1_cmd.34` changed (EARS text and decision). CHANGELOG `Changed`.
* **Limitation 2, failure texts** (commit: `fix(cli): report each later failure text once, wherever it stands`). A later
  failure text is reported once, matched as a whole entry; a text that contains a NUL is never looked up in the delimited key (it is matched only by exact equality with the first failure message) (the
  first attempt wrongly dropped `b` after `x<NUL>b`; the test pins it). `llr_1_cmd.22` text and decision. The three new
  `precondition might fail` findings in `Append_Failure_Text` are audited in `workflow/t3-3/first-failure-general-audit.md`
  (section "E-pull step 8") and accepted by the human with the same precedent as the audited concatenations; the baseline
  is updated for them (84 findings).

The ADR-0042 amendment of 2026-11-08 (plan step 8) records both decisions.

**Migration complete once step 8 is merged.** Step 8 is done on branch `track3/epull-step8-limitations` (not yet merged to
`main`); steps 1 to 7 are merged to `main` (step 1 the machine core; 2 the observed summary; 3+4 the wiring;
5 driver preconditions; 6 predicates one at a time, with the current command counted when the predicates stage begins; 7 the
hook flag and the stop check; 8 the two limitations). The machine, the driver, and the LLRs `llr_1_cmd.25` to `.49` are
`implemented`; `llr_1_cmd.50` stays `approved` by design (the human review). Open after the migration, none of them
blocking the E-pull shape:

* the anystrings length postconditions (the root fix of the `String_Type` concatenation findings, sibling repo);
* `libs/cli` does not pass GNATprove as a whole (KI-039); the machine unit is proved (0 unproved);
* the `shared.gpr` "no sources of language Ada" notice (pre-existing).

## Known limitations (on `main`, pinned)

0. **Handler raise after an earlier error (fixed on `main`, commit b6861651).** A middleware records an error, then
   its `Next` runs the handler, which raises. `Set_Phase (Handler)` used to clear the error phase at the handler's
   frame entry, so the restored state at the raise recorded no error and the run ended as a success with the exit
   code kept. `Set_Phase` now keeps `Phase_Error` while a failure is recorded (first failure wins, llr_1_cmd.22).
   The machine's `Set_Phase` follows that rule, so `llr_1_cmd.42`'s recorded-error branch holds, and
   `Test_Handler_Raise_After_Earlier_Error_Keeps_Error` asserts the error's status and exit code are kept.
   This branch (`track3/epull-phase1b`) is based on `main` after that fix.

## Reviewer checklist (E-pull machine LLRs)

* **`llr_1_cmd.50` (no callback):** the unit is `SPARK_Mode On`, and its with clauses name only `Aclida.Defaults` and
  `Aclida_Cli_Config` (constants). The body has no with clause. Any change adds a with clause or an access type to the
  unit: stop and re-check that no callback can be reached before approving it.
* **`llr_1_cmd.48` (action kinds):** a change to `Next`'s postcondition or precondition must keep the proof at 0 unproved.

1. **Outer error, then handler exit 4 (FIXED in step 8, commit `c3e985ec`).** A middleware writes an error before its `Next`; the handler sets exit
   code 4; the run ends with exit 4 and the outer message. The pin is
   `Test_Outer_Error_Then_Handler_Exit_Four_Overwrites_Code` (`c7f4fe7d`). The cause is the freeze rule: a failure
   written before `Next` is not frozen. **Fix step: 8.** This is a behaviour change. Decision needed: freeze the
   outer frame's exit code at its failure write (then the pin expects exit 1). It does not belong in the
   migration commits, because a migration must not change behaviour.
2. **Non-adjacent repeated failure texts (FIXED in step 8).** `Append_Failure_Text` skips a text only when it equals the first
   message or the text appended last. The texts `b`, `c`, `b` (with `b` not the first) report `b; c; b`. No pin
   exists yet. **Fix step: 8,** with a new pin (the test is added in step 8 with the fix). Decision needed: a
   dedupe over the whole reported list, or keep the current rule.

## Decisions needed from a human (not decided here)

* **Step 5, driver precondition failures — DECIDED (human, 2026-11-08): option (a), the chain re-raises
  `Assert_Failure` unchanged.** Original alternatives, kept for the record: (a) the chain re-raises `Assert_Failure` unchanged (a
  contract failure is a driver fault, not a callback error); (b) driver checks become results, not exceptions.
  Option (a) is the smaller change. Either way the pinned test changes in step 5.
* **Step 8, the two limitations — DECIDED (human, 2026-11-08).** (1) Outer error before `Next`, then handler
  exit 4: keep the recorded error's exit code (strict first failure wins; the exit code is frozen for the handler
  and everything after it once an enclosing frame has recorded a failure). (2) Repeated failure texts: deduplicate
  all texts, whatever their position (`b; c`, never `b; c; b`). The pins flip in the commits that implement them.

## Phase 1 scope (this commit)

* `Aclida.CLI.Execution_Machine`: `Start`, `Next` (top-level sequencing), `Report_Predicate`, `Report_Hooks`,
  `Chain_Next`, `Frame_Returned`, `Stage_Done`. SPARK On, `Global => null`, no text, no access type, no package
  variable.
* `aclida_execution_machine_tests`: traces that mirror the spike scenarios and the status-corner pins of
  `aclida_middleware_outcome_tests`. Traces are pure: the test plays the driver and reports the outcomes.
* Proof: `gnatprove --level=2` on the new unit, 0 unproved. `prove_diff cli` NEW 0.
* Not in phase 1: wiring, the continuation representation in `Chain`, predicates through the machine, the two
  limitation fixes.
