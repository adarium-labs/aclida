# R2-A41 packet — sampled audit of routine-level tags outside the four R2b groups (A41)

Reviewer: fresh context, READ-ONLY on code. Workspace `~/.paseo/worktrees/17iq30tk/track2-r2`,
branch `track2/r2-retag` at `bf625a8`. Write only your output file.

## SCOPE

The 30 tagged test files of `libs/cli/tests/src` outside groups A-D and outside the nine config-v2
files (767 `--@covers` lines in total; tag counts in brackets):
aclida_help_pipeline_tests (89), aclida_types_constrained_strings_tests (77),
aclida_root_command_tests (65), aclida_concrete_conditions_effects_tests (62), aclida_i18n_tests
(51), aclida_option_arity_tests (49), aclida_delimiter_dispatch_tests (39),
aclida_occurrence_policy_tests (34), aclida_captured_run_tests (31), aclida_optional_value_tests
(28), aclida_validation_callback_arg_ref_tests (27), aclida_env_tests (25),
aclida_option_delimiter_tests (24), aclida_conflict_resolution_tests (20),
aclida_unknown_parameter_tests (19), aclida_typed_relationships_tests (16),
aclida_cli_prerequisites_tests (16), aclida_occurrence_help_ir_tests (14),
aclida_option_level_binding_tests (12), aclida_scoped_env_tests (9),
aclida_scoped_constraints_tests (8), aclida_run_reset_tests (8),
aclida_handler_captured_arg_access_tests (8), aclida_command_serialization_aclida2_tests (8),
aclida_radix_literal_tests (6), aclida_command_serialization_authors_tests (6),
aclida_doc_facts_tests (5), aclida_declaration_checks_tests (5), aclida_help_stack_probe_tests (3),
aclida_help_encoding_tests (3). Known: the `llr_8_parse.7` tags of aclida_delimiter_dispatch_tests
are already ruled wrong (R2-T fixes them) — do not count them, note other defects there.

## METHOD

For EACH file: sample `max(5, ceil(20 %))` tagged routines (all of them if the file has ≤ 5),
spread over the file. For each sampled routine read its body and the cited LLR statement text
(`requirements/llr/*.yaml`) and classify the tag: PRECISE (the routine asserts a behavior the
statement states), OVER-BROAD (cites a statement / clause it does not exercise), WRONG (unrelated
or `verification` not `test`), BAD-NONE (`none:` while a test-verified statement clearly applies,
or a false reason). Also flag routines that rely on a banner tag only (rule 4 of the R2 packet).

SERENA FIRST: `activate_project` with `/Users/heziode/.paseo/worktrees/17iq30tk/track2-r2`, then
`initial_instructions`; use `get_symbols_overview` / `find_symbol` /
`find_referencing_symbols` to see what a routine exercises.

## OUTPUT

`workflow/track2-review-campaign/R2-A41-review.json`: `{ "per_file": [ { "file", "tags",
"sampled", "wrong" (OVER-BROAD + WRONG + BAD-NONE), "rate", "verdict": "OK" | "FULL-PASS" } ],
"findings": [ { "file", "line", "routine", "tag", "class", "evidence" } ], "summary" }` —
`FULL-PASS` when `wrong / sampled > 5 %`. Do not commit; do not edit any other file.
