# Track 2 — Multi-agent review campaign

Source: `docs/plans/2026-10-05-pre-release-verification.md` § Track 2, plus
the Track 1 gate decisions (questions.md). Status per line:
`todo` → `in-progress` → `oracle-passed` / `blocked`; waves also carry a
`gate` state when the P2/P3 triage decision is pending.

## Chain

- [x] prep — reviewer packets instantiated, scopes frozen — oracle-passed
  (`W1-scope.md`, `W1-packet-review.md`, 2026-10-08)
- [ ] W1 — parsing core review (common + cli parsing/lexer/parser/AST) — gate:
  3/3 reviewers DO NOT SHIP, 25 findings → `W1-triage.md`; human gate A1
  answered 2026-10-08 (`questions.md`). Batches: W1-RC SHIPS (re-review);
  W1-RA failed re-review → W1-RA2 in-progress; R0 failed re-review → R0-2
  (reservation policy) in-progress; W1-RC2 (T5, RC-T1, RC-N1) in-progress;
  W1-RE (OSC 8 detection) in-progress; queued: W1-RB (B6-B8 + T4 + T6) after
  W1-RA2's re-review, then W1-RD (T1+T2 + T3 partial); `Run_Core` handler →
  W2. Then merge the wave (integration branch, never main) and start W2.
- [ ] W2 — validation, hooks, help/help-generation review — blocked on W1 merge
- [ ] W3 — test quality audit (cli/tests + TAG-GAP/inherited census) — blocked on W2 merge
- [ ] W4 — build system, scripts, examples, CI, style-root — blocked on W3 merge
- [ ] W5 — docs: guide rewrite (getting-started, reference, validation how-to) — blocked on W4 merge
- [ ] final — consolidated report + STATUS/CHANGELOG refresh, human merge gate — blocked on W5

Pre-loaded remediation batch (parallel with W1, does not wait for findings):

- [ ] R0 — hook rejection exit class (A3 b, six points): distinct declared
  exit class per CONOPS §4.2 sysexits vocabulary, documented in help + man;
  promote the backlog statement with it; the handler points' status-1 paths
  fold into the same class — in-progress (branch `track2/r0-r1-hooks`,
  packet `R0-R1-packet.md`; ruling: 78 EX_CONFIG under sysexits, plain 4)
- [ ] R1 — silent hook errors: print the dropped Error message at the four
  hook points (diagnosability over narrowing llr_3_hooks.4) — in-progress
  (same batch as R0)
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
- `requirements/conops.md` stays untouched (signed digest); requirement
  changes go through the hlr/llr task specs.
- Track 3 items stay out: X3 check-then-add, proof scope widening, the 44
  unproved checks.
- Run state and reports tracked in git; nothing merges to main — the
  final gate decides.

## questions.md

Escalation channel to the human. Unanswered question = blocked task.
