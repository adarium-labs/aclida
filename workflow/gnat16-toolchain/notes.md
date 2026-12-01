# gnat16-toolchain — notes (orchestrator)

## Decisions
- 2026-12-01 orchestrator: private sandbox /home/heziode/workspaces/gnat16/ (aclida worktree + sibling git
  worktrees at CI pins; termicap on branch build/gnat16-sparklib from 2883ec6). Reason: path pins `../../../<sib>`
  would otherwise build GNAT 16 objects inside the shared sibling checkouts used by the frozen lots (GNAT 15).
- 2026-12-01 orchestrator: never change the machine-global Alire selection (stays 15.2.1); the crates must
  resolve gnat_native 16.1.0 by themselves (manifest constraint, T1 SPEC 4) so remote hosts need no config change.
- Paseo workspace wks_10544075238b84cd (local, path above).

## In flight
- T1 coder Haiku fa5f83d8-e2d0-4cd3-a1a3-9c054e5acb7c DONE (c5cfa430, fa141649; termicap 8516092). Keep for review fix rounds only.
- T2 coder Haiku 29b41da2-679d-473a-bbdd-08bb4c63f19e (termicap rebase on edef90f, tools, CI, docs, requirement). Refusals: 0.
- T2 DONE (4e39cf9e..16c93a0f; termicap daafc44, a5401a2 on edef90f). A1: regenerate .pot (a0fc8c74).
- R1 Terra e0dd2b42: DO NOT SHIP (T2 refusals: 1). F1 P1 ci.yml:1309/1331/1350 trace-check uses GNAT 16 toolchain
  for the 15.1.2-pinned tracer; F2 P1 docs/known-issues.md:761-772,793 KI-042 still states GNAT 15 floor.
  Fix round sent to T2 coder 29b41da2 (CI/docs only).
  Parent note 2026-12-01: two writers in one worktree breaks Règle 5. Decision: T2 fix moved to its own worktree
  /home/heziode/workspaces/gnat16/aclida-r1fix (branch build/gnat16-r1fix off 16c93a0f); orchestrator cherry-picks
  its commits onto build/gnat16-toolchain once T3 has finished. Main worktree checked clean of T2 edits at redirect.
  Fix done: F1 CONFIRMED 06b05ec4 (ALIRE_TOOLCHAIN_TRACER 15.1.2), F2 CONFIRMED 686c944e (on build/gnat16-r1fix).
- R2 Terra 7842ed53: DO NOT SHIP (T2 refusals: 2). F1, F2 RESOLVED; F3 P1 .github/actions/cache-build/action.yml:111
  input doc omits ALIRE_TOOLCHAIN_TRACER. ESCALATION (ladder: 2 refusals → fresh Sonnet): Sonnet e48a5b14 fixes F3 +
  adversarial sweep of all CI toolchain statements, worktree aclida-r1fix. Next refusal count on Sonnet starts at 0
  (2 more → fresh Opus last try). Sonnet done: F3 CONFIRMED ecd6b41e (+ sweep: ci.yml:40,188-190; ci-caching.md;
  ci-pipeline.md). R3 Terra 59a1ce9a on 686c944e..ecd6b41e: SHIPS (0 findings).
  T2 = SHIPS. Cherry-picked onto build/gnat16-toolchain as ece6b48e 3c7fe468 e5427a90 (HEAD e5427a90).
- T3 run 2: ee553e7d build(sparklib) (drop direct sparklib dep in style/reflow/layout/cli/aclida_terminal; local
  sparklib.gpr copies in aclida_terminal, docgen; root cause: GNATprove 16 rejects two SPARKlib projects in one
  closure, termicap's config withs sparklib). Full `tools/prove.sh -- -k` RC 0, 1324 s; normalised: common 26=26,
  style 26=26, others 0=0, cli 112→113 (+1 NEW flow `User_Code.World is not written in User_Code`,
  aclida-cli-user_code.ads:30-31). Candidates 52e6c055. Flow checker RC 1 on that finding.
  Orchestrator: Terra review de00fe45 on 16c93a0f..52e6c055 (sparklib design + candidates); T3 d1c754ea diagnoses
  the World finding on GNAT 15 main in a throw-away worktree ~/workspaces/aclida-g15probe (shared GNAT-15 siblings).
- R T3-r1 Terra de00fe45: DO NOT SHIP (T3 refusals: 1). Only finding P1-F1: ee553e7d commit message falsely lists
  cli and aclida_terminal as non-users of SPARK units (aclida-terminal.ads:89, aclida-cli-command.ads:49-50).
  Design (transitive SPARKlib route via termicap) not flagged. Fix = reword ee553e7d (unmerged branch), queued to T3.
  Done: 8f32528f; branch replayed, HEAD 2e0fd824, `git diff e5427a90 2e0fd824` empty. R2 Terra 487b8e79 (delta): SHIPS. T3 = SHIPS.
- World flow finding diagnosis (T3): toolchain-induced. GNAT 15 probe on 8214bf34: flow checker RC 0, 29 findings,
  World absent; GNAT 16: 30, World present; user_code source unchanged. 7 contract variants failed (repro
  /tmp/gnat16-proof/uc/). Advisor Astra high 02196b8e asked for a sound SPARK modelling before any human question.
- T3 coder Haiku d1c754ea: first run blocked at style — `duplicate project name "SPARKlib"` (tracked local
  libs/{common,style}/sparklib.gpr copies vs sparklib 16.1.0). common: 26 = 26 after stripping
  ` [provers reached … limit …]` suffixes (0 NEW). Commits 47eb41c8, 331dd5b9, 5935f26f. Cache key
  FSF_16.1.0_Why3_1.8.2+git_alt-ergo_2.6.1_cvc5_1.3.2_z3_4.15.4. Orchestrator: fix the gpr root cause in-lot
  (project files, no public API), then full prove + flow for all crates (continued on same agent).
- Explore 41ca9589 DONE: remote_gate closing cannot run this branch on either host as is:
  sibling check (remote_gate.sh:500-507) wants host ~/workspaces/termicap HEAD == pin (hosts at 2883ec6) → exit 3,
  no per-slug sibling root (:434-435, :503); new slug copies the shared clone's GNAT-15 alire.lock files (:526-534).
  Host caches: tower has no gnat_native 16 / gnatprove 16 / sparklib 16; VPS has gnat_native 16.1.0 only.
  Closing steps (:129, :148-161): build-dev, build-release, all-backends, e2e-all, prove, prove-diff, flow,
  coverage, reqs, pot, dco, pre-review:BASE=main.
  Decision (orchestrator): T4 = same step list run LOCALLY on dev in the sandbox by a runner (no host change);
  tower re-run after the parent's sibling cutover offered as a QUESTION in the report.

- 2026-12-01 human answers (questions.md A1–A4): World fix option A; baselines regenerated after it (cli 112);
  closing gate local in the sandbox; parent pushes termicap a5401a2.
- T5 (World fix + baseline regeneration) → Terra review → T6 local closing gate runner → report "ready to merge".

## For the parent report
- CLAUDE.md is gitignored (local): parent updates line 77 termicap pin 2883ec6 -> a5401a2 + toolchain lines.
- termicap a5401a2 must be pushed (GitHub) before the CI sibling checkout works; needs parent/human OK.
- STATUS.md touched by 8684177b (toolchain statements); this lot is reviewed.
- Local gates used the global gpr-build 25.0.1; CI resolves 26.0.1 with gnat 16.1.0.
- .pot regen also added a boolean_forms.adb:237 ref: main's catalogue was already stale (lot 3).

## Pitfalls
- Hook blocks any command line containing the literal word for the prover binary outside `alr exec --`.
- T5 Haiku ed5d9493: a30b70d8 (User_Code option A + B-CB-1), 20bfc366 (baselines: common 26, style 26, cli 112,
  others 0; text-only). Flow RC 0 (29, World absent), prove RC 0, prove-diff RC 0, reqs/trace/pot RC 0, pre-review
  RC 2 (TESTS: help-builder + user_code exceptions; MASKING passes with PRE_REVIEW_ALLOW=MASKING). Terra review T5 r1.
- T5 reviews: r1 Terra 69e973a8 DNS (T5-F1 false causal sentence in boundaries.md:73; T5 refusals: 1), fix ea4dc8fe,
  r2 Terra 8ceb0ac3 SHIPS. All tasks SHIPS. Next: T6 local closing gate (fresh Haiku runner, A3).
- T6 closing gate (local, runner 685188a3) on 06dec70d, logs /tmp/g16-close/: build-dev 0, build-release 0,
  all-backends 0 (5 × 2980/2980), e2e-all 0 (171 ok / 4 skip / 0 FAIL), prove 0, prove-diff 0 (cli 112, common 26,
  style 26), flow 0 (29), coverage 2, reqs 0, pot 0, dco 0 (25 commits), pre-review 2 (TESTS only, documented).
  Coverage RC 2 = booleans.adb 20→22, boolean_forms.adb 0→10: identical to the KNOWN RED on main 8214bf34
  (parent-handoff.md:24, fixed by frozen lot 3b T0 195a3222); this lot changes neither file, their tests, nor
  tools/coverage_baseline.json (`git diff --stat 8214bf34..06dec70d` on them is empty) → pre-existing, not this lot's.
- Lot ready to merge (report sent to parent). Heartbeat 7dd0c440 deleted.
