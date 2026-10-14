# R2cH-INT — merge of R2c-H into `track2/w2-integration`

Merge `0c20476` (`--no-ff` of `track2/r2c-h` at the A53 head: routine-level tags of the nine
config-v2 test files, llr_17_env.15 tag, strengthened llr_9_val.5 tests A52/A53; Terra re-review 3
SHIPS). Git-clean. Gate re-run by the orchestrator (`/tmp/track2_int_gate.sh`).

| # | Step | Exit | Result |
|---|---|---|---|
| 1-2 | builds dev / release | 0 / 0 | zero compiler messages |
| 3 | `gmake test` | 0 | cli 2142, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — 0 failures |
| 4 | `run-all-backends.sh` | 0 | ok ×5 + probes |
| 5 | e2e TERM=dumb | 1 → 0 | first run aborted by an Alire "unexpected error" (concurrent ENV-FIX build race, standard + wide_wide_string skipped); re-run alone: 136 ok / 4 skip / 0 FAIL |
| 6 | e2e TERM=xterm-256color | 0 | 136 ok / 4 skip / 0 FAIL |
| 7 | format | 0 | no drift |
| 8 | validate-reqs | 0 | 0 errors |
| 9 | trace-check | 2 | llr_17_env.21 / .24 (ENV-FIX), llr_20_shell.32 (A39) as scheduled; llr_17_env.22 now covered (aclida_help_tests, A43 clause); llr_9_val.8 NEWLY uncovered — cross-branch effect (R2 retagged the constructor-state carriers to none:, R2c-H dropped the help-display one); real tests written by R2-T3 |
| 10-11 | check-workflow / .pot | 0 / 0 | ok |
| 12 | `gmake report` | 0 | stmt+mcdc 81.32 % (21034 / 25867), 87.15 % incl. partial |
| 13 | flow | 1 (KI-039) | 300 unique — unchanged |

## R2-T3 follow-up merge

Merge `234472d` (`track2/r2-t3`, `c00ce28`: new suite `aclida_static_default_value_tests`, 6 Run-pipeline
routines for llr_9_val.8, mutation-checked; Terra review SHIPS). Tests-only change — reduced gate:
`gmake test` 0 (cli 2148, others unchanged), `run-all-backends.sh` ok ×5, `gmake format` no drift,
`gmake validate-reqs` 0, `gmake trace-check` 3 scheduled uncovered (llr_17_env.21 / .24 → ENV-FIX,
llr_20_shell.32 → A39); llr_9_val.8 covered.
