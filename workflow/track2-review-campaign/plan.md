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
  re-entrancy, A15).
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
- [ ] W3 — test quality audit (cli/tests + TAG-GAP/inherited census) — in-progress (A25: census + slices; review workspace `track2-w3-review` off `f0f3743`). Carried in:
  W3-P1 (vacuous `Assert (True)` evidence citing llr_9_val.16/.17), test-crate
  `-gnatyc` style warnings, the A7 lesson (the test-generation `-gnatc` oracle
  cannot catch elaboration-time defects — audit for runtime-only test defects)
- [ ] W4 — build system, scripts, examples, CI, style-root — blocked on W3 merge
- [ ] W5 — docs: guide rewrite (getting-started, reference, validation how-to) — blocked on W4 merge
- [ ] final — consolidated report + STATUS/CHANGELOG refresh, human merge gate — blocked on W5

Pre-loaded remediation batch (parallel with W1, does not wait for findings):

- [x] R0 — hook rejection exit class (A3 b, six points) — oracle-passed
  (R0 + R0-2 reservation + R0-3, `llr_3_hooks.14`, `llr_7_exit_codes.16`;
  78 EX_CONFIG under sysexits, 4 plain; reserved 2/3/4/64/78), integrated
- [x] R1 — silent hook errors: the hook Error message is printed —
  oracle-passed (same line as R0), integrated
- [ ] R2 — broad --@covers re-tagging (469 TAG-GAP, 975 inherited → suite
  banners reviewed) — after W3 (needs its census) — todo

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
