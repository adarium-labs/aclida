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
