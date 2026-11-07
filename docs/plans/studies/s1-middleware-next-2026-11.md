# Spike S1: middleware `Next` in the E-pull shape

* Kind: study (prototype, proof and scenario results, recommendation). Input to the ADR-0042 § 4 decision to accept S1. Not a decision.
* Date: 2026-11-07
* Branch: `track3/s1-middleware-next-spike` (off `main` b1aa638). No change under `libs/`.
* Spike: `spikes/s1-middleware-next/` (standalone Alire crate, not part of `libs/cli`).
* Gate: ADR-0042, section 4 ("E-pull"), paragraph "Spike S1 is required before E-pull". Boundary register: `docs/proof/boundaries.md`, B-CB-1 and B-CB-2.
* Requirements followed: `llr_1_cmd.17`, `.20`, `.21`, `.22`, `.23`, `.24` (`requirements/llr/llr_1_cmd.yaml`); spec `docs/tech-specs/middleware-chain.md`.

## 1. Setup and tool versions

| Item | Value |
|---|---|
| GNAT front end | GNAT 15.2.0 (`alr exec -- gnat --version`) |
| GNATprove | 15.1.0 (Alire crate `gnatprove 15.1.0`), SPARK 2022 mode |
| Why3 | 1.7.1+git |
| Provers | Alt-Ergo 2.6.0, CVC5 1.2.1, Z3 (bundled with gnatprove 15.1.0) |
| Build | `alr build` in `spikes/s1-middleware-next/` |
| Proof | `alr exec -- gnatprove -P s1_middleware_next.gpr -j0 --level=2 --report=all --output=oneline` |
| Run | `alr run` (the scenario driver) |

Crate layout (copied from `spikes/world-prototype/`):

| File | SPARK | Role |
|---|---|---|
| `src/s1_machine.ads/.adb` | On, `Global => null` on every subprogram | The proved core: `Next_Action`, `Frame_Returned`, `Hook_Done`, `Start`. Never calls user code. |
| `src/s1_driver.ads/.adb` | Off | `Proceed` (the continuation), `Execute_Stage`, `Finish`. The only caller of middleware, handler and hook (B-CB-2). |
| `src/s1_starter.ads/.adb` | Off | Test support for the nested scenario: a middleware that runs a whole inner stage. |
| `src/s1_middleware_next.adb` | Off | Scenario driver: 35 rows, one per ported scenario. |

## 2. Shape chosen: (a), continuation re-entering the driver

The user middleware keeps its shape. It receives a `Continuation` and calls `Proceed` in the middle of its body:

```ada
procedure Audit (Next : in out Continuation) is
begin
   --  before the handler
   Proceed (Next);   --  driver asks the core, runs the next action
   --  after the handler
end Audit;
```

`Proceed` is re-entrant. Each call asks the core for one action (`Next_Action`), runs it, and reports the outcome (`Frame_Returned`). The rest of the chain is run by the driver's recursion, so the core keeps no call stack. Recursion depth is bounded by `Max_Middleware` (6 in the spike).

Shape (b), the Before/After split, was not needed: shape (a) is proved (section 5), so (b) was not evaluated. The ADR already rules it out as an API break.

### Sequence: one middleware calls `Next`

```mermaid
sequenceDiagram
  participant MW as Middleware i (user code, Off)
  participant P as Proceed (Off driver, B-CB-2)
  participant C as S1_Machine (SPARK core)
  MW->>P: Proceed (Next)
  P->>C: Next_Action (M, Tok of frame i)
  C-->>P: Enter_Middleware (frame i+1, its token)
  P->>MW: call middleware i+1 with Child
  Note over MW,P: nested: a Proceed inside i+1 re-enters the rest of the chain
  MW-->>P: returns, or raises (exception)
  P->>C: Frame_Returned (token, Returned or Raised, Observed)
  C-->>P: Restore_Choice (Keep, From_Snapshot, From_Checkpoint)
  P->>P: put the context back as chosen, save checkpoint
  P-->>MW: Proceed returns
```

The driver never lets user code run unless the core asked for it, and it always reports the outcome it observed. A driver that reports a success it did not observe falsifies the sequencing property; this is B-CB-2 (section 4).

### States of a frame and of the run status

```mermaid
stateDiagram-v2
  state "Frame: not yet entered" as Idle
  state "Frame: running (Next not yet called)" as Running
  state "Frame: running, Next consumed" as Consumed
  state "Frame: returned (token dead)" as Returned
  [*] --> Idle
  Idle --> Running: Next_Action enters the frame
  Running --> Consumed: first Next_Action of the frame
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
  Clean --> Callback_Error: a raise on a clean outcome
  Nonzero_Exit --> Nonzero_Exit: a later raise keeps the exit code (first failure wins)
  Error --> Error: a later raise keeps the error
  Callback_Error --> Callback_Error: a later raise keeps the callback error
  Clean --> Callback_Error: hook raises (post-handler, clean run)
  Clean --> Error: hook rejects (post-handler, clean run)
```

After the first raise, `Status` is frozen (`Frame_Returned` postcondition): a later normal return of an enclosing frame does not change it. See section 7, point 2.

## 3. The core

`S1_Machine` (SPARK On). Public types: `Token` (frame, generation), `Action` (Noop, Enter_Middleware, Run_Handler), `Machine` (record: count, handler flag, `Entered`, `Activation`, per-frame generation, consumed flag, snapshot and checkpoint outcomes, raised flag and first raising frame, status). Four subprograms carry contracts, and `Well_Formed` is the run invariant.

Contracts (the properties the proof is about):

| Subprogram | Post (in words) |
|---|---|
| `Next_Action` | A second call from a frame, or any call after a raise, is `Noop` and leaves the machine unchanged. Entering frame `k` requires `k = Entered + 1 <= Count`, snapshots the status, and returns a live token. The handler is entered only after the last middleware. |
| `Frame_Returned` | The returned token is dead afterwards. The caller becomes the running frame (only the innermost frame returns). The restore choice is `Keep` on return, and on a raise it is the checkpoint if the frame consumed its `Next`, else the snapshot. Status: frozen if already raised; else the observed outcome on return; on a raise, the restored outcome, or `Callback_Error` if that outcome was `Clean`. The caller's checkpoint is the status now. |
| `Hook_Done` | A rejection or a raise changes the status only when the run is still `Clean`. |
| `Start` | The initial machine is well formed, and the stage-entry token is live. |

## 4. What is proved, and what is trusted

### Proved (GNATprove, level 2)

| Property | Where | Result |
|---|---|---|
| One-shot `Next` (second call is a no-op, nothing changes) | `Next_Action` postcondition | proved |
| Escaped continuation is invalid (a returned frame's token is dead) | `Frame_Returned` postcondition, `not Is_Live` | proved (see 7.3) |
| Registration order (entered frame = `Entered + 1`); handler only after the last middleware | `Next_Action` postcondition | proved |
| LIFO return (only the innermost frame returns; so after-parts run in reverse) | `Frame_Returned` precondition `Is_Live` (running frame) and postcondition `Activation = Tok.Frame - 1` | proved |
| First failure wins (frozen status; raise on clean becomes `Callback_Error`; raise on failed keeps it) | `Frame_Returned`, `Hook_Done` postconditions | proved |
| No user code and no hidden state in the core | `Global => null` on all subprograms; no access-to-subprogram type; `S1_Machine` has no package variables | proved (flow analysis) |
| Nested run gets its own machine | Each run is a separate `Machine` value; the core has no package state | by construction; scenario `Test_Nested_Middleware_Chains_Independent` passes |

### Trusted (not proved)

* **B-CB-2, the driver.** Runs the action the core asked for, and reports the real outcome (`Observed` from the run context, or `Raised`). The core sees only the reports. Covered by the scenario driver (35 rows), not by a proof. The ADR asks for a test per action kind; the scenario rows cover `Enter_Middleware`, `Run_Handler`, and the hook path, but a dedicated per-kind test is still to write (section 9).
* **Preconditions are not checked at run time.** `Frame_Returned` requires `Is_Live`, and `Next_Action` requires `Is_Live`. The driver calls them only with live tokens, by construction. A `Pre` check is not proved at the call sites because the driver is Off.
* **`Unchecked_Access` for the continuation** (`s1_driver.adb`, `Execute_Stage`). The continuation is a record component of anonymous access type, which is library-level, so the accessibility rule cannot accept an access to the run's local object. The access is safe because the continuation never outlives `Execute_Stage`. This is a trusted point the accessibility check cannot see. The limited type stops copies; the stale-token check stops late use.
* **B-CB-1, the user middleware.** Any effect is possible; only the driver's reports are seen.
* **Not modelled:** the "Recording" rule of the libs code (a failure while the raise message is built propagates, ADR-0042 layer 4), the diagnostics snapshot (`Diagnostic_Snapshot`), the exit-code value (the core carries the kind, the driver carries the value), and `Should_Exit`.

## 5. Proof results

Quoted from `spikes/s1-middleware-next/obj/gnatprove/gnatprove.out` after the final run (`gnatprove-level2.txt` holds the full output):

```
SPARK Analysis results        Total        Flow                             Provers   Justified   Unproved
Data Dependencies                 4           4                                   .           .          .
Initialization                    4           4                                   .           .          .
Run-time Checks                   5           .                            5 (CVC5)           .          .
Functional Contracts              4           .    4 (CVC5 82%, Trivial 14%, Z3 4%)           .          .
Termination                       4           4                                   .           .          .
Total                            21    12 (57%)                             9 (43%)           .          .
max steps used for successful proof: 2
```

Every check is proved (`Unproved` is empty). The `Functional Contracts` count (4) is one per contracted subprogram (`Start`, `Next_Action`, `Frame_Returned`, `Hook_Done`). `Run-time Checks` is the range and index checks in the core. `S1_Middleware_Next` and the driver are `SPARK_Mode => Off` and skipped.

## 6. Negative control

The proof is only evidence if it can fail. Two mutants were checked, then the core was restored and proved again:

| Mutant | Result |
|---|---|
| Remove the one-shot guard (`Consumed`) from `Next_Action` | fails: one medium message, `s1_machine.ads:136:08: medium: postcondition might fail, cannot prove Well_Formed (M)`, at the `Next_Action` postcondition. The message names `Well_Formed`, not the one-shot conjunct; the single failing check is the aspect. |
| Remove the generation bump in `Frame_Returned` | still proved (see 7.3) |

## 7. Findings

1. **The second `Next` is a no-op, not an error.** The ADR's spike paragraph says "a second `Next` is an error". The LLR says no-op (`llr_1_cmd.20`: "treat every later call as a no-op"), and the current code does the same. The spike follows the LLR. The ADR wording should be corrected to match, or a human should decide that the LLR changes.
2. **Status freeze after a raise.** Once a middleware raises, `Status` is frozen, so a later normal return of an enclosing frame does not change it (`Frame_Returned` post, `if M'Old.Raised then M.Status = M'Old.Status`). The tech spec says the status of a raise is "fixed from the outcome the raising frame restored" (`middleware-chain.md`, "Exception policy"), which agrees for the raising frame. It does not say what an enclosing frame's later effects do. No scenario in the table exercises this, and this is a point for a human to confirm against the libs behaviour before the migration.
3. **The generation counter is redundant in this model.** After a frame returns, `Activation` is its parent, so an old token already fails `Is_Live` through `Tok.Frame = Activation`. The negative control confirms the proof does not need the generation (section 6). `Activation` is safe because a returned frame cannot be re-entered (`Entered` only grows, and a frame is entered only from its predecessor). The counter is defence in depth and costs one array of `Generation`. Keep it or drop it; I recommend keeping it, with this study stating that the proof rests on `Activation`.
4. **Driver check on a clean raise.** On the first raise on a run, the driver compares its restored context with the core's status (`Finish`, `raise Program_Error` on disagreement). It never fired across 35 scenarios. This is a run-time guard on B-CB-2, not a proof.
5. **Limits of the scenario port.** The 33 libs test names were mapped by a read-only extraction of each AUnit body (shape, actions, asserted result), not by reading each body line by line in this session. Seven tests are only partly modelled (section 8). The libs AUnit suite was not run against this prototype; the prototype is standalone and `libs/` is unchanged.

## 8. Scenario results

Driver output (`alr run`, `scenario-output.txt`):

```
S1 scenario driver: ported middleware scenarios on the proved core
PASS  Test_Single_Middleware  status=CLEAN  trace=[E1 H HR R1 P]
PASS  Test_Middleware_Chain  status=CLEAN  trace=[E1 E2 H HR R2 R1 P]
PASS  Test_Middleware_Wrapping  status=CLEAN  trace=[E1 H HR R1 P]
PASS  Test_Global_Middleware  status=CLEAN  trace=[E1 H HR R1 P]
PASS  Test_Middleware_Error  status=ERROR  trace=[E1 R1 P]
PASS  Test_Middleware_Raise_Before_Next  status=CALLBACK_ERROR  trace=[E1 X1 P]
PASS  Test_Middleware_Raise_After_Next_Handler_Ok  status=CALLBACK_ERROR  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_After_Next_Handler_Error  status=ERROR  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_After_Next_Handler_Exit_Code  status=NONZERO_EXIT  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_Discards_Own_Effects_Before_Next  status=CALLBACK_ERROR  trace=[E1 X1 P]
PASS  Test_Middleware_Raise_Discards_Own_Effects_After_Next  status=CALLBACK_ERROR  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Report_Then_Raise  status=CALLBACK_ERROR  trace=[E1 X1 P]
PASS  Test_Middleware_Raise_Stops_Rest_Of_Chain  status=CALLBACK_ERROR  trace=[E1 E2 X2 R1 P]
PASS  Test_Middleware_Raise_Pre_Stage  status=CALLBACK_ERROR  trace=[E1 X1]
PASS  Test_Middleware_Raise_Runs_Post_Hook  status=CALLBACK_ERROR  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_Before_Handler_Runs_Post_Hook  status=CALLBACK_ERROR  trace=[E1 X1 P]
PASS  Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook  status=NONZERO_EXIT  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_Then_Post_Hook_Raises  status=CALLBACK_ERROR  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3  status=CALLBACK_ERROR  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code  status=NONZERO_EXIT  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook  status=CALLBACK_ERROR  trace=[E1 X1]
PASS  Test_Middleware_Pre_Stage_Error_Skips_Post_Hook  status=ERROR  trace=[E1 R1]
PASS  Test_Middleware_Handler_Exception_Is_Callback_Error  status=CALLBACK_ERROR  trace=[E1 H HX R1 P]
PASS  Test_Handler_Raise_Under_Two_Middlewares  status=CALLBACK_ERROR  trace=[E1 E2 H HX R2 R1 P]
PASS  Test_Middleware_Short_Circuit_No_Next  status=CLEAN  trace=[E1 E2 R2 R1 P]
PASS  Test_Middleware_Chain_Is_Per_Run (run 1)  status=CALLBACK_ERROR  trace=[E1 X1 P]
PASS  Test_Middleware_Chain_Is_Per_Run (run 2)  status=CLEAN  trace=[E1 H HR R1 P]
PASS  Test_Middleware_Priority  status=CLEAN  trace=[E1 E2 H HR R2 R1 P]
PASS  Test_Middleware_Next_Called_Twice  status=CLEAN  trace=[E1 H HR R1 P]
PASS  Test_Nested_Middleware_Chains_Independent  status=CLEAN  trace=[E1 E2 H HR R2 R1 P]
PASS  Test_Second_Next_After_Short_Circuit_Is_No_Op  status=CLEAN  trace=[E1 E2 R2 R1 P]
PASS  Test_Error_From_Middleware  status=ERROR  trace=[E1 H HR R1 P]
PASS  Test_Exit_Four_Then_Middleware_Raise_Observes_4  status=NONZERO_EXIT  trace=[E1 H HR X1 P]
PASS  Test_Middleware_Raise_Post_Hook_Observes_Error  status=ERROR  trace=[E1 H HR X1 P]
PASS  NEW Escaped_Continuation_Is_Rejected  status=CLEAN  trace=[E1 H HR R1 P]

Scenarios: 35, failed: 0
Partly modelled (see the study, section 'Scenario results'):
  message text (2 tests), diagnostics count (1), hook registry (2), engine registry and priority sort (2), nested Execute_Command (1), pre-stage hook skip (3, in the driver not the core)
```

Trace codes: `E<k>` enter middleware k; `R<k>` / `X<k>` middleware k returned / raised; `H`, `HR`, `HX` handler entered / returned / raised; `P` post-handler hook.

Port fidelity. The 33 libs tests each map to one row. The expected status and trace come from the test's shape (chain actions, handler, hook, asserted result). Partial models:

| Libs test(s) | What the model does not express |
|---|---|
| `Test_Middleware_Raise_After_Next_Handler_Error`, `Test_Middleware_Raise_Post_Hook_Observes_Error` | Message text (the status is checked, the text is not) |
| `Test_Middleware_Report_Then_Raise` | Diagnostic count (modelled as an error effect) |
| `Test_Middleware_Raise_Rejected_Post_Hook_Keeps_*` (2) | The hook registry (`Register_Hook`); the hook result is a parameter |
| `Test_Global_Middleware`, `Test_Middleware_Priority` | Engine-wide registry and priority sort (the model takes registration order as given) |
| `Test_Nested_Middleware_Chains_Independent` | A nested `Execute_Command` (the model runs a nested `Execute_Stage`) |
| `Test_Middleware_Raise_Pre_Stage`, `Test_Middleware_Pre_Stage_*` (3) | The pre-stage hook-skip rule (`Execute_Command`) is in the driver, not in the core |

The row `NEW Escaped_Continuation_Is_Rejected` is not in the libs suite. Its middleware saves its continuation's token; the post hook then calls `Proceed` with it. The call is rejected (`stale=1`) and changes nothing. In Ada, the libs suite cannot write this case (`middleware-chain.md`, "Not verified by a test").

## 9. Decision table (ADR-0042 § 4 acceptance)

| Acceptance criterion | Status | Evidence |
|---|---|---|
| Shape (a) proved at level 2 for the one-shot behaviour | **met** | `Next_Action` postcondition, level 2 (section 5). Second `Next` is a no-op (LLR), not an error (ADR wording, finding 1). |
| An escaped continuation is invalid | **met** | `Frame_Returned` postcondition `not Is_Live`; the scenario `NEW Escaped_Continuation_Is_Rejected` shows `stale=1`. The mechanism is `Activation`; the generation counter is redundant (finding 3). |
| A nested run gets its own chain | **met** (in the model) | Each `Execute_Stage` builds its own `Run_Record` and `Machine`; the core has no package state; `Test_Nested_Middleware_Chains_Independent` passes. Not yet shown on the libs `Execute_Command`. |
| The existing middleware tests pass against the prototype | **met in the model, not literally** | 33 libs test shapes ported; 35 of 35 rows pass; 7 of the 33 partly modelled (section 8). The libs AUnit suite was not run against the prototype (standalone crate, `libs/` untouched). |
| Driver is the only caller of user code (B-CB-2) | **met by construction, trusted** | The core has no call to user code and no access type; the driver is Off. A per-action-kind test is still to write (section 9.1). |
| `alr build` zero messages | **met** | `alr build` prints no warning or error for the crate (`-gnatwa -gnatwe`). |
| `git diff --stat main...HEAD -- libs` empty | **met** | Empty (section 10). |

### 9.1 Still to do before E-pull

* A per-action-kind B-CB-2 test in the libs code (ADR), so that the driver's report is checked against the callback's real result for `Enter_Middleware`, `Run_Handler` and the hook.
* Confirm the freeze rule (finding 2) against the libs code.
* Correct the ADR wording of the second `Next` (finding 1).

## 10. Recommendation

**Accept S1 for shape (a).** The core proves the properties the ADR asks for (one-shot, escaped continuation, registration order, LIFO return, first failure wins, no user code), the negative control shows the proof can fail, and the 35 ported scenarios pass in the model. Reject shape (b).

Conditions, all small and none of them a blocker for the spike:

1. Confirm the status freeze after a raise (finding 2) against the libs behaviour. This is the one open semantic point.
2. Correct the ADR wording "a second `Next` is an error" to the LLR's no-op (finding 1).
3. Keep the generation counter as defence in depth, and say in the libs trust register that the proof rests on `Activation` (finding 3).
4. Record the `Unchecked_Access` trust point (section 4) in the boundary register.

## 11. Migration plan for `libs/cli` (not started; no change under `libs/` in this spike)

Units touched, in order:

| Unit | Change |
|---|---|
| `Aclida.CLI.Middleware_Chain` (spec) | The `Chain` record keeps its limited shape but takes the core's `Machine` for the position and the outcome kinds. The handle type and `Init`/`Add` stay. The `Diagnostic_Snapshot` stays here (driver side). |
| `Aclida.CLI.Middleware_Chain.Callbacks` | `Proceed` body becomes the driver loop of section 2: `Next_Action`, run the action, `Frame_Returned` or `Hook_Done`, restore as chosen. The `Global` stays `In_Out => User_Code.World` (B-CB-2 is then the driver, not the proved core). |
| `Aclida.CLI.Execution` | `Run_Middleware_Stage`, `Execute_Command`, `Middleware_Raised_Result`: the status comes from the core's `Status`; exit codes and the `Should_Exit` flag stay in the context. The pre-stage hook-skip rule stays in `Execute_Command`. |
| `docs/tech-specs/middleware-chain.md` | Chain section rewritten for the core; B-CB-2 named; "Not verified by a test" line replaced by the new continuation test. |
| `requirements/llr/llr_1_cmd.yaml` | `llr_1_cmd.21`: `implemented_by` gains `S1_Machine` and the driver; text unchanged. `llr_1_cmd.20`, `.22`, `.23`: text unchanged, `implemented_by` updated. Each change traced with `meta.decision` (requirements are editable pre-release). |
| `docs/proof/boundaries.md` | B-CB-2 entry for the driver; B-CB-1 narrowed to the user code. |
| `libs/cli/tests` | Existing middleware tests unchanged (regression). New: per-action B-CB-2 test (section 9.1); escaped-continuation test. |

Risks:

* **Status kind vs context value.** The core carries the outcome kind; the libs context carries the exit code value and `Should_Exit`. The driver must restore the full context from the checkpoint, and the core's kind must match the context's observed kind (the `Finish` check of section 4 is the model for this).
* **Freeze rule** (finding 2) must match libs behaviour before the migration. If the libs code lets a later effect change the status, the core's `Frame_Returned` must change too, and its proof with it.
* **Recording rule** (ADR-0042 layer 4): a failure while building the raise message propagates. The core does not model this; it stays in the driver, and the libs `Recording` flag remains.
* **`Max_Middleware`** must be the same bound as `Aclida_Cli_Config.Max_Middleware`; the spike uses 6.
* **Accessibility.** The continuation needs `Unchecked_Access` (or an equivalent pool). This is a new trust point and must be in the register.
* **Preconditions at run time.** `Frame_Returned`'s `Is_Live` precondition is not checked in the code. Consider `pragma Assertion_Policy (Pre => Check)` in debug builds.
* **Recursion depth** is `Max_Middleware + 1`, the same as today.

## 12. Files

* `spikes/s1-middleware-next/src/s1_machine.ads`, `s1_machine.adb` (core)
* `spikes/s1-middleware-next/src/s1_driver.ads`, `s1_driver.adb` (driver)
* `spikes/s1-middleware-next/src/s1_starter.ads`, `s1_starter.adb` (nested-run support)
* `spikes/s1-middleware-next/src/s1_middleware_next.adb` (scenario driver)
* `spikes/s1-middleware-next/gnatprove-level2.txt` (proof output), `scenario-output.txt` (driver output)
