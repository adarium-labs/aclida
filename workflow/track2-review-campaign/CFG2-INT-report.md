# CFG2-INT — merge of config-v2 into `track2/w2-integration` (A50)

Merge `4b38727` (`--no-ff` of `track2/config-v2` at `79e1658`, which carries the A50 amendment of
llr_16_i18n.7). No conflict: config-v2 had already merged the integration head `448ca2f`; the merged
tree is identical to `79e1658`. Gate re-run by the orchestrator (`/tmp/track2_int_gate.sh`; the
merge agent stopped on a provider billing error after the merge, before the gate).

| # | Step | Exit | Result |
|---|---|---|---|
| 1 | `cd libs/cli && alr build` | 0 | zero compiler messages |
| 2 | `alr build --release` | 0 | zero compiler messages |
| 3 | `gmake test` | 0 | cli 2113, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — 0 failures |
| 4 | `run-all-backends.sh` | 0 | ok standard, wide_string, wide_wide_string, vss, uxstring (2113 each) + probes |
| 5 | `TERM=dumb tools/run_e2e.sh --all-backends` | 0 | 136 ok / 4 skip / 0 FAIL |
| 6 | `TERM=xterm-256color tools/run_e2e.sh --all-backends` | 0 | 136 ok / 4 skip / 0 FAIL |
| 7 | `gmake format && git diff --exit-code` | 0 | no drift |
| 8 | `gmake validate-reqs` | 0 | 0 errors |
| 9 | `gmake trace-check` | 0 | 0 errors |
| 10 | `gmake check-workflow` | 0 | ok |
| 11 | `regen_pot.sh --check --no-build` | 0 | .pot up to date |
| 12 | `gmake report` | 0 | stmt+mcdc 81.11 % fully covered (20982 / 25867), 86.96 % incl. partial; 7 of 19 obligations need human review |
| 13 | `tools/prove.sh cli -- -k --mode=flow` | 1 (KI-039) | 300 unique error-only `(file, message)` — identical count to the `448ca2f` baseline used by config-v2 validate / review-fix |
