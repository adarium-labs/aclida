# R2c-H packet — full routine-level tag audit of the nine config-v2 test files

Worker: codeur-pi (A42), fresh context, ONE attempt. Worktree
`~/.paseo/worktrees/17iq30tk/track2-r2c-h`, branch `track2/r2c-h` created from
`track2/w2-integration` at `4b38727` (config-v2 merged). These nine files were excluded from R2
because config-v2 rewrote them; R2 itself (branch `track2/r2-retag`) does not touch them.

## FILES (tag lines at `4b38727`)

aclida_help_topic_tests (35), aclida_help_facade_tests (31), aclida_error_tests (26),
aclida_suggestions_tests (21), aclida_parse_diagnostics_tests (19), aclida_help_tests (13),
aclida_completion_runtime_tests (8), aclida_unified_defaults_tests (6), aclida_cli_tests (0 —
check whether it holds test routines; if it is only the suite harness, say so).

## RULES

The RULES 1-6 and GATE of the R2c-E/F/G packet apply unchanged
(`git -C /Users/heziode/.paseo/worktrees/17iq30tk/track2-w2-review show 5c492b7:workflow/track2-review-campaign/R2c-EFG-packet.md`):
every tagged routine audited against the statement TEXT (`verification: test` only), narrowest
statement, `none: <true reason>` otherwise, HONESTY OVER COVERAGE (list "newly uncovered"
statements instead of keeping a wrong tag), tag / comment lines only, no file outside the nine.
Accepted precedent (A43): a routine that asserts ONE clause a statement states is valid evidence
for that statement (no need to exercise every clause).

Additional item: `llr_17_env.15` is really verified by `Test_Env_Value_Error` in
`aclida_parse_diagnostics_tests.adb` (span-less diagnostic naming the env variable; R2c-G
re-review confirmed). Read the statement and add the tag if the routine asserts what it states.

Gate as in R2c-EFG, against `4b38727`: `cd libs/cli/tests && alr build`; `gmake test` counts
identical (cli 2113); `gmake trace-check` — before: 0 errors at `4b38727`; report every newly
uncovered id (rule 3). Report into `workflow/track2-review-campaign/R2c-H-report.md`.

Commit on `track2/r2c-h` (Conventional Commits, no Co-Authored-By trailer); never merge, rebase
or push; never write `requirements/`.
