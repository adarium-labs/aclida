# T3-3 layer 4 audit: the command handler as an opaque handle, handler exceptions as results

Scope: ADR-0042 (layer 4 amendment, 2026-11-05). Branch `track3/t3-3-l4-handler` off `main` 11d8682;
first commits `33b8706` (fix) and `5b84738` (docs); the observation change follows them.

## Decisions

* **Opaque handle everywhere the handler is stored.** `Handler_Procedure` is a subtype of
  `Aclida.CLI.Handler_Handle.Callbacks.Handler_Callback` (`Foo'Access` unchanged). `Handler_Entry.Handler`
  and `Get_Handler` use `Aclida.CLI.Handler_Handle.Handle`. `Run_Middleware_Stage` takes the handle. No
  package-level state.
* **Handler exception caught at the boundary.** `Run_Handler` (Off body, `Middleware_Chain.Callbacks`) takes
  the snapshot of state and reported diagnostics before the call. On an exception it restores both, records
  the handler message as the outcome of the handler's frame, and returns normally. `Proceed` therefore returns
  normally to the middleware around the handler.
* **Status.** A raised handler or middleware goes through `Middleware_Raised_Result`: first failure wins (an
  error, or a non-zero exit code kept; else `callback-error`, exit 3).
* **Observation (human decision 2026-11-05).** `Record_Raised_Outcome` (`Execution`) writes the callback error
  into the run's context (`Set_Error`, and `Set_Exit_Code` 3 only when the status is `callback-error`) before the
  post-handler hooks and the finalizers run. A status that keeps an earlier failure or a non-zero exit code
  records nothing new. The post-handler hooks and `On_Finalize` hooks therefore see the error state, the message
  and the exit code.
* **Failures while the outcome is built.** `Chain.Recording` is True while the message is built and `Raised`
  is set after it (`Run_Handler`, `Run_Middleware`). A failure in there is not a frame's failure: every
  enclosing frame re-raises it, so it propagates unconverted (ADR-0042 § 3). This is the P3 point of the review
  of `5b84738`. It is not tested: the message is built by the translation seam, and a raising translation
  callback could inject it, but this layer did not add that test (see Residual).
* **Message.** `the handler of the command '{0}' raised the exception '{1}': {2}` (new msgid; catalogue
  regenerated).
* **Root comment (review P2).** The `Finalize_Run` fallback comment in `Run_With_Argv` now says that the
  fallback context carries the run's exit code and last error, and that the normal path gives the hooks the run's
  context, where a raised callback is already recorded.

## Behaviour that changed (and was checked)

* Exit code 4 set by a handler that then raises: result 3; the handler's effect is discarded
  (`Test_Handler_Raise_After_Exit_Code_Is_3`). Matches the rule: no earlier failure, so the run exits 3.
* Handler `Report (error)` then raise: the report is discarded (`Test_Handler_Raise_Discards_Report`).
* Two middlewares around a raising handler: both continue after `Next`, exit 3
  (`Test_Handler_Raise_Under_Two_Middlewares`).
* Raising handler: the post hook observes the error state, exit 3 and the message
  (`Test_Handler_Raise_Post_Hook_Observes_Error`); the finalizer observes the same
  (`Test_Handler_Finalizer_Observes_Callback_Error`, root level).
* Raising middleware: the post hook observes the error state, exit 3 and the message
  (`Test_Middleware_Raise_Post_Hook_Observes_Error`).
* Handler sets exit code 4, then a middleware raises after `Next`: the post hook observes exit 4 and no
  error (`Test_Exit_Four_Then_Middleware_Raise_Observes_4`; first failure wins).
* Pre hook failed earlier: handler not run (unchanged, existing tests).

## Red phase

The three observation tests were built against `5b84738` before the change and failed there
(`Test_Handler_Raise_Post_Hook_Observes_Error`: the post hook sees no error; `Test_Middleware_Raise_Post_Hook_Observes_Error`:
the same; `1.24: the finalizer observes the callback error, exit 3 and the message`: the finalizer sees no error).
The exit-4 test passed there, as it pins existing behaviour.

## Contradictions and judgement calls

1. **Root-level tests that asserted propagation.** Rewritten to the callback-error outcome (exit 3, name and
   message on stderr, no propagation): five in `aclida_captured_run_tests.adb`, and the completion-provider test
   in `aclida_completion_runtime_tests.adb`. The completion provider runs inside the built-in `__complete`
   handler, so the rule covers it. **Accepted** by the human decision of 2026-11-05.
2. **Nested run from a handler** (`Test_Nested_Run_*`): the rejected inner run raises inside the outer handler,
   so it is caught. Rewritten to exit 3. The outer finalizer now observes the outer callback error.
3. **Finalizer context.** Before this change the finalizer saw the restored context (no error, exit 0). Decided
   by the human (2026-11-05): the finalizers and post-handler hooks must observe the callback failure. Implemented
   as above. **Middleware:** the same, through `Record_Raised_Outcome`; tested at engine level through a post hook
   (root-level middleware registration is not public: `Root_Command.Get_Engine` returns a copy).
4. **A middleware's own error after `Next`** is kept as the run's status (human decision, accepted).
5. **Failing report of a handler failure** (`Test_Failure_Report_Raise_Keeps_Original`): ADR-0042 § 3 says a
   failure while building the report propagates. The test asserts that propagation.

## Hook gap (human request: check and report; hook semantics not changed)

* **Raising hook (layer 2).** `Invoke_Hook_Entry` restores the pre-hook outcome (`aclida-cli-hooks.adb:186-187`)
  before it returns `Callback_Raised`. A later hook or finalizer therefore sees no error from a raising hook.
  Whether a post hook after a raising post hook still runs was **not checked** in this layer.
* **Raising predicate.** A predicate exception returns `Exec_Callback_Error` before the hooks run and records
  nothing in the context, so the finalizers see no error. Not checked by a test in this layer.
* These two are the same gap as the one closed for handler and middleware. Decision for the human: extend the
  recording to hooks and predicates, or keep them as they are.

## Residual

* A non-terminating handler ends the run (not claimed).
* `Storage_Error` building the outcome and task abort are not converted (ADR-0042 § 3).
* The P3 construction-failure path is not tested (see Decisions).

## Requirements

* `llr_1_cmd.24` (new): handler raise → callback-error, exit 3, post hooks and finalizers observe it, first failure wins.
* `llr_1_cmd.22` amended: propagation clause replaced by a reference to llr_1_cmd.24; the observation bullet and the
  decision (layer 4) added.
* `llr_3_hooks.8` amended: a paragraph stating that post-handler and `On_Finalize` hooks observe the run as recorded
  in its context; decision (layer 4) added, and the raising hook keeps its semantics.
* `llr_7_exit_codes.17` amended: the re-raise covers defects and user code outside the boundary.

## Gates

Final gate after the observation change and formatting:

| Gate | Result |
|------|--------|
| `regen_pot.sh` and `--check` | up to date |
| `alr build` (debug) | exit 0, no messages beyond the pre-existing `shared.gpr` notice |
| `alr build --release` | exit 0, same notice |
| tests, standard | 2382 run, 0 failed assertions, 0 unexpected errors |
| tests, uxstring | 2382 passed |
| tests, wide_wide_string | 2382 passed |
| `make validate-reqs` | 52 files, 0 errors, 0 warnings |
| `make migration-check` | 0 violations |
| `make trace-check` | 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` (after formatting) | 110 findings (66 errors, 44 unproved); the script exits 1 with `FAIL cli`, as on the layer 4 baseline run |
| `tools/prove_diff.sh cli` (after formatting) | 110 now, 110 in baseline: 0 NEW, 0 FIXED |
| `tools/format_code.sh` | exit 0 |
| `tools/run_e2e.sh` | exit 0, 33 scenarios `ok` |

The baseline was not updated.

## Layer 5: hooks and predicates (human decision 2026-11-06)

Scope: ADR-0042 layer 5 amendment. Same rule as layer 4, extended to every hook kind and to predicates.

### Decisions

* **Recording.** A raised pre hook, post hook or predicate builds its result with `Raised_Callback_Result` (renamed
  from `Middleware_Raised_Result`, shared by middleware, handler, hook and predicate) and records it with
  `Record_Raised_Outcome`. The context then holds the error state, the message and exit code 3 only when the run had
  no failure and exit code 0. A run that already failed or exited non-zero keeps its code and records no error (first
  failure wins; the same judgement as layer 4).
* **Predicate.** The predicate branch used to call `Set_Error` for a raise too, which left exit code 1 in the context
  (the finalizers saw 1, not 3). It now records the callback-error outcome instead.
* **Pre hook.** The explicit `Exec_Callback_Error` of a raised pre hook is replaced by the shared result, so the
  returned code and the recorded context cannot disagree (a pre-stage middleware that set exit code 4 keeps 4).
* **Post hook.** The raised branch records the outcome. Other statuses fall through as before.
* **Stderr order.** The predicate and pre-hook results now carry `Callback_Raised`, so the root command reports the
  callback error before the `On_Finalize` hooks run, not after. The text is unchanged.

### Question 2: does a later post hook still run after a raising post hook?

No. `Execute_Hooks_At_Point` returns at the first raise, so the rest of `On_Post_Handler` is skipped. The finalizers
still run and observe the raise. Behaviour kept and documented; pinned by `Test_Raising_Post_Hook_Ends_Its_Point`
(engine level).

### Points without a later observer

* `On_Initialize`: a raise returns `Exit_Internal` before any later point, and no finalizer runs (the run is not
  initialized). No later observer.
* `On_Finalize`: last hook of the run; no later observer. Effect: the stderr report and the exit code (unchanged).
* Root-level points (`On_Pre_Parse`, `On_Validation_Success`, ...): they return `Exit_Internal` at the raise; the
  finalizers observe the raise through their own context (reported error and run exit code). Unchanged, not re-tested.

### Red / green evidence

Red, on the layer 4 tree (before the implementation; new tests only):

| Test | Result on base |
|------|----------------|
| `Test_Pre_Hook_Raise_Finalizer_Observes_Callback_Error` | FAIL: the finalizer observes no error |
| `Test_Post_Hook_Raise_Finalizer_Observes_Callback_Error` | FAIL: the finalizer observes no error |
| `Test_Raising_Predicate_Finalizer_Observes_Callback_Error` | FAIL: `the finalizer observes exit code 3, got 1` |
| `Test_Exit_Four_Then_Post_Hook_Raise_Finalizer_Observes_4` | PASS: pins existing behaviour (first failure wins) |
| `Test_Raising_Post_Hook_Ends_Its_Point` | PASS: pins existing behaviour (point ends at the raise) |

Green, after the implementation: standard backend 2387 run, 0 failed, 0 errors (before: 3 failed assertions).

### Gates

| Gate | Result |
|------|--------|
| `alr build` (debug, libs/cli) | exit 0; only the pre-existing `shared.gpr` notice |
| `alr build --release` (libs/cli) | exit 0; same notice |
| tests, standard | 2387 run, 0 failed, 0 errors |
| `run-all-backends.sh uxstring` | 2387 passed |
| `run-all-backends.sh wide_wide_string` | 2387 passed |
| `tools/format_code.sh` | BLOCKED by the lean-ctx shell allowlist (not run) |
| `tools/run_e2e.sh` | exit 0, 33 scenarios `ok` |
| `tools/i18n_extract/scripts/regen_pot.sh --check` | exit 0, catalogue up to date |
| `gmake migration-check` | 0 violations |
| `gmake trace-check` | 52 files, 0 errors, 0 warnings |
| `gmake validate-reqs` | 52 files, 0 errors, 0 warnings; migration map regenerated |
| `tools/prove.sh cli -- -k` | 110 findings (66 errors, 44 unproved); exits 1 with `FAIL cli`, as on the baseline |
| `tools/prove_diff.sh cli` | 110 now, 110 in baseline: 0 NEW |

The baseline was not updated.

### Follow-up: first failure visible to finalizers after a raising post hook (review P1)

Review of 5a84dc5 (Terra): `Execute_Command` entered `Phase_Post_Hooks` before returning a handler or middleware
error, and `Has_Error` is phase-based, so the finalizers lost the first failure. The fault is not raise-specific: a plain
handler error reaching the post-hook block lost it too. Fix: the `Had_Error` branch restores the failure after the
result is fixed (`Set_Error` then `Set_Exit_Code`, the result's own code). The classification is still read before
the restore.

* Red on 5a84dc5: `Test_Handler_Error_Then_Post_Hook_Raise_Finalizer_Observes_Error` FAIL (finalizer sees no error;
  exit 4 already correct). Suite 2388 run, 1 failed assertion.
* Green: plain handler error with no raise (`Test_Handler_Error_Finalizer_Observes_Error`, added as a regression test)
  passes with the fix. The plain case was not run on 5a84dc5; the claim it was also lost comes from reading the code.
* Final gates (after `tools/format_code.sh`, now allowlisted):

| Gate | Result |
|------|--------|
| `alr build` debug / `--release` | exit 0 / exit 0; only the `shared.gpr` notice |
| tests, standard | 2389 run, 0 failed, 0 errors |
| `run-all-backends.sh uxstring` / `wide_wide_string` | 2389 passed / 2389 passed |
| `tools/format_code.sh` | exit 0 (touched only the changed regions) |
| `tools/run_e2e.sh` | exit 0, 33 scenarios `ok` |
| `regen_pot.sh --check` | exit 0, up to date |
| `gmake migration-check` / `trace-check` / `validate-reqs` | 0 violations / 52 files, 0 errors / 52 files, 0 errors |
| `tools/prove.sh cli -- -k` | 110 findings (66 errors, 44 unproved); `FAIL cli` as on the baseline |
| `tools/prove_diff.sh cli` | 110 now, 110 in baseline: 0 NEW |

The baseline was not updated.
