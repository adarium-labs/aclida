# R2c-E report — help / IR / docs (Group E)

Worker: R2c-E, branch `track2/r2c-e` (from `track2/r2-retag` @ `bf625a8`).
Packet: `R2c-EFG-packet.md`. Scope: the 7 files of Group E, 190 tagged
routines. Every tagged routine was re-read (body, helpers and the library calls
it reaches) against the full text of each cited statement in `requirements/llr/*.yaml`.
Only `--@covers` comment lines changed — no assertion, logic or registration edit.

## Rule applied

- **Behaviour, not plumbing.** A routine that exercises a private helper or a
  public primitive directly, without running the phase the statement describes,
  is `none:`. Examples here: `Layout.Word_Wrap` / `Layout.Pad_Right` /
  `Measure_Definition_Width` / `Render_Definition_List` / `Options_Format_Config`
  / category display-priority round-trips.
- **Narrowest true statement.** Where a precise statement exists it replaces the
  approximate one (`llr_12_help.1` → `.22`/`.15`/`.3`; `llr_12_help.12/.13` →
  `.14` for options; `llr_9_val.8 .9` → `.9`; `llr_8_parse.29…38` → `.31/.38`).
- **Review-verified is not test coverage.** The command tree and command
  categorization are governed by the *review-verified* `llr_1_cmd.1` / `.3`;
  a test of them is `none:` (the tag cannot be re-pointed to a `verification: test`
  statement because none states it). Same for the version-flag family
  (`llr_1_cmd.10/.12/.15`, all review).

## Per-file counts

| file | tagged routines audited | kept | retagged (tag → other tag or narrowed) | `none:` | tag lines |
|---|---:|---:|---:|---:|---:|
| `aclida_help_pipeline_tests` | 79 | 36 | 18 | 25 | 89 → 84 |
| `aclida_root_command_tests` | 65 | 40 (22 real tags + 18 pre-existing `none:`) | 0 | 25 | 65 → 65 |
| `aclida_occurrence_help_ir_tests` | 14 | 10 | 4 | 0 | 14 → 14 |
| `aclida_command_serialization_aclida2_tests` | 8 | 8 | 0 | 0 | 8 → 8 |
| `aclida_command_serialization_authors_tests` | 6 | 5 | 1 | 0 | 6 → 6 |
| `aclida_doc_facts_tests` | 5 | 5 | 0 | 0 | 5 → 5 |
| `aclida_help_stack_probe_tests` | 3 | 1 | 0 | 2 | 3 → 3 |
| **total** | **180 tagged of 190** | **105** | **23** | **52** | **190 → 185** |

(`aclida_doc_facts_tests` and `aclida_command_serialization_aclida2_tests` were
audited routine by routine and every tag kept: each cited statement's text is
what the routine asserts.)

## Per-routine changes

### `aclida_help_pipeline_tests` (18 retagged + 25 → `none:`)

Narrowed / re-pointed (tag → tag):
- `Test_Build_Returns_Document` `llr_12_help.1` → `.22` — asserts `Section_Count`/`Kind_Of`, not the help text structure.
- `Test_Build_Width_Propagated`, `Test_Build_Has_Usage_Section`, `Test_Build_Has_Options_Section` dropped `.1` (kept `.22`) — document queries, not `.1`.
- `Test_Render_Width_Respected`, `Test_Generate_Help_Width_Applied` `.1` → `.15` — generated help fits the resolved width.
- `Test_Render_Hidden_Section_Absent` `.1` → `.3` — hiding a section.
- `Test_Visible_Flag_Default_In_Output` `.8 .9` → `.9` — the help display of a declared default, not its application.
- `Test_Options_Section_Excludes_Positional_Arguments` `.1 .12 .13` → `.1` — omission from `Options:`, not the variadic token.
- `Test_Optional_Variadic_Token_Shape` `.12 .13` → `.12` — the `[name…]` usage-line form (`.13` is the `<name…>` table form).
- `Test_Variadic_Option_Ellipsis_In_Options_Table`, `Test_Variadic_Option_No_Old_Form_In_Options_Table` `.12 .13` → `.14` — an *option* placeholder, not a positional.
- `Test_All_Five_Annotations_In_Canonical_Order` dropped `.4` — the fixture has no arity annotation (kept `.5/.6/.7/llr_20_shell.5`).
- `Test_Generate_Help_Releases_On_Normal_Path` `.1` → `.29` — build/release leaves no live document (same shape as the `.29` tests of `aclida_help_facade_tests`).
- `Test_Generate_Help_Releases_On_Raising_Renderer` dropped `.1` (kept `.26`) — exception path document release.
- `Test_Render_Releases_Merged_List_On_Raising_Renderer` dropped `.1` (kept `.26`).
- `Test_Render_Unbuilt_Handle_Assertion`, `Test_Render_Freed_Handle_Assertion` `.1` → `.21` — "the renderer is never called … with an unbuilt handle".

`none:` (25) with reasons:
- `Test_Render_Non_Empty_Output`, `Test_Generate_Help_Returns_Non_Empty`, `Test_Generate_Help_Subcommand` — non-empty render smoke checks; `.1` states usage/Arguments/Options structure.
- `Test_Word_Wrap_Wraps_Long_Text`, `Test_Word_Wrap_Preserves_Short_Text`, `Test_Pad_Right_Exact_Width`, `Test_Pad_Right_Already_Width`, `Test_Measure_Definition_Width_Basic`, `Test_Measure_Definition_Width_Capped`, `Test_Render_Definition_List_Aligned` — direct `Help.Layout` / `Help.List_Layout` primitive behaviour; no test-verified statement specifies the primitive (`llr_12_help.15` is the generated help).
- `Test_Set_Command_Category_Display_Priority`, `Test_Set_Option_Category_Display_Priority` — display-priority round-trip, unstated (`llr_12_help.11` is category *descriptions*).
- `Test_Authors_Single_Line_Two_Authors`, `Test_Authors_Empty_No_Authors_Line` — the terminal-help authors line; only the JSON facet (`llr_21_command_ir_json_dump.14`) is test-verified.
- `Test_Negatable_Flag_Syntax_In_Output` — the `--[no-]name` help spelling is not stated by a test-verified requirement.
- the seven `Options_Format_Config` routines (`Default_…`, `Set_Get_…`, `Is_Valid_…` ×2, `Field_Description_Placement…`, `Annotation_Field_Placement…`, `Set_Options_Format_Config_Invalid…`) — `Options_Format_Config` is not governed by any test-verified requirement.
- `Test_Group_Description_Blank_Line_Before_Entries`, `Test_Blank_Line_Between_Groups` — the blank-line layout is not stated by `llr_12_help.11`.
- `Test_Render_Releases_Merged_List_On_Normal_Path` — renderer merged-list release; `.29` covers builder allocations, not the renderer temporary.

### `aclida_root_command_tests` (0 retagged, 25 → `none:`)

- Terminal-help lines not stated by any test-verified statement: `Test_Version_In_Help`, `Test_Authors_In_Help`, `Test_Multiple_Authors`.
- Help smoke / subcommand listing not `.1`: `Test_Generate_Help_Basic`, `Test_Help_For_Subcommand`, `Test_Help_In_Commands_List`.
- Command listing: `Test_Help_Subcommands_List` (review-verified `llr_1_cmd.3`), `Test_Help_Hides_Hidden_Subcommands` (unstated).
- Command tree (`llr_1_cmd.1` is review-verified, `.11` does not state subcommand management): `Test_Add_Subcommand`, `Test_Find_Subcommand`, `Test_Subcommand_Count`, `Test_Add_Nested_Subcommand`, `Test_Three_Level_Nesting`, `Test_Find_Nested_Subcommand`, `Test_Nested_Subcommand_Count`, `Test_Get_Path_String`, `Test_Mixed_Parent_With_Handler`.
- Command categorization/grouping and its ordering (`llr_1_cmd.3` review-verified; `llr_12_help.11` is category descriptions): `Test_Set_Get_Category`, `Test_Multiple_Categories_In_Help`, `Test_Mixed_Categorized_Uncategorized`, `Test_Uncategorized_Commands_Header`, `Test_Category_Alphabetical_Order`, `Test_Command_Category_Display_Priority_Order`.
- Option-category ordering (unstated by `llr_12_help.8`, which states assignment and grouping): `Test_Option_Category_Alphabetical_Order`, `Test_Option_Category_Display_Priority_Order`.

Kept: `Test_New_Root_Command`, `Test_Root_Command_Accessors` (`.11`); the four long-description tests (`.10`); `Test_Help_Usage_Line`, `Test_Help_Options_Section`, `Test_Add_Argument_Root_Help`, `Test_Add_Argument_Subcommand_Help`, `Test_Help_Nested_Command_Path` (`.1`); the five option-category assignment/grouping tests (`.8`); the four epilogue tests (`.9`); `Test_Exit_Code_Constants` (`llr_7_exit_codes.16`); `Test_Run_Lifecycle_Ready` (`llr_1_cmd.16`). The 18 pre-existing `none:` comments were re-read and their reasons confirmed.

### `aclida_occurrence_help_ir_tests` (4 retagged)

- `Test_Required_Option_Annotations` `.4 .36 .37 .38` → `.4` — the `Get_Option_Arity_Description` spelling only.
- `Test_Non_Required_Option_Annotations` `.4 .29 .30 .31 .32` → `.4` — arity-description strings, not parsing/validation.
- `Test_Help_Required_Follows_Declaration` → `.4 .31 .38` — help arity annotation, arity never marks required, `(required)` annotation.
- `Test_IR_Required_Follows_Declaration` → `.17 .31 .38` — the `"required"` IR bullet, arity never marks required, `"required": true`.

Kept: the `.14` repeatable/ellipsis tests and the `.17` IR-facet tests.

### `aclida_command_serialization_authors_tests` (1 retagged)

- `Test_Author_Strings_Escaped_Uniformly` `.12 .14` → `.12` — the escaping mechanics are `llr_21_command_ir_json_dump.12`; `.14` only refers to it.

### `aclida_help_stack_probe_tests` (2 → `none:`)

- `Test_Production_Help_Fits_8MiB_Stack`, `Test_Builder_Renderer_Handle_Fits_8MiB_Stack` — the 8 MiB stack fit of the production help path / handle API is not stated by a test-verified requirement (`.1` specifies help structure).
- `Test_Custom_Renderer_Fits_8MiB_Stack` kept `.26` (nested-generation stack probe and document release).

## Newly uncovered statements

**None.** `gmake trace-check` still reports exactly the 11 `E-TRACE-UNCOVERED`
statements of `bf625a8` (same list, no new id): `llr_17_env.12/.13/.16/.25`,
`llr_20_shell.32`, `llr_21_command_ir_json_dump.10`, `llr_3_hooks.7`,
`llr_6_execution_context_narrow.4/.11`, `llr_7_exit_codes.12`,
`llr_8_parse.15`. Every statement my changes touched (`.22`, `.15`, `.3`,
`.9`, `.14`, `.29`, `.21`, `.11`, `.8`, `.31`, `.38`, `.17`, `llr_1_cmd.11`) is
still covered by another routine (verified by `grep` before retagging: `.11`
→ `test_category_descriptions`; `.8` → `aclida_help_tests`; `.15` →
`aclida_help_layout_tests`; `.29/.26/.25` → `aclida_help_facade_tests`; `llr_1_cmd.11`
→ `aclida_command_tests`, `aclida_run_reset_tests`, `aclida_completion_tests`).

## Suspicious routines (findings, not changed)

- `aclida_help_pipeline_tests.Test_Group_Description_Blank_Line_Before_Entries` —
  the assertion's two `or else` disjuncts are the same expression
  (`Index (Between, "" & LF & LF) > 0 or else Index (Between, "" & LF & LF) > 0`):
  the second is dead.
- `aclida_root_command_tests.Test_Empty_Epilogue_No_Output` — computes
  `Last_Non_Space` in a loop and never asserts on it; only `--help` presence and
  absence of `Examples:` are asserted.
- `aclida_root_command_tests.Test_Fallback_Help_Flag_Character` — only asserts
  `--help` is present; it cannot detect the `-?` fallback it is named for.
- `aclida_help_pipeline_tests.Test_Render_Non_Empty_Output`,
  `Test_Generate_Help_Returns_Non_Empty`,
  `aclida_root_command_tests.Test_Generate_Help_Basic`,
  `aclida_root_command_tests.Test_Empty_Version` — assertions that can hardly
  fail (non-emptiness / a freshly created value).

## Gate

1. `cd libs/cli/tests && alr build` — **Success**, zero errors.
2. `gmake test` — cli **2067** tests, 2067 successful, **0** failed assertions,
   **0** unexpected errors; docgen 311, style 182, reflow 87, common 90,
   aclida_terminal 28 — all 0 failures (identical to `bf625a8`).
3. `gmake trace-check` — `52 file(s): 11 error(s), 0 warning(s)`, all
   `E-TRACE-UNCOVERED`; the list is unchanged from `bf625a8`. No `E-TRACE-METHOD`.
4. Comment-only diff verified: `git diff -U0` contains no non-`--@covers`
   changed line.

No merge, rebase or push. `gmake signoff` / `requirements/signoffs.yaml` were
not run or written.
