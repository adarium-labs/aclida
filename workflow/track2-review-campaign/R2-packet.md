# R2 packet — broad `--@covers` re-tagging of the `libs/cli` test suite (after W3)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-r2`, branch
`track2/r2-retag`, created from `track2/w2-integration` at `448ca2f` (W1 + W2 + help contract v2 +
W2-COV + all W3 lines integrated, full gate green). ONE attempt.

## GOAL

Every test routine of `libs/cli/tests/src` carries a precise, routine-level trace tag: the
requirement(s) it ACTUALLY exercises (`--@covers <llr ids>`), or an explicit, justified
`--@covers none: <reason>` when no test-verifiable requirement applies. No routine relies on a
suite-banner ("inherited") tag any more, and no tag cites a requirement the routine does not
exercise.

## FACTS

- W3 census (`git show track2/w3-review:workflow/track2-review-campaign/W3-census.md`, item 5,
  taken at `f0f3743`): 252 TAG-GAP routines, 896 routines covered only by inherited suite-banner
  tags (55 LLRs reached only through inherited tags), 0 unknown ids. The W3 lines changed tags
  since — recompute at `448ca2f` before starting (reuse the census scripts under
  `W3-census/` on that branch).
- Known blanket tag: 63 routines of `aclida_root_command_tests.adb` carry
  `--@covers llr_12_help.9 llr_12_help.10` (epilogue / long-description rendering) without
  exercising it (W3-RF re-review RRF-2).
- The trace tool rejects a test tag on a requirement whose `verification` is not `test`
  (`E-TRACE-METHOD`) and flags untraced test nodes (`E-TRACE-UNTRACED`): use
  `--@covers none: <reason>` for those routines.

## SCOPE

All of `libs/cli/tests/src/**` EXCEPT the files the parallel `config-v2` feature rewrites (to
avoid merge conflicts): `aclida_unified_defaults_tests.adb`, `aclida_suggestions_tests.adb`,
`aclida_help_facade_tests.adb`, `aclida_help_tests.adb`, `aclida_help_topic_tests.adb`,
`aclida_parse_diagnostics_tests.adb`, `aclida_error_tests.adb`,
`aclida_completion_runtime_tests.adb`, `aclida_cli_tests.adb` — list their remaining gaps in the
report for a follow-up. `aclida_root_command_tests.adb` IS in scope (the 63 blanket tags), but
touch ONLY tag comment lines there.

## RULES

1. Tag / comment lines only: no test logic, assertion or registration change (if a routine
   looks wrong, list it in the report as a finding — do not fix it here).
2. For each routine: read what it calls and asserts; tag the LLR statement(s) whose text it
   verifies (`requirements/llr/*.yaml`, `verification: test`); prefer the narrowest statement;
   several ids are fine when the routine really verifies several.
3. Never remove the LAST test tag of a requirement without adding the real one elsewhere (check
   with the trace tool before / after); never tag a `verification: review` / `proof` statement.
4. Suite banners: keep the descriptive `@relation(...)` comments, but no routine may depend on a
   banner `--@covers` any more (move the evidence to routine level or `none:`).
5. SERENA FIRST: `activate_project` with
   `/Users/heziode/.paseo/worktrees/17iq30tk/track2-r2`, then `initial_instructions`; use
   `get_symbols_overview` / `find_symbol` / `find_referencing_symbols` to see what a routine
   exercises; plain tools / scripts for bulk tag edits (no inline `python3 -c`; write script files).

## GATE (results into `workflow/track2-review-campaign/R2-report.md`)

1. `cd libs/cli/tests && alr build` — zero errors.
2. `gmake test` — 0 failures (nothing but comments changed: the counts must equal `448ca2f`).
3. `gmake trace-check` — 0 errors, 0 warnings.
4. Before / after census (same scripts): TAG-GAP count, inherited-only count, LLRs reached only
   through inherited tags, number of `none:` tags with their reasons grouped, LLRs that LOST all
   test evidence (must be 0) and LLRs that GAINED routine-level evidence.
5. The list of routines that look wrong (rule 1) and of the excluded files' remaining gaps.

Commit on `track2/r2-retag` (Conventional Commits, no Co-Authored-By); never merge, rebase or
push; never write `requirements/signoffs.yaml` or run `gmake signoff`.
