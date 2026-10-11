# R2-T2 packet — real tests for the typed env-var statements the R2c-G audit left uncovered

Worker: codeur-pi (A42), fresh context, ONE attempt. Worktree
`~/.paseo/worktrees/17iq30tk/track2-r2-t2`, branch `track2/r2-t2` created from `track2/r2-retag`
at `4e0ff68` (R2 groups A-G + R2-T merged; `gmake trace-check` lists exactly
`llr_17_env.1/.5/.6/.9/.14/.15/.21/.22/.23/.24` and `llr_20_shell.32`).

## GOAL

Each of `llr_17_env.1`, `.5`, `.6`, `.9`, `.14`, `.21`, `.22`, `.23`, `.24` gets at least one test that
exercises the stated behavior through the public API (typed env-var factories, a real
`Run` / binding phase, the rendered help, the diagnostics), asserts the outcome the statement
TEXT specifies (not the current output copied back), carries a routine-level `--@covers <id>` tag
and would FAIL if the behavior were removed. NOT in scope: `llr_17_env.15` (really verified by
`aclida_parse_diagnostics_tests.adb:564`, a config-v2 file — its tag comes with the config-v2-files
retag) and `llr_20_shell.32` (A39 feature). End state: `gmake trace-check` lists only those two.

## INPUTS

- The statement texts: `requirements/llr/llr_17_env.yaml` — read every clause of each id.
- Why each one lost its evidence and what a real test must assert:
  `workflow/track2-review-campaign/R2c-G-report.md` ("newly uncovered" + "Follow-up") and the
  Terra reviews `R2c-G-review.json` / `R2c-G-rereview.json` (all in your worktree).
- Existing harnesses to reuse: `aclida_typed_env_vars_tests.adb` (incl. the R2-T
  `Binding_Phase_Test` routines for .12/.13/.16/.25), `aclida_env_tests.adb`, the captured-run
  helpers (`aclida_captured_run_tests.adb`), the help pipeline helpers.
- `llr_17_env.1`: the 8 `*_Env_Factory_Returns_Handle` routines only assert `Handle /= null` —
  a real test exercises the statement's clauses (hierarchy / binding / help / source as stated).

## RULES

1. Tests only — no library change, no requirement change, no change to existing assertions.
   New routines go into `aclida_typed_env_vars_tests.adb` / `aclida_env_tests.adb` or a new file
   registered in the suite tree. Do NOT touch the nine config-v2 test files
   (`aclida_unified_defaults_tests.adb`, `aclida_suggestions_tests.adb`,
   `aclida_help_facade_tests.adb`, `aclida_help_tests.adb`, `aclida_help_topic_tests.adb`,
   `aclida_parse_diagnostics_tests.adb`, `aclida_error_tests.adb`,
   `aclida_completion_runtime_tests.adb`, `aclida_cli_tests.adb`).
2. Each new test: say in the report which code line / behavior removal it detects.
3. A new test that FAILS against the current code = CODE DEFECT: keep it out of the commit
   (verbatim in the report), report it at the head of the final message under `CODE DEFECT:`,
   never weaken it, never change the library; finish the other items.
4. No `Assert (True…)`, no assertion that cannot fail, no swallowed exception, no
   substring check that a neighbouring field could satisfy (pin exact values / exact lines).
5. Environment variables set by a test are cleared in Tear_Down (follow the existing pattern).
6. SERENA FIRST: `activate_project` with `/Users/heziode/.paseo/worktrees/17iq30tk/track2-r2-t2`,
   then `initial_instructions`; `get_symbols_overview`, `find_symbol`,
   `find_referencing_symbols`, symbol / content edits, `get_diagnostics_for_file`; plain tools only
   for builds, git, scripts (no inline `python3 -c`).
7. Ada conventions (read-only): `/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`
   and `ada-lessons-learned.md` next to it. `String_Type` only. Format only what you change.

## GATE (results into `workflow/track2-review-campaign/R2-T2-report.md`)

1. `cd libs/cli/tests && alr build` — zero errors, no new warning in touched files.
2. `gmake test` — 0 failures / 0 errors.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` (env values are strings).
4. `gmake trace-check` — only `llr_17_env.15` and `llr_20_shell.32`.
5. `gmake format && git diff --exit-code` — no drift.
6. Report: per statement — routines added with tags, the clause each asserts, the defect each
   would catch; any `CODE DEFECT:` verbatim; raw gate counts.

Commit on `track2/r2-t2` (Conventional Commits, no Co-Authored-By trailer); never merge, rebase
or push; never write `requirements/`.
