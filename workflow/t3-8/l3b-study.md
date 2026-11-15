# T3-8 L3b study: optional-value options without implicit values (ADR-0043 D16)

* Status: study for a human decision. No production code is changed by this note.
* Base: `main` at `fe3a3ad4` (L1, L2 and L3 merged; L4 not started).
* Decision being prepared: **D16** (`workflow/t3-8/study.md` § H, fifth amendment): an optional-value option may declare **zero** implicit values. The human picks the API shape (§ 3) and answers the open questions (§ 5.1); a Haiku then implements lot L3b from § 4 and § 5.3.
* Line numbers are at `fe3a3ad4`. Framework paths are relative to `existing/frameworks/`.

## 0. Summary

1. **Two rules block zero implicit values today:** the factory preconditions (`Satisfies_Arity (Arity_In, Length (Implicit_Values))` with an `Option_Arity` whose minimum is ≥ 1), and the Step 7.6 per-occurrence arity check, which would reject a bare occurrence that binds nothing.
2. **There is also a hidden coupling, and it is the main risk.** `Is_Optional_Value` is not stored. It is computed as `Implicit_Count > 0` (`aclida-cli-arguments.adb:408-411`). An option declared with zero implicit values would quietly become a value-required option: `--opt next` would consume `next`, `--opt` at the end of argv would fail as a missing value, help would print `--opt <OPT>`, and the IR would say `"required": true`. Every API option below must first store the optional-value fact.
3. **The behaviour of a bare occurrence with no implicit value is already decided** (D1, D8, D10, D12): `State = Bare`, `Source = CLI`, `Is_Set = False`, `Get_Value = ""`, and the environment, provider and default are blocked. L3 already implements it in the binder: `Bind_Implicit_Values` loops zero times, the `CLI` stamp is per occurrence (`root_command.adb:5438-5450`), and the fill guards skip a `CLI` source. Only the declaration surface, the arity check and the context entry are missing.
4. **Recommendation (§ 3): option A.** The existing `Implicit_Values` overloads (C and D) accept an empty vector, spelled with a new per-generic constant `No_Implicit_Values`. The optional-value fact gets its own stored component. The arity type does not change. This adds no overloads and no arity type. The "no implicit value" choice stays an explicit argument: forgetting the parameter is still a compile error. The SPARK `Aclida.CLI.Arity` unit is not touched.

## 1. Inventory: where "at least one implicit value" is enforced or assumed

### 1.1 Declaration time

| # | Location | What it enforces / assumes | Change needed (A / B / C = options of § 3) |
|---|---|---|---|
| I1 | `libs/cli/src/aclida-cli-arity.ads:225` | `type Option_Arity is new Arity with Dynamic_Predicate => Minimum_Required (...) >= 1`. The attached value of one occurrence carries at least one value (FUNC-PARSE-024, `llr_8_parse.30`). | A, B: none. C: a second derived type (§ 3.3). |
| I2 | Strings `aclida-cli-types-constrained-strings.ads`: overloads A `608`, B `662` (pre `648`, `702`: `Satisfies_Arity (Arity_In, 1)`); overloads C `715`, D `767` (pre `755-757`, `807-809`: `Satisfies_Arity (Arity_In, Length (Implicit_Values))`) | With an `Option_Arity` (minimum ≥ 1), an empty `Implicit_Values` always fails the C and D preconditions (`Assertion_Error`, "the number of Implicit_Values must satisfy Arity_In"). Overloads A and B cannot express zero, since `Implicit_Value : T` is mandatory. | A: the C and D clause becomes `Length (Implicit_Values) = 0 or else Satisfies_Arity (...)`. B: new overloads. C: retyped. |
| I3 | Integers `…-integers.ads`: A `507`/pre `547`, B `561`/`601`, C `614`/`654`, D `666`/`706` | Same as I2. | Same as I2. |
| I4 | Floats `…-floats.ads`: A `490`/`530`, B `544`/`584`, C `597`/`637`, D `649`/`689` | Same. | Same. |
| I5 | Fixed point `…-fixed_point.ads`: A `491`/`531`, B `545`/`585`, C `598`/`638`, D `650`/`690` | Same. | Same. |
| I6 | Modular `…-modular.ads`: A `489`/`529`, B `543`/`583`, C `596`/`636`, D `648`/`688` | Same. | Same. |
| I7 | Enumerations `…-enumerations.ads`: A `491`/`531`, B `545`/`585`, C `598`/`638`, D `650`/`690` | Same. Booleans have no optional-value factory (flags, ADR-0031 § 2). There is no file or path family. | Same. |
| I8 | Factory bodies: strings `.adb:2756-2967`, integers `.adb:1118-1329`, floats `.adb:1161-1372`, fixed point `.adb:1123-1334`, modular `.adb:1076-1287`, enumerations `.adb:1463-1674` | Each body builds `Images` and calls `Set_Implicit_Values`. An empty `Implicit_Values` gives an empty `Images`, which **is not** recorded as "optional value" today (see I9). | A: the call becomes `Set_Optional_Value (…, Images)` (I9). B: three new bodies per family. |
| I9 | `aclida-cli-arguments.ads:1108-1120`, `.adb:393-411`; record `aclida-cli-arguments.ads:1589-1591` | **Hidden coupling.** `Set_Implicit_Values` ("A non-empty vector makes the option an optional-value option") and `Is_Optional_Value` = `Implicit_Count > 0`. The record comment reads "empty = the option requires its value". | All options: add a stored component `Optional_Value : Boolean := False` beside `Implicit_Values`. Replace `Set_Implicit_Values` with `Set_Optional_Value (Argument_Instance : in out Option'Class; Implicit : String_Type_Vectors.Vector)`, which sets both. `Is_Optional_Value` returns the component (via the `Option'Class` membership test, `False` for non-options). Update the three comments. |
| I10 | `aclida-cli-arguments.adb:493-522` `Has_Consistent_Value_Surface` (lines `512-519`), used by both `Add_Option` preconditions (`aclida-cli-commands-root_command.ads:717-724`, `779-786`) | For an optional-value option it requires `Satisfies_Arity (Spec, Implicit_Count)`. With zero implicit values it returns `False`, so `Add_Option` raises "the option breaks a delimiter, implicit value or default hint rule". | Check the implicit count only when `Implicit_Count > 0`. Update the doc comment (`arguments.ads:~1170-1184`) and tech spec § 4 row (`docs/tech-specs/option-value-surface.md:265`). |

### 1.2 Run time

| # | Location | Today | With zero implicit values |
|---|---|---|---|
| R1 | Parser: `aclida-cli-parsing-parser.adb:612-650` (`Opt_Def.Optional_Value`); the defs are built at `root_command.adb:3616` (run-time defs), `1513` and `1522` (registry mirror, completion) from `Args.Is_Optional_Value` | The parser does not look at implicit values. A bare occurrence becomes `Make_Option_No_Value`, and the next token is not consumed. | Correct **only if** I9 is fixed. Otherwise the def says `Optional_Value => False`, and the option is parsed greedily (`--opt next` consumes `next`) or fails as a missing value. |
| R2 | Binder: `root_command.adb:5273-5280` `Bind_Implicit_Values` (called at `5434`) | Binds `1 .. Implicit_Count` values through `Bind_One_Value`, which counts each toward the open occurrence (`5157-5158`) and mirrors it into the context (`Mirror`, `5125-5149`). | The loop runs zero times. Nothing is bound and nothing is mirrored. The occurrence log entry keeps `Value_Count = 0`. No vector is indexed (AoRTE: safe). |
| R3 | Binder stamp: `root_command.adb:5438-5450` | One `CLI` stamp and the state per counted occurrence, bare included (D12, L3). | Already correct: `State = Bare`, `Source = CLI`. The fill guards (provider `5795-5803`, option env `5965-5974`, standalone env `5456`, `Apply_Defaults` only when `Unset`) skip the handle. Nothing changes. |
| R4 | Step 7.6 (b), per-occurrence arity: `root_command.adb:7970-8017` | Every surviving occurrence must satisfy `Validate_Arity (Get_Arity, Value_Count)`. | **Blocking.** `Value_Count = 0` against a minimum ≥ 1 gives an arity diagnostic and a usage-error exit, so rows 6–8 cannot pass. Fix (A, B): add `Bare : Boolean` to `Occurrence_Entry` (record at `3851`), set it at `5423-5424` from `not Node.Option_Data.Has_Value`, and skip the check when `Bare and then Args.Implicit_Count (Reg_Arg) = 0`. (C: no change, because the arity allows 0.) |
| R5 | Step 7.6 (c), `Required`: `root_command.adb:8025-8031` (`not Given_On_CLI`) | A bare occurrence counts as `Given_On_CLI` and satisfies `Required` (`Test_AC11_Bare_Occurrence_Satisfies_Required`, `aclida_optional_value_tests.adb:1113`). | A `Required` option with zero implicit values would be satisfied by a bare occurrence that binds nothing. **Open question Q2.** |
| R6 | `Last_Wins` replacement: `root_command.adb:5365-5392` | Validates the replaced values, then `Args.Reset`. | `--opt=a --opt` gives `Reset`, then zero values: `Is_Set = False`, `Get_Value = ""` (D8). Already implemented. `--opt=bad --opt` still validates `bad` (`llr_8_parse.32`). |
| R7 | Context mirror: `Mirror` (`root_command.adb:5125-5149`), called only from `Bind_One_Value`, `Bind_Flag` and the built-in branch | A bare occurrence with implicit values is mirrored once per value. | **No context entry at all.** `Get_Option` reports `Found = False`, against D10 (`Found = True`, `Value = ""`). The D10 entry is planned in L4 (`Record_Occurrence` at the bare branch, study § 8 L4). Calling `Mirror` as it stands is wrong too: it always calls `Opt.Add_Value (Ext_Opt, Value)` (`5144-5146`), so `""` would read as `Empty`. **Ordering question Q5.** |
| R8 | Typed accessors, e.g. `aclida-cli-types-constrained-strings.ads:825` `Has_Value` ("parsed or default"), `:840-841` `Get_Value with Pre => Has_Value` | — | `Has_Value = False` (nothing parsed, default blocked by D12). The typed `Get_Value` is guarded by its `Pre`: a handler must test `Has_Value` / `Is_Set` / `State` first. This is AoRTE by contract, with no new failure mode. The untyped `Args.Get_Value` returns `""` (D8). |
| R9 | Handle contract `State`: `aclida-cli-arguments.ads:750-765` | Postconditions tie `State` to `Source`. | Hold for `(Bare, CLI, not Is_Set)`. The first clause gives `CLI`; the second and third do not apply. No change. |
| R10 | Environment and provider binders | Implicit values never apply (`llr_8_parse.47`, `llr_20_shell` lines `200`, `217`, `412`). | Unchanged. An environment value is always a value. |

### 1.3 Rendering surfaces

| # | Location | Today | With zero implicit values |
|---|---|---|---|
| S1 | Help: `aclida-cli-help-builder.adb:404-418` (`Optional := not Is_Flg and then Args.Is_Optional_Value (Arg)`) | `--color[=<COLOR>]`. The implicit value is never printed (`llr_12_help.20`). | The same `[=<X>]` form, **provided I9 is fixed**. Otherwise it prints `--opt <OPT>`. No new text and no new msgid. |
| S2 | IR dump: `aclida-cli-command-serialization.adb:1307` (`Required => not Args.Is_Optional_Value`), `:1315` (`Implicit => Get_Implicit_Value_As_String`), emitter `:1185-1228` (member emitted only when the text is non-empty, `:1222-1224`) | Holder `"required": false`, `"x-aclida-implicit-value": "always"`; the arity minimum is forced to `Natural'Max (1, Min)`. | `"required": false` (with I9) and no `x-aclida-implicit-value` member. **Collision:** a single declared implicit value `""` (`Implicit_Value => ""`, legal today) also emits no member, so an IR consumer cannot tell "bare binds `""`" from "bare binds nothing". **Open question Q4.** |
| S3 | Docgen: `libs/docgen/src/aclida_docgen-json_reader.adb:1571-1572`, `:1767-1770`; model `aclida_docgen-model.ads:227-241`; man `aclida_docgen-man_renderer.adb:476`, Markdown `aclida_docgen-markdown_renderer.adb:327` | `Value_Optional` comes from `"required": false`; `Implicit_Value` is read but not rendered. | Man and Markdown render `[=<X>]` unchanged. No docgen code change. Only a reader test if Q4 changes the member rule. |
| S4 | Completion: `aclida-cli-completion-engine.adb:101`, `:111` (`Def.Optional_Value`) | A bare optional-value option leaves the next word alone (FUNC-SHELL-020 AC3). | Correct with I9; without it, `--opt <TAB>` would offer values. |
| S5 | `Get_Implicit_Value_As_String` (`arguments.adb:420-436`) | Joins the implicit values. | Zero iterations, returns `""`. The `Wide (Wide'First .. Wide'First)` slice is reached only for `I > 1`. AoRTE: safe. |

### 1.4 Documentation, examples, tests, requirements

* **ADRs.** ADR-0031 § 2 says the implicit value is mandatory ("`Implicit_Value` / `Implicit_Values` (mandatory)", "A bare occurrence binds the implicit value(s), so every occurrence carries at least one value and the `Option_Arity` minimum always holds"), and B3 (no implicit value) is listed as not chosen. ADR-0043 stops at D15. D16 must be recorded (Q7).
* **Tech spec** `docs/tech-specs/option-value-surface.md`: `:178-180` (field comment), `:257-258` (`Set_Implicit_Values`, "`Is_Optional_Value`: option with at least one implicit value"), `:265`, `:321`, `:344`, `:349-362` (overload table, "The implicit parameter has no default, so it cannot be omitted"), `:583` (`"" = not an optional-value option`), `:769`.
* **Tech spec** `docs/tech-specs/command-ir-json-dump.md:83`, `:184`: review only (and Q4).
* **Guide**: `docs/guide/reference/api-command.md` and `api-validation.md` mention optional values. Review them, and add the zero-implicit spelling to the reference page that lists `Create_Optional_Value_Option` (Diátaxis: reference).
* **Backlog** `docs/improvement-backlog.md:728-736`: historical record. No edit.
* **CHANGELOG** `CHANGELOG.md:29-31`: "A bare occurrence of an option without implicit value is not declarable yet; that case is lot L3b (D16)." Replace it with an `Added` line.
* **Examples**: `ls_like/src/ls_flags.ads:83`, `completion_demo/src/completion_demo_handler.ads:74`, `doc_producer_demo/src/doc_producer_demo_args.ads:181` use `Implicit_Value`. None needs a change under A or B. Under C, every one needs its arity retyped.
* **Tests that pin the old rule**: none asserts that an empty `Implicit_Values` is rejected (`aclida_optional_value_tests.adb:521-543`, `Test_AC10_Declaration_Preconditions`, covers the other preconditions). `Test_Consistent_Value_Surface` (`:441-471`) and `Test_Add_Option_Rejects_Inconsistent_Surface` (`:474-490`) keep passing. The L3 matrix (`aclida_value_state_tests.adb`) has rows 4, 5, 8 (with implicit), 11 (`With_Implicit_Last_Wins`, `:382-405`) and no row 6 or 7.
* **Requirements**, as text today:
  * `requirements/llr/llr_8_parse.yaml` **45** (`:889-907`): "requiring exactly one implicit typed value or a non-empty list of them". Must change.
  * **46** (`:908-929`): the zero-implicit sentence was removed in `2234d026` and must come back (§ 4.3).
  * **32** (`:621-640`): "validate the per-occurrence arity of every option occurrence". Needs the bare zero-implicit exemption (R4).
  * **30** (`:580-598`): the `Option_Arity` minimum is ≥ 1. Unchanged under A and B; changed under C.
  * **47**: unchanged.
  * `requirements/llr/llr_21_command_ir_json_dump.yaml` **21** (REQ-IRJSON-018, `:826-870`): "IMPLICIT VALUES: that holder carries `x-aclida-implicit-value`". Must say when the member is absent (Q4).
  * `requirements/llr/llr_12_help.yaml` **20** (`:500-520`): unchanged text. A new test covers it.
  * `requirements/llr/llr_4_handler_captured_arg_access.yaml` **6** (`:86-95`) and `requirements/llr/llr_20_shell.yaml` **3** (`:58-80`, "bare or valued"): already worded for this case. They only gain `--@covers` tags.

## 2. Semantics: today and with zero implicit values

### 2.1 A bare occurrence today (implicit values declared)

Parser `parser.adb:638-650` (bare: `Make_Option_No_Value`, next token untouched) → binder `5434` `Bind_Implicit_Values` → `Bind_One_Value` per implicit value (counted, converted, mirrored) → stamp `CLI`, `State = Bare` (`5438-5450`) → Step 7.6 arity on `Value_Count = Implicit_Count` (passes, by the factory precondition).

### 2.2 End-to-end with zero implicit values (after L3b)

```mermaid
flowchart TD
    A["argv: --opt (no attached value)"] --> B{"Opt_Def.Optional_Value<br/>(stored fact, I9)"}
    B -- "False (today, coupling bug)" --> X["parsed as value-required:<br/>consumes next word or missing-value error"]
    B -- True --> C["AST: Make_Option_No_Value<br/>next word untouched"]
    C --> D["Bind_Implicit_Values: 0 iterations<br/>nothing bound, Value_Count = 0"]
    D --> E["stamp Source = CLI, State = Bare<br/>(L3, root_command.adb:5438-5450)"]
    E --> F["env / provider / default skipped<br/>(guards test Source = Unset)"]
    F --> G{"Step 7.6 per-occurrence arity"}
    G -- "no exemption (today)" --> Y["arity diagnostic, usage error"]
    G -- "Bare and Implicit_Count = 0 exempt (R4)" --> H["handler runs"]
```

| Surface | Result with zero implicit values (A or B, I9 + R4 fixed) |
|---|---|
| Handle | `State = Bare`, `Get_Value_Source = CLI`, `Is_Set = False`, untyped `Get_Value = ""`, typed `Has_Value = False` (typed `Get_Value` is guarded by its `Pre`), `Value_Count = 0`. |
| `Last_Wins` `--opt a --opt` | Same as above; `a` is gone (D8); environment not applied (D12). |
| `Repeatable` `--opt --opt=a` | `State = Bare` (first occurrence decides, D1), `Is_Set = True`, values `[a]`, `CLI`. `--opt=a --opt`: `Given`, `[a]`. The bare occurrence contributes no value (Q3). |
| `Single` `--opt --opt` | Repeat error, unchanged. |
| Context | Depends on Q5. As of `fe3a3ad4`: no entry (`Found = False`). D10 target: `Found = True`, `Value = ""`. |
| Help | `--opt[=<OPT>]` / `-o, --opt[=<OPT>]` / `-o[=<VALUE>]`, as with implicit values. |
| IR | Holder `"required": false`, arity as declared (minimum ≥ 1), no `x-aclida-implicit-value` (Q4). |
| Docgen man / Markdown | `[=<X>]`, unchanged. |
| Completion | `--opt <TAB>` is not a value position. Values are offered only after `--opt=`. |
| Diagnostics | None for the bare occurrence (with R4). An attached value is still checked against the arity (`--pair=a` with `Exactly (2)` still fails). |

### 2.3 AoRTE check

* No vector is read through an empty implicit vector. `Get_Implicit_Value` (`Pre => Index <= Implicit_Count`) is called only inside `1 .. Implicit_Count` loops (`5276-5278`, `arguments.adb:432-433`). `Get_Implicit_Value_As_String` slices the delimiter only for `I > 1`.
* Nothing raises at run time in the binder or the renderers. The things that **would** go wrong without L3b are declaration-time assertions (I2–I7 preconditions, I10 `Add_Option` precondition), the silent re-classification (I9) and a false usage error (R4). None of them is a run-time exception on caller data at parse time.
* The typed `Get_Value` keeps `Pre => Has_Value`. A handler that reads a bare zero-implicit option without testing first fails that precondition. This is the existing contract (an absent option without a default behaves the same), so no new obligation is added.

## 3. API options

All three options share the same **common core**, which is not optional:

* **I9**: stored `Optional_Value` component, `Set_Optional_Value`, and `Is_Optional_Value` reads the component.
* **I10**: `Has_Consistent_Value_Surface` checks the implicit count only when it is non-zero (A, B).
* **R4**: Step 7.6 exemption for a bare occurrence without implicit values (A, B).
* **R7**: the context entry, per Q5.

The options differ only in how a declaration says "no implicit value".

### 3.1 Option A (recommended): an explicitly empty `Implicit_Values`, named `No_Implicit_Values`

```ada
--  Each typed generic (strings, integers, floats, fixed point, modular,
--  enumerations), next to Value_Vector:
--  An empty implicit value list: a bare occurrence binds no value
--  (ADR-0043 D16).
No_Implicit_Values : constant Value_Vector := Value_Vectors.Empty_Vector;

--  Overloads C and D keep their signatures; only one clause changes:
       and then (Value_Vectors.Length (Implicit_Values) = 0
                 or else Aclida.CLI.Arity.Satisfies_Arity
                           (Arity_In, Natural (Value_Vectors.Length (Implicit_Values)))
                 or else raise Ada.Assertions.Assertion_Error
                           with "Create_Optional_Value_Option: the number of Implicit_Values must satisfy Arity_In"
                                & " (or give No_Implicit_Values)")
```

Call site: `Str_Args.Create_Optional_Value_Option (Long_Name => +"opt", Implicit_Values => Str_Args.No_Implicit_Values)`, or with `Defaults => …` (overload D).

* **Legal arities.** Unchanged: every `Option_Arity` (minimum ≥ 1). The arity bounds only an attached value. `Exactly (1)` (default), `One_Plus`/`In_Range (1, N)`/`Exactly (N)` with `Delimiters`. A bare occurrence carries 0 values and is exempt (R4).
* **Contracts.** One disjunct added in 24 preconditions (6 families × overloads C and D, both in spec and doc comment). The preconditions stay plain expressions over `Length`/`Satisfies_Arity`, as in today's SPARK specs.
* **Migration.** None for existing callers. New callers only.
* **Help, IR, completion.** As § 2.2.
* **Framework alignment.** "No fallback declared" is the clap (`num_args(0..=1)` without `default_missing_value`) and picocli (`arity = "0..1"` without `fallbackValue`) shape. Aclida spells the absence explicitly, because ADR-0031 made the implicit parameter mandatory so that it cannot be forgotten.
* **Proof impact.** The six constrained specs are `SPARK_Mode => On` (`strings.ads:90`, `integers.ads:67`, `floats.ads:61`, `fixed_point.ads:62`, `modular.ads:60`, `enumerations.ads:60`). The changed preconditions must keep 0 legality errors. The new constant is a SPARK-legal expression of the formal vector (`Value_Vectors.Empty_Vector` is already used in tests). `Aclida.CLI.Arity` (SPARK) is not touched. `aclida-cli-arguments` and `root_command` are not SPARK. Expected `prove_diff`: NEW 0.
* **Cost.** About 6 constants, 24 precondition clauses, the core (I9, I10, R4, R7) and the tests. No new subprogram bodies.
* **Risk.** A run-time-computed vector that happens to be empty now declares "no implicit value" instead of failing the precondition. This is mitigated by the named constant in examples, docs and tests, and the case is rare (implicit values are almost always literals).

### 3.2 Option B: dedicated overloads without an implicit parameter

Three new overloads per family (E, F, G), the same as A to D minus the implicit parameter:

```ada
--  Overload E: no implicit value, no default (optional Default_Hint).
function Create_Optional_Value_Option
  (Long_Name  : String_Type := Empty_String;
   ...                                   --  as overload A, without Implicit_Value
   Default_Hint : Aclida.CLI.Arguments.Hint_Text := Aclida.CLI.Arguments.No_Hint) return Argument_Access
with Pre => <name> and then <delimiter rules> and then <Required / hint rule>;
--  Overload F: as E with Default : T (no hint).
--  Overload G: as E with Defaults : Value_Vector (no hint).
```

* **Overload resolution.** Overloads A–D each need `Implicit_Value` or `Implicit_Values`, so E is the only one with no mandatory parameter beyond the name. F (only `Default`) and G (only `Defaults`) are disjoint from B and D. No ambiguity.
* **Legal arities, help, IR, completion, proof.** As A. C and D keep the non-empty rule.
* **Migration.** None.
* **Cost.** 18 new specs with preconditions and 18 new bodies (copies of A/B/D without `Images`, calling `Set_Optional_Value (…, Empty)`), plus the core. The table in the tech spec grows from 4 to 7 rows.
* **Risk.** It removes the ADR-0031 safeguard. A caller who forgets `Implicit_Value => …` now compiles and silently gets a zero-implicit option. A variant **B′** adds a mandatory marker parameter of a distinct type (`No_Implicit : Args.No_Implicit_Marker`, a one-literal enumeration) to E, F and G. That restores the safeguard at the same overload cost.
* **Alignment.** It reads closest to "omit the fallback" (clap, picocli, commander).

### 3.3 Option C: arity-based (minimum 0 for optional-value options)

* **Shape.** A second derived type in `Aclida.CLI.Arity`, declared after the positional-only constructors so that it inherits `Optional` and `At_Most`:
  `type Optional_Value_Arity is new Arity with Dynamic_Predicate => Maximum_Allowed (Arity (Optional_Value_Arity)) >= 1;`
  The `Arity_In` of the 24 optional-value overloads is retyped to it. The precondition becomes "`Minimum_Required (Arity_In) = 0` if and only if no implicit value is declared". Overload C/D accepts the empty list only with minimum 0, and overloads A/B need minimum ≥ 1.
* **Legal arities.** `Optional` (0..1), `In_Range (0, N)` and `At_Most (N)` with delimiters, plus every arity legal today.
* **Contracts / proof.** It changes the SPARK `Aclida.CLI.Arity` unit (new type and predicate, inherited primitives); expect proof work and new ambiguity qualifications like the 29 test sites of ADR-0031 § 1.
* **Migration.** Every existing `Create_Optional_Value_Option` call that passes `Arity_In => Args.One_Plus`/`Ari.Exactly (2)` gets a type error (the re-exports return `Option_Arity`), which means new re-exports or qualifications. `Single_Value_Arity` needs a twin.
* **Rendering.**
  * The IR holder arity minimum becomes 0 (`serialization.adb:1310`, `Natural'Max (1, Min)`).
  * REQ-IRJSON-018 "minimum >= 1" and `llr_8_parse.30` change.
  * The docgen reader must accept minimum 0.
* **Step 7.6.** No exemption needed: 0 values satisfy minimum 0.
* **Alignment.** The literal clap `num_args(0..=1)` / picocli `arity = "0..1"` model.
* **Risk.** Two ways of saying "optional": the factory name and the arity minimum. It also reopens the KI-008 reasoning that ADR-0031 closed.

### 3.4 Comparison

| Criterion | A (empty list + constant) | B (overloads E–G) / B′ | C (arity minimum 0) |
|---|---|---|---|
| New public subprograms | 0 (6 constants) | 18 | 0 (new type + re-exports) |
| Forgetting the implicit value compiles | No | Yes (B) / No (B′) | No (the arity must be changed explicitly) |
| SPARK units touched | 6 constrained specs (preconditions) | 6 constrained specs (new specs) | 6 specs + `Aclida.CLI.Arity` |
| Migration of existing calls | None | None | Every call with a non-default `Arity_In` |
| Step 7.6 exemption needed | Yes | Yes | No |
| IR arity minimum | ≥ 1 (unchanged) | ≥ 1 | 0 possible (REQ change) |
| Requirements touched | 8.45, 8.46, 8.32, IRJSON-018 | same | same + 8.30 + IRJSON-018 arity |
| Framework idiom | clap/picocli "no fallback", spelled explicitly | "omit the fallback" | clap/picocli arity `0..1` |

**Recommendation: A.** It is the smallest change that keeps every ADR-0031 safeguard: the type-level arity minimum, the mandatory implicit parameter, and the compile errors on positional-only arities. "No implicit value" stays an explicit argument. The SPARK arity unit is untouched. If the human prefers the declaration's shape to carry the intent, B′ is the second choice; B without the marker is not recommended.

## 4. Tests and requirements

All rows run on the five backends and use the `Assert_Contract` helper of `aclida_value_state_tests.adb` (the § 4 A1 contract). The fixtures assume option A; under B, replace `Implicit_Values => No_Implicit_Values` with overload E/F/G.

### 4.1 State × Source matrix (`libs/cli/tests/src/aclida_value_state_tests.adb`)

New fixtures next to `With_Implicit` (`:109-121`): `Without_Implicit`, `Without_Implicit_And_Default` (overload D, `Defaults => ["d"]`), and `Without_Implicit_Last_Wins`.

| Row | Argv / setup | Expected | `--@covers` |
|---|---|---|---|
| 6 `Test_Row06_Bare_No_Implicit_Cli` | `--opt` | exit success; `Bare`, `CLI`, not `Is_Set`, `Args.Get_Value = ""`, typed `Has_Value = False`; no arity diagnostic | `llr_4_handler_captured_arg_access.6`, `llr_8_parse.46`, `llr_8_parse.32` |
| 7 `Test_Row07_Bare_No_Implicit_Environment` | `--opt`, env `APP_OPT=e` | `Bare`, `CLI`, not `Is_Set`; `e` not bound | `llr_20_shell.3`, `llr_8_parse.46` |
| 8 `Test_Row08b_Bare_No_Implicit_Default` (keep the L3 `Test_Row08_Bare_Implicit_Default`) | `--opt`, `Defaults => ["d"]` | `Bare`, `CLI`, not `Is_Set`; default not bound | `llr_8_parse.47`, `llr_20_shell.3` |
| 8c `Test_Row08c_Bare_No_Implicit_Provider` | `--opt`, provider spy answering `v` | provider not consulted (spy count 0) or its value not bound; `Bare`, `CLI` | `llr_20_shell.3` |
| 11d (inside `Test_Row11_Last_Wins_States` or a new routine) | `Without_Implicit_Last_Wins`, env set, `--opt=a --opt` | `Bare`, `CLI`, not `Is_Set`, `Get_Value = ""`, env not applied (D8, D12) | `llr_8_parse.34`, `llr_8_parse.46`, `llr_20_shell.3` |
| 12b | `Repeatable` without implicit: `--opt --opt=a`, then `--opt=a --opt` | first: `Bare`, `Is_Set`, values `[a]`; second: `Given`, `[a]` (subject to Q3) | `llr_8_parse.33`, `llr_4_handler_captured_arg_access.6` |
| 12c | `Single` without implicit: `--opt --opt` | repeat error (unchanged) | `llr_8_parse.33` |
| Ctx (per Q5) | `--opt` | `Get_Option (Ctx, <captured>)`: `Found = True`, `Value = ""` (L4 rewrites it to `On_Command_Line`/`not Has_Bound_Value`) | D10 statement of L4 |

### 4.2 Declaration, parsing and rendering (`libs/cli/tests/src/aclida_optional_value_tests.adb` unless noted)

1. **Accepted declarations**, extending `Test_String_Overloads_Declare` (`:265`), `Test_Enumeration_Overloads_Declare` (`:314`) and `Test_Numeric_Generics_Declare` (`:357`). For each of the six families, overloads C and D with `No_Implicit_Values` do not raise and give `Is_Optional_Value = True`, `Implicit_Count = 0`, `Has_Consistent_Value_Surface = True`.
2. **Accepted with delimiters**: `Arity_In => Exactly (2)`, `Delimiters => ","`, no implicit value: accepted, because the arity bounds only the attached value.
3. **Still rejected** (`Test_AC10_Declaration_Preconditions`, `:521`): `Exactly (2)` without delimiters still raises; `Exactly (2)` with one implicit value still raises; two implicit values with `Exactly (3)` still raises (control that A only relaxes the zero case).
4. **`Add_Option`** accepts a zero-implicit option (I10), and `Set_Arity (Exactly (3))` with delimiters keeps it consistent.
5. **Parser**: `--opt next` leaves `next` as an operand (analogue of `Test_AC4_No_Greedy_Capture`, `:904`); `--opt` at the end of argv is not a missing value; `-o` in a short cluster still takes the rest of the cluster as an attached value (`Test_AC5_Short_Clusters`, `:935`).
6. **Arity**: `--pair=a` (`Exactly (2)`, `,`, no implicit value) still reports the arity diagnostic, and `--pair` does not.
7. **Help** (`aclida_help_layout_tests.adb`): `--opt[=<OPT>]`, `-o, --opt[=<OPT>]` and short-only `-o[=<VALUE>]` for a zero-implicit option. `--@covers llr_12_help.20`.
8. **IR** (`aclida_command_serialization_tests.adb`): holder `"required": false`, no `x-aclida-implicit-value`, arity minimum 1. `--@covers llr_21_command_ir_json_dump.21`. If Q4 is answered (i), also: `Implicit_Value => ""` emits `"x-aclida-implicit-value": ""`, plus a docgen reader test (`libs/docgen/tests/src/aclida_docgen_json_reader_tests.adb`).
9. **Completion** (`aclida_completion_tests.adb`): after a bare `--opt`, the next word is not a value position. `--@covers` the FUNC-SHELL-020 AC3 statement.
10. **Coupling regression (I9)**: a zero-implicit option is recognised as optional-value by `Is_Optional_Value`, by the parser def (`Def_Option … Optional_Value`) and by help. This is the bug test the user instructions ask for.

### 4.3 Requirement statements (each with `meta.decision` citing ADR-0043 D16)

* `requirements/llr/llr_8_parse.yaml` **45**: replace "requiring exactly one implicit typed value or a non-empty list of them" with "taking one implicit typed value, a list of them, or the empty list ``No_Implicit_Values`` (no implicit value)". Under B: "… or no implicit value through the overloads without an implicit parameter".
* **46**: restore the sentence removed by `2234d026`: "A bare occurrence of an option declared with no implicit value is a counted occurrence: it binds no value, its state is ``Bare``, its value source is the command line, and it blocks the environment, configuration-provider and default values." Decision: "ADR-0043 D16 (restores the L3 sentence; D8, D10, D12)".
* **32**: add "except a bare occurrence of an optional-value option that declares no implicit value, which carries no value and is not checked against the arity".
* **30**: unchanged under A/B; under C it is rewritten (minimum 0 for optional-value options).
* `requirements/llr/llr_21_command_ir_json_dump.yaml` **21** (REQ-IRJSON-018): the IMPLICIT VALUES bullet gains "absent when the option declares no implicit value", plus an AC with a zero-implicit `--opt`. Q4 decides the `""` case.
* No HLR text change: `hlr_2_cli_parsing.8` is parent of 45–47. Review only.
* After the text edits, run `gmake migration-check` and regenerate `docs/requirements-migration-map.md` if it reports drift. L3 did this in `2234d026`.
* **ADR**: per Q7.
* **CHANGELOG**: replace the "not declarable yet" sentence (`CHANGELOG.md:29-31`) with an `Added` line: "An optional-value option may declare no implicit value (`Implicit_Values => No_Implicit_Values`): a bare occurrence is counted, binds no value and blocks the lower sources (ADR-0043 D16)." No `!` or breaking-change marker.

## 5. Open questions, risks, implementation lot

### 5.1 Open behaviour questions for the human

* **Q1 (API shape).** A (recommended), B′, B or C (§ 3).
* **Q2 (`Required`).** Does a bare occurrence that binds nothing satisfy `Required => True`?
  * (i) Yes: presence satisfies it, as today for a bare occurrence with implicit values (`Test_AC11`) and as clap's `required` (presence) does.
  * (ii) Reject `Required => True` with zero implicit values at declaration (a new precondition clause).
  * (iii) Report a missing value at run time.

  The note does not decide this.
* **Q3 (`Repeatable` mix).** Confirm that a bare zero-implicit occurrence contributes no value to the collected values (`--opt --opt=a` → `[a]`, `State = Bare` by D1), and does not add a `""` placeholder.
* **Q4 (IR collision).** A single implicit value `""` and "no implicit value" both emit no `x-aclida-implicit-value`. Choose one:
  * (i) Emit the member whenever at least one implicit value is declared (even `""`), so that absent means none. REQ-IRJSON-018 changes, and the goldens change only if a fixture declares `""`.
  * (ii) Keep the rule and accept the collision.
* **Q5 (context entry and lot order, D10).** As of `fe3a3ad4`, a bare zero-implicit occurrence leaves no context entry, so `Found = False`. Choose one:
  * (i) L3b lands before L4 and gives the `Mirror` shim a `With_Value : Boolean := True` parameter. The bare branch calls it with `False`, which runs `Set_Present` with no `Add_Value`, so D10 holds at once. L4 then replaces it with `Record_Occurrence`. This is the recommended choice: a three-line shim change, and L4's planned "new bare-occurrence entry" becomes testable.
  * (ii) L3b lands after L4 and uses L4's bare-site `Record_Occurrence` directly.
* **Q6 (help text).** Confirm that nothing extra is printed for a zero-implicit option (ADR-0031: the description says what the bare option means). No annotation and no new msgid.
* **Q7 (ADR vehicle).** Choose one:
  * Record D16 in ADR-0043 (new "Optional value without implicit value" decision under § Decisions, lot L3b in § Consequences) and mark ADR-0031 § 2 "Amended by ADR-0043 (D16)", editing its two "mandatory / at least one value" bullets. Recommended.
  * Write a new ADR.

### 5.2 Risks

* **The I9 coupling** is the most likely miss. The parser, help, IR and completion all read `Is_Optional_Value`. If the factory relaxation lands without the stored component, everything compiles, and zero-implicit options parse greedily. Test 4.2 item 10 guards it.
* **R4 forgotten**: rows 6–8 fail with an arity usage error, not silently. That is easy to diagnose.
* **The `Mirror` value bug (R7)**: reusing `Mirror` unchanged records `""` as a value (`Empty`, not `Bare`).
* **Option A**: a computed empty vector changes meaning (§ 3.1).
* **Coverage**: KI-048. The ratchet already fails on main (stale baseline), so the coverage gate is "no added violations versus main on the touched files", not a green `check-coverage`.

### 5.3 Proposed lot L3b (option A; one commit series on `t3-8/l3b-…` off `main`)

1. **Core (I9).** `aclida-cli-arguments.ads/.adb`: the `Optional_Value` component, `Set_Optional_Value` replacing `Set_Implicit_Values` (all 24 callers in the six `.adb` factories), `Is_Optional_Value` reading the component, and the comments.
2. **Consistency (I10).** `Has_Consistent_Value_Surface` checks the implicit count only when it is non-zero.
3. **Factories.** The `No_Implicit_Values` constant and the C/D precondition clause in the six specs (lines § 1.1), with the doc comments ("Implicit_Value(s) … (mandatory)" becomes "… `No_Implicit_Values` for none").
4. **Binder.**
   * `root_command.adb`: `Occurrence_Entry.Bare` and the Step 7.6 (b) exemption (R4).
   * Per Q5 (i): `Mirror (…, With_Value => False)` at the bare branch when `Implicit_Count = 0`.
   * Per Q2: the `Required` rule.
5. **IR (Q4 i only).** The `serialization.adb:1222` condition becomes "implicit count > 0", which needs the count passed to `Emit_Value_Holder`.
6. **Tests.** § 4.1 and § 4.2.
7. **Requirements, ADR, tech spec, guide reference, CHANGELOG.** § 1.4 and § 4.3.

Example change: none required. Any new example option must be added to the docgen and e2e expectations.

**Gate** (re-run by the orchestrator):

* **Build.** `cd libs/cli && alr build` and `alr build -- --release` (or the project's release mode), with zero warnings or messages (`-gnatwe`).
* **Format.** `gmake format` leaves no diff.
* **Tests.**
  * The standard suite: `libs/cli/tests/bin/standard/aclida_cli_tests`.
  * `libs/cli/tests/scripts/run-all-backends.sh` on the five backends, **vss included**.
  * The docgen suite if Q4 (i).
* **E2E and i18n.**
  * `tools/run_e2e.sh` (`gmake e2e`).
  * `tools/i18n_extract/scripts/regen_pot.sh --check`: no new msgid is expected.
* **Requirements.** `gmake validate-reqs`, `gmake trace-check`, `gmake migration-check`, `gmake check-workflow`.
* **Proof.**
  * `gmake prove CRATE=cli`: 0 legality errors (the six constrained specs are SPARK On).
  * `gmake prove-diff CRATE=cli`: NEW 0.
* **Coverage.** No added violations versus `main` on the touched files (`COVERAGE_FILES=aclida-cli-arguments aclida-cli-commands-root_command aclida-cli-types-constrained-strings …`). This is a comparison against `main`, not a green ratchet (KI-048).
* **Scripts.** `libs/cli/tests/scripts/check_execution_context.sh` and `check_help_surface.sh` still pass.

## 6. Framework alignment: bare occurrence with no fallback

| Framework | Declaration | Value seen by user code | Citation |
|---|---|---|---|
| clap 4 | `num_args(0..=1)` without `default_missing_value`; legal (the only minimum rule, `clap/clap_builder/src/builder/debug_asserts.rs:769-776`, concerns `require_equals` with minimum > 1) | **present, no value**: `contains_id` true, `get_one` `None` | `clap/tests/builder/multiple_values.rs:449-468`; arity check passes with minimum 0 (`clap/clap_builder/src/parser/parser.rs:1335`); `default_missing_vals` added only when non-empty (`parser.rs:1157-1167`); occurrence started with source `CommandLine` (`parser.rs:1210-1211`, `1524-1529`); help `--option [<opt>]` / `--option[=<opt>]` (`clap/clap_builder/src/builder/arg.rs:4604-4628`, test `:4905-4911`) |
| picocli | `arity = "0..1"` without `fallbackValue` | **empty string** (`DEFAULT_FALLBACK_VALUE = ""`) | `picocli/src/main/java/picocli/CommandLine.java:4115`, `:9992`, `:14286-14292`; docs `picocli/docs/index.adoc:2114-2117`, `:2564-2569` |
| click 8 | `is_flag=False`, no `flag_value`, no default | **`None`** with source `COMMANDLINE` (indistinguishable from absent without `get_parameter_source`) | `click/src/click/core.py:2780-2783`, `:2826-2830`, `:3250-3258`; `click/src/click/parser.py:435-446`; docs `click/docs/options.md:481-489` (the subagent ran this on the local source: exit 0, value `None`) |
| commander.js | `[value]` without `.preset()` | **`true`** | `commander.js/lib/option.js:16`, `:29`; `commander.js/lib/command.js:684-703`; `commander.js/Readme.md:306-329` |
| cobra / pflag | optional value only through `NoOptDefVal` | not expressible | `cobra/command.go:654-659`, `:691-693` (pflag source not present locally; not cited) |
| optparse-applicative | no optional-value option | not expressible ("can lead to an ambiguous parse") | `optparse-applicative/README.md:1006-1017` |

**Majority.** No convention has a majority. Of the four frameworks that can express the feature:

* "present, no value" (clap `None`, click `None`): 2
* empty string (picocli): 1
* `true` (commander): 1

The two remaining frameworks cannot express it. D8, D10 and D12 follow the leading convention, clap's: present (`State = Bare`, context `Found = True`), with no bound value (`Is_Set = False`), and no sentinel. The sentinel shapes collide: picocli's `""` with `Empty`, click's `None` with absent, commander's `true` with the value type. Every framework that accepts the declaration treats it as legal with no assertion, which supports D16.
