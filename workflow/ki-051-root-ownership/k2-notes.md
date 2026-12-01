# KI-051 K2 — orchestrator notes (Track A)

Base: 15bbf899 (main)  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/ki-051-k2
Branch: feat/ki-051-k2-identities-arena  Paseo workspace: wks_c0836558fe30c8fc (dev, srv_tKppX7rQUaTw)

## Decisions
- 2026-11-30 developer = Opus 5.5 (medium) per PLAN.md Summary row K2 (planned model Opus); escalation after
  2 DO NOT SHIP → human (already top of the ladder).
- 2026-11-30 coder gate on dev = pre-review, both profiles build, prove-unit both units (std + wws + vss counts),
  std tests, bk uxstring+wide_wide_string, reqs, pot, dco. Closing gate (fresh Haiku runner, tower pc-amd-wsl
  srv_0e8e6ZZD7Xzm, after sync_to_remote.sh): full row K2 (std, flow, diff, cov, bk, e2e-all, reqs, pot, dco).
- Allowed existing files: libs/cli/alire.toml, test suite registration, tests .gpr, CHANGELOG, lessons file.
  Anything else under libs/ → stop and ask (Track B overlap).

## Tasks
| # | Task | Agent | Status | Refusals | Proof |
|---|------|-------|--------|----------|-------|
| 1 | K2 dev | 4f8e5521-11f5-4027-a759-0028423d68e0 (dev host) | in-progress | 0 | |

## Next action
Wait for dev report → verify git log/status in worktree → fresh Terra reviewer (profile Reviewer).

## Log
- 2026-11-30 16:05 orchestrator resumed (prev 7d893a0f archived); dev 4f8e5521 still running (uncommitted identities .ads/.adb + alire Max_Arguments); report-request queued to re-route notifications.
- 2026-11-30 notes moved from root checkout to this worktree (root must stay clean).
- 2026-11-30 Rule 7 update: every human QUESTION self-contained (project+lot in one sentence, current behaviour
  with example, already decided, per option: API/behaviour/tests/reqs/other lots/schedule + cost + reversibility,
  outcome without answer; no bare identifiers). Same in sub-agent packets (ESCALADE section).
- 2026-11-30 16:50 parent: 5 commits cc245316..7688fdc2; dev host shared with Track B proof → steered coder:
  finish current gprbuild, no more heavy steps on dev, report steps not run. Remaining heavy gates → fresh runner
  on pc-amd-wsl after sync. Commit this notes file with the lot.
- 2026-11-30 rule: on pc-amd-wsl / paseo-agents every heavy command wrapped `flock /tmp/aclida-heavy.lock <command>`
  — put verbatim in every runner packet GATE.
- 2026-11-30 ~17:00 dev 4f8e5521 finished: 5 commits cc245316..7688fdc2 (identities, arena, tests, changelog,
  lessons); std: both units 0 unproved (4 / 221 checks), wws identities 0, tests 2962/2962, both profiles 0 msg;
  pre-review RC 2 only TREE (this notes file) → committed e4e8a648. Not run: wws arena, vss both, bk, reqs/pot/dco,
  negative scratch cases (/tmp/k2-scratch, copied to tower /tmp/k2-scratch).
- Host rule: never sync_to_remote.sh (force-checks-out shared ~/workspaces/aclida-next; also hardcodes heziode@ —
  fails for pc-amd). Instead: git push ssh://pc-amd@pc-amd-wsl/~/git/aclida-next.git, then host worktree
  ~/workspaces/aclida-k2 (Paseo wks_bda38e6db4e6890e on srv_0e8e6ZZD7Xzm). Host had no .proof-cache to seed.
  Sibling pins verified identical on tower.
- r1 reviewer: Codex Terra 08707694-29b9-4996-914a-52fc2102c8d6 (dev, read-only, no builds), diff 15bbf899..7688fdc2.
- runner: Haiku dfb2a18d-88b9-414f-bb28-04fdc4d063fb (tower) @e4e8a648: pending coder steps + negatives + full
  closing line. Cross-host notify may be lost → check get_agent_status serverId srv_0e8e6ZZD7Xzm after ~40 min.
  Heartbeat 2704d0cf (*/45, max 4) as safety net — delete when nothing in flight.
- r1 verdict DO NOT SHIP (refusals 1/2): K2-P1-001 Test_Seam child setter bypasses issuer non-reuse;
  K2-P1-002 arena negative tests assert no message (tests.adb:371,420-422,459,487). Sent to coder 4f8e5521.
- Tower gotcha: new host worktree → alr re-resolves, wants libgnutls28-dev (sudo) → copy each crate's alire.lock
  from ~/workspaces/aclida-next. Runner dfb2a18d hit it; steered with that fix.
- Runner r1 report: lock copy with cp -p failed (common re-solved → libgnutls). Hypothesis: lock mtime older than
  checked-out manifest → re-solve; retry: copy without -p + settings.toml + touch locks. Host main stale (09242373)
  → pre-review MASKING (87bca86f baseline ratchet) + dco 9 commits are artefacts: use base 15bbf899. dco RC 0,
  validate-reqs 0 violations. Nothing else run yet.
- Parent: host main refs now c905c633 on tower + VPS (base 15bbf899 ancestor). Human asked to apt install
  libgnutls28-dev on tower. If lock workaround still re-resolves → closing gate on paseo-agents srv_o6Z0bY7MONr7
  (push to its bare repo, worktree ~/workspaces/aclida-k2, flock).
- r1 fixes by 4f8e5521: F1 CONFIRMED aa1cf204 (Generic_Identities, state in generic body, seam deleted),
  F2 CONFIRMED 5a338afb (per-clause messages), da65e282 changelog+lessons. HEAD da65e282; std: 0 unproved both,
  2963/2963, both profiles 0 msg. flock blocked by lean-ctx allowlist on dev (coder checked no gnatprove/gprbuild).
- TOOL ISSUE (outside K2, report to parent): tools/prove.sh reads results from the first obj/*/gnatprove that
  `find` returns → with an obj/wide_wide_string present, a standard run reported "not re-analysed" (false red;
  potential false green if the other backend dir is stale and clean). Coder recorded a lesson.
- r2 reviewer (delta e4e8a648..da65e282): Codex Terra 7b725fa1-7de4-4b4a-9263-611df055dfae (dev).
- r2 verdict DO NOT SHIP (refusals 2/2 → human next): P1-001 CLOSED; P1-002 OPEN (Next_Capacity ads:117 bare
  Pre, no message/test); NEW K2-P1-003 same identity → two arenas → cross-arena reference passes Owns (Open only
  checks Id /= NO_IDENTITY; identity convertible from other generic instance). Triage asked to coder 4f8e5521
  (CONFIRMED/REFUTED + fix options, no code); advisor Codex Astra high fe042271-d347-4cb3-8d43-f848f941cced.
  Then QUESTION to human (self-contained).
- Coder triage: P1-002 CONFIRMED (~5 lines: CAPACITY_MESSAGE + test). P1-003 CONFIRMED, in scope (ADR-0044 §2.2,
  §4.3, §1.2; spike k2-arenas.ads:135-138 same public Open, only K2.Roots called it). Options: A Open issues the
  identity itself (Global In_Out Issuer_State, ~20 lines, no ADR amendment) [recommended]; B Open root-only
  (conflicts ADR §3.3/§6.2, rejected); C limited token (~60 lines, heavier); D precondition (unprovable, rejected).
- flock now allowed on dev: heavy commands on dev too → `flock /tmp/aclida-heavy.lock <command>` (put in next
  coder packet; coder idle, not pinged separately).
- Advisor Astra fe042271: agrees, in scope (ADR-0044:118, PLAN:109, arena.ads:222/291/566); also notes reopen
  of same arena with same Id revives old refs; recommends Open issuing internally (option A).
- 2026-11-30 QUESTION sent to parent/human: A (Open issues identity, recommended) / B token / C root-only or
  obligation; + 3rd attempt by same Opus coder. Waiting. Also flagged prove.sh obj/*/gnatprove issue.
- Tower runner dfb2a18d @e4e8a648 (done): lock recopy w/o -p + touch fixed common build. wws/vss: arena 5 unproved
  (std 0), identities 0; flow ok vs baseline; full `prove.sh cli -- -k` 112 = baseline, prove-diff NEW 0; std
  2962/2962; reqs 0 viol; pot up to date; dco 6 ok; pre-review BASE=15bbf899 PASS (except BACKENDS evidence).
  Negatives: every case fails at its intended line, leaks flagged, positive control proved. Blocked: cov (gnatcov
  build: identities.ads:83 Part_Of in private part — likely gone after generic refactor), bk (tests crate re-solves
  libgnutls), e2e (bbt missing), trace-check (ada_tracer: vss_text project not found). prove-unit warm re-prove
  rejected "not re-analysed" + `find | head -1` picks obj/vss (prove.sh defect, fix lot in progress).
  → closing gate goes to paseo-agents (human rule). Coder steered to list/fix the 5 wws/vss arena unproved and
  check Part_Of state.
- paseo-agents prepared: branch pushed (da65e282), worktree ~/workspaces/aclida-k2 (re-fetch at closing HEAD);
  libgnutls28-dev installed, pins match, no .proof-cache, no bbt (runner may `alr install bbt=0.3.0` user-level).
  Paseo workspace for it: create local workspace on srv_o6Z0bY7MONr7 path /home/heziode/workspaces/aclida-k2.
- Heartbeat 2704d0cf deleted (nothing cross-host in flight); recreate for the closing runner.
- main 1246b703 = prove.sh obj-dir fix (pushed to both hosts). Coder told: after fixes, rebase on 1246b703 (stash
  notes), drop obj workaround, rerun gate 1–4 + wws arena prove-unit. Round 3 diff base = rebased e4e8a648/da65e282
  equivalent → use the rebased commit of da65e282 as delta base.
- Coder attempt 3: P1-003 FIXED 9e519f85, P1-002 FIXED 6e2bad4a; rebased on 1246b703 (11 commits, HEAD 6e2bad4a,
  ancestry verified). Gate (fixed prove.sh, flock): both profiles 0 msg; identities 0/4, arena 0/223 std;
  tests 2964/2964; pre-review only TREE (notes). wws arena still 5 unproved: opaque anystrings String_Type."="
  (Move_Slot post adb:52, Append_Text post ads:540, Text_Vectors param checks ×3; same class in common) →
  upstream anystrings fix or local transparent equality — DECISION for human in final report.
- r3 reviewer (delta 8743cc94..6e2bad4a): Codex Terra, see below. LAST attempt: DO NOT SHIP → QUESTION to human.
- r3 = Terra 22ed4e6e: DO NOT SHIP. P1-001/002/003 CLOSED. NEW K2-P1-004: generic_identities.ads:40-41 formal
  `Last_Identity : Long_Long_Integer` documented "at least 1"; :54 `Root_Identity (Last_Identity)` → negative
  actual = Constraint_Error at elaboration, 0 = issuer that never issues (verified by orchestrator). Origin: r1 fix.
  Refusals on task: 3 → STOPPED; QUESTION sent to human (A: 4th narrow attempt same coder [rec], B fresh Opus,
  C accept as P3). Also listed wws/vss 5-unproved decision.
- Closing gate started anyway on paseo-agents @6e2bad4a (evidence; rerun on final HEAD): runner Haiku
  d0d2129a-0a1d-402b-baf9-74b1bd48daca, workspace wks_a0ed1e4a3cbe3757 (srv_o6Z0bY7MONr7). Heartbeat 7b407768.
- Per A-K2-3: attempt 4 by FRESH Opus coder 4fff7244-49aa-48d3-9376-d1a15587e26e (dev, worktree) on P1-004 only.
  Old coder 4f8e5521 retired (idle, not to be prompted). Next: fresh Terra r4 on that delta only.
- Attempt 4: K2-P1-004 FIXED 58e5d77a (pragma Compile_Time_Error on Last_Identity < 1 + MAX_IDENTITY subtype range
  1..'Last; constrained formal object illegal, formal subtype would need Aclida.CLI edit). Scratch: 0/-1/run-time
  actual rejected by compiler; 0/-1 by gnatprove front end. Gate std: 0 msg both profiles, identities 0/4,
  generic 0, arena 0/223, tests 2964/2964, pre-review only TREE(notes)/BACKENDS. Verified git log/status.
- r4 reviewer: Codex Terra 1b45e362 (delta 6e2bad4a..58e5d77a): **SHIPS**, K2-P1-004 CLOSED (reviewer compiled
  /tmp fixtures: 0, -1, Argument_Count rejected by GNAT 15.2.1), no findings.
- Next: when smoke runner d0d2129a (VPS, @6e2bad4a) finishes → fresh closing runner on VPS at the HEAD that
  includes this notes commit (58e5d77a + docs(workflow) notes).
- Smoke run d0d2129a @6e2bad4a cancelled on parent request (chain killed, orphan flock waiter killed, agent told to
  stop; logs moved to VPS /tmp/k2-gate-smoke-6e2bad4a). Proven by smoke: std RC0; flow ok vs baseline; dco 11 ok;
  reqs trace 0 err; bbt installed (~/.alire/bin); full prove `-- -k` + prove-diff common/style/cli RC0, cli 112 =
  baseline NEW 0 (fixed prove.sh); wws common/style + arena(5)/generic/identities RC0; vss arena 5. Not reached:
  vss generic/identities, cov, bk, e2e-all, trace-check, pot, pre-review → exercised by the final run.
- FINAL closing gate: fresh Haiku runner b9b927f7-e8ce-486c-ad05-d8787a0840cc on VPS @3e5fbcd3, logs
  /tmp/k2-final; heartbeat 7f5263b0. Partial: std 0, flow 0 (check 0), prove + prove-diff common/style/cli NEW 0,
  wws/vss RC 0; cov RC 2: gnatcov instrumentation adds Discard_S_BODY0 in generic_identities.adb whose
  Refined_State (Issuer_State => Last) → "unused hidden states" compile error. bk/e2e still running.
  → gate failure (not a review refusal) sent to coder 4fff7244 (investigate gnatcov+abstract state; exemption =
  human QUESTION). Full gate must rerun on the fixed HEAD.
- Coder 4fff7244 QUESTION (no commit, HEAD 3e5fbcd3): gnatcov 26.2 witnesses every body declaration → unlisted
  hidden state; --spark-compat no help. Options: A Makefile --instrument-block (all crates) + init Last in body
  elaboration [rec; measured: builds, 1 MC/DC violation arena.ads:590 Refers `Ref.Index <= View.Count` fixable by
  test]; B drop Abstract_State (ADR-0044 §2.1 amendment, Open loses Global); C exclude body (breaks Xcov rule).
  → second opinion: Codex Astra advisor (id next entry) before QUESTION to human.
- Advisor Astra 7b95f7b8: documented gnatcov limitation; option D = build instrumented sources with
  `-cargs:Ada -gnatec=<gnatcov>/share/examples/gnatcoverage/support/instrument-spark.adc` (Makefile:511), proof on
  original sources; reproduced on real generic: builds, 3/3 stmts covered. A loses stmt precision on exceptions,
  repo-wide (no per-unit block switch). Doc: gnatcov_ug src_traces "Inhibiting SPARK related pragmas".
- Final runner b9b927f7 so far: std 0, flow 0, prove+diff NEW 0, wws/vss 0, cov 2, bk 0, e2e waiting lock.
- QUESTION sent to human: D (rec) / A / B / C + arena.ads:590 MC/DC test; then r5 Terra + full gate rerun.
- Answers A-K2-5/6 (below) → coder 4fff7244 packet: Makefile D (own commit, path from gnatcov install, doc cite)
  + MC/DC test (own commit); gate std + full cov all crates vs coverage_baseline.json + pre-review.
- Parent: runner b9b927f7 stopped (lock released for Track B). Smoke evidence @3e5fbcd3 (/tmp/k2-final on VPS):
  std 0, flow 0, prove + prove-diff NEW 0, wws/vss 0, cov 2, bk 0, e2e-all 0, reqs 0; pot/dco/pre-review not run.
  Real final gate only after r5 SHIPS. Heartbeat 7f5263b0 deleted.
- Coder 4fff7244 done: a702c38e build(coverage) GNATCOV_SPARK_ADC from gnatcov install, loud fail if missing;
  29975844 test(cli) MC/DC arena.ads:590. Dev gate: tests 2965/2965; coverage all 6 crates RC 0, check-coverage
  87.64% ≥ baseline 87.34%, none grown, K2 files 0 violations, issuer body 3/3 stmts; pre-review only TREE/BACKENDS.
  Baselines unchanged vs 1246b703 (verified). 6 non-K2 files below baseline = main's K1a/K1b progress (coder
  measured main 1246b703: identical counts) → coverage_baseline.json refresh = human decision (Track A owns it).
- r5 reviewer: Codex Terra 251cf5ef (delta 3e5fbcd3..29975844): **SHIPS**, no findings.
- Real final closing gate on paseo-agents at the HEAD that commits these notes (fresh runner, logs /tmp/k2-final2).
- FINAL GATE GREEN: Haiku runner 3091e2bc-24e0-4865-a05a-35e2ba29869c, paseo-agents, HEAD 5b32c237, all under flock:
  std 2965/2965; flow ok vs baseline; prove `-- -k` common 26 / style 26 / cli 112 = baselines, prove-diff NEW 0,
  no K2 unit in captures; wws+vss: generic_identities 0, identities 0, arena 5 (anystrings '=' lot, A-K2-4),
  common/style 29 each (pre-existing: K2 changes nothing in libs/common, libs/style); cov RC 0 87.64 % ≥ 87.34 %,
  none grown, K2 files 0 violations, issuer body 3/3, coverage_baseline.json md5 unchanged; bk 5 backends × 2965
  pass; e2e-all 0 FAIL (34–35 ok, ≤1 skip per backend); reqs 0/0 + trace-check 0; pot up to date; dco 16 signed;
  pre-review BASE=1246b703 RC 0 (BACKENDS NEEDS-EVIDENCE informational, covered by bk row). Anomaly: check_prove_flow
  `comm: file 2 is not in sorted order` (tool issue, result ok). No K2 process left; worktree clean.
  Heartbeat b229ed48 deleted. Lot ready for merge decision (orchestrator does not merge).
- Lot 3 merged on main bf05aac6. Rebased K2 onto it (orchestrator): one conflict CHANGELOG [Unreleased] Added →
  both entries kept (diff vs bf05aac6 = +6 lines only); new HEAD ef352ec7, 17 commits, dco 17 signed. Pushed to VPS.
  Reduced combined gate (build both profiles, bk all 5, prove -k + prove-diff, cov, pre-review BASE=bf05aac6) by
  fresh Haiku runner b8de0cd6-f236-4a7d-8483-8a4976ef4784 on VPS, logs /tmp/k2-combined; heartbeat 0b81bbea.
- Combined gate @ef352ec7: build dev/release 0, bk 5 backends 0, prove -k 0 + prove-diff NEW 0 all crates,
  pre-review BASE=bf05aac6 RC 0, dco 17 signed; coverage RC 2: lot 3 files grew — booleans.adb 20→22,
  boolean_forms.adb 0→10 (new file, no baseline entry). Boolean_Forms instruments/builds fine. instrument-spark.adc
  ignores only SPARK aspects (SPARK_Mode, states, Global, Depends, Part_Of, Initializes), not Annotate → exemptions
  intact. Attribution run on main bf05aac6 (unmodified Makefile) launched on VPS to see if pre-existing.
- Attribution runner aeb489ff: main bf05aac6 fails identically (same 2 "grew" lines, 32 violation lines file:line
  identical, empty diff; overall main 87.53 % vs K2 87.59 %) → lot-3 regression, pre-existing on main, not K2.
  QUESTION sent to human: A merge K2 with pre-existing red recorded [rec] / B hold until lot-3 follow-up / C fix
  in K2 (out of scope). Heartbeats deleted; no agent in flight.
- K2 MERGED: main = ef352ec7 (ff) per A-K2-9. Host worktrees ~/workspaces/aclida-k2 removed on pc-amd-wsl and
  paseo-agents; all heartbeats deleted; lot closed.

## Human answers (2026-11-30, verbatim)
A-K2-1: option A — `Open (Arena)` issues the identity itself and drops the `Id` parameter (one identity per arena life, no injected identities; ADR-0044 unchanged; no requirement change).
A-K2-2: same Opus coder (4f8e5521) makes the third attempt on the two narrow points (option A + Next_Capacity message and negative test), reproved on standard, under `flock /tmp/aclida-heavy.lock` for heavy commands on dev; then a fresh Terra round 3 on the delta, then the full closing gate on a host (pc-amd-wsl, or paseo-agents if the tower still re-resolves Alire deps).
This attempt is the LAST before returning to the human per the escalation rule: if round 3 is DO NOT SHIP, stop and send me a self-contained QUESTION.
A-K2-3: option B — a FRESH Opus coder (not 4f8e5521) makes the 4th attempt on K2-P1-004 only: constrain the `Last_Identity` formal so a bad value cannot compile or pass proof (formal subtype 1 .. 2**63-1 or a static compile-time check — coder chooses, justify), align the comment, std reprove under flock, then a fresh Terra round 4 on that delta only. Packet must be self-contained (branch, HEAD 6e2bad4a, the finding verbatim, previous rounds' closed findings as "do not reopen", entry points generic_identities.ads:40-54). If round 4 is DO NOT SHIP: stop and send me a self-contained QUESTION.
A-K2-4: the 5 wide_wide_string/vss unproved arena checks (anystrings' opaque String_Type "=") go to a SEPARATE anystrings lot that I (parent) launch; K2 does not wait for it — record them in the final report as "tracked by the anystrings '=' lot".
Keep the closing gate on paseo-agents running on 6e2bad4a as a tool/host smoke test; rerun on the final HEAD.
A-K2-5: option D — compile the INSTRUMENTED copy with gnatcov's shipped `instrument-spark.adc` (`-cargs:Ada -gnatec=<path from the gnatcov install>`, path resolved from the installed gnatcov, not hard-coded to one machine; must work on dev, pc-amd-wsl and paseo-agents where gnatcov lives in ~/.alire/bin), Makefile change authorised, in its OWN commit on the K2 branch; cite the AdaCore doc section in the commit body. Proof keeps running on the real sources.
A-K2-6: yes — the same coder 4fff7244 adds the MC/DC test for argument_arena.ads:590 (`Refers`, clause `Ref.Index <= View.Count` false with matching identity: View snapshot before an Insert) in a K2 test file, separate commit; then a fresh Terra round 5 on the delta (Makefile + test only), then the full closing gate rerun on the new HEAD.
Extra checks for the gate: the coverage run must show the issuer body statements covered and no change in coverage figures of other crates vs main's coverage baseline (tools/coverage_baseline.json — Track A owns it; any change to it = human decision). Tell Track B (via me if needed) nothing: I will inform it that the coverage target changes when this merges.
A-K2-7: do NOT touch tools/coverage_baseline.json in K2. One grouped ratchet lot after K2, lot 3 and the anystring pin bump are merged will refresh the coverage baseline and the proof baselines together (separate commits, gate + review, like the 127→112 ratchet). Put the measured figures (87.64 % vs 87.34 %, the six files with fewer violations, measured identical on main 1246b703) in your final report as input for that lot.
A-K2-8 (2026-12-01): rebase + reduced combined gate + merge.
A-K2-9 (2026-12-01): option A — merge now with the pre-existing lot-3 coverage row recorded; lot 3b fixes it as its first task.
Side note answered: the prove.sh obj-dir defect is being fixed in a separate lot (branch fix/prove-sh-backend-obj-dir); when merged, rebase and re-run proofs with the fixed tool. Until then, before any prove run make sure only the proven backend's obj dir exists or verify the result dir timestamp.
