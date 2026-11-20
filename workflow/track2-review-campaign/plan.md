# Track 2 — Multi-agent review campaign

Source: `docs/plans/2026-10-05-pre-release-verification.md` § Track 2, plus
the Track 1 gate decisions (questions.md). Status per line:
`todo` → `in-progress` → `oracle-passed` / `blocked`; waves also carry a
`gate` state when the P2/P3 triage decision is pending.

## Chain

- [x] prep — reviewer packets instantiated, scopes frozen — oracle-passed
  (`W1-scope.md`, `W1-packet-review.md`, 2026-10-08)
- [x] W1 — parsing core review (common + cli parsing/lexer/parser/AST) —
  oracle-passed 2026-10-08. 3/3 reviewers DO NOT SHIP, 25 findings →
  `W1-triage.md`; human gates A1-A6 (`questions.md`). Closed lines, each
  re-reviewed by a fresh Terra: lexer/parser (W1-RA, RA2, RB, RD), conversion
  (W1-RC, RC2, RC3, RC4, RC5), hyperlinks (W1-RE, RE2, RE3 — RE3 accepted by
  A6), hook exit status (R0/R1, R0-2, R0-3). Integrated on
  `track2/w1-integration` (NOT main; merge of the four lines + run state,
  `b6a65db`): validate-reqs, trace-check, check-workflow 0 errors; style
  182/182, common 90/90, CLI 1980/1980 on all five backends; e2e 136/136
  under both `TERM=xterm-256color` and `TERM=dumb` (all backends). Carried:
  `Run_Core` handler → W2; W4-T1 PTY harness; post-release encapsulation item
  (`Command`, `Parse_Tree`); N2 → Track 3; N7 → W5; test-crate style warnings
  → W3/W4.
- [x] W2 — validation, hooks, help/help-generation review — oracle-passed
  2026-10-10. 3/3 reviewers DO NOT SHIP (baseline `3810de6`), 39 findings →
  `W2-triage.md` (C1-C12); human gates A7-A24 (`questions.md`). Closed lines,
  each re-reviewed SHIPS by a fresh Terra: hooks (W2-RA, RA2), validation
  (W2-Q7, RB, RG, RJ, RJ2, RJ3 text), prerequisite i18n (W2-RE), run core
  (W2-RD … RD5: nested `Run` rejected, A15 / A17), help (W2-RC … RC3, RH,
  RH2), outcome records (W2-RI, RI2), legacy help removal + opaque owning
  help handle + private IR + test seams in the test project (W2-RL … RL4,
  A20-A24). Integrated on `track2/w2-integration` (NOT main; `b1a3e88`;
  W2-INT and W2-INT2 merge reviews SHIPS): 5 backends 2022/2022 each + help
  surface probes, e2e 136 ok / 4 skip under both TERM (all backends), 35
  examples build, `gmake test` (cli, docgen, style, reflow, common, terminal),
  validate-reqs (1 warning W-RS3), trace-check, check-workflow, `.pot`; proof
  error set unchanged (KI-039). Carried: P2 RRA3-F1, RRG-F1, W-RS3; KI-040
  (custom-renderer `Help_Section` / `Definition_List` by value) → design
  episode below; post-release: per-run argument storage (full `Run`
  re-entrancy, A15; **dropped**, human decision 2026-11-20, Track 2 remnants study § H, Q1: nested `Run` stays rejected as a permanent contract).
- [x] DESIGN — help extension contract v2 (human-scheduled, A23) — oracle-passed
  2026-10-10. Feature `help-extension-contract-v2` (run state
  `workflow/help-extension-contract-v2/` on `track2/help-contract-v2`): ADR-0036
  accepted (pull facade over the owning `Help_Document` handle, `Renderer_Func`
  returning `Terminal_Buffer`, `Render_Section`, private `Help.List_Layout`,
  in-place builder, `Example_Count` / `Example_At`), llr_12_help.18 .21-.29;
  full chain to review SHIPS (2 P2 fixed, re-review SHIPS); facade proved at
  Silver; KI-040 closed (largest public help object 3,248 B on vss). Merged
  W2-INT3 `6440166`. Then W2-COV (`gmake report` red since the W2 execution
  changes: gnatcov-instrumented SPARK RM 7.7 early-call error, fixed by a pure
  reorder) merged W2-INT4 `573039b`; `gmake report` now part of the integration
  gate (exit 0, stmt+mcdc 80.3 % full). Integration head `f0f3743`.
- [x] W3 — test quality audit (cli/tests + TAG-GAP/inherited census) — DONE 2026-10-12.
  Census + slices (A25) → W3-RA…RG remediation + re-reviews; code defects fixed by human
  decision (Last_Wins validation, validation result channel A34, provider name, With_Help_Hint
  deleted, config retired → config-v2 feature ADR-0037, A50 llr_16_i18n.7); R2 re-tagging
  (A35-A41; groups A-H, R2-T/T2/T3 real tests; A44 Arity empty split; A43/A52/A53 test rules);
  ENV-FIX (A46/A48/A49/A54-A57: env help placeholder / reserved category + public API /
  sensitive masking incl. new llr_17_env.34, generic validator message, standalone env
  validators). Integration head `0a66e1f` (reports CFG2-INT, R2-INT, R2cH-INT, ENVFIX-INT):
  full gate green — cli 2163 ×5 backends, e2e 136 ×2 TERM, `gmake report` 81.45 % stmt+mcdc,
  flow 300 unique (KI-039 unchanged); trace-check: only llr_20_shell.32 (A39 feature).
  Carried out of W3: test-crate `-gnatyc` style warnings → W4; weak tests reported by the R2c
  workers (duplicate `or else`, near-unfalsifiable non-empty asserts, env factory `/= null`,
  i18n goldens not varying the seam, duplicate topics-title tests, Test_Set_Per_Command_Mode,
  P3 flag help status wording A57) → a later test-quality batch; requirement gap: `--help`
  wins over required/repeat validation (no test-verified LLR); RRA3-F1, RRG-F1, W-RS3 on
  llr_1_cmd.17 (carried P2). → all allocated in § Queues (2026-10-14); RRG-F1 closed (W2-RJ).
- [x] A39 — feature: application-registered shell backends — DONE 2026-10-13 (full chain, gates
  A59-A88; ADR-0038; llr_20_shell.32/.34/.39-.49; merged `ced97e7`, coverage task `326e361`).
- [x] W4 — build system, scripts, examples, CI, style-root — DONE 2026-10-14. Review wave Terra +
  Sol + Opus (A58) → 7 P1 + 13 P2/P3 (A60-A62); batches RA (CI full parity, published sibling
  pins A93, fail-closed checkout A94), RB (tracer exact pins + drift check, coverage inventory +
  ratchet A69-A76), RC (-gnatwe everywhere A61) + RC2 (-O0 coverage regression), RD (fail-closed
  scripts), RE1/RE2 (honest examples); PROV-SENS (A79-A95: provider/declared sensitivity masked in
  every diagnostic, excerpt redaction, display width; KI-041). Integration `28b7624`: full gate
  green — cli 2245 ×5 backends, e2e 161 ×2 TERM, report 82.37 % (baseline ratcheted), flow 300,
  no uncovered statement. Carried: CI never run on a GitHub runner; Linux tracer solve untested;
  Serena / Alire-race tooling notes; weak-test backlog (W3 list) → post-campaign.
- [x] W5 — docs (authoring wave, not a review fan-out): guide rewrite from code reality
  (getting-started, reference, validation how-to), W1 N7 stale package headers, merge the two
  terminal-layout tech-specs, remaining doc drift (W2-RL-006 class), plus the W5-carry queue
  below. DONE 2026-10-14: authoring (quotidien) + light review (Terra SHIPS, Sol 1 P1 → fix → Terra SHIPS) + W5-D (Mermaid-only, Diátaxis audit; Terra SHIPS, 44/44 rendered); merged `e9635a9` + `cb48c38`, full gate green
- [ ] final — consolidated report DONE (`TRACK2-FINAL-report.md`, integration 0f86d44); STATUS/CHANGELOG refresh + HUMAN MERGE GATE pending

## Queues (every carried item has an owner; housekeeping 2026-10-14)

W5-carry (done in W5, by the authoring worker):
- W1 N3: container equality comments say "all fields" while the `=` ignores fields. Correct the
  comments to match the code; changing the code is not in scope.
- W1 N7: stale package headers ("future" parser, `Aclida.Strings`, old SPARK status).
- W2-RL-006 class: present-tense instructions on deleted APIs (`Format_Argument`,
  `Format_Option_Or_Flag`, legacy help surface) in `docs/tech-specs/*` and the guides.

Final-gate queue (the human decides at the merge gate: fix before release, or Track 3 /
post-release; each line gives the orchestrator's recommendation):
- FG-1 W1 N1: `Get_Option_Value` conflates absent / empty / bare optional value and returns the
  first occurrence. A28 fixed `Last_Wins` validation, but the accessor semantics were never
  re-examined. Rec.: Track 3 API item (X3 error-shape design).
  **Closed** (2026-11-20): the accessor is deleted (ADR-0043 D3 and L2); `libs/cli/src`
  no longer declares `Get_Option_Value` (Track 2 remnants study, § 1 row 5).
- FG-2 W1 N5: unused `Integer_Vectors`, duplicate `String_Vectors` wrappers, two constructors
  with different default capacities. Rec.: post-release cleanup.
- FG-3 W1 N6: `Tokenize_Args_Leveled` treats argv beyond `Levels'Range` as level 0 instead of
  stating a Pre. Rec.: Track 3 proof-quality queue, next to N2.
  **Closed** for the contract (2026-11-20): the Pre is stated at
  `libs/cli/src/aclida-cli-parsing-lexer.ads:196-200` (study § 1 row 7). Body and tests
  were not re-audited.
- FG-4 W3 weak-test batch: duplicate `or else` disjunct (help_pipeline), near-unfalsifiable
  non-empty asserts, 8 env-factory `/= null` tests, i18n goldens that never vary the seam,
  duplicate topics-title tests, `Test_Set_Per_Command_Mode` never reads back, root_command
  `Test_Empty_Epilogue_No_Output` / `Test_Fallback_Help_Flag_Character`, A95 leftovers,
  P3 flag-help status wording (A57). Rec.: one post-campaign test-quality batch (W3 rule:
  strengthen, a failing strengthened test = code defect).
- FG-5 Requirement gap: `--help` wins over required / repeat validation, with no test-verified
  LLR. Rec.: llr task (new statement + test), before release, because this is user-visible
  behaviour.
  **Closed at requirement level** (2026-11-20): `requirements/llr/llr_8_parse.yaml:1039-1057`
  is `implemented` and cites FG-5 (study § 1 row 9). Its test was not re-checked.
- FG-6 RRA3-F1 (P2): the total-capacity test does not evidence the strengthened public hook
  registration contracts (no implementation trace). Rec.: one LLR statement on the public
  preconditions + a contract-inventory check, alongside FG-5.
  **Closed at requirement level** (2026-11-20): the decision is recorded in
  `requirements/llr/llr_3_hooks.yaml:515-520` (study § 1 row 10). The statement and its test
  were not re-checked.
- FG-7 W-RS3 on `llr_1_cmd.17` (3 "shall"). Rec.: split it like A56 (new contiguous statement +
  retag), alongside FG-5; the alternative is `rs3:skip` with a meta.decision.
  **Closed** (2026-11-20): the split is done. `llr_1_cmd.17` carries the chain statement and
  `llr_1_cmd.20` the second-`Next` statement (study § 1 row 11).
- FG-8 W4 carried: CI never run on a GitHub runner; Linux tracer solve untested. Rec.: the first
  push of the release branch is the test; this belongs to the human.
- FG-9 (found in W5): `tools/ci/checkout-siblings.sh` with `SIBLINGS_DIR=<elsewhere>` still runs
  `ln -sfn` into the repository's parent (lines 79-90, by design for the CI cache), while its
  header's usage line suggests an isolated run. Root cause of the shared Paseo sibling links
  pointing into `/tmp/w4ra-rereview3…` since the W4-RA re-review 3. Rec.: document the relink in
  the header + an opt-out (`NO_LINK=1`) before release; re-point the shared links (human, outside
  the repo).
  **Closed in code** (2026-11-20): `NO_LINK=1` is implemented (`tools/ci/checkout-siblings.sh:105`)
  and documented in the header (`:28-41`) (study § 1 row 13). Still open, human only: re-pointing
  the shared Paseo links, which lies outside the repository.
- Closed: RRG-F1 (W2-RJ `198e7ef`); llr_20_shell.32 (A39, covered, no waiver).

Pre-loaded remediation batch (parallel with W1, does not wait for findings):

- [x] R0 — hook rejection exit class (A3 b, six points) — oracle-passed
  (R0 + R0-2 reservation + R0-3, `llr_3_hooks.14`, `llr_7_exit_codes.16`;
  78 EX_CONFIG under sysexits, 4 plain; reserved 2/3/4/64/78), integrated
- [x] R1 — silent hook errors: the hook Error message is printed —
  oracle-passed (same line as R0), integrated
- [x] R2 — broad --@covers re-tagging — DONE, integrated (see W3 entry)

## Per-wave loop

1. Freeze the wave scope (files + commit = current main) in
   `workflow/track2-review-campaign/W<n>-scope.md`.
2. Create ONE review workspace (worktree, branch-off, READ-ONLY intent);
   dispatch the three reviewers into it, fresh context each:
   `reviewer-pi` (Terra — correctness/concurrency), `codex/gpt-6.1-sol`
   (logic/edge cases), `quotidien` (Opus — API design; W3 lead on test
   integrity). Emphasis table in the source plan § Track 2.
3. Reviewers answer with packet-review.md's format: verdict SHIPS/DO NOT
   SHIP + findings JSON v1 (P0–P3, confidence, category, evidence).
4. Run the repo-local review-orchestrator merge (normalize, conservative
   dedupe, deterministic triage) → `W<n>-triage.md`.
5. **P0/P1 → remediation immediately** (they block release by definition).
   **P2/P3 → human triage gate** (which ones to take) — the ONLY per-wave
   human stop.
6. Remediation: one codeur-pi worker per scoped batch (task-packet style,
   its own worktree workspace, fresh context), gate = build + tests +
   trace-check green. Cap: ONE remediation attempt per finding; failure
   escalates to the human, never a silent retry.
7. Re-review the FIX DIFFS only (Terra, fresh context, cheap) before the
   wave closes. Wave done = all taken findings remediated or escalated.

## Standing rules

- Reviewers never edit anything; remediation happens in remediation
  workspaces, never the reviewers'.
- The review merge script is the repo-local `review-orchestrator` skill's
  (workflow unchanged from Track 1's usage).
- Every finding keeps its reviewer attribution and confidence through the
  merge; no silent dedupe.
- Requirement changes go through the hlr/llr task specs. Since A8
  (2026-10-08) the project is pre-release and not yet open source, so
  `requirements/conops.md`, HLR and LLR MAY be modified (each change traced
  with a `meta.decision` / a dated note citing the human answer); the former
  "conops.md stays untouched (signed digest)" rule is lifted.
- Track 3 items stay out: X3 check-then-add, proof scope widening, the 44
  unproved checks.
- Run state and reports tracked in git; nothing merges to main — the
  final gate decides.

## questions.md

Escalation channel to the human. Unanswered question = blocked task.
