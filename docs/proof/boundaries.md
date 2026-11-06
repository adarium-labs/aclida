# Proof boundaries

Register of every explicit `SPARK_Mode => Off` boundary that the proof of `libs/cli` relies on. ADR-0003 (Current State) sanctions an explicit, documented `SPARK_Mode => Off` boundary as the way a unit leaves proof. This file is that documentation. Each entry says what is outside proof and what is claimed about it.

Decided in [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).

## Rules

* No exception to the ADR-0003 hygiene rule. An Off boundary is not a discharge: no `pragma Assume`, no `pragma Annotate (..., Assume, ...)`, no suppressed check. Its declared contract is trusted, not proved, and an entry states the trust premise.
* An entry is added in the same commit as the Off boundary it describes. An Off unit with no entry is a review failure.
* Every `SPARK_Mode => Off` boundary has a trusted declared contract. That is what ADR-0003 (Current State) sanctions, and it is distinct from the hygiene rule, which stays unviolated: no `pragma Assume`, no `pragma Annotate (..., Assume, ...)`, no suppressed check.
* An entry is never deleted. When a boundary is ported to SPARK, its status becomes `retired` with the date and the commit.
* A boundary's declared contract is trusted, not proved. It is documented, reviewed and tested. The entry states the trust premise and what is not claimed, so the claim cannot grow by implication.

## Entry format

Each entry has these fields, in this order:

* **ID**: `B-<area>-<n>`.
* **Unit**: the Ada unit or units, with their path.
* **Status**: `planned`, `in force` or `retired (date, commit)`.
* **Why Off**: why the unit cannot be analysed by GNATprove.
* **Contract shape**: the declared contract of the boundary, as written in the spec.
* **Not claimed**: what the proof does not rely on, and what is outside the claim.
* **Evidence**: the tests, reviews and checks that support the boundary claim. Items not yet done are marked as planned.
* **Owner ADR**: the ADR that decided the boundary.

## Entries

### B-CB-1: callback dispatch body

* **Unit**: the body of `Evaluate` in `Aclida.CLI.Predicate_Handle.Callbacks`. The spec, `libs/cli/src/aclida-cli-predicate_handle-callbacks.ads`, is `SPARK_Mode` On and declares `Evaluate` with its `Pre` and `Global`. The body, `libs/cli/src/aclida-cli-predicate_handle-callbacks.adb`, is `SPARK_Mode` Off. The callers that need the full `Execution_Context` view are in the child `Aclida.CLI.Prerequisites.Predicates` (`libs/cli/src/aclida-cli-prerequisites-predicates.ads`, body `SPARK_Mode` Off; ADR-0042 amendment of 2026-11-05). About five lines per family.
* **Status**: in force for the placement since layer 1 (commit `f9c8967`): the spec is On and the body is Off. The evidence items below are still planned.
* **Why Off**: the body calls an access-to-subprogram value whose target is user code. That target is not analysable, so the body is outside SPARK. The call is the only place user code runs on the carrier path.
* **Contract shape**: as shipped, `procedure Evaluate (Item : Handle; Context : Execution_Context; Status : out Predicate_Status; Exception_Name : out String_Type; Exception_Message : out String_Type) with Pre => not Is_Null (Item), Global => (In_Out => User_Code.World)`. The body sets `Status` to `Holds` or `Not_Holds`, or catches any exception (`when Error : others`), sets `Status` to `Raised`, and copies the exception name and message. No `Post` on user behaviour. No termination contract. (The ADR § 1 design used `Result` and `Outcome`; the shipped signature is the one above.)
* **Provider dispatch (layer 6, T3-5)**: `Aclida.CLI.Value_Providers.Handle.Callbacks` (`Dispatch_Lookup`, `Dispatch_Name`) and `Aclida.CLI.Shortcuts.Handle.Callbacks` (`Dispatch_Lookup`, `Dispatch_Name`, `Dispatch_List`) are the same kind of body: spec `SPARK_Mode` On, body Off, `Global => (In_Out => User_Code.World)`. They are the only calls of provider user code on the registry path. The dispatches that propagate are kept for the callers outside a run; the run path catches through `Try_Lookup` and `Try_Name` (layer 7 below). The callers are in `Aclida.CLI.Commands.Root_Command` (`Bind_Config_Providers`, `Handle_Shortcut_List`, `Register_Shortcut_Provider`, `Bind_Shortcuts`). The serializer (`Aclida.CLI.Command.Serialization`) still calls `Name` and `List` on the provider it is given, through the propagating dispatch or directly; it is outside the run path, and its error surface is pending (layer 7 below).
* **Not claimed**:
  * that the body is analysed, or that the declared `Global` is verified against the callee;
  * that user code terminates;
  * that callbacks affect only their parameters and `User_Code.World` (the trust premise, ADR-0042 § 2). The premise is trusted, not checked;
  * that user code does not reach library package state other than through its parameters (P-CB, checked, not proved; see ADR-0042 § 2);
  * that the body cannot raise `Storage_Error` while it builds the outcome. Such exceptions propagate (ADR-0042 § 3);
  * that task abort is handled. Abort is not exception propagation: it is not handled, and the run terminates without an outcome (ADR-0042 § 3);
  * the correctness of a callback's result;
  * that the predefined equality of `Predicate_Handle.Handle` is analysed. `Prerequisites_Equal` (`libs/cli/src/aclida-cli-prerequisites.ads`, a SPARK expression function) compares `Predicate` values through that equality, and its reflexivity, symmetry and transitivity are proved from it. The full view of `Handle` (an access value) is in the `SPARK_Mode` Off private part and is not inspected by GNATprove. The equality is an equivalence by Ada semantics (RM 4.5.2), not by proof of the body (layer 1 audit, `workflow/t3-3/layer1-new-audit.md`).
* **Evidence**: planned. A test per family for `Ok` and for `Callback_Raised`, with the exception name and message checked; a review checklist item for any change to the body; the examples and tests audit for handlers that mutate the executing `Root_Command`; the exposed-check audit (`-k`, full mode) at each layer. None of these has been run.
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).

**Extension to the hook dispatch units (layer 2, 2026-11-05).** The same boundary covers the three hook dispatches, which have the same shape: the body of `Invoke` in `Aclida.CLI.Hook_Handle.Callbacks` (`libs/cli/src/aclida-cli-hook_handle-callbacks.adb`), and the body of `Run` in `Aclida.CLI.Legacy_Pre_Hook_Handle.Callbacks` and `Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks`. Each spec is `SPARK_Mode` On with `Global => (In_Out => User_Code.World)` and a `Pre` of `not Is_Null (Item)`; each body is `SPARK_Mode` Off. Their handle types are in their own packages (`Aclida.CLI.Hook_Handle`, `Aclida.CLI.Legacy_Pre_Hook_Handle`, `Aclida.CLI.Legacy_Post_Hook_Handle`), and the result and context types they name are in `Aclida.CLI.Hook_Types`. The trust premise is the one stated for `Evaluate`.

**Extension to the handler dispatch (layer 4, 2026-11-05).** The body of `Invoke` in `Aclida.CLI.Handler_Handle.Callbacks` (`libs/cli/src/aclida-cli-handler_handle-callbacks.adb`) is the same kind of unit: spec On with `Global => (In_Out => User_Code.World)` and `Pre => not Is_Null (Item)`, body Off. The caller that catches is the Off body of `Run_Handler` in `Aclida.CLI.Middleware_Chain.Callbacks`. A handler exception is caught there, its effects on the context and the reported diagnostics are discarded, and the failure is the outcome of the handler's frame, reported as `callback-error` with exit code 3 (`llr_1_cmd.24`, `llr_7_exit_codes.17`; ADR-0042 § 3, human decision 2026-11-05). Not claimed for this unit: that a handler's partial effects before it raised are the only ones discarded (the restore covers the context state and the reported diagnostics, not library state the handler changed through its parameters or `World`); and that a handler that does not terminate ends the run.

The hook dispatch applies the same exception policy as the predicate dispatch (ADR-0042 § 3, human decision 2026-11-05). In the Off body of `Invoke` and of `Run`, an exception raised by any hook (named, legacy pre, legacy post, `On_Finalize`, error hooks) is caught, and it is reported as the `callback-error` outcome with exit code 3 (`llr_3_hooks.18`, `llr_7_exit_codes.17`). No exception leaves `Run` for a hook failure. For the hook units, the not-claimed list also includes: that the partial effects of a hook on `World` before it raised are undone (they are not, and the run ends at that point); and that a hook that does not terminate ends the run.

**Extension to the middleware and handler dispatch units (layer 3, 2026-11-05).** The same boundary covers the body of `Proceed` in `Aclida.CLI.Middleware_Chain.Callbacks` (`libs/cli/src/aclida-cli-middleware_chain-callbacks.adb`), which calls each middleware and then the handler. Its spec is `SPARK_Mode` On with `Global => (In_Out => User_Code.World)` and a `Pre` of `Next.Activation < Max_Chain`; its body is `SPARK_Mode` Off. The handler dispatch `Invoke` in `Aclida.CLI.Handler_Handle.Callbacks` (`libs/cli/src/aclida-cli-handler_handle-callbacks.adb`) has the same shape. The chain value and the handles are in `Aclida.CLI.Middleware_Chain` and `Aclida.CLI.Handler_Handle`; the value operations (`Init`, `Add`) are SPARK On. The trust premise is the one stated for `Evaluate`.

The middleware exception policy (ADR-0042 § 3, human decision 2026-11-05; `llr_1_cmd.22`) is applied in the body of `Proceed`: an exception raised by a middleware is caught in that middleware's own frame and reported as the `callback-error` outcome with exit code 3. The effects of the middleware on the exit code, the error state and the reported diagnostics are discarded, and the chain stops. When the middleware had called `Next` before it raised, the outcome of the chain below it is kept. An exception propagated by the handler is not caught by a middleware frame: it is recorded and re-raised unchanged, so it is not attributed to the middleware.

For the middleware and handler units, the not-claimed list also includes: that the middleware's effects on `World` other than the exit code, the error state and the reported diagnostics are undone when it raises (they are not); that the handler's effects are undone when a middleware above it raises after `Next` (they are kept, by the nesting rule); and that a middleware that does not terminate ends the run.

**Extension to the provider dispatch units (layer 7, 2026-11-06).** The `Try_Lookup` and `Try_Name` bodies of `Aclida.CLI.Value_Providers.Handle.Callbacks` and of `Aclida.CLI.Shortcuts.Handle.Callbacks` (`libs/cli/src/aclida-cli-value_providers-handle-callbacks.adb`, `libs/cli/src/aclida-cli-shortcuts-handle-callbacks.adb`) are the same kind of body: spec `SPARK_Mode` On with `Global => (In_Out => User_Code.World)`, body Off. An exception the provider propagates is caught, and reported as `Raised` with its name and message. The run path (`Bind_Config_Providers` and `Expand_Shortcuts` with `Catch => True` in `Aclida.CLI.Commands.Root_Command`) reports it as the `callback-error` internal error with exit code 3 (`llr_20_shell.54`, `llr_20_shell.55`, `llr_20_shell.56`, `llr_20_shell.57`; ADR-0042 layer 7). The provider receives neither the context nor the diagnostics, so the binding applies nothing from a raising call.

For the layer 7 bodies, the not-claimed list also includes: that the provider's effects on `World` before it raised are undone (they are not); and that a provider that does not terminate ends the run.

**Still propagating (decision pending, layer 7).** The `Dispatch_Lookup`, `Dispatch_Name` and `Dispatch_List` bodies keep propagating, as before. Their callers outside a run are: the public `Bind_Shortcuts` (called by user code before `Run`, see `examples/command-shortcuts`), `Register_Shortcut_Provider` (`List` and `Name` at registration), and the public `Serialize_To_JSON` (`Aclida.CLI.Command.Serialization`), which the `__dump-registry` path of a handler-only root also reaches inside `Run`, outside the handler frame. Until a human decides how these surfaces report an error, a provider exception on them propagates, and the boundary entry claims nothing for them.

### B-CB-2: E-pull driver

* **Unit**: the Off driver loop of the E-pull layer, not yet written (planned with ADR-0042 § 4).
* **Status**: planned, introduced with E-pull after spike S1.
* **Why Off**: the driver calls the callback dispatches (B-CB-1) and runs the user code they reach. It is the only caller of user code for the prerequisite, hook and handler sequence.
* **Contract shape**: the driver has no contract of its own. The proved core declares `Next_Action` and `Report`. The sequencing property (the handler is requested only after every predicate reports success) is a `Post` of `Next_Action`.
* **Not claimed**:
  * that the driver executes the action the core requested;
  * that the driver reports the actual outcome of that execution (the real Boolean, or `Callback_Raised`), and not a value it chose.
  
  The sequencing property holds only if these reports are faithful. The core sees only the reports and cannot check them.
* **Evidence**: planned. A test per action kind that checks the reported outcome against the callback's real result. Prototype `p1` is proved at level 2 for the core, and the driver is not part of that proof.
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).
