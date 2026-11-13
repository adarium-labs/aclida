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
* **Provider dispatch (layer 6, T3-5, amended layer 7)**: `Aclida.CLI.Value_Providers.Handle.Callbacks` (`Try_Lookup`, `Try_Name`) and `Aclida.CLI.Shortcuts.Handle.Callbacks` (`Try_Lookup`, `Try_Name`, `Try_List`) are the same kind of body: spec `SPARK_Mode` On, body Off, `Global => (In_Out => User_Code.World)`. They are the only calls of provider user code in the library. Every call catches the provider's exception (layer 7 below). The callers are in `Aclida.CLI.Commands.Root_Command` (`Bind_Config_Providers`, `Bind_Shortcuts`, `Register_Shortcut_Provider`, `Handle_Shortcut_List`) and in the serializer `Aclida.CLI.Command.Serialization`.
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

**Extension to the middleware and handler dispatch units (layer 3, 2026-11-05).** The same boundary covers the body of `Proceed` in `Aclida.CLI.Middleware_Chain.Callbacks` (`libs/cli/src/aclida-cli-middleware_chain-callbacks.adb`), which calls each middleware and then the handler. Its spec is `SPARK_Mode` On with `Global => (In_Out => User_Code.World)` and a `Pre` of `Next.Run.Activation < Max_Chain`; its body is `SPARK_Mode` Off. The handler dispatch `Invoke` in `Aclida.CLI.Handler_Handle.Callbacks` (`libs/cli/src/aclida-cli-handler_handle-callbacks.adb`) has the same shape. The chain value and the handles are in `Aclida.CLI.Middleware_Chain` and `Aclida.CLI.Handler_Handle`; the value operations (`Begin_Stage`, `Add`) are SPARK On, and the chain holds the run's machine (`Run`). The trust premise is the one stated for `Evaluate`.

The middleware exception policy (ADR-0042 § 3, human decision 2026-11-05; `llr_1_cmd.22`) is applied in the body of `Proceed`: an exception raised by a middleware is caught in that middleware's own frame and reported as the `callback-error` outcome with exit code 3. The effects of the middleware on the exit code, the error state and the reported diagnostics are discarded, and the chain stops. When the middleware had called `Next` before it raised, the outcome of the chain below it is kept. An exception propagated by the handler is not caught by a middleware frame: it is recorded and re-raised unchanged, so it is not attributed to the middleware.

For the middleware and handler units, the not-claimed list also includes: that the middleware's effects on `World` other than the exit code, the error state and the reported diagnostics are undone when it raises (they are not); that the handler's effects are undone when a middleware above it raises after `Next` (they are kept, by the nesting rule); and that a middleware that does not terminate ends the run.

**Extension to the provider dispatch units (layer 7, 2026-11-06).** The `Try_Lookup`, `Try_Name` and `Try_List` bodies of `Aclida.CLI.Value_Providers.Handle.Callbacks` and of `Aclida.CLI.Shortcuts.Handle.Callbacks` (`libs/cli/src/aclida-cli-value_providers-handle-callbacks.adb`, `libs/cli/src/aclida-cli-shortcuts-handle-callbacks.adb`) are the same kind of body: spec `SPARK_Mode` On with `Global => (In_Out => User_Code.World)`, body Off. An exception the provider propagates is caught and reported as `Raised` with its name and message. The callers report it as a value or as an outcome, never by propagation: the `Run` path as the `callback-error` internal error with exit code 3 (`llr_20_shell.54` to `llr_20_shell.57`, `llr_20_shell.60`), the public `Serialize_To_JSON` (`llr_21_command_ir_json_dump.26`), `Bind_Shortcuts` (`llr_20_shell.58`) and `Register_Shortcut_Provider` (`llr_20_shell.59`) as `Callback_Outcome.Outcome` (`Aclida.CLI.Callback_Outcome`). The provider receives neither the context nor the diagnostics, so the binding applies nothing from a raising call.

For the layer 7 bodies, the not-claimed list also includes: that the provider's effects on `World` before it raised are undone (they are not); and that a provider that does not terminate ends the run.

The serializer's direct calls of `Name` and `List` are gone: the serializer reads every provider through `Try_Name` and `Try_List` (`Value_Name_Of`, `Shortcut_Name_Of`, `Shortcut_List_Of`), so the serializer is inside this boundary. The former exception for the serializer is removed (human decision 2026-11-06, errors as values).

**Extension to the validator dispatch units (layer 8, 2026-11-13, T3-6c).** The `Apply_Validators` (`Check_Values`) and `Validate` bodies of the six constrained families (`Aclida.CLI.Types.Constrained.Strings`, `.Enumerations`, `.Integers`, `.Floats`, `.Fixed_Point`, `.Modular`; `libs/cli/src/aclida-cli-types-constrained-*.adb`) call the user validators, the instance validators and the type-level validator. The shape is the same as for the layer 6 and 7 bodies: the calls are in `Off` bodies, the public `Validate` is a function with `Side_Effects` and `Global => (In_Out => User_Code.World)` (`libs/cli/src/aclida-cli-arguments.ads`, and the three overrides in each family). `Validate` catches the exception (`when Error : others`) and records the outcome on the argument; the result is a failure carrying the exception message, so that a value is never read as valid. The run reports the `callback-error` diagnostic with exit code 3 (`llr_9_val.33`, ADR-0042 § 3). The callers do not propagate the exception.

For the validator dispatch units, the not-claimed list also includes: that the validator's effects on `World` before it raised are undone (they are not); that a validator that does not terminate ends the run; and that the validator's result for a value that it accepts is correct.

### B-VAL-1: validator store (one per constrained generic)

* **Unit**: the `Validator_Store` package and the `Validator_List` type of each constrained family (`libs/cli/src/aclida-cli-types-constrained-{strings,enumerations,integers,floats,fixed_point,modular}.ads`, private part), with the `Off` operations `Empty_Validators`, `Count_Of_Validators` and `Append_Validator` declared in the specification and their bodies in the body. The `Off` body of `Check_Values` (in the body) is the only reader of the store's elements.
* **Status**: in force since 2026-11-13 (T3-6c, layer 8).
* **Why Off**: the store holds a formal vector of access-to-function values (`Validator_Function`). The formal containers need equality on their elements, and equality on an access type is not in SPARK (`Element is not allowed in SPARK (due to equality on access types)`). The store is therefore an `Off` package with the only instance of the vector; the family sees `Validator_List`, a type derived from the store's vector, through `SPARK_Mode` On declarations.
* **Contract shape**: `type Validator_List is new Validator_Store.Vectors.Vector;` in the On private part, default `Empty_Validators`; `function Empty_Validators return Validator_List`, `function Count_Of_Validators (List : Validator_List) return Natural` and `procedure Append_Validator (List : in out Validator_List; Validator : Validator_Function)`, all with `SPARK_Mode => Off`. The public `Add_Validator` and `Set_Type_Validator` are unchanged.
* **Not claimed**: the predefined equality of `Validator_List` and of its elements (not used by the family); the operations of the `Validator_Store` vector (they are trusted, not analysed); that `Append_Validator` copies correctly (the list is copied, changed and copied back); that the store is reached only through the operations above; the termination of the vector operations.
* **Evidence**: the `Validator_List` default is a controlled-returning function call, and the formal vector is controlled (`Ada.Finalization.Controlled`). The copy-and-finalize regression test is `Test_Copy_Of_Validated_Argument_Finalizes_Cleanly` (`libs/cli/tests/src/aclida_types_constrained_strings_tests.adb`), which copies a validated argument to the heap, validates the copy and frees it. The other families have no copy test yet (planned).
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md) (layer 8).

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
  * that the message text of a raise, a rejection or a predicate failure is the one the user code produced beyond what the driver copies from the exception, the predicate or the hook (the machine keeps no text);* **Evidence**: the standard, `uxstring` and `wide_wide_string` suites (2479 tests each) run through the driver, the pinned tests unchanged. The obligations are mapped to code and tests in `workflow/epull/plan.md` (section "Driver obligations"). The mirror check is explicit, in every build. Liveness has no test: a continuation cannot be kept by user code (the chain is limited), so the check is by construction, and the machine's stale-token trace (`Stale_Token_Is_Rejected`) covers the decision.
* **Owner ADR**: [ADR-0042](../adr/0042-callback-carriers-documented-off-boundary.md).

### B-I18N-1: parser diagnostic text at render time

* **Unit**: `Aclida.CLI.I18n.Parse_Messages` (spec `libs/cli/src/aclida-cli-i18n-parse_messages.ads`, `SPARK_Mode => Off`; body `libs/cli/src/aclida-cli-i18n-parse_messages.adb`). Its only subprogram is `Localized_Message`, which turns a `Parse_Diagnostic` into the text the user sees. It is called from the two parse-error branches of `Aclida.CLI.Commands.Root_Command` (the unexpected-value and the generic parse-error branch).
* **Status**: in force since 2026-11-13 (T3-6a, human decision: parser diagnostics are translated at render time, not in the parser; commit `2690b871` on `track3/t3-6a-parse-i18n`).
* **Why Off**: it calls `Aclida.CLI.I18n.Call_Sites.Tr_Template`, which consults the translation seam. The translator behind the seam is user code (the host's callback, installed through `Aclida.CLI.I18n.Activate`) and cannot be analysed. `Call_Sites` is itself `SPARK_Mode => Off`; that status predates T3-6a, since the unit comes from the message-localization work (commit `c3885929`, ADR-0027). The unit also holds the msgid literals that the `.pot` extractor reads: the extractor skips the `Call_Sites` body, so the literals sit here.
* **Contract shape**: as written in the spec: `function Localized_Message (D : Aclida.CLI.Parsing.Parse_Diagnostic) return String_Type;`, with no `Pre`, no `Post` and no `Global`. The spec comment says the result is rendered verbatim (FUNC-I18N-004). The template is chosen from `D.Kind`, `D.Token` and `D.Is_Long` (`Parsing.Dashed`), and `D.Message` is the default text.
* **Not claimed**:
  * that the translator terminates, is correct, or has no effects beyond its returned text. The framework reads the returned `String_Type` and nothing else from the translator;
  * that the translated text is bounded in length. The bound of `llr_8_parse.55` applies to the quoted token that is passed in, not to the text the translator returns;
  * that the translated text names the same option as `D`: the parameters are passed AS-IS (FUNC-I18N-004), and what the host does with them is not checked;
  * that an exception raised by the translator is handled. There is no handler here: an exception propagates out of `Localized_Message` into the `Root_Command` branch that called it. (The B-CB dispatches catch callback exceptions; this unit does not.) Not claimed: that the parse-error path survives such an exception;
  * that the default text `D.Message` is the proof's concern: it is built and bounded in the SPARK parser (`llr_8_parse.55`), and this unit only reads it.
* **Not a B-CB carrier**: this unit stores no access value, holds no `Handle`, and reaches the translator only through the existing seam island (`Call_Sites`, then `Aclida.CLI.I18n.Translate`), so it is not one of the carriers of ADR-0042.
* **Evidence**:
  * `Test_Localized_Missing_Value_Token_Cut` (`libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb`, `--@covers llr_8_parse.55`): the missing-value text through `Localized_Message` with no callback installed (identity), equal to the bounded default text.
  * `Test_Parser_Missing_Value_Callback_Params` (`libs/cli/tests/src/aclida_i18n_tests.adb`, `--@covers llr_16_i18n.4`): with a recording callback installed, `Localized_Message` consults the seam once, with msgid `the option '{0}' has no value`, msgctxt `error` and the parameter `--out`, and the rendered text is the callback's.
  * `.pot` check: `tools/i18n_extract/scripts/regen_pot.sh --check` returns 0 on 2026-11-13 (the three option msgids are still extracted, now from this unit).
  * end to end: `tools/run_e2e.sh` returns 0 on 2026-11-13 (33 scenarios ok).
  * planned: a callback test for the unexpected-value and the unknown-option msgids through `Localized_Message`. Not written: those two msgids are covered by the default-text tests and the end-to-end goldens only.
* **Owner ADR**: [ADR-0003](../adr/0003-spark-gold-target.md) for the Off boundary and its hygiene rule. The translation seam itself is [ADR-0027](../adr/0027-i18n-framework-agnostic-translation-seam.md), which decided the Off island that `Call_Sites` and this unit sit in.
