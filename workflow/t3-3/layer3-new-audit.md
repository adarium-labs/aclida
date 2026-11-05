# T3-3 layer 3 (ADR-0042, middleware carried in opaque handles; `Chain_State` removed): audit of the NEW findings

Scope: `tools/prove.sh cli -- -k` followed by `tools/prove_diff.sh cli` on the middleware design
(`Middleware_Chain` with its limited `Chain` value and the opaque `Handle`, `Middleware_Chain.Callbacks`
with the Off dispatch `Proceed`, `Handler_Handle` and `Handler_Handle.Callbacks`). Baseline:
`tools/proof_baseline/cli.txt` at main (2cc3a9b), **not updated**.

## Numbers (both counting methods)

| | errors only | all findings (errors + unproved checks) |
|---|---|---|
| in baseline | 68 | 112 |
| now | 66 | 110 |
| FIXED vs baseline | 2 | 2 |
| NEW vs baseline | 0 | 0 |
| kept from baseline | 66 | 110 |

Consistency: 66 kept + 2 FIXED = 68 baseline errors; 110 kept + 2 FIXED = 112 baseline findings.
Unproved checks: 44 before, 44 now (unchanged).

`tools/prove_diff.sh cli`: "ok — no new finding in cli".

## NEW: none

No finding is NEW, so nothing is classified by reachability. The new units add no finding because
their full views are Off (see *Off boundary* below): `Handle` is an access type whose full view sits in
the SPARK_Mode Off private part, as in layers 1 and 2.

## FIXED (2): the `Chain_State` findings (M3)

Both are in `aclida-cli-execution.adb` and are the M3 finding of `carrier-options-2026-11.md`:

* `access to subprogram with global effects is not allowed in SPARK` (`Execute_Next_In_Chain'Access`);
* `violation of aspect SPARK_Mode at line N` (the same access, reported on its aspect).

Both existed because `Execute_Next_In_Chain` read and wrote the package variable `Chain_State`, and it was
the continuation given to a middleware. The continuation is now the `Chain` value passed as `Next`.

Still reported and not FIXED: the `Evaluate_All` finding (`limited with` profile, T3-5, out of scope of this
layer), and the other errors of the baseline, which are unchanged.

## Package-state inventory, after layer 3

`Chain_State` is gone: `grep -rn Chain_State libs/cli/src libs/cli/tests/src` finds one match, a comment that
explains the removal. Nothing on the middleware path is a package variable of its own now.

Pre-existing package state that the middleware path still touches (not added by this layer; ADR-0042 F1 lists
the same items):

* `Diagnostics.Reported_List` (`aclida-cli-diagnostics.adb:256`). `Proceed` copies it at each checkpoint and
  restores it when a middleware raises (`Diag.Reported`, `Diag.Restore_Reported`), and `Ctx.Report` writes it.
  It is the snapshot that the raise restores; it is touched only in the Off body of `Proceed`.
* `I18n` active translator and locale (`aclida-cli-i18n.adb:33-34`). The raise message of a middleware goes
  through `I18n_Calls.Tr_Template` in the Off body of `Proceed`, as the predicate and hook messages do.
* Root command current run and active sinks (`aclida-cli-commands-root_command.adb`). The root command reports
  the raised message (`Report_Raised_Hook`) after `Execute_Command` returns; this is on the caller side of the
  chain, not on the callback path.

None of these is on the callback path of the chain value itself. The chain value holds no package state.

## Off boundary (B-CB-1, extended)

The Off units of this layer are `Middleware_Chain.Callbacks` (body), `Handler_Handle.Callbacks` (body) and the
full view of `Middleware_Chain.Handle` and `Handler_Handle.Handle`. The body of `Middleware_Chain` (`Init`, `Add`)
is SPARK_Mode Off for the same reason: the private part of its specification is Off. The value operations are
one-line assignments, covered by the tests. `docs/proof/boundaries.md` (B-CB-1) records the extension.

## Cycles found and how they were broken

1. **Handle <-> Chain (design-time).** `Handle`'s full view names `Chain`, and `Chain` holds an array of
   `Handle`. Broken by declaring both in `Aclida.CLI.Middleware_Chain` (`Handle` private, its full view in
   the Off private part). GNAT reported no cycle.
2. **Chain <-> Execution (design-time).** `Middleware_Procedure` names `Chain`; `Execution` stores `Handle`
   values. Broken by the layering: `Middleware_Chain` and `Middleware_Chain.Callbacks` do not with
   `Execution`; `Execution` withs them, and the handler is carried as `Handler_Handle` (a leaf package).
3. **Premature use.** `Chain` holds `Handle` values, and the dispatch (`Proceed`) names `Chain`, so the
   dispatch lives in the child `Middleware_Chain.Callbacks` (ADR-0042 § 5), not in the parent.
4. **Diagnostics.** `Chain` holds a diagnostics snapshot. `Diagnostics.Diagnostic_List` is Off in SPARK
   (its package state), so the snapshot is an opaque private type `Diagnostic_Snapshot` whose full view is
   Off. A first build without this made `Chain` an Off entity (`violation of aspect SPARK_Mode`), and the
   proof reported it; the fix is the one above.

## Chain design

`Aclida.CLI.Middleware_Chain.Chain` is a limited record, local to `Run_Middleware_Stage`:
`Mws` (the applicable handles, a copy taken at stage entry, in registry order), `Count`, `Index`, `Activation`,
`Consumed` (one flag per frame), `Finished`, `Raised`, `Raised_Message`, `Handler_Raised`, `Handler` (a handle),
`Checkpoint_State`, `Checkpoint_Diag` (one slot). The continuation is `Proceed (Next, Context)`, passed as the
`in out` parameter `Next` of each middleware. Full description: `docs/tech-specs/middleware-chain.md`.

## Nesting rule (chosen)

The packet proposed: a raise in middleware `i` after `Next` returned keeps the inner outcome; the snapshot
is around the middleware's own code, not the inner chain. This is achieved with the continuation shape:

* A frame's `Proceed` returns after every deeper frame, so the checkpoint written at its end holds the outcome
  of the chain below. A middleware cannot call `Proceed` again (the flag is consumed; the no-op writes nothing),
  so when it raises after `Next`, the checkpoint is the latest outcome of the chain below it.
* A raise before `Next` (no `Consumed` flag) restores the snapshot taken before the middleware ran.
* A handler exception is recorded (`Handler_Raised`) and re-raised unchanged; no middleware frame takes it as
  its own.

The packet asked to stop if this were not achievable. It is achievable, and the proposal is kept as stated.
The one limit: a middleware's effects made before its `Next` are kept when it raises after `Next`, because
they precede the inner outcome in the same state. Only effects after the last `Next` are discarded. Tests
`Test_Middleware_Raise_After_Next_Handler_Error` and `..._Exit_Code` check that the inner outcome is kept.

## Never / twice / stale

* Never calls `Next`: the handler does not run, the chain short-circuits (`Test_Middleware_Short_Circuit_No_Next`,
  llr_1_cmd.23).
* Calls `Next` twice: the second call is a no-op (existing `Test_Middleware_Next_Called_Twice`, llr_1_cmd.20).
* Stale `Next`: not expressible. The chain is limited, no access value to it is exposed, and a middleware cannot
  keep it after it returned. No test is written for it, and no runtime check is needed.

## Re-entrant run from a middleware

Still rejected at the root command (`Root_Command`, the `Exit_Internal` path of a nested run). Existing test:
captured-run integration `018: a nested run from a middleware is rejected loudly`. Unchanged.

## Verification of the new tests (mutation, not committed)

To show the raise tests fail on main's behaviour, the exception handler of `Run_Middleware` was made to re-raise
(the exception escapes `Execute_Command`, as on main), the tests were rebuilt and run, and the source was
restored. Result: 10 of the 12 new tests error out as unexpected errors (every raise test that expects a
callback error). `Test_Middleware_Handler_Exception_Propagates` and `Test_Middleware_Short_Circuit_No_Next`
pass on both, as they should: a handler exception propagates on main too, and a short-circuit raises nothing.

## Raise in the handler stage: post hooks run (human decision 2026-11-05)

A raising middleware in the handler stage is a middleware error for the post-handler hooks, as the reviewer
decided. The status is fixed right after the stage, from the outcome the raising frame restored (the same
`Middleware_Raised_Result` as before), then the post-handler hooks run once, then the result is returned:

* a rejecting post hook (`Outcome_Error`) does **not** replace the raise's status (review finding P1, fixed): the
  status of the raise, or of an earlier failure, or the non-zero exit code the handler chose, is the run's status;
  the rejection message is appended to `Callback_Message` after `; `. Before the fix the rejection returned
  `Exec_Post_Hook_Rejected` and so replaced exit 3 or the handler's code. Tests
  `Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Exit_3` (exit 3 on a clean run) and
  `Test_Middleware_Raise_Rejected_Post_Hook_Keeps_Handler_Code` (code 4 kept). **Both failed on dcf065d** (status
  `Exec_Post_Hook_Rejected`; the second also hit the `Exit_Code_Of` precondition before its status assertion was added);
* a raising post hook adds its message to the one `Callback_Message`, after `; `;
* the On_Finalize hooks run in the root command after the result, as for every status.

### Pre-prerequisite stage: which case applies (review finding P2)

The raise follows the **non-raising middleware error** of that stage, with no change of behaviour. In
`Execute_Command`, right after `Run_Middleware_Stage (..., Stage_Pre_Prerequisites, ...)`:

* `if Mw_Raised then Result := Middleware_Raised_Result (...); return;` (the raise);
* `if Ctx.Has_Error (Context) then ... Exec_Middleware_Error; return;` (the error without a raise);

Both return before the predicates, the handler and the post-handler hooks. So a pre-stage raise skips the post-handler
hooks, exactly as a pre-stage middleware error does. The finalizers still run in the root command, as for every status.
Tests: `Test_Middleware_Pre_Stage_Raise_Skips_Post_Hook` and, as the reference, `Test_Middleware_Pre_Stage_Error_Skips_Post_Hook`.
Both pass on dcf065d, so the existing behaviour is characterised, not changed.

The handler-stage raise is the case that runs the post hooks, because a handler-stage middleware error runs them too
(the branch after `Run_Middleware_Stage (..., Stage_Handler, ...)`).

Tests (`aclida_execution_tests.adb`, `--@covers llr_1_cmd.22`):

* `Test_Middleware_Raise_Runs_Post_Hook`: post hook runs exactly once, exit 3. **Failed on the branch before the
  change** (the post hook did not run; the assertion on the log).
* `Test_Middleware_Raise_Before_Handler_Runs_Post_Hook`: the same for a raise before `Next` (handler not run). **Failed
  before the change.**
* `Test_Middleware_Raise_After_Exit_Code_Runs_Post_Hook`: handler exit 4 kept, post hook once. **Failed before the
  change.**
* `Test_Middleware_Raise_Then_Post_Hook_Raises`: a raising post hook after the raise; the status and the log hold.
  Written after the change, so it was not seen failing first.

Not covered: the finalizer (On_Finalize) after a middleware raise. The root command exposes no middleware
registration (only hooks; `Get_Engine` returns a copy), so a root-level test cannot register the middleware. The
finalizer runs in the root command after every `Execute_Command` result, as the existing finalizer tests show for
the handler paths. Adding `Root_Command.Register_Global_Middleware` would close this; it is a new public API and
was not added without a decision.

## Known limit (found in layer 3, kept)

Effects that a middleware makes **before** its `Next` survive when it raises **after** that `Next`. The checkpoint is
the outcome of the chain below, and the state before `Next` is part of the same state, so the two cannot be told
apart. Only effects after the last `Next` are discarded. Example: a middleware that sets an error, calls `Next`, then
raises keeps the error (the run then reports it as a middleware error, not a callback error). The tests
`..._Handler_Error` and `..._Exit_Code` check the inner outcome is kept; no test pins the pre-`Next` effect, since
the limit is the design.

## Gates

See the table in the report of this layer. `tools/format_code.sh` and `tools/run_e2e.sh` are blocked by the shell
allowlist of this session, so they are not run here (see the report). The orchestrator ran both on the final tree:
format clean, e2e 33 ok, standard tests 2370/2370.

## Known gap — finalizers after a raising middleware (human decision 2026-11-05)

No test checks that `On_Finalize` runs after a raising middleware: `Root_Command` exposes no middleware
registration (`Get_Engine` returns a copy), so a root-level test cannot register one. Adding
`Root_Command.Register_Global_Middleware` would close it, but it is a new public API unrelated to the proof work;
the human decided not to add it in layer 3. The behaviour is covered at the `Execute_Command` level (post-handler
hooks run, exit 3); the root finalizer path is unchanged.
