# T3-3 layer 4 audit: the command handler as an opaque handle, handler exceptions as results

Scope: ADR-0042 (layer 4 amendment, 2026-11-05). Branch `track3/t3-3-l4-handler` off `main` 11d8682.

## Decisions

* **Opaque handle everywhere the handler is stored.** `Handler_Procedure` is now a subtype of
  `Aclida.CLI.Handler_Handle.Callbacks.Handler_Callback` (`Foo'Access` unchanged). `Handler_Entry.Handler`
  and `Get_Handler` use `Aclida.CLI.Handler_Handle.Handle`. `Run_Middleware_Stage` takes the handle. No
  package-level state. Equality is the predefined equality of the private handle type, used only in tests.
* **Handler exception caught at the boundary.** `Run_Handler` (Off body, `Middleware_Chain.Callbacks`)
  takes the snapshot of state and reported diagnostics before the call. On an exception it restores both,
  records `Handler_Raised`, `Raised` and the handler message, and returns normally. `Proceed` therefore
  returns normally to the middleware around the handler.
* **Status.** The raised handler goes through the same `Middleware_Raised_Result` as a raising middleware:
  first failure wins (an error, or a non-zero exit code kept, else `callback-error`, exit 3).
  Post-handler hooks and finalizers run as after a middleware raise.
* **Message.** `the handler of the command '{0}' raised the exception '{1}': {2}` (new msgid; catalogue
  regenerated).

## Behaviour that changed (and was checked)

* Exit code 4 set by a handler that then raises: result 3; the effect is discarded (test
  `Test_Handler_Raise_After_Exit_Code_Is_3`). Matches the rule: the handler has no earlier failure, so the
  run exits 3.
* Handler `Report (error)` then raise: the report is discarded (`Test_Handler_Raise_Discards_Report`).
* Two middlewares around a raising handler: both continue after `Next`, exit 3
  (`Test_Handler_Raise_Under_Two_Middlewares`).
* Pre hook failed earlier: handler not run (unchanged, existing tests).

## Contradictions found and how they were resolved

1. **Root-level tests that asserted propagation.** `aclida_captured_run_tests.adb` had five tests whose
   handler raised and expected the exception out of `Run`, and `aclida_completion_runtime_tests.adb`
   expected a completion provider's `Program_Error` to escape. All are rewritten to the callback-error
   outcome (exit 3, name and message on stderr, no propagation). The completion provider runs inside the
   built-in `__complete` handler, so it is on the handler path; the rule covers it. Judgement call; flagged
   for the reviewer.
2. **Nested run from a handler** (`Test_Nested_Run_*`): the rejected inner run raises inside the outer handler,
   so it is caught as well. Rewritten to exit 3.
3. **Finalizer context after a raising handler.** The finalizer's `Context` is the restored context: it
   carries no error and exit code 0 from the handler, while the run exits 3. The callback error is reported
   on stderr. Layer 3 has the same property for middleware raises. The test was changed to assert it.
   **Open point for the reviewer:** hooks documented as "see the outcome of the run" receive no error for a
   raising handler or middleware.
4. **Failing report of a handler failure** (`Test_Failure_Report_Raise_Keeps_Original`): ADR-0042 § 3 says
   a failure while building the report propagates. The test now asserts that propagation.

## Residual

* A middleware around the handler that sets its own error after `Next` returned keeps that error as the
  status (same as layer 3 for middleware raises; the nesting rule covers raises only).
* A non-terminating handler ends the run (not claimed).
* `Storage_Error` building the outcome and task abort are not converted (ADR-0042 § 3).

## Requirements

* `llr_1_cmd.24` (new): handler raise → callback-error, exit 3, post hooks and finalizers, first failure wins.
* `llr_1_cmd.22` amended: propagation clause replaced by the reference to llr_1_cmd.24.
* `llr_7_exit_codes.17` amended: the re-raise now covers defects and user code outside the boundary.

## Tests

* New engine tests (`aclida_execution_tests.adb`): 4 raising-handler tests plus the renamed
  `Test_Middleware_Handler_Exception_Is_Callback_Error`.
* Root-level tests rewritten in `aclida_captured_run_tests.adb` (6) and `aclida_completion_runtime_tests.adb` (1).
* Mutation check (`raise;` added at the end of `Run_Handler`, the layer 3 behaviour): 2 FAIL and
  10 ERROR among the 12 raising-handler tests (all of the new and rewritten raising tests that reach the
  handler). The source was restored and rebuilt, and the suite passed again.

## Gates

| Gate | Result |
|------|--------|
| `alr build` (debug) | exit 0, no messages beyond the pre-existing `shared.gpr` notice |
| `alr build --release` | exit 0, no messages beyond the same notice |
| tests, standard | 2378 run, 0 failed assertions, 0 unexpected errors (before and after formatting) |
| tests, uxstring | 2378 passed |
| tests, wide_wide_string | 2378 passed |
| `regen_pot.sh --check` | up to date (regenerated once; regenerated again after formatting) |
| `make migration-check` | 0 violations; the map `docs/requirements-migration-map.md` regenerated |
| `make validate-reqs` | 52 files, 0 errors, 0 warnings |
| `make trace-check` | 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` | 110 findings (66 errors, 44 unproved), the baseline count |
| `tools/prove_diff.sh cli` | 110 now, 110 in baseline: 0 NEW, 0 FIXED. Run before formatting; not re-run after |
| `tools/format_code.sh` | exit 0 (ran; not blocked) |
| `tools/run_e2e.sh` | exit 0, 33 scenarios `ok` (ran; not blocked) |

The baseline was not updated.
