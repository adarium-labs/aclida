# Middleware chain: opaque handles, the chain value, and the driver

Status: implemented (T3-3 layer 3, ADR-0042 amendment of 2026-11-05). Amended 2026-11-08 for the E-pull driver
(E-pull steps 3 and 4 merged, step 5): the chain now holds the run's execution machine, and `Execute_Command` is the
Off driver. The earlier description of `Init`, `Run_Middleware_Stage` and the chain fields was replaced by this text;
the earlier shape is in git history before commit `4ede99e5` on `track3/epull-step3-wiring`.
Requirements: `llr_1_cmd.17`, `llr_1_cmd.20`, `llr_1_cmd.21`, `llr_1_cmd.22`, `llr_1_cmd.23`, `llr_1_cmd.25` to `llr_1_cmd.49`.
Owner ADR: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md) (amendment of 2026-11-08).
Trust boundaries: B-CB-1 (user code, `docs/proof/boundaries.md`) and B-CB-2 (the Off driver).

## Packages

| Package | Role | SPARK |
|---|---|---|
| `Aclida.CLI.Handler_Handle` | opaque `Handle` of a command handler, `No_Handle`, `Is_Null` | spec On, full view Off |
| `Aclida.CLI.Handler_Handle.Callbacks` | `To_Handle`, `Invoke` (calls the handler) | spec On, body Off |
| `Aclida.CLI.Middleware_Chain` | opaque `Handle` of a middleware, the limited `Chain` value (it holds the run's machine), `Begin_Stage`, `Add` | spec and value operations On, full view of `Handle` Off |
| `Aclida.CLI.Middleware_Chain.Callbacks` | `Middleware_Procedure`, `To_Handle`, `Proceed` (the continuation and the frame driver), `Settle`, `Driver_Fault` | spec On, body Off (B-CB-1, B-CB-2) |
| `Aclida.CLI.Execution_Machine` | the sequencing and the status of a run: `Next`, `Report_Predicate`, `Report_Hooks`, `Chain_Next`, `Frame_Returned`, `Stage_Done` | spec and body On, no callback (`llr_1_cmd.50`) |
| `Aclida.CLI.Context.Observation` | `Observe`: the status of a context as the machine reads it | On |
| `Aclida.CLI.Execution` | `Middleware_Procedure`, `Chain` (the subtype), `Proceed` (renames), `Execute_Command` (the run loop, the Off driver of the predicates, the hooks and the stages) | body On (the callbacks it calls are Off) |

There is no package-level state on the chain path. The former package variable `Chain_State` is removed (ADR-0042, layer 2).

## Public API

A middleware is a procedure taking the chain of its run:

```ada
procedure Audit (Context : in out Ctx.Execution_Context; Next : in out Exec.Chain) is
begin
   --  before the handler
   Exec.Proceed (Next, Context);   --  the next middleware, or the handler after the last one
   --  after the handler
end Audit;

Exec.Register_Middleware (Engine, Cmd_Id, Audit'Access);
```

The break from the earlier API is intentional (pre-release, no shim): `Next_Procedure` is removed;
`Next (Context)` becomes `Proceed (Next, Context)`; the parameter type is `in out Chain`.

## Chain value

`Chain` is a limited record. One value is created per `Execute_Command` call (the run) and it spans all stages of that
run. It holds:

* `Run`, the execution machine of the run (`Aclida.CLI.Execution_Machine.Machine`). The machine owns the sequencing:
  the frame counts, the frame in control (`Activation`), which frames consumed their `Next` (`Consumed`), whether the chain
  raised (`Raised`), the frozen flag and the per-frame snapshots and checkpoints. The machine holds no text;
* `Mws`, `Count`, `Handler`: the middleware of the stage being run (registry order), its count, and the handler called
  after the last middleware (`No_Handle` for the pre-prerequisite stage). `Begin_Stage` sets them for each stage;
* `Raised_Message`, `Raised_State`: the message of the first raise, and the state the raising frame restored (the
  outcome of the raise is decided on it, first failure wins);
* `Checkpoint_State`, `Checkpoint_Diag`: the state and the reported diagnostics after the latest completed `Next`;
* `Recording`: set while a raise message is built (see *Driver faults*).

A nested run (a `Run` started from a middleware) is rejected at the root command, so it creates no chain (see *Driver*). A
nested `Execute_Command` on the engine creates its own chain and leaves the outer one intact. A continuation cannot outlive
its call: the chain is limited, and no access value to it is exposed. The machine rejects a continuation of a frame that is not running
(`llr_1_cmd.26`), and `Proceed` checks it before it uses the machine.

## Driver

The run loop is `Execute_Command` (`aclida-cli-execution.adb`). It asks the machine for the next action (`Next`), performs it,
reports what it observed to the machine, and settles the context to the machine's status (`Settle`), until the machine stops:

* `Run_Stage` (the pre-prerequisite stage, then the handler stage): `Begin_Stage`, the middleware added, then `Proceed` on the
  chain (frame 0, the stage entry). When the chain raised, the raise is adopted (`Adopt_Raised_State`). `Stage_Done` reports
  the stage. The pre-prerequisite stage ends the run on a stop, otherwise the predicates start (no predicate is called there).
* `Evaluate_Predicate`: the machine asks for each predicate in turn, and `Predicate_Reported` evaluates the predicate at
  that index alone (`Pre.Predicates.Evaluate_Predicate`). It holds (`Predicate_Holds`), does not hold (`Predicate_Not_Holds`,
  the failure is recorded as an error and the run stops), or raises (`Predicate_Raised`, the outcome is recorded and the
  handler does not run). The first predicate that does not hold or raises ends the predicates.
* `Run_Hooks`: the pre-handler point (`Ctx.Set_Phase` to pre hooks, then `Execute_Hooks_At_Point`) and the post-handler point.
  `Report_Hooks` receives the real hook outcome; the driver sets the final result from the status the machine stopped on.

## Proceed (the continuation)

`Proceed (Next, Context)` (Off body) is the call a middleware makes to reach the next frame. It is the driver of one frame:

1. Check the continuation is live (`Is_Live`). A continuation that is not live is a driver fault (`Driver_Fault`).
2. `Chain_Next` for the calling frame (`Activation`). The machine returns the action:
   * `Noop`: a second call from the frame, or a call after a raise. Nothing changes; the call returns.
   * `Enter_Middleware (k)`: set the phase to middleware, then run `Mws (k)` as frame `k` (`Run_Middleware`).
   * `Run_Handler`: set the phase to handler, then run the handler as frame `Chain_Count + 1` (`Run_Handler`).
   * `Chain_End`: nothing left; the call returns.
3. The calling frame's `Next` returns: the checkpoint is the state now, and `Settle` makes the context agree with the machine.

`Run_Middleware` snapshots the state and the reported diagnostics, calls the middleware, and then reports the return to the
machine (`Frame_Returned`, normal). On an exception it restores the state the machine names (the checkpoint if the frame had
called `Next`, otherwise the snapshot), records the message of the first raise (`Raised_Message`, `Raised_State`), and the
chain stops. `Run_Handler` does the same for the handler; the handler is not a middleware, so its message says so.

## Settle (the mirror check)

After every machine call, `Settle` sets the context's frozen flag from the machine (`Current.Frozen`) and checks that the
observed status of the context equals the machine's (`Observe (Context) = Run.Current.Status`). The check is explicit and
runs in every build: a mismatch raises `Driver_Fault`, because it is a defect of the driver, not of a callback.

## Nesting rule

A middleware that raises after its `Next` returned keeps the outcome of the chain below it. Only its own effects after that
`Next` are discarded (the checkpoint). Its effects before `Next` are discarded only when it never called `Next`. The machine
keeps a checkpoint per frame; the driver's `Checkpoint_State` is the state of the latest completed `Next`, which is the frame's
own when it raises after its `Next`.

## Driver faults

A driver fault is a state the driver cannot act on: a continuation of a frame that is not running, a chain action where the
run expects a decision, or a mismatch between the context and the machine. It is raised as `Driver_Fault`. It is the only
exception a middleware or handler frame re-raises unchanged (human decision 2026-11-08 under the step-5 decision, E-pull plan
step 5; the orchestrator's narrowing of 2026-11-08): no frame turns it into a callback error, and the run ends with it.

A failed assertion of the framework that the driver's own calls trigger (a contract of the machine, `Ada.Assertions.Assertion_Error`)
is converted to `Driver_Fault` by the one-call wrappers `Drive_*` around each of the driver's own machine, observation and chain calls. No wrapper covers user code, so a user exception (including the translation seam, which runs during raise-message construction) keeps its identity. A failed assertion or precondition that user
code causes (a `pragma Assert` in a middleware or a handler, or a library precondition the user's call violates) is a callback
exception: it is caught by its frame and reported as `callback-error` (exit 3), as before.

The message construction of a raise is different: a failure while the message of the first raise is built propagates unchanged
through the frames (the `Recording` rule, ADR-0042, layer 4). The message is built under `Recording`, so the frame that builds
it does not catch its own failure. The rule is tested through an enclosing frame.

## Exception policy

Applied at the command result (`Execution_Result`, `Raised_Outcome`) to the state at the raise: the state the raising frame
restored, which no later frame can change (first failure wins, human decision 2026-11-07):

| State when the middleware raised (after restore) | Status | Exit code |
|---|---|---|
| error set | `Exec_Middleware_Error` | the run's code |
| no error, exit code non-zero | `Exec_Success` | the run's code |
| no error, exit code 0 | `Exec_Callback_Error` | 3 (`Exit_Internal`) |

In every case `Callback_Raised` is `True` and `Callback_Message` carries the command, the exception name and the message. The root
command reports the message on standard error, as `callback-error`, once.

A raised middleware ends the chain: no further middleware and no handler run. In the handler stage the raise is a middleware error
for the post-handler hooks (human decision 2026-11-05): the status above is fixed from the outcome the raising frame restored, then
the post-handler hooks run once, then the result is returned. If a post-handler hook also raises, `Callback_Message` carries both
messages, separated by `; `. The On_Finalize hooks run in the root command after the result, as for every status. A post-handler
hook that rejects after a raise does not replace the status: the status above is kept, and the rejection message is appended to
`Callback_Message` after `; `, unless it repeats the message already recorded (`execution.adb`, `Execute_Command`, the post-hook
branch: `if Mw_Raised then`).

A later failure never replaces a recorded one (human decision 2026-11-07). `Set_Error` keeps the first message and exit code, and the
latest text stays available for a rejection. A Lifecycle hook that rejects after a failure already recorded (by the run, or by an
earlier hook of the point) is reported as `Outcome_Rejected_After_Failure`: the recorded failure keeps its status and exit code, and the
rejection text follows after `; `. A plain error followed by a rejecting post hook keeps the error's status (`Exec_Middleware_Error` or
`Exec_Handler_Error`), not `Exec_Post_Hook_Rejected`.

A raising custom predicate is a raise too (human decision 2026-11-07, `llr_2_cmd_prerequisites.10`): the handler-stage middleware and the
handler do not run, the post-handler hooks run and observe the callback error, and the finalizers run after the result.

In the pre-prerequisite stage a raise ends the run at once, and this is the same case as a non-raising middleware error there. The
machine stops at the `Stage_Done` of that stage: for a raise, and for a failure set without a raise (`Exec_Middleware_Error`), in both
cases before any predicate, handler or post-handler hook. The post-handler hooks are therefore skipped for a pre-stage raise, and the
behaviour is not changed (`Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook`, with `Test_Middleware_Pre_Stage_Error_Skips_Post_Hook` as the
reference).

Once a failure is recorded, its exit code is frozen against later writers: a hook (the `In_Hook` flag, set around each hook invocation) and a
middleware after its `Next` cannot change it. The frame that records a failure keeps its own exit code choice. A raise that keeps a non-zero
exit code is still recorded as an error, so the hooks observe the callback error.

## Stage behaviour

* A middleware that never calls `Next` short-circuits the chain: the handler does not run; the run ends with the outcome of that middleware
  (`llr_1_cmd.23`).
* A pre-prerequisite middleware that raises: no predicate, no handler and no post-handler hook run (`Test_Middleware_Raise_Pre_Stage`).
* A handler-stage middleware that raises before or after `Next`: the post-handler hooks run once (`Test_Middleware_Raise_Runs_Post_Hook`,
  `Test_Middleware_Raise_Before_Handler_Runs_Post_Hook`, `Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook`).
* A nested run from a middleware is rejected at the root command, as before (the captured-run integration test). A nested `Execute_Command`
  on the engine keeps the outer chain intact (`Test_Nested_Middleware_Chains_Independent`).

## Verification

Tests in `libs/cli/tests/src/aclida_middleware_outcome_tests.adb` and `aclida_execution_tests.adb` (`--@covers` tags on each): raise before and
after `Next`, with a handler success, a handler error, and a handler non-zero exit code; discard of own effects before and after `Next`; report
then raise; the rest of the chain stopped; a raise in the pre-prerequisite stage; a handler exception propagating unchanged; a chain that does not
call `Next`; a run that follows a raised run.

Driver pins added on 2026-11-08 (E-pull steps 3 and 4): `Test_Raise_Message_Failure_Propagates_Unchanged` (a failing translation seam while a
raise message is built propagates unchanged; the seam is `Aclida.CLI.I18n.Activate`, no production seam);
`Test_Checkpoint_Of_Latest_Next_Survives_Raise_Between` (the checkpoint of the latest `Next` with a raise between two `Next` calls);
`Test_Diagnostic_Before_Next_Survives_Raise_Below` (a diagnostic reported before a `Next` is kept after a raise below it).

Added on 2026-11-08 under the step-5 decision (orchestrator ruling): `Test_User_Assertion_In_Middleware_Is_Callback_Error` and
`Test_User_Assertion_In_Handler_Is_Callback_Error` (a user `pragma Assert` is a callback error, exit 3);
`Test_Driver_Fault_In_Frame_Propagates_Through_Enclosing_Frame` (a `Driver_Fault` raised inside a frame propagates unchanged
through the enclosing middleware; the fault is injected through the translation seam). The precondition pin
`Test_Precondition_Failure_In_Middleware_Is_Callback_Error` is restored to its earlier expectation: a library precondition
violated by user code is a callback exception.

Not verified by a test: a stale continuation. It cannot be written in Ada (see *Chain value*); the machine's `Stale_Token_Is_Rejected` trace
is the executable form of the rule.

The proof boundaries (`B-CB-1`, `B-CB-2`) and the measured SPARK findings are in `docs/proof/boundaries.md` and `workflow/t3-3/layer3-new-audit.md`.
