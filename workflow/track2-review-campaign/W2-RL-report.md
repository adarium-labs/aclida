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
