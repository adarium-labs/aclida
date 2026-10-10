# help-extension-contract-v2 — implementation blueprint (plan task)

Feature slug `help-extension-contract-v2`; branch `track2/help-contract-v2`; base for
this plan: `2d0fe04`. Inputs: tech spec `docs/tech-specs/help-extension-contract-v2.md`
(cited "TS §n"), ADR-0036 (accepted), LLRs `requirements/llr/llr_12_help.yaml` .21–.29
(+ amended .1 .3 .4–.7 .14–.16 .20) and `llr_17_env.yaml` .19/.20, human answers A1–A5
in `questions.md`.

Line numbers below refer to the tree at `2d0fe04`. Re-locate by symbol name if a file
has moved. Every downstream agent must read §0 (decisions) and §1 (map) and its own
section. They must not read the other tasks' sections as instructions.

---

## 0. Decisions taken by this plan (binding on the downstream tasks)

These choices are within what the tech spec permits. None changes the design; each one
closes an implementation question the tech spec left open.

| # | Decision | Why |
|---|---|---|
| P1 | **Chain:** ads → test-generation → example → implementation → **prove** → validate → review. The prove task **is** in the chain, with the KI-039 acceptance of §7 (no new unproved check on the touched units, compared with a baseline). It does **not** use the generic `gmake prove` exit 0, because `libs/cli` is red today. | plan.md, TS §6 |
| P2 | **String handling changes: YES.** There are new `String_Type` accessors, `Terminal_Buffer` returns, and `Strip_Ansi` on renderer output. The implementation and validate gates run `libs/cli/tests/scripts/run-all-backends.sh` on **all five** backends, not just the two the generic oracle names. | TS §0.3, G5 |
| P3 | **`Render_Section` produces its colour-off text by `Aclida.Style.Strip_Ansi`.** It renders the section with the default path (process caps, as today), then returns `Aclida.Terminal.Plain (Aclida.Style.Strip_Ansi (Text))`. No `Caps` parameter is threaded through the renderer / list-layout bodies. This is valid because the help layout measures with `Aclida.Style.Visible_Width` and never branches on `Caps` (checked: no `Caps.` field read in `help-renderer.adb` / `help-layout.adb`). `Aclida.Style.Render` documents `Strip_Ansi (Render (S, T, C)) = T`. As a side effect, the `Terminal_Buffer` invariant holds even if application text contained ESC. **Fallback** (only if a test proves a difference): thread a `Caps : Termicap.Capabilities.Terminal_Capabilities` parameter through the internal renderer and `List_Layout.Render_Definition_List`, with `Color => None`. | llr_12_help.25 "colour disabled, no style span" |
| P4 | **In-place construction uses seeds held in the IR.** `Formal_Vectors.Append` needs an element value, and a Help_Section-sized stack temporary is what A20/A22 removed. So `Help_Document_IR` gains three default-initialised seed components: `Seed_Section : Help_Section`, `Seed_Entries : Section_Content (Content_Definition_List)` and `Seed_Groups : Section_Content (Content_Group_List)` (the constrained ones need no aggregate). The builder appends `IR.Seed_Section` and switches the content with `Sec.Content := IR.Seed_Groups` / `IR.Seed_Entries` (a heap-to-heap copy). It fills the slot through `Section_Vectors.Reference`. Groups are appended from one library-level `Blank_Group : constant Section_Group` in the builder body (47–121 KB of static data, negligible init cost). Cost: the IR grows by about one section plus one list (about +12 % of 12–31 MB), paid only while a document is built. Rejected: library-level section seeds, because every application would initialise about 2 × 0.75–1.9 MB of controlled strings at elaboration even when it never prints help. | A3, llr_12_help.29 |
| P5 | **Aliasing (verified by a throwaway GNAT 16 compile).** `Reference` / `Constant_Reference` need an *aliased* vector. A discriminant-dependent component may be the actual if it is declared `aliased`; a plain `in out` formal may not ("actual for aliased formal "Container" must be aliased object"). Therefore: `Section_Content.Entries`, `Section_Content.Groups` and `Section_Group.Entries` become **`aliased`** components, and every internal routine that must take a reference into a list it receives gets an **`aliased in out`** formal (`Help.Builder.Append_Group_Entry`, `Append_To_Group`, the in-place sort). | compile check, GNAT 16.1 |
| P6 | **Registry / command copies stay heap copies, released explicitly and counted.** `Reg_Ptr` / `Cmd_Ptr` at `help-builder.adb:1616-1617` get `Unchecked_Deallocation` on the normal path and in an exception handler. Each `new` / free pair updates the builder live-allocation counter. A by-reference registry accessor on `Root_Command` would add public API not in any LLR (TS §5.10 allows "freed explicitly"). | A5, llr_12_help.29 |
| P7 | **Builder live-allocation counter (A5).** `Live_Builder_Allocations : Natural := 0;` plus `Note_Builder_Allocated` / `Note_Builder_Freed` go in the **private part of `Aclida.CLI.Help.Builder`**. It counts every heap object the builder allocates other than the IR (which `Live_Help_Documents` already counts). It is exposed **only** through the test-project seam `Aclida.CLI.Help.Builder.Test_Seam.Live_Builder_Allocation_Count`. | A5 |
| P8 | **`Is_Built` gets its completion in the private part** (`is (Document.IR /= null)`), so the provers and the queries' preconditions see it from the spec. The body completion at `help.adb:35-36` is deleted. | TS §6, G3 |
| P9 | The renderer body's internal `procedure Render_Section (Acc; Sec; Width; Root; Options_Left)` (`help-renderer.adb:1121`) is **renamed `Append_Default_Section`**. The public `Render_Section` function then has no homograph-like neighbour. | clarity |
| P10 | **Trace of the compile probes.** The TEST layer is built by the tracer over `TEST_CRATES` (`Makefile:76`). Today `probe_help_surface` is not in it, so a `--@covers` in a probe source is invisible to `gmake trace-check`. Therefore: (a) llr_12_help.27 gets a real **AUnit** test (the size assertions run in-suite on every backend) **and** the probe assertion. (b) llr_12_help.28 is covered by the negative probes, made visible by a new Makefile variable `TRACE_ONLY_TEST_CRATES := libs/cli/tests/probe_help_surface`, which `test-inventory` iterates (§4.6). `ALL_TEST_CRATES` and `TEST_CRATES` are **not** changed, so `gmake test` never tries to build the probes as a suite. | trace gate |
| P11 | **Negative probe 7** (v1-profile callback) uses `function (Document : Help.Help_Document; Section : Help.Section_Index) return String_Type`, the most likely half-migration. A literal v1 profile would fail earlier with "Help_Section not visible" and would not pin `Renderer_Func`. The GNAT marker is captured from a real run (§4.5). | TS §9.4 |
| P12 | **Correction to TS §10.1:** an end-to-end golden **does** cover `help_demo` (`libs/cli/examples/help_demo/tests/help_demo.md:64-87`, the 80-column box). The migrated renderer must stay **byte-identical**. `gmake e2e` / `tools/run_e2e.sh --all-backends` is the check. | e2e |
| P13 | Hidden-section semantics stay unchanged in the builder. A section is still **built** (same i18n `Tr` calls, same order) and then dropped (`Delete_Last`) when `Root.Is_Section_Hidden` holds or its builder reports it invisible. Skipping the build of a hidden section would change the translation-request sequence that the i18n spy tests observe. | behaviour preservation |

---

## 1. Requirement → declaration → test → body map

| LLR | Declaration(s) (`implemented_by` spelling) | Test routine(s) (`--@covers`) | Body |
|---|---|---|---|
| llr_12_help.21 | `Aclida.CLI.Help.Renderer_Func` (v2 profile); `Root_Command.Set_Section_Renderer` (doc) | facade suite: `Test_Renderer_Receives_Handle_And_Position`, `Test_Renderer_Buffer_Materialised_With_Caps`, `Test_Renderer_Empty_Buffer_Renders_Nothing`, `Test_Renderer_Not_Called_For_Hidden_Section`; pipeline suite (migrated): `Test_Render_Custom_Renderer_Invoked`, `Test_Set_Section_Renderer_Invoked`, `Test_Clear_Section_Renderer_Restores_Default`; negative probe 7 | `help-renderer.adb` `Render` (with Root) |
| llr_12_help.22 | `Section_Index`, `Group_Index`, `Entry_Index`, `Section_Count`, `Document_Width`, `Application_Name`, `Kind_Of`, `Find_Section`, `Has_Section` | facade suite: `Test_Document_Queries`, `Test_Find_Section_Present_And_Absent`, `Test_Index_Subtype_Bounds`, `Test_Document_Query_On_Unbuilt_Handle_Fails`, `Test_Kind_Of_Past_Count_Fails`; migrated pipeline `Test_Build_Width_Propagated` (+ .22) | `help.adb` |
| llr_12_help.23 | `Title_Of`, `Description_Of`, `Is_Visible`, `Content_Kind_Of`, `Text_Of`, `Is_Wrapped_On_Render`, `Group_Count` | facade suite: `Test_Section_Titles`, `Test_Section_Content_Kinds`, `Test_Free_Text_Queries`, `Test_Group_Count_Normalised`, `Test_Text_Of_On_List_Section_Fails` | `help.adb` |
| llr_12_help.24 | `Group_Title`, `Group_Description`, `Group_Display_Priority`, `Group_Overflow_Count`, `Is_Overflow_Group`, `Entry_Count`, `Entry_At` | facade suite: `Test_Definition_List_As_One_Group`, `Test_Group_List_Order_And_Metadata`, `Test_Entry_At_Round_Trips`, `Test_Overflow_Group_Exposed`, `Test_Entry_Count_Bounded`; migrated layout/topic/exit-code tests (+ .24) | `help.adb` |
| llr_12_help.25 | `Aclida.CLI.Help.Renderer.Render_Section` | facade suite: `Test_Render_Section_Concatenation_Equals_Plain_Render`, `Test_Render_Section_Unstyled`, `Test_Render_Section_Ignores_Override`, `Test_Render_Section_Decoration`, `Test_Render_Section_Default_Options_Format` | `help-renderer.adb` |
| llr_12_help.26 | `Aclida.CLI.Help` (mode `in` limited handle), `Help.Renderer`, `Root_Command` | migrated pipeline: `Test_Generate_Help_Releases_On_Raising_Renderer`, `Test_Render_Releases_Merged_List_On_Raising_Renderer` (+ .26); facade suite: `Test_Nested_Generate_Help_From_Renderer`; stack probe suite: `Test_Custom_Renderer_Fits_8MiB_Stack` | `root_command.adb` `Generate_Help_Core` (unchanged), renderer |
| llr_12_help.27 | `Aclida.CLI.Help`, `Help.Renderer` | facade suite: `Test_Public_Help_Types_Within_8KiB`; probe `help_surface_probe.adb` (assertion, `--@covers` in its body) | — |
| llr_12_help.28 | `Aclida.CLI.Help`, `Aclida.CLI.Help.List_Layout`, `Aclida.CLI.Help.Layout` | negative probes 1–7 (`--@covers llr_12_help.28` in each probe main's body, traced via P10) | spec placement |
| llr_12_help.29 | `Aclida.CLI.Help.Builder`, `Help.Builder.Build_Help_Document` | facade suite: `Test_Repeated_Builds_Leave_No_Builder_Allocation`, `Test_Builder_Temporaries_Released_Before_Render`, `Test_Raising_Renderer_Leaves_No_Builder_Allocation` | `help-builder.adb` |
| amended .1 | + `Aclida.CLI.Help.List_Layout` | existing `--@covers llr_12_help.1` tests keep it after migration | — |
| amended .3 | (mechanism refined) | existing custom-renderer tests keep `.3` and add `.21` | — |
| amended .4–.7 .14–.16 .20 | + `Help.List_Layout` | existing annotation/layout tests, migrated to the layout fixture, keep their ids | `help-list_layout.adb` (moved code) |
| llr_17_env.19 / .20 | `Description_Of`; `Group_Title` / `Group_Description` / `Group_Display_Priority` | existing env tests (output-based, unchanged). Add `--@covers llr_17_env.19` / `.20` to the facade tests that read an env section's description / groups (`Test_Env_Section_Description_Via_Facade`, `Test_Group_List_Order_And_Metadata`) | — |

---

## 2. Ordering constraints and file ownership

```
ads ──► test-generation ──► example ──► implementation ──► prove ──► validate ──► review
```

* After **ads**, the library **does not build**. The existing bodies (`help.adb`,
  `help-layout.adb`, `help-renderer.adb`, `help-builder.adb`) reference declarations
  that moved or changed, and the new spec functions have no body. This is expected
  until **implementation**. The ads / test-generation / example oracles therefore use
  `-gnatc` semantic checks on named units (commands in §3.0, §4.0, §5).
* **test-generation** must not read any `.adb` of `libs/cli/src`. It reads the
  `.ads`, the LLRs, this plan and the existing tests it migrates.
* **example** touches only `help_demo`.
* **implementation** must not touch test routines, probes, scripts, examples or
  requirements. It owns the library bodies, the two seam bodies, docs and `.pot`.
* `existing/` and `requirements/signoffs.yaml` are untouchable for every task. No task
  edits requirements: the LLR `status` moves to `implemented` at merge time, by the
  orchestrator.

| Task | May create / modify | Must not touch |
|---|---|---|
| ads | `libs/cli/src/aclida-cli-help.ads`, `aclida-cli-help-layout.ads`, **new** `aclida-cli-help-list_layout.ads`, `aclida-cli-help-renderer.ads`, `aclida-cli-help-builder.ads`, `aclida-cli-commands-root_command.ads` (doc comment of `Set_Section_Renderer` only), `libs/cli/tests/src/aclida-cli-help-test_seam.ads`, `libs/cli/tests/src/aclida-cli-help-builder-test_seam.ads` | any `.adb`, tests, examples, docs, requirements |
| test-generation | `libs/cli/tests/src/aclida_help_facade_tests.{ads,adb}` (new), `aclida_help_pipeline_tests.{ads,adb}`, `aclida_help_layout_tests.adb`, `aclida_help_topic_tests.adb`, `aclida_exit_code_tests.adb`, `aclida_help_stack_probe_tests.adb`, `aclida_cli_tests.adb` (register the new suite), `libs/cli/tests/probe_help_surface/src/*` (the positive probe and the new negative sources), `libs/cli/tests/scripts/check_help_surface.sh`, `Makefile` (P10 variable + `test-inventory` loop only) | `libs/cli/src/*`, the seam **bodies** (implementation writes them), examples, requirements |
| example | `libs/cli/examples/help_demo/src/help_demo_scenarios.adb`, `help_demo/src/help_demo.adb` (comment), `help_demo/alire.toml` (description comment) | everything else (`tests/help_demo.md` golden must keep passing unchanged) |
| implementation | `libs/cli/src/aclida-cli-help.adb`, `aclida-cli-help-layout.adb`, **new** `aclida-cli-help-list_layout.adb`, `aclida-cli-help-renderer.adb`, `aclida-cli-help-builder.adb`, the two seam **bodies** `libs/cli/tests/src/aclida-cli-help-test_seam.adb` and `aclida-cli-help-builder-test_seam.adb` (they implement seam specs the ads task froze — the only files under `tests/` implementation may touch), `docs/features.md`, `docs/known-issues.md`, `docs/architecture/03-building-blocks.md`, `docs/tech-specs/help-extension-contract-v2.md` (status line only), the regenerated `.pot`, `workflow/help-extension-contract-v2/notes.md` | test routines, probes, scripts, examples, requirements, specs (a spec defect goes back to ads through `questions.md`) |
| prove | `workflow/help-extension-contract-v2/notes.md` (proof report), proof annotations **in bodies** only if needed (loop invariants in `help.adb`); no `pragma Assume`, no suppressed checks | specs' contracts, tests |
| validate | `workflow/help-extension-contract-v2/validate.md` (report) | everything else (never fixes) |

---

## 3. ads task

### 3.0 Oracle for this feature

```bash
cd libs/cli
for u in aclida-cli-help.ads aclida-cli-help-layout.ads aclida-cli-help-list_layout.ads \
         aclida-cli-help-renderer.ads aclida-cli-help-builder.ads aclida-cli-commands-root_command.ads; do
  alr exec -- gprbuild -P aclida_cli.gpr -c -u -gnatc src/$u || exit 1
done
cd tests && for u in aclida-cli-help-test_seam.ads aclida-cli-help-builder-test_seam.ads; do
  alr exec -- gprbuild -P aclida_cli_tests.gpr -c -u -gnatc src/$u || exit 1
done
cd ../../.. && gmake trace-check-code
```

`alr build` failing in existing **bodies** is expected (see §2). `trace-check-code` must
resolve every `implemented_by` name of §1. Add these `@relation` tags:
`@relation(FUNC-HELP-004)` on the facade and the callback, `@relation(FUNC-HELP-001)` on
the IR / private-part changes and the builder counter, `@relation(FUNC-HELP-002)` on
`Render_Section`. Every new declaration gets a doc comment in the CODING_STYLE format
(`@param` / `@return`). The package headers ("Purpose / Responsibilities / Design Notes /
SPARK Status") must describe the v2 surface; drop every mention of applications
receiving `Help_Section`.

Compile order (each unit only depends on units above it).

### 3.1 `libs/cli/src/aclida-cli-help.ads` (changed)

Context clauses: add `with Aclida.Terminal;` (crate `aclida_terminal`, already reachable
through `config/aclida_cli_config.gpr:3`). Keep `SPARK_Mode` on the package.

**Visible part, in this order:**

1. Unchanged: `Section_Kind`, `Annotation_Kind`, `Annotation`, `Details_Equal`,
   `Annotations_Equal`, `Max_Annotations_Per_Entry`, `Annotation_Vectors`,
   `Annotation_List`.
2. `Definition_Entry` record, unchanged and still public. **Move** the
   `Definition_Entries_Equal` expression function and `Definition_Vectors` /
   `Definition_List` to the private part.
3. `Max_Entries_Per_Section`, `Max_Groups_Per_Section`, `Max_Sections` (move `Max_Sections`
   up from line 311 so it precedes the subtypes) — public constants.
4. `type Section_Content_Kind is (Content_Free_Text, Content_Definition_List, Content_Group_List);`
   stays public.
5. **New index subtypes** (TS §4.2):
   ```
   subtype Section_Index is Positive range 1 .. Max_Sections;
   subtype Group_Index   is Positive range 1 .. Max_Groups_Per_Section;
   subtype Entry_Index   is Positive range 1 .. Max_Entries_Per_Section;
   ```
6. `type Help_Document is limited private;`, `function Is_Built (Document : Help_Document) return Boolean;`
   (completion in the private part, P8), `procedure Free (Document : in out Help_Document) with SPARK_Mode => Off;` — doc comments unchanged except the "full IR reachable…" paragraph
   now says "reachable only from this package's private part, its child bodies, the private child
   List_Layout and the test-project seams".
7. **Document-level queries** — exactly TS §5.1, in this order (Kind_Of before Find_Section,
   its Post uses it):
   * `function Section_Count (Document : Help_Document) return Natural with Pre => Is_Built (Document), Post => Section_Count'Result <= Max_Sections;`
   * `function Document_Width (Document : Help_Document) return Positive with Pre => Is_Built (Document);`
   * `function Application_Name (Document : Help_Document) return String_Type with Pre => Is_Built (Document);`
   * `function Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Kind with Pre => Is_Built (Document) and then Section <= Section_Count (Document);`
   * `function Find_Section (Document : Help_Document; Kind : Section_Kind) return Natural with Pre => Is_Built (Document), Post => Find_Section'Result <= Section_Count (Document) and then (Find_Section'Result = 0 or else Kind_Of (Document, Find_Section'Result) = Kind);`
   * `function Has_Section (Document : Help_Document; Kind : Section_Kind) return Boolean is (Find_Section (Document, Kind) > 0) with Pre => Is_Built (Document);`
8. **Section-level queries** — exactly TS §5.2: `Title_Of`, `Description_Of`, `Is_Visible`,
   `Content_Kind_Of` (Pre `Is_Built and then Section <= Section_Count`); `Text_Of`,
   `Is_Wrapped_On_Render` (Pre adds `and then Content_Kind_Of (Document, Section) = Content_Free_Text`);
   `Group_Count` with the `case` Post of TS §5.2 (0 / 1 / `<= Max_Groups_Per_Section`).
9. **Group-level queries** — exactly TS §5.3: `Group_Title` (Post: definition-list ⇒
   `Length (Group_Title'Result) = 0`), `Group_Description`, `Group_Display_Priority return Integer`,
   `Group_Overflow_Count return Natural`, `Is_Overflow_Group return Boolean`,
   `Entry_Count return Natural` (Post `<= Max_Entries_Per_Section`). Common Pre:
   `Is_Built (Document) and then Section <= Section_Count (Document) and then Group <= Group_Count (Document, Section)`.
10. **Entry query** — TS §5.4: `function Entry_At (Document; Section : Section_Index; Group : Group_Index; Position : Entry_Index) return Definition_Entry`
    with Pre adding `and then Position <= Entry_Count (Document, Section, Group)`.
11. **`Renderer_Func` v2** (TS §4.3, doc comment verbatim from TS §4.3, including the
    "Handle lifetime" sentence and the remark that `'Unchecked_Access` is outside the contract):
    `type Renderer_Func is access function (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;`
12. Unchanged: `Example_Entry`, `Examples_Equal`, `Max_Examples`, `Example_Vectors`,
    `Example_Vector`, `Example_Count`, `Make_Example`, `Get_Arity_Description`,
    `Get_Option_Arity_Description`.

Mark every query's doc comment with `@relation(FUNC-HELP-004)`. Each query states its
result (TS wording) and "total under its precondition, no side effect". All queries are
plain functions in the SPARK spec. No `Global` aspect is needed: they read only through
the `in` handle.

**Private part, in this order:**

1. `function Is_Built (Document : Help_Document) return Boolean is (Document.IR /= null);` —
   placed after the full type of `Help_Document` (Ada allows the completion of a visible
   function by an expression function in the private part).
2. `Definition_Entries_Equal`, `Definition_Vectors`, `subtype Definition_List` (moved verbatim).
3. `type Section_Group` — moved verbatim except **`Entries : aliased Definition_List (Max_Entries_Per_Section);`** (P5); `Section_Groups_Equal`, `Group_Vectors`, `subtype Group_List` (moved).
4. `type Section_Content` — moved; the list components become **`aliased`**:
   `Entries : aliased Definition_List (Max_Entries_Per_Section);` /
   `Groups : aliased Group_List (Max_Groups_Per_Section);`. Free-text variant:
   give `Wrap_On_Render : Boolean := False` a default (seed copies must be fully initialised).
5. `type Help_Section` — moved; give defaults `Kind : Section_Kind := Section_Custom;`
   `Visible : Boolean := True;` (seeds, P4); `Help_Sections_Equal` moved.
6. `Section_Vectors` / `Section_Vector` (unchanged).
7. `type Help_Document_IR` — keep `Sections : aliased Section_Vector (Max_Sections)`,
   `Width`, `App_Name`; **add** (P4), each with a one-line comment "builder seed, never
   rendered":
   ```
   Seed_Section : Help_Section;                              --  default-initialised blank section
   Seed_Entries : Section_Content (Content_Definition_List); --  empty definition-list content
   Seed_Groups  : Section_Content (Content_Group_List);      --  empty group-list content
   ```
   Update the record's comment ("12-31 MB" stays approximately true; mention the seeds).
8. `Help_Document_IR_Access`, `Help_Document` full type, `Live_Help_Documents`,
   `Live_Merged_Lists`, the four `Note_*` procedures — unchanged.

### 3.2 `libs/cli/src/aclida-cli-help-layout.ads` (changed)

Delete `Measure_Definition_Width` (lines 66-81) and `Render_Definition_List` (83-108) and
their comment blocks. Keep `Percent_Of`, `Word_Wrap`, `Hanging_Wrap`, `Wrap_Lines`,
`Pad_Right` with their contracts unchanged. Rewrite the header: the purpose becomes "public
`String_Type` wrapping / padding primitives for help rendering and custom section renderers";
the responsibilities list the five primitives; Design Notes say that the definition-list
primitives live in the private child `Aclida.CLI.Help.List_Layout` (ADR-0036, A2); SPARK
status is unchanged.

### 3.3 `libs/cli/src/aclida-cli-help-list_layout.ads` (new, private child)

```
private package Aclida.CLI.Help.List_Layout
  with SPARK_Mode
is
   function Measure_Definition_Width (Entries : Definition_List; Width : Positive) return Natural
   with Post => Measure_Definition_Width'Result <= Width;

   function Render_Definition_List
     (Entries : Definition_List; Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
      return String_Type;
end Aclida.CLI.Help.List_Layout;
```

Copy both subprograms' doc comments and `@relation` tags from the old `help-layout.ads`.
The header follows CODING_STYLE: purpose "definition-list layout primitives over the private
`Definition_List`, reachable only by the help subsystem and the test seams (ADR-0036, A2,
llr_12_help.28)"; External Effects none; SPARK On (Silver target, KI-039). The visible part of
a private child sees the parent's private part, so `Definition_List` is nameable. Add
`with String_Types; use String_Types;` if `String_Type` is not directly visible through the
parent's `use` (it is not: `use` clauses do not inherit). Add `@relation(FUNC-HELP-001)`
`@relation(FUNC-HELP-005..008)` as on the moved functions.

### 3.4 `libs/cli/src/aclida-cli-help-renderer.ads` (changed)

* Add `with Aclida.Terminal;`.
* Rewrite the header: Purpose "default visitor over a built `Help_Document`, the per-section
  override dispatch, and `Render_Section` (default rendering of one section for custom
  renderers)". Replace "Delegate definition-list layout to Help.Layout.Render_Definition_List"
  with "…to the private child Help.List_Layout". Design note: an override's `Terminal_Buffer` is
  materialised with `Aclida.Terminal.Render_To_String_Type` against `Termicap.Capabilities.Get`
  (llr_12_help.21), and `Render_Section`'s interim unstyled output is recorded (TS §5.5).
* `Render` overloads unchanged (signatures, Pre).
* **New**, after the overloads, with the doc comment of TS §5.5 (plus a sentence: "text is
  the default rendering with colour disabled; no style span until the ADR-0019 renderer
  migration"):
  ```
  function Render_Section (Doc : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index)
     return Aclida.Terminal.Terminal_Buffer
  with Pre => Aclida.CLI.Help.Is_Built (Doc) and then Section <= Aclida.CLI.Help.Section_Count (Doc);
  --  @relation(FUNC-HELP-002) @relation(FUNC-HELP-004)
  ```

### 3.5 `libs/cli/src/aclida-cli-help-builder.ads` (changed)

* Visible part: `Build_Help_Document` unchanged (signature, `Post => Is_Built (Document)`).
  Its doc comment gains: "Sections, groups and entries are constructed in place in the heap IR;
  the build allocates no temporary that outlives it (llr_12_help.29)".
* Private part:
  * `Append_Group_Entry` keeps its name, parameters and Pre, but the first formal becomes
    **`Groups : aliased in out Aclida.CLI.Help.Group_List`** (P5). This is legal: a public
    child's private part sees `Help`'s private part.
  * **New** (P7):
    ```
    --  Builder heap objects allocated and not yet released (registry and command copies;
    --  the IR itself is counted by Help.Live_Help_Documents).  Observed only through the
    --  test-project seam Help.Builder.Test_Seam (A5, llr_12_help.29).
    Live_Builder_Allocations : Natural := 0;
    procedure Note_Builder_Allocated with SPARK_Mode => Off;
    procedure Note_Builder_Freed with SPARK_Mode => Off;
    ```

### 3.6 `libs/cli/src/aclida-cli-commands-root_command.ads` (doc comment only)

Change only the comment above `Set_Section_Renderer` (lines 1728-1732). It keeps the existing
two lines and adds three: "The override pulls its section through the `Aclida.CLI.Help` query
functions (handle + position), may reuse `Help.Renderer.Render_Section`, and returns an
`Aclida.Terminal.Terminal_Buffer` (never ANSI in a `String_Type`). The handle is valid for the
duration of the call only (ADR-0036)." Signatures stay unchanged.

### 3.7 `libs/cli/tests/src/aclida-cli-help-test_seam.ads` (changed, test project)

Remove `Help_Section_Access`, `Section_Count`, `Section_Reference`, `Width`, `App_Name`, which
are superseded by the public facade. Keep `Live_Document_Count`, `Live_Merged_List_Count`. Add
the **layout fixture** (TS §9.1). Its visible part names only public types:

```
procedure Reset_Layout_Fixture;
--  Empties the seam-owned heap Definition_List (allocates it on first use).
procedure Append_Layout_Entry (Item : Aclida.CLI.Help.Definition_Entry)
with Pre => Layout_Fixture_Count < Aclida.CLI.Help.Max_Entries_Per_Section;
function Layout_Fixture_Count return Natural;
function Measure_Layout_Fixture (Width : Positive) return Natural
with Post => Measure_Layout_Fixture'Result <= Width;
--  Help.List_Layout.Measure_Definition_Width over the fixture.
function Render_Layout_Fixture (Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
   return String_Type;
--  Help.List_Layout.Render_Definition_List over the fixture.
```

`Layout_Fixture_Count` must be declared before `Append_Layout_Entry` (its Pre uses it).
Update the header (responsibilities: live counters + layout fixture; the facade replaces the
section accessors).

### 3.8 `libs/cli/tests/src/aclida-cli-help-builder-test_seam.ads` (changed, test project)

Remove `Append_Group_Entry` (its `Group_List` formal is no longer nameable in a visible part).
Add the **routing fixture** (TS §9.1) and the A5 counter:

```
procedure Reset_Routing_Fixture;
procedure Route_Entry
  (Title       : String_Type;
   Description : String_Type;
   Priority    : Integer;
   Def_Entry   : Aclida.CLI.Help.Definition_Entry;
   Limit       : Positive)
with Pre => Limit <= Aclida.CLI.Help.Max_Groups_Per_Section;
--  Help.Builder.Append_Group_Entry on the seam-owned heap Group_List.
function Routed_Group_Count return Natural;
type Routed_Group is record
   Title          : String_Type;
   Entry_Count    : Natural;
   Overflow_Count : Natural;
   Is_Overflow    : Boolean;
end record;
function Routed_Group_At (Group : Positive) return Routed_Group
with Pre => Group <= Routed_Group_Count;
function Routed_Entry_At (Group : Positive; Position : Positive) return Aclida.CLI.Help.Definition_Entry
with Pre => Group <= Routed_Group_Count and then Position <= Routed_Group_At (Group).Entry_Count;

--  Builder heap objects currently allocated and not released (A5, llr_12_help.29).
function Live_Builder_Allocation_Count return Natural;
```

Update the header accordingly.

---

## 4. test-generation task

### 4.0 Oracle for this feature

```bash
cd libs/cli/tests
alr exec -- gprbuild -P aclida_cli_tests.gpr -c -u -gnatc \
  src/aclida_help_facade_tests.adb src/aclida_help_pipeline_tests.adb src/aclida_help_layout_tests.adb \
  src/aclida_help_topic_tests.adb src/aclida_exit_code_tests.adb src/aclida_help_stack_probe_tests.adb \
  src/aclida_cli_tests.adb
cd ../../.. && gmake trace-check
```

The full `alr build` of the tests needs the library bodies (implementation task) and is
expected red. `gmake trace-check` must list **every** id of §1 as covered (the probe ids
through P10). Conventions: one `--@covers <id>[, <id>]` tag inside each routine body, as
in the existing suites. Precondition-failure tests use the existing pattern of
`Test_Render_Unbuilt_Handle_Assertion` (`aclida_help_pipeline_tests.adb:2416`), i.e.
expect `Ada.Assertions.Assertion_Error` (the test project and the library build with
`-gnata`). Every string comparison goes through `To_UTF_8` / `+` / `To_String_Type`.
Never compare `String_Type` with Latin-1 literals that contain non-ASCII characters
(backend portability, `.opencode/ada-lessons-learned.md` § String Types). Custom renderers
must be **library-level** functions in the package body, because `Renderer_Func` is a
library-level access type.

### 4.1 New suite `libs/cli/tests/src/aclida_help_facade_tests.{ads,adb}`

`type Help_Facade_Test is new AUnit.Test_Cases.Test_Case with null record;` with
`Register_Tests` / `Name` and `function Suite return AUnit.Test_Suites.Access_Test_Suite`,
following `aclida_help_stack_probe_tests` (simplest pattern). Register it in
`aclida_cli_tests.adb` next to `Aclida_Help_Pipeline_Tests.Suite` (line 128).

**Fixture** (`Make_Facade_Root`): reuse `Aclida_Integration_Support` and the `Make_*_Root`
idioms of `aclida_help_pipeline_tests.adb:833-947` and `1595-1617`. The root needs:
* a version and authors (Header);
* a long description (Description, wrapped);
* two positional arguments (Definition-list section);
* options in two categories `Connection` / `Output` with category descriptions and one
  `Set_Option_Category_Display_Priority`;
* one inheritable option, and a subcommand that therefore has an Inherited Options section;
* an env-bound option plus an env-section additional-info line (llr_17_env.19);
* a declared exit code, an example and an epilogue. No See Also, so `Find_Section` absent
  can be shown.

`Build_Doc (R, Doc, Width)` wraps `Help.Builder.Build_Help_Document`, as
`aclida_help_pipeline_tests.adb:1799`. Every test calls `Help.Free (Doc)` before returning.

Routines (each `--@covers` as in §1):

| Routine | Asserts |
|---|---|
| `Test_Document_Queries` | `Section_Count (Doc)` = number of sections the default order produces for the fixture (count them), `<= Max_Sections`; `Document_Width = 100` when built with 100; `Application_Name = Root.Get_Name`; `Kind_Of (Doc, 1) = Section_Header` (root) and `Kind_Of` follows `Set_Section_Order` when one is set. |
| `Test_Find_Section_Present_And_Absent` | `Find_Section (Doc, Section_Options) > 0` and `Kind_Of` of it = `Section_Options`; `Find_Section (Doc, Section_See_Also) = 0`, `Has_Section` False; a `Hide_Section (Section_Examples)` document → `Find_Section` 0. |
| `Test_Index_Subtype_Bounds` | `Help.Section_Index'Last = Help.Max_Sections`, `Group_Index'Last = Max_Groups_Per_Section`, `Entry_Index'Last = Max_Entries_Per_Section`, all `'First = 1`. |
| `Test_Document_Query_On_Unbuilt_Handle_Fails` | `Section_Count` on a never-built handle and on a freed handle raises `Assertion_Error`. |
| `Test_Kind_Of_Past_Count_Fails` | `Kind_Of (Doc, Section_Count (Doc) + 1)` raises `Assertion_Error` (only when `Section_Count < Max_Sections`). |
| `Test_Section_Titles` | `Title_Of` empty for Header, Usage, Description, Epilogue; `Title_Of (Options)` = the "Options:" title (identity translator); `Description_Of` empty on Options. |
| `Test_Env_Section_Description_Via_Facade` (`llr_12_help.23`, `llr_17_env.19`) | `Description_Of (Doc, Find_Section (Doc, Section_Environment_Variables))` contains the additional-info line. |
| `Test_Section_Content_Kinds` | Usage / Description / Header / Epilogue → `Content_Free_Text`; Positional_Arguments, Examples, Exit_Codes → `Content_Definition_List`; Options, Subcommands, Environment_Variables → `Content_Group_List`; `Is_Visible` True on every built section. |
| `Test_Free_Text_Queries` | `Text_Of (Usage)` contains the program name; `Is_Wrapped_On_Render (Description)` True, `(Epilogue)` False. |
| `Test_Group_Count_Normalised` | 0 on Usage, 1 on Positional_Arguments, n = 3 on Options (uncategorised + 2 categories), `<= Max_Groups_Per_Section`. |
| `Test_Text_Of_On_List_Section_Fails` | `Text_Of (Doc, Options)` raises `Assertion_Error`. |
| `Test_Definition_List_As_One_Group` | on Positional_Arguments: `Group_Title` "" , `Group_Description` "", `Group_Display_Priority` 0, `Group_Overflow_Count` 0, `Is_Overflow_Group` False, `Entry_Count` = 2. |
| `Test_Group_List_Order_And_Metadata` (`.24`, `llr_17_env.20`) | Options group 1 title "" (uncategorised first), then the categories in display-priority order (the prioritised one first), `Group_Description` = the category description, `Group_Display_Priority` = the set value. |
| `Test_Entry_At_Round_Trips` | Positional entries in declaration order: `Entry_At (…, 1, 1).Left_Column` is the first placeholder; Options entries: the `--host` entry has the expected `Right_Column` and its `Annotations` length > 0 when it has a default. Use the existing `Annotation_Index` helper idea (copy into this suite). |
| `Test_Overflow_Group_Exposed` | Root with `Max_Groups_Per_Section + 1` categories → last group `Is_Overflow_Group` True, its title the overflow title (same expectation as `aclida_help_layout_tests.adb` overflow tests); root with `Max_Entries_Per_Section + 1` options in one category → that group's `Group_Overflow_Count >= 1` and `Entry_Count = Max_Entries_Per_Section`. Reuse the layout tests' overflow fixtures. |
| `Test_Entry_Count_Bounded` | every group of every list section: `Entry_Count <= Max_Entries_Per_Section`, and walking `Entry_At` over every index raises nothing (exercises the Pre chain). |
| `Test_Renderer_Receives_Handle_And_Position` | a library-level renderer on `Section_Description` records `Kind_Of (Document, Section)`, `Document_Width (Document)` and `Is_Built (Document)` into package variables and returns `Plain ("CUSTOM-DESC" & LF)`; `Root.Generate_Help (R, Width => 77)` contains "CUSTOM-DESC", not the default description; recorded kind = `Section_Description`, width = 77. |
| `Test_Renderer_Buffer_Materialised_With_Caps` | renderer returns `Styled (Aclida.Defaults.Help_Styles.Section_Header, "STYLED") & Plain (LF)`. Expected text = `Term.Render_To_String_Type (Buf, Termicap.Capabilities.Get, Term.Resolve_Background_Mode (Buf, Termicap.Capabilities.Get))`; `Generate_Help` output contains it. If `Termicap.Capabilities.Get.Color = Termicap.Color.None`, also assert the output contains "STYLED" and no ESC (`Character'Val (27)`). |
| `Test_Renderer_Empty_Buffer_Renders_Nothing` | renderer returns `Term.Empty_Buffer` on Description; output equals `Generate_Help` of the same root with `Hide_Section (Section_Description)` and no renderer. |
| `Test_Renderer_Not_Called_For_Hidden_Section` | counting renderer on `Section_Examples` + `Hide_Section (Section_Examples)` → call count 0 after `Generate_Help`. |
| `Test_Render_Section_Concatenation_Equals_Plain_Render` | concatenation of `Render_Section (Doc, I).Text` for I in 1 .. `Section_Count` equals `Aclida.Style.Strip_Ansi (Help.Renderer.Render (Doc))` (fixture includes Inherited Options → covers the shared options column width). |
| `Test_Render_Section_Unstyled` | for every section: `Style_Span_Vectors.Length (B.Spans) = 0` and `B.Text` has no ESC. |
| `Test_Render_Section_Ignores_Override` | with an override installed on Description in the root, `Render_Section (Doc, Find_Section (Doc, Section_Description)).Text` equals the default description text (contains the long description, not the override's marker). |
| `Test_Render_Section_Decoration` | renderer on Options returns `Plain ("[[" & LF) & Help.Renderer.Render_Section (Document, Section) & Plain ("]]" & LF)`; `Generate_Help` contains "[[", the `--host` row, and "]]" in this order. |
| `Test_Render_Section_Default_Options_Format` | root with a non-default `Set_Options_Format_Config` (e.g. description on a new line, as `aclida_help_pipeline_tests.adb:1503`): `Render_Section (Options)` text equals the Options slice of `Strip_Ansi (Help.Renderer.Render (Doc))` (no-Root overload = default format), and differs from the root's `Generate_Help` Options block. |
| `Test_Nested_Generate_Help_From_Renderer` (`.26`) | renderer on Options guarded by a package-level `Depth` counter (**mandatory**: the override map is root-wide, so the nested help of a subcommand would re-enter the same renderer). At depth 0 it records `Live_Document_Count`, calls `Root.Generate_Help (Saved_Root, Sub_Id)`, records the count again and returns `Render_Section`. Asserts: inside = baseline + 1 before and after the nested call; nested text non-empty; after the outer call the count = baseline. |
| `Test_Public_Help_Types_Within_8KiB` (`.27`) | `Help.Help_Document'Size`, `Definition_Entry'Size`, `Annotation'Size`, `Annotation_Vectors.Vector (Max_Annotations_Per_Entry)` object `'Size`, `Example_Entry'Size`, `Example_Vectors.Vector (Max_Examples)` object `'Size`, `Aclida.Terminal.Terminal_Buffer'Size`, each `/ 8 <= 8192`. **Maximum configuration** (alire.toml `last` values: `Max_Annotations_Per_Entry` 32, `Max_Examples` 64): also assert `Annotation_Vectors.Vector (32)` and `Example_Vectors.Vector (64)` objects are ≤ 8192 bytes, and the derived worst entry `Definition_Entry'Size/8 - Annotation_List(Max_Annotations_Per_Entry)'Size/8 + Annotation_Vectors.Vector(32)'Size/8 <= 8192`. Declare the measured vector objects at library level in the test package (a few KB). Keep the two constants `Max_Config_Annotations : constant := 32; Max_Config_Examples : constant := 64;` with a comment pointing at `libs/cli/alire.toml:22,25`. |
| `Test_Repeated_Builds_Leave_No_Builder_Allocation` (`.29`) | baseline both counters; 5 × (`Build_Help_Document` + `Free`) for the root and for the subcommand: after each, `Builder_Seam.Live_Builder_Allocation_Count = 0` and `Doc_Seam.Live_Document_Count = baseline`; 5 × `Root.Generate_Help`: same. |
| `Test_Builder_Temporaries_Released_Before_Render` (`.29`) | renderer records `Live_Builder_Allocation_Count` inside the callback (build finished) → 0. |
| `Test_Raising_Renderer_Leaves_No_Builder_Allocation` (`.29`, `.26`) | raising renderer; `Generate_Help` propagates the exception; both counters back to baseline. |

### 4.2 Migrations of existing tests (behaviour and ids unchanged unless stated)

`Doc_Seam` = `Aclida.CLI.Help.Test_Seam`; `Builder_Seam` = `Aclida.CLI.Help.Builder.Test_Seam`.
Replace every `Doc_Seam.Section_Count` with `Help.Section_Count`, every
`Doc_Seam.Section_Reference (Doc, I).Kind` with `Help.Kind_Of (Doc, I)`, and
`Doc_Seam.Width` with `Help.Document_Width`. Local `Sec : Help.Help_Section := …all` copies
(754 KB–1.9 MB stack objects) disappear.

| File | Lines | Change |
|---|---|---|
| `aclida_help_pipeline_tests.adb` | 96-131 | the four renderers become `function X (Document : Help.Help_Document; Section : Help.Section_Index) return Aclida.Terminal.Terminal_Buffer`. Custom_Usage / Custom_Description / Cleared_Desc return `Term.Plain (<their current String_Type text>)`. If the old body used `Section.Title` or `Width`, use `Help.Title_Of (Document, Section)` / `Help.Document_Width (Document)`. `Raising_Renderer` still raises. Add `with Aclida.Terminal;`. |
| | 153-155 | `Help_Sections_Equal` (private now) → `Assert (Help.Kind_Of (Doc, 1) = Help.Kind_Of (Doc, 1) …)`, or better assert `Help.Section_Count (Doc) > 0` and `Kind_Of (Doc, 1) = Section_Header`. Keep `--@covers llr_12_help.1`. |
| | 174, 193-194, 217-218, 245-247, 291-294 | facade (`Document_Width`, `Section_Count`, `Kind_Of`; at 247 the `Sec.Visible` / `Sec.Kind` reads → `Is_Visible` / `Kind_Of`). Add `llr_12_help.22` / `.23` to the covers of the routines that now exercise them. |
| | 475-554 | `Test_Measure_Definition_Width_Basic/_Capped`, `Test_Render_Definition_List_Aligned`: `Doc_Seam.Reset_Layout_Fixture`, `Append_Layout_Entry (Entry_N)`, `Measure_Layout_Fixture (80)`, `Render_Layout_Fixture (Left_Width, 80)`. Keep the routine names and ids. |
| | 664-695 | renderer tests: unchanged calls; covers add `llr_12_help.21`. |
| | 1747-1787 `Find_Option_Entry` | walk `for S in 1 .. Help.Section_Count (Doc)`, `for G in 1 .. Help.Group_Count (Doc, S)`, `for I in 1 .. Help.Entry_Count (Doc, S, G)`, `Check (Help.Entry_At (Doc, S, G, I))`. The `Content_Kind_Of` case disappears (normalised model). |
| | 2339-2412 | raising-renderer release tests: same assertions; covers add `llr_12_help.26`. |
| `aclida_help_pipeline_tests.ads` | 103-126 | declarations unchanged. |
| `aclida_help_layout_tests.adb` | 235-327 | `Has_Option_Token`-style scans → nested facade loops as above. `Group_Containing (Doc, Token) return Help.Section_Group` (292-318) becomes `Group_Containing (Doc, Token) return Group_Position` with `type Group_Position is record Section, Group : Natural; end record;` (0 when absent). `Group_Contains_Token (Grp, Token)` (321-327) becomes `Group_Contains_Token (Doc, Pos, Token)`. |
| | 584-602 | hand-built `List` + `Lay.Render_Definition_List (List, 10, 80)` → layout fixture `Render_Layout_Fixture (10, 80)`. |
| | 862-880 | `Test_Measure_Definition_Width_At_Positive_Last` → `Measure_Layout_Fixture (Positive'Last)`. |
| | 1068-1150, 1210-1229 | `App_Group`, `Overflow_Group`, `Late_Grp : Help.Section_Group` locals → `Group_Position` + facade (`Help.Entry_Count (Doc, P.Section, P.Group)`, `Help.Group_Title`, `Help.Is_Overflow_Group`, `Help.Group_Overflow_Count`). |
| | 1247-1386 | `Seam_Append (Groups, …)` and every `Help.Group_List` / `Group_Vectors.Element` local → routing fixture: `Builder_Seam.Reset_Routing_Fixture` at the start of each test; `Seam_Append (Title, Token, Limit)` calls `Builder_Seam.Route_Entry (Title, Empty_String, 0, E, Limit)`; `Group_Vectors.Length (Groups)` → `Routed_Group_Count`; `Element (Groups, I)` field reads → `Routed_Group_At (I).Title / .Entry_Count / .Overflow_Count / .Is_Overflow`; entry reads → `Routed_Entry_At (I, J)`. |
| `aclida_help_topic_tests.adb` | 132-135, 711-829 | `Find_Section (Doc, Section_Topics)` and `Entry_At (Doc, Pos, 1, J)`; `Definition_Vectors.Length (Sec.Content.Entries)` → `Entry_Count (Doc, Pos, 1)`; `Sec.Content.Kind` → `Content_Kind_Of`. Covers add `llr_12_help.24`. |
| `aclida_exit_code_tests.adb` | 630-676 | same as topics (`Find_Section (Doc, Section_Exit_Codes)`). |
| `aclida_typed_env_vars_tests.adb` | — | **no change** (`Help_Section_Test` is an AUnit test type). |

After migration, `grep -n "Section_Reference\|Help_Section\b\|Group_List\|Definition_List\|Definition_Vectors\|Group_Vectors\|Help_Sections_Equal" libs/cli/tests/src/*.adb` must return only comments, `Help_Section_Test` and the seam bodies.

### 4.3 Stack probe — `aclida_help_stack_probe_tests.adb`

Add `Test_Custom_Renderer_Fits_8MiB_Stack` (`--@covers llr_12_help.26`), registered in
`Register_Tests` (line 189). It uses the same task pattern as
`Test_Builder_Renderer_Handle_Fits_8MiB_Stack` (lines 144-180): `task Probe with Storage_Size => 8 * 1024 * 1024`,
an `Ok` flag, and the exception caught inside the task body. The library-level renderer on
`Section_Options` (fixture with two categories, as at line 40) does three things, guarded by
`Depth`:
1. it walks every group and entry through `Group_Count` / `Entry_Count` / `Entry_At`;
2. it calls `Help.Renderer.Render_Section` on its own section and on
   `Find_Section (Document, Section_Description)` (when > 0);
3. at depth 0 it calls `Root.Generate_Help (Probe_Root, Sub_Id)` for a subcommand, then
   returns the concatenation.

The task body runs `Root.Generate_Help (Probe_Root)`. Assertions: `Ok` (no `Storage_Error`),
non-empty output, `Doc_Seam.Live_Document_Count` = baseline after the task terminates.
`Probe_Root` / `Sub_Id` are package-level variables set before the block.

### 4.4 Positive compile probe — `libs/cli/tests/probe_help_surface/src/help_surface_probe.adb`

Rewrite (lines 25-74):
* Remove the `Section_Ptr` / `Definition_List_Ptr` / `Group_Ptr` / `Group_List_Ptr` objects:
  those types are not nameable any more.
* Keep the build → `Help.Renderer.Render` → `Help.Free` sequence.
* Add a library-level facade renderer, declared in a small helper package
  `help_surface_renderers.ads/.adb` in the same `src` directory (a main procedure cannot hold
  a library-level function). It returns `Term.Plain (Help.Title_Of (Document, Section))`
  concatenated with each entry's `Left_Column` lines. Install it with
  `Root.Set_Section_Renderer (App, Help.Section_Options, …'Access)` and render once through
  `Root.Generate_Help (App)`.
* Print and **assert** `X'Size / 8 <= Max_Public_Help_Type_Bytes` (constant 8192) for
  `Help.Help_Document`, `Help.Definition_Entry`, `Help.Annotation`, an
  `Help.Annotation_Vectors.Vector (Help.Max_Annotations_Per_Entry)` object, an
  `Help.Annotation_Vectors.Vector (32)` object, `Help.Example_Entry`, an
  `Help.Example_Vectors.Vector (Help.Max_Examples)` object, an
  `Help.Example_Vectors.Vector (64)` object, `Aclida.Terminal.Terminal_Buffer`, and the
  derived worst `Definition_Entry` (formula of §4.1). Use the output format `Name= <n>` (as
  today). On the first violation print `FAIL size <Name>` and
  `Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure)`.
* `--@covers llr_12_help.27` inside the procedure body.

### 4.5 Negative probes and `check_help_surface.sh`

New sources in `libs/cli/tests/probe_help_surface/src/`, one main each, `--@covers llr_12_help.28`
in each body (the new probe 7 also covers `llr_12_help.21`). Add the tag to the two existing ones
too:

| # | File | Body | Expected marker (verify by running once, then pin the exact substring GNAT prints) |
|---|---|---|---|
| 1 | `help_surface_negative_section.adb` (existing) | names `Section_Vector` | `"Section_Vector" is not a visible entity` |
| 2 | `help_surface_negative_seam.adb` (existing) | `with Aclida.CLI.Help.Test_Seam;` | `file "aclida-cli-help-test_seam.ads" not found` |
| 3 | `help_surface_negative_help_section.adb` | `X : access Aclida.CLI.Help.Help_Section;` | `"Help_Section" is not a visible entity` |
| 4 | `help_surface_negative_group_list.adb` | `X : access Aclida.CLI.Help.Group_List;` | `"Group_List" is not a visible entity` |
| 5 | `help_surface_negative_definition_list.adb` | `X : access Aclida.CLI.Help.Definition_List;` | `"Definition_List" is not a visible entity` |
| 6 | `help_surface_negative_list_layout.adb` | `with Aclida.CLI.Help.List_Layout;` + `null;` | GNAT's private-child message (expected to contain `private`; capture it) |
| 7 | `help_surface_negative_v1_renderer.adb` | a nested package with `function Old (Document : Aclida.CLI.Help.Help_Document; Section : Aclida.CLI.Help.Section_Index) return String_Type;` and `Root.Set_Section_Renderer (App, Aclida.CLI.Help.Section_Usage, Old'Access);` | GNAT's profile-mismatch message (capture; expected to mention `Renderer_Func` or "subtype conformant") |

Use access objects in 3-5, so the probe does not try to declare a megabyte object even if
the name were visible. `check_help_surface.sh`:
* add the five `run_negative` calls after the existing two (lines 108-111), with the pinned
  markers;
* update the header comment (seven negative probes, size gate);
* add `MAX_PUBLIC_HELP_TYPE_BYTES=8192` near the top;
* after the positive probe runs, re-check its `Name= <n>` lines with `awk` against the
  constant. This is defence in depth: the probe already exits non-zero;
* **config guard:** `grep -q 'Max_Annotations_Per_Entry = {.*last = 32' "$CLI_DIR/alire.toml"`
  and the same for `Max_Examples … last = 64`, else `FAIL: help config bounds changed, update the probe's maximum-configuration constants`.

`help_surface_negative.gpr` needs no change: `NEGATIVE_MAIN` selects the source. If the
`-gnatwa` warnings of a helper package make the positive build noisy, keep `-gnatwa`
anyway; warnings are not errors there.

### 4.6 Trace wiring for the probes (P10) — `Makefile`

Add after line 78:
```
# Compile-probe directories traced into the TEST layer only (never built by `test`).
TRACE_ONLY_TEST_CRATES := libs/cli/tests/probe_help_surface
```
and iterate `$(TEST_CRATES) $(TRACE_ONLY_TEST_CRATES)` in the `test-inventory` loop
(line 250). Do not change anything else. The loop picks `ls $crate/*.gpr | head -1`, which is
`help_surface_negative.gpr`; its `Source_Dirs` (`src`) holds every probe. **Verify** that
`gmake test-inventory` writes `test_help_surface_negative.json` containing the probe routines with
`llr_12_help.27` / `.28`. If the tracer cannot index that project (for instance because it
resolves the negative sources semantically), **stop and write a `Q` in `questions.md`**. Do not
invent another evidence path.

---

## 5. example task — `help_demo`

Oracle: `cd libs/cli/examples/help_demo && alr exec -- gprbuild -P help_demo.gpr -c -u -gnatc src/help_demo_scenarios.adb`
(the full build links only after implementation).

`libs/cli/examples/help_demo/src/help_demo_scenarios.adb`:
* Add `with Aclida.Terminal;` and `with Aclida.CLI.Help.Renderer;`, and
  `package Term renames Aclida.Terminal;`.
* Replace `Ascii_Box_Description_Renderer` (lines 201-248) as in TS §10.1:
  `function Ascii_Box_Description_Renderer (Document : Hlp.Help_Document; Section : Hlp.Section_Index) return Term.Terminal_Buffer`.
  It computes `Width : constant Positive := Hlp.Document_Width (Document);` and keeps the
  `Title / Inner / Top_Line / Bot_Line / Boxed / Wrapped` locals verbatim.
  * Free-text section: `return Term.Plain (To_String_Type (Top_Line & ASCII.LF & Wrapped (To_Latin_1 (Hlp.Text_Of (Document, Section))) & Bot_Line & ASCII.LF & ASCII.LF));`
  * Otherwise: `return Hlp.Renderer.Render_Section (Document, Section);`
* The header comment above it gains one line: "v2 contract: pulls the section through the
  help facade and returns a Terminal_Buffer".
* **Byte-identical output is mandatory.** The e2e golden
  `libs/cli/examples/help_demo/tests/help_demo.md:64-87` pins the box at width 80. The override
  path renders a plain buffer through `Render_To_String_Type`, and a span-less buffer
  materialises to its text, so the bytes stay the same.
* Scenario 4 (`Set_Section_Renderer` / `Clear_Section_Renderer`) is unchanged.

`help_demo.adb:38` comment: "…via a custom Renderer_Func pulling the section through the help
facade (ADR-0036)". `alire.toml:8` comment: "Custom section renderer: Set_Section_Renderer with
an ASCII-box Renderer_Func (pull facade, Terminal_Buffer)". The `To_Latin_1` ASCII box is
pre-existing and out of scope (`docs/improvement-backlog.md:1324,1362`).

---

## 6. implementation task

Oracle: `gmake test`; `libs/cli/tests/scripts/run-all-backends.sh` (**all five**, P2: it also
runs `check_help_surface.sh` per backend); `gmake trace-check-code`; plus the static check of
§6.4.

### 6.1 `libs/cli/src/aclida-cli-help.adb`

* Delete the `Is_Built` completion (lines 34-36); it now lives in the private part (P8).
* Add the facade bodies, `SPARK_Mode` On (package default), Silver target. Pattern:
  ```
  Sec : constant not null access constant Help_Section :=
    Section_Vectors.Constant_Reference (Document.IR.all.Sections, Section);
  ```
  Groups: `Group_Vectors.Constant_Reference (Sec.Content.Groups, Group)`; entries:
  `Definition_Vectors.Element (…Entries, Position)` (an entry by value is allowed, ≤ 8 KiB).
  **Never** `Group_Vectors.Element` / `Section_Vectors.Element`: those copy 47 KB–1.9 MB.
  * `Section_Count` = `Natural (Section_Vectors.Length (Document.IR.Sections))`;
    `Document_Width` = `IR.Width`; `Application_Name` = `IR.App_Name`.
  * `Find_Section`: loop 1 .. `Section_Count`, first `Sec.Kind = Kind`, with a loop invariant
    `(for all J in 1 .. I - 1 => Kind_Of (Document, J) /= Kind)`; return 0 otherwise.
  * Normalised model (TS §4.5): `Group_Count` = 0 / 1 / `Length (Groups)` by
    `Sec.Content.Kind`. For `Content_Definition_List`, `Group_Title` / `Group_Description`
    return `Empty_String`, priority 0, overflow 0, `Is_Overflow_Group` False, `Entry_Count` =
    `Length (Sec.Content.Entries)`, and `Entry_At` reads `Sec.Content.Entries`. For
    `Content_Group_List` they read the group's fields / `Entries`. A `Content_Free_Text`
    section has `Group_Count = 0`, so the group queries are unreachable under their Pre.
    Write the `case` with `when Content_Free_Text => raise Program_Error` **only if**
    GNATprove proves it unreachable from the Pre. Otherwise return the
    definition-list-shaped defaults. Never fail silently in a reachable branch.
  * `Text_Of` / `Is_Wrapped_On_Render` read `Sec.Content.Text` / `.Wrap_On_Render`.
* If GNATprove rejects the access dereference in a SPARK body, move only the query bodies
  into a `SPARK_Mode => Off` region and keep the contracts on the spec (TS §6, recorded as
  KI-039 debt in notes.md).

### 6.2 `Help.Layout` split

* `libs/cli/src/aclida-cli-help-list_layout.adb` (**new**, `private package body` is written
  `package body Aclida.CLI.Help.List_Layout`). Move `Measure_Definition_Width`
  (`help-layout.adb:388-422`) and `Render_Definition_List` (`:564-618`) together with the
  helpers only they use: `Append_Annotation_Line` (71), `Render_Allowed_Values` (83),
  `Render_Allowed_Detailed` (192), `Delimiters_Annotation` (253), `Render_Annotation` (292).
  Keep its `SPARK_Mode => Off` body (as the current Layout body, line 28) and its `with`s
  (`Aclida.CLI.I18n.Call_Sites`, `Aclida.Defaults`, `Aclida.Style`, `Termicap.Capabilities`,
  plus `Aclida.CLI.Help.Layout` for `Percent_Of` / `Word_Wrap` / `Hanging_Wrap`). `Spaces`
  (65) is needed by both bodies: duplicate it (3 lines) rather than export it. Code moves
  verbatim: behaviour of llr_12_help.4–.7 .14–.16 .20 is unchanged.
* `libs/cli/src/aclida-cli-help-layout.adb`: delete the moved subprograms and the helpers
  only they used, then drop any `with` that becomes unused (`-gnatwa` will flag it).

### 6.3 `libs/cli/src/aclida-cli-help-renderer.adb`

* `with Aclida.CLI.Help.List_Layout;` (`package List_Lay renames Aclida.CLI.Help.List_Layout;`)
  and `with Aclida.Terminal;` (`package Term renames Aclida.Terminal;`, no `use`, so the name
  does not clash with `Help.Kind_Of`). `Lay.Measure_Definition_Width` at 908/963/1038/1084/1262
  and `Lay.Render_Definition_List` at 965 → `List_Lay.`. `Lay.Percent_Of`, `Lay.Hanging_Wrap`,
  `Lay.Word_Wrap`, `Lay.Wrap_Lines` stay on `Lay`.
* Rename the internal `procedure Render_Section` (1121) to `Append_Default_Section` (P9) and
  update its two call sites (`Render` with Root, `Render` without Root).
* `Shared_Options_Left_Width` (1236-1262): read groups with `Group_Vectors.Constant_Reference`
  instead of `Element` (avoids a 47–121 KB copy per group; behaviour identical).
* `Render` with Root (1264-1285): take `Caps : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;`
  once before the loop. The override branch becomes:
  ```
  declare
     B : constant Term.Terminal_Buffer := Override (Doc, I);
  begin
     Acc := Acc & Term.Render_To_String_Type (B, Caps, Term.Resolve_Background_Mode (B, Caps));
  end;
  ```
  The `if Sec.Visible` guard stays: never call an override for a hidden section
  (llr_12_help.21).
* **New** public `Render_Section` (P3):
  ```
  function Render_Section (Doc : Help_Document; Section : Section_Index) return Term.Terminal_Buffer is
     Acc : String_Type := Empty_String;
     Sec : constant not null access constant Help_Section :=
       Section_Vectors.Constant_Reference (Doc.IR.all.Sections, Section);
  begin
     Append_Default_Section (Acc, Sec, Doc.IR.Width, null, Shared_Options_Left_Width (Doc));
     return Term.Plain (Aclida.Style.Strip_Ansi (Acc));
  end Render_Section;
  ```
  `Root => null` gives the default options format and no override dispatch. Package header
  "SPARK Status" stays as is (body Off).
* Exception safety of the merged-list counter (`Render_Entries_With_Annotations`, 945-1025) is
  unchanged.

### 6.4 `libs/cli/src/aclida-cli-help-builder.adb` — in-place construction (A3, llr_12_help.29)

**Target shape.** `Build_Help_Document` owns the IR. Each section is created through two
local helpers declared in `Build_Help_Document` (they need `Document.IR`):

```
--  Append a blank section of Kind / Content to IR.Sections and return a reference to it.
function Begin_Section (Kind : Section_Kind; Content : Section_Content_Kind) return not null access Help_Section;
   --  Section_Vectors.Append (IR.Sections, IR.Seed_Section);
   --  S := Section_Vectors.Reference (IR.Sections, Section_Vectors.Last_Index (IR.Sections));
   --  S.Kind := Kind;  S.Title := Empty_String;  S.Description := Empty_String;  S.Visible := True;
   --  case Content is  when Content_Definition_List => S.Content := IR.Seed_Entries;
   --                   when Content_Group_List      => S.Content := IR.Seed_Groups;
   --                   when Content_Free_Text       => null;  --  the seed is free text
   --  end case;
procedure Drop_Last_Section;   --  Section_Vectors.Delete_Last (IR.Sections)
```

The capacity guard of `Append_Sec` (295-300) moves into `Add_Section`. When
`Length (IR.Sections) = Max_Sections`, the section is not built (same observable result as
today: it was built and then not appended). Then:

* Every `function Build_<X>_Section (…) return Help_Section` becomes
  `procedure Fill_<X>_Section (Sec : not null access Help_Section; …)`. It starts from a
  section that `Begin_Section` already created with the right content kind, and **sets
  `Sec.Visible := False`** where it used to `return Invisible_Section`. `Build_Section`
  becomes `procedure Fill_Section (Kind; Sec; …)` that dispatches on `Kind`. `Add_Section`
  decides the content kind per section kind before calling `Begin_Section` (Header / Usage /
  Description / Epilogue → free text; Positional_Arguments / Examples / Exit_Codes / Topics →
  definition list; Options / Inherited_Options / Subcommands / Environment_Variables → group
  list; others → free text, invisible).
* `Add_Section` (1626-1637): `S := Begin_Section (…); Fill_Section (Kind, S, …);`, then
  `if Root.Is_Section_Hidden (Root_Cmd, Kind) or else not S.Visible then Drop_Last_Section; end if;`
  (P13: same i18n call sequence as today). `S` must not be used after `Drop_Last_Section`.
* Free-text content: assign `Sec.Content.Text` / `Sec.Content.Wrap_On_Render` field by field.
  Do not write a whole-record `Sec.Content := (Kind => Content_Free_Text, …)` aggregate:
  it would build a full-size temporary.
* Definition-list content: `Definition_Vectors.Append (Sec.Content.Entries, E)` with a local
  `E : Definition_Entry` (≤ 1 KB). The capacity guards stay as written.
* Group-list content: route with
  `Append_Group_Entry (Sec.Content.Groups, Title, Description, Priority, E)` (now an `aliased
  in out` formal, P5), then sort **in place** (below).
* `Append_Group_Entry` / `Append_To_Group` (187-270): open a new group with
  `Group_Vectors.Append (Groups, Blank_Group)` followed by `Group_Vectors.Reference (Groups, Last)`
  and field assignments. Update an existing group through `Add_Entry (Group_Vectors.Reference (Groups, Index).all, Def_Entry)`.
  No `Section_Group` local, no `Replace_Element`. `Blank_Group : constant Section_Group := (others => <>);`
  is a library-level constant in the builder body (P4).
* `Sort_Groups` (272-292, returns a `Group_List` by value) → `procedure Sort_Groups_In_Place (Groups : aliased in out Group_List)`.
  1. If the uncategorised group (title "") is at index U > 1, move it to index 1 with
     successive `Group_Vectors.Swap (Groups, J - 1, J)`, J = U downto 2. The others keep
     their order.
  2. Stable insertion sort of the remaining range by `Comes_Before`, using adjacent `Swap`
     while `Comes_Before (Ref (J), Ref (J - 1))`. Read through `Constant_Reference`;
     change `Comes_Before` to take two `not null access constant Section_Group` or the four
     key fields.

  The result equals today's `Insert_Sorted_Group` order: strict `Comes_Before`, so stable,
  and the uncategorised group first. `Insert_Sorted_Group` (93-113) is then deleted.
  `Swap` copies one group through a temporary inside sparklib (47–121 KB): accepted, record it
  in notes.md.

**Every allocation and by-value construction to remove** (lines at `2d0fe04`):

| Where | Lines | Today | v2 |
|---|---|---|---|
| `Build_Options_Section` | 597-713 | stack `Groups : Group_List` (602), `Sorted_Groups := Sort_Groups (Groups)` by value (691), `new Group_List` (692), `new Help_Section'` + `return Sec_Ptr.all` (699-706) | `Fill_Options_Section (Sec, …)`: route straight into `Sec.Content.Groups`, `Sort_Groups_In_Place`, set Title |
| `Build_Inherited_Options_Section` | 716-832 | `new Group_List` (723), `Invisible_Section` with `new Help_Section'` (726-736), `new Help_Section'` + copy (823-831) | `Fill_Inherited_Options_Section`: `Sec.Visible := False` paths at 784 / 819; route into `Sec.Content.Groups` |
| `Build_Positional_Arguments_Section` | 835-891 | `new Definition_List` (841), `new Help_Section'` + copy (882-890) | `Fill_Positional_Arguments_Section`: append into `Sec.Content.Entries`; empty → `Visible := False` (872) |
| `Build_Section` | 896-917 | `Invisible_Section` with `new Help_Section'` (907-917) | deleted (`Visible := False`) |
| Header / Usage / Description / Epilogue branches | 921-1149, 1297-1315 | `return (aggregate)` by value | field assignments on `Sec` |
| Positional branch | 1155-1159 | `new Help_Section'(Build_Positional_Arguments_Section (…))` + copy | `Fill_Positional_Arguments_Section (Sec, …)` |
| Options branch | 1165-1169 | `new Help_Section'(Build_Options_Section (…))` + copy | `Fill_Options_Section (Sec, …)` |
| Inherited branch | 1172-1177 | `new Help_Section'(Build_Inherited_Options_Section (…))` + copy | `Fill_Inherited_Options_Section (Sec, …)` |
| Examples branch | 1180-1215 | `new Definition_List` (1186), `new Help_Section'` + copy (1206-1214) | entries into `Sec.Content.Entries` |
| Subcommands branch | 1218-1295 | stack `Raw_Groups : Group_List` (1226), `new Group_List` (1227), `Sorted := Sort_Groups (Raw_Groups)` (1276), `new Help_Section'` + copy (1284-1292) | route into `Sec.Content.Groups`, sort in place |
| Environment branch | 1316-1454 | stack `Raw_Groups` (1328), `new Group_List` (1330), `Sorted` (1435), `new Help_Section'` + copy (1443-1451) | same |
| Exit codes branch | 1456-1521 | `new Definition_List` (1471), `new Help_Section'` + copy (1511-1519) | entries into `Sec.Content.Entries` |
| Topics branch | 1523-1571 | `new Definition_List` (1535), `new Help_Section'` + copy (1560-1569) | entries into `Sec.Content.Entries` |
| `Append_Sec` | 295-300 | `Sec : Help_Section` by value | deleted (`Begin_Section`) |
| `Build_Help_Document` | 1614-1619 | `new Cmd.Command_Registry'` (1616), `new Cmd.Command'` (1617), never freed | keep both, but each followed by `Note_Builder_Allocated`. Free both with local `Unchecked_Deallocation` instances + `Note_Builder_Freed` at the end, and in an `exception when others => <free both>; raise;` handler around the section loop. To allocate them in the body instead of in declarations, wrap them in a nested declare so the handler covers the second allocation. |
| `Add_Section` | 1626-1637 | `new Help_Section'(Build_Section (…))`, never freed | `Begin_Section` + `Fill_Section` (in place) |
| kept | 1646 | `Document.IR := new Help_Document_IR` | unchanged (owned by the handle, counted by `Live_Help_Documents`) |

Also define the bodies of `Note_Builder_Allocated` / `Note_Builder_Freed` (`SPARK_Mode => Off`,
the same saturating pattern as `Help.Note_Document_Freed`).

**Static check (part of this task's oracle and of validate):**
```bash
grep -n "\bnew \(Help_Section\|Group_List\|Definition_List\)" libs/cli/src/aclida-cli-help-builder.adb   # must print nothing
grep -c "\bnew " libs/cli/src/aclida-cli-help-builder.adb                                              # must print 3 (IR, registry copy, command copy)
grep -n "Sort_Groups (\|: Group_List\b\|: Help_Section\b" libs/cli/src/aclida-cli-help-builder.adb     # no by-value list/section objects
```

### 6.5 Test seam bodies (test project; they implement the frozen seam specs)

* `libs/cli/tests/src/aclida-cli-help-test_seam.adb`: delete the removed accessors. Add the
  layout fixture: `with Ada.Unchecked_Deallocation; with Aclida.CLI.Help.List_Layout;`
  (legal: the body of a descendant of `Help`), `type List_Access is access Definition_List;`
  `Fixture : List_Access := null;`. `Reset_Layout_Fixture` allocates on first use, else
  `Definition_Vectors.Clear (Fixture.all)`. The other four subprograms forward to
  `List_Layout` on `Fixture.all`.
* `libs/cli/tests/src/aclida-cli-help-builder-test_seam.adb`: routing fixture over a seam-owned
  heap `Group_List` (`type Groups_Access is access Group_List;`), using
  `Aclida.CLI.Help.Builder.Append_Group_Entry (Fixture.all, …, Limit)`. The dereference is an
  aliased view, as P5 requires. `Routed_Group_At` builds the small summary from
  `Group_Vectors.Constant_Reference`; `Routed_Entry_At` reads `Definition_Vectors.Element`;
  `Live_Builder_Allocation_Count` returns `Aclida.CLI.Help.Builder.Live_Builder_Allocations`.

### 6.6 Root_Command

No body change: `Generate_Help_Core` (`root_command.adb:2535-2566`) already releases on every
path, and `Get/Set/Clear_Section_Renderer` are type-transparent. Confirm with the build.

### 6.7 Docs and `.pot`

* `docs/features.md`: row 123 → "Per-section renderer overrides — a renderer pulls its
  section through the `Aclida.CLI.Help` query facade and returns an
  `Aclida.Terminal.Terminal_Buffer` (ADR-0036)", references `FUNC-HELP-004`,
  `Set_Section_Renderer`, `Help.Renderer.Render_Section`. Add the migration-note block of
  TS §10.2 (outline quoted there) after the help-pipeline note around lines 140-146, in the
  style of the RRB-F1 note (lines 102-111). Check line 143's sentence and add "a custom renderer
  receives the handle and a position".
* `docs/known-issues.md`: KI-040 row (line 15) → "fixed (help extension contract v2,
  ADR-0036)". Section at line 421 gets a closing paragraph (what changed, the probe that pins
  it).
* `docs/architecture/03-building-blocks.md`: turn the "Planned (ADR-0036, …)" block into the
  current surface (`Help.List_Layout` private child, facade, `Render_Section`).
* `docs/tech-specs/help-extension-contract-v2.md`: status line → "Implemented". Add one line
  noting the P12 correction (an e2e golden covers help_demo).
* `.pot`: run `tools/i18n_extract/scripts/regen_pot.sh` and commit the result. No msgid
  should change, only `#:` references (builder / renderer / layout lines move). If a msgid
  changes, stop: the code moved a string it should not have.

---

## 7. prove task

Targets: `aclida-cli-help.ads/.adb` (the facade), `aclida-cli-help-list_layout.ads`
(`Measure_Definition_Width` Post), `aclida-cli-help-layout.ads` (unchanged contracts). The
renderer and builder bodies stay `SPARK_Mode => Off`.

Procedure (P1):
1. Baseline at the ads commit's parent (`2d0fe04` or the tip before `ads`):
   `alr exec -- gnatprove -P aclida_cli.gpr --level=2 -j0 -u aclida-cli-help.adb aclida-cli-help-layout.adb --report=fail`
   (in a scratch worktree; record the unproved checks per unit).
2. Same command on the feature tip, plus `aclida-cli-help-list_layout.adb`.
3. Acceptance: Silver (AoRTE) on every new query body in `help.adb`: no unproved
   run-time check, and every Pre of a callee called inside a query proved. The `Post`s of
   §3.1 are proved, or each unproved one is listed with its reason. The only expected
   residual is the access-dereference / ownership read (TS §6), recorded under KI-039. **No
   new** unproved check in `Help.Layout` / `Help.List_Layout` relative to the baseline counts
   of the moved functions. No `pragma Assume`, no suppressed checks.
4. Report the table (unit → baseline unproved → feature unproved) in notes.md.
   `gmake trace-check-proof` only if `tools/prove.sh` evidence tagging applies to these units;
   otherwise record "proof evidence: KI-039 red crate, per-unit comparison above".

---

## 8. validate task

Run, in order, and report every exit status and the relevant output tail in
`workflow/help-extension-contract-v2/validate.md` (never fix):

```bash
gmake format && git diff --exit-code
gmake build
gmake test
libs/cli/tests/scripts/run-all-backends.sh            # all 5: standard wide_string wide_wide_string vss uxstring,
                                                     # each runs check_help_surface.sh (size gate + 7 negative probes)
tools/run_e2e.sh --all-backends                       # help_demo golden must pass unchanged (P12)
gmake e2e
gmake trace-check
gmake report
tools/i18n_extract/scripts/regen_pot.sh --check
# static checks of §6.4 (three greps)
leaks --atExit -- libs/cli/examples/help_demo/bin/help_demo   # macOS only; report the leaked bytes;
                                                              # expect no 754,624-byte (standard) blocks
```

Also report:
* the per-backend sizes printed by the positive probe (record table for KI-040 closure);
* the test count delta per backend against `2d0fe04`;
* that `grep` of §4.2's last paragraph is clean.

---

## 9. Risks and how each task handles them

| Risk | Where | Mitigation |
|---|---|---|
| **Aliased components / formals** (P5): a missed `aliased` makes `Reference` illegal ("actual for aliased formal must be aliased object"); `Constant_Reference` on a non-aliased component fails the same way. | ads, implementation | §3.1 items 3-4 and §3.5; seam fixtures pass `Fixture.all` (aliased dereference). Verified on GNAT 16.1 with a variant-record model of the IR. |
| **Discriminant switch makes a stack temporary** (`Sec.Content := IR.Seed_Groups`, controlled components): GNAT might copy through a temporary of up to 1.9 MB on vss. | implementation | Acceptable under 8 MiB. The 8 MiB stack probes (existing two + §4.3) run on all five backends in `run-all-backends.sh`. If one fails on vss only, report the frame in notes.md rather than reintroducing heap temporaries. |
| **IR size +~12 %** from the seeds (P4). | — | Recorded trade-off. HELP-IR-SLIM (TS §11) is the later fix. |
| **SPARK of the facade bodies**: ownership rules on `Help_Document_IR_Access` reads; `aliased` components in a SPARK spec; `Constant_Reference` on formal vectors. | ads, prove | TS §6 fallback: bodies Off, contracts kept, KI-039 debt. `Is_Built` visible as an expression function (P8). |
| **Backend portability**: new `String_Type` results, the `Strip_Ansi` round trip, `Terminal_Buffer` text on wide backends, the box example (`To_Latin_1`, ASCII only). | all | `String_Type` only, no `String` overloads (TS §0.3). Tests compare via `To_UTF_8`. `run-all-backends.sh` on all five backends at implementation and validate. `Strip_Ansi` is a String_Type function of `aclida_style`, already used in-tree. |
| **`Render_Section` colour-off by stripping** (P3): diverges if any help text intentionally contains ESC, or if the layout ever branches on caps. | implementation | `Test_Render_Section_Concatenation_Equals_Plain_Render` pins equality. Fallback in P3. |
| **Termicap caps are cached** (`Termicap.Capabilities.Get`): `Use_No_Color` after the first `Get` has no effect, so colour on/off cannot be toggled inside one test binary. | test-generation | Tests compute the expected bytes with the same `Render_To_String_Type (B, Get, …)` call (§4.1) instead of toggling the environment. |
| **Root-wide override map recursion** in nested-help tests. | test-generation | The `Depth` guard is mandatory (§4.1, §4.3). |
| **i18n call sequence** changes if hidden sections stop being built. | implementation | P13: build, then drop. The existing i18n spy tests catch it. |
| **Overflow / sort order drift** from the in-place sort. | implementation | The stable algorithm of §6.4 is equivalent to `Insert_Sorted_Group`. The existing overflow / priority tests (layout suite 1060-1386, pipeline 697-723) pin it. |
| **Trace gate for compile probes** (P10). | test-generation | Verify `test-inventory` output; escalate if the tracer cannot index the probe project. |
| **Negative-probe markers** are GNAT-version text. | test-generation | Capture from a real run on GNAT 16 and pin the shortest stable substring. The script prints the full log on mismatch. |
| **e2e golden for help_demo** (P12). | example, validate | Byte-identical migration; `tools/run_e2e.sh --all-backends`. |
| **Library does not build between ads and implementation**. | ads, test-generation, example | Unit-scoped `-gnatc` oracles (§3.0, §4.0, §5). |
| **`.pot` drift**. | implementation, validate | `regen_pot.sh` then `--check`. |
