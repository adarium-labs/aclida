# utf8-string-type — notes (orchestrator handoff)

## Session 1 (2026-12-01, orchestrator Opus 5.5)
- Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-string-type (Paseo workspace wks_b1098f4cb780bfcc),
  branch docs/utf8-string-type off main 8214bf34. Phase 1 only (docs). No builds/proofs: gnat16-toolchain owns
  heavy jobs.
- Task 1 author: Paseo agent ec6b7388 (Opus 5.5, thinking high, profile architecte equivalent). Deliverables:
  docs/adr/0045-utf8-string-type.md, docs/plans/studies/2026-12-01-utf8-string-type-study.md,
  workflow/utf8-string-type/{requirements-changes,migration-plan,forum-draft}.md.
- Next: on report → verify commits (git log 8214bf34..HEAD, status) → fresh Reviewer (Terra) round 1 →
  Astra second opinion on the open human questions → report to parent with QUESTION section.
- Refusals: task 1 = 0.
- Task 1 done: commits 7edd26df f2c3dedd 641e75f3 d520b3e8 (verified: clean tree, diff-check RC 0). Open
  questions Q1–Q4, Q-R1, Q-M1, Q-M2, Q-F1.
- In flight: Terra r1 reviewer 3892da65 (diff 8214bf34..d520b3e8); Astra advisor 6fa635c6 on open questions.
- 2026-12-01 r1 DO NOT SHIP (refusal 1; UTF8-R1/R2 P2) → fix 8bd2b963 be1b832d c47f28e8 (verified) → r2 reviewer 813e1501.
- Parent rule: escalation never steps down. Writer is Opus 5.5 → on a 2nd DO NOT SHIP, a FRESH Opus agent
  (profile architecte, thinking high) as last try, then the human. Final report QUESTION section must include
  the forum-timing question (Q-F1) if still open.
- r2 813e1501 SHIPS on c47f28e8; P3 UTF8-R3 (Q-R2 label) fixed by orchestrator. Next: report to parent.
- Phase 1 reported to parent (HEAD after this commit). Waiting: human answers Q1–Q5, Q-R1, Q-M2, Q-F1 + gnat16-toolchain merge before phase 2. Agents ec6b7388/3892da65/813e1501/6fa635c6 idle.
- 2026-12-01 answers update: A1–A9 recorded (0e0b6be9..fde75b28), r1 DO NOT SHIP (F-001/F-002 fixed a5e1a445), r2 SHIPS; A-W1 (Windows CI, orchestrator + Astra 69cd20e5) recorded; ADR-0045 accepted; no open human question; next: gnat16-toolchain merge, then phase 2 (U-R, U0).

## Session 2 (2026-12-01, orchestrator Opus 5.5) — phase 2: U-R then U0
- U-R: worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-ur (wks_7793b7e956f9b2e2), branch docs/utf8-ur-requirements off ed260ed0. Coder 9a8844d3 (Sonnet 5.5: docs-lot exception of skill rule 4). Refusals 0.
- U0: worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u0 (wks_6fb321d4516944ff), branch feat/utf8-u0-prototype off ed260ed0. T1 architect 082fe996 (Opus 5.5 high, plan names Opus for U0): UTF_8 core + vendored SPARKlib bridge + client-literal measurement + design note splitting T2–T5. U0 rebases on main after U-R merges (needs LLR ids for --@covers).
- Rules held: signoff/signoffs.yaml human-only (AGENTS.md:187-190) → reported as human step; CONOPS A6 wording applied in its own commit. Heavy jobs under flock /tmp/aclida-heavy.lock. Known red on main: coverage ratchet booleans.adb 20→22, boolean_forms.adb 0→10 (lot 3b T0 195a3222) — not ours.

## U-R applied (2026-12-01, coder)
- CONOPS: leaves 3.5, 5.2, 7.2 at A6 wording (c66266f9). HLR (7b721a1c): `hlr_8`, `hlr_9`, `hlr_10`, `hlr_11`, `hlr_12` rows of § 3.1; three new HLRs in the backlog containers `hlr_2_cli_parsing_backlog.1`, `hlr_6_cli_env_config_backlog.1`, `hlr_13_nfr_backlog.5`. Waiver for leaf 3.5 in `trace_waivers.yaml` (A-UR1). LLR: § 4.1–4.4 in the traced files; § 4.5 in the new backlog containers `llr_8_parse_backlog.1–5`, `llr_17_env_backlog.1`, `llr_39_nfr_backlog.11–13`. Road plan § Release criterion and `STATUS.md` header rewritten (§ 6).
- Deviations: (1) new HLR/LLR live in `_backlog` containers (README § Backlog), ids start at 1 there, not "next free index of the traced file"; when U3 lands the code they move to the traced file under new ids and the waiver goes. (2) New statements use `synthesized (...)` with the D-text wording instead of `amended`. (3) Verification evidence of the new LLRs is a YAML comment (schema allows `justification` only for `review`). (4) `llr_12_help.26`/`.28`/`.29` in the list are `.28`/`.29` at base (`.26` has no change); `llr_27_style_hyperlink.4` holds the UTF-8 byte clause, `.3` none; `llr_6_execution_context_narrow.2–5` left unchanged (removed-API history). (5) `llr_10.5` (CP row) lost its "on every back end" phrase, meaning unchanged. (6) `llr_23_markdown_docs.46` retired; its `status` became `retired`.

### U-R close (2026-12-02, orchestrator)
- Gate on 3a47287c (local; tower dry run would copy shared-clone alire.lock pinning gnat 15.2.1 into the slug):
  build-dev 0, build-release 0, all-backends 0, e2e-all 0 (driver died silently 22:31 at the vss backend, cause
  unconfirmed — journalctl blocked by the lean-ctx allowlist; rerun from a Paseo terminal), prove 0 + prove-diff 0
  NEW = 0 in every crate (after trashing ../termicap lib/gnatprove + obj/gnatprove written by SPARK 15.0 at
  2026-12-01 12:10), flow 0, coverage 2 (only the known pre-existing ratchet, lot 3b T0 195a3222), reqs 0, pot 0,
  dco 0, pre-review 0 (after reverting the regenerated migration map). Style coverage 2 failures did not reproduce.
- Human steps left: confirm the CONOPS commit c66266f9 (extending conops.md is human-only, A6 wording verbatim) and
  run `gmake signoff` for leaf 3.5 / the new trace waiver (7038e470).
- Tooling backlog: (1) every gate run rewrites docs/requirements-migration-map.md; (2) flow leaves prove-flow.txt;
  (3) remote_gate.sh copies the shared clone's stale GNAT-15 alire.lock files into a new slug; (4) the ambient
  gnatprove 15.0 on PATH poisons shared sibling gnatprove artefacts (termicap fixed; vss_text
  .objs/release/static/gnatprove still SPARK 15, ~350 skipped spark_report lines); (5) prove_diff prints
  `comm: input is not in sorted order`; (6) Haiku runners' background jobs die silently — run long drivers in a
  Paseo terminal with .rc files.
## Session 2 handoff (2026-12-02, orchestrator Opus 5.5) — U0 in flight
U-R: READY TO MERGE, reported to parent (branch docs/utf8-ur-requirements, gated 3a47287c, HEAD 3feea5fd notes-only;
full state in that branch's notes.md/plan.md). Human steps there: confirm CONOPS commit c66266f9, `gmake signoff`
for leaf 3.5 + waiver 7038e470. U0 must rebase on main after U-R merges (LLR ids for --@covers, mapping in
u0-design.md § 1.2).

U0 worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u0 (wks_6fb321d4516944ff), branch feat/utf8-u0-prototype, base ed260ed0.
- T1 (architect 082fe996, Opus high): UTF_8 core + storage + vendored SPARKlib bridge + literal measurement.
  SHIPS r2 (85d18710) at 3382ae95; refusals 1 (r1 0a6ab702 F1 P2 doc overclaim, fixed). Measurements:
  u0-measurements.md (forum post 2 input).
- T2 (coder 777e3639, Haiku): Set_Long_Description/Get_Value on UTF_8_String, Stored_String storage.
  Commits 3382ae95..949a515c (8). STOPPED, uncommitted: libs/cli/tests/src/* (23 files). Refusals 0 (not reviewed yet).
  Decisions recorded in questions.md: A-T2-1 dedicated Stored_Vectors (shared String_Type_Vectors untouched until U5);
  A-T2-2 defaults = Pre Is_Well_Formed (caller proves); A-T2-3 diagnose in-worktree; A-T2-4 GNAT 16.1.0 -gnata
  expansion defect (visible Off primitive of a type with an invariant/Post part) → nested Diagnostic_Reports Off
  package + renaming (reproducer /tmp/u0-repro, to be copied into workflow/utf8-string-type/gnat16-spark-mode-repro/;
  GCC bug report = human/outward, not filed); A-T2-5 seams never reject: replace maximal ill-formed subparts by
  U+FFFD via a proved To_Well_Formed (ADR-0045 D3); A-T2-6 PRE_REVIEW_ALLOW="MASKING" authorised for exactly the 4
  relocated Report/Report_Error locations, with diff evidence bodies identical.
- T2b (architect 082fe996): DONE d9e821f1/0c5dfaf7 — Aclida.UTF_8.Substitution.To_Well_Formed (Pre S'Length <= MAX_INPUT_LENGTH = Natural'Last/3; seams without a length Pre check it once and fail with a length-limit message, never an encoding rejection — u0-design § 1.0); proved 0, common 126/126, prove-diff common NEW 0. Not reviewed yet (review it with T2).
- T2 resume after T2b: seams aclida-cli-arguments.adb:330, types-constrained-strings.adb:1425/:1504/:2632 call
  To_Well_Formed; its 3 new tests assert the U+FFFD text; wide-backend read-side decode (stored_string_vectors.adb:14,19,
  command.ads:825 Get_Long_Description; uxstring 1 fail, wide_wide_string 16 fail); ls_like example config/ missing
  (check pre-existing); MASKING waiver + evidence; full GATE; then fresh Terra review.
- Then T3 (Get_Raw_Value + raw octets in arena), T4 (argv ingress in Run, anystrings decoder kept, D-T4), T5 (probe
  into a proved crate, e2e, --@covers), U0 closing gate (full line; prove-diff NEW = 0; local fallback unless the tower
  shared clone locks are fixed), report with RC table + measured literal results.
- Env gotchas: lean-ctx blocks journalctl and /tmp writes for some agents; Haiku background jobs die silently → run
  long drivers in a Paseo terminal with per-step .rc; ambient gnatprove 15.0 on PATH poisons shared sibling gnatprove
  dirs (vss_text still SPARK 15); heavy lock /tmp/aclida-heavy.lock for every build/prove/test.

## Session 3 (2026-12-02, orchestrator Opus 5.5, agent 79d3db82) — U0 T2..T5
- T2 (coder 777e3639) + T2b: SHIPS r1 (Terra e8009fb5) at 5b761725; refusals 0. Caveat found later: T2's
  prove-diff NEW=0 was unreliable — tools/prove_diff.sh reads only the LAST proof capture, so a multi-unit gate with a
  single final prove-diff checks one unit. T2 had left 6 unproved in stored_string_vectors (closed by T3) and an
  unprovable `pragma Assert (Is_Ok…)` in command.adb:160 (closed by T4). Rule since: prove-diff right after EACH
  prove-unit; closing gate runs full `gmake prove` before prove-diff. Tool defect → ticket for the human (not U0).
- T3: Haiku coder c04f8cc1 hit 20 unproved (wrapper element types in formal containers) → Q-T3-1/A-T3-1 → Opus
  architect 891e2fa1: parallel formal vector of plain String (empty = no raw copy), commits 55e26a77..aa6bb091;
  SHIPS r1 (Terra 5c2c1248); refusals 0.
- T4: Sonnet coder ae656d0a; Q-T4-1/A-T4-1 (visible ingress hook Add_Value_From_Ingress, no Get_Raw_Value on plain
  Argument — both for the human at merge). b23e05a1, 6fa4cf54; r1 DO NOT SHIP (Terra 92d853fc: F1 P1 hook Pre too
  weak, F2 P3 tests) → fix 7be42b8e (Pre'Class relation To_Well_Formed(Raw) = To_Well_Formed(To_UTF_8(Value)));
  refusals 1. r2 delta review: Terra f7c8beb6 on 829a5933..26a77afc (in flight).
- T5: Haiku coder 14424831: probe → libs/common/src/aclida-utf_8-literal_probe (public child), raw_argv_demo example +
  bbt e2e (real argv, exact hex), commits b0160180..829a5933; r1 DO NOT SHIP (Terra 540f7fc3: F1 P2 doc path) → fixed
  26a77afc; refusals 1. Closure decisions pending: keep/drop public probe; Style_Checks(Off) one-line 200-octet case;
  -gnatWb per-file switch in common+style gpr.
- Next: r2 verdict → U-R merge on main (not merged as of 06:00) → rebase U0, --@covers mapping (u0-design § 1.2) →
  closing gate (full line incl. full `gmake prove` then prove-diff common+cli, check-coverage) → report to parent
  fc402795.
- 2026-12-02 ~07:10: r2 delta review (Terra f7c8beb6) SHIPS — T4-F1/F2, T5-F1 closed. All U0 tasks SHIPS.
  Status sent to parent fc402795 (not ready to merge). WAITING: U-R merge on main → rebase → --@covers mapping →
  closing gate (runner, full line, full prove before prove-diff, check-coverage) → final report. No agent in flight,
  no heartbeat.

2026-12-02: the 22:31 e2e death was NOT an OOM (kernel log checked by the human: no oom/killed process); most likely the Haiku runner's background job dying with its task; gates now run in Paseo terminals.
- 2026-12-02 (session 3, cont.): U-R merged; U0 rebased (eba47eb1, then aa2cad9b = gnatprove pin =16.1.0 lot).
  Q-U0-1/A-U0-1: UTF-8 LLRs stay in backlog; 42 U0 tags `none: backlog <id>`.
  Closing gate r1 on da715892 (runner 7ee679c4) RED: prove aborted (mixed gnatprove 16.2.0 in libs/cli vs 16.1.0
  — local Alire index moved; fixed by the pin lot + `alr -n update` all crates + stale obj/**/gnatprove and
  .proof-cache/FSF_16.2.0 deleted); e2e env_mapping printed the UTF-8 token on wide backends (U0 regression,
  fixed 267ce419 — example decoded UTF-8 before Latin-1 presentation); style coverage 2 fails (environment, gone
  after 16.1.0); pot drift (5e7b01cd); tree dirtied by gate (map/prove-flow.txt, settled by main's idempotent map).
  prove_diff.sh also exits 0 when the crate proof aborted (2nd defect, human item). Fix coder 2af94290.
  The 22:31 e2e death was NOT an OOM (kernel log checked by the human: no oom/killed process); most likely the
  Haiku runner's background job dying with its task; gates now run in Paseo terminals.
  NEXT: closing gate r2 (fresh runner) on the head after this commit + fresh Terra review of 267ce419..ec0d4de9;
  then ready-to-merge report to parent fc402795.

## Session 4 (2026-12-02, orchestrator Opus 5.5, agent f4b5507f) — U0 closing
- Parent is fc402795 (79d3db82 archived); reports via send_agent_prompt to fc402795.
- Parent constraint: env_mapping e2e assertion changes must be STRICTER; report BEFORE→AFTER assertions; the
  sensitive-value-not-printed intent stays asserted on every backend.
- Gate-fix F1/F2: coder 2af94290 (Sonnet) → c0910bf8 (UTF-8 getters printed directly in env_mapping,
  advanced_parsing, ls_like; env_mapping.md line 182 `does not contain éééééééé` → `contains value = éééééééé`,
  + scenario MYAPP_OUTPUT_DIR=/tmp/漢字). fix2-* rc all 0 (build, test, e2e ×5 backends, pre-review). Gate-fix
  refusals = 1. Delta review r2: Terra 455423f4 on 03f12a6e..c0910bf8 (in flight). Heartbeat 6c6f492a.
- NEXT: verdict → fresh Haiku runner, full closing line (close3-*) on final head → ready-to-merge to fc402795.
- 2026-12-02 (session 4, cont.): gate-fix r2 Terra 455423f4 SHIPS (0 findings). Close r3 (4aa53d0d) red on coverage:
  (1) style background-mode tests fail when COLORFGBG is set (Paseo terminal exports 15;0) or a TTY is attached
  (termicap Detect_Theme: OSC query then COLORFGBG fallback) — pre-existing, style/termicap identical to main; gates
  now run with setsid + `env -u COLORFGBG` (drivers /home/heziode/u0-close-logs/close{5,6,7}-driver.sh);
  (2) U0 ratchet drop 87.34 → 86.82 %. Coverage task: tests 437cdffd (Haiku e0384174); Q-U0-cov/A-U0-cov (human: A,
  narrow exclusion of the 4 vendored SPARKlib files) → df2f72b1; Extended_Index deleted 9c9a1c76 (dead code);
  bridge elaboration test 83c89e84 (Haiku fcbb4ee0). Review Terra 7b087f7d DO NOT SHIP (P1 inexact stderr assertion)
  → 0225f5c8 (Haiku c214ab98) → Terra 56b32e68 SHIPS. Coverage-task refusals = 1.
- Final gate close6 (runner 5b70e640) on 0225f5c8: all rc 0 except coverage-check 2 (only the known booleans 20→22,
  boolean_forms 0→10) and pre-review FORMAT. Format-only commits c23641f0 + 9c19f9ed (token-identical: whitespace-
  stripped content equal for all 5 files, checked by the orchestrator); close7/close8 on them: build 0, test 0, dco 0,
  pre-review 0 (BACKENDS NEEDS-EVIDENCE answered by close6 all-backends 5/5 green).
- READY TO MERGE reported to parent fc402795. No agent in flight.

## Session 4 (2026-12-03, orchestrator Opus 5.5) — U1 drop the backend matrix
- Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u1 (wks_7b25370c69285c56), branch build/utf8-u1-drop-matrix
  off main d82c6dc7; .proof-cache seeded from the main checkout. Run state: plan.md § Phase 3.
- U1-T1 coder 15687d8f (Haiku 5.5) in flight. Refusals 0.
- Human decisions from the U0 merge: (a) Add_Value_From_Ingress stays public (recorded); (b) Get_Raw_Value on plain
  Argument + ADR-0045 § 4 amendment + requirement change with meta.decision → owned by U3 (raw getters row);
  (c) Literal_Probe removed (4a6ec2bb).
- Next: on coder report → verify git log/status/.rc → fresh Terra review → closing gate by a fresh runner (local
  full line incl. libs/style dev+release, prove-diff per crate with summary reached) → ci-local-fast on the VPS via
  tools/remote_gate.sh heziode@paseo-agents build/utf8-u1-drop-matrix ci-local-fast (branch push to the gate host
  is done by the script) → report to parent fc402795.
- 2026-12-03 U1 READY TO MERGE at ddf3e0f6 (gate) — see plan.md § Phase 3. Refusals 1 (r1). A-U1-1: reflow tests +
  paragraph_demo keep their wide anystrings pin until U4. Renames: e2e-all → e2e, test-std → test-cli; closing =
  build-dev build-release test-cli e2e prove prove-diff flow coverage reqs pot dco pre-review.
- Left for later: vss_text in tools/ci/siblings.txt, Makefile doctor list, engine/ada_tracer (U7 / tracer);
  docs/requirements/02-functional/cli/exit-codes.sdoc:389 legacy bin/standard path; how-to run-ci-locally.md keeps a
  historical backend-gates log; STATUS.md 1.0.0 wording flagged by the coder (U-R § 6 owner, check).
- Root CLAUDE.md (local, untracked) stale lines → replacement text handed to the parent in the U1 report (10 items:
  string model, test command/binary path, validation tiers, build dirs, backend portability, Warnings Off wording,
  sibling uxstring/wide clause, test-binary list, test count 3,004).
- Env: lean-ctx blocks tools/remote_gate.sh and setsid under ctx_shell → run them from a Paseo terminal; ctx_shell
  redirects only to /tmp.

## Session 5 (2026-12-03, orchestrator Opus 5.5) — U2 libs/common without anystrings
- Parent fc402795 (report via send_agent_prompt). Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u2
  (wks_5a8020df2d0ef320), branch feat/utf8-u2-common-unicode, rebased on main c03bda04. Run state: plan.md § Phase 4.
- Done: T1 copy validator/case/generator + UCD 18.0.0 (9c81c2bc); T2 proofs (2450acdf); T3/T3b/T3c common API off
  anystrings + length contracts (ca7fb15b); review r1 DNS → A-U2-5 ingress fix; r2 DNS (docs) → escalation Sonnet
  e83d638e; r3 DNS (Make_Error bound) → total seam (human Q3 = A); r4 3df41953 SHIPS on aaf9e84c.
- Human answers recorded (14fd1aa3): A-U2-Q1 (length preconditions), A-U2-Q2 (explicit Run on native bytes),
  A-U2-Q3 (total Make_Error, fixed text), A-U2-baseline (common.txt float wording swap OK, only swap + removals,
  exact diff in the ready-to-merge report). PENDING human (asked via parent): same swap for style.txt (2 float twins).
- T6 (Sonnet 306449e9) A-U2-Q2 done 16324911..104e7f27: Aclida.CLI.Native_Vectors, shared Run_Ingress, Internal.Run_With_Limit,
  raw-byte tests restored; gate green except check_readme_example.sh (claimed pre-existing, unverified).
- Gate r1 (runner cbe81e50) on 70ec4725 ABORTED (superseded). Partial findings to fix (T7):
  (A) style prove-diff 5 NEW: 3 real Framed checks in aclida-conversion.adb under style switches + 2 float twins;
  (B) coverage regressions: root_command 207→211, fixed_point/floats/integers/modular +9, string_vectors 0→4
      (+ known booleans 20→22, boolean_forms 0→10); logs /home/heziode/utf8u2-gate/;
  (C) apply common.txt swap; (D) README check pre-existing?
- T7 Haiku 5081ea00 gave up on A without commits → split: T7a Framed under style (Sonnet), T7b B+C+D (Haiku).
- Refusal count for the review task: 3 (Sonnet level has 1 refusal; next DNS on the same task → fresh Opus 5.5).
- Remaining: T7a, T7b, delta Terra review on 14fd1aa3..HEAD (T6+T7), closing gate r2 (driver /home/heziode/utf8u2-gate/driver.sh:
  flow output to $OUT not the worktree; build order dev → tests → release), ci-local-fast VPS, ready-to-merge report
  (RC table, hash, verdicts, common.txt diff, style.txt question, A-U2-4/5 + rulings list, coverage residuals).
- Gotchas: ctx_shell cannot redirect outside /tmp or the project; agents' shells cut at ~110 s (split commands);
  libs/style re-proves common sources → always prove-diff style after common changes.
- 2026-12-03 (session 5, cont.) HANDOFF STATE at the commit after c24b7553:
  - T7a Sonnet adc971ec: Framed proves under style (46c5db90, Pre Suffix'First = 1).
  - T7b Haiku ec86db82 (46c5db90..c24b7553): common.txt 4719f975 + style.txt 5cb50a84 baselines (20 removals +
    2 float wording swaps each; prove-diff 0 NEW both); typed seams + string_vectors coverage back to baseline;
    README check failure pre-exists on main c03bda04 (hello_cli_handles.adb vs README To_Latin_1) → report only.
  - OPEN (next task T8, one coder):
    (a) API: T7b added 12 PUBLIC overloads `Add_Value_From_String (Arg, Value, Limit, Outcome)` (fixed_point,
        floats, integers, modular) only for testability → NOT approved; move the Limit-taking variant to a private,
        test-reachable place (pattern Root_Command.Internal / private child), public API unchanged vs 46c5db90.
    (b) coverage of the new copied units: utf_8 case_mapping.adb 0→20, simple_case.adb 0→36, simple_case.ads 0→7,
        validation.adb 0→2 (new files, no ratchet baseline) → add exact tests; anything unreachable → list for human.
        Known reds stay: booleans 20→22, boolean_forms 0→10. root_command 206 (no regression).
    (c) pre-review MASKING flags the 2 approved baselines (exit 1) → expected; state in the ready-to-merge report.
  - Then: delta Terra review of 14fd1aa3..HEAD (T6 native argv Run, T7a, T7b, T8); refusals so far 3 (Sonnet level 1).
    Then closing gate r2 with a NEW driver (/home/heziode/utf8u2-gate/driver.sh: flow output to $OUT; build order
    dev → tests → release; prove-diff via `gmake prove-diff CRATE=` because tools/prove_diff.sh is not in the
    lean-ctx allowlist of agents), then ci-local-fast VPS, then the ready-to-merge report to parent fc402795.
  - Ready-to-merge report must include: RC table, hash, verdicts r1-r4 + delta, common.txt and style.txt diffs
    verbatim, decisions A-U2-1/4/5 + orchestrator rulings + human answers, coverage residuals, README pre-existing
    failure, the prove_diff normalisation backlog note, check_readme_example status, ADR-0013/0045 snippet edits by T6.
- 2026-12-04 (session 6, orchestrator Opus 5.5) STATE:
  - T8 Haiku 8649e7e4 401db054..9d27c4ba: typed Limit overloads private + FRAMEWORK-INTERNAL generic children (public API = 46c5db90
    + `with Aclida.Conversion;`); UTF-8 units covered; prove-diff cli/common/style 0 NEW. b43f1b38 run state.
  - T8b Haiku 52476251: A-U2-6 (parent: delete dead guard validation.adb:121-124) 901066d4 + 82ba3451; prove-unit 0 unproved;
    check-coverage only booleans 20→22, boolean_forms 0→10.
  - Review r5 Terra 87932582 DNS F1 (P2, docs say raw value = octets received; shortcut/split/non-ASCII prefix fall back to text).
    Fix fresh Opus b21d3e97 ba2d7913 (6 files, comments/docs only). r6 Terra 69f5a379 DNS: same F1, non-ASCII prefix case
    (root_command.adb:143-146) still not qualified. Refusals 5 → ladder exhausted → human question via parent.
  - Gate r2 driver ready: /home/heziode/utf8u2-gate2/driver.sh (not run yet). Next after human answer: fix → fresh Terra r7 → gate r2
    → ci-local-fast VPS → ready-to-merge report.
- 2026-12-04 A-U2-7 (human): docs-only raw-rule fix; option C (non-ASCII prefix keeps octets) deferred to U3.
- 2026-12-04 session 6: A-U2-8 fix 8121d89a (coder 60c2aa1a overstepped — started its own review, archived); Terra r8 2c552595
  DNS on 1 line (Get_Raw_Value opening) → A-U2-9 (human): 1-line fix by orchestrator, no further review; gate r2 next.
- 2026-12-04 session 6: gate r2 (local, c65e4d42) → only prove-diff-style 1 NEW (validation.adb Code_Point * 64 at step limit under
  style switches) → T11 1319ced5 (J-only loop invariant). Human/parent: heavy steps on the tower pc-amd@pc-amd-wsl (closing preset);
  tower has docker but no act → ci-local-fast on the VPS after the stale c65e4d42 run there ends. Runner 5b247fb7 archived (used a
  background shell). Coder 60c2aa1a archived (started its own review).
- 2026-12-04 session 6, host ops (human answers via parent, not lot decisions): Q1 YES — VPS heziode@paseo-agents: remove stale act
  staging dirs in /tmp (/tmp/act-src etc., aclida only; du/ls first, report quota/df before/after), rerun ci-local-fast on ff3a0457
  (runner b25d0d7f). Q2 YES — tower pc-amd@pc-amd-wsl: `alr exec -- gnatprove --clean` for stale sibling gnatprove objects (termicap,
  anystring) + aclida crates; install vss_text sibling clone at 7dd4c48 (dev/VPS layout) for build-tracer (runner 7a226b9b); host
  repair for future gates, U2 ready-to-merge does not wait on it. Tooling backlog: closing preset `flow` writes prove-flow.txt into the
  host worktree (pre-review TREE fail); `timeout … tools/remote_gate.sh` blocked by the lean-ctx allowlist (use gmake remote-gate).
  Gate r3: tower closing on ff3a0457 (build/test/e2e/flow/pot/dco 0; coverage expected reds; prove/reqs/pre-review env reds) + local
  complement /home/heziode/utf8u2-gate3 (runner ca8d18d9).
  Results: local complement (/home/heziode/utf8u2-gate3, ff3a0457): prove 0 (summary all 7 crates), prove-diff ×7 0 NEW, reqs 0,
  tree-clean 0, pre-review 2 (approved MASKING only). VPS: /tmp/act-src (61M) removed; ci-local-fast still RC 2 — /tmp is a tmpfs
  with usrquota and /tmp/act-cache (13G, act cache, not authorised) holds the quota → question to human.
- 2026-12-04 tower repair (runner 7a226b9b, Q2): gnatprove --clean termicap RC 0 (gnatprove 16.1.0 by absolute path; not on the
  sibling alr PATH), aclida crates ×7 RC 0; anystring RC 1 ("lib_uxstrings.gpr not found": anystring alr env points at uxstrings build
  71c4b379…, built one is 16e22a68…; needs `alr build` in anystring — not authorised). vss_text already cloned at 7dd4c48 (dirty
  config/vss_text_config.gpr, left). build-tracer still RC 2: tower engine/ada_tracer/alire/alire.lock has vss_text "missed"/"conflict"
  (=26.2.0 & ^26) after an alr index ff (stable-1.4.0 a2610551..a690a2df); dev lock has it solved =26.2.0. Fix pending OK: delete that
  untracked lock and re-solve (drift guarded by check-tracer-solution). Prove smoke common on tower RC 0, no "Corrupted ali".
- 2026-12-04 human (host op, via parent): A — delete /tmp/act-cache (13G, regenerable act cache) on heziode@paseo-agents after
  checking no process uses it (fuser/lsof, else ps act/docker), df before/after, then rerun ci-local-fast on the final head (runner).
- 2026-12-04 human (host ops, via parent): tower YES to both optional repairs — (1) `alr build` in ~/workspaces/anystring then re-run
  its gnatprove --clean; (2) trash the untracked engine/ada_tracer/alire/alire.lock in the tower shared clone ~/workspaces/aclida-next,
  `alr -n update`, verify vss_text =26.2.0 like dev, build-tracer + check-tracer-solution (runner 7a226b9b). Does not block U2.
  Result (7a226b9b): anystring alr build 0, gnatprove --clean 0 (lib/standard/gnatprove gone; lib/vss/gnatprove left — old backend
  matrix, scenario-specific; open). Shared clone: lock trashed, alr -n update 0 (vss_text solved =26.2.0 like dev), build-tracer 0,
  check-tracer-solution 0, tree clean. Open: gate worktree ~/workspaces/aclida-feat-utf8-u2-common-unicode keeps its stale tracer
  lock (vss_text missed/conflict) → its build-tracer still fails until the same delete + re-solve (not authorised).
- 2026-12-04 human (host ops, via parent): tower leftovers YES — (a) gate worktree ~/workspaces/aclida-feat-utf8-u2-common-unicode:
  trash its stale untracked tracer lock, alr -n update, verify vss_text =26.2.0, build-tracer + check-tracer-solution; (b) delete
  ~/workspaces/anystring/lib/vss/gnatprove and other clear leftovers of the removed backend matrix under anystring/lib (listed first).
  Result (7a226b9b): (a) gate worktree lock trashed, alr -n update 0, vss_text solved =26.2.0, build-tracer 0, check-tracer-solution 0;
  worktree has an untracked prove-flow.txt left by the closing preset's flow step (known tooling defect; next closing run on this
  slug fails pre-review TREE until it is removed). (b) anystring: only lib/vss/gnatprove (1.4M) existed among non-standard backends →
  deleted; lib/{uxstring,vss,wide_string,wide_wide_string} build outputs (non-gnatprove) remain.
- 2026-12-04 VPS (runner b25d0d7f): /tmp/act-cache (13G) deleted after fuser/lsof check (trash then emptied; /tmp 14G → 619M used);
  ci-local-fast on d3733a57 RC 0 (PASS workflow-push 2078 s; .meta head d3733a57…), verified by the orchestrator on the host.
  Leftover on the VPS: ~/workspaces/aclida-remote-gate-d3733a5746a8 + ~/remote-gate/remote-gate-d3733a5746a8 (gate state).
- U2 READY TO MERGE (report sent to parent fc402795): code head ff3a0457, final head = this commit (workflow notes only after d3733a57).
