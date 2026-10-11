# Feature: config-v2 — retire the global Aclida.Defaults.Config and Help_Styles (Track 2 A29 / A33; ADR-0037)

Branch `track2/config-v2` from `track2/w2-integration` `f0f3743` (Track 2 integrates on
`track2/w2-integration`; nothing merges to main before the Track 2 final gate). All tasks run in
this worktree (`~/.paseo/worktrees/17iq30tk/track2-config-v2`, workspace `wks_aaa332786c01628e`).

- [x] architecture — oracle-passed (`0c7c250` + Help_Styles amendment `6273708`; human design gate 2026-10-11: A1 per-root records, A2 read the real built-in flags, A3 Compose_Identity, A4 Terminal_Width process-wide, A5 remove Max_Completion_Items, A6 ADR-0037 accepted with Help_Styles in scope)
- [x] llr — oracle-passed (llr_19_config .5/.6/.7/.9 retired in place + FUNC-CONF-011/012/020/030 retired in legacy_dispositions; .1-.4/.8/.10/.11 amended; new .13 help palette / .14 error palette; llr_16_i18n.7 Compose_Identity; knock-on llr_9_val.5, llr_15_diagnostics.8, llr_16_i18n.4/.6, llr_12_help.15/.22, llr_13_help_topics.6, hlr_6_cli_env_config.3) — human LLR gate approved 2026-10-11 (A8), oracle re-run by the orchestrator: validate-reqs 0 errors
- [x] plan — oracle-passed (`946c306`; P1-P13 incl. P3 capabilities stored in the help document for colour tests, P5 builtin names before Run, P6 Suggestion_Count function removed, P13 .pot changes); integration (W3) merged into this branch `42f0ddf` before ads
- [x] ads — oracle-passed (`00a9371`; 10 library specs -gnatc OK, trace-check-code 0 errors; human interface checkpoint 2026-10-11, A9)
- [x] test-generation — oracle-passed (`6625c7c`; 89/91 test units -gnatc OK — the 2 seam bodies are implementation-owned per blueprint §6.10; trace-check 0 errors, the 6 previously uncovered LLRs now covered; elaboration review clean)
- [x] example — oracle-passed (`36156c1`; example sources -gnatc OK, re-run by the orchestrator; human API checkpoint 2026-10-11, A10)
- [x] implementation — oracle-passed (`b429f7a` `68d5de5` + A11 follow-up `626c836` tests, `cf26bd2` translator activated before the build; orchestrator re-run: gmake test 0 failures (cli 2113), trace-check-code 0; worker: 5 backends 2113 + probes, release build, e2e help_demo byte-identical, .pot up to date; open: aclida_scoped_constraints_tests:372 assertion adapted to Compose_Identity, help_styles_demo error formatting gated on capabilities)
- [x] prove — worker-passed (`f0ac76c`; codeur-pi after the Fable worker was stopped, A42: Suggest_Command / Suggest_Option Posts 3/3, Scan_Token 23/23, Compose_Identity Post proved, 3 unproved Unbounded "&" length preconditions at i18n.adb:125/128/132 justified; flow error set identical to `448ca2f` (943 / 300 unique); gmake test cli 2113, trace-check-proof 0) — full oracle re-run in validate
- [ ] validate — in-progress
- [ ] review — todo
