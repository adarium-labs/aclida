# Proof boundaries

Register of every explicit `SPARK_Mode => Off` boundary that the proof of `libs/cli` relies on. ADR-0003 (Current State) sanctions an explicit, documented `SPARK_Mode => Off` boundary as the way a unit leaves proof. This file is that documentation. Each entry says what is outside proof and what is claimed about it.

Decided in [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).

> **Historical notice (ADR-0045, lot U7).** The entries are a record of each decision. Where an entry names
> `String_Type`, `String_Types`, anystrings, `Conversion_Boundary`, the "five back ends" or a `standard` / `wide` backend,
> that wording describes the state before ADR-0045 removed the backend matrix; the current text type is
> `Aclida.UTF_8.UTF_8_String`, and no string crate is in the closure. The decision record of a retired design is kept.
> An entry whose boundary is still in force states the current boundary first and keeps the earlier design under a
> dated "History" heading (B-ARITY-1), or inline in the bullet it concerns (B-SLICE-1 "Why Off", B-BOOL-1 "Evidence").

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
* **Contract shape**: as shipped, `procedure Evaluate (Item : Predicate_Handle.Handle; Context : Aclida.CLI.Context.Execution_Context; Status : out Predicate_Status; Exception_Name : out Callback_Text; Exception_Message : out Callback_Text) with Pre => not Predicate_Handle.Is_Null (Item), Global => (In_Out => Aclida.CLI.User_Code.World)`. Both exception outputs are `out Callback_Text` (a private type); `Value (Item : Callback_Text) return Aclida.UTF_8.UTF_8_String` extracts the UTF-8 text (`aclida-cli-predicate_handle-callbacks.ads`, lines 54–68). The body sets `Status` to `Holds` or `Not_Holds`, or catches any exception (`when Error : others`), sets `Status` to `Raised`, and copies the exception name and message. No `Post` on user behaviour. No termination contract. (The ADR § 1 design used `Result` and `Outcome`; the shipped signature is the one above.)
* **Provider dispatch (layer 6, T3-5, amended layer 7)**: `Aclida.CLI.Value_Providers.Handle.Callbacks`
  (`Try_Lookup`, `Try_Name`) and `Aclida.CLI.Shortcuts.Handle.Callbacks` (`Try_Lookup`, `Try_Name`, `Try_List`)
  are the same kind of body: spec `SPARK_Mode` On, body Off, `Global => (In_Out => User_Code.World)`. Their calls
  are the lookup, name and list calls of the registry, execution and serialization paths. Every such call of
  provider user code goes through them, and each one catches the provider's exception (layer 7 below). The
  callers are in `Aclida.CLI.Commands.Root_Command` (`Bind_Config_Providers`, `Bind_Shortcuts`,
  `Register_Shortcut_Provider`, `Handle_Shortcut_List`) and in the serializer `Aclida.CLI.Command.Serialization`.
  * Two calls are outside this dispatch. The built-in handlers `shortcut add` and `shortcut remove` call the
    provider's `Add` and `Remove` directly: `Handle_Shortcut_Add` in
    `libs/cli/src/aclida-cli-commands-root_command.adb:3160` and `Handle_Shortcut_Remove` in
    `libs/cli/src/aclida-cli-commands-root_command.adb:3209`. Neither handler body has an exception handler, so
    an exception raised by `Add` or `Remove` leaves the handler body. It is caught in `Run_Handler`
    (`libs/cli/src/aclida-cli-middleware_chain-callbacks.adb:270-273`), the layer 4 handler frame, and reported
    as `callback-error`, exit code 3.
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

**B-CB-1 hook registration (P7e-4a, 2026-11-25).** The three `To_Handle` functions that turn a hook into the handle a registry entry stores (`Aclida.CLI.Hook_Handle.Callbacks`, `Aclida.CLI.Legacy_Pre_Hook_Handle.Callbacks`, `Aclida.CLI.Legacy_Post_Hook_Handle.Callbacks`) carry `Post => not Is_Null (To_Handle'Result)`. Their bodies are SPARK_Mode Off, so the postcondition is a trusted contract of this boundary: GNATprove assumes it and it is checked at run time under `-gnata`. No `pragma Assume` is used. The registry it feeds (`Aclida.CLI.Hooks.Hook_Vector`) is a private type, so these handles are the only way an entry is built.

**Extension to the handler dispatch (layer 4, 2026-11-05).** The body of `Invoke` in `Aclida.CLI.Handler_Handle.Callbacks` (`libs/cli/src/aclida-cli-handler_handle-callbacks.adb`) is the same kind of unit: spec On with `Global => (In_Out => User_Code.World)` and `Pre => not Is_Null (Item)`, body Off. The caller that catches is the Off body of `Run_Handler` in `Aclida.CLI.Middleware_Chain.Callbacks`. A handler exception is caught there, its effects on the context and the reported diagnostics are discarded, and the failure is the outcome of the handler's frame, reported as `callback-error` with exit code 3 (`llr_1_cmd.24`, `llr_7_exit_codes.17`; ADR-0042 § 3, human decision 2026-11-05). Not claimed for this unit: that a handler's partial effects before it raised are the only ones discarded (the restore covers the context state and the reported diagnostics, not library state the handler changed through its parameters or `World`); and that a handler that does not terminate ends the run.

The hook dispatch applies the same exception policy as the predicate dispatch (ADR-0042 § 3, human decision 2026-11-05). In the Off body of `Invoke` and of `Run`, an exception raised by any hook (named, legacy pre, legacy post, `On_Finalize`, error hooks) is caught, and it is reported as the `callback-error` outcome with exit code 3 (`llr_3_hooks.18`, `llr_7_exit_codes.17`). No exception leaves `Run` for a hook failure. For the hook units, the not-claimed list also includes: that the partial effects of a hook on `World` before it raised are undone (they are not, and the run ends at that point); and that a hook that does not terminate ends the run.

**Extension to the middleware and handler dispatch units (layer 3, 2026-11-05).** The same boundary covers the body of `Proceed` in `Aclida.CLI.Middleware_Chain.Callbacks` (`libs/cli/src/aclida-cli-middleware_chain-callbacks.adb`), which calls each middleware and then the handler. Its spec is `SPARK_Mode` On with `Global => (In_Out => User_Code.World)` and a `Pre` of `Next.Run.Activation < Max_Chain`; its body is `SPARK_Mode` Off. The handler dispatch `Invoke` in `Aclida.CLI.Handler_Handle.Callbacks` (`libs/cli/src/aclida-cli-handler_handle-callbacks.adb`) has the same shape. The chain value and the handles are in `Aclida.CLI.Middleware_Chain` and `Aclida.CLI.Handler_Handle`; the value operations (`Begin_Stage`, `Add`) are SPARK On, and the chain holds the run's machine (`Run`). The trust premise is the one stated for `Evaluate`.

The middleware exception policy (ADR-0042 § 3, human decision 2026-11-05; `llr_1_cmd.22`) is applied in the body of `Proceed`: an exception raised by a middleware is caught in that middleware's own frame and reported as the `callback-error` outcome with exit code 3. The effects of the middleware on the exit code, the error state and the reported diagnostics are discarded, and the chain stops. When the middleware had called `Next` before it raised, the outcome of the chain below it is kept. An exception propagated by the handler is not caught by a middleware frame: it is recorded and re-raised unchanged, so it is not attributed to the middleware.

For the middleware and handler units, the not-claimed list also includes: that the middleware's effects on `World` other than the exit code, the error state and the reported diagnostics are undone when it raises (they are not); that the handler's effects are undone when a middleware above it raises after `Next` (they are kept, by the nesting rule); and that a middleware that does not terminate ends the run.

**Extension to the provider dispatch units (layer 7, 2026-11-06).** The `Try_Lookup`, `Try_Name` and `Try_List` bodies of `Aclida.CLI.Value_Providers.Handle.Callbacks` and of `Aclida.CLI.Shortcuts.Handle.Callbacks` (`libs/cli/src/aclida-cli-value_providers-handle-callbacks.adb`, `libs/cli/src/aclida-cli-shortcuts-handle-callbacks.adb`) are the same kind of body: spec `SPARK_Mode` On with `Global => (In_Out => User_Code.World)`, body Off. An exception the provider propagates is caught and reported as `Raised` with its name and message. The callers report it as a value or as an outcome, never by propagation: the `Run` path as the `callback-error` internal error with exit code 3 (`llr_20_shell.54` to `llr_20_shell.57`, `llr_20_shell.60`), the public `Serialize_To_JSON` (`llr_21_command_ir_json_dump.26`), `Bind_Shortcuts` (`llr_20_shell.58`) and `Register_Shortcut_Provider` (`llr_20_shell.59`) as `Callback_Outcome.Outcome` (`Aclida.CLI.Callback_Outcome`). The provider receives neither the context nor the diagnostics, so the binding applies nothing from a raising call.

For the layer 7 bodies, the not-claimed list also includes: that the provider's effects on `World` before it raised are undone (they are not); and that a provider that does not terminate ends the run.

The serializer's direct calls of `Name` and `List` are gone: the serializer reads every provider through `Try_Name` and `Try_List` (`Value_Name_Of`, `Shortcut_Name_Of`, `Shortcut_List_Of`), so the serializer is inside this boundary. The former exception for the serializer is removed (human decision 2026-11-06, errors as values).

**Extension to the validator dispatch units (layer 8, 2026-11-13, T3-6c).** The `Apply_Validators` (`Check_Values`) and `Validate` bodies of the six constrained families (`Aclida.CLI.Types.Constrained.Strings`, `.Enumerations`, `.Integers`, `.Floats`, `.Fixed_Point`, `.Modular`; `libs/cli/src/aclida-cli-types-constrained-*.adb`) call the user validators, the instance validators and the type-level validator. The shape is the same as for the layer 6 and 7 bodies: the calls are in `Off` bodies, the typed families override `Check_Validators` (a procedure, `Global => (In_Out => User_Code.World)`, body `Off`), which returns the outcome. The dispatch catches the exception (`when Error : others`). The public `Validate` (`libs/cli/src/aclida-cli-arguments.adb`, SPARK On, a function with `Side_Effects`) is the only writer of the recorded outcome, through the private `Record_Validator_Outcome`; the result is a failure carrying the exception message, so that a value is never read as valid. The run reports the `callback-error` diagnostic with exit code 3 (`llr_9_val.33`, ADR-0042 § 3). The callers do not propagate the exception.

For the validator dispatch units, the not-claimed list also includes: that the validator's effects on `World` before it raised are undone (they are not); that a validator that does not terminate ends the run; and that the validator's result for a value that it accepts is correct.

**Extension to the User_Code package body (2026-12-01, human decision A1, GNATprove 16).** The package `Aclida.CLI.User_Code` (`libs/cli/src/aclida-cli-user_code.ads`, spec `SPARK_Mode` On, `Abstract_State => (World with External)`, `Initializes => null`, `Elaborate_Body`) has an empty body, `libs/cli/src/aclida-cli-user_code.adb`, with `SPARK_Mode => Off`. GNATprove 16 reported `"User_Code.World" is not written in "User_Code"` for the former bodyless package (GNATprove 15 did not). The validated remedy is the combination `Initializes => null` with `Elaborate_Body` and this empty `SPARK_Mode => Off` body: GNATprove 16 is clean on it (flow), and a negative control still detects a missing `Global`. `Initializes => null` alone, on the bodyless package, also produced the finding, so the body is part of the remedy. The body declares and runs nothing, so nothing is outside the proof beyond the empty unit itself. The trust premise is the one stated for `Evaluate`, and elaboration of the package initializes nothing. Not claimed: that any callback writes `World` in a way that the `Initializes => null` contract would hide; the callers' `Global => (In_Out => User_Code.World)` contracts are unchanged.

### B-VAL-1: validator store (one per constrained generic)

* **Unit**: the `Validator_Store` package and the `Validator_List` type of each constrained family (`libs/cli/src/aclida-cli-types-constrained-{strings,enumerations,integers,floats,fixed_point,modular}.ads`, private part), with the `Off` operations `Empty_Validators`, `Count_Of_Validators` and `Append_Validator` declared in the specification and their bodies in the body. The `Off` body of `Check_Values` (in the body) is the only reader of the store's elements.
* **Status**: in force since 2026-11-13 (T3-6c, layer 8).
* **Why Off**: the store holds a formal vector of access-to-function values (`Validator_Function`). The formal containers need equality on their elements, and equality on an access type is not in SPARK (`Element is not allowed in SPARK (due to equality on access types)`). The store is therefore an `Off` package with the only instance of the vector; the family sees `Validator_List`, a type derived from the store's vector, through `SPARK_Mode` On declarations.
* **Contract shape**: `type Validator_List is new Validator_Store.Vectors.Vector;` in the On private part, default `Empty_Validators`; `function Empty_Validators return Validator_List`, `function Count_Of_Validators (List : Validator_List) return Natural` and `procedure Append_Validator (List : in out Validator_List; Validator : Validator_Function)`, declared in the SPARK On specification; their bodies, and the bodies of the family (the package body is `SPARK_Mode => Off` for Strings, Enumerations and the four numeric families, so the `Check_Values` dispatch and `Check_Validators` are Off too), are the Off boundary. The public `Add_Validator` and `Set_Type_Validator` are unchanged. The family specifications stay SPARK On.
* **Not claimed**: the predefined equality of `Validator_List` and of its elements (not used by the family); the operations of the `Validator_Store` vector (they are trusted, not analysed); that `Append_Validator` copies correctly (the list is copied, changed and copied back); that the store is reached only through the operations above; the termination of the vector operations.
* **Evidence**: the `Validator_List` default is a controlled-returning function call, and the formal vector is controlled (`Ada.Finalization.Controlled`). The copy-and-finalize regression test is `Test_Copy_Of_Validated_Argument_Finalizes_Cleanly` (`libs/cli/tests/src/aclida_types_constrained_strings_tests.adb`), which copies a validated argument to the heap, validates the copy and frees it. The other families have no copy test yet (planned).
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md) (layer 8).

### B-VAL-2: built-in validators in the SPARK On specification of Validation

* **Unit**: eleven function declarations of `Aclida.CLI.Validation` (`libs/cli/src/aclida-cli-validation.ads`), declared `with SPARK_Mode => Off` in the SPARK On specification: `Validate_All`, `Validate_First_Failure`, `Not_Empty`, `Not_Blank`, `Max_Length`, `Min_Length`, `Alphanumeric_Only`, `Letters_Only`, `Digits_Only`, `Matches_Pattern` and `Apply`. Their bodies are in `libs/cli/src/aclida-cli-validation.adb`, which has no `SPARK_Mode` of its own, so it is Off: nothing in that body is proved, before or after this entry.
* **Status**: in force since 2026-11-17 (T3-11, human decision Q-S1 = D, design note `workflow/t3-11/spark-blocker.md`).
* **Why Off**: the validators build their messages through `Aclida.CLI.I18n.Call_Sites` (`Tr`, `Tr_Template`).
  Under the `Fallback` policy, `Contain` writes the translator guard (`Aclida.CLI.Translator_Failure`, B-CB-3).
  A function declared in a SPARK On specification may not have an output global, so GNATprove rejected the eleven declarations (`E0005`) and skipped the unit.
  The `Off` declaration is the honest form: it claims nothing and hides nothing.
  The alternatives (translate at render, a result flag, `Side_Effects`, an abstract state) are compared in `workflow/t3-11/spark-blocker.md`.
* **Rule (Q-S3)**: a function declared in a SPARK On specification must not reach `Call_Sites.Consult`. It is declared `SPARK_Mode => Off` and listed in this register. `tools/prove_diff.sh cli` is the gate that finds a violation.
* **Contract shape**: unchanged. The declarations carry no `Pre`, `Post` or `Global`.
* **Not claimed**:
  * that the eleven functions terminate, are correct, or are proved by any tool;
  * that the messages they return are bounded in length beyond the bounds the Off bodies enforce;
  * that they leave the translator guard alone: a translator failure during a call sets it, as described in B-CB-3;
  * the translated text of a validator result: that is decided by the call sites (`Localized_Message` and the render path), not by these declarations.
* **Evidence**: the unit tests of the validators (`libs/cli/tests/src/aclida_validation_tests.adb`) and the message tests of `aclida_i18n_tests.adb` (`--@covers llr_16_i18n.4`). `tools/prove.sh cli` and `tools/prove_diff.sh cli` on 2026-11-17: 131 findings, 0 errors, 131 unproved checks, the baseline's 131, no new finding (the eleven E0005 findings are gone).
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md) (amendment of 2026-11-17).

### B-CB-2: E-pull driver

* **Unit**: the Off driver of the E-pull machine. The run loop is `Aclida.CLI.Execution.Execute_Command`: it calls `Execution_Machine.Next`, performs the action the machine returned (the predicates one at a time through `Pre.Predicates.Evaluate_Predicate`, the hooks through `Hks.Execute_Hooks_At_Point`, each stage through `Proceed`), and reports to the machine (`Report_Predicate`, `Report_Hooks`, `Stage_Done`) until it stops. The chain frames are driven by `Aclida.CLI.Middleware_Chain.Callbacks` (`Proceed`, `Run_Middleware`, `Run_Handler`, `Settle`), which calls `Chain_Next` and `Frame_Returned`. The machine is `Aclida.CLI.Execution_Machine` (SPARK On, proved, B-CB-2 is not part of its proof).
* **Status**: in force (E-pull, steps 3 and 4 merged; commit `4ede99e5` on `track3/epull-step3-wiring`). Predicates go through the machine one at a time (E-pull step 6, 2026-11-08): the machine asks for the predicate at each index, and the driver evaluates that predicate alone and reports its outcome.
* **Body of `Execute_Command`**: `SPARK_Mode => Off`, as part of this driver. It is the driver loop (B-CB-2): it performs the
  dispatches (`Proceed`, `Evaluate_Predicate`, `Execute_Hooks_At_Point`) and reports to the machine, so its body calls Off code and
  cannot be a SPARK body. Its specification stays `SPARK_Mode` On with the `Pre` of the spec. The machine (`Execution_Machine`)
  and the contracts it returns are proved, and the other units the body calls are analysed on their own. The driver's obligations
  are the ones listed above; none of them is discharged by the proof of the body, because the body is not proved.
* **Why Off**: the driver calls the callback dispatches (B-CB-1) and runs the user code they reach. It is the only caller of user code for the prerequisite, hook and handler sequence.
* **Contract shape**: the driver has no contract of its own. The machine declares `Next`, `Report_Predicate`, `Report_Hooks`, `Chain_Next`, `Frame_Returned` and `Stage_Done`. The sequencing property (the handler is requested only after every predicate reports success) is a `Post` of `Next`.
* **Trust premise** (trusted, not proved):
  * the driver performs the action the machine returned, and the case on `Act.Kind` covers every action (the chain actions at the top of the run are a driver fault);
  * the driver reports the real outcome: the predicate outcome is taken from the `Evaluate_Predicate` call of the action (its failing index and whether it raised), the hook outcome from `Execute_Hooks_At_Point`, and a raise from the handler or middleware exception; no value is chosen by the driver;
  * the driver writes to the context only what the machine models (phase, error, exit code, freeze), and the context agrees with the machine after every step: `Settle` checks it (`Observe (Context) = Run.Current.Status`) in every build, and a mismatch raises `Driver_Fault`;
  * a continuation is used only while its frame is running: `Proceed` checks `Is_Live` before it calls the machine and raises a driver fault otherwise.
* **Not claimed**:
  * that the machine's sequencing is the one the callbacks would have produced if the user code had run in another order (it is the order of `Next`, which is proved);
  * that the message text of a raise, a rejection or a predicate failure is the one the user code produced beyond what the driver copies from the exception, the predicate or the hook (the machine keeps no text);* **Evidence**: the standard, `uxstring` and `wide_wide_string` suites (2479 tests each, before ADR-0045 removed the backends) run through the driver, the pinned tests unchanged. The obligations are mapped to code and tests in `workflow/epull/plan.md` (section "Driver obligations"). The mirror check is explicit, in every build. Liveness has no test: a continuation cannot be kept by user code (the chain is limited), so the check is by construction, and the machine's stale-token trace (`Stale_Token_Is_Rejected`) covers the decision.
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).

### B-CB-3: host translation callback

* **Unit**: the translation callback, the access value `Aclida.CLI.I18n.Translation_Func` installed by `Aclida.CLI.I18n.Activate`,
  called through `Aclida.CLI.I18n.Translate` from the helpers of `Aclida.CLI.I18n.Call_Sites`
  (`libs/cli/src/aclida-cli-i18n-call_sites.adb`, the function `Consult` and its callers `Tr`, `Tr_Template`, `Tr_Plural`).
  `Consult` and `Contain` are the containment.
  The run-scoped state (the guard, the policy, the observer, and the registry of the sensitive values that `Consult` redacts before it calls the translator, llr_16_i18n.11)
  is `Aclida.CLI.Translator_Failure` (`libs/cli/src/aclida-cli-translator_failure.ads`).
* **Status**: in force since 2026-11-17 (T3-11, lots 2 and 3; ADR-0042 amendment of 2026-11-17, human decisions H.Q1 to H.Q7). The run part (the policy set at the start of a run, the numbered record, and the rollback sites) follows in lots 4 and 5.
* **Why Off**: the callback is user code, reached through an access value. `Call_Sites` and `Aclida.CLI.I18n.Translate` are `SPARK_Mode => Off`; the call cannot be analysed. The SPARK On function declarations that reach `Consult` are declared Off under B-VAL-2, because `Contain` writes the guard and a SPARK function may not have an output global.
* **Contract shape**: under the `Fallback` policy, a helper whose translator raised returns its own default and sets the run's guard; under `Propagate` it re-raises the original occurrence unchanged. While the guard is set, no translator call is made. `Contain` is total: it raises nothing. It sets the guard first, bounds the raw message to 200 characters before any conversion, and converts only when an observer is installed. An observer that raises is ignored (the guard stays set, the helper returns its default). `Contain` calls no translator.
* **Not claimed**:
  * that the translator terminates, is correct, or has no effects beyond its returned text, or that its returned text is bounded in length;
  * that the observer records anything useful: the observer is framework code installed by the run (lot 4); until then no run installs one and the record is not in force;
  * that the containment holds in the lots not yet written: until lot 4 no run installs `Fallback`, so the run behaves as before.
* **Evidence**: `Aclida_I18n_Failure_Tests` (`libs/cli/tests/src/aclida_i18n_failure_tests.adb`, `--@covers llr_16_i18n.8` to `.10`): the default of each helper under Fallback, the single call after the first failure, the observer called once with a bounded message, the re-raise under Propagate, and the guard kept by `Activate`, an empty exception message, the 200-character bound, an observer that raises (ignored, guard set first), and no observer installed. The framework-only check (`tests/scripts/check_framework_only.sh`) covers the existing `Recording` probes.
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md) (amendment of 2026-11-17).

### B-I18N-1: parser diagnostic text at render time

* **Unit**: `Aclida.CLI.I18n.Parse_Messages` (spec `libs/cli/src/aclida-cli-i18n-parse_messages.ads`, `SPARK_Mode => Off`; body `libs/cli/src/aclida-cli-i18n-parse_messages.adb`). Its only subprogram is `Localized_Message`, which turns a `Parse_Diagnostic` into the text the user sees. It is called from the two parse-error branches of `Aclida.CLI.Commands.Root_Command` (the unexpected-value and the generic parse-error branch).
* **Status**: in force since 2026-11-13 (T3-6a, human decision: parser diagnostics are translated at render time, not in the parser; commit `2690b871` on `track3/t3-6a-parse-i18n`).
* **Why Off**: it calls `Aclida.CLI.I18n.Call_Sites.Tr_Template`, which consults the translation seam. The translator behind the seam is user code (the host's callback, installed through `Aclida.CLI.I18n.Activate`) and cannot be analysed. `Call_Sites` is itself `SPARK_Mode => Off`; that status predates T3-6a, since the unit comes from the message-localization work (commit `c3885929`, ADR-0027). The unit also holds the msgid literals that the `.pot` extractor reads: the extractor skips the `Call_Sites` body, so the literals sit here.
* **Contract shape**: as written in the spec: `function Localized_Message (D : Aclida.CLI.Parsing.Parse_Diagnostic) return Aclida.UTF_8.UTF_8_String;`, with no `Pre`, no `Post` and no `Global`. The spec comment says the result is rendered verbatim (FUNC-I18N-004). The template is chosen from `D.Kind`, `D.Token` and `D.Is_Long` (`Parsing.Dashed`), and `D.Message` is the default text.
* **Not claimed**:
  * that the translator terminates, is correct, or has no effects beyond its returned text. The framework reads the returned `Aclida.UTF_8.UTF_8_String` and nothing else from the translator;
  * that the translated text is bounded in length. The bound of `llr_8_parse.55` applies to the quoted token that is passed in, not to the text the translator returns;
  * that the translated text names the same option as `D`: the parameters are passed AS-IS (FUNC-I18N-004), and what the host does with them is not checked;
  * that the parse-error path survives a translator exception. There is no handler in this unit. Under the `Propagate` policy the exception leaves `Localized_Message` and reaches the caller; today every run still uses `Propagate`, so in a run the exception currently propagates. `Fallback` is the target run policy (pending T3-11 lot 4): under it the exception will be contained at the call site by B-CB-3, and the default text `D.Message` rendered instead;
  * that the default text `D.Message` is the proof's concern: it is built and bounded in the SPARK parser (`llr_8_parse.55`), and this unit only reads it.
* **Carrier**: this unit stores no access value and holds no `Handle`. It reaches the translator, a B-CB-3 carrier, only through the seam island (`Call_Sites`, then `Aclida.CLI.I18n.Translate`); the containment of a translator exception is B-CB-3's, not this unit's.
* **Evidence**:
  * `Test_Localized_Missing_Value_Token_Cut` (`libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb`, `--@covers llr_8_parse.55`): the missing-value text through `Localized_Message` with no callback installed (identity), equal to the bounded default text.
  * `Test_Parser_Missing_Value_Callback_Params` (`libs/cli/tests/src/aclida_i18n_tests.adb`, `--@covers llr_16_i18n.4`): with a recording callback installed, `Localized_Message` consults the seam once, with msgid `the option '{0}' has no value`, msgctxt `error` and the parameter `--out`, and the rendered text is the callback's.
  * `.pot` check: `tools/i18n_extract/scripts/regen_pot.sh --check` returns 0 on 2026-11-13 (the three option msgids are still extracted, now from this unit).
  * end to end: `tools/run_e2e.sh` returns 0 on 2026-11-13 (33 scenarios ok).
  * planned: a callback test for the unexpected-value and the unknown-option msgids through `Localized_Message`. Not written: those two msgids are covered by the default-text tests and the end-to-end goldens only.
* **Owner ADR**: [ADR-0003](../adr/0003-spark-gold-target.md) for the Off boundary and its hygiene rule. The translation seam itself is [ADR-0027](../adr/0027-i18n-framework-agnostic-translation-seam.md), which decided the Off island that `Call_Sites` and this unit sit in.

### B-OCC-1: context mirror of the command-line occurrences

* **Unit**: `Mirror` (the local procedure of `Sync_AST_To_Handles`) in `Aclida.CLI.Commands.Root_Command`, `libs/cli/src/aclida-cli-commands-root_command.adb`. `Aclida.CLI.Commands.Root_Command` is outside SPARK (no `SPARK_Mode => On` in its spec or body); the call that matters for this boundary is the one that records an occurrence: `Aclida.CLI.Context.Record_Occurrence` (`libs/cli/src/aclida-cli-context.ads`, SPARK On), whose contract is `Opt.Consistent_Occurrence` (`libs/cli/src/aclida-cli-command-options.ads`, SPARK On). The body makes other non-SPARK to SPARK calls into the context (for example `Remove_Option_Entries` for a Last_Wins replacement, and the accessors and setters of the execution context), but none of them has a `Pre` that this boundary leaves unproved: `Remove_Option_Entries` has only a `Post`, and its arguments are the name and origin of an entry already recorded.
* **Status**: in force since ADR-0043 L4 (T3-8). ADR-0043 D16e adds a second caller: a bare occurrence of an option with no implicit value is recorded from `Bind_Implicit_Values`, through `Mirror`, with `Occurrence_State => Bare`, `Has_Value => False`, `Value => ""` and `Is_Continuation => False`. It satisfies the `Consistent_Occurrence` clause `Has_Value or else State = Bare`, and the run-time check of `Pre` covers it like the other callers. The call replaces the former `Add_Option`, which took any `Extended_Option`, so the SPARK entry point now takes only the state and token facts the binder owns.
* **Why Off**: the binder reads the parse tree, the handles and the declaration registry, which are not SPARK. `Mirror` decides the state and the continuation flag of each entry from those values, and passes them to the SPARK constructor.
* **Contract shape**: as written in the specs. `Record_Occurrence` has `Pre => (Length (Long) > 0 or else Short /= No_Short) and then Consistent_Occurrence (Is_Flag_Node, Occurrence_State, Has_Value, Value, Is_Continuation)` and `Post => Added = (Option_Count (Ctx'Old) < Max_Options) and then Option_Count (Ctx) = Option_Count (Ctx'Old) + (if Added then 1 else 0)`. `Mirror` sets `Context_Overflow` to the spelling of the occurrence when `Added` is False, and the binder stops at it (llr_8_parse.53). The name clause `Length (Long) > 0 or else Short /= No_Short` is not in the study's `Consistent_Occurrence`: it is the precondition of `Make_Option` and `Make_Flag`, which the constructor calls, and it is added to the `Pre` of `Record_Occurrence` and `Make_Occurrence` (accepted 2026-11-15). Because `Mirror` is outside SPARK, this clause is run-time checked at the same call site as the rest of the `Pre`.
* **Not claimed**:
  * that the `Pre` is proved at the call in `Mirror`: it is checked at run time, under `-gnata` (debug and test builds, `aclida_cli.gpr`). A release build without `-gnata` does not check it. A wrong state or continuation flag at a call site is a defect that the test suite finds (the five-backend suite before ADR-0045), not one the proof rules out;
  * that the binder assigns the right state to each occurrence: the state comes from `Opt.Classify_Occurrence` on the parse node, and the matrix of `Value_State` and `Value_Source` rows (L3, tests `aclida_value_state_tests`) is the evidence;
  * that the parse tree and the declaration registry agree on the names passed (`Short`, `Long`, `Origin_Id`): they are read from the handle, and the handle is the one the binder took from the registry.
* **Evidence**: the bare zero-implicit rows (`aclida_value_state_tests` rows 6, 7, 8b, 8c, 11d, 12b, 12c, 16); the Last_Wins, Repeatable, continuation, delimiter and Empty/Given tests of `libs/cli/tests` (the migrated `Record_Occurrence` callers in `aclida_conflict_resolution_tests`, `aclida_execution_context_narrow_tests`, `aclida_execution_tests`, `aclida_integration_tests`); the five-backend suite before ADR-0045 (`libs/cli/tests/scripts/run-all-backends.sh`, no longer present); the proof of the constructor and of the lookups (`tools/prove.sh cli`, `aclida-cli-command-options` and `aclida-cli-context`).
* **Owner ADR**: [ADR-0043](../adr/0043-option-occurrence-state-and-registry-queries.md) (decisions D2, D13, D14).

### B-ARITY-1: the wrapper of Split_By_Char (and the Off bodies of Arity that decode UTF-8 directly)

* **Unit**: the body of `Split_By_Char` in `Aclida.CLI.Arity`, `libs/cli/src/aclida-cli-arity.adb:531-536`, declared `with SPARK_Mode => Off`. Its specification (`libs/cli/src/aclida-cli-arity.ads:373`) is `SPARK_Mode` On and has no contract. The body is one statement, `return Split_Octets (Input, Encode_Delimiter (Delimiter));`. The two callees are `SPARK_Mode` On: `Split_Octets` (declared in the private part of the specification, `aclida-cli-arity.ads:564`, no `Pre` or `Post`; body `aclida-cli-arity.adb:457-509`, a loop over the sequences of `Text` with `pragma Loop_Variant (Increases => Pos)` at line 489) and `Encode_Delimiter` (body only, `aclida-cli-arity.adb:521-529`, straight-line, no loop). The same entry covers the other Off bodies of `Arity` that decode octets with `Aclida.UTF_8` directly and have no conversion: `Field_Count_Up_To` (specification `aclida-cli-arity.ads:506-508`, SPARK On, with `Post => Field_Count_Up_To'Result <= Limit`; body `aclida-cli-arity.adb:581-583`, `SPARK_Mode => Off`), its helper `Is_Delimiter_At` (body-only, `aclida-cli-arity.adb:559-560`, Off) and `Split_Delimited` (declared in `Value_Operations`, `aclida-cli-arity.ads:463-466`, `SPARK_Mode => Off` with `Pre => Split_Delimited_Fits (Raw'Length)`; body `aclida-cli-arity.adb:642-645`).
* **Status**: in force. The boundary was created by KI-046 L3 and L5 and restructured in review round 3 (2026-11-19). The UTF-8 migration (ADR-0045, commit `f344858a`, 2026-12-28) changed what the wrapper calls and left it Off. The history of the earlier design is at the end of this entry.
* **Why Off**: the wrapper is declared Off, and the body of `Arity` is otherwise `SPARK_Mode` On (`aclida-cli-arity.adb:17-19`). The split is in the SPARK On body of `Split_Octets`, and the proof baseline (`tools/proof_baseline/cli.txt`) records no unproved check for the SPARK On core (see Proof evidence); the Off wrapper is the one place where its termination is not checked by a tool (see the trust premise). `Field_Count_Up_To`, `Is_Delimiter_At` and `Split_Delimited` walk the value with `Aclida.UTF_8.Sequence_Width_At` (`aclida-cli-arity.adb:566`, `:595`, `:680`) and are Off bodies of their own.
* **Contract shape**: `Split_By_Char` has no contract; its result is a `Value_List`, bounded by `Max_Values` through `Add_Field` (`aclida-cli-arity.adb:464-478`), which sets `Truncated` past the bound (llr_8_parse.54). `Split_Octets` has no contract either; its `Add_Field` has a `Pre` on the boundaries of the cut (`Boundary_Cuts.Is_Boundary`, `aclida-cli-arity.adb:466-470`). `Field_Count_Up_To` has `Post => Field_Count_Up_To'Result <= Limit`, and its body keeps the count at or below `Limit` by an exit test before each increment (`aclida-cli-arity.adb:593`). `Split_Delimited` has the `Pre` above.
* **Trust premise (termination assumption)**: GNATprove does not check the termination of an Off callee, and a SPARK caller's implicit `Always_Terminates` is proved without it (experiment of 2026-11-19, kept under History). `Split_By_Delimiter` (`aclida-cli-arity.adb:538-549`, SPARK On, specification `aclida-cli-arity.ads:367`) calls the Off `Split_By_Char`, so its termination rests on this assumption: the wrapper terminates because its one statement calls `Encode_Delimiter` (no loop, at most two octets) and `Split_Octets` (a loop whose `Pos` strictly increases by a positive `Sequence_Width_At`, and which stops at `Text'Length`). The assumption is accepted and documented (human decision 2026-11-19, no explicit `Always_Terminates` added to the wrapper); the migration to UTF-8 did not reopen it. The same holds for `Field_Count_Up_To` and `Split_Delimited`: their termination is by their loops over `Raw`, not proved.
* **Not claimed**:
  * that the wrapper `Split_By_Char` terminates as a proved fact (see the trust premise), nor `Field_Count_Up_To` or `Split_Delimited`;
  * that the Off bodies are free of run-time errors as a proved fact. The checks of the split are in the On body of `Split_Octets` and in `Encode_Delimiter`, which the proof run covers; `Field_Count_Up_To`, `Is_Delimiter_At` and `Split_Delimited` are not analysed;
  * that the byte or code-point contract of `Field_Count_Up_To` holds beyond the code points of the value, and that its result equals the count `Split_Delimited` keeps (checked by tests, not proved);
  * the input that is not well-formed: `Input`, `Raw` and `Delimiters` are `Aclida.UTF_8.UTF_8_String`, whose `Dynamic_Predicate` (`libs/common/src/aclida-utf_8.ads:114`) excludes it. The predicate is not a guarantee for a caller outside SPARK in a build without `-gnata`; the command line is made well-formed at ingress (`Aclida.UTF_8.Substitution.To_Well_Formed`, `libs/cli/src/aclida-cli-commands-root_command.adb:9831`).
* **Proof evidence (current)**: `tools/proof_baseline/cli.txt` records no finding for `aclida-cli-arity.adb` or `aclida-cli-arity.ads` (no line of the file names `arity`). That is the evidence that `Split_Octets`, `Encode_Delimiter` and `Split_By_Delimiter` leave no unproved check in the baseline run (`gmake prove-diff CRATE=cli`). It says nothing about the Off bodies. No proof was run for this documentation edit.
* **Evidence**: `aclida_arity_tests` (`libs/cli/tests/src/aclida_arity_tests.adb`: `Split_By_Delimiter` on empty input, empty segments, `Max_Values - 1`, `Max_Values` and `Max_Values + 1` fields with the truncation flag, and the 257 two-octet values with the truncation flag); the goldens of the split, parse and diagnostic outputs (`Test_Split_Parse_Golden` in `aclida_conversion_golden_tests.adb`, comparing `libs/cli/tests/golden/split_parse.golden`; the diagnostic golden is `diagnostics.golden`); the limit and continuation tests of `Split_Delimited` and `Field_Count_Up_To` (`aclida_delimited_boundary_tests.adb`); `gmake prove-diff CRATE=cli` for the On parts.
* **Owner ADR**: [ADR-0031](../adr/0031-option-arity-surface.md) (option arity surface). The boundary and its first design are in `workflow/ki-046/study.md` (section 7.1, Q5); the UTF-8 type is [ADR-0045](../adr/0045-utf8-string-type.md).

**History (before ADR-0045, KI-046, 2026-11-19).** This is the state the entry recorded before the backend matrix and the conversion seam were removed. None of the identifiers below (`Split_Code_Points`, `Conversion_Boundary`, `String_Types`, `From_Wide_Wide_String`, the five back ends, `run-all-backends.sh`) remains in `libs/*/src`.

* **Unit then**: `Split_By_Char`, a one-statement body that called the conversion seam `Aclida.CLI.Conversion_Boundary.To_Wide` (`SPARK_Mode => Off`, anystrings conversion outside proof) once, then the SPARK core `Split_Code_Points` (private, SPARK On). `Field_Count_Up_To` and `Split_Delimited` converted the same way.
* **Contract then**: `Split_Code_Points` had no contract; its `Value_List` result was bounded by `Max_Values` through `Add_Field`, and its termination was proved (unit run: `aclida-cli-arity.ads:463`, implicit `Always_Terminates`).
* **Not claimed then**: that the conversion was proved (the bodies relied on the conversion returning the code points of the value, checked by the anystrings vector gates, study L1, and by the goldens of `aclida_conversion_golden_tests`); that the proved core was independent of Off code (`Split_Code_Points` called `String_Types.From_Wide_Wide_String`, a rename of the anystrings function with no SPARK contract, and the `Append` procedures of `Value_List`; GNATprove accepted these calls with 0 errors); the ill-formed input behaviour of `Split_By_Delimiter` on the standard back end (one U+FFFD per ill-formed subpart, decision 3a).
* **Proof evidence then** (`tools/prove.sh --unit libs/cli/src/aclida-cli-arity.adb -- --report=all`, for the first run only the old body from `5faa4dc1` was swapped in, then the committed body was restored):
  * after round 3: the core `Split_Code_Points` proved the equivalents of all the old checks (the `Result` initialization 401:07; the two `Append` preconditions 410:13, 420:10; the loop invariants 425:33, 426:33; the index and range checks of `Wide` 429:50, 435:26, 442:44, 443:23; the overflow check 429:73; the termination, `ads:463`). The unit run reported `0 finding(s): 0 error(s), 0 unproved check(s)`. `Split_By_Delimiter` kept its `Result` initialization and `Append` precondition (lines 463 and 468 in that run) and its termination (`ads:353`) on the assumption above;
  * the old checks, for comparison (`5faa4dc1`, lines 398 to 445): 10 checks proved in `Split_By_Char`, among them the implicit `Always_Terminates` (`ads:351`);
  * the round-2 state (the whole split in an Off body) lost them: `gnatprove.out` reported `Aclida.CLI.Arity.Split_By_Char at aclida-cli-arity.ads:351 skipped; body is SPARK_Mode => Off`. Round 3 moved the split into the core;
  * the experiment (round 3, a three-file project in `/tmp`, not in the repository): `Callee` is a SPARK On specification whose SPARK Off body loops forever, and `Caller` is SPARK On with `G` calling `Callee.F`. GNATprove reports `implicit aspect Always_Terminates on "G" has been proved`. So a SPARK caller's proved termination does not check an Off callee;
  * decision (human, 2026-11-19): the assumption is accepted and documented; no explicit `Always_Terminates` is added to the wrapper. No proof baseline entry changed (`prove-diff CRATE=cli`, NEW 0).
* **Evidence then**: the golden outputs on the five back ends, and the seam gates G-count, G-work, G-split and G-diag (retired with the conversion probe; their results are in `workflow/ki-046/study.md`), and the G-grep of study section 10.2.

### B-SLICE-1: code-point slice of an argv token (Loc_Text and Token_Text)

* **Unit**: `Aclida.CLI.Code_Point_Slice.Slice` in the private unit `libs/cli/src/aclida-cli-code_point_slice.ads` (`private package`, `SPARK_Mode => Off`); its body is `aclida-cli-code_point_slice.adb`. The root command's `Loc_Text` and `Token_Text` (`aclida-cli-commands-root_command.adb`) call it.
* **Status**: in force from KI-046 L6 and review round 3, 2026-11-19.
* **Why Off**: the package and its body are declared `SPARK_Mode => Off` (`aclida-cli-code_point_slice.ads:26-27`, `aclida-cli-code_point_slice.adb:8-9`). The body walks the argv token octet by octet with `Aclida.UTF_8.Sequence_Width_At` (`SPARK_Mode` On, `libs/common/src/aclida-utf_8.ads:41`), in one loop with no loop invariant or variant, so nothing in it is analysed. History (before ADR-0045, KI-046): the body converted the token through `Aclida.CLI.Conversion_Boundary.To_Wide` and built the result with `String_Types.From_Wide_Wide_String`; neither exists any more.
* **Contract shape**: none. The result is the code points `First .. Last` of the token, clamped to its end; the whole token when `First` is 0 or past its end; the empty string when `Last` is below `First`.
* **Not claimed**: that the code-point index is the one the lexer gives (the lexer's ranges are code points, checked by the lexer tests and the root-run golden); that the private unit is reached by applications (it is private). The test seam `Aclida.CLI.Code_Point_Slice_Test_Seam` (`libs/cli/tests/src`, not shipped) gives UNIT TESTS direct access to `Slice`. The production callers are in `Aclida.CLI.Commands.Root_Command`, which calls `Slice` for `Loc_Text` and `Token_Text` (`aclida-cli-commands-root_command.adb:4810`, `:8914`) and for the delimiter (`:7225`).
* **Evidence**: the unit tests `aclida_code_point_slice_tests` (multibyte text before and inside the range, the clamp, the out-of-range cases, the high-index bounds and the UTF-8 octets round trip); the root-run golden `root_run.golden` (`Loc_Text` through an arity error and `Token_Text` through a deprecation warning, on `--größe`); the mutation checks of study section 11.5 (a byte-indexed slice fails three of the four slice tests and the golden; a lexer that counts bytes at the range end fails the existing lexer test `O3` and the golden).
* **Owner**: the study, section 3.8 (the code points are the only correct index) and section 11 (round 3, decision 2).

### B-BOOL-1: typed Boolean factories body (Boolean_Forms)

* **Unit**: the body of `Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms` (`libs/cli/src/aclida-cli-types-constrained-enumerations-boolean_forms.adb`, `SPARK_Mode` Off). Its specification, `libs/cli/src/aclida-cli-types-constrained-enumerations-boolean_forms.ads`, is `SPARK_Mode` On, with the `Pre` clauses of the three option factories (`Create_Option`; the argument factories have none). The body holds the tagged extensions `Boolean_Argument` and `Boolean_Option` of the parent's private `Enum_Argument` and `Enum_Option`, the spelling match, the per-surface lists and the six factory bodies.
* **Status**: in force from 2026-11-30 (human decision A5, lot 3, sub-lot 3-B), commit `11899547` for the body.
* **Why Off**: the factories allocate the tagged extensions, whose `Enable_*` toggles must live with each value; a plain instance of the parent cannot carry them. The parent's private types are visible only to the child body, so the extensions are declared there. The parent body is also Off (`enumerations.adb:26`), and the Booleans body is Off (`booleans.adb:13`).
* **Contract shape**: the declared `Pre` of the three `Create_Option` factories in the specification (declaration-time misuse, `Assertion_Error`); the three `Create_Argument` factories declare no `Pre`. The overriding operations `Add_Value_From_String`, `Get_Allowed_Values_Description`, `Get_Allowed_Values_Detailed`, `Get_Completion_Values`, `Get_Accepted_Values` and `Get_Type_Info` have no contract beyond the parent's. No `Post` on the spelling match.
* **Not claimed**: that the body is analysed by GNATprove; that the spelling match is correct for every spelling (the tests check the accepted and rejected sets, not all strings); that the registered aliases are the same for every declaration of the instantiation beyond the shared-alias test; that the `Enable_*` toggles of one declaration never affect another (checked by the tests, not proved).
* **Evidence**: the AUnit tests of the typed Boolean factories (`libs/cli/tests/src/aclida_typed_booleans_tests.adb`, llr_40_typed_booleans.1 to .9) on the standard back end (before ADR-0045), all passing after the test fixes of commit `0786a4e2`; the standard suite 2961 run, 0 failed; `prove-unit` on the specification, 0 findings. The runs on the uxstring and wide back ends that were planned before ADR-0045 are moot: those back ends no longer exist. Still planned: the Track 3 proof of the body together with the enumerations body (see the owner entry).
* **Owner ADR**: none; decided by human decision A3 (child generic realisation, 2026-11-30) and A5 (body Off, 2026-11-30, lot 3). The Track 3 follow-up (`docs/plans/2026-10-31-track3-spark-prep.md`) proves it with the enumerations body.

### B-OS-1: empty body of the OS state facade (Aclida.OS_State)

* **Unit**: the package body `Aclida.OS_State`, `libs/common/src/aclida-os_state.adb`,
  `SPARK_Mode` Off (line 13). Its specification, `libs/common/src/aclida-os_state.ads`,
  is `SPARK_Mode` On and declares the abstract states of the OS facade.
* **Status**: in force from lot U3, human decision A16 (new public child `Aclida.OS_State`).
  Listed under decision A22 (2026-12-06). The lot's pre-review runs with
  `PRE_REVIEW_ALLOW="MASKING"`, limited to this site and B-OS-2.
* **Why Off**: the specification states `Elaborate_Body`, which requires a package body.
  The body declares and runs nothing; the abstract states have no SPARK refinement, so the
  body is `SPARK_Mode => Off`.
* **Contract shape**: none. The body adds no subprogram and no object.
* **Not claimed**: that the states are refined anywhere. Nothing is outside the proof beyond the empty unit itself.
* **Owner**: decision A16 and decision A22 in `workflow/utf8-u3/questions.md`.

### B-OS-2: POSIX body of the OS ingress (Aclida.OS_Ingress)

* **Unit**: the POSIX body of `Aclida.OS_Ingress`,
  `libs/common/src/posix/aclida-os_ingress.adb`, `SPARK_Mode` Off. The body is
  selected by the project file on every POSIX host. Its specification,
  `libs/common/src/aclida-os_ingress.ads`, is `SPARK_Mode` On with the `Pre` and `Post`
  of the `Argument_*`, `Read_Environment` and `Iterate_Environment` operations.
* **Status**: in force from lot U3, decision A22 (2026-12-06). The lot's pre-review runs
  with `PRE_REVIEW_ALLOW="MASKING"`, limited to this site and B-OS-1.
* **Why Off**: the body calls `Ada.Command_Line`, `Ada.Environment_Variables.Iterate` and the
  GNAT run-time function `__gnat_getenv` with `memcpy` (the call that `Ada.Environment_Variables.Value`
  itself makes), which are outside SPARK by nature. It is the OS binding of ADR-0045 section 4.1,
  a few lines per call.
* **Contract shape**: the contracts of the specification. They are trusted for this body,
  not proved against it. The snapshot of a variable is built by `Aclida.OS_Ingress_Value.Of_Octets`
  (proved), whose precondition (the value is at most `MAX_INPUT_LENGTH` octets) is a premise
  on the host: the OS bounds every value.
* **Not claimed**: that the run-time returns the argument and environment octets as the
  Ada reference manual describes them; that a concurrent `setenv` by another thread leaves a
  consistent read (outside the model, as for `Ada.Environment_Variables`); that a value with an
  embedded NUL is not truncated by the C library (a POSIX environment string ends at its NUL).
* **Evidence**: the AUnit tests of `Aclida.OS_Ingress_Tests` on the POSIX host (argument binding,
  absent, present-empty and non-UTF-8 values, immutable snapshot, `Iterate_Environment`);
  `prove common`, 0 unproved check in the `Aclida.OS_Ingress*` units.
* **Owner ADR**: ADR-0045 section 4.1 and decision A22 in `workflow/utf8-u3/questions.md`.

### B-OS-3: Windows body of the OS ingress (Aclida.OS_Ingress)

* **Unit**: the Windows body of `Aclida.OS_Ingress`, `libs/common/src/windows/aclida-os_ingress.adb`,
  `SPARK_Mode` Off, selected by the project file when `ALIRE_HOST_OS` is `windows`. Its specification is
  the one of B-OS-2. The body binds six Win32 functions: `GetCommandLineW`, `GetEnvironmentVariableW`,
  `SetLastError`, `GetLastError`, `GetEnvironmentStringsW` and `FreeEnvironmentStringsW`.
* **Status**: in force from lot U3w, sub-lot W3, decision O-U3w-9 (2026-12-13).
* **Why Off**: the six bindings are `pragma Import (Stdcall, ...)` of foreign functions, and the body reads
  and copies units from addresses that the OS hands over. Every decision of format is outside the body, in
  proved units: the grammar of the command line is `Aclida.OS_Ingress_Splitting`, the format of an environment
  entry (hidden entry, first separator, name and value slices) is `Aclida.OS_Ingress_Entries`, the conversions are
  `Aclida.UTF_8.WTF_8` and `Aclida.UTF_16_Walk`.
* **Contract shape**: the contracts of the specification, trusted for this body. The command line is copied up
  to its terminating NUL into a `Wide_String (1 .. N)`, so the preconditions of the splitter (`Line'First = 1`,
  no U+0000) hold by construction of the copy, with no guard. The value of a variable is read once into a
  buffer of 32 768 units; a null block of `GetEnvironmentStringsW` is a failed iteration (`Succeeded` False),
  distinct from an empty environment; the format of an entry is decided by `Aclida.OS_Ingress_Entries.Cut`
  (proved, compiled on every host): an entry that starts with `=` is not visited and the name of the other
  entries ends at their first `=`. The block is owned by a limited controlled object: `FreeEnvironmentStringsW`
  runs once, in its `Finalize`, on every path.
* **Premises**: (1) a command line, the name and the value of every entry of the environment block, and an
  environment value read by name, each hold at most 32 767 units (the Win32 limit, terminator excluded), which
  satisfies the precondition `Units'Length <= Natural'Last / 3` of `From_UTF_16` (applied to the name and to the
  value of each entry, and to the slice of each argument) and `MAX_INPUT_LENGTH` of the snapshot, with no guard; (2) `GetCommandLineW` returns a
  NUL-terminated buffer owned by the process, valid and unchanged for the whole run; (3) after
  `SetLastError (0)`, a result 0 with `GetLastError` 0 is a present-empty value and 203
  (`ERROR_ENVVAR_NOT_FOUND`) an absent one, any other error is an OS failure, handed to the caller as a
  failed `Aclida.Results` value that holds the native code (decision A-U3w-10; no exception);
  (4) `GetLastError` is read immediately after the `GetEnvironmentVariableW` call, with no call in between,
  so the code it returns is the one that call left: 0 means present and empty, 203 means absent, any other
  code is an OS error; (5) the ABI of the units: `Wide_Character` and the Win32 `WCHAR` are both 16-bit
  units of UTF-16LE with the same representation, so reading or copying the units of the OS buffers through
  `Unchecked_Conversion` or through an address overlay (`Unit_At`, `Copy_Of`, the buffer passed to
  `GetEnvironmentVariableW`) is faithful; the Windows GNAT target has `System.Storage_Unit` = 8, so a
  `Wide_Character` or a `WCHAR` occupies exactly 2 storage units: that is the address step of `Unit_At`
  (`2 * Offset` from the base address); (6) the environment block is a sequence of NUL-terminated `name=value` strings ended by an empty string, and the
  walk to that terminating double NUL is reachable: the block is valid, readable and unchanged until
  `FreeEnvironmentStringsW`, so the iteration ends.
* **Not claimed**: that these functions behave as documented (tested on Windows in CI, not proved); that the
  command line is the one given to `CreateProcess`. The text and the boundaries of an environment value and of an
  argument follow the UTF-16 walk (one U+FFFD per unpaired surrogate, three raw octets, one scalar): that part
  is proved, not trusted. The snapshot is built by `Of_UTF_16`, which keeps the code units, and its raw octets,
  its text and its boundaries are functions of the same vector (`Aclida.OS_Ingress_Wire`); the WTF-8 form of
  the units has exactly the raw length of their walk (`Aclida.UTF_16_Walk_Provenance`, over the exact-length
  contract of `Aclida.UTF_8_WTF8_Kernel`), so no boundary leaves the value. The arguments are read by the same
  walk and the same encoder on the slice of the argument.
* **Evidence**: compilation of the body on Linux with `ALIRE_HOST_OS=windows` and no link
  (`gprbuild -P aclida_common.gpr -c`), and `prove common` under the same scenario: 0 unproved check in the
  `Aclida.OS_Ingress*` units. Planned: the Windows tests of W4 and W5 (arguments against the harness,
  present-empty, absent, the hidden `=C:` entries, repeated iteration).
* **Owner ADR**: ADR-0045 sections 4.1 and 4.2 and decision O-U3w-9 in `workflow/utf8-u3w/questions.md`.
