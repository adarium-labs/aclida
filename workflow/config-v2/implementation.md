# config-v2: implementation blueprint (plan task)

Feature slug `config-v2`, branch `track2/config-v2`, plan base `973c943`.

Inputs:
- the tech spec `docs/tech-specs/config-v2.md` (cited as "TS §n");
- ADR-0037 (accepted);
- the human answers A1–A6 (design gate) and A8 (LLR gate) in `questions.md`;
- the LLRs: `llr_19_config` .1–.14, `llr_9_val.5`, `llr_15_diagnostics.8`,
  `llr_16_i18n` .4/.6/.7, `llr_12_help` .15/.22/.27, `llr_13_help_topics.6`;
- the parent HLR `hlr_6_cli_env_config.3`.

**Line numbers are those of `973c943`.** The orchestrator merges `track2/w2-integration`
into this branch before `ads` (§2.1), so every line can move. Re-locate each site by
symbol name, never by line. Every downstream agent reads §0 (decisions), §1 (map), §2
(ordering, ownership, rebase) and its own section. It does not take another task's
section as instructions.

Pi / omp agents: use Serena (symbols overview, `find_symbol`, references, symbol edits,
diagnostics) for every Ada lookup and edit.

---

## 0. Decisions taken by this plan (binding on the downstream tasks)

These choices stay within the tech spec. Each closes an implementation question the
spec left open. **P3 and P5 are the two the orchestrator should show the human at the
`ads` checkpoint.**

| # | Decision | Why |
|---|---|---|
| P1 | **Chain:** ads → test-generation → example → implementation → **prove** → validate → review. Prove **is** in the chain: A8 approved the two proof obligations (llr_19_config.8 `Suggest_*` Post, llr_16_i18n.7 `Compose_Identity`). Acceptance is the per-unit KI-039 comparison of §7, because `gmake prove` on `libs/cli` is red today. Optional `coverage` is not in the chain. | A8, KI-039 |
| P2 | **String handling changes: YES.** This means `Compose_Identity` (token scan through `To_Wide_Wide_String`), the literal msgids that replace the 29 functions, and the template literals of the annotation translator branch. The implementation gate runs `run-all-backends.sh uxstring wide_wide_string`. The validate gate runs **all five** back ends, because `run-all-backends.sh` also runs `check_help_surface.sh`, the 8 KiB probe, on every back end. | TS §4.6, AGENTS.md |
| P3 | **Observation channel for help styles: route (b), realised without a hook.** `Build_Help_Document` snapshots the terminal capabilities into the IR (`Help_Document_IR.Caps`) together with `Layout` and `Styles`. The builder, renderer, list layout and the builder's arity call then style with `IR.Caps`, never with a fresh `Termicap.Capabilities.Get`. The public `Build_Help_Document` passes `Termicap.Capabilities.Get`. A **private** builder procedure `Build_Help_Document_With_Capabilities` takes the capabilities explicitly, and the test-project seam `Aclida.CLI.Help.Builder.Test_Seam` calls it (§3.12). There is no package-level state and no flag. In shipped behaviour this is byte-identical, because `Termicap.Capabilities.Get` is a per-stream cache that returns the same record on every call: one read per document equals today's 5–6 reads. **Rejected:** (a) alone, because `Styles_Of` proves only the snapshot, and `Render_Section` strips ANSI (`renderer.adb:1337-1344`), so no span-to-role mapping is observable. A `Termicap.Override.Scoped_Override`, because the cache freezes the colour level at the first `Get` (`termicap-capabilities.ads:163-178`), so an override set later in the test run has no effect. | TS §7 "observation channel" |
| P4 | **One nesting step = `Layout.Indent`.** Today's hard-coded nested offsets become multiples of the indent. That covers the entries under a titled category (`Entry_Indent := (if Has_Title then 4 else 2)`, `renderer.adb:1182`), the category title prefix `"  "` (`:1185`), the category description wrap indent (`:1191`) and `Render_Detailed_Block`'s `Indent + 2` (`:470`). They become `2 × Indent` / `Indent` / `Indent` / `Indent + Indent`, which is byte-identical at the default 2. The two-space separator between joined annotations (`Join_Non_Deprecated_Annotations`, `:412`) is **not** a column gap and stays a literal. | llr_19_config.3 "every two-column row indent and annotation indent" |
| P5 | **Built-in long names before `Run`.** The built-in flag objects exist only after `Setup_Builtin_Flags` (`root_command.adb:897-913`, called by `Run`), but `Generate_Help` may be called before `Run`. So `Root_Command` gains `Builtin_Help_Long_Name (Root)` / `Builtin_Version_Long_Name (Root)`, the same idiom as the existing `Builtin_Help_Short_Name` (`.ads:466`). Each returns `Args.Get_Long_Name (Get_Help_Flag (Root))` when the flag exists. Otherwise it returns the long name of the flag `Setup_Builtin_Flags` would create, taken from one body constant shared with the four `Create_*_Flag*` factories. The builder calls only these two functions. After `Run`, the rendered name **is** the flag object's name (llr_19_config.11). Before `Run`, it is the name the factories will give it. | llr_19_config.11, A2 |
| P6 | **The suggestion result is exactly the kept candidates.** `Suggest_*` returns `Suggestion_Array` indexed `1 .. N`, with `N ≤ Policy.Max_Count` and every element kept. That makes the counting helper redundant, and its name **collides** with the LLR's subtype `Suggestion_Count`: a subtype and a function cannot share an identifier in one declarative region. Therefore the function `Suggestions.Suggestion_Count` and the body helper `Count_Valid` are **deleted**. Callers use `'Length`: `errors.adb:315,338`, `root_command.adb:507,5847`, and the tests listed in §4.3. `Has_Suggestions` becomes `Suggestions'Length > 0`, and `Best_Suggestion` becomes the first element or `No_Suggestion`, both expression functions in the spec. | llr_19_config.8, legality |
| P7 | **`Suggestions` internals.** The working buffer is `Suggestion_Array (1 .. Suggestion_Count'Last)` (16), local, never caller-sized. `Insert_Sorted` takes `Max_Distance` as a parameter (no package constant). `Policy.Max_Distance = 0` returns the empty array before any distance is computed, because the LLR says 0 yields no suggestion, even for an exact match. The length pre-filter in `Edit_Distance` (`abs (L_Len - R_Len) > Max_Distance → Natural'Last`) uses `Suggestion_Distance'Last` (8). No policy can keep a candidate beyond 8, and `Edit_Distance` has no policy parameter. The distance generic is instantiated with `Max_Length => Aclida_Cli_Config.Max_Suggestion_Input_Length`. | TS §3.3, §4.1 |
| P8 | **`Errors` keeps the default policy and its storage of 3.** `Unknown_Command_Error` / `Unknown_Option_Error` call `Suggest_*` with `Sug.Default_Suggestion_Policy`. `Max_Error_Suggestions : constant := Aclida.Defaults.Default_Max_Suggestions;` (static), so `CLI_Error` does **not** grow. It is collected by value in bounded aggregates (stack, KI-009 / KI-037). The Post `'Length ≤ Max_Count = 3` makes the copy loop provably in range. Per-root policy applies on the `Run` path (llr_19_config.8 names "the root command"); the standalone `Errors` factories have no root, like `Format_Error_Color` (A6 rule). `Errors.Max_Display_Suggestions` / `Max_Error_Length` / `Max_Substitutions` are deleted. `Build_Suggestions_Buffer` shows the `Suggestion_Count` entries it is given. | TS §3.3, AoRTE |
| P9 | **Snapshot point.** `Build_Help_Document` sets `IR.Layout`, `IR.Styles` and `IR.Caps` **immediately after** `Document.IR := new Help_Document_IR` (`builder.adb:1483`), **before** any section is filled, because the builder styles the header and usage text while filling. Not at `:1560` beside `Width`. | builder bakes ANSI at build |
| P10 | **Rendering context.** The private part of `Aclida.CLI.Help` declares `type Rendering_Context is record Layout : Help_Layout; Styles : Help_Styles; Caps : Termicap.Capabilities.Terminal_Capabilities; end record;` and `function Context_Of (Document) return Rendering_Context`. The renderer and the private child `List_Layout` take one `Context : Rendering_Context` parameter instead of the separate `Indent` / `Gap` / styles / caps values. It is private, so the negative compile probes are unaffected and applications cannot name it. | llr_12_help.28 (private surface) |
| P11 | **SPARK modes.** `Aclida.Defaults`: no `SPARK_Mode` aspect is added; it becomes SPARK-compatible by deletion (no access-to-function remains). `Aclida.CLI.Suggestions`: spec `with SPARK_Mode`, body `SPARK_Mode` On, with `SPARK_Mode => Off` islands on `Edit_Distance`, `Edit_Distance_Case_Insensitive`, `Strip_Prefix`, `Get_Prefix` and the private collection helpers (§3.3). That way the `Suggest_*` Posts are proved in On code. `Aclida.CLI.I18n.Compose_Identity`: On. Its scanning core `Scan_Token` (private, `Wide_Wide_String`) is On and carries the proof-tagged Post. The rest is unchanged: Help spec On (body On with the existing Off islands), Builder / Renderer bodies Off, List_Layout body On with Off islands. No unit leaves the proof scope. | TS §4.5 |
| P12 | **Elaboration (W2-COV lesson).** In every spec, an expression function or constant is **declared before** the first contract or default expression that names it. Examples: `Has_Suggestions` / `Best_Suggestion` follow the `Suggestion_Array` type; `Default_Suggestion_Policy` precedes `Suggest_*`; `Default_Help_Layout` precedes `Layout_Of`; `Default_Help_Styles` precedes `Get_Arity_Description`, whose default names it. No library-level constant (in `src/`, tests, seams or examples) is initialised from `Default_Help_Styles` or `Default_Error_Styles`. They are functions whose bodies elaborate late, so such a constant would raise `Program_Error` at elaboration. Call them at run time only: `New_Root_Command`, default parameter expressions, test bodies. No `constant … := Aclida.Defaults.Terminal_Width` anywhere either, which is the defect class TS §4.4 removes. | W2-COV |
| P13 | **`.pot` will change.** TS §8.6 says "no msgid changes expected". That is **wrong**. Today the titles, `DEPRECATED`, the built-in descriptions and the three annotation templates are *dynamic* msgids (`Config.X.all`). The extractor files them as "Application-catalogue call sites" (`aclida_cli.pot:1091+`) and emits no entry. Once they become literals, the regenerated `.pot` **gains** these entries:<br>• the nine `section-title` msgids;<br>• `DEPRECATED` / `annotation`;<br>• the two `builtin-description` msgids;<br>• `[default: {0}]`, `Allowed: {0}`, `[env: {0}{1}]` / `annotation`.<br>The comment list shrinks to the IR-carried pass-through sites. The extractor's comments that mention "Aclida.Defaults.Config-derived" are reworded (`tools/i18n_extract/src/i18n_extract-walk.adb:323`, `-pot.adb:236`, `i18n_extract.ads:31`); its logic does not change. | llr_16_i18n.6 |
| P14 | **Copy every literal verbatim.** Before deleting the 29 `*_Default` bodies (`aclida-defaults.adb:25-168`), the implementation task copies each returned literal byte for byte into its new call site. The default output must stay byte-identical (llr_16_i18n.3; `help_demo` e2e golden). | byte identity |
| P15 | **Small public records.** `Help_Layout` (3 scalars), `Suggestion_Policy` (2 scalars), `Help_Styles` (13 × `Aclida.Style.Style_Type`) and `Error_Styles` (4 × `Style_Type`) are passed by value. `Help_Layout` and `Help_Styles` become names an extension can obtain (`Layout_Of` / `Styles_Of`), so they join the 8 KiB checks: the AUnit test `Test_Public_Help_Types_Within_8KiB` and the positive probe `help_surface_probe.adb` (§4.6). `Suggestion_Policy` and `Error_Styles` get the same `'Size / 8 ≤ 8192` assertion in their own suites. `Help_Document` stays a one-access handle; every snapshot lives in the heap IR. | coordination fact, llr_12_help.27 |

---

## 1. Requirement → declaration → test → body map

| LLR | Declaration(s) (`implemented_by` spelling) | Test routine(s) carrying `--@covers` | Body |
|---|---|---|---|
| llr_19_config.1 (review) | `Aclida.Defaults` (what remains) | none (review: absence) | `aclida-defaults.adb` |
| llr_19_config.2 | `Aclida.Defaults.Terminal_Width` | `Test_Terminal_Width_Variable_Default` | — (declaration init) |
| llr_19_config.3 | `Help.Help_Indent`, `Help_Column_Gap`, `Help_Cap_Percent`, `Help_Layout`, `Default_Help_Layout`; `Root_Command.Set_/Get_Help_Layout`; `Help_Document_IR.Layout` | `Test_Default_Help_Layout_Values`, `Test_Help_Layout_Indent_Reaches_Help`, `Test_Help_Layout_Gap_Reaches_Help`, `Test_Help_Layout_Cap_Reaches_Help`, `Test_Help_Layout_Snapshot`, `Test_Help_Layout_Extremes_Render`, `Test_Help_Layout_Roots_Isolated` | builder (snapshot), renderer, list layout, root_command |
| llr_19_config.4 | `Aclida.Defaults.Resolved_Terminal_Width` | `Test_Terminal_Width_Reaches_Help` (forced 45 ≡ `Width => 45`), `Test_Resolved_Terminal_Width_Modes` | `aclida-defaults.adb` |
| llr_19_config.5 | literal msgids in Builder / Renderer / List_Layout | `Test_Fixed_Help_Msgids_Without_Translator`, `Test_Override_Callback_Renames_Help_Texts` | builder, renderer, list layout |
| llr_19_config.6 | literal templates in Renderer / List_Layout | `Test_Annotation_Templates_Are_Fixed_Msgids` (spy callback records the msgids), `Test_Override_Callback_Renames_Help_Texts` | renderer |
| llr_19_config.7 | literal error msgids (`Errors`, `Root_Command`) | `Test_Error_Msgids_Are_Fixed`, `Test_Override_Callback_Renames_Error` | none (already literal; check only) |
| llr_19_config.8 (test + **proof**) | `Suggestions.Suggestion_Distance`, `Suggestion_Count`, `Suggestion_Policy`, `Default_Suggestion_Policy`, `Suggest_Command`, `Suggest_Option` (Post); `Root_Command.Set_/Get_Suggestion_Policy` | `Test_Default_Suggestion_Policy_Values`, `Test_Suggest_Respects_Max_Count`, `Test_Suggest_Max_Distance_Zero_Yields_None`, `Test_Suggest_Respects_Max_Distance`, `Test_Suggestion_Policy_Distance_Reaches_Report`, `Test_Suggestion_Policy_Count_Reaches_Report`, `Test_Suggestion_Policy_Option_Reaches_Report`, `Test_Suggestion_Policy_Roots_Isolated`; **proof:** `--@covers llr_19_config.8` above the `Post` of `Suggest_Command` and of `Suggest_Option` | `suggestions.adb`, root_command |
| llr_19_config.9 | `Aclida.CLI.Completion` (constant removed) | `Test_Dynamic_Candidates_Not_Capped` (provider returns 300 > old cap 256) | none |
| llr_19_config.10 (review) | `Aclida_Cli_Config` (`Max_Suggestion_Input_Length`), `Aclida.CLI.Suggestions` | none (review; do **not** tag a test) | `suggestions.adb` instantiation |
| llr_19_config.11 | `Root_Command.Get_Help_Flag` / `Get_Version_Flag` (+ P5 `Builtin_Help_Long_Name` / `Builtin_Version_Long_Name`) | `Test_Builtin_Long_Names_Match_Parser`, `Test_Builtin_Long_Names_Before_Run` | builder, root_command |
| llr_19_config.12 | unchanged | existing `Test_Exit_Codes` (keeps its tag) | — |
| llr_19_config.13 | `Help.Help_Styles`, `Default_Help_Styles`, `Styles_Of`, `Get_Arity_Description` (`Required_Marker`); `Root_Command.Set_/Get_Help_Styles`, `New_Root_Command` | `Test_Default_Help_Styles_Values`, `Test_New_Root_Has_Default_Help_Styles`, `Test_Help_Styles_Section_Header_Reaches_Help`, `…_Usage_Prefix_…`, `…_Literal_…`, `…_Placeholder_…` (Placeholder + Delimiter), `…_Command_Name_…`, `…_Required_Marker_…`, `…_Annotations_…` (4 roles), `…_Value_Styles_…` (Number / String), `Test_Help_Styles_Snapshot`, `Test_Help_Styles_Plain_Palette`, `Test_Help_Styles_Roots_Isolated`, `Test_Arity_Description_Required_Marker_Parameter` | builder, renderer, list layout, `help.adb`, root_command |
| llr_19_config.14 | `Errors.Error_Styles`, `Default_Error_Styles`, `Format_Error_Color (Error, Styles)` | `Test_Error_Styles_Default_Byte_Identical`, `Test_Error_Styles_Parameter` (one sentinel per role) | `errors.adb` |
| llr_9_val.5 | `Suggestions`, `Suggest_*`, Root_Command | `Test_Suggestion_Policy_Distance_Reaches_Report`, `Test_Suggestion_Policy_Count_Reaches_Report` (+ the existing tests that cite it keep their tags) | — |
| llr_15_diagnostics.8 | idem | idem, and `Test_Suggestion_Policy_Option_Reaches_Report` | — |
| llr_16_i18n.4 | unchanged API | `Test_Compose_Identity_Is_Opt_In` (a callback that returns `Request.Msgid` sees `{0}` unsubstituted; one that delegates to `Compose_Identity` sees it substituted) | — |
| llr_16_i18n.6 (review) | `Help.Renderer` (literal templates) | none (review); `tools/i18n_extract/scripts/regen_pot.sh` is the check | — |
| llr_16_i18n.7 (test + **proof**) | `Aclida.CLI.I18n.Compose_Identity` (+ private `Scan_Token`, Post tagged) | `Test_Compose_Identity_No_Params`, `…_Substitutes_In_Order`, `…_Repeated_Token`, `…_Out_Of_Range_Token_Verbatim`, `…_Malformed_Tokens_Verbatim`, `…_Plural_Selection`, `…_Non_ASCII_Params`; **proof:** `--@covers llr_16_i18n.7` above the `Post` of `Scan_Token` and of `Compose_Identity` | `i18n.adb` |
| llr_12_help.15 | Renderer / List_Layout use the document layout | the layout tests above also cite `llr_12_help.15`; existing `.15` tests unchanged | renderer |
| llr_12_help.22 | `Help.Layout_Of`, `Help.Styles_Of` | `Test_Layout_Of_Returns_Snapshot`, `Test_Styles_Of_Returns_Snapshot`, `Test_Section_Renderer_Sees_Layout`, `Test_Section_Renderer_Sees_Styles` | `help.adb` |
| llr_12_help.27 | (types added to the bound) | extended `Test_Public_Help_Types_Within_8KiB`; probe `help_surface_probe.adb` | — |
| llr_13_help_topics.6 | Builder (literal `Topics:`) | `Test_Topics_Title_Default`, rewritten without `Aclida.Defaults` (keeps its tag) | builder |

---

## 2. Ordering, ownership, rebase

### 2.1 Coordination with Track 2 W3 (rebase risk)

These lines change nearby code in parallel and are merged into `track2/w2-integration`
**before** this feature merges:
- **W3-RF2** deletes `With_Help_Hint` / `Show_Help_Hint` from `Aclida.CLI.Errors`.
- **W3-RC3** makes the dispatching `Validate` of `Aclida.CLI.Arguments` (and every typed
  override) return an explicit validation result.
- **W3-RG3** changes the provider validation-failure note in `root_command.adb`.
- **W3-RE / W3-RE2** add tests to `aclida_unified_defaults_tests.adb`.

At `973c943`, `track2/w2-integration` equals the merge base `f0f3743`, so **none of them
is in this branch yet.**

**Rule 1 (precondition of `ads`).** The orchestrator merges `track2/w2-integration`
(containing RF2, RC3, RG3, RE2, and RC2 if landed) into `track2/config-v2` **before**
dispatching `ads`. Every task then works on the merged tree, and the content conflict
disappears. If a line has not landed when `ads` starts, the orchestrator records which
one in `notes.md`, and the tasks apply Rule 2 to its files.

**Rule 2 (stay out of their hunks).** No task of this feature edits these:
- `Validate` or any typed `Validate` override (`aclida-cli-arguments*.ads/.adb`,
  `aclida-cli-types-*`). The stale comment in
  `aclida-cli-types-constrained-enumerations.adb:873` that mentions `Max_Distance` is
  **not** edited here. It is noted in `notes.md` as a follow-up after RC3.
- The provider-note regions of `root_command.adb` (`Validate_Source_Arity` ~4649-4674;
  the provider success / failure notes ~4805-4855; the shortcut failure notes ~2124-2130
  and ~7885-7895).
- `With_Help_Hint` / `Show_Help_Hint`. Do not delete them and do not reintroduce them
  (A30); if they are still present, leave them alone.

**Files at rebase risk** (both this feature and a W3 line edit them):

| File | This feature edits | W3 line | Conflict surface |
|---|---|---|---|
| `libs/cli/src/aclida-cli-errors.ads` | constants L54-60 deleted, `Max_Error_Suggestions` L83, `Error_Styles`, `Format_Error_Color` / `Format_Suggestions` signatures | RF2 (`With_Help_Hint` L346, `Show_Help_Hint` field L114) | adjacent hunks in one spec; low |
| `libs/cli/src/aclida-cli-errors.adb` | `Build_Suggestions_Buffer` / `Build_Error_Buffer` (styles), factories (policy, `'Length`) | RF2 (`With_Help_Hint` body L621-626) | low |
| `libs/cli/src/aclida-cli-commands-root_command.adb` | `Add_Suggestions` ~506-583, `Add_Value_Suggestion` ~601-616 **and its two call lines ~4257, ~4332**, `Setup_Builtin_Flags` / factories ~897-913, `New_Root_Command` ~920-963, new setter bodies, help unknown-command ~2173-2189, `Emit_Unknown_Option` ~5424, `Run` unknown-command ~5828-5848 | RC3 (the validation sites around 4257 / 4332 are where `Validate` failures are caught today), RG3 (~4649-4855), RC / RC2 (Last_Wins) | **medium**: the two `Add_Value_Suggestion` call lines sit inside RC3's rewrite. After the Rule 1 merge, re-find them by name |
| `libs/cli/src/aclida-cli-commands-root_command.ads` | new setters / getters, record fields | RC3 may touch nothing here; RG3 none | low |
| `libs/cli/tests/src/aclida_unified_defaults_tests.adb` | rewritten (§4.1) | RE / RE2 (+315 lines, 5 new `Config` tests, restore-on-all-paths) | **high** if not merged first; Rule 1 makes it a plain rewrite of the merged file |
| `libs/cli/tests/src/aclida_error_tests.adb` | none, except call sites that break (`Format_Error_Color` keeps its one-argument form through the default) | RF2 (deletes the `With_Help_Hint` test L258) | none expected |
| `libs/cli/tests/src/aclida_help_topic_tests.adb` | `Test_Topics_Title_Default` ~983-995 | RF (tests) | low |
| `libs/cli/tests/src/aclida_root_command_tests.adb` | none expected | RF | none |

### 2.2 Task ownership

* After **ads**, `libs/cli` **does not build**: bodies reference deleted declarations,
  and new specs have no body. That is expected until **implementation**. The oracles of
  ads / test-generation / example use `-gnatc` on named units (§3.0, §4.0, §5.0) plus the
  generic oracle commands, whose "body not found" / link failures are accepted.
* **test-generation** reads no `.adb` of `libs/cli/src`.
* **implementation** touches no test routine, probe, script, example or requirement. It
  owns library bodies, the two seam **bodies**, docs, `.pot` and extractor comments.
* No task edits `requirements/`. Statuses move to `implemented` at merge, by the
  orchestrator. `existing/` and `requirements/signoffs.yaml` are off limits; nobody runs
  `gmake signoff`.

| Task | May create / modify | Must not touch |
|---|---|---|
| ads | `libs/cli/src/aclida-defaults.ads`, `libs/cli/alire.toml` (`[configuration.variables]` only), `aclida-cli-suggestions.ads`, `aclida-cli-help.ads`, `aclida-cli-help-list_layout.ads`, `aclida-cli-help-renderer.ads` (header doc only), `aclida-cli-help-builder.ads`, `aclida-cli-i18n.ads`, `aclida-cli-errors.ads`, `aclida-cli-completion.ads`, `aclida-cli-commands-root_command.ads`, `libs/cli/tests/src/aclida-cli-help-test_seam.ads`, `libs/cli/tests/src/aclida-cli-help-builder-test_seam.ads` | every `.adb`, tests, examples, docs, requirements |
| test-generation | `libs/cli/tests/src/`: `aclida_unified_defaults_tests.adb`, new suites of §4.2–§4.5, `aclida_suggestions_tests.adb`, `aclida_parse_diagnostics_tests.adb`, `aclida_help_facade_tests.adb`, `aclida_help_topic_tests.adb`, `aclida_cli_tests.adb` (registration); `libs/cli/tests/probe_help_surface/src/help_surface_probe.adb` | `libs/cli/src/*`, seam **bodies**, examples, requirements |
| example | `libs/cli/examples/defaults_demo/**`, `help_styles_demo/**`, `showcase_app` (comments / alire description only), `examples/README.md` §10 and the help_styles_demo entry | other examples (`help_demo` golden must stay byte-identical) |
| implementation | all `.adb` of §6, seam bodies `aclida-cli-help-test_seam.adb` and `aclida-cli-help-builder-test_seam.adb`, `docs/features.md`, `docs/tech-specs/i18n.md`, `docs/tech-specs/config-v2.md` (status line), `docs/guide/**` (only if a page shows `Config` / `Help_Styles`; none today), `libs/cli/po/aclida_cli.pot` (regenerated), `tools/i18n_extract/src/*` (comments only), `workflow/config-v2/notes.md` | tests, probes, scripts, examples, requirements, specs (a spec defect goes back to ads through `questions.md`) |
| prove | `workflow/config-v2/notes.md` (report); loop invariants / assertions **in bodies** of `suggestions.adb` and `i18n.adb` only; no `pragma Assume`, no suppressed check | specs' contracts, tests |
| validate | `workflow/config-v2/validate.md` | everything else |

---

## 3. ads task

### 3.0 Oracle for this feature

```bash
cd libs/cli && alr build --stop-after=generation   # regenerates Aclida_Cli_Config with the new variable
for u in aclida-defaults.ads aclida-cli-suggestions.ads aclida-cli-help.ads aclida-cli-help-list_layout.ads \
         aclida-cli-help-renderer.ads aclida-cli-help-builder.ads aclida-cli-i18n.ads aclida-cli-errors.ads \
         aclida-cli-completion.ads aclida-cli-commands-root_command.ads; do
  alr exec -- gprbuild -P aclida_cli.gpr -c -u -gnatc src/$u || exit 1
done
cd tests && for u in aclida-cli-help-test_seam.ads aclida-cli-help-builder-test_seam.ads; do
  alr exec -- gprbuild -P aclida_cli_tests.gpr -c -u -gnatc src/$u || exit 1
done
cd ../../.. && gmake trace-check-code
```

`trace-check-code` must resolve every `implemented_by` of §1. Watch out for
`Aclida.Defaults.Terminal_Width` (an object) and the constants `Default_Help_Layout` /
`Default_Suggestion_Policy`. If the code inventory does not list objects or constants
and the gate fails on them, **stop** and write a `Q` in `questions.md`: an LLR
`implemented_by` change is a requirements edit, not an ads fix.

Every new declaration gets a CODING_STYLE doc comment (`@param` / `@return`) and an
`@relation(FUNC-CONF-0xx)` tag where the predecessor had one. The package headers
(Purpose / Responsibilities / Design Notes / SPARK Status) describe the new surface.

Compile order: each unit depends only on units above it.

### 3.1 `libs/cli/src/aclida-defaults.ads` (changed)

- **Context clauses:** remove `with Aclida.Style;`. Keep `String_Types`,
  `String_Types.Command_Line` and `Termicap.Dimensions`. `String_Types` may be dropped if
  nothing uses it any more (check that `Exit_Code` still needs `String_Types.Command_Line`).
- Keep `package Aclida.Defaults with Elaborate_Body` (harmless, TS §4.4). Add **no**
  `SPARK_Mode` aspect (P11).
- **Delete:**
  - `Defaults_Category` (L51-58);
  - `Default_Option_Width` (L91);
  - the 20 help-string functions (L108-127);
  - `Default_Max_Error_Length`, `Default_Max_Substitutions`, `Default_Max_String_Length`
    (L135-137);
  - the 5 `Msg_*_Default` (L143-147);
  - `Default_Max_Completion_Items` (L153);
  - the 4 `Builtin_*_Default` (L159-162);
  - `String_Default_Func` (L202);
  - `Defaults_Configuration` (L204-256);
  - `Config` (L258);
  - `Help_Styles_Configuration` (L269-290), `Default_Help_Styles` (L296) and
    `Help_Styles` (L300).
- **Rename:**
  - `Default_Definition_List_Gap` → `Default_Column_Gap : constant Positive := 2;`
  - `Default_Width_Cap_Percent` → `Default_Left_Column_Cap_Percent : constant Positive := 40;`
- **Keep:**
  - `Terminal_Width_Mode`, `Terminal_Width_Config`, `Default_Terminal_Width`,
    `Default_Indent : constant Natural := 2`, `Default_Wide_Terminal_Width`;
  - `Default_Max_Levenshtein_Distance : constant Natural := 3`,
    `Default_Max_Suggestions : constant Natural := 3`;
  - `Exit_Code`, the five exit constants and `Is_Reserved_Exit_Code`.
- **Add**, after `Default_Terminal_Width`:
  `Terminal_Width : Terminal_Width_Config := Default_Terminal_Width;`. Its doc comment
  states that it is the only process-wide configuration value (llr_19_config.2), is read
  by `Resolved_Terminal_Width` only (llr_19_config.4), and must be assigned at start-up,
  before the first `Run` / `Generate_Help` (concurrent mutation unsupported, TS §4.4).
  `@relation(FUNC-CONF-003)`.
- `function Resolved_Terminal_Width return Positive;`: its doc names `Terminal_Width`
  instead of `Config.Terminal_Width`.
- **Header:**
  - "SPARK Status: SPARK-compatible declarations (constants, one variable, an expression
    function); `Resolved_Terminal_Width` reads the terminal (Termicap) in a body
    excluded from proof".
  - Remove the "Config is not" sentence and every mention of runtime string overrides.

### 3.2 `libs/cli/alire.toml` (configuration only)

Append to `[configuration.variables]`:
`Max_Suggestion_Input_Length = {type = "Integer", first = 16, last = 4096, default = 256}`
(llr_19_config.10). The `ads` oracle's `--stop-after=generation` regenerates
`config/aclida_cli_config.ads`. Do **not** commit a `[environment] STRING_TYPE` block.

### 3.3 `libs/cli/src/aclida-cli-suggestions.ads` (changed)

- `package Aclida.CLI.Suggestions with SPARK_Mode is` (P11). The withs stay
  (`Aclida.Defaults`, `String_Types`).
- **Delete:** `Max_Distance` (L34), `Max_Suggestions` (L37), `Max_String_Length` (L40)
  and the function `Suggestion_Count` (L110) (P6).

New visible declarations, in this order:

```ada
subtype Suggestion_Distance is Natural range 0 .. 8;
subtype Suggestion_Count    is Natural range 0 .. 16;

type Suggestion_Policy is record
   Max_Distance : Suggestion_Distance := Aclida.Defaults.Default_Max_Levenshtein_Distance;
   Max_Count    : Suggestion_Count    := Aclida.Defaults.Default_Max_Suggestions;
end record;

Default_Suggestion_Policy : constant Suggestion_Policy := (others => <>);
```

Unchanged: `Suggestion`, `Suggestion_Array`, `String_Array`, `No_Suggestion`,
`Edit_Distance`, `Edit_Distance_Case_Insensitive` (doc: "length pre-filter at
`Suggestion_Distance'Last`", P7).

Then:

```ada
function Has_Suggestions (Suggestions : Suggestion_Array) return Boolean is (Suggestions'Length > 0);
function Best_Suggestion (Suggestions : Suggestion_Array) return Suggestion
is (if Suggestions'Length > 0 then Suggestions (Suggestions'First) else No_Suggestion);

function Suggest_Command
  (Input : String_Type; Valid_Commands : String_Array; Policy : Suggestion_Policy := Default_Suggestion_Policy)
   return Suggestion_Array
with
  --@covers llr_19_config.8
  Post => Suggest_Command'Result'First = 1 and then Suggest_Command'Result'Length <= Policy.Max_Count;
--  idem Suggest_Option (Input; Valid_Options; Policy)
```

Placement constraints:
- The `--@covers` line must sit **on the line directly above the `Post` aspect** (PROOF
  anchor `aspect:Post`, `requirements/trace_chain.yaml`). Check with
  `gmake trace-check-proof` at the prove task. If `gnatformat` moves the comment, place
  `with` and `Post` so that the comment precedes `Post =>` on its own line.
- `Has_Suggestions` / `Best_Suggestion` are **moved above** `Suggest_*` (P12).

Doc comments for `Suggest_*` state:
- the limit `min (Policy.Max_Distance, max (1, L / 3))`;
- that `Max_Distance = 0` yields an empty result;
- that the result is ordered nearest first, then by name, and deduplicated;
- that every element is a kept candidate (P6).

### 3.4 `libs/cli/src/aclida-cli-help.ads` (changed)

- **Context clauses:** add `with Aclida.Defaults;` and `with Aclida.Style;`, and in the
  private part `private with Termicap.Capabilities;` (it is reachable through
  `config/aclida_cli_config.gpr`). Keep `SPARK_Mode`.

**Visible part.** Insert after `Is_Built` / `Free`, before the document queries:

```ada
subtype Help_Indent      is Natural  range 0 .. 16;
subtype Help_Column_Gap  is Positive range 1 .. 8;
subtype Help_Cap_Percent is Positive range 10 .. 90;

type Help_Layout is record
   Indent                  : Help_Indent      := Aclida.Defaults.Default_Indent;
   Column_Gap              : Help_Column_Gap  := Aclida.Defaults.Default_Column_Gap;
   Left_Column_Cap_Percent : Help_Cap_Percent := Aclida.Defaults.Default_Left_Column_Cap_Percent;
end record;

Default_Help_Layout : constant Help_Layout := (others => <>);

type Help_Styles is record
   Section_Header, Usage_Prefix, Literal, Placeholder, Placeholder_Delimiter, Command_Name,
   Required_Marker, Default_Annotation, Allowed_Annotation, Env_Annotation, Deprecated_Annotation,
   Number_Value, String_Value : Aclida.Style.Style_Type;
end record;

function Default_Help_Styles return Help_Styles with Global => null;
```

- Split the field list one component per line if `gnatformat` prefers it. The doc gives
  the role of each field (TS §3.7 table) and the default value from
  `aclida-defaults.adb:170-204`, the 13 help roles only.
- Among the document-level queries, after `Application_Name`:

  ```ada
  function Layout_Of (Document : Help_Document) return Help_Layout with Pre => Is_Built (Document);
  function Styles_Of (Document : Help_Document) return Help_Styles with Pre => Is_Built (Document);
  ```

  Their doc: the layout / palette copied from the root when the document was built
  (llr_12_help.22, llr_19_config.3 / .13).
- `Get_Arity_Description` (`:651-652`) becomes:

  ```ada
  function Get_Arity_Description
    (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type := Default_Help_Styles.Required_Marker)
     return String_Type
  with Side_Effects;
  ```

  `Get_Option_Arity_Description` is unchanged. Check that it reads no `Help_Styles`
  field; the survey found reads only in `Get_Arity_Description`.

**Private part:**
- `Help_Document_IR` (`:840-847`) gains `Layout : Help_Layout;`,
  `Styles : Help_Styles;` and `Caps : Termicap.Capabilities.Terminal_Capabilities;`,
  after `App_Name`.
- Add `type Rendering_Context is record Layout : Help_Layout; Styles : Help_Styles; Caps : Termicap.Capabilities.Terminal_Capabilities; end record;`
  and
  `function Context_Of (Document : Help_Document) return Rendering_Context with Pre => Is_Built (Document);`
  (P10).
- Add
  `function Arity_Description (Arity : Ari.Arity; Required_Marker : Aclida.Style.Style_Type; Caps : Termicap.Capabilities.Terminal_Capabilities) return String_Type with SPARK_Mode => Off;`.
  It is the caps-explicit core the builder calls (P3); the public
  `Get_Arity_Description` calls it with `Termicap.Capabilities.Get`.

### 3.5 `libs/cli/src/aclida-cli-help-list_layout.ads` (changed; private child)

- `Measure_Definition_Width (Entries; Width)` gains
  `Cap_Percent : Help_Cap_Percent`, with no default, so every caller passes the document
  value. Its `Post => Result <= Width` is unchanged. Fix the spec comment at `:60`
  ("`Percent_Of (Width, Cap_Percent)`").
- `Render_Definition_List (Entries; Left_Width; Total_Width; Indent : Natural := 2)`
  becomes
  `(Entries; Left_Width : Natural; Total_Width : Positive; Context : Rendering_Context; Indent : Natural)`.
  `Indent` loses its default, and stays `Natural` rather than `Help_Indent`, because a
  caller nesting under a category title passes `2 × Context.Layout.Indent` (P4), which
  can exceed 16.
- Every other subprogram that styles (`Render_Allowed_Values`, `Render_Allowed_Detailed`,
  `Render_Annotation` and their spec-visible callers) gains `Context : Rendering_Context`
  in place of its global `Help_Styles` reads. Declare it in the spec if the routine is
  in the spec; body-local routines are the implementation's concern.

### 3.6 `libs/cli/src/aclida-cli-help-renderer.ads` (doc only)

The public `Render (Doc; Root)`, `Render (Doc)` and `Render_Section` are unchanged. The
header's "Design Notes" say that layout, palette and capabilities come from the
document (llr_19_config.3 / .13, P3).

### 3.7 `libs/cli/src/aclida-cli-help-builder.ads` (changed)

- `Build_Help_Document` is unchanged in profile. Its doc says: "copies the root's help
  layout and palette and the current terminal capabilities into the document before
  building any section".
- **Private part:** add

  ```ada
  procedure Build_Help_Document_With_Capabilities
    (Root_Cmd   : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
     Command_Id : Cmd.Command_Id;
     Path       : Cmd.Command_Path;
     Width      : Positive;
     Caps       : Termicap.Capabilities.Terminal_Capabilities;
     Document   : in out Aclida.CLI.Help.Help_Document)
  with SPARK_Mode => Off, Post => Aclida.CLI.Help.Is_Built (Document);
  ```

  This needs `private with Termicap.Capabilities;`. It is not a test hook: it is the
  implementation of the public procedure, parameterised (P3).

### 3.8 `libs/cli/src/aclida-cli-i18n.ads` (changed)

- **Visible**, after `Translation_Func`:

  ```ada
  function Compose_Identity (Request : Translation_Request) return String_Type
  with
    --@covers llr_16_i18n.7
    Post => (if Request.Param_Count = 0 and then Request.Kind /= Message_Plural
             then Length (Compose_Identity'Result) = Length (Request.Msgid));
  ```

  The doc is the exact LLR text: the plural pick (`N = 1` → `Msgid`, else
  `Msgid_Plural`), `{k}` with `k < Param_Count` → `Params (k + 1)`, everything else
  verbatim, total, no `Pre`.
  - The Post shown is the **intended** proof anchor. If `Length` on `String_Type` is not
    usable in SPARK contracts on some back end, the ads agent falls back to
    `Post => True`. That is an acceptable anchor only together with `Scan_Token` below,
    which carries the real index Post. The agent records the choice in `notes.md`.
  - `String_Types.Length`: use the name the package exposes.
- **Private part:**

  ```ada
  type Token_Scan is record
     Found : Boolean := False;
     Last  : Natural := 0;   --  index of the closing '}'
     Index : Natural := 0;   --  decimal k, < 100
  end record;

  function Scan_Token (Text : Wide_Wide_String; First : Positive) return Token_Scan
  with
    Pre  => First in Text'Range and then Text (First) = '{',
    --@covers llr_16_i18n.7
    Post => (if Scan_Token'Result.Found
             then Scan_Token'Result.Last in Text'Range
                  and then Scan_Token'Result.Last > First
                  and then Scan_Token'Result.Index < 100);
  ```

  A token is `{` + 1–2 decimal digits + `}`. Anything else is not a token, and
  `Found = False` makes the caller copy `{` verbatim. Two digits suffice because
  `Max_Translation_Params = 8`, and it rules out overflow by construction. Write the
  Post overflow-free as shown (no `First + 2`).

### 3.9 `libs/cli/src/aclida-cli-errors.ads` (changed)

- Delete `Max_Display_Suggestions` (L54), `Max_Error_Length` (L57) and
  `Max_Substitutions` (L60).
- `Max_Error_Suggestions : constant := Aclida.Defaults.Default_Max_Suggestions;` replaces
  `Sug.Max_Suggestions` (P8). `Suggestion_Storage` is unchanged in shape.
- Add `with Aclida.Style;` and, before the format functions:

  ```ada
  type Error_Styles is record
     Error_Message, Command_Name, Argument_Name, Suggestion : Aclida.Style.Style_Type;
  end record;

  function Default_Error_Styles return Error_Styles;   --  red+bold, bright blue+bold, bright magenta, green

  function Format_Error_Color (Error : CLI_Error; Styles : Error_Styles := Default_Error_Styles) return String_Type;
  function Format_Suggestions
    (Suggestions : Suggestion_Storage; Count : Natural; Styles : Error_Styles := Default_Error_Styles)
     return String_Type;
  ```

  `Format_Suggestions` takes styles too, because it reaches `Build_Suggestions_Buffer`,
  which loses its global read.
- `Unknown_Command_Error` / `Unknown_Option_Error` keep their profiles. Their doc says
  "suggestions computed with `Suggestions.Default_Suggestion_Policy`".
- Do not touch `With_Help_Hint` / `Show_Help_Hint` (§2.1 Rule 2).

### 3.10 `libs/cli/src/aclida-cli-completion.ads` (changed)

Delete `Max_Completion_Items` (L117) and the `with Aclida.Defaults;` (L42) if nothing else
uses it. Add one sentence to the header: "no framework limit on the number of dynamic
candidates (llr_19_config.9)".

### 3.11 `libs/cli/src/aclida-cli-commands-root_command.ads` (changed)

- **Context clauses:** add `with Aclida.CLI.Suggestions;` (no cycle: Suggestions withs
  only Defaults and String_Types). `Aclida.CLI.Help` is already withed for
  `Renderer_Func`.
- **Visible part**, near `Set_Options_Format_Config` (`:1849`) in a "Help layout, help
  styles and suggestion policy (llr_19_config.3 / .8 / .13)" block:

  ```ada
  procedure Set_Help_Layout (Root : Root_Command_Access; Layout : Aclida.CLI.Help.Help_Layout) with Pre => Root /= null;
  function  Get_Help_Layout (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Layout with Pre => Root /= null;
  procedure Set_Help_Styles (Root : Root_Command_Access; Styles : Aclida.CLI.Help.Help_Styles) with Pre => Root /= null;
  function  Get_Help_Styles (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Styles with Pre => Root /= null;
  procedure Set_Suggestion_Policy
    (Root : Root_Command_Access; Policy : Aclida.CLI.Suggestions.Suggestion_Policy) with Pre => Root /= null;
  function  Get_Suggestion_Policy
    (Root : Root_Command_Access) return Aclida.CLI.Suggestions.Suggestion_Policy with Pre => Root /= null;
  ```

  The doc says each value is per root and that a document already built keeps its
  snapshot.
- **P5**, next to `Builtin_Help_Short_Name` (`:466`):

  ```ada
  function Builtin_Help_Long_Name    (Root : Root_Command_Access) return String_Type with Pre => Root /= null;
  function Builtin_Version_Long_Name (Root : Root_Command_Access) return String_Type with Pre => Root /= null;
  ```

  Their doc: "`Args.Get_Long_Name (Get_Help_Flag (Root))` once the built-in flags exist
  (after `Run` starts); before, the long name the built-in flag will be created with.
  The help builder displays only this (llr_19_config.11)".
- `New_Root_Command` doc: "the root's help layout is `Default_Help_Layout`, its help
  palette `Default_Help_Styles`, its suggestion policy `Default_Suggestion_Policy`".
- Fix the comment at `:1687` (`Config.Terminal_Width` → `Aclida.Defaults.Terminal_Width`).
- **Private full view** (`:2102`), after `Opt_Format_Config`:
  - `Help_Layout_Setting : Aclida.CLI.Help.Help_Layout := Aclida.CLI.Help.Default_Help_Layout;`
  - `Help_Style_Palette : Aclida.CLI.Help.Help_Styles;` (assigned in
    `New_Root_Command`, not a component default: llr_19_config.13 wording, P12)
  - `Suggestion_Settings : Aclida.CLI.Suggestions.Suggestion_Policy := Aclida.CLI.Suggestions.Default_Suggestion_Policy;`

### 3.12 Test-project seams (`libs/cli/tests/src/`, specs only)

`aclida-cli-help-test_seam.ads`:
- `Measure_Layout_Fixture (Width)` gains
  `Cap_Percent : Help_Cap_Percent := Aclida.Defaults.Default_Left_Column_Cap_Percent`.
- `Render_Layout_Fixture (Left_Width; Total_Width; Indent := 2)` becomes
  `(Left_Width; Total_Width; Layout : Help_Layout := Default_Help_Layout)`. The body
  renders with `(Layout, Default_Help_Styles, plain caps)` and
  `Indent => Layout.Indent`.

`aclida-cli-help-builder-test_seam.ads` adds:

```ada
--  Build + render like Root_Command.Generate_Help, with explicit terminal capabilities
--  (no translator activation). Test project only; calls the private
--  Build_Help_Document_With_Capabilities (plan P3).
function Generate_Help_With_Capabilities
  (Root_Cmd : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
   Width    : Positive;
   Caps     : Termicap.Capabilities.Terminal_Capabilities) return String_Type;

procedure Build_With_Capabilities
  (Root_Cmd : not null Aclida.CLI.Commands.Root_Command.Root_Command_Access;
   Width    : Positive;
   Caps     : Termicap.Capabilities.Terminal_Capabilities;
   Document : in out Aclida.CLI.Help.Help_Document);
```

Both target the root command (`Root_Id`, empty path). Check how `Generate_Help (Root_Cmd;
Width)` resolves the command id and path (`root_command.adb:2584-2619`); the seam body
mirrors it. If that needs a private `Root_Command` accessor, use the public
`Generate_Help (Root_Cmd, Command_Id, Path, Width)` arguments the same way.

---

## 4. test-generation task

### 4.0 Oracle for this feature

```bash
cd libs/cli/tests && alr build        # tests compile against the specs; link failure expected
cd ../../.. && gmake trace-check
```

The run is expected red until implementation. Every routine cites its LLR with
`--@covers <id>` as the **first editable line of the body**.

**Capabilities for style tests:** build them with `Termicap.Capabilities.Assemble`
(see `libs/style/tests/src/aclida_style_test_support.ads` `Make_Caps`), with
`Color => True_Color` (or `Ansi_256`) and the TTY fields true. Render through
`Aclida.CLI.Help.Builder.Test_Seam.Generate_Help_With_Capabilities`. Pick a **sentinel
style** no default role uses: underline plus 256-colour index 201. A role reaches help
when `Index (Help, Aclida.Style.Render (Sentinel, <role text>, Caps)) > 0`. For example,
the sentinel on `Usage_Prefix` makes the output contain the sentinel SGR wrapping
`Usage:`. With the default palette on a fresh root, the sentinel SGR prefix
(`Aclida.Style.Prefix_For (Sentinel, Caps)`) is absent. Every root is fresh per test, so
no save / restore is needed.

### 4.1 `aclida_unified_defaults_tests.adb` (rewritten on the merged file, Rule 1)

This suite keeps the `Aclida.Defaults` statements. Fate of every routine, including the
ones W3-RE / RE2 bring with the merge:

| Routine (current / merged) | Fate |
|---|---|
| `Test_Help_Layout_Constants` (`.3`) | **Rewrite** as `Test_Default_Help_Layout_Values` (`--@covers llr_19_config.3`): asserts `Default_Indent = 2`, `Default_Column_Gap = 2`, `Default_Left_Column_Cap_Percent = 40`, `Help.Default_Help_Layout = (2, 2, 40)`, and `Default_Terminal_Width = (Auto, Termicap.Dimensions.DEFAULT_COLUMNS)`. Drop `Option_Width`. |
| `Test_Help_String_Defaults` (`.5 .6`) | **Delete** (functions gone; the tags pointed at the old meaning) |
| `Test_Error_Threshold_Constants` (`.8`) | **Rewrite** as `Test_Default_Suggestion_Policy_Values` (`--@covers llr_19_config.8`): `Default_Max_Levenshtein_Distance = 3`, `Default_Max_Suggestions = 3`, `Default_Suggestion_Policy = (3, 3)`, `Suggestion_Distance'Last = 8`, `Suggestion_Count'Last = 16`. Drop the removed constants. Move it to the suggestion suite (§4.3) if that reads better. |
| `Test_Error_String_Defaults` (`.7`) | **Delete** |
| `Test_Completion_Defaults` (`.9`) | **Delete**; replaced by `Test_Dynamic_Candidates_Not_Capped` (below) |
| `Test_Builtin_Command_Defaults` (`.11`) | **Delete**; replaced in §4.2 |
| `Test_Config_Default_Initialization` (`.2`) | **Rewrite** as `Test_Terminal_Width_Variable_Default` (`--@covers llr_19_config.2`): `Aclida.Defaults.Terminal_Width = Default_Terminal_Width` at the start (save, assert, restore on all paths) and `Resolved_Terminal_Width >= 1` |
| `Test_Config_Function_Pointer_Override` (`.2`) | **Delete** |
| `Test_Exit_Codes` (`.12`) | **Keep** |
| W3-RE `Test_Config_Terminal_Width_Reaches_Help` | **Rename and retarget** as `Test_Terminal_Width_Reaches_Help` (`--@covers llr_19_config.4`): `Terminal_Width := (Forced, 45)`; `Generate_Help (R)` equals `Generate_Help (R, Width => 45)`; restore on all paths |
| W3-RE `Test_Config_Title_Reaches_Help` | **Delete** here; replaced by `Test_Override_Callback_Renames_Help_Texts` (§4.2) |
| W3-RE `Test_Annotation_Template_Defaults` | **Delete** here; replaced by `Test_Annotation_Templates_Are_Fixed_Msgids` (§4.2) |
| W3-RE `Test_Config_Deprecated_Label_Reaches_Help` | **Delete** here; `DEPRECATED` is covered by `Test_Fixed_Help_Msgids_Without_Translator` |
| W3-RE `Test_Config_Builtin_Description_Reaches_Help` | **Delete** here; covered by `Test_Fixed_Help_Msgids_Without_Translator` |

New routines in this suite:
- `Test_Resolved_Terminal_Width_Modes` (`--@covers llr_19_config.4`): `(Forced, 77)` →
  77. `(Auto, 61)` → 61 when stdout is not a TTY (guard with
  `Termicap.Capabilities.Get.TTY_Stdout`; if it is a TTY, assert `>= 1`). Restore on
  all paths.
- `Test_Dynamic_Candidates_Not_Capped` (`--@covers llr_19_config.9`): a dynamic provider
  returns 300 candidates. The completion result holds all 300. Reuse the provider
  harness of `aclida_completion_runtime_tests.adb`.

No `--@covers llr_19_config.5|.6|.7|.9` may remain on a routine that tests the old
meaning. `grep -n "llr_19_config\.[5679]" libs/cli/tests/src` must list only the new
routines of §4.1 / §4.2 / §4.4.

### 4.2 New suite `aclida_help_configuration_tests.{ads,adb}`

Help layout, help styles, fixed help msgids and built-in names. Withs: `Aclida.CLI.Help`,
`Help.Builder.Test_Seam`, `Aclida.CLI.Commands.Root_Command`, `Aclida.Style`,
`Termicap.Capabilities`, `Aclida.CLI.I18n`.

One fixture helper `New_Probe_Root` builds a root with:
- an option with a short name, a 30-column long name, a value placeholder `<FILE>`, a
  default, allowed values, an env binding (sensitive) and a deprecated alias;
- a required positional;
- a sub-command, a category group with a title, and an example.

The fixture is enough to put every role on screen.

| Routine | `--@covers` | Mutation → observation |
|---|---|---|
| `Test_Help_Layout_Indent_Reaches_Help` | llr_19_config.3, llr_12_help.15 | `Set_Help_Layout (R, (Indent => 7, others => <>))`: the first uncategorised option row starts with exactly 7 spaces then `-`. A fresh root: 2. |
| `Test_Help_Layout_Gap_Reaches_Help` | llr_19_config.3 | `Column_Gap => 5` vs default: the description column of the same row moves right by exactly 3 (measure with `Aclida.Style.Visible_Width` on the plain output). |
| `Test_Help_Layout_Cap_Reaches_Help` | llr_19_config.3, llr_12_help.15 | `Width => 80`, cap 20 vs 60, the 30-column option. At 60 the description stays on the option line (left width 30 ≤ 48). At 20 the left width is capped at 16 and the description starts on the next line at the description column. Assert both shapes. |
| `Test_Help_Layout_Snapshot` | llr_19_config.3 | `Build_With_Capabilities` (plain caps) → `Set_Help_Layout (Indent => 7)` → `Renderer.Render (Doc, R)`: the rendered rows still use 2. `Help.Free`. |
| `Test_Help_Layout_Extremes_Render` | llr_19_config.3, llr_12_help.15 | Every corner of {0, 16} × {1, 8} × {10, 90} × widths {20, 40, 80}: no exception, and every line's visible width ≤ width unless the line holds a single unbreakable word. |
| `Test_Help_Layout_Roots_Isolated` | llr_19_config.3 | Two roots, indents 7 and 3: each help shows its own indent. |
| `Test_Layout_Of_Returns_Snapshot` | llr_12_help.22, llr_19_config.3 | `Layout_Of (Doc) = Get_Help_Layout (R)` at build time. |
| `Test_Section_Renderer_Sees_Layout` | llr_12_help.22 | A library-level `Renderer_Func` records `Layout_Of (Document)` into a package variable; `Generate_Help`; the recorded value = the root's layout. |
| `Test_Default_Help_Styles_Values` | llr_19_config.13 | Each of the 13 roles equals the TS §3.7 default. Compare with `Aclida.Style` constructors (bold; bright blue + bold; bright magenta; bright yellow; yellow + bold; dim; yellow; green). |
| `Test_New_Root_Has_Default_Help_Styles` | llr_19_config.13 | `Get_Help_Styles (New_Root_Command (…)) = Default_Help_Styles`. |
| `Test_Help_Styles_Section_Header_Reaches_Help` | llr_19_config.13 | Sentinel on `Section_Header`: `Options:` wrapped. |
| `Test_Help_Styles_Usage_Prefix_Reaches_Help` | llr_19_config.13 | Sentinel on `Usage_Prefix` only: `Usage:` wrapped, `Options:` not. |
| `Test_Help_Styles_Literal_Reaches_Help` | llr_19_config.13 | Sentinel on `Literal`: `OPTIONS` (usage tag) wrapped. |
| `Test_Help_Styles_Placeholder_Reaches_Help` | llr_19_config.13 | Sentinel on `Placeholder`: `FILE` wrapped. Second sentinel on `Placeholder_Delimiter`: `[` wrapped. |
| `Test_Help_Styles_Command_Name_Reaches_Help` | llr_19_config.13 | Sentinel on `Command_Name`: the program name in the usage line and the sub-command name wrapped. |
| `Test_Help_Styles_Required_Marker_Reaches_Help` | llr_19_config.13 | Sentinel on `Required_Marker`: the required positional's marker wrapped. |
| `Test_Help_Styles_Annotations_Reach_Help` | llr_19_config.13 | Four sentinels (distinct 256-colour indices) on `Default_` / `Allowed_` / `Env_` / `Deprecated_Annotation`: each wraps its own label text (`[default: `, `Allowed: `, `[env: `, `DEPRECATED`). |
| `Test_Help_Styles_Value_Styles_Reach_Help` | llr_19_config.13 | Sentinels on `Number_Value` / `String_Value`: a numeric default and a string default wrapped. |
| `Test_Help_Styles_Snapshot` | llr_19_config.13 | Build (colour caps) → `Set_Help_Styles (sentinel)` → render: no sentinel. |
| `Test_Help_Styles_Plain_Palette` | llr_19_config.13 | All roles = `Aclida.Style.Default_Style`: colour-caps output with `Aclida.Style.Strip_Ansi` applied = plain-caps output, and the colour output contains no SGR produced by a help role (it equals the plain output). |
| `Test_Help_Styles_Roots_Isolated` | llr_19_config.13 | Two roots, different sentinels: each help holds only its own. |
| `Test_Styles_Of_Returns_Snapshot` | llr_12_help.22, llr_19_config.13 | `Styles_Of (Doc) = Get_Help_Styles (R)` at build. |
| `Test_Section_Renderer_Sees_Styles` | llr_12_help.22 | As `…Sees_Layout`, with `Styles_Of`. |
| `Test_Arity_Description_Required_Marker_Parameter` | llr_19_config.13 | `Get_Arity_Description (Exactly 1, Required_Marker => Default_Style)`: the result equals `Strip_Ansi` of itself. With the default parameter it equals the call with `Default_Help_Styles.Required_Marker`. |
| `Test_Fixed_Help_Msgids_Without_Translator` | llr_19_config.5 | No callback: the help contains the literals `Usage:`, `[OPTIONS]`, `[COMMAND]`, `Options:`, `Arguments:`, `Commands:`, `Examples:`, `Environment variables:` (copy the exact literals from TS §3.2 / the old bodies), `DEPRECATED`, and both built-in descriptions. |
| `Test_Annotation_Templates_Are_Fixed_Msgids` | llr_19_config.6, llr_16_i18n.6 | A spy callback (records `Msgctxt` / `Msgid` into a test vector, returns `Compose_Identity (Request)`) is installed with `Set_Translation_Function`. `Generate_Help` records exactly `[default: {0}]`, `Allowed: {0}`, `[env: {0}{1}]` with ctxt `annotation`, and the env attribute fragments `, sensitive`, `, empty value accepted` appear in the rendered text. |
| `Test_Override_Callback_Renames_Help_Texts` | llr_19_config.5, llr_19_config.6, llr_16_i18n.7 | The callback renames `Options:` (section-title) → `Flags:`, `Usage:` → `Use:`, `[default: {0}]` → `(default {0})`, and delegates the rest to `Compose_Identity`. The renamed texts appear. Every other line of the plain output (the public `Generate_Help`; the runner has no TTY) is byte-identical to the no-callback output. Compare line by line, skipping the three renamed lines. |
| `Test_Builtin_Long_Names_Match_Parser` | llr_19_config.11 | Call `Run` once with no arguments (no-op handler) so the built-in flags exist. Then `Generate_Help (R)` contains `"--" & Get_Long_Name (Get_Help_Flag (R))` and `"--" & Get_Long_Name (Get_Version_Flag (R))`, and `Run` with that spelling is accepted (use the existing `--version` / `--help` run harness of `aclida_root_command_tests`). |
| `Test_Builtin_Long_Names_Before_Run` | llr_19_config.11 | Before `Run`, the help shows `Builtin_Help_Long_Name (R)` / `Builtin_Version_Long_Name (R)`, and they equal the post-`Run` flag long names on a second root. |

Register the suite in `aclida_cli_tests.adb`.

### 4.3 New suite `aclida_suggestion_policy_tests.{ads,adb}`, plus migrations

| Routine | `--@covers` | Check |
|---|---|---|
| `Test_Default_Suggestion_Policy_Values` (if moved here from §4.1) | llr_19_config.8 | as §4.1 |
| `Test_Suggest_Respects_Max_Count` | llr_19_config.8 | 4 equidistant candidates (`stat1` … `stat4` for `stat`); `Max_Count` 0 / 2 / 16: lengths 0 / 2 / 4, `'First = 1` |
| `Test_Suggest_Max_Distance_Zero_Yields_None` | llr_19_config.8, llr_9_val.5 | `Max_Distance => 0`: `statuz` → empty, and exact `status` → empty |
| `Test_Suggest_Respects_Max_Distance` | llr_19_config.8, llr_9_val.5 | input `abcdefghijkl` (L/3 = 4), candidate at distance 4: kept with `Max_Distance => 4`, dropped with the default 3 |
| `Test_Suggestion_Policy_Distance_Reaches_Report` | llr_19_config.8, llr_9_val.5, llr_15_diagnostics.8 | `Run` on `statuz` (sub-command `status`): the diagnostic has the `help:` suggestion line. With `Set_Suggestion_Policy (R, (Max_Distance => 0, others => <>))` it has none. Reuse the diagnostic-capture harness of `aclida_parse_diagnostics_tests.adb` (~533). |
| `Test_Suggestion_Policy_Count_Reaches_Report` | llr_19_config.8, llr_9_val.5, llr_15_diagnostics.8 | 4 equidistant sub-commands, `Max_Count => 2`: exactly two quoted names in the `similar commands exist:` line |
| `Test_Suggestion_Policy_Option_Reaches_Report` | llr_19_config.8, llr_15_diagnostics.8 | unknown `--verbos` with `--verbose`: suggested by default, not with distance 0 |
| `Test_Suggestion_Policy_Roots_Isolated` | llr_19_config.8 | two roots, distance 0 vs default, on the same input |
| `Test_Errors_Factories_Use_Default_Policy` | llr_19_config.8 | `Errors.Unknown_Command_Error ("statuz", ["status"])` has 1 suggestion; 5 equidistant candidates → `Get_Suggestion_Count = 3` |
| `Test_Suggestion_Policy_Size` | llr_19_config.8 (size guard; reuse the suite's tag convention for size checks if it has one) | `Suggestion_Policy'Size / 8 <= 8192` |

Migrations (behaviour unchanged unless stated; tags kept):
- `aclida_suggestions_tests.adb`:
  - `Suggestion_Count (X)` → `X'Length` (L213, L236). `Max_Suggestions` →
    `Default_Suggestion_Policy.Max_Count` (L236-237).
  - The routine `Test_Suggestion_Count` (L328, L346) is rewritten as
    `Test_Result_Holds_Only_Kept_Candidates` (every element's distance ≤ the limit;
    `'Length` = number kept).
  - `Test_Has_Suggestions_*` / `Test_Best_Suggestion_Empty` keep their intent.
- `aclida_parse_diagnostics_tests.adb:536-537`: `Sug.Suggestion_Count (X)` → `X'Length`.

### 4.4 New suite `aclida_error_styles_tests.{ads,adb}`

A new file, so W3-RF2's `aclida_error_tests.adb` stays untouched.

| Routine | `--@covers` | Check |
|---|---|---|
| `Test_Default_Error_Styles_Values` | llr_19_config.14 | four roles = red + bold, bright blue + bold, bright magenta, green |
| `Test_Error_Styles_Default_Byte_Identical` | llr_19_config.14 | `Format_Error_Color (E) = Format_Error_Color (E, Default_Error_Styles)` for an unknown-command error with suggestions. Its `Strip_Ansi` equals `Format_Error (E)`. |
| `Test_Error_Styles_Parameter` | llr_19_config.14 | four calls, each with one role set to the sentinel: the sentinel wraps respectively the error header, the command name, the argument name, a suggestion. `Format_Error_Color` forces true-colour caps (`errors.adb:238-266`), so it is observable without a seam. |
| `Test_Format_Suggestions_Styles_Parameter` | llr_19_config.14 | `Format_Suggestions (…, Styles => sentinel on Suggestion)` contains the sentinel on the live-caps path only when caps have colour; otherwise assert the text. Prefer a structural check: the result equals `Format_Suggestions (…)` when `Suggestion = Default_Error_Styles.Suggestion`. |
| `Test_Error_Msgids_Are_Fixed` | llr_19_config.7 | A spy callback via the root: `Run` an unknown command and an unknown option. Recorded msgids include `unknown command '{0}'` and `unknown option '{0}'` (ctxt `error`). |
| `Test_Override_Callback_Renames_Error` | llr_19_config.7, llr_16_i18n.7 | The callback renames `unknown command '{0}'` → `no such command: {0}` via `Compose_Identity` on a modified request (or literal replace + substitution). The diagnostic shows `no such command: statuz`. |
| `Test_Error_Styles_Size` | llr_19_config.14 (size guard) | `Error_Styles'Size / 8 <= 8192` |

### 4.5 New suite `aclida_compose_identity_tests.{ads,adb}`

Each routine is `--@covers llr_16_i18n.7` unless stated. The table runs on every back end
through `run-all-backends.sh`.

| Routine | Request → expected |
|---|---|
| `Test_Compose_Identity_No_Params` | `Msgid "Options:"`, 0 params → `"Options:"` |
| `Test_Compose_Identity_Substitutes_In_Order` | `"[env: {0}{1}]"`, params `NAME`, `, sensitive` → `"[env: NAME, sensitive]"` |
| `Test_Compose_Identity_Repeated_Token` | `"{0}-{0}"`, `x` → `"x-x"` |
| `Test_Compose_Identity_Out_Of_Range_Token_Verbatim` | `"{9} {1}"`, 1 param → `"{9} {1}"` |
| `Test_Compose_Identity_Malformed_Tokens_Verbatim` | `"{", "}", "{}", "{a}", "{123}", "{0", "x{"` with 1 param → each verbatim |
| `Test_Compose_Identity_Plural_Selection` | plural `"{0} file"` / `"{0} files"`, N = 1 → `"1 file"`; N = 2 → `"2 files"`; N = 0 → plural form |
| `Test_Compose_Identity_Non_ASCII_Params` | `"«{0}»"`, param `é—✓` → `"«é—✓»"` (UTF-8 source; build the expected value with `To_String_Type` of a `Wide_Wide_String` literal to be back-end neutral) |
| `Test_Compose_Identity_Is_Opt_In` (`--@covers llr_16_i18n.4`) | A callback that returns `Request.Msgid` makes the help show the literal `[default: {0}]`. A callback that returns `Compose_Identity (Request)` makes it show the substituted text. |

### 4.6 Facade suite, topic suite, 8 KiB probe

- `aclida_help_facade_tests.adb`:
  - `Styled_Header_Renderer` (`:117-125`) uses
    `Aclida.CLI.Help.Styles_Of (Document).Section_Header` instead of
    `Aclida.Defaults.Help_Styles.Section_Header`.
  - `Test_Renderer_Buffer_Materialised_With_Caps` (`:782-805`) keeps its observable:
    `Expected` built with `Termicap.Capabilities.Get`. That is the same cached value the
    document snapshots (P3), so the test stays green; the `:788` read becomes
    `Help.Default_Help_Styles.Section_Header`.
  - Drop `with Aclida.Defaults` if unused.
  - Extend `Test_Public_Help_Types_Within_8KiB` (`:990-1007`, keeps
    `--@covers llr_12_help.27`) with `Help.Help_Layout'Size / 8` and
    `Help.Help_Styles'Size / 8`.
- `libs/cli/tests/probe_help_surface/src/help_surface_probe.adb`: add
  `Check ("help_layout", Help.Help_Layout'Size / 8)` and
  `Check ("help_styles", Help.Help_Styles'Size / 8)` after the existing checks (`:86-93`).
  The script's awk pass picks them up; the script itself needs no change.
- `aclida_help_topic_tests.adb` `Test_Topics_Title_Default` (`:983-995`): replace the two
  `Aclida.Defaults` assertions with "the rendered help of a root with one topic contains
  the line `Topics:`" (keep `--@covers llr_13_help_topics.6`). Drop `with Aclida.Defaults`
  and the `use type String_Default_Func` (`:48`).
- Every other test unit that `with`s `Aclida.Defaults` (`aclida_help_tests.adb:41`,
  unused) compiles unchanged. Remove the unused `with` only if `-gnatwu` makes it an
  error.

---

## 5. example task

### 5.0 Oracle

```bash
for e in defaults_demo help_styles_demo showcase_app; do (cd libs/cli/examples/$e && alr build) ; done   # compile; link failure expected
```

### 5.1 `defaults_demo` (rewritten)

`src/defaults_demo.adb` (193 lines) demonstrates the four surfaces of TS §5:
1. `Aclida.Defaults` constants and exit codes (unchanged section).
2. `Aclida.Defaults.Terminal_Width := (Mode => Forced, Value => 60)` before generating
   help.
3. `Root.Set_Help_Layout (App, (Indent => 4, Column_Gap => 3, Left_Column_Cap_Percent => 30))`.
4. `Root.Set_Suggestion_Policy (App, (Max_Distance => 2, Max_Count => 1))`.
5. A translation callback that renames `Options:` → `Flags:` and delegates to
   `Aclida.CLI.I18n.Compose_Identity`.
6. `Aclida_Cli_Config.Max_Suggestion_Input_Length`.

Delete every `D.Config.*` / `String_Default_Func` use (L114-167). Update
`tests/defaults_demo.md` (bbt golden) to the new output. The expected text follows from
the design: default rendering is byte-identical, and the demo's own settings are
deterministic. `validate` re-runs it through `gmake e2e`; a mismatch goes back to
`example`. Update the `alire.toml` / `.gpr` comments.

### 5.2 `help_styles_demo` (rewritten)

`help_styles_demo_main.adb` (151 lines): build an `Aclida.CLI.Help.Help_Styles` from
`Default_Help_Styles` and change three roles. Apply it with `Root.Set_Help_Styles (App, …)`.
Show the "plain palette" recipe `(others => Aclida.Style.Default_Style)`. Show
`Errors.Format_Error_Color (E, Styles)` with a custom `Error_Styles`.

Remove the reads of the four removed roles (`Error_Hint`, `Suggestion_Invalid`,
`Example_Code`, `Hyperlink`: L94-100) and every `Aclida.Defaults.Help_Styles` use
(L71-131). `README.md`: "13 help roles + 4 error roles", not "17-field". Update
`tests/help_styles_demo.md`.

### 5.3 Others

- `showcase_app`: comments only (`src/showcase_app.adb:12,241`, `alire.toml:40`).
- `examples/README.md` §10 (`:136-150`): describe the new surfaces; drop "string
  expression functions", "the mutable `Config` record" and "function pointers". Update
  the help_styles_demo entry the same way.
- `help_demo`: **no change**. Its e2e golden must stay byte-identical.

---

## 6. implementation task

Oracle:

```bash
gmake test
libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string
gmake trace-check-code
tools/i18n_extract/scripts/regen_pot.sh       # after regenerating, must report no diff
```

### 6.1 `aclida-defaults.adb`

- Keep `Resolved_Terminal_Width` (read `Terminal_Width` instead of
  `Config.Terminal_Width`). Its body is the Termicap island.
- **Before deleting anything**, copy the 29 literals (L25-168) to their new call sites
  (P14).
- Delete the 29 bodies, `Default_Help_Styles` (L170-204; its 13 help roles move to
  `help.adb`, its 3 error roles plus `Command_Name` to `errors.adb`) and the elaboration
  block L206-250. Keep `with Termicap.Capabilities`; drop `Termicap.Downsampling` if
  `Adaptive` leaves with `Default_Help_Styles`.

### 6.2 `aclida-cli-suggestions.adb`

- Instantiate the distance generic with
  `Max_Length => Aclida_Cli_Config.Max_Suggestion_Input_Length` (add `with Aclida_Cli_Config;`).
- `Suggestion_Buffer is Suggestion_Array (1 .. Suggestion_Count'Last)`.
- `Insert_Sorted (Buffer; Item; Max_Distance : Suggestion_Distance)` drops items with
  distance above `Max_Distance`, so the prefix +1 in `Suggest_Option` can push a
  candidate out, as today.
- `Distance_Limit (Input; Max_Distance)`.
- `Suggest_*`:
  - return the empty array if `Policy.Max_Distance = 0` or `Policy.Max_Count = 0`;
  - otherwise collect, through an Off-island helper
    `Collect (…; Buffer : out Suggestion_Buffer; Count : out Natural) with Post => Count <= Suggestion_Count'Last`;
  - return `Buffer (1 .. Natural'Min (Count, Policy.Max_Count))`, from which the Post
    follows.
- `Edit_Distance` uses `Suggestion_Distance'Last` as the length pre-filter (P7).
- Delete `Count_Valid` and the `Suggestion_Count` body. `Has_Suggestions` /
  `Best_Suggestion` are now expression functions in the spec; delete their bodies.
- SPARK islands as P11.

### 6.3 `aclida-cli-help.adb`

- `Default_Help_Styles`: the 13 help roles, values copied from `aclida-defaults.adb:170-204`
  (`Adaptive` helper only if a help role uses it; none does). Body `SPARK_Mode => Off`.
- `Layout_Of` / `Styles_Of` / `Context_Of`: `Document.IR.Layout` / `.Styles` /
  `(IR.Layout, IR.Styles, IR.Caps)`.
- `Arity_Description (Arity, Required_Marker, Caps)` takes the body of
  `Get_Arity_Description` (L399-497): `Help_Styles.Required_Marker` → `Required_Marker`
  (L427, L480), `Caps` → parameter. `Get_Arity_Description` returns
  `Arity_Description (Arity, Required_Marker, Termicap.Capabilities.Get)`.

### 6.4 `aclida-cli-help-builder.adb`

- `Build_Help_Document` calls `Build_Help_Document_With_Capabilities (…, Width, Termicap.Capabilities.Get, Document)`.
- The latter holds today's body. Right after `Document.IR := new Help_Document_IR`
  (L1483) it sets `IR.Layout := Root.Get_Help_Layout (Root_Cmd)`,
  `IR.Styles := Root.Get_Help_Styles (Root_Cmd)` and `IR.Caps := Caps` (P9). The fillers
  receive `IR.Styles` / `IR.Caps` (thread a `Context : Rendering_Context` or the IR
  access through `Fill_Section`).
- **Replace:**
  - `Caps := Termicap.Capabilities.Get` at L894 / L950 → the snapshot.
  - Every `Aclida.Defaults.Help_Styles.<role>` (L900, 911, 915, 933, 961, 965, 967, 969,
    974, 979, 985, 990, 1021-1023, 1026) → `Styles.<role>`, with **L961 (`Usage:`) →
    `Styles.Usage_Prefix`** (llr_19_config.13).
  - The 11 `Config.X.all` → `To_String_Type ("<literal>")` with the same ctxt (titles
    L697, 801, 842, 1132, 1189, 1328, 1383, 1420; `DEPRECATED` L1071; built-in
    descriptions L617, 620).
  - `Builtin_Help_Long` / `Builtin_Version_Long` literals (L615, 618) →
    `Root.Builtin_Help_Long_Name (Root_Cmd)` / `Root.Builtin_Version_Long_Name (Root_Cmd)` (P5).
  - Calls of `Get_Arity_Description (A)` → `Arity_Description (A, Styles.Required_Marker, Caps)`.

### 6.5 `aclida-cli-help-renderer.adb`

Take `Context := Context_Of (Doc)` once in `Render` / `Render_Section`, and pass it down.

- **Layout:**
  - Delete the `Indent : Natural := 2` defaults (L782, 905, 949, 1035, 1081); callers
    pass `Context.Layout.Indent`.
  - Delete the `Gap : constant Natural := 2` locals (L752, 787, 910, 1040, 1086); use
    `Context.Layout.Column_Gap`.
  - `Lay.Percent_Of (Width, 40)` (L698) → `Context.Layout.Left_Column_Cap_Percent`.
  - P4 at L470, 1182, 1185, 1191.
- **Styles:** every `Aclida.Defaults.Help_Styles.<role>` read (L92-94, 258-378, 443, 470,
  475, 854-859, 876, 1049, 1141, 1154, 1166, 1186) → `Context.Styles.<role>`. Every
  `Termicap.Capabilities.Get` (L231, 1131, 1282) → `Context.Caps`.
- **Translator branch of `Annotation_Text` (L255-375):**
  - the templates are the literals `"[default: {0}]"`, `"Allowed: {0}"` and
    `"[env: {0}{1}]"`;
  - `Raw_Label` (L363) is `To_String_Type ("DEPRECATED")`;
  - the identity branch is unchanged (it already uses literals).
- `Shared_Options_Left_Width` / `Measure_Configured_Left_Width` pass the cap from the
  context.

### 6.6 `aclida-cli-help-list_layout.adb`

- `Measure_Definition_Width` uses `Cap_Percent` (L377).
- `Render_Definition_List` uses `Context.Layout.Column_Gap` (L416, used L434-444) and
  `Indent`.
- The `Help_Styles` reads (L87-89, 211, 235, 241, 344, 361) → `Context.Styles`; any
  default-caps `Aclida.Style.Render` call → `Context.Caps`.
- L353 `Config.Deprecated_Label.all` → `To_String_Type ("DEPRECATED")` (same ctxt).

### 6.7 `aclida-cli-i18n.adb`

`Compose_Identity`:
- pick the template (`Message_Plural` and `N /= 1` → `Msgid_Plural`, else `Msgid`);
- `W : constant Wide_Wide_String := To_Wide_Wide_String (Template)`;
- scan left to right. On `{`, call `Scan_Token`. If it is `Found` and
  `Index < Param_Count`, append `Params (Index + 1)` and continue after `Last`. Otherwise
  append the single `{` and continue;
- accumulate with the `String_Type` append of `String_Types`. No `Character` indexing on
  `String_Type` (TS §4.6).

`Scan_Token` is pure On code with a bounded loop over at most two digits.

### 6.8 `aclida-cli-errors.adb`

- `Default_Error_Styles`: values copied from the old `Error_Message`, `Command_Name`,
  `Argument_Name`, `Suggestion_Valid`.
- `Build_Error_Buffer (…; Styles)` (L149-232) replaces L151-153.
  `Build_Suggestions_Buffer (…; Styles)` (L70-143) replaces L74 and loops to the `Count`
  it is given, dropping `Max_Display_Suggestions` at L102 / L131.
- `Format_Error_Color` / `Format_Suggestions` pass `Styles`. `Format_Error` passes
  `Default_Error_Styles`.
- The factories (L302-345) call `Suggest_* (…, Sug.Default_Suggestion_Policy)` and use
  `Suggestions'Length` (L315, L338) (P6, P8). Keep the copy loop bounded by
  `Max_Error_Suggestions`.
- Fix the header comment at L10.

### 6.9 `aclida-cli-commands-root_command.adb`

- `New_Root_Command` (L920-963): `Result.Help_Style_Palette := Aclida.CLI.Help.Default_Help_Styles;`.
- Setter and getter bodies: plain field assignment and return.
- `Builtin_Help_Long_Name` / `Builtin_Version_Long_Name` (P5): introduce body constants
  `Builtin_Help_Long : constant String := "help"` and `Builtin_Version_Long := "version"`.
  The four factories `Create_Help_Flag`, `Create_Help_Flag_Fallback`,
  `Create_Version_Flag` and `Create_Version_Flag_Long_Only` take their long name from
  them. Check whether the parser pre-scan / completion literals (`root_command.adb`
  ~494, 667, 693, 819, 833) can use them too without a behaviour change. That is
  optional; do not chase the other units.
- **Suggestion sites:**
  - `Add_Suggestions` (L506-583): `Count := Suggestions'Length`; delete the
    `Sug.Max_Distance` filter (L515), because the result already holds only kept
    candidates.
  - `Add_Value_Suggestion (D; Arg; Value)` gains `Policy : Sug.Suggestion_Policy` and
    passes it to `Suggest_Command` (L613). Its two call lines (~4257, ~4332, **inside
    the W3-RC3 rewrite**: re-locate after the Rule 1 merge) pass
    `Root_Cmd.Suggestion_Settings`, or the root variable in scope.
  - The help unknown-command path (L2176), `Emit_Unknown_Option` (L5425) and the `Run`
    unknown-command path (L5828) pass `Get_Suggestion_Policy (Root)`. L5847 uses
    `Suggestions'Length > 0`.
- Do not touch §2.1 Rule 2 regions.

### 6.10 Test seam bodies (test project)

`aclida-cli-help-test_seam.adb` follows the §3.12 spec.
`aclida-cli-help-builder-test_seam.adb` implements:
- `Generate_Help_With_Capabilities`: `Build_Help_Document_With_Capabilities`, then
  `Renderer.Render (Doc, Root_Cmd)`, then `Help.Free` on every path, exception included,
  as `Generate_Help_Core` does at `root_command.adb:2551-2582`;
- `Build_With_Capabilities`.

### 6.11 Docs, `.pot`, extractor

- `docs/features.md`:
  - rewrite rows 240-241: "Project-wide defaults & constants" lists the constants,
    `Terminal_Width` and the exit codes; "Runtime default override" becomes "Per-root help
    layout, help styles and suggestion policy" with `Set_Help_Layout` /
    `Set_Help_Styles` / `Set_Suggestion_Policy`, plus "Framework wording replaced through
    the translation seam and `Compose_Identity`";
  - add the TS §5 migration note verbatim under a "Migration notes" heading (create it
    if absent);
  - update row 318 (`defaults_demo`).
- `docs/tech-specs/i18n.md` §4.4: replace the paragraph that derives templates from the
  active `Config` fragments with "templates are the published literals of §4.6". In §4.6,
  add the newly emitted msgids (P13) and the `Compose_Identity` recipe.
- `docs/tech-specs/config-v2.md`:
  - status line "Implemented (…)";
  - correct §8.6, which predicts no `.pot` change (P13), with a one-line dated note.
- `libs/cli/po/aclida_cli.pot`: regenerate with `tools/i18n_extract/scripts/regen_pot.sh`.
  Review the diff, which should match P13: new entries, a shorter comment list, no
  removed framework entry.
- `tools/i18n_extract/src/{i18n_extract-walk.adb:323, i18n_extract-pot.adb:236, i18n_extract.ads:31}`:
  comment wording only ("Config-derived" → "IR-carried pass-through"). The `.pot` header
  comment text changes accordingly.
- `docs/architecture/03-building-blocks.md` / `06-shell-completion.md`: already amended
  by the architecture task. Check only.

---

## 7. prove task

Targets:
- `aclida-cli-suggestions.ads/.adb`, newly SPARK (P11);
- `aclida-cli-i18n.ads/.adb` (`Compose_Identity`, `Scan_Token`);
- the help spec queries `Layout_Of` / `Styles_Of` / `Context_Of` (`help.adb`, On).

Procedure (as in the help-extension-contract-v2 plan, §7):
1. **Baseline** on the merged pre-`ads` commit, in a scratch worktree:
   `alr exec -- gnatprove -P aclida_cli.gpr --level=2 -j0 -u aclida-cli-help.adb aclida-cli-i18n.adb --report=fail`.
   Suggestions has no baseline (not SPARK before).
2. **Same command** on the feature tip, plus `aclida-cli-suggestions.adb`.
3. **Acceptance:**
   - both `Suggest_*` Posts are proved, along with every run-time check in the On parts
     of `suggestions.adb`;
   - the `Scan_Token` Post is proved, along with every run-time check in
     `Compose_Identity` / `Scan_Token`;
   - the `Compose_Identity` Post is proved, or replaced as allowed in §3.8 (recorded);
   - no **new** unproved check in `help.adb` relative to the baseline;
   - no `pragma Assume`, no suppressed check.

   If the Suggestions On scope cannot be analysed (e.g. `String_Types` or the `distance`
   generic is not SPARK-annotated), narrow the On scope to `Suggest_*` and its local
   arithmetic and record why. If even that fails, write a `Q` to `questions.md` and stop.
4. Run `gmake trace-check-proof`. It must find the PROOF evidence for llr_19_config.8 and
   llr_16_i18n.7, the `--@covers` lines above the `Post` aspects. If it fails only on
   KI-039 crate-level redness, record "proof evidence: per-unit comparison above".
5. Report the table (unit → baseline unproved → feature unproved) in `notes.md`.

---

## 8. validate task

```bash
gmake format && git diff --exit-code
gmake build
gmake test
libs/cli/tests/scripts/run-all-backends.sh standard wide_string wide_wide_string vss uxstring   # P2: all five (help surface probe per backend)
gmake e2e                       # help_demo golden byte-identical; defaults_demo / help_styles_demo goldens
tools/i18n_extract/scripts/regen_pot.sh
gmake trace-check
gmake report
```

Also confirm the following:
- `grep -rn "Aclida.Defaults.Config\|Help_Styles_Configuration\|String_Default_Func\|Defaults_Category\|_Default'Access\|Max_Completion_Items\|Max_Display_Suggestions" libs/ docs/guide`
  is empty; tech-spec history excluded.
- `grep -rn "llr_19_config\.[5679]" libs/cli/tests/src` lists only the routines of §4.
- `Aclida.Defaults` declares none of the items llr_19_config.1 excludes (review evidence
  for .1).

The report goes to `workflow/config-v2/validate.md`.

---

## 9. Risks

| Risk | Task | Mitigation |
|---|---|---|
| W3 lines land after `ads` starts | orchestrator, all | Rule 1 (merge first); otherwise Rule 2 and the §2.1 table; re-locate by symbol |
| `Suggestion_Count` subtype vs function clash | ads | P6 deletes the function; callers migrate to `'Length` |
| Elaboration: a constant initialised from `Default_Help_Styles` / `Default_Error_Styles` raises `Program_Error` | ads, test-generation, example | P12; reviewers grep `constant .* := .*Default_(Help|Error)_Styles` at library level |
| Expression function used in a contract before its declaration (W2-COV) | ads | P12 ordering per §3.3 / §3.4 |
| Default output drifts (golden, i18n byte identity) | implementation | P14 verbatim literals; P4 multiples are identity at 2; `help_demo` e2e; `Test_Override_Callback_Renames_Help_Texts` compares the rest |
| Style tests invisible without a TTY | test-generation | P3 seam with explicit caps; `Format_Error_Color` already forces colour |
| `CLI_Error` growth / stack | implementation | P8 keeps the storage at 3 |
| Back-end portability (`Compose_Identity`, literals) | implementation, validate | `Wide_Wide_String` scan, `To_String_Type` literals; uxstring + wide_wide_string at implementation, all five at validate |
| String handling uses `Character` on `String_Type` | implementation | forbidden (TS §4.6); review checks `Compose_Identity` |
| SPARK On for Suggestions not analysable | prove | narrow the On scope, then escalate (§7.3) |
| `trace-check-code` cannot resolve objects / constants in `implemented_by` | ads | stop and ask (§3.0); do not edit requirements |
| `.pot` diff surprises | implementation | P13 predicts the exact delta |
| Public records too large | test-generation, validate | P15 size assertions; probe per back end |
| Pre-`Run` built-in names | implementation | P5 single constant shared with the factories; two tests |
