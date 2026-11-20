# Spike S1: middleware `Next` in the E-pull shape

* Kind: study (prototype, proof and test results, recommendation). Input to the ADR-0042 § 4 decision on S1. Not a decision.
* Date: 2026-11-07. Revised after review: the first version was NOT ACCEPTED (fix packet, same branch).
* Branch: `track3/s1-middleware-next-spike` (off `main` b1aa638). No change under `libs/`.
* Spike: `spikes/s1-middleware-next/` (standalone Alire crate, not part of `libs/cli`).
* Gate: ADR-0042 § 4, "Spike S1 is required before E-pull". Boundary register: `docs/proof/boundaries.md` (B-CB-1, B-CB-2).
* Requirements followed: `llr_1_cmd.17`, `.20`, `.21`, `.22`, `.23`, `.24` (`requirements/llr/llr_1_cmd.yaml`); spec `docs/tech-specs/middleware-chain.md`; behaviour read from `libs/cli` (`aclida-cli-execution.adb` 240-583, `aclida-cli-middleware_chain-callbacks.adb`, `aclida-cli-hooks.adb`, `aclida-cli-context.ads/.adb`).

## 1. Summary

* Shape (a) holds on the proof boundary below. The core proves one-shot `Next`, progress, preservation, LIFO return, the chain's outcome classification, and the rule that a dead continuation is rejected.
* The four review findings are addressed (section 9): the continuation holds no access value; the status freeze is removed (main reads the state after the chain returns); all 40 middleware and error-propagation tests of `aclida_execution_tests.adb` are ported with their assertions (no exclusions; deviations listed in section 6); progress, preservation and per-action checks are in the contracts and the tests.
* Result: 46 of 46 tests pass. The core proves at level 2 with nothing unproved. The negative controls are caught, except the generation counter, which is redundant (8.3).
* Open points and findings are in section 8; the one that changes the migration is 8.2 (contract failures inside a chain surface as callback errors).

## 2. Setup and tool versions

| Item | Value |
|---|---|
| GNAT front end | GNAT 15.2.0 (`alr exec -- gnat --version`) |
| GNATprove | 15.1.0 (Alire crate `gnatprove 15.1.0`), SPARK 2022 mode |
| Why3 | 1.7.1+git |
| Provers | Alt-Ergo 2.6.0, CVC5 1.2.1, Z3 (bundled with gnatprove 15.1.0) |
| Build | `alr build` in `spikes/s1-middleware-next/`; switches `-gnat2022 -gnatwa -gnatwe -gnata -g` |
| Proof | `alr exec -- gnatprove -P s1_middleware_next.gpr -j0 --level=2 --report=all --output=oneline` |
| Run | `alr run` (the test driver, `-gnata`: contracts checked at run time) |

Crate layout:

| File | SPARK | Role |
|---|---|---|
| `src/s1_machine.ads/.adb` | On, `Global => null` | The proved core: `Next_Action`, `Frame_Returned`, `Stage_Done`, `Start`, `Chain_Kind_Of`. Never calls user code. |
| `src/s1_context.ads/.adb` | Off | Execution context (phase, error, exit code, should-exit) and the reported diagnostics, as libs/cli defines them. |
| `src/s1_engine.ads/.adb` | Off | `Execute_Command` (line-for-line port of `aclida-cli-execution.adb`), the chain driver `Proceed`, the hook dispatcher, the run table. The only caller of user code (B-CB-2). |
| `src/s1_tests.ads/.adb` | Off | The 40 ported libs middleware tests, the 6 added tests, the harness. |
| `src/s1_middleware_next.adb` | Off | Main: calls `S1_Tests.Run_All`. |

## 3. Design

### 3.1 Frames and the core

Frame 0 is the stage entry. Frames 1..Count are the middleware in registration order. Frame Count+1 is the handler. The running frame calls `Next_Action` with its token. `Frame_Returned` kills the token of the frame that returned and makes its caller the running frame. The core keeps an observed summary of the run context (`Clean`, `Nonzero_Exit`, `Error`), the snapshot and checkpoint of that summary per frame, and the raised flag with the first raising frame.

The core emits four actions: `Noop` (a repeated call, or a call after a raise), `Chain_End` (the first call of a frame that finds nothing left), `Enter_Middleware`, `Run_Handler`.

### 3.2 Continuations: no access values (finding P1-a)

A `Continuation` is a plain record: a run-table slot index, a run id, and a core token. It holds no access value. `Proceed` resolves it in this order:

1. the slot index is in range, the slot is active, and the slot's run id equals the continuation's run id;
2. the core's `Is_Live` on the token (the frame is the running frame and its generation is current);
3. only then `Next_Action`.

A continuation kept after its stage returned names an inactive slot, or a slot reused under another run id. Step 1 rejects it before any run state is read. A continuation of a frame that already returned passes step 1 and fails step 2. Both paths count a stale rejection and run nothing. The run table is fixed (`Max_Slots` = 8), so every read is of valid memory. There is no `Unchecked_Access` and no access type in the continuation.

### 3.3 Status: no freeze (finding P1-b)

On `main`, `Execute_Command` takes the raised result from the context after the whole chain returns (`aclida-cli-execution.adb:459-461`, `Raised_Callback_Result`), and records error and exit code 3 before the post hooks (`Record_Raised_Outcome`). An enclosing middleware that resumes after an inner raise can therefore change the state, and the change decides the status. The first version froze the status at the raise, which diverged. The core now has no freeze:

* `Frame_Returned` on a normal return sets the observed summary to the summary the driver saw, even after an earlier raise (contract: `M.Observed = Observed_In`).
* `Stage_Done` takes the summary at the end of the chain, and `Chain_Kind_Of (Raised, Observed)` gives the outcome: not raised; keep the error (`Error`); keep the exit code (`Nonzero_Exit`); callback error (`Clean`, exit 3).

### 3.4 Sequence: one middleware calls `Next`

```mermaid
sequenceDiagram
  participant MW as Middleware i (user code, Off)
  participant P as Proceed (Off driver, B-CB-2)
  participant C as S1_Machine (SPARK core)
  MW->>P: Proceed (Next, Context)
  P->>P: resolve slot; check run id
  P->>C: Next_Action (M, Tok of frame i)
  C-->>P: Enter_Middleware (frame i+1, token)
  P->>P: Set_Phase Middleware; snapshot context
  P->>MW: call middleware i+1 (Child, Context)
  Note over MW,P: nested: a Proceed inside i+1 re-enters the rest of the chain
  MW-->>P: returns, or raises (exception)
  P->>C: Frame_Returned (token, Returned or Raised, Observed)
  C-->>P: Restore_Choice (Keep, From_Snapshot, From_Checkpoint)
  P->>P: restore context and diagnostics as chosen; checkpoint
  P-->>MW: Proceed returns
```

### 3.5 States

```mermaid
stateDiagram-v2
  state "Frame: not yet entered" as Idle
  state "Frame: running (Next not yet called)" as Running
  state "Frame: running, Next consumed" as Consumed
  state "Frame: returned (token dead)" as Returned
  [*] --> Idle
  Idle --> Running: Next_Action enters the frame
  Running --> Consumed: first Next_Action (Enter, Run_Handler or Chain_End)
  Consumed --> Consumed: later Next_Action is a Noop (one-shot)
  Running --> Returned: Frame_Returned
  Consumed --> Returned: Frame_Returned
  Returned --> [*]
```

```mermaid
stateDiagram-v2
  [*] --> Clean
  Clean --> Nonzero_Exit: handler or middleware sets exit code (observed)
  Clean --> Error: error set (observed)
  Nonzero_Exit --> Error: error set later (observed)
  Error --> Error: a later exit code does not clear it
  Clean --> Callback_Error: raise on a clean state (Chain_Kind_Of, then exit 3)
  Nonzero_Exit --> Keep_Exit_Code: raise keeps the exit code
  Error --> Keep_Error: raise keeps the error
```

## 4. What the proof covers, and what is trusted

### 4.1 Proved (GNATprove, level 2)

| Property | Where | Result |
|---|---|---|
| One-shot `Next`: a second call, or a call after a raise, is `Noop` and changes nothing | `Next_Action` postcondition | proved |
| Progress: an available middleware or handler is emitted first; `Chain_End` only when nothing is left | `Next_Action` postcondition | proved |
| Preservation: `Well_Formed`, count, handler flag, summary and raised flag are kept by each step | `Next_Action`, `Frame_Returned` postconditions | proved |
| Registration order: the entered frame is `Entered + 1`, and only the next one | `Next_Action` postcondition | proved |
| LIFO return: only the innermost frame returns, so after-parts run in reverse entry order | `Frame_Returned` precondition `Is_Live`; postcondition `Activation = Tok.Frame - 1` | proved |
| A returned frame's token is dead | `Frame_Returned` postcondition `not Is_Live` | proved (by `Activation`; see 8.3) |
| Summary after a raise is the restored summary; after a normal return it is the observed one (no freeze) | `Frame_Returned` postcondition | proved |
| Outcome classification of a raised chain | `Chain_Kind_Of` (expression function), `Stage_Done` postcondition | proved |
| No user code, no hidden state in the core | `Global => null` on every subprogram; no access type; no package variable | proved (flow analysis) |

### 4.2 Trusted (not proved)

* **B-CB-2, the driver.** `Execute_Command`, `Proceed`, the hook dispatcher and the context operations are Off code. They run the actions the core returned, and they report the observed outcome. Checked at run time, not proved: (a) the core's contracts are compiled in (`-gnata`), so every driver call is checked against its pre- and postconditions; (b) the mirror check in `Finish` raises `Program_Error` when the restored context disagrees with the core's summary on a first raise; (c) `Check_Pairs` compares every `Enter_Middleware` and `Run_Handler` the core emitted with the callback the driver really called, in order, with the same frame (section 6.3).
* **The sequencing of `Execute_Command`** (pre stage, predicates, pre hooks, handler stage, post hooks, the error-phase rules) is driver code, a line-for-line port of `aclida-cli-execution.adb`. It is tested by the ported tests, not proved. The classification of a raised chain is the only decision it takes from the core.
* **Contract violations inside a chain are callback errors.** A failing precondition raised inside `Proceed`, called from a middleware, propagates into that middleware and is caught by the chain as a raise (finding 8.2).
* **B-CB-1, the user code.** Any effect is possible. Only the driver's reports are seen.
* **Trust points of the implementation:** the `Context` is passed as an `in out` parameter, the same object throughout a stage; the run table is package state of the Off driver.

## 5. Proof results

Quoted from `obj/gnatprove/gnatprove.out` after the final run (`gnatprove-level2.txt` holds the full output):

```
SPARK Analysis results        Total        Flow                             Provers   Justified   Unproved
Data Dependencies                 4           4                                   .           .          .
Initialization                    5           5                                   .           .          .
Run-time Checks                   5           .                            5 (CVC5)           .          .
Functional Contracts              4           .    4 (CVC5 86%, Trivial 12%, Z3 2%)           .          .
Termination                       5           5                                   .           .          .
Total                            23    14 (61%)                             9 (39%)           .          .
max steps used for successful proof: 2
```

Every check is proved (`Unproved` empty; no `medium` or `high` message). `Functional Contracts` = 4: `Start`, `Next_Action`, `Frame_Returned`, `Stage_Done`. `Run-time Checks` = 5, the range and index checks of the core. The Off units are skipped.

## 6. Test results

### 6.1 Per-test (`alr run`, `test-output.txt`)

```
S1 test driver: libs/cli middleware tests on the proved core
PASS  Test_Single_Middleware
PASS  Test_Middleware_Chain
PASS  Test_Middleware_Wrapping
PASS  Test_Global_Middleware
PASS  Test_Middleware_Error
PASS  Test_Middleware_Raise_Before_Next
PASS  Test_Middleware_Raise_After_Next_Handler_Ok
PASS  Test_Middleware_Raise_After_Next_Handler_Error
PASS  Test_Middleware_Raise_After_Next_Handler_Exit_Code
PASS  Test_Middleware_Raise_Discards_Own_Effects_Before_Next
PASS  Test_Middleware_Raise_Discards_Own_Effects_After_Next
PASS  Test_Middleware_Report_Then_Raise
PASS  Test_Middleware_Raise_Stops_Rest_Of_Chain
PASS  Test_Middleware_Raise_Pre_Stage
PASS  Test_Middleware_Raise_Runs_Post_Hook
PASS  Test_Middleware_Raise_Before_Handler_Runs_Post_Hook
PASS  Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook
PASS  Test_Middleware_Raise_Then_Post_Hook_Raises
PASS  Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3
PASS  Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code
PASS  Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook
PASS  Test_Middleware_Pre_Stage_Error_Skips_Post_Hook
PASS  Test_Middleware_Handler_Exception_Is_Callback_Error
PASS  Test_Handler_Raise_After_Exit_Code_Is_3
PASS  Test_Handler_Raise_Under_Two_Middlewares
PASS  Test_Handler_Raise_Runs_Post_Hook_Once
PASS  Test_Handler_Raise_Discards_Report
PASS  Test_Handler_Raise_Post_Hook_Observes_Error
PASS  Test_Middleware_Raise_Post_Hook_Observes_Error
PASS  Test_Exit_Four_Then_Middleware_Raise_Observes_4
PASS  Test_Raising_Post_Hook_Ends_Its_Point
PASS  Test_Middleware_Short_Circuit_No_Next
PASS  Test_Middleware_Chain_Is_Per_Run
PASS  Test_Middleware_Priority
PASS  Test_Middleware_Next_Called_Twice
PASS  Test_Nested_Middleware_Chains_Independent
PASS  Test_Second_Next_After_Short_Circuit_Is_No_Op
PASS  Test_Error_From_Handler
PASS  Test_Error_From_Middleware
PASS  Test_Error_From_Post_Hook
PASS  ADDED Test_Escaped_Continuation_After_Stage_Is_Rejected
PASS  ADDED Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected
PASS  ADDED Test_Driver_Per_Action_Pairs
PASS  ADDED Test_Driver_Action_Kinds
PASS  ADDED Test_Outer_Error_After_Inner_Raise_Is_Kept
PASS  ADDED Test_Outer_Exit_After_Inner_Raise_Is_Kept

Tests: 46, passed: 46, failed: 0
Stale continuations rejected in the session: 3; per-action pairs checked: 84; stages checked: 95
```

The first 40 are the libs middleware and error-propagation tests (`aclida_execution_tests.adb` lines 1032-1837), in file order, with the same inputs, the same registrations (including priorities), the same expected statuses and exit codes, the same log strings (`Get_Log`), the same diagnostic counts, and the same hook observations. The 6 `ADDED` tests are not in libs; section 6.4 says why.

### 6.2 Why every libs test is ported, and what is not identical

Every test body was read in full. None is excluded. The following deviations are of form, not of assertion:

| Deviation | Tests affected | Why it does not change the assertion |
|---|---|---|
| `Hook_Ctx` parameter of the named post hook is dropped | `Test_Middleware_Raise_Rejected_*` (2) | The libs body does not read it (`pragma Unreferenced`). |
| Messages built from exceptions use the libs template, with the command id in place of the command name | the raise tests | No ported test asserts the command name. Non-emptiness is asserted and holds. |
| `String_Type` (anystrings) is `String` / `Unbounded_String` | all | The spike is standalone. The libs backend matrix (`STRING_TYPE`) is not exercised. See 8.4. |
| Predicates are not modelled (none is registered in the ported tests) | none | The predicate stage is skipped. A migration must model it. |
| `Execution_Result` is one record with an `Exit_Code` field, not a discriminated variant | all reading an exit code | The tests use `Exit_Code_Of`, `Error_Message_Of`, `Is_Success`, `Status` and `Callback_*`, which keep their values. `Exit_Code_Of`'s precondition is not enforced. |
| `Diagnostics.Reported` is `S1_Context.Reported` (package state), cleared before each test | the diagnostics tests | The libs test set-up clears it; the snapshot and restore of it are the same. |

### 6.3 Per-action checks (P2-a)

Every stage checks its trace: each `Enter_Middleware` and `Run_Handler` the core emitted is paired, in order, with a callback the driver invoked, with the same frame kind and frame index (`Check_Pairs`, `Finish`). `Chain_End` has no callback; `Noop` is not a callback either. Counts over the session: 84 pairs, 95 stages. `Test_Driver_Action_Kinds` checks the kinds separately: a middleware that calls `Next` twice, with a handler, yields two pairs (`Enter`, `Run_Handler`), one `Noop` (the second call), and one `Chain_End` (the pre stage).

### 6.4 Added tests

* `Test_Escaped_Continuation_After_Stage_Is_Rejected`: a continuation kept in a variable that outlives the stage is used after it returned: rejected, no log written. After slot reuse under a new run, the old continuation used mid-run is rejected.
* `Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected`: a continuation of an inner frame, used by the outer middleware after the inner frame returned: rejected by the token.
* `Test_Driver_Per_Action_Pairs`, `Test_Driver_Action_Kinds`: section 6.3.
* `Test_Outer_Error_After_Inner_Raise_Is_Kept`, `Test_Outer_Exit_After_Inner_Raise_Is_Kept`: an outer middleware that sets an error or an exit code after its inner raise. The status follows the state (`Exec_Middleware_Error` with the outer message; `Exec_Success` with exit 5). These check the removal of the freeze (3.3). Main is read from the code; no libs test covers this case.

### 6.5 Negative controls

Each control was applied, observed, and reverted. The final tree has none of them (`grep MUTANT` is empty).

| Control (each applied alone unless stated) | Result |
|---|---|
| Core: one-shot guard removed from `Next_Action` | `gnatprove`: one `medium: postcondition might fail` on the `Next_Action` postcondition |
| Core: progress lost (`Enter_Middleware` never emitted when a middleware is available) | `gnatprove`: `high: postcondition might fail` on the `Next_Action` postcondition |
| Core: generation bump removed from `Frame_Returned` | still proved, no message (8.3) |
| Driver, three mutants together: exit 3 changed to 4 on callback errors; no restore to the snapshot; token check before `Next_Action` removed | 14 of 46 tests fail. Four show `PROGRAM_ERROR: driver context disagrees with the core` (the mirror check). The token removal shows as a contract failure raised inside the middleware, which the chain reports as a callback error (8.2), so `Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected` fails on its stale count and log. The three were not applied separately; the mutants were reverted together. |

## 7. Decision table (ADR-0042 § 4 acceptance, and the review packet)

| Criterion | Status | Evidence |
|---|---|---|
| Shape (a) proved at level 2 for the one-shot behaviour | **met** | `Next_Action` postcondition, level 2 (section 5). A second `Next` is a no-op, per `llr_1_cmd.20` (decision of the reviewer). |
| An escaped continuation is invalid, and detected before any dereference | **met** | No access value in `Continuation`; slot and run-id check first (`Test_Escaped_Continuation_After_Stage_Is_Rejected`); core token for a returned frame (`Test_Escaped_Continuation_Of_Returned_Frame_Is_Rejected`). |
| A nested run gets its own chain (a nested `Execute_Command`; a nested public `Run` is rejected, ADR-0013) | **met** | Each stage takes a run slot; nested `Execute_Command` runs in its own slot (`Test_Nested_Middleware_Chains_Independent`). |
| The existing middleware tests pass against the prototype, assertions ported faithfully, none excluded | **met, with the deviations of 6.2** | 40 of 40 libs tests ported; 40 of 40 pass; 6 added tests pass. |
| Status freeze matches `main` | **met** (freeze removed) | 3.3; the added outer-effect tests. |
| Progress and preservation in the contracts | **met** | `Next_Action` and `Frame_Returned` postconditions; progress mutant rejected. |
| Per-action-kind check against observed callbacks | **met** | 6.3; `Check_Pairs` runs at every stage. |
| Spike `alr build` clean | **met** | No warning, no error (`-gnatwa -gnatwe`). |
| `git diff --stat main...HEAD -- libs` empty | **met** | Section 10. |

## 8. Findings and open points

1. **Second `Next` is a no-op.** The ADR paragraph says "an error". The LLR and `main` say no-op (`llr_1_cmd.20`), and the spike follows that, as the reviewer decided. The ADR wording is to be corrected separately.
2. **A contract violation inside a chain becomes a callback error.** The chain catches every exception of a middleware. A precondition failure raised by `Proceed` (run-time check, `-gnata`) therefore reaches the run as a raise, not as a driver fault. This is the right trust result for user code, but it hides driver faults. For the migration: check driver preconditions outside the chain (in a test build), and keep release builds on the same rule.
3. **The generation counter is redundant in this model.** After a return, `Activation` is the parent frame, so an old token already fails `Is_Live` through `Tok.Frame = Activation`; the mutant of 6.5 is still proved. The counter is kept as defence in depth, and the proof rests on `Activation`. The run-id check (3.2) is a separate, necessary check: it is what detects a continuation after its stage returned.
4. **Strings.** The spike uses `Unbounded_String`, not `anystrings`. The libs backend matrix (`standard`, `wide_string`, `uxstring`, `vss`, `wide_wide_string`) is not exercised here. This is a limit of the spike; the migration must run the ported tests on every backend.
5. **Predicates are not modelled.** No ported test registers a predicate, so the predicate stage is trusted and untested here.
6. **The status rule follows `main`, which the libs tests exercise only partly.** The added tests cover the outer-effect case. Whether `main` yields the same status in every corner (an outer middleware that sets an error after an inner raise, then a post hook that rejects) is what the migration tests must pin.

## 9. Response to the review packet

| Item | Response | Where |
|---|---|---|
| P1-a: escaped continuation, lifetime | The continuation holds no access value. Slot index, run id and token; checks before any read. The real escape (kept past the stage, used later) is tested. `Unchecked_Access` is gone. | 3.2, 6.4 |
| P1-b: status freeze | Removed. The status follows the state at chain end, as on `main`. Outer effects after an inner raise are modelled and tested. Snapshot and checkpoint of the raising frame, and what post hooks observe, are modelled (`Observe_*` tests). | 3.3, 6.4 |
| P1-c: port the assertions, read each body, no partial modelling | All 40 libs tests ported, read in full, with their inputs and assertions; deviations of form listed. The chain and `Execute_Command` (pre stage, pre hooks, handler stage, post hooks, error phases) are modelled, not only the chain. | 6.1, 6.2 |
| P2-a: contracts, progress, preservation, per-action check | Progress and preservation in `Next_Action` and `Frame_Returned`; per-action pairs checked at each stage; two mutants (progress, one-shot) rejected by the prover. | 4.1, 6.3, 6.5 |
| P2-b: migration plan §11 with explicit regression tests | Section 11 lists the regression tests for each named item. | 11 |

## 10. Gate

* Spike build: clean (section 2). Proof: section 5, `medium`/`high` count 0. Tests: 46/46 (section 6.1). `libs` diff: empty (checked after the commits, below).

## 11. Migration plan for `libs/cli` (not started; no change under `libs/` in this spike)

### 11.1 Units touched, in order

| Unit | Change |
|---|---|
| `Aclida.CLI.Middleware_Chain` (spec) | `Chain` keeps its limited shape and takes the core's `Machine` for position and summary. Handle and `Init`/`Add` stay. `Diagnostic_Snapshot` stays on the driver side. |
| `Aclida.CLI.Middleware_Chain.Callbacks` | `Proceed` body becomes the driver: `Next_Action`, run the action, `Frame_Returned`, restore as chosen, checkpoint. `Global` stays `In_Out => User_Code.World` (B-CB-2 is then the driver). |
| `Aclida.CLI.Execution` | `Run_Middleware_Stage` takes the chain result from `Stage_Done`/`Chain_Kind_Of`; `Raised_Callback_Result` and `Record_Raised_Outcome` keep their shape. Exit codes and `Should_Exit` stay in the context. |
| `docs/tech-specs/middleware-chain.md` | The chain section rewritten for the core; B-CB-2 named; "Not verified by a test" replaced by the escape tests. |
| `requirements/llr/llr_1_cmd.yaml` | `llr_1_cmd.21`: `implemented_by` gains the core and the driver; text unchanged. `.20`, `.22`, `.23`: `implemented_by` updated. Each change traced with `meta.decision`. |
| `docs/proof/boundaries.md` | B-CB-2 entry for the driver; B-CB-1 narrowed to user code. |
| `libs/cli/tests` | Existing middleware tests unchanged (regression). New tests from section 11.2. |

### 11.2 Explicit handling and regression tests (P2-b)

| Item | Handling in the migration | Regression test (libs) |
|---|---|---|
| State checkpoints (raise after `Next`, own effects discarded, the outcome below kept) | The core's checkpoint is the summary; the driver restores the full state from its checkpoint. | `Test_Middleware_Raise_Discards_Own_Effects_After_Next` (existing); add: checkpoint after two `Next` calls with a raise between them. |
| State snapshot (raise before `Next`) | Restore from the snapshot taken at `Enter`, after `Set_Phase Middleware` (as on `main`). | `Test_Middleware_Raise_Discards_Own_Effects_Before_Next` (existing). |
| Diagnostic checkpoints | The diagnostics are part of the snapshot and of the checkpoint; restored with the state. | `Test_Middleware_Report_Then_Raise`, `Test_Handler_Raise_Discards_Report` (existing); add: a diagnostic reported before `Next` and kept after a raise below it. |
| Callback message and exit 3 | `Raised_Callback_Result` on the state at chain end; message on the first raise only. | `Test_Middleware_Raise_Before_Next`, `Test_Middleware_Raise_After_Next_Handler_Ok` (existing); add: the message names the first raising frame when a second one raises. |
| Recording failures (ADR-0042 layer 4) | A failure while the raise message is built propagates through the frames; the core does not model it. Kept in the driver with the `Recording` flag. | New: a raise whose message construction fails propagates unchanged. |
| Post-hook observations | The hook sees the recorded state (error, exit 3, message). | `Test_Middleware_Raise_Post_Hook_Observes_Error`, `Test_Handler_Raise_Post_Hook_Observes_Error`, `Test_Exit_Four_Then_Middleware_Raise_Observes_4` (existing). |
| Enclosing effects after an inner raise | The status follows the state at chain end; no freeze. | New: `Test_Outer_Error_After_Inner_Raise_Is_Kept`, `Test_Outer_Exit_After_Inner_Raise_Is_Kept` (the added tests of 6.4). |
| Contract failures in the driver (8.2) | Preconditions checked in test builds, outside the chain. | New: a driver precondition failure is reported as a driver fault, not a callback error. |
| Continuation lifetime | `Chain` is limited, so a copy is impossible; a kept reference to a released chain is caught by Ada accessibility at compile time for local access, and must be checked at run time if the design changes to a run table. | `Test_Escaped_Continuation_*` (spike) to port once the continuation design is chosen. |

### 11.3 Risks

* **Status kind vs context value.** The core carries the summary; the libs context carries the exit code and `Should_Exit`. The driver restores the full context from the checkpoint, and the mirror check (`Finish`) must be kept in test builds.
* **The status rule** must match the libs behaviour in every corner (8.6) before the migration.
* **Recording rule** (ADR-0042 layer 4): kept in the driver.
* **`Max_Middleware`** must be `Aclida_Cli_Config.Max_Middleware` (the spike uses 6).
* **Predicates** (8.5) and the **backend matrix** (8.4): not modelled here; must be covered in the migration.
* **Recursion depth** is `Max_Middleware + 1`, as today.

## 12. Files

* `spikes/s1-middleware-next/src/s1_machine.ads`, `s1_machine.adb` (core)
* `spikes/s1-middleware-next/src/s1_context.ads`, `s1_context.adb` (context and diagnostics)
* `spikes/s1-middleware-next/src/s1_engine.ads`, `s1_engine.adb` (Execute_Command and the chain driver)
* `spikes/s1-middleware-next/src/s1_tests.ads`, `s1_tests.adb` (the ported tests)
* `spikes/s1-middleware-next/src/s1_middleware_next.adb` (main)
* `spikes/s1-middleware-next/gnatprove-level2.txt` (proof output), `test-output.txt` (test output)
