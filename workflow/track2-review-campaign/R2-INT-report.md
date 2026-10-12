# R2-INT — merge of the R2 re-tagging campaign into `track2/w2-integration`

Merge `12b21a1` (`--no-ff` of `track2/r2-retag` at `2f40cf1`: R2 groups A-G, R2-T, R2-T2, A44
Arity empty-split fix) on top of the config-v2 merge `4b38727` / `5de8bfb`. Git-clean; no semantic
conflict (the R2 tests compile and pass against the config-v2 API). Gate re-run by the
orchestrator (`/tmp/track2_int_gate.sh`).

| # | Step | Exit | Result |
|---|---|---|---|
| 1 | `cd libs/cli && alr build` | 0 | zero compiler messages |
| 2 | `alr build --release` | 0 | zero compiler messages |
| 3 | `gmake test` | 0 | cli 2137 (2113 + 24 from R2), docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — 0 failures |
| 4 | `run-all-backends.sh` | 0 | ok standard, wide_string, wide_wide_string, vss, uxstring + probes (incl. the R2-T narrow.4 negative probe) |
| 5 | `TERM=dumb tools/run_e2e.sh --all-backends` | 0 | 136 ok / 4 skip / 0 FAIL |
| 6 | `TERM=xterm-256color tools/run_e2e.sh --all-backends` | 0 | 136 ok / 4 skip / 0 FAIL |
| 7 | `gmake format && git diff --exit-code` | 0 | no drift |
| 8 | `gmake validate-reqs` | 0 | 0 errors |
| 9 | `gmake trace-check` | 2 | 5 E-TRACE-UNCOVERED, all scheduled: llr_17_env.15 (tag added by R2c-H), llr_17_env.21/.22/.24 (ENV-FIX, A46), llr_20_shell.32 (A39 feature) |
| 10 | `gmake check-workflow` | 0 | ok |
| 11 | `regen_pot.sh --check --no-build` | 0 | .pot up to date |
| 12 | `gmake report` | 0 | stmt+mcdc 81.32 % fully covered (21034 / 25867), 87.15 % incl. partial |
| 13 | `tools/prove.sh cli -- -k --mode=flow` | 1 (KI-039) | 300 unique error-only `(file, message)` — unchanged |
