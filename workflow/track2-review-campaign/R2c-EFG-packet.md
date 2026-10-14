# R2c-E/F/G packet — full routine-level tag audit of the A41 FULL-PASS files

Workers: Opus, fresh context, ONE attempt each, one group each. Worktree
`~/.paseo/worktrees/17iq30tk/track2-r2c-<x>`, branch `track2/r2c-<x>` created from
`track2/r2-retag` at `bf625a8`. Why: the A41 Terra sample (`R2-A41-review.json` in worktree
`track2-r2`) found 85 of 206 sampled routines wrong (41 %), dominant fault "a test of one
acceptance clause cites every independently testable sibling statement" (family banner copied to
routine level). A41: every file above 5 % gets a full pass.

## GROUPS (file — tag lines)

- **E — help / IR / docs (190):** aclida_help_pipeline_tests (89), aclida_root_command_tests (65,
  tag comment lines ONLY), aclida_occurrence_help_ir_tests (14),
  aclida_command_serialization_aclida2_tests (8), aclida_command_serialization_authors_tests (6),
  aclida_doc_facts_tests (5), aclida_help_stack_probe_tests (3).
- **F — options / occurrences / parsing (192):** aclida_option_arity_tests (49),
  aclida_occurrence_policy_tests (34), aclida_optional_value_tests (28),
  aclida_option_delimiter_tests (24), aclida_conflict_resolution_tests (20),
  aclida_unknown_parameter_tests (19), aclida_option_level_binding_tests (12),
  aclida_radix_literal_tests (6).
- **G — conditions / i18n / env / run (199):** aclida_concrete_conditions_effects_tests (62),
  aclida_i18n_tests (51), aclida_captured_run_tests (31), aclida_env_tests (25),
  aclida_scoped_env_tests (9), aclida_scoped_constraints_tests (8), aclida_run_reset_tests (8),
  aclida_declaration_checks_tests (5).

(`aclida_delimiter_dispatch_tests.adb` is handled by the R2-T worker.)

## RULES

1. EVERY tagged routine of your files (not a sample): read its body (and the helpers / library
   calls it reaches) and the full text of each cited statement in `requirements/llr/*.yaml`.
   Keep a tag only if the routine ASSERTS a behavior that statement's text states; prefer the
   narrowest statement; several ids only when the routine really verifies each.
2. Otherwise retag to the statement it really verifies (`verification: test` only), or
   `--@covers none: <precise reason>` (a true reason: name the review / proof-verified statement
   or say no statement states this behavior).
3. HONESTY OVER COVERAGE: never keep a wrong tag to preserve a statement's coverage. If your
   change leaves a statement with no test evidence, that is the expected outcome — list it in the
   report ("newly uncovered": id, the routine that lost it, what a real test must assert) for a
   follow-up test batch.
4. Tag / comment lines only: no test logic, assertion or registration change. A routine that
   looks wrong (weak assertion, cannot fail) goes into the report as a finding.
5. Do not touch any file outside your group.
6. SERENA FIRST: `activate_project` with YOUR worktree path, then `initial_instructions`; use
   `get_symbols_overview`, `find_symbol`, `find_referencing_symbols` to see what a routine
   exercises; plain tools / script files for bulk tag edits (no inline `python3 -c`).

## GATE (results into `workflow/track2-review-campaign/R2c-<X>-report.md`)

1. `cd libs/cli/tests && alr build` — zero errors (tag comments only, so nothing else may move).
2. `gmake test` — counts identical to `bf625a8` (cli 2067 run, 0 failures).
3. `gmake trace-check` — report the uncovered list (before: the 11 statements of `bf625a8`);
   every NEW uncovered id must be in the "newly uncovered" list (rule 3). No E-TRACE-METHOD.
4. Report: per file — routines audited, kept, retagged (old → new, one-line reason), `none:` with
   reasons; newly uncovered statements; suspicious routines.

Commit on your branch (Conventional Commits, no Co-Authored-By trailer); never merge, rebase or
push; never write `requirements/` files.
