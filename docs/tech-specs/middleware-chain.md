# Middleware chain: opaque handles and the chain value

Status: implemented (T3-3 layer 3, ADR-0042 amendment of 2026-11-05).
Requirements: `llr_1_cmd.17`, `llr_1_cmd.20`, `llr_1_cmd.21`, `llr_1_cmd.22`, `llr_1_cmd.23`.
Owner ADR: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).
Trust boundary: B-CB-1 (`docs/proof/boundaries.md`).

## Packages

| Package | Role | SPARK |
|---|---|---|
| `Aclida.CLI.Handler_Handle` | opaque `Handle` of a command handler, `No_Handle`, `Is_Null` | spec On, full view Off |
| `Aclida.CLI.Handler_Handle.Callbacks` | `To_Handle`, `Invoke` (calls the handler) | spec On, body Off |
| `Aclida.CLI.Middleware_Chain` | opaque `Handle` of a middleware, the limited `Chain` value, `Init`, `Add` | spec and value operations On, full view of `Handle` Off |
| `Aclida.CLI.Middleware_Chain.Callbacks` | `Middleware_Procedure`, `To_Handle`, `Proceed` (the continuation and the dispatch) | spec On, body Off |
| `Aclida.CLI.Execution` | `Middleware_Procedure`, `Chain`, `Proceed` (renames), `Run_Middleware_Stage` | On |

There is no package-level state on the chain path. The former package variable `Chain_State`
(`aclida-cli-execution.adb`) is removed.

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

`Chain` is a limited record created by `Run_Middleware_Stage` for each stage of each run. It holds:

* `Mws`, the handles of the applicable middleware in registry order (a copy, taken at stage entry);
* `Count`, `Index`, `Activation`: the number carried, the number entered, and the frame of the middleware
  running now (`0` at the stage entry point);
* `Consumed (n)`: set by the first `Proceed` of frame `n`; later calls of that frame are no-ops (`llr_1_cmd.20`);
* `Finished`, `Raised`, `Raised_Message`, `Handler_Raised`;
* `Handler`, the handle of the command handler, called after the last middleware;
* `Checkpoint_State`, `Checkpoint_Diag`: the outcome after the latest completed `Proceed` (see the nesting rule).

A nested run (a run started from a middleware) creates its own chain. A continuation cannot outlive its
call: the chain is limited and no access value to it is exposed.

## Dispatch

`Proceed (Next, Context)` (Off body):

1. No-op when the chain is finished or raised, or when frame `Activation` already called `Proceed`.
2. Mark frame `Activation` consumed.
3. When every middleware is entered: set the phase to handler (`Set_Phase`; it stays `Phase_Error` while a failure is
   recorded, see `Aclida.CLI.Context.Set_Phase`), call the handler (if any). `Run_Handler` snapshots the
   outcome and the reported diagnostics first. A handler exception is caught there, the snapshot is restored, the
   failure is recorded (`Handler_Raised`, `Raised`, `Raised_Message`), and `Proceed` returns normally to the
   middleware around it (ADR-0042, layer 4; `llr_1_cmd.24`). No exception leaves the chain.
4. Otherwise: advance `Index`, set the phase to middleware (`Phase_Error` while a failure is recorded), run `Mws (Index)`
   as frame `Activation + 1`.
5. Write the checkpoint (the outcome now).

Running a middleware (`Run_Middleware`): snapshot the outcome and the reported diagnostics, call the middleware,
restore `Activation`. On an exception:

* Otherwise, restore: to the checkpoint if the middleware had called `Next`, else to the snapshot.
  Record the message on the first failure (`Raised_Message`) and set `Raised`. The chain then stops.

## Nesting rule

A middleware that raises after its `Next` returned keeps the outcome of the chain below it. Only its own
effects after that `Next` are discarded (the checkpoint). Its effects before `Next` are discarded only
when it never called `Next`. The rule is a consequence of the chain value: a frame's `Proceed` returns after
every deeper frame, so the checkpoint holds the outcome of the latest completed `Proceed` of that frame.

## Exception policy

Applied at the command result (`Execution_Result`, `Raised_Outcome`) to the state at the raise: the state the raising
frame restored, which no later frame can change (first failure wins, human decision 2026-11-07):

| State when the middleware raised (after restore) | Status | Exit code |
|---|---|---|
| error set | `Exec_Middleware_Error` | the run's code |
| no error, exit code non-zero | `Exec_Success` | the run's code |
| no error, exit code 0 | `Exec_Callback_Error` | 3 (`Exit_Internal`) |

In every case `Callback_Raised` is `True` and `Callback_Message` carries the command, the exception name and
the message. The root command reports the message on standard error, as `callback-error`, once.

A raised middleware ends the chain: no further middleware and no handler run. In the handler stage the raise is a
middleware error for the post-handler hooks (human decision 2026-11-05): the status above is fixed from the outcome
the raising frame restored, then the post-handler hooks run once, then the result is returned. If a post-handler hook
also raises, `Callback_Message` carries both messages, separated by `; `. The On_Finalize hooks run in the root
command after the result, as for every status. A post-handler hook that rejects after a raise does not replace the
status: the status above is kept, and the rejection message is appended to `Callback_Message` after `; `, unless it
repeats the message already recorded (`execution.adb`, `Execute_Command`, the post-hook outcome branch: `if Mw_Raised then`).

A later failure never replaces a recorded one (human decision 2026-11-07). `Set_Error` keeps the first message and exit
code, and the latest text stays available for a rejection. A Lifecycle hook that rejects after a failure already recorded
(by the run, or by an earlier hook of the point) is reported as `Outcome_Rejected_After_Failure`: the recorded failure
keeps its status and exit code, and the rejection text follows after `; `. A plain error followed by a rejecting post hook
keeps the error's status (`Exec_Middleware_Error` or `Exec_Handler_Error`), not `Exec_Post_Hook_Rejected`.

A raising custom predicate is a raise too (human decision 2026-11-07, `llr_2_cmd_prerequisites.10`): the handler-stage
middleware and the handler do not run, the post-handler hooks run and observe the callback error, and the finalizers run
after the result.

In the pre-prerequisite stage a raise ends the run at once, and this is the same case as a non-raising middleware error
there. `Execute_Command` returns right after `Run_Middleware_Stage (..., Stage_Pre_Prerequisites, ...)`: for a raise
(`if Mw_Raised`), and for a failure set without a raise (`if Ctx.Has_Failure`, `Exec_Middleware_Error`), in both cases before
any predicate, handler or post-handler hook. The post-handler hooks are therefore skipped for a pre-stage raise, and the
behaviour is not changed (`Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook`, with
`Test_Middleware_Pre_Stage_Error_Skips_Post_Hook` as the reference).

Once a failure is recorded, its exit code is frozen against later writers: a hook (the `In_Hook` flag, set around each hook
invocation) and a middleware after its `Next` cannot change it. The frame that records a failure keeps its own exit code
choice. A raise that keeps a non-zero exit code is still recorded as an error, so the hooks observe the callback error.

## Stage behaviour

* A middleware that never calls `Next` short-circuits the chain: the handler does not run; the run ends
  with the outcome of that middleware (`llr_1_cmd.23`).
* A pre-prerequisite middleware that raises: no predicate, no handler and no post-handler hook run
  (`Test_Middleware_Raise_Pre_Stage`).
* A handler-stage middleware that raises before or after `Next`: the post-handler hooks run once
  (`Test_Middleware_Raise_Runs_Post_Hook`, `Test_Middleware_Raise_Before_Handler_Runs_Post_Hook`,
  `Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook`).
* A nested run from a middleware is rejected at the root command, as before (the captured-run integration
  test). A nested `Execute_Command` on the engine keeps the outer chain intact
  (`Test_Nested_Middleware_Chains_Independent`).

## Verification

Tests in `libs/cli/tests/src/aclida_execution_tests.adb` (`--@covers` tags on each): raise before and after
`Next`, with a handler success, a handler error, and a handler non-zero exit code; discard of own effects
before and after `Next`; report then raise; the rest of the chain stopped; a raise in the pre-prerequisite
stage; a handler exception propagating unchanged; a chain that does not call `Next`; a run that follows a raised
run.

Not verified by a test: a stale continuation. It cannot be written in Ada (see *Chain value*).

The proof boundary (`B-CB-1`) and the measured SPARK findings are in `workflow/t3-3/layer3-new-audit.md`.
