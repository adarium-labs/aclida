# W2-RL report — delete the legacy help surface; the help IR never on the caller's stack (Q20 / A20)

Branch `track2/w2-rl-legacy-help`, base `482a8bd` (`track2/w2-integration`).
Worker: codeur-pi, one attempt. Everything is committed on the branch; no
merge, rebase, push or main-branch touch.

## Commits

| Commit | Subject |
|---|---|
| `152fe08` | `refactor(cli): delete the legacy help surface and make the help IR heap-safe` |
| `47a5961` | `docs(reqs): retire the legacy help surface references (A20)` |
| `005af7d` | `docs(workflow): W2-RL report — legacy help surface removal (A20)` |

## What was deleted

### Unit

- `Aclida.CLI.Help.Formatters` (`aclida-cli-help-formatters.{ads,adb}`) and
  its five renderers: `Format_Terminal`, `Format_Terminal_Color`,
  `Format_Man_Page`, `Format_Markdown`, `Format_Markdown_Tables`.

### `Aclida.CLI.Help` (spec + body)

Deleted types and subprograms:

- `Help_Format` (and its literals), `Help_Template`, `Help_Config`,
  `Help_Text`.
- `Default_Template`, `Minimal_Template`, `Default_Config`, `Make_Config`.
- `To_String`, `Get_Length`, `Get_Format`, `Is_Empty`, `Empty_Help`.
- Both registry-based `Generate_Help` overloads (2-arg and 4-arg).
- `Format_Argument`, `Format_Option_Or_Flag`, `Format_Flag`.
- `Command_Help_Data`, `Empty_Help_Data`, `Add_Example` (on
  `Command_Help_Data`), `Add_See_Also` (on `Command_Help_Data`),
  `Set_Extra_Description`.
- Private/body-only helpers that only the above used: `Wrap_Text`,
  `Render_Allowed_Block`, `Get_Env_Modifier_Text`, `Env_Annotation`,
  `Spaces`, and the LF/Space constants above.

Kept because the production pipeline uses them: the whole section IR
(`Section_Kind` .. `Help_Document`, `Renderer_Func`), the example IR
(`Example_Entry`, `Example_Vector`, `Example_Count`, `Make_Example`,
`Examples_Equal`, `Max_Examples`), `Details_Equal`, and the two arity
composers `Get_Arity_Description` / `Get_Option_Arity_Description`.

### Example

- `libs/cli/examples/help_demo/src/help_demo_handler.{ads,adb}` — dead legacy
  code (not `with`ed by the main; the scenarios already use the production
  `Root_Command.Generate_Help`). The `help_demo` e2e scenarios are unchanged.

## Legacy test removals and production coverage

Each deleted routine is listed with the production-pipeline test that already
covers its behaviour. Nothing was rewritten as a no-op.

| Deleted legacy test | Production coverage |
|---|---|
| `aclida_help_tests`: `Test_Generate_Help_Default`, `Test_Generate_Help_Not_Empty` | `aclida_help_pipeline_tests`: `Test_Build_Returns_Document`, `Test_Render_Non_Empty_Output`, `Test_Generate_Help_Returns_Non_Empty` |
| `Test_Help_Contains_Name` | `Test_Usage_Line_Starts_With_Program_Name`; `aclida_root_command_tests` program-name/version tests |
| `Test_Help_Contains_Options` | `Test_Build_Has_Options_Section`, `Test_Options_Section_Excludes_Positional_Arguments` |
| `Test_Help_Contains_Subcommands` | `Test_Generate_Help_Subcommand`; `aclida_help_topic_tests` |
| `Format_Test_Case` (Terminal, Terminal_Color, Man_Page, Markdown, Markdown_Tables) | terminal: `Test_Render_Non_Empty_Output` + `Test_Render_Width_Respected`; man/markdown: `aclida-doc` suites (`aclida_docgen_*`) per ADR-0024/0025 |
| `Test_Add_Example`, `Test_Examples_In_Help`, `Test_Multiple_Examples` | `aclida_help_examples_tests`: `Test_Get_Examples_In_Order`, `Test_Help_Shows_Examples`; `Test_Dump_Carries_Examples` |
| `Test_See_Also_Section` | `aclida_doc_facts_tests`: `Test_Command_Facts`, `Test_Help_Unchanged` (See Also facts) |
| `Test_Default_Template`, `Test_Minimal_Template`, `Test_Custom_Width`, `Test_Section_Visibility` | `Test_Build_Custom_Section_Order`, `Test_Set_Section_Order_Honored`, `Test_Build_Hidden_Section_Excluded`, `Test_Hide_Section_Excludes_From_Output`, `Test_Show_Section_Restores_Visibility`, `Test_Build_Width_Propagated` |
| `Test_Subcommand_Help`, `Test_Subcommand_Options` | `Test_Generate_Help_Subcommand` |
| `Test_Format_Positional_Argument` | `Test_Positional_Arguments_Render_In_Arguments_Section`, `Test_Required_Variadic_Token_In_Arguments_Table` |
| `Test_Format_Negatable_Flag` | `Test_Negatable_Flag_Syntax_In_Output`, `Test_IR_Builtin_Help_Has_No_Negation` |
| `Test_Format_Deprecated_Argument`, `Test_Deprecated_Option_Display`, `Test_Deprecated_Flag_Display`, `Test_Option_Allowed_Values_Display` | `Test_Deprecated_Annotation_In_Output`, `Test_Deprecated_Text_Precedes_Description_In_Default_Output`, `Test_Allowed_Values_Annotation_In_Output` |
| `Test_Deprecated_Command_Display` | `Test_Deprecated_Annotation_In_Output` (deprecation annotation; command rows) |
| `Test_Format_Flag_With_Default`, `Test_Default_Value_In_Help` | `Test_Visible_Flag_Default_In_Output`, `Test_Default_Value_Annotation_In_Output` |
| `Test_Enum_Representations_Appear_In_Help` | `aclida_enum_description_help_tests`: `Test_All_Labels_Appear_In_Pipeline_Help`, `Test_Descriptions_Appear_In_Pipeline_Help` |
| `Test_Legacy_Format_Reads_Default_Hint` | `Test_Default_Hint_Renders_Like_Default`, `Test_Default_Hint_In_Env_Section` |
| `Test_Multi_Value_Default_Display` | `Test_Multi_Value_Default_Renders_Joined` |
| `aclida_integration_tests`: `Help_Integration_Test_Case` (6 routines) | `aclida_help_pipeline_tests`, `test_category_descriptions`, `aclida_captured_run_tests` (`Test_Help_Goes_To_Stdout`) |
| `aclida_help_layout_tests`: `Test_Legacy_Allowed_Block_Wide_Labels` | `Test_Detailed_Allowed_Layout_Wide_Labels`, `Test_Detailed_Allowed_Renderer_Wide_Labels` (the W2-RH2 R1 wide-label alignment counterparts) |

`aclida_help_tests` kept its production routines (`Category_Test_Case`,
`Env_Help_Test_Case`, `Unicode_Help_Test_Case`) and the three
`Get_Arity_Description` routines of `Polymorphic_Format_Test_Case`.

## Heap-safe design (chosen and justified)

`Build_Help_Document` was a public **function** returning a 12-31 MB
`Help_Document` by value; even though `Root_Command` wrote its result into a
heap object, any application calling the builder directly held the result on
its own stack. The chosen smallest design is the packet's first option:
**the builder fills a caller-provided `in out` document**.

- `Aclida.CLI.Help.Builder.Build_Help_Document` is now a procedure taking
  `Document : in out Help_Document`. It clears `Document.Sections` first, so a
  recycled object is valid, and fills it in place. No by-value IR result
  exists on any caller's stack.
- `Root_Command.Generate_Help` (all three overloads) heap-allocates the
  document with a body-level `type Help_Document_Access is access
  Help_Document`, calls the builder into `Doc.all`, renders, frees the object
  with an `Ada.Unchecked_Deallocation` instantiation, and returns the rendered
  `String_Type`. Ownership/deallocation is explicit and local to the call.
- `Help.Renderer.Render (Doc : Help_Document; …)` already takes the document
  by reference and returns a `String_Type`; it was left unchanged. The
  `Help.Builder.Test_Seam` parameters are by-reference (`Group_List in out`)
  or small (`Definition_Entry`); no 12 MB by-copy remains.
- Tests pass their document as a variable (stack, bounded by the 64 MiB test
  task) and receive it through the procedure; no test helper returns a
  `Help_Document` by value.

This was preferred over an access-returning builder (extra public access type
and a wider deallocation contract) and over making the builder private to
`Root_Command` (the test suite legitimately needs the IR builder): it removes
the by-value result for every caller with the smallest API change.

## 8 MiB stack probes

New suite `Aclida_Help_Stack_Probe_Tests`
(`aclida_help_stack_probe_tests.{ads,adb}`), registered in
`aclida_cli_tests.adb`. It builds a root command with two option categories
and a sub-command, then runs the **full `Run (Root, Argv)` path** through
`--help` (root) and `sub --help` inside a `task … with Storage_Size => 8 *
1024 * 1024`. A `Storage_Error` raised on that task stack is recorded and
fails the assertion instead of terminating the process. Because the suite is
part of `aclida_cli_tests`, `run-all-backends.sh` executes the probe on every
backend.

Result — probe green on every backend (part of the per-backend totals below):

| Backend | Probe |
|---|---|
| standard | pass |
| wide_string | pass |
| wide_wide_string | pass |
| vss | pass |
| uxstring | pass |

## Runner stack outcome

`d842caa` raised the AUnit runner task from 64 MiB to 512 MiB to hide the
legacy by-value overflow. It is reverted to `Storage_Size => 64 * 1024 *
1024`, with the W2-INT comment block removed. The full suite passes on all
five backends at 64 MiB: no test needs more now that the legacy surface is
gone.

## Docs / requirements changes

- `requirements/llr/llr_12_help.yaml` statement 2: removed
  `Aclida.CLI.Help.Formatters` from `implemented_by` (terminal format is
  `Help.Renderer`; man/markdown are `aclida-doc`), and added a `meta.decision`
  amending the statement citing Track 2 A20.
- `docs/features.md`: the usage-examples / see-also rows no longer name
  `Command_Help_Data`; added a “Legacy help exporter migration” note pointing
  at `Root_Command.Generate_Help` / Builder + Renderer and the heap-allocated
  document.
- `docs/known-issues.md`: removed the `Help.Formatters.Format_Terminal_Color`
  bullet and pointed the `-help` SPARK item at the retained arity composers.
- `docs/requirements-migration-map.md`: regenerated by `gmake validate-reqs`.
- `libs/cli/po/aclida_cli.pot`: regenerated with the pre-built extractor
  (`tools/i18n_extract/scripts/regen_pot.sh --no-build`, binary copied from
  the sibling `track2-w2-ra` worktree as W2-INT did). Only `#:` source-line
  references changed; **no msgid was added, removed or altered** (`--check`
  stable).
- `libs/cli/examples/help_demo/help_demo.gpr`: binder comment corrected (the
  builder no longer copies large registries).

## Gate results (final tree)

1. **Builds**
   - `libs/cli`: `alr build` → Success, zero aclida warnings/errors;
     `alr build --release` → Success, zero aclida warnings/errors.
   - `libs/common`, `libs/style`, `libs/reflow`, `libs/aclida_terminal`,
     `libs/docgen`: all Success.
   - Every example under `libs/cli/examples/` builds on every backend (via
     `run_e2e.sh --all-backends`), including `help_demo`.

2. **`libs/cli/tests/scripts/run-all-backends.sh` — 0 failures**
   ```
   ok: backend standard         — 2011 tests passed
   ok: backend wide_string      — 2011 tests passed
   ok: backend wide_wide_string — 2011 tests passed
   ok: backend vss              — 2011 tests passed
   ok: backend uxstring         — 2011 tests passed
   ```
   (Base `482a8bd` had 2049 routines; 39 legacy routines were deleted and the
   1 stack probe added → 2011.)

3. **`tools/run_e2e.sh --all-backends`**
   - `TERM=dumb`: exit 0 — 136 `ok`, 4 `skip` (backend-pinned), 0 `FAIL`.
   - `TERM=xterm-256color`: exit 0 — 136 `ok`, 4 `skip`, 0 `FAIL`.
   - **No golden changed.** The `help_demo` scenario set already exercised the
     production pipeline; only its dead legacy handler was deleted.

4. **`gmake test`, `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`**
   - `gmake test`: exit 0 —
     cli 2011 / docgen 311 / style 182 / reflow 87 / common 90 / terminal 28,
     all `Failed Assertions: 0`, `Unexpected Errors: 0`.
   - `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`;
     migration `violations: 0`, `statements: 694 (hlr 117, llr 577)`;
     `reqs trace: 52 file(s): 0 error(s), 0 warning(s)`. The single warning is
     the pre-existing `W-RS3` on `llr_1_cmd.yaml:319`.
   - `gmake trace-check`: exit 0 — `code_inventory.json: 107 packages, 0
     checks`; `test_inventory.json: 123 packages, 2564 checks`; `52 file(s):
     0 error(s), 0 warning(s)`.
   - `gmake check-workflow`: exit 0 — `12 tasks, thin agents for 3 harnesses,
     /dev twins in step, every cited gmake target resolves`.

5. **POT** — regenerated; `--check` reports “up to date”; only line references
   moved.

6. **`tools/prove.sh cli` (before / after)** — still red, as recorded in
   KI-039. The final run reaches `Aclida.CLI.Help` and reports `E0005` on the
   **retained** `Get_Arity_Description` / `Get_Option_Arity_Description`
   (they call live `Style.Render` through the style-detection cache). Those
   declarations and bodies are unchanged from the base; the base reported the
   same class of `-help` errors for `Generate_Help`, `Format_Flag` and the
   other deleted units. **No new unproved check was introduced** — the
   deletion removed proof targets (legacy IR), it did not add any.

## Golden changes

None. No expected-output file, e2e scenario or `.pot` msgid changed.

## Open points

- `libs/cli` still does not pass GNATprove (KI-039): the retained arity
  composers keep the pre-existing `E0005` style-cache finding. A future SPARK
  pass can put them behind an explicit `SPARK_Mode => Off` declaration or
  route them through a pure arity composer.
- The `Help_Document` record itself remains a large inline object; the new
  procedure contract documents that callers must provide a suitable object
  (heap when the caller's stack is small). `Root_Command` and the tests do so.
- The `tools/i18n_extract/bin/i18n_extract-main` used to regenerate the POT is
  a local, gitignored build aid (copied from `track2-w2-ra`), not committed.

## W2-RL2

Branch `track2/w2-rl-legacy-help`, base `fab9c42` (W2-RL). Worker: codeur-pi,
one attempt. Closes W2-RL-001 (P1 leak), W2-RL-002 (P1 AoRTE), W2-RL-003 (P2
docs) and W2-RL-004 (P3 builder header) under Q22 / A22.

### Commits

| Commit | Subject |
|---|---|
| `df1ecfc` | `refactor(cli): make the help document an opaque owning handle` |
| `742996d` | `docs: retire the legacy help units and document the owning handle` |

### Handle design and ownership choice (R2 / A22 option A)

`Aclida.CLI.Help.Help_Document` is now `limited private`.  Its full body is a
single access value:

```ada
type Help_Document is limited private;                     --  public
procedure Free (Document : in out Help_Document) with SPARK_Mode => Off;

private
   type Help_Document_IR is record
      Sections : aliased Section_Vector (Max_Sections);
      Width    : Positive;
      App_Name : String_Type;
   end record;
   type Help_Document_IR_Access is access Help_Document_IR;
   type Help_Document is limited record
      IR : Help_Document_IR_Access := null;
   end record;
   Live_Help_Documents : Natural := 0;
   procedure Note_Document_Allocated with SPARK_Mode => Off;
   procedure Note_Document_Freed     with SPARK_Mode => Off;
```

* The IR (12-31 MB) lives only on the heap.  An application cannot declare,
  copy, return or pass it: `limited` removes copying/returning, and the
  components are invisible outside the package private part and its child
  bodies.  A stack overflow from the document type is impossible by
  construction (AoRTE fix for W2-RL-002).
* Allocation happens in `Help.Builder.Build_Help_Document` (body is
  `SPARK_Mode => Off`); it frees a recycled handle first, then allocates and
  increments the live counter.
* `Help.Free` deallocates and decrements; it is idempotent (a null handle is a
  no-op), so a handle is released at most once and a double call cannot
  dangle (W2-RL-001 fix).

**Why explicit `Free` rather than limited-controlled finalization.**  The
`Aclida.CLI.Help` package spec (the IR types and their contracts) is
`SPARK_Mode => On`; a controlled type is not SPARK-legal and would force the
whole IR model out of SPARK.  With explicit `Free`, only the deallocator
(`Help.Free`) and the allocation (`Help.Builder` body, already
`SPARK_Mode => Off`) are outside SPARK, and the IR types remain in the proof
surface.  The ownership contract is documented on the type and on `Free`.
Exception safety comes from the one factored `Root_Command` helper (below),
whose handler releases the handle and re-raises; the builder's own body frees
nothing on the way out, so the handle is left to the caller's helper and no
path double-frees.

**R1 — exception-safe release in one helper.**  The three `Generate_Help`
overloads now delegate to `Generate_Help_Core`, which wraps build + `I18n.
Activate` + render in a single `begin/exception` block:

```ada
begin
   Builder.Build_Help_Document (... Document => Document);
   Aclida.CLI.I18n.Activate (Root_Cmd.Translator, Get_Locale (Root_Cmd));
   Result := Renderer.Render (Document, Root_Cmd);
exception
   when others =>
      Aclida.CLI.Help.Free (Document);
      raise;                                 --  original exception unchanged
end;
Aclida.CLI.Help.Free (Document);
return Result;
```

Release happens exactly once on the build, `Activate`, render and
application-section-renderer raise paths, and once on the normal path.

**By-value IR audit (R2 last clause).**  No public subprogram passes
`Help_Document` by value any more: `Renderer.Render (Doc : Help_Document; …)`
takes the `limited` handle, guaranteed by reference.  The remaining by-value
IR objects are `Help_Section` in the custom renderer contract
(`Renderer_Func`) and `Definition_List` in the layout primitives; both are
bounded to a single section/list (≤ 754 KB) and GNAT passes them by
reference.  Changing them to a guaranteed by-reference mode would alter the
custom-section-renderer contract the packet freezes, so they are left as is
and recorded here.

### Internal test seam and migrated tests

New `Aclida.CLI.Help.Test_Seam` (child of `Help`, `SPARK_Mode => Off`,
undocumented) exposes the full IR by reference — `Section_Vector_Access`,
`Width`, `App_Name` — and the live-document counter.  Tests never need the
private record shape.

| File | Migration |
|---|---|
| `aclida_exit_code_tests.adb` | `Doc.Sections` → `Doc_Seam.Sections (Doc).all` (3 sites) |
| `aclida_help_layout_tests.adb` | same (3 loops, 6 sites); keeps its existing `Seam` = `Builder.Test_Seam` rename for the overflow routing |
| `aclida_help_pipeline_tests.adb` | `Doc.Sections` → seam (11 sites) and `Doc.Width` → `Doc_Seam.Width (Doc)`; new Suite J |
| `aclida_help_topic_tests.adb` | `Doc.Sections` → seam (5 sites) |
| `aclida_unicode_help_tests.adb`, `aclida_command_serialization_tests.adb` | unchanged (declared the handle and passed it to Builder; no field access) |

No assertion was weakened; the vector element comparisons are byte-identical
before/after.  New tests in `aclida_help_pipeline_tests` (Suite J):
`Test_Generate_Help_Releases_On_Normal_Path` and
`Test_Generate_Help_Releases_On_Raising_Renderer`.  The latter installs a
library-level renderer that raises, asserts the exception propagates and that
`Test_Seam.Live_Document_Count` is unchanged (no live document).

### 8 MiB probes (every backend)

`Aclida_Help_Stack_Probe_Tests` keeps the production `Run --help` probe and
adds `Test_Builder_Renderer_Handle_Fits_8MiB_Stack`: it drives the public
Builder + Renderer handle API (root, two option categories, one sub-command)
inside a `task … with Storage_Size => 8 * 1024 * 1024`, renders non-empty and
`Free`s.  A `Storage_Error` is captured and fails the assertion.

| Backend | Suite total | Probes (Run --help, Builder/Renderer handle) |
|---|---|---|
| standard | 2014 passed | pass / pass |
| wide_string | 2014 passed | pass / pass |
| wide_wide_string | 2014 passed | pass / pass |
| vss | 2014 passed | pass / pass |
| uxstring | 2014 passed | pass / pass |

### Docs touched (R3) and builder header (R4)

* `docs/architecture/03-building-blocks.md` — help tree now lists Builder /
  Renderer / Layout / Test_Seam; the `Help.Formatters` tree entry and the
  `Generate_Help` / `Format_Argument` API snippet replaced by the handle API
  plus a dated deletion note.
* `docs/adr/0011-polymorphic-argument-hierarchy.md` — dated historical note on
  the `Format_Argument` snippet.
* `docs/adr/0019-terminal-output-abstraction.md` — status line records the
  `Help.Formatters` deletion.
* `docs/tech-specs/help-pipeline-redesign.md` — top amendment; §1 baseline
  labelled historical; §2 Formatters row struck through/deleted; §3.6 and
  §4.2 updated to the handle; §6 graph, §7, R1/R6 risks and §11.3 Part-2 item
  marked resolved/historical.
* `docs/tech-specs/environment-variable-mapping.md` — env help rows/§4.4 now
  name Builder (`Annot_Env`) + Renderer.
* `docs/tech-specs/option-value-surface.md` — legacy formatter rows labelled
  deleted (A20).
* `docs/tech-specs/exit-code-declaration.md` — `Help_Template` proof note
  labelled deleted.
* `docs/tech-specs/enum-value-descriptions.md` — top amendment labelling the
  legacy formatter references historical.
* `docs/features.md` — migration note now describes the opaque limited owning
  handle and `Help.Free`.
* `libs/cli/src/aclida-cli-help-builder.ads` (R4) — package purpose and
  `Build_Help_Document` documentation now state that the builder allocates the
  heap IR and fills a caller-provided owning handle, and that the handle is
  `limited` (no by-value result); External Effects changed from "None (pure
  transformation)" to the allocation.

The grep for `Help.Formatters`, `Format_Argument`, `Format_Option_Or_Flag`,
`Help_Template`, `Help_Config`, `Help_Text`, `Generate_Help (Registry` in
`docs/` now returns only clearly-labelled historical or unrelated matches
(`docs/requirements/markdown-docs.sdoc` already marks its references "NULL AND
VOID" / "superseded").

### Requirements

`requirements/llr/llr_12_help.yaml` statements 1 and 2 carry a
`meta.decision` amending them for A22 (opaque limited owning handle; builder
allocates, `Help.Free` releases on every path; test seam).  Statement 2 keeps
its A20 decision and appends the A22 note.  `gmake validate-reqs` regenerated
`docs/requirements-migration-map.md`.

### Gate results (final tree)

1. **Builds** — `libs/cli alr build` Success, zero aclida errors/warnings;
   `alr build --release` Success.  Every example and every library crate
   builds (driven by `run_e2e.sh --all-backends`).

2. **Tests, all backends** — `libs/cli/tests/scripts/run-all-backends.sh`:
   ```
   ok: backend standard         — 2014 tests passed
   ok: backend wide_string      — 2014 tests passed
   ok: backend wide_wide_string — 2014 tests passed
   ok: backend vss              — 2014 tests passed
   ok: backend uxstring         — 2014 tests passed
   ```
   (W2-RL ended at 2011; +2 release tests +1 Builder/Renderer probe = 2014.)

3. **E2E** — `tools/run_e2e.sh --all-backends`:
   - `TERM=dumb`: exit 0 — 136 `ok`, 4 `skip` (backend-pinned), 0 `FAIL`.
   - `TERM=xterm-256color`: exit 0 — 136 `ok`, 4 `skip`, 0 `FAIL`.
   - No golden changed.

4. **`gmake test`, `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`**
   - `gmake test`: exit 0 — cli 2014 / docgen 311 / style 182 / reflow 87 /
     common 90 / terminal 28, all `Failed Assertions: 0`,
     `Unexpected Errors: 0`.
   - `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`
     (pre-existing `W-RS3` on `llr_1_cmd.yaml:319`); migration `violations: 0`,
     `statements: 694 (hlr 117, llr 577)`; `reqs trace: 52 file(s): 0 error(s),
     0 warning(s)`.
   - `gmake trace-check`: exit 0 — `code_inventory.json: 108 packages, 0
     checks`; `test_inventory.json: 123 packages, 2567 checks` (W2-RL: 2564;
     +3 new routines); `52 file(s): 0 error(s), 0 warning(s)`.
   - `gmake check-workflow`: exit 0 — `12 tasks, thin agents for 3 harnesses,
     /dev twins in step, every cited gmake target resolves`.

5. **POT** — `tools/i18n_extract/scripts/regen_pot.sh --check --no-build`:
   "up to date" after regeneration.  Only `#:` source-line references moved
   (92 insertions / 92 deletions); **no msgid/msgctxt changed**.

6. **`tools/prove.sh cli` (vs `fab9c42`)** — still red, as KI-039.  The run
   reports exactly two errors, both pre-existing `E0005` on `Aclida.CLI.Help.
   Get_Arity_Description` and `Get_Option_Arity_Description` (the live
   `Style.Render` style-cache globals), the same two the W2-RL report recorded
   for `fab9c42`.  **No new unproved check was introduced**; GNATprove's unit
   dispatch stops at those spec errors, so the new `SPARK_Mode => Off`
   `Help.Free`, the allocation and the test seam are not additional proof
   obligations.

### Open points

* `Help_Section` (custom renderer callback) and `Definition_List` (layout
  primitives) remain by-value public parameters; GNAT passes them by
  reference, and converting them to a guaranteed mode would change the frozen
  custom-section-renderer contract.  Recorded, not changed.
* Applications that call `Help.Builder.Build_Help_Document` directly own the
  handle and must call `Help.Free`; this is documented on the type, the
  builder header and the `docs/features.md` migration note.
* `libs/cli` still does not pass GNATprove (KI-039): the retained arity
  composers keep the pre-existing `E0005` style-cache finding.
* The `tools/i18n_extract/bin/i18n_extract-main` build aid is still local and
  gitignored, not committed.

## W2-RL3

Branch `track2/w2-rl-legacy-help`, base `4ac2109` (W2-RL2), packet `46a114d`.
Worker: codeur-pi, one attempt.  Closes W2-RL-005 (P1, document-sized help
types + shipped seams), W2-RL-006 (P2, enum-description docs) and W2-RL-007
(P2, by-value custom-renderer/Layout contracts recorded), plus the human
finding on `Render_Entries_With_Annotations` (per-render leak) and the
by-value `Help_Section` copies in the renderer loops.

### Commits

| Commit | Subject |
|---|---|
| `4c6566b` | `refactor(cli): make the help section vector private; release the renderer merged list` |
| `0cbb87b` | `test(cli): compile the help test seams in the test project; add release and precondition probes` |
| `46549e4` | `docs: record the private help IR types, the by-value contracts and the A23 decisions` |

The first commit also carries the already-staged `git mv` of the two seam
units (old content) because `git mv` had staged the rename; the second commit
rewrites their content.

### 1. W2-RL-005 — the IR is fully private; the seams are not shipped

`libs/cli/src/aclida-cli-help.ads`:

* `Section_Vectors` (the formal-vector instance of `Help_Section`) and the
  `Section_Vector` subtype moved from the visible part to the private part.
  An application can no longer write
  `S : Help.Section_Vector (Help.Max_Sections)` (12.07 MB standard / 30.98 MB
  vss).  `Max_Sections` (a small constant) stays public.
* The public custom-renderer view is unchanged: `Help_Section`,
  `Section_Content`, `Section_Group`, `Definition_Entry`,
  `Definition_List`, `Group_List`, `Annotation`, the enums and the arity
  composers all stay public, because `Help_Section` (the frozen callback
  parameter) is a public record whose components name them.  Moving
  `Group_List`/`Definition_List` private would either break the full view of
  the public `Help_Section` or change the frozen contract, so they stay and
  the sizes are reported below (W2-RL-007).

`libs/cli/src/aclida-cli-help-test_seam.{ads,adb}` and
`libs/cli/src/aclida-cli-help-builder-test_seam.{ads,adb}` moved to
`libs/cli/tests/src/` (same child-unit names).  A child unit compiled in the
test project still sees its parent's private part, so both seams keep working,
but `libs/cli/src` no longer contains them and the shipped library does not
export them.  The tests grep and the trace inventories confirm the move (code
inventory 108 -> 106 packages, test inventory 123 -> 125).

`Help.Test_Seam` no longer exposes the private `Section_Vector`: its visible
part names only public types and now offers `Section_Count`,
`Section_Reference` (a `Help_Section_Access`), `Width`, `App_Name`,
`Live_Document_Count` and the new `Live_Merged_List_Count`.  The four test
files that read sections (`aclida_exit_code_tests`,
`aclida_help_layout_tests`, `aclida_help_pipeline_tests`,
`aclida_help_topic_tests`) were migrated (`Section_Vectors.Length/Element/
First_Element` -> `Section_Count` / `Section_Reference (...).all`); no
assertion changed.  Nothing in `libs/cli/src` referred to either seam, and no
`implemented_by` / `--@covers` entry named them, so no trace reference needed
fixing.

### Largest remaining public help type per backend

Measured by `libs/cli/tests/probe_help_surface` (byte sizes from `'Size`, on
objects that are heap-allocated so the probe itself stays 8 MiB-safe):

| backend | Help_Section | Group_List | Definition_List |
|---|---:|---:|---:|
| standard | 754,624 | 754,568 | 47,112 |
| wide_string | 754,624 | 754,568 | 47,112 |
| wide_wide_string | 754,624 | 754,568 | 47,112 |
| uxstring | 951,776 | 951,688 | 59,400 |
| vss | 1,936,448 | 1,936,264 | 120,840 |

`Help_Section` (and its `Content_Group_List` component, `Group_List`) are the
largest remaining public types; both exceed 1 MiB only on `vss`.
`Help_Section` is the frozen custom-renderer parameter and `Group_List` is
required to read `Help_Section.Content` in a custom renderer, so both stay
public; the exposure is recorded as KI-040 (W2-RL-007).  `Definition_List`
stays below 1 MiB on every backend.  No other public help / Root_Command /
Command type is document-sized (the only document-sized type was the now
private `Section_Vector`).

### 3. W2-RL3 R3 — the merged-list leak is fixed and tested

`Render_Entries_With_Annotations` (`aclida-cli-help-renderer.adb`) allocated
`new Definition_List (Max_Entries_Per_Section)` through a local access type
and never freed it: one leak per rendered entries section / group.  The list
is now a non-constant local pointer released by a nested
`Ada.Unchecked_Deallocation` instantiation exactly once on the normal path
and in a `when others` handler that re-raises; a `Live_Merged_Lists` counter
(private in `Help`, observed through the seam) is incremented on allocation
and decremented on release.

New tests in `aclida_help_pipeline_tests` (the seam's
`Live_Merged_List_Count` pattern extended from `Live_Document_Count`):

* `Test_Render_Releases_Merged_List_On_Normal_Path` — builds an example
  section (the merged path), renders through `Generate_Help`, asserts the
  counter is back to its baseline.
* `Test_Render_Releases_Merged_List_On_Raising_Renderer` — adds an example,
  sets an epilogue so a later section exists, installs the raising renderer
  on `Section_Epilogue`, asserts the exception propagates and the counter is
  back to its baseline.

**Red-on-base evidence.**  On the exact `4ac2109` tree the new counter/seam do
not exist (the migrated tests would not compile), so the red evidence uses
the same code path as base: with the two `Free_Merged_List` calls disabled
(the `4ac2109` behaviour) and the counter in place, both tests fail:

```
FAIL Test_Render_Releases_Merged_List_On_Normal_Path
    Generate_Help must release the merged definition list (normal path)
FAIL Test_Render_Releases_Merged_List_On_Raising_Renderer
    Generate_Help must release the merged definition list when a later section renderer raises
Failed Assertions: 2
```

Restoring the release turns both green (2018/2018 standard).

### 4. W2-RL3 R4 — by-reference section access in the renderer

The three loops over `Section_Vectors.Element (Doc.IR.Sections, I)` in
`Shared_Options_Left_Width` and both `Render` overloads now bind
`Section_Vectors.Constant_Reference (Doc.IR.all.Sections, I)` (the formal
vector's `aliased Vector` API; `Help_Document_IR.Sections` is already
`aliased`).  `Render_Section`'s internal `Sec` parameter is now
`not null access constant Help_Section`, so a section is no longer copied
per iteration (previously `Element` copied 754 KB / 1.9 MB, then the call
copied again).  The custom-renderer callback still receives `Help_Section` by
value, per the frozen contract.

Other per-element copies reviewed and deliberately left: `Group_Vectors.
Element` copies a `Section_Group` (~47 KB / 121 KB) per group — not a
`Help_Section`/`Definition_List`; making it `Constant_Reference` would need
`Section_Content.Groups` declared `aliased` (a public-view change) and the
Layout primitives still take `Definition_List` by value (KI-040, W2-RL-007).

### 5. W2-RL3 R5 — public compile-time probe

`libs/cli/tests/probe_help_surface/`:

* `help_surface_probe.gpr` + `src/help_surface_probe.adb` — an
  application-style program that `with`s only the shipped library, drives the
  public Builder/Renderer handle API (build + render + `Free`) and prints the
  public type sizes.  All measurement objects are heap-allocated so the probe
  runs on the default stack; the 8 MiB task probes in the AUnit suite remain
  the stack guarantee on every backend (`Test_Production_Help_Fits_8MiB_Stack`,
  `Test_Builder_Renderer_Handle_Fits_8MiB_Stack`, both green in the 2018).
* `help_surface_negative.gpr` with two sources selected by the
  `NEGATIVE_MAIN` scenario variable:
  * `help_surface_negative_section.adb` -> `"Section_Vector" is not a visible
    entity of "Help"`;
  * `help_surface_negative_seam.adb` -> `file
    "aclida-cli-help-test_seam.ads" not found` (the unit is not shipped).
* `tests/scripts/check_help_surface.sh` builds/runs the positive probe and
  asserts both negative probes fail with the expected markers.

Result on all five backends: positive build + render (`rendered_bytes=173`)
and both negative rejections pass (see the size table above).

### 6. W2-RL3 R6 — `Is_Built` precondition on Render

* `Help.Is_Built (Document)` is a new public query (`Document.IR /= null`).
* `Help.Free` documents that `Is_Built` is False afterwards (a postcondition
  on the `SPARK_Mode => Off` deallocator is rejected by GNAT, so the release
  tests assert it instead).
* `Help.Builder.Build_Help_Document` carries
  `with Post => Aclida.CLI.Help.Is_Built (Document)`.
* Both `Help.Renderer.Render` overloads carry
  `with Pre => Aclida.CLI.Help.Is_Built (Doc)`.
* Tests `Test_Render_Unbuilt_Handle_Assertion` and
  `Test_Render_Freed_Handle_Assertion` assert `Is_Built` before/after `Free`
  and that `Render` raises `Assertion_Error` on an unbuilt and on a freed
  handle.

### 7. W2-RL-006 — enum-value-descriptions docs

`docs/tech-specs/enum-value-descriptions.md`: the affected-package row, the
section-5.1 transport paragraph, the section-5.3 layout block and the
implementation table now name `Help.Builder` / `Help.Renderer` (and
`Renderer.Render_Detailed_Block`) as the pipeline that renders the detailed
allowed-values block; the deleted `Format_Argument` / `Format_Option_Or_Flag`
excerpts are explicitly labelled the historical baseline.  The grep for
`Format_Argument`, `Format_Option_Or_Flag`, `Help.Formatters`, `Help_Template`,
`Help_Config`, `Help_Text`, `Generate_Help (Registry` in `docs/` now returns
only locally-historical matches (the `Help.Formatters` deletion rows in
`help-pipeline-redesign.md`, the dated notes in ADR-0011/ADR-0019 and the
explicit addendum in `enum-value-descriptions.md`), plus unrelated
`Default_Help_Config` / `Diagnostics.Add_Help` occurrences.

### 8. W2-RL-007 — known issue

`docs/known-issues.md` gains KI-040: the custom-renderer contract passes
`Help_Section` and `Help.Layout` passes `Definition_List` by value (sizes per
backend), GNAT passes `in` parameters by reference but that is not a language
guarantee, the document-sized `Section_Vector` was made private under the same
review, and a help-extension-contract v2 design episode (tech-spec amendment
+ ADR, human gate) is scheduled after W2 and before W3.

### Gate results (final tree)

1. **Builds**
   * `libs/cli`: `alr build` -> Success, zero aclida warnings/errors;
     `ACLIDA_BUILD_MODE=release alr build --release` -> Success.
   * Every example and every other library crate builds (driven by
     `run_e2e.sh --all-backends`).

2. **Tests, all backends** — `libs/cli/tests/scripts/run-all-backends.sh`:
   ```
   ok  standard
   ok  wide_string
   ok  wide_wide_string
   ok  vss
   ok  uxstring
   ```
   each `2018` tests, `Failed Assertions: 0`, `Unexpected Errors: 0`
   (W2-RL2: 2014; +4 new tests).

3. **E2E** — `TERM=dumb tools/run_e2e.sh --all-backends`: exit 0 —
   136 `ok`, 4 `skip` (backend-pinned), 0 `FAIL`.  No output change, so no
   golden changed.

4. **`gmake test`, `gmake validate-reqs`, `gmake trace-check`, `gmake check-workflow`**
   * `gmake test`: exit 0 — cli 2018 / docgen 311 / style 182 / reflow 87 /
     common 90 / terminal 28, all `Failed Assertions: 0`, `Unexpected
     Errors: 0`.
   * `gmake validate-reqs`: exit 0 — `57 file(s): 0 error(s), 1 warning(s)`
     (pre-existing `W-RS3` on `llr_1_cmd.yaml:319`); migration
     `violations: 0`, `statements: 694 (hlr 117, llr 577)`;
     `reqs trace: 52 file(s): 0 error(s), 0 warning(s)`.
   * `gmake trace-check`: exit 0 — `code_inventory.json: 106 packages, 0
     checks` (W2-RL2: 108 — the two seam packages left the library);
     `test_inventory.json: 125 packages, 2571 checks` (W2-RL2: 123/2567 — the
     two seam packages plus four new test routines); 52 files, 0 errors.
   * `gmake check-workflow`: exit 0 — `12 tasks, thin agents for 3 harnesses,
     /dev twins in step, every cited gmake target resolves`.
   * `.pot` — `tools/i18n_extract/scripts/regen_pot.sh --check --no-build`:
     "up to date".  29 insertions / 29 deletions, all `#:` source-line
     references; no msgid/msgctxt changed.

5. **`tools/prove.sh cli`** — still red, as KI-039, with exactly the two
   pre-existing `E0005` errors on `aclida-cli-help.ads:416`
   (`Get_Arity_Description`) and `:437` (`Get_Option_Arity_Description`), the
   same two W2-RL2 recorded for `fab9c42`.  **No new unproved check is
   reported**: the run stops dispatching at those two spec errors, and the new
   `SPARK_Mode => On` `Is_Built` query adds no error of its own (it reads only
   the private access component); `Free`, the merged-list allocation and the
   seams carry `SPARK_Mode => Off`.

### Open points

* `Group_List` (and therefore `Help_Section`) still exceeds 1 MiB on `vss`
  (1.94 MB): it is part of the frozen custom-renderer view of
  `Help_Section.Content`; recorded as KI-040.  Making it private would change
  the contract.
* `Help.Layout` still takes `Definition_List` by value and the custom-renderer
  callback still takes `Help_Section` by value; the v2 design episode covers
  by-reference access (KI-040).
* `libs/cli` still does not pass GNATprove (KI-039).

## W2-RL4 (orchestrator, inline — Q24 / A24)

Finding W2-RL3-001 (P1): the help-surface compile probes were manual only.
`run_backend` in `libs/cli/tests/scripts/run-all-backends.sh` now calls
`check_help_surface.sh <backend>` after each successful AUnit run; a failed
positive probe or a negative probe that compiles (or fails for another reason)
fails that backend. Header exit-code note updated.

Gate: `libs/cli/tests/scripts/run-all-backends.sh` (all 5) — exit 0; each of
standard, wide_string, wide_wide_string, vss, uxstring: 2018 tests passed,
positive probe built and rendered, "Section_Vector is not visible to an
application" ok, "Help.Test_Seam is not shipped in the library" ok.
