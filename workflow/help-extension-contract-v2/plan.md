# Feature: help-extension-contract-v2 — pull-facade help extension contract (Track 2 DESIGN episode, A23; ADR-0036)

Branch `track2/help-contract-v2` from `track2/w2-integration` `b1a3e88` (deviation from the
default `origin/main` base: Track 2 integrates on `track2/w2-integration`; nothing merges to
main before the Track 2 final gate). All tasks run in this worktree
(`~/.paseo/worktrees/17iq30tk/track2-help-v2`, workspace `wks_561ad5b20f038035`).

- [x] architecture — oracle-passed (`ef3da91`; human design gate 2026-10-10: A1 Terminal_Buffer, A2 split Layout, A3 in-place builder, A4 derived LLR; ADR-0036 accepted)
- [x] llr — oracle-passed (`202847c`: llr_12_help.21-.29 added, .1 .3 .4-.7 .14-.16 .20 and llr_17_env.19/.20 amended; human LLR gate 2026-10-10, A5)
- [x] plan — oracle-passed (`d7bc98f`, implementation.md 861 lines; P1-P13 choices in §0)
- [x] ads — oracle-passed (`a2d6b45`; specs -gnatc OK, trace-check-code 0 errors; human interface checkpoint 2026-10-10)
- [x] test-generation — oracle-passed (`8c78936`; 31 facade routines + 8 MiB nested-renderer probe, 6 test files migrated, 7 negative compile probes + size gate; tests -gnatc OK, trace-check 0 errors; A6 ratifies the .28 trace mapping)
- [x] example — oracle-passed (`904fae5`; help_demo renderer on the v2 facade, -gnatc OK, golden untouched; human API checkpoint 2026-10-10: natural, continue)
- [x] implementation — oracle-passed (`f39a966` `f7a4fc1` + follow-up A7/A8 `403811c` `8d4ed45` `18c56c2`; orchestrator re-run: gmake test 0 failures (cli 2055), trace-check-code 0, run-all-backends 5/5 2055 each + 8 negative probes, vss worst public object 3,248 B)
- [ ] prove — in-progress (Silver target on the facade query bodies, no new unproved check vs KI-039)
- [ ] validate — todo (+ run-all-backends.sh all 5 with help-surface probes, e2e --all-backends)
- [ ] review — todo
