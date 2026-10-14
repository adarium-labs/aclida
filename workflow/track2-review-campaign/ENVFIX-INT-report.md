# ENVFIX-INT — merge of ENV-FIX into `track2/w2-integration`

Merge `9572258` (`--no-ff` of `track2/env-fix`: A46 llr_17_env.21/.22/.24, A48 generic validation
message for sensitive sources, A49 standalone env validators (incl. defaults), A54 public API
Set/Get_Option_Env_Category_Display_Priority, Set/Is_Option_Env_Category_Pinned_First,
Set/Is_Option_Env_Category_Hidden, A55/A56 new statement llr_17_env.34; Terra re-review 3 SHIPS, A57).
Git-clean on top of R2c-H / R2-T3. Gate re-run by the orchestrator.

| # | Step | Exit | Result |
|---|---|---|---|
| 1-2 | builds dev / release | 0 / 0 | zero compiler messages |
| 3 | `gmake test` | 0 | cli 2163, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — 0 failures |
| 4 | `run-all-backends.sh` | 0 | ok ×5 + probes |
| 5-6 | e2e TERM=dumb / xterm-256color | 0 / 0 | 136 ok / 4 skip / 0 FAIL each |
| 7 | format | 0 | no drift |
| 8 | validate-reqs | 0 | 0 errors (1 pre-existing warning llr_1_cmd.17) |
| 9 | trace-check | 2 | only llr_20_shell.32 (A39 feature, scheduled) |
| 10-11 | check-workflow / .pot | 0 / 0 | ok |
| 12 | `gmake report` | 0 | stmt+mcdc 81.45 % (21160 / 25980), 87.27 % incl. partial |
| 13 | flow | 1 (KI-039) | 300 unique — unchanged |
