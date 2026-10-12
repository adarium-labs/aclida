# Follow-up packet — config-v2 A11 (test fixes, then the activation point)

Two ordered phases on `track2/config-v2` (on top of `0ee01af`), one commit each.

## Phase 1 — tests (test-generation follow-up)
Fix exactly the nine failures of Q11 per A11 (`workflow/config-v2/questions.md`):
1. `aclida_help_configuration_tests.adb` `Test_Help_Layout_Cap_Reaches_Help` (~328): use a
   30-column FLAG (no value placeholder) so the left column is 30 columns; keep both caps (60:
   description on the flag line; 20: description on the next line).
2. `Test_Section_Renderer_Sees_Layout` (~439) / `Test_Section_Renderer_Sees_Styles` (~692): the
   root must carry a long description so `Section_Description` is rendered (or override a section
   that is always rendered — say which).
3. `Test_Fixed_Help_Msgids_Without_Translator` (~730): enable the env section content
   (`Set_Show_Option_Env_In_Env_Section` or a standalone env entity) so `Environment variables:`
   is legitimately rendered.
4. `aclida_occurrence_help_ir_tests` `Test_Help_Required_Follows_Declaration` /
   `Test_Help_Repeatable_Annotation_Order`: their verbatim `Spy_Translate` returns
   `Aclida.CLI.I18n.Compose_Identity (Request)` (contract llr_16_i18n.4 — say so in a comment);
   expectations unchanged.
5-7. `aclida_suggestion_policy_tests.adb` (~166, ~180, ~216): sub-command names without the
   `Natural'Image` leading space (e.g. `Trim`, or literal names); at distance 0 assert that no
   SUGGESTION is offered (no `'stat…'` candidate) — the generic fallback `help:` line
   (`to list the commands, run '{0} --help'`) IS expected.
8. `aclida_error_styles_tests.adb` `Test_Error_Styles_Parameter` (~193): use an argument-category
   error (Missing_Required / Invalid_Value / Arity_Mismatch / Validation_Error) for the
   `Argument_Name` role.
Do not weaken any other assertion. Oracle: all test units compile (`-gnatc`); `gmake trace-check` 0.

## Phase 2 — implementation
`aclida-cli-commands-root_command.adb` `Generate_Help_Core`: activate the root's translator BEFORE
`Build_Help_Document` (and deactivate on every path, normal and exception, as today); nothing else.
Then the full implementation gate of the feature: `gmake test` 0 failures (cli suite status
checked explicitly — the Makefile loop may not propagate it); `run-all-backends.sh` ALL FIVE
(probes + 8 KiB gate + regex probe); `gmake trace-check-code` 0; `alr build` and `--release` zero
messages; `TERM=dumb tools/run_e2e.sh` (help_demo golden byte-identical; defaults_demo /
help_styles_demo goldens pass); `regen_pot.sh --check --no-build` up to date; then the docs the
blueprint lists (`docs/features.md` migration note, `i18n.md` §4.4 / §4.6, `config-v2.md`
status) and the stale comment in `examples/defaults_demo/src/defaults_demo.adb:20`.

## Rules
Serena first (`activate_project` the worktree). Ada conventions as before. Format only changed
lines. Phase 1 = tests only; Phase 2 = library + docs only. ONE attempt per phase. No
Co-Authored-By; never merge / rebase / push; never `gmake signoff`.
