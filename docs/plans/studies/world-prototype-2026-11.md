# World prototype gate: `User_Code.World` as External (A) or non-volatile (B)

* Kind: study (measurements and recommendation). Input to the ADR-0042 layer-1 decision, not a decision.
* Date: 2026-11-05
* Branch: `track3/world-prototype` (off `main` eb540d9). No change under `libs/`.
* Spike: `spikes/world-prototype/` (standalone Alire crate, not part of `libs/cli`).
* Gate: ADR-0042, section "World prototype" (`docs/adr/0042-callback-carriers-documented-off-boundary.md`, the paragraph beginning "No result is claimed"). Boundary register: `docs/proof/boundaries.md`, B-CB-1.

## 1. Setup and tool versions

| Item | Value |
|---|---|
| GNAT front end | GNAT 15.2.0 (`alr exec -- gnat --version`) |
| GNATprove | 15.1.0 (Alire crate `gnatprove 15.1.0`), banner `FSF 15.0`, SPARK 2022 mode |
| Why3 | 1.7.1+git |
| Provers | Alt-Ergo 2.6.0, CVC5 1.2.1, Z3 (bundled with gnatprove 15.1.0; version not captured) |
| Build | `alr build` (default scenario: model a, with function caller) |
| Flags | `gnatprove -P world_prototype_spike.gpr --mode=flow -j0 --report=all --output=oneline`, and `--mode=prove --level=2` |

The spike is one project (`world_prototype_spike.gpr`) with two scenario axes, set by external variables:

* `SPIKE_MODEL`: `a` (`World with External`), `b` (`World`, no `Initializes`), `b_init` (`World` with `Initializes => World`, no body). `b_init` is an extra probe, added after `b` was measured.
* `SPIKE_FN`: `with_fn` (includes `Spike.Function_Caller`, a SPARK function that calls the dispatch) or `without_fn` (excludes it).

Every run uses its own object directory (`obj/<model>_<fn>/`). Runs were sequential. Logs are in `/tmp/spike-logs/` (not committed).

### Shape reproduced, and where the spike deviates

| Real `libs/cli` | Spike | Deviation |
|---|---|---|
| `Predicate_Handle` (SPARK, `Handle` private, access full view in an Off private part) | `Spike.Predicate_Handle`, same shape | none |
| `Predicate_Handle.Callbacks` with `Evaluate` (procedure, `Pre`, `Global => In_Out => World`) | `Spike.Predicate_Handle.Callbacks`, same contract | spec SPARK status changed, see finding F1 |
| `Prerequisites.Check` (procedure calling `Evaluate`) and `Evaluate_All` (function) | `Spike.Callers.Check`, and a function `Spike.Function_Caller.Passed_Fn` | `Evaluate_All` is a stand-in chain, see § 4 |
| `String_Types.String_Type` | `Spike.Text.Text_Type` (fixed array) | strings are not on the proof path of the question; real `String_Type` profiles are unvalidated (§ 9) |
| `Execution_Context` (large record) | `Spike.Context.Execution_Context` (small record) | by-copy parameter only (`spike-context.ads:2`); real-type aliasing and volatility are unvalidated (§ 9) |

## 2. Raw numbers

Legality errors are reported in the run output, not in the summary table. Exit code 1 means legality or flow errors occurred. The exit code does not say whether checks are proved (see the skill note on `gnatprove`).

### 2.1 Flow mode

| Scenario | Exit | Summary (from `gnatprove.out`) | Messages |
|---|---|---|---|
| A, with_fn | 1 | `Total 13 | 13 (100%)`, Initialization 10/10 | `E0005` on `Passed_Fn` (function with output global `World`); four `warning`s on `spike-callers.adb` (16, 17, 20 x2): initialization of exception strings has no effect, out values unused |
| A, without_fn | 0 | `Total 13 | 13 (100%)`, Initialization 10/10 | the same four warnings, no legality error |
| B, with_fn | 1 | `Total 14 | 13 (93%) | 1 (7%)`, Initialization 11 (10 flow, 1 unproved) | `warning: no subprogram exists that can initialize abstract state "User_Code.World"` (`spike-user_code.ads:4:38`), `E0005`, the four warnings |
| B, without_fn | 0 | `Total 14 | 13 (93%) | 1 (7%)` | the initialization warning and the four warnings |
| B+Init, without_fn | 0 | `Total 14 | 14 (100%)`, Initialization 10/10 | the four warnings only |

Data dependencies: 3/3 flow proved in every run. Flow dependencies: none generated. Non-aliasing: no check generated in any run.

### 2.2 Level-2 proof

| Scenario | Exit | Summary (from `gnatprove.out`) |
|---|---|---|
| A, with_fn | 1 | `Total 21 | 13 (62%) | 8 (38%) | Unproved 0`; Functional Contracts 8, `(CVC5 13%, Trivial 13%, Z3 75%)` |
| A, without_fn | 0 | `Total 21 | 13 (62%) | 8 (38%) | Unproved 0`; Functional Contracts 8, `(CVC5 13%, Trivial 13%, Z3 75%)` |
| B, with_fn | 1 | `Total 21 | 13 (62%) | 8 (38%) | Unproved 0`; Functional Contracts 8, `(Trivial 13%, Z3 88%)` |
| B, without_fn (forced rerun, `-f`) | 0 | `Total 21 | 13 (62%) | 8 (38%) | Unproved 0`; Functional Contracts 8, `(Trivial 13%, Z3 88%)`; no initialization warning |
| B+Init, without_fn | 0 | `Total 22 | 14 (64%) | 8 (36%) | Unproved 0`; Initialization 10/10 |

The prover split differs between runs of the same scenario (B without_fn: first run `CVC5 13%, Trivial 13%, Z3 75%`, forced rerun `Trivial 13%, Z3 88%`). The counts never differ.

### 2.3 Discrepancy to keep in mind

Model B without `Initializes` reports one unproved initialization check in flow mode, and the warning "no subprogram exists that can initialize" disappears in prove mode (`--mode=prove --level=2`, with and without `-f`). Prove mode also emits none of the four flow warnings that flow mode emits. So the two modes do not report the same messages. Flow mode is the only mode that shows the B warning, and the decision below uses flow mode for it. Prove mode alone is not enough to see it.

## 3. Results per question

| Question (ADR-0042 "Callers", "Effects", "Volatility", "Initialization", "Declarability") | A: `World with External` | B: `World` (no Initializes) | B+Init: `World` with `Initializes => World` |
|---|---|---|---|
| Is a SPARK **function** caller legal? | **No.** `E0005`: function `Passed_Fn` with output global `World` not allowed | **No.** Same `E0005` | **No** (same rule; not measured separately, the function is illegal under any In_Out callee) |
| Procedure callers, one level | Legal, Pre and Global proved | Legal | Legal |
| Two-level chain, explicit `Global` at each level | Legal, no messages (`Check_Pair_Explicit`, `Top_Explicit`) | Legal | Legal |
| Two-level chain, no `Global` (inferred) | Legal, no messages (`Check_Pair_Implicit`, `Top_Implicit`) | Legal | Legal |
| `Depends` must mention `World`? | No. Data dependencies proved without a `Depends` on `World` | No | No |
| Initialization required? | No. No initialization check for an External state | **Yes, and not provided**: flow warns that no subprogram can initialize `World` | Yes, provided by the `Initializes` aspect, a claim that is **trusted, not checked** (there is no body) |
| Body needed? | No. Declared with no body and accepted | No body, accepted, but the initialization warning remains | No body, accepted |
| Parameter volatility or aliasing annotations | None needed **in this model**. `Context` is passed by copy and no alias check was generated. To be validated on the real `Execution_Context` and `String_Type` profiles across back ends during the layer-1 fix (§ 9) | Same, same qualification | Same, same qualification |

## 4. Caller impact on `libs/cli`

Traced by grep and reading of the sources, not by a GNATprove run on `libs/cli` (the gate forbids changing `libs/`). The chain is:

```mermaid
flowchart TD
    RC["Root_Command.Run_Core<br/>(root_command.adb:6014, not SPARK)"] -->|"root_command.adb:7443"| EC["Execution.Execute_Command<br/>(procedure, SPARK, execution.ads:339)"]
    EC -->|"execution.adb:418"| EA["Prerequisites.Evaluate_All<br/>(function today, ads:172; body SPARK Off)"]
    EA --> CK["Prerequisites.Check<br/>(procedure, adb:297; body SPARK Off)"]
    CK --> EV["Predicate_Handle.Callbacks.Evaluate<br/>(procedure, spec SPARK Off today)"]
    EV -. "Global In_Out User_Code.World" .-> UC[("User_Code.World")]
```

| # | Subprogram | Today | Required change under A or B | Notes |
|---|---|---|---|---|
| 1 | `Predicate_Handle.Callbacks` (spec, `SPARK_Mode => Off`) | Off spec | **Spec SPARK On, body Off.** A SPARK caller cannot name `Evaluate` while its spec is Off (`Evaluate is not allowed in SPARK ... SPARK_Mode Off`). Spike F1 | Same for either model. Blocks layer 1 |
| 2 | `Predicate_Handle.Callbacks.Predicate_Status` (declared in the Off package) | Off type | **Move to `Predicate_Handle` (SPARK On).** Spike F2: `Predicate_Status ... not allowed in SPARK (due to entity declared with SPARK_Mode Off)` | Same for either model |
| 3 | `Prerequisites.Evaluate_All` (`prerequisites.ads:172`, function) | function over `Evaluation_Result` | **Procedure** `(Command_Definition, Context, Evaluation : out Evaluation_Result)` with `Global => (In_Out => User_Code.World)`. This is the only function caller that has to change | Only SPARK caller: `Execute_Command` at `execution.adb:418` (a procedure). Body is SPARK Off (`prerequisites.adb:17`), so the contract is trusted, not proved |
| 4 | `Prerequisites.Check` (`prerequisites.adb:297`) | procedure, body Off | No signature change. Its effect is covered by #3's contract | Body is Off. Only caller: `Evaluate_All` |
| 5 | `Execution.Execute_Command` (procedure, `execution.ads:339`, SPARK On) | procedure, no `Global` | No change. Its `In_Out` on `World` is inferred from #3's contract (the implicit level, measured legal in the spike) | Its Off function overload (`ads:346`) is outside SPARK and is not on this path |
| 6 | `Root_Command.Run_Core` (`root_command.adb:6014`) | function, no SPARK_Mode | None. It is outside SPARK, so it is the boundary above which no constraint applies. The chain stops at Root_Command | Caller of `Execute_Command` at `root_command.adb:7443` |
| 7 | `Prerequisites.Is_Satisfied`, `Failed_Index_Of`, `Error_Message_Of`, `Exception_Name_Of` | functions, no World path | None | Pure accessors on `Evaluation_Result` |
| 8 | `Callback_Message`, `Failure_Message` | functions | None | Neither reaches `Evaluate` |

Function callers that would become procedures under either model: **one** (`Evaluate_All`, #3). Every other function on this path is pure with respect to `World`.

Further impact, found by grep over `libs/` (no Serena):

| # | Site | Impact |
|---|---|---|
| 9 | `Execution.Execute` (procedure, `execution.ads:343`, body `execution.adb:558`) | Wrapper that calls `Execute_Command`. Its own signature does not change, but it inherits the `In_Out` on `World`. **No callers in `libs/`** (only the declaration and body match). Public API impact to check: it is exported from `Aclida.CLI.Execution`, so external callers, if any, see no signature change but a new effect |
| 10 | `Evaluate_All` call sites in tests, prerequisites suite: `libs/cli/tests/src/aclida_cli_prerequisites_tests.adb` lines 397, 437, 470, 502, 529, 549, 576 (7 calls, all `Result := Pri.Evaluate_All (Command_Definition, Context)`) | Each becomes `Pri.Evaluate_All (Command_Definition, Context, Result)`. Test bodies only; the test names are unchanged |
| 11 | `Evaluate_All` call sites in tests, i18n suite: `libs/cli/tests/src/aclida_i18n_tests.adb` lines 1311, 1325, 1358, 1409, 1447 (5 calls, same form) | Same change as #10. Line 393 is a comment naming `Evaluate_All`, to be kept in sync |

External API impact: `Evaluate_All` is declared in `Aclida.CLI.Prerequisites` (`prerequisites.ads:172`), a public package. Changing it from a function to a procedure changes the public spec. The project is pre-release and has no compatibility obligation (AGENTS.md), so the change needs no shim. A `CHANGELOG.md` entry under `[Unreleased]` is still required, as a `Changed` item. It must not carry a breaking marker (`!` or `BREAKING CHANGE:`), per the project rule for the pre-release period.

Not traced: the callers of `Execution.Execute` outside `libs/` (for example in examples). Check before the change lands.

Other global on the same path, outside this gate: `Chain_State` (`execution.adb:245`) is a mutable package-level variable in SPARK-On code. It is the middleware blocker (ADR-0042, M3) and is not affected by the World choice.

## 5. Decision

**Recommendation: model A, `Abstract_State => (World with External)`.** It is the shape already in `libs/cli/src/aclida-cli-user_code.ads`.

Reasons:

1. **Neither model changes the caller shape.** In both, the function caller is illegal (`E0005`), so #3 (`Evaluate_All` to procedure) is required in either case. The choice does not reduce the number of function callers.
2. **A needs no trusted initialization claim, and no unresolved check.** A has no initialization check, no `Initializes`, and no warning. B has an unproved check and a warning in flow mode. B+Init makes that warning go away only by asserting that elaboration initializes `World`. In the tested no-body design that assertion is trusted and, for user state that Aclida does not initialize, generally false. The callback-effects contract (B-CB-1) stays trusted under both models; this point concerns only initialization.
3. **A matches what `World` is.** It is the state of user code, which may change at any call. An External state is the honest model of state the library does not own.

Caveat: under A, GNATprove treats `World` as volatile and generates no check for it. That is the intended effect, and it means the callback's writes are not analysed. This is the B-CB-1 trust statement (`docs/proof/boundaries.md`), not a new risk.

## 6. Findings that block layer 1 (not decided by the World choice)

* **F1.** The shipped `Predicate_Handle.Callbacks` spec has `SPARK_Mode => Off`. A SPARK caller cannot call `Evaluate` from a SPARK body (`Evaluate is not allowed in SPARK (due to entity declared with SPARK_Mode Off)`). The fix is a SPARK-On spec with an Off body (the spike does this and compiles it). This changes the boundary text in ADR-0042 § 1 and B-CB-1: the Off part is the body, not the spec.
* **F2.** `Predicate_Status` is declared in the Off package, so SPARK code cannot name it. It must move to the SPARK-On `Predicate_Handle`.
* **F3.** Model B needs an `Initializes` claim to be silent, and the claim is not checkable without a body. Not a blocker for A.

## 7. Layer 2 (hooks): blocker status

Not measured. The hook dispatch in `aclida-cli-hooks.ads` was not traced in this gate. The expectation, from the same ADR, is that hooks need the same Off-body dispatch with a SPARK-On spec (F1), and the same `Predicate_Status`-style move (F2). The middleware path has the extra `Chain_State` blocker in § 4. Confirm both before layer 2 starts.

## 8. Limits of this gate

* The spike is a model of the callers, not `libs/cli`. The counts describe the spike, not the library.
* `Evaluate` is a stub with `Off` body and a fixed contract. The strings are fixed arrays.
* The `Exception_Name` and `Exception_Message` warnings are a spike artefact: the caller initialises values that the Off body then overwrites.
* Reference search was grep-based (`grep` and `awk` through the lean-ctx shell). Serena was not used.
* Prover splits (§ 2.2) vary between runs. Counts are stable.

## 9. Open items

These are not answered by this gate. Each must be closed in layer 1 or the item it blocks.

1. **External-state reads in contracts and ghost code.** No contract or ghost expression in the spike reads `World`. The real layer-1 contracts must be checked for reads of an External state, which GNATprove may reject or treat specially.
2. **Volatility implications.** Under model A, `World` is volatile. The spike did not test whether a volatile external state changes the legality of parameters, return types, or ghost use of `Context`.
3. **Real-type aliasing.** The spike passes a small by-copy record. The real `Execution_Context` and `String_Type` (anystrings) must be checked for aliasing against `World` under every back end (`standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`), as AGENTS.md requires for string-touching code.
4. **Caller sites outside `libs/`.** Examples and any external users of `Execution.Execute` and `Evaluate_All` (see § 4, #9).
5. **CHANGELOG entry** for the `Evaluate_All` change (see § 4).
