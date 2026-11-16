# T3-8 L3b: optional-value options without implicit values (ADR-0043 D16), dev packet

* Status: **decided** (human decisions D16a–D16g, below). This is the development packet for lot L3b. No production code is changed by this note.
* Base of the study: `main` at `fe3a3ad4` (L1, L2 and L3 merged; L4 not started). **L3b runs after L4** (D16e). L4 rewrites `Mirror` and the context, so the `root_command.adb` line numbers below will move: locate code by the named subprogram or comment, not by the line.
* Framework paths are relative to `existing/frameworks/`.

## Human decisions (2026-11-15)

* **D16 (study § H, fifth amendment).** An optional-value option may declare zero implicit values.
* **D16a (Q1, API).** Option A:
  * The API:
    * Each typed family gets a constant `No_Implicit_Values`.
    * The existing `Implicit_Values` overloads (C, D) accept it.
  * The optional-value fact is stored in its own field and is no longer derived from the implicit count.
  * A bare occurrence with no implicit value is exempt from the per-occurrence arity check.
  * `Option_Arity` and `Aclida.CLI.Arity` are unchanged.
* **D16b (Q2, `Required`).** `Required => True` is satisfied by presence: a bare zero-implicit occurrence satisfies it although nothing is bound. clap does the same.
* **D16c (Q3, `Repeatable`).** `--opt --opt=a` gives the values `[a]` and `State = Bare`. The first occurrence decides the state (D1). A bare zero-implicit occurrence contributes no value.
* **D16d (Q4, IR).** `x-aclida-implicit-value` is emitted whenever at least one implicit value is declared, even `""`. An absent member means no implicit value. The IR goldens are updated.
* **D16e (Q5, order).** L3b goes **after L4**. The context entry of a bare zero-implicit occurrence uses L4's `Record_Occurrence` (with the `Consistent_Occurrence` `Pre`, `workflow/t3-8/study.md` § 4 proof scheme). There is no intermediate `With_Value` path in `Mirror`.
* **D16f (Q6, help).** Help shows the optional-value syntax (`[=<X>]`) only, with no extra mention and no new message.
* **D16g (Q7, ADR).** D16 and D16a–f are recorded in ADR-0043, and ADR-0031 § 2 is marked as amended. This is part of the L3b dev lot (§ 5, step 8), not of the study commits.
* **D16h (2026-11-16, typed accessors; decided after the L3b implementation review).** The typed accessors of the six families (`Has_Value`, `Value_Count`, `Get_Value`, `Get_Values`, `Has_Typed_Value` and their siblings) fall back to the declared default ONLY when no command-line occurrence is counted (`State = Absent`). A bare occurrence with no implicit value gives `Has_Value = False`, `Value_Count = 0` and no default, like clap (a default applies to an absent argument only). The rule lives in one helper, `Aclida.CLI.Arguments.Uses_Declared_Default`, used by every family. KI-009 is unchanged for absent options. Recorded in ADR-0043 (D16h).

Review fixes applied in this revision (Terra review):

* **P1.** Option C is rejected on behaviour grounds, not as a spelling variant (§ 3.3).
* **P2.** The proof gate uses `tools/prove.sh cli -- -k` then `tools/prove_diff.sh cli` (§ 5).
* **P3.** The precondition count is 12, not 24 (§ 3.1, § 5).

## 0. Summary

1. **Two rules block zero implicit values today.**
   * The factory preconditions: `Satisfies_Arity (Arity_In, Length (Implicit_Values))` with an `Option_Arity` whose minimum is ≥ 1.
   * The Step 7.6 per-occurrence arity check, which would reject a bare occurrence that binds nothing.
2. **There is also a hidden coupling, and it is the main risk.** `Is_Optional_Value` is computed as `Implicit_Count > 0` (`aclida-cli-arguments.adb:408-411`). An option with zero implicit values would silently become a value-required option. `--opt next` would consume `next`, help would print `--opt <OPT>`, and the IR would say `"required": true`. The lot stores the fact first (D16a).
3. **The run-time behaviour is already decided and mostly implemented** (D1, D8, D10, D12, L3): `State = Bare`, `Source = CLI`, `Is_Set = False`, untyped `Get_Value = ""`, and the environment, provider and default are blocked. Three things are missing: the declaration surface, the arity exemption, and the context entry. The context entry comes from L4's `Record_Occurrence` (D16e).

## 1. Inventory: where "at least one implicit value" is enforced or assumed

### 1.1 Declaration time

| # | Location | What it enforces / assumes | Change (D16a) |
|---|---|---|---|
| I1 | `libs/cli/src/aclida-cli-arity.ads:225` | `type Option_Arity is new Arity with Dynamic_Predicate => Minimum_Required (...) >= 1`. The attached value of one occurrence carries at least one value (`llr_8_parse.30`). | None. |
| I2 | Strings, `aclida-cli-types-constrained-strings.ads`: overloads A `608` and B `662` (pre `648`, `702`: `Satisfies_Arity (Arity_In, 1)`); overloads C `715` and D `767` (pre `755-757`, `807-809`: `Satisfies_Arity (Arity_In, Length (Implicit_Values))`) | An empty `Implicit_Values` always fails the C and D clause (`Assertion_Error`, "the number of Implicit_Values must satisfy Arity_In"). A and B have a mandatory `Implicit_Value : T`. | C, D: the clause becomes `Length (Implicit_Values) = 0 or else Satisfies_Arity (...)` (§ 3.1). A, B: none. Add the `No_Implicit_Values` constant. |
| I3 | Integers, `…-integers.ads`: A `507`/pre `547`, B `561`/`601`, C `614`/`654`, D `666`/`706` | Same as I2. | Same as I2. |
| I4 | Floats, `…-floats.ads`: A `490`/`530`, B `544`/`584`, C `597`/`637`, D `649`/`689` | Same. | Same. |
| I5 | Fixed point, `…-fixed_point.ads`: A `491`/`531`, B `545`/`585`, C `598`/`638`, D `650`/`690` | Same. | Same. |
| I6 | Modular, `…-modular.ads`: A `489`/`529`, B `543`/`583`, C `596`/`636`, D `648`/`688` | Same. | Same. |
| I7 | Enumerations, `…-enumerations.ads`: A `491`/`531`, B `545`/`585`, C `598`/`638`, D `650`/`690` | Same. Booleans have no optional-value factory (flags, ADR-0031 § 2). There is no file or path family. | Same. |
| I8 | Factory bodies: strings `.adb:2756-2967`, integers `.adb:1118-1329`, floats `.adb:1161-1372`, fixed point `.adb:1123-1334`, modular `.adb:1076-1287`, enumerations `.adb:1463-1674` | Each of the 24 bodies (6 families × 4 overloads) builds `Images` and calls `Set_Implicit_Values`. An empty `Images` is **not** recorded as "optional value" today (I9). | Each call becomes `Set_Optional_Value (…, Images)` (I9). Nothing else changes. |
| I9 | `aclida-cli-arguments.ads:1108-1120`, `.adb:393-411`; record `aclida-cli-arguments.ads:1589-1591` | **Hidden coupling.** `Set_Implicit_Values` ("A non-empty vector makes the option an optional-value option"). `Is_Optional_Value = Implicit_Count > 0`. The record comment reads "empty = the option requires its value". | Add a component `Optional_Value : Boolean := False` beside `Implicit_Values`. Replace `Set_Implicit_Values` with `Set_Optional_Value (Argument_Instance : in out Option'Class; Implicit : String_Type_Vectors.Vector)`, which sets both. `Is_Optional_Value` returns the component (`False` for a non-`Option'Class`). Update the three comments. |
| I10 | `aclida-cli-arguments.adb:493-522` `Has_Consistent_Value_Surface` (lines `512-519`), used by both `Add_Option` preconditions (`aclida-cli-commands-root_command.ads:717-724`, `779-786`) | For an optional-value option it requires `Satisfies_Arity (Spec, Implicit_Count)`. With zero implicit values `Add_Option` would raise "the option breaks a delimiter, implicit value or default hint rule". | Check the implicit count only when `Implicit_Count > 0`. Update the doc comment (`arguments.ads:~1170-1184`) and the tech spec row (`docs/tech-specs/option-value-surface.md:265`). |

### 1.2 Run time

| # | Location | Today | With zero implicit values (after L3b) |
|---|---|---|---|
| R1 | Parser: `aclida-cli-parsing-parser.adb:612-650` (`Opt_Def.Optional_Value`). The defs are built from `Args.Is_Optional_Value` at `root_command.adb:3616` (run-time defs) and at `1513` and `1522` (registry mirror, completion). | The parser never reads implicit values. A bare occurrence gives `Make_Option_No_Value`, and the next token is not consumed. | Correct once I9 is fixed. |
| R2 | Binder: `Bind_Implicit_Values` (`root_command.adb:5273-5280`, called at `5434` in `Sync_AST_To_Handles`) | Binds `1 .. Implicit_Count` values through `Bind_One_Value`. Each value is counted toward the open occurrence (`5157-5158`) and mirrored into the context. | The loop runs zero times. Nothing is bound and nothing is mirrored, and the occurrence log keeps `Value_Count = 0`. No vector is indexed (AoRTE: safe). |
| R3 | Binder stamp: `root_command.adb:5438-5450` ("One CLI stamp per counted occurrence, bare included") | One `CLI` stamp and the state per counted occurrence (D12, L3). | Already correct. The fill guards skip a `CLI` source: provider `5795-5803`, option environment `5965-5974`, standalone environment `5456`, and `Apply_Defaults` only when the source is `Unset`. Nothing to change. |
| R4 | Step 7.6 (b), per-occurrence arity: `root_command.adb:7970-8017` | Every surviving occurrence must satisfy `Validate_Arity (Get_Arity, Value_Count)` (`7998-8013`). | **Blocking.** `Value_Count = 0` against a minimum ≥ 1 gives an arity diagnostic and a usage-error exit. Fix (D16a): add `Bare : Boolean := False` to `Occurrence_Entry` (record at `3851`). Set it where the occurrence log entry is opened (`5423-5424`; the named aggregate must list the new component) from `not Node.Option_Data.Has_Value`. Skip the check when `Bare and then Args.Implicit_Count (Reg_Arg) = 0`. |
| R5 | Step 7.6 (c), `Required`: `root_command.adb:8025-8031` (`not Given_On_CLI`) | A bare occurrence counts as `Given_On_CLI` and satisfies `Required` (`Test_AC11_Bare_Occurrence_Satisfies_Required`, `aclida_optional_value_tests.adb:1113`). | D16b keeps this as is: no code change. A test and a requirement sentence are needed (§ 4). |
| R6 | `Last_Wins` replacement: `root_command.adb:5365-5392` | Validates the replaced values, then `Args.Reset`. | `--opt=a --opt` gives `Is_Set = False`, `Get_Value = ""` (D8). Already implemented. `--opt=bad --opt` still validates `bad` (`llr_8_parse.32`). After L4, the superseded context entries are removed by `Remove_Option_Entries`. |
| R7 | Context entry. Today: `Mirror` (`root_command.adb:5125-5149`), called only from `Bind_One_Value`, `Bind_Flag` and the built-in branch. After L4: the `Mirror` shim calls `Ctx.Record_Occurrence`. | A bare occurrence with implicit values is recorded once per value. | Nothing is recorded, because `Bind_One_Value` is never reached. **D16e:** L3b records the bare zero-implicit occurrence through L4's `Record_Occurrence` (§ 3.2). |
| R8 | Typed accessors, e.g. `aclida-cli-types-constrained-strings.ads:825` `Has_Value` ("parsed or default"), `:840-841` `Get_Value with Pre => Has_Value` | — | `Has_Value = False`: nothing is parsed, and D12 blocks the default. The typed `Get_Value` is guarded by its `Pre`, the same contract as an absent option without a default. The untyped `Args.Get_Value` returns `""` (D8). |
| R9 | Handle contract `State`: `aclida-cli-arguments.ads:750-765` | The postconditions tie `State` to `Source`. | They hold for `(Bare, CLI, not Is_Set)`. No change. |
| R10 | Environment and provider binders | Implicit values never apply (`llr_8_parse.47`, `llr_20_shell.yaml:200`, `:217`, `:412`). | Unchanged. |

### 1.3 Rendering surfaces

| # | Location | Today | After L3b |
|---|---|---|---|
| S1 | Help: `aclida-cli-help-builder.adb:404-418` (`Optional := not Is_Flg and then Args.Is_Optional_Value (Arg)`) | `--color[=<COLOR>]`. The implicit value is never printed (`llr_12_help.20`). | The same `[=<X>]` form, with I9 fixed. No extra text and no new msgid (D16f). |
| S2 | IR dump: `aclida-cli-command-serialization.adb:1307` (`Required => not Args.Is_Optional_Value`), `:1315` (`Implicit => Get_Implicit_Value_As_String`), emitter `Emit_Value_Holder` `:1185-1228` (member emitted only when the text is non-empty, `:1222-1224`) | `"required": false`, `"x-aclida-implicit-value": "always"`. `Implicit_Value => ""` emits no member. The arity minimum is `Natural'Max (1, Min)` (`:1310`). | **D16d.** `Emit_Value_Holder` gains `Has_Implicit : Boolean := False`. The member is emitted when `Has_Implicit`, even with an empty text. The caller passes `Has_Implicit => Args.Implicit_Count (Handle) > 0`. A zero-implicit option gets `"required": false` and no member, with the arity minimum unchanged. |
| S3 | Docgen: `libs/docgen/src/aclida_docgen-json_reader.adb:1571-1572`, `:1767-1770`; model `aclida_docgen-model.ads:227-241`; man `aclida_docgen-man_renderer.adb:476`, Markdown `aclida_docgen-markdown_renderer.adb:327` | `Value_Optional` comes from `"required": false`. `Implicit_Value` is read but not rendered. | No code change. The reader already parses an empty string. Add a reader test for `"x-aclida-implicit-value": ""` (§ 4.2). |
| S4 | Completion: `aclida-cli-completion-engine.adb:101`, `:111` (`Def.Optional_Value`) | A bare optional-value option leaves the next word alone (FUNC-SHELL-020 AC3). | Correct with I9. |
| S5 | `Get_Implicit_Value_As_String` (`arguments.adb:420-436`) | Joins the implicit values. | Zero iterations, returns `""`. The delimiter slice is reached only for `I > 1`. AoRTE: safe. |

### 1.4 Documentation, examples, tests, requirements

* **ADRs (D16g, step 8 of the lot).**
  * ADR-0031 § 2 says "`Implicit_Value` / `Implicit_Values` (mandatory)" and "A bare occurrence binds the implicit value(s), so every occurrence carries at least one value and the `Option_Arity` minimum always holds". It also lists B3 (no implicit value) as not chosen.
  * ADR-0043 stops at D15.
* **Tech spec** `docs/tech-specs/option-value-surface.md`: `:178-180`, `:257-258`, `:265`, `:321`, `:344`, `:349-362` (overload table; "The implicit parameter has no default, so it cannot be omitted" stays true), `:583` (`"" = not an optional-value option` becomes the `Has_Implicit` rule), `:769`.
* **Tech spec** `docs/tech-specs/command-ir-json-dump.md:83`, `:184`: the `x-aclida-implicit-value` presence rule (D16d).
* **Guide**: `docs/guide/reference/api-command.md` (reference quadrant). Add `No_Implicit_Values` where `Create_Optional_Value_Option` is listed. `api-validation.md`: review only.
* **Backlog** `docs/improvement-backlog.md:728-736`: historical, no edit.
* **CHANGELOG** `CHANGELOG.md:29-31`: replace "A bare occurrence of an option without implicit value is not declarable yet; that case is lot L3b (D16)." with an `Added` line (§ 4.3).
* **Examples**: `ls_like/src/ls_flags.ads:83`, `completion_demo/src/completion_demo_handler.ads:74` and `doc_producer_demo/src/doc_producer_demo_args.ads:181` use `Implicit_Value`. None of them changes.
* **IR goldens (D16d).**
  * `libs/docgen/test-data/dumps/doc_producer_demo.json:337` (`"system"`) and `libs/cli/examples/doc_producer_demo/tests/doc_producer_demo.md:91` are unchanged. No shipped option declares `Implicit_Value => ""`; `grep` at `fe3a3ad4` found none.
  * The lot regenerates the dumps and goldens anyway and commits any diff.
* **Tests that pin the old rule**: none asserts that an empty `Implicit_Values` is rejected. `Test_AC10_Declaration_Preconditions` (`aclida_optional_value_tests.adb:521-543`), `Test_Consistent_Value_Surface` (`:441-471`) and `Test_Add_Option_Rejects_Inconsistent_Surface` (`:474-490`) keep passing. The L3 matrix (`aclida_value_state_tests.adb`) has rows 4, 5, 8 (with implicit values) and 11 (`With_Implicit_Last_Wins`, `:382-405`), and no row 6 or 7.
* **Requirements**: § 4.3.

## 2. Semantics

### 2.1 A bare occurrence today (implicit values declared)

1. Parser `parser.adb:638-650`: `Make_Option_No_Value`, and the next token is untouched.
2. Binder `Bind_Implicit_Values`: `Bind_One_Value` per implicit value (counted, converted, mirrored).
3. Stamp `CLI` and `State = Bare` (`5438-5450`).
4. Step 7.6 arity on `Value_Count = Implicit_Count`, which passes by the factory precondition.

### 2.2 End to end with zero implicit values (after L4 and L3b)

```mermaid
flowchart TD
    A["argv: --opt (no attached value)"] --> B{"Is_Optional_Value<br/>(stored field, I9)"}
    B -- "derived from the count (today)" --> X["parsed as value-required:<br/>consumes next word or missing-value error"]
    B -- "stored True (L3b)" --> C["AST: Make_Option_No_Value<br/>next word untouched"]
    C --> D["Bind_Implicit_Values: 0 iterations<br/>nothing bound, Value_Count = 0"]
    D --> R["Record_Occurrence (L4 API)<br/>State = Bare, Has_Value = False"]
    R --> E["stamp Source = CLI, State = Bare (L3)"]
    E --> F["env / provider / default skipped<br/>(guards test Source = Unset)"]
    F --> G{"Step 7.6 per-occurrence arity"}
    G -- "Bare and Implicit_Count = 0" --> H["exempt (D16a): handler runs"]
    G -- "otherwise" --> V["Validate_Arity (Value_Count)"]
```

| Surface | Result |
|---|---|
| Handle | `State = Bare`, `Get_Value_Source = CLI`, `Is_Set = False`, untyped `Get_Value = ""`, typed `Has_Value = False`, `Value_Count = 0`. |
| Context (L4 API) | `On_Command_Line (R)`, `not Has_Bound_Value (R)`, `State (R) = Bare`, `Source (R) = CLI`. `Get_Value (R)` is not callable (`Pre => Has_Bound_Value`). |
| `Last_Wins` `--opt=a --opt` | Handle as above. `a` is gone (D8), and the environment is not applied (D12). The context's superseded entry is removed (L4 `Remove_Option_Entries`), so the context shows the bare entry. |
| `Repeatable` `--opt --opt=a` (D16c) | Handle: `State = Bare`, `Is_Set = True`, values `[a]`, `CLI`. Context: the lookup returns the first occurrence, so `State = Bare` and `not Has_Bound_Value`. This follows from D1 and D13; it is not a new rule. `--opt=a --opt` gives `Given` and `[a]`. |
| `Single` `--opt --opt` | Repeat error, unchanged. |
| `Required => True`, `--opt` (D16b) | Satisfied: no `required option is missing` diagnostic, and the handler runs with nothing bound. |
| Help (D16f) | `--opt[=<OPT>]`, `-o, --opt[=<OPT>]`, `-o[=<VALUE>]`. Nothing else. |
| IR (D16d) | `"required": false`, the arity as declared (minimum ≥ 1), no `x-aclida-implicit-value`. With `Implicit_Value => ""`: `"x-aclida-implicit-value": ""`. |
| Docgen man / Markdown | `[=<X>]`, unchanged. |
| Completion | `--opt <TAB>` is not a value position. Values are offered only after `--opt=`. |
| Diagnostics | None for the bare occurrence. An attached value is still checked: `--pair=a` with `Exactly (2)` and `,` still fails. |

### 2.3 AoRTE check

* No empty vector is indexed:
  * `Get_Implicit_Value` (`Pre => Index <= Implicit_Count`) is called only inside `1 .. Implicit_Count` loops (`5276-5278`, `arguments.adb:432-433`).
  * `Get_Implicit_Value_As_String` slices the delimiter only for `I > 1`.
* **The new `Record_Occurrence` call satisfies `Consistent_Occurrence`.** The arguments are `Is_Flag => False`, `State => Bare`, `Has_Value => False`, `Value => Empty_String` and `Is_Continuation => False`. Against each clause of the predicate:
  * `State /= Absent`;
  * `Has_Value or else State = Bare`;
  * `if Is_Continuation then Has_Value` holds because there is no continuation;
  * the `Empty` clause does not apply.

  The stored entry satisfies `Is_Recorded`, because `Bare` has no clause on the value count (study § 4). The call comes from the non-SPARK shim, so it is checked at run time (D14).
* The typed `Get_Value` keeps `Pre => Has_Value`. This is the existing contract of an absent option without a default, so nothing new is added.

## 3. API: decided option and rejected alternatives

### 3.1 Decided (D16a): an explicitly empty `Implicit_Values`, named `No_Implicit_Values`

```ada
--  Each typed generic (strings, integers, floats, fixed point, modular,
--  enumerations), after Value_Vector:
--  The empty implicit value list: a bare occurrence binds no value
--  (ADR-0043 D16).
No_Implicit_Values : constant Value_Vector := Value_Vectors.Empty_Vector;

--  Overloads C and D keep their signatures; their implicit-count clause becomes:
       and then (Value_Vectors.Length (Implicit_Values) = 0
                 or else Aclida.CLI.Arity.Satisfies_Arity
                           (Arity_In, Natural (Value_Vectors.Length (Implicit_Values)))
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Optional_Value_Option: the number of Implicit_Values must satisfy Arity_In"
                                & " (or give No_Implicit_Values)")
```

Call site: `Str_Args.Create_Optional_Value_Option (Long_Name => +"opt", Implicit_Values => Str_Args.No_Implicit_Values)`. Overload D adds `Defaults => …`.

* **Legal arities.** Unchanged: every `Option_Arity` (minimum ≥ 1). The arity bounds only an attached value. A bare zero-implicit occurrence carries 0 values and is exempt from the check (R4).
* **Contracts.** One disjunct is added to **12 preconditions** (6 families × overloads C and D), and the doc comments of those overloads change ("Implicit_Value(s) … (mandatory)" becomes "… `No_Implicit_Values` for none"). A and B are unchanged.
* **Proof impact.**
  * The six constrained specs are `SPARK_Mode => On` (`strings.ads:90`, `integers.ads:67`, `floats.ads:61`, `fixed_point.ads:62`, `modular.ads:60`, `enumerations.ads:60`). The changed preconditions use only `Length` and `Satisfies_Arity`, as today.
  * `Aclida.CLI.Arity` (SPARK) is not touched.
  * `aclida-cli-arguments` and `root_command` are not SPARK.
  * The `Record_Occurrence` call goes through L4's registered shim boundary (D14).
* **Cost.**
  * Declarations: 6 constants, 12 precondition clauses and their doc comments.
  * Bodies: 24 one-line `Set_Optional_Value` edits.
  * Core and binder: I9, I10, R4, the context call, and D16d in the serializer.
  * Tests and documentation.
* **Accepted risk.** A computed vector that happens to be empty now declares "no implicit value" instead of failing the precondition. The examples, docs and tests use the named constant.

### 3.2 Context entry (D16e): L4's `Record_Occurrence`

After L4, `Mirror` is a thin non-SPARK shim over `Ctx.Record_Occurrence` (study § 4, "What moves into SPARK, exactly").

* **If L4 already landed the bare site.** The L4 table lists "new: bare occurrence with no implicit value (D10)" as a construction site. L3b only adds the tests and checks the call.
* **If L4 did not land it.** L3b adds it at the bare branch of `Sync_AST_To_Handles`, after `Bind_Implicit_Values` and guarded by `Args.Implicit_Count (Reg_Arg) = 0`. The call goes through the shim with `Is_Flag => False`, `State => Bare`, `Has_Value => False`, `Value => Empty_String` and `Is_Continuation => False`. It sets `Context_Overflow := Label` when `Added = False`, like the other shim callers.
* No `With_Value` path is added to `Mirror`.
* Under `Last_Wins`, the call follows L4's `Remove_Option_Entries` at the replacement.

### 3.3 Rejected alternatives

* **B: dedicated overloads without an implicit parameter** (3 per family, 18 in all). Rejected because it removes the ADR-0031 safeguard: a forgotten `Implicit_Value => …` would compile and silently declare zero implicit values. The marked variant B′ keeps the safeguard but costs the same 18 overloads for no behaviour gain over A.
* **C: arity minimum 0 for optional-value options** (`Optional_Value_Arity`, clap `num_args(0..=1)` / picocli `arity = "0..1"`). Rejected because **it is not a spelling variant: it changes which attached values are accepted** (review P1).
  * Step 7.6 validates every occurrence's value count against the one declared arity (`Validate_Arity (Args.Get_Arity (Reg_Arg), Value_Count)`, `root_command.adb:7998-8013`). With option C, that arity would have to cover the bare occurrence (0 values) and the attached value at once.
  * Consider a delimited pair that wants "exactly two attached values, or bare". It would need `In_Range (0, 2)`. That range also accepts `--pair=a` (one attached value), which `Exactly (2)` rejects today.
  * The same holds for any `Exactly (N)` with `N > 1`. Under C, zero implicit values and a strict attached arity cannot be declared together.
  * C would also retype the arity of all 24 optional-value overloads (migration of every non-default `Arity_In`). It would touch the SPARK `Aclida.CLI.Arity`, change `llr_8_parse.30` and REQ-IRJSON-018 (minimum ≥ 1), and reopen the KI-008 reasoning of ADR-0031 § 1.

## 4. Tests and requirements

All rows run on the five backends and use the `Assert_Contract` helper of `aclida_value_state_tests.adb` (the A1 contract). The context assertions use L4's API (`On_Command_Line`, `Has_Bound_Value`, `State`, `Source`), in whatever form L4 left in that file.

### 4.1 State × Source × context matrix (`libs/cli/tests/src/aclida_value_state_tests.adb`)

New fixtures next to `With_Implicit` (`:109-121`):

* `Without_Implicit`: overload C with `No_Implicit_Values`.
* `Without_Implicit_And_Default`: overload D, `Defaults => ["d"]`.
* `Without_Implicit_Last_Wins`.
* `Without_Implicit_Repeatable`.
* `Without_Implicit_Single`.
* `Without_Implicit_Required`.

| Row | Argv / setup | Expected | `--@covers` |
|---|---|---|---|
| 6 `Test_Row06_Bare_No_Implicit_Cli` | `--opt` | exit success; handle `Bare`, `CLI`, not `Is_Set`, `Args.Get_Value = ""`, typed `Has_Value = False`; no arity diagnostic; context: `On_Command_Line`, `not Has_Bound_Value`, `State = Bare`, `Source = CLI` | `llr_4_handler_captured_arg_access.6`, `llr_8_parse.46`, `llr_8_parse.32`, the L4 context statement (D10) |
| 7 `Test_Row07_Bare_No_Implicit_Environment` | `--opt`, env `APP_OPT=e` | `Bare`, `CLI`, not `Is_Set`; `e` not bound | `llr_20_shell.3`, `llr_8_parse.46` |
| 8b `Test_Row08b_Bare_No_Implicit_Default` (keep the L3 `Test_Row08_Bare_Implicit_Default`) | `--opt`, `Defaults => ["d"]` | `Bare`, `CLI`, not `Is_Set`; default not bound | `llr_8_parse.47`, `llr_20_shell.3` |
| 8c `Test_Row08c_Bare_No_Implicit_Provider` | `--opt`, provider spy answering `v` | `Bare`, `CLI`, not `Is_Set`; `v` not bound | `llr_20_shell.3` |
| 11d (new routine) | `Without_Implicit_Last_Wins`, env set, `--opt=a --opt` | handle `Bare`, `CLI`, not `Is_Set`, `Get_Value = ""`, env not applied (D8, D12); context `State = Bare`, `not Has_Bound_Value` (the `a` entry removed) | `llr_8_parse.34`, `llr_8_parse.46`, `llr_20_shell.3` |
| 12b (D16c) | `Without_Implicit_Repeatable`: `--opt --opt=a`, then `--opt=a --opt` | first: handle `Bare`, `Is_Set`, values `[a]`; context `State = Bare`, `not Has_Bound_Value`. Second: `Given`, values `[a]` | `llr_8_parse.33`, `llr_4_handler_captured_arg_access.6` |
| 12c | `Without_Implicit_Single`: `--opt --opt` | repeat error (unchanged) | `llr_8_parse.33` |
| 16 (D16b) | `Without_Implicit_Required`: `--opt`; then no argv | first: exit success, no `required option is missing`, `Bare`, not `Is_Set`; second: the missing-required diagnostic and the usage-error exit | `llr_8_parse.37`, `llr_8_parse.38` |

### 4.2 Declaration, parsing and rendering (`libs/cli/tests/src/aclida_optional_value_tests.adb` unless noted)

1. **Accepted declarations.** Extend `Test_String_Overloads_Declare` (`:265`), `Test_Enumeration_Overloads_Declare` (`:314`) and `Test_Numeric_Generics_Declare` (`:357`). For each of the six families, overloads C and D with `No_Implicit_Values` do not raise, and give `Is_Optional_Value = True`, `Implicit_Count = 0` and `Has_Consistent_Value_Surface = True`.
2. **Accepted with delimiters.** `Arity_In => Exactly (2)`, `Delimiters => ","`, `No_Implicit_Values`: accepted.
3. **Still rejected** (extend `Test_AC10_Declaration_Preconditions`, `:521`), as controls that only the zero case is relaxed:
   * `Exactly (2)` without delimiters still raises;
   * `Exactly (2)` with one implicit value still raises;
   * two implicit values with `Exactly (3)` and `,` still raise.
4. **`Add_Option`.** It accepts a zero-implicit option (I10). `Set_Arity (Exactly (3))` on a delimited zero-implicit option keeps it consistent.
5. **Coupling regression (I9).** A zero-implicit option is optional-value for `Is_Optional_Value`, for the parser def (`Def_Option … Optional_Value => True`, through `Test_Def_Option_Optional_Value`, `:646`) and for help.
6. **Parser.**
   * `--opt next` leaves `next` as an operand (analogue of `Test_AC4_No_Greedy_Capture`, `:904`).
   * `--opt` at the end of argv is not a missing value.
   * `-o` in a short cluster still takes the rest of the cluster (`Test_AC5_Short_Clusters`, `:935`).
7. **Arity exemption is narrow.** `--pair=a` (`Exactly (2)`, `,`, no implicit value) still reports the arity diagnostic; `--pair` does not.
8. **Help (D16f)** (`aclida_help_layout_tests.adb`): `--opt[=<OPT>]`, `-o, --opt[=<OPT>]` and short-only `-o[=<VALUE>]`, and the row text has nothing else. `--@covers llr_12_help.20`.
9. **IR (D16d)** (`aclida_command_serialization_tests.adb`):
   * zero-implicit: `"required": false`, no `x-aclida-implicit-value`, arity minimum 1;
   * `Implicit_Value => ""`: `"x-aclida-implicit-value": ""`;
   * `Implicit_Value => "always"`: unchanged.

   `--@covers llr_21_command_ir_json_dump.21`.
10. **Docgen reader** (`libs/docgen/tests/src/aclida_docgen_json_reader_tests.adb`): a holder with `"x-aclida-implicit-value": ""` reads `Implicit_Value = ""` and `Value_Optional = True`.
11. **Completion** (`aclida_completion_tests.adb`): after a bare `--opt`, the next word is not a value position.

### 4.3 Requirement statements (each with `meta.decision` citing ADR-0043 D16 and the sub-decision)

* `requirements/llr/llr_8_parse.yaml` **45** (`:889-907`, D16a): replace "requiring exactly one implicit typed value or a non-empty list of them" with "taking one implicit typed value, a list of them, or the empty list ``No_Implicit_Values`` (no implicit value)".
* **46** (`:908-929`, D16 / D10 / D12): restore the sentence removed by `2234d026`: "A bare occurrence of an option declared with no implicit value is a counted occurrence: it binds no value, its state is ``Bare``, its value source is the command line, and it blocks the environment, configuration-provider and default values."
* **32** (`:621-640`, D16a): add "except a bare occurrence of an optional-value option that declares no implicit value, which carries no value and is not checked against the arity".
* **37** (`:730-748`, D16b): "satisfy a required option only by a value from the command line, …" becomes "satisfy a required option only by a command-line occurrence (a bare occurrence included, even when it binds no value), …".
* `requirements/llr/llr_21_command_ir_json_dump.yaml` **21** (REQ-IRJSON-018, `:826-870`, D16d):
  * The IMPLICIT VALUES bullet becomes: "carries ``x-aclida-implicit-value`` whenever the option declares at least one implicit value, even an empty one (``""``); the member is absent when no implicit value is declared".
  * Add an AC for a zero-implicit `--opt` and for `Implicit_Value => ""`.
* `requirements/llr/llr_12_help.yaml` **20**: no text change (D16f). It gains the test of § 4.2 item 8.
* `llr_8_parse.30`, `llr_4_handler_captured_arg_access.6`, `llr_20_shell.3`: no text change. They gain `--@covers` tags.
* HLR: `hlr_2_cli_parsing.8` and `.7`: review only.
* After the text edits, run `gmake migration-check`, and regenerate `docs/requirements-migration-map.md` on drift (as in `2234d026`).
* **CHANGELOG** (`CHANGELOG.md:29-31`):
  * Replace the "not declarable yet" sentence with an `Added` line: "An optional-value option may declare no implicit value (`Implicit_Values => No_Implicit_Values`): a bare occurrence is counted, binds no value, satisfies `Required` and blocks the lower sources (ADR-0043 D16)."
  * Add a `Changed` line: "`x-aclida-implicit-value` is emitted for every declared implicit value, including `""` (D16d)."
  * No `!` or breaking-change marker.

## 5. Lot L3b (after L4; one branch off `main`, e.g. `t3-8/l3b-no-implicit`)

**Prerequisite.** L4 is merged: `Record_Occurrence`, `Consistent_Occurrence`, the private `Option_Result` and the `Mirror` shim. If it is not, stop and report.

**Steps**

1. **Core (I9).** In `aclida-cli-arguments.ads/.adb`:
   * add the `Optional_Value` component;
   * replace `Set_Implicit_Values` with `Set_Optional_Value` (24 calls in the six factory bodies);
   * make `Is_Optional_Value` read the component;
   * update the comments.
2. **Consistency (I10).** `Has_Consistent_Value_Surface` checks the implicit count only when it is non-zero.
3. **Factories (D16a).** Add the `No_Implicit_Values` constant and the C/D clause in the six specs (12 preconditions, § 1.1), with the doc comments.
4. **Arity exemption (R4).** Add `Occurrence_Entry.Bare`, set it at the log-entry aggregate, and skip it in Step 7.6 (b).
5. **Context (D16e, § 3.2).** Add the bare zero-implicit `Record_Occurrence` call through the shim, if L4 did not already add it.
6. **IR (D16d).** In `Emit_Value_Holder`, add `Has_Implicit`; the caller passes `Implicit_Count > 0`. Regenerate the IR dumps and goldens (`libs/docgen/test-data/dumps/`, `libs/docgen/test-data/goldens/`, bbt expectations) and commit any diff.
7. **Tests.** § 4.1 and § 4.2.
8. **Documentation (D16g).**
   * **ADR-0043:** add D16 and D16a–f under § Decisions, L3b under § Consequences, and the zero-implicit row under § Framework alignment (§ 6 below).
   * **ADR-0031:** add an "Amended by ADR-0043 (D16)" header line, and edit the two § 2 bullets ("mandatory"; "every occurrence carries at least one value and the `Option_Arity` minimum always holds") and the IR bullet for D16d.
   * **Elsewhere:** the tech specs (§ 1.4), `docs/guide/reference/api-command.md`, the requirements (§ 4.3) and the CHANGELOG.

**Gate** (re-run by the orchestrator):

* **Build.** `cd libs/cli && alr build`, then the release build (`ACLIDA_BUILD_MODE=release`): zero warnings and messages (`-gnatwe`).
* **Format.** `gmake format` leaves no diff.
* **Tests.**
  * The standard suite: `libs/cli/tests/bin/standard/aclida_cli_tests`.
  * `libs/cli/tests/scripts/run-all-backends.sh` on the five backends, **vss included**.
  * The docgen suite (`libs/docgen/tests`).
* **E2E.** `tools/run_e2e.sh` (`gmake e2e`).
* **i18n.** `tools/i18n_extract/scripts/regen_pot.sh --check`: no new msgid (D16f).
* **Requirements.** `gmake validate-reqs`, `gmake trace-check`, `gmake migration-check`, `gmake check-workflow`.
* **Proof** (review P2): `tools/prove.sh cli -- -k`, then `tools/prove_diff.sh cli`.
  * 0 legality errors (the six constrained specs are SPARK On).
  * NEW 0 against the baseline.
* **Coverage.** No added violations versus `main` on the touched files (`COVERAGE_FILES=aclida-cli-arguments aclida-cli-commands-root_command aclida-cli-command-serialization aclida-cli-types-constrained-strings …`). This is a comparison against `main`, not a green ratchet: KI-048, the ratchet already fails on main.
* **Scripts.** `libs/cli/tests/scripts/check_execution_context.sh` and `check_help_surface.sh` pass.

**Risks to watch.**

* **I9.** If the factory relaxation lands without the stored field, everything compiles and zero-implicit options parse greedily. § 4.2 item 5 guards it.
* **R4.** If the exemption is forgotten, rows 6–8 fail loudly with an arity usage error.
* **IR goldens (D16d).** Any golden that declares `""` changes.

## 6. Framework alignment: bare occurrence with no fallback

| Framework | Declaration | Value seen by user code | Citation |
|---|---|---|---|
| clap 4 | `num_args(0..=1)` without `default_missing_value`; legal (the only minimum rule, `clap/clap_builder/src/builder/debug_asserts.rs:769-776`, concerns `require_equals` with minimum > 1) | **present, no value**: `contains_id` true, `get_one` `None` | `clap/tests/builder/multiple_values.rs:449-468`; arity passes with minimum 0 (`clap/clap_builder/src/parser/parser.rs:1335`); `default_missing_vals` added only when non-empty (`parser.rs:1157-1167`); occurrence started with source `CommandLine` (`parser.rs:1210-1211`, `1524-1529`); help `--option [<opt>]` / `--option[=<opt>]` (`clap/clap_builder/src/builder/arg.rs:4604-4628`, test `:4905-4911`) |
| picocli | `arity = "0..1"` without `fallbackValue` | **empty string** (`DEFAULT_FALLBACK_VALUE = ""`) | `picocli/src/main/java/picocli/CommandLine.java:4115`, `:9992`, `:14286-14292`; docs `picocli/docs/index.adoc:2114-2117`, `:2564-2569` |
| click 8 | `is_flag=False`, no `flag_value`, no default | **`None`** with source `COMMANDLINE` | `click/src/click/core.py:2780-2783`, `:2826-2830`, `:3250-3258`; `click/src/click/parser.py:435-446`; docs `click/docs/options.md:481-489` |
| commander.js | `[value]` without `.preset()` | **`true`** | `commander.js/lib/option.js:16`, `:29`; `commander.js/lib/command.js:684-703`; `commander.js/Readme.md:306-329` |
| cobra / pflag | optional value only through `NoOptDefVal` | not expressible | `cobra/command.go:654-659`, `:691-693` (pflag source not present locally) |
| optparse-applicative | no optional-value option | not expressible | `optparse-applicative/README.md:1006-1017` |

**Majority.** No convention has a majority. Of the four frameworks that can express the feature:

* "present, no value" (clap, click): 2
* `""` (picocli): 1
* `true` (commander): 1

D8, D10, D12 and D16b follow the leading convention, clap's: present, `Required` satisfied by presence, and no bound value. The sentinel shapes collide: `""` with `Empty`, `None` with absent, `true` with the value type. Every framework that accepts the declaration treats it as legal.
