# A39-INT — merge of the shell-backends feature into `track2/w2-integration`

Merge `ced97e7` (`--no-ff` of `track2/shell-backends`: ADR-0038, llr_20_shell.32/.34/.39-.49,
Backend / Registry / Builtins units, custom_shell example; human gates A59-A88). Conflicts in
`libs/cli/examples/{aclida_cli_examples.gpr, README.md}` resolved by hand (W4-RE2's complete
list / table + `custom_shell` → 26 examples; AGENTS.md count updated). Gate re-run by the
orchestrator (`/tmp/track2_int_gate.sh`).

| # | Step | Exit | Result |
|---|---|---|---|
| 1-2 | builds dev / release | 0 / 0 | zero compiler messages |
| 3 | `gmake test` | 0 | cli 2194, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 — 0 failures |
| 4 | `run-all-backends.sh` | 0 | ok ×5 + probes |
| 5-6 | e2e TERM=dumb / xterm-256color | 0 / 0 | 161 ok / 0 FAIL each (custom_shell included) |
| 7 | format | 0 | no drift |
| 8 | validate-reqs | 0 | 0 errors |
| 9 | trace-check | 0 | 52 files, 0 errors — llr_20_shell.32 now covered; NO uncovered statement left |
| 10-11 | check-workflow / .pot | 0 / 0 | ok |
| 12 | `gmake report` | 2 | KNOWN W4-RC regression (coverage build of the test crates fails under -gnatwe: `aclida_help_examples_tests.adb:102` -gnatwj) — fix batch W4-RC2 in flight |
| 13 | flow | 1 (KI-039) | 300 unique — unchanged |
