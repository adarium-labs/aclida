# utf8-string-type — phase 1: study + ADR + requirement changes + migration plan + forum draft (docs only)
Base: 8214bf34  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-string-type  Branche: docs/utf8-string-type
Brief: workflow/utf8-string-type/brief.md (human decisions D1–D4, not reopened)
Constraint: no build/prove on this machine (lot gnat16-toolchain owns heavy jobs). Read-only analysis only.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| 1 | Study + ADR-0045 + requirement-change list + migration plan + forum draft | author ec6b7388 (Opus) | accepted (ADR-0045 accepted 2026-12-01) | 1 | d520b3e8 → c47f28e8 |
| 2 | Fresh review of task 1 | Terra r1 3892da65 DO NOT SHIP; r2 813e1501 SHIPS (P3 UTF8-R3 fixed) | done | – | c47f28e8 |
| 3 | Second opinion on open human questions | Astra 6fa635c6 | done | – | second-opinion-astra.md |
| 4 | Report to parent (human gate: ADR + migration plan) | orchestrator | done | – | ae7363aa |
| 5 | Answers update (A1–A9 recorded, A-W1, ADR-0045 accepted) | author ec6b7388 (Opus); Terra r1 DO NOT SHIP (F-001 P1, F-002 P3), r2 SHIPS | done | 1 | 0e0b6be9 → a5e1a445; acceptance commit |

## Phase 2 — sub-lot U-R (requirements), session 2026-12-01 (orchestrator Opus 5.5)
Base: ed260ed0  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-ur  Branche: docs/utf8-ur-requirements
Spec: requirements-changes.md § 1–§ 4 (+ § 6 road-plan wording); answers A1–A9, A-W1 not reopened.
Human-only kept: `gmake signoff` / `signoffs.yaml` (AGENTS.md:187-190). CONOPS § 2 text = A6 verbatim, applied in its own commit, flagged to the human.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| UR-1 | Apply requirements-changes § 2–§ 4, § 6 | coder 9a8844d3 Sonnet 5.5 (docs-lot exception, skill rule 4) | oracle-passed | 1 | f3d715df → 3a47287c (Q-UR1/A-UR1 waiver leaf 3.5) |
| UR-2 | Fresh Terra review | r1 77279ddd DO NOT SHIP (F1 P1, F2 P3); r2 b4eaaf47 SHIPS | done | – | 3a47287c |
| UR-3 | Closing gate (full line, local fallback: tower slug would copy GNAT-15 locks) | runners 00bc2161 + 5500981d, driver in Paseo terminal | done, ready to merge | – | 3a47287c: all RC 0 except coverage 2 (known ratchet booleans 20→22, boolean_forms 0→10 only); /home/heziode/utf8ur-gate/*.rc, diag-*.rc |

## Phase 3 — sub-lot U1 (drop the anystrings backend matrix), session 2026-12-03 (orchestrator Opus 5.5)
Base: d82c6dc7  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u1 (wks_7b25370c69285c56)  Branche: build/utf8-u1-drop-matrix
Spec: migration-plan.md § 2 row U1 (+ § 2 gate paragraph: closing preset at U1, without all-backends afterwards);
requirements-changes.md § 5. No Ada source change. `anystrings` stays a dependency (standard only) until U7.
Gate: full closing line (build dev+release incl. `libs/style`, tests standard, e2e, prove all crates + prove-diff
EVERY crate with summary reached, flow, coverage, reqs, pot, dco, pre-review), then `ci-local-fast` on the VPS.

Human decisions of the U0 merge (2026-12-02), ownership:
- (a) `Add_Value_From_Ingress` stays public — recorded; no U1 work (the primitive is touched again by U3/U5b).
- (b) `Get_Raw_Value` on plain `Argument` — owned by **U3** (its row: "`Get_Raw_Value*` mirrors for every value
  getter"), together with the ADR-0045 § 4 amendment and the requirement change (meta.decision). U1 has no Ada
  source and no requirement change, so it does not fit U1.
- (c) Literal_Probe removed — done (4a6ec2bb).
- A-U1-1: reflow tests + paragraph_demo keep their wide anystrings pin until U4 (owner of the reflow fix), which removes them.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| U1-T1 | Inventory + matrix removal (tools, Makefile, .gpr, CI, docs § 5) | coder 15687d8f (Haiku 5.5) | done | 1 | b5afa3dc..ddf3e0f6 (A-U1-1 reflow pins kept until U4) |
| U1-T2 | Fresh Terra review | r1 9e37e49d DO NOT SHIP (F1 P1 closing lost test-cli, F2 P1 bin/standard paths, F3 P3 EOF); r2 64fd7352 SHIPS | done | – | ddf3e0f6 |
| U1-T3 | Closing gate local + ci-local-fast VPS | runner 08ef5c35 (Haiku 5.5) | done, ready to merge | – | ddf3e0f6: all RC 0 except coverage 2 (known ratchet booleans 20→22, boolean_forms 0→10 only) and pre-review 2 (untracked prove-flow.txt left by flow; rerun by orchestrator after trash: 0); cold prove 1558 s; prove-diff NEW 0 in all 7 crates, summaries reached; VPS ci-local-fast 0 (2011 s); /home/heziode/utf8u1-gate/*.rc |

## Phase 4 — sub-lot U2 (libs/common without anystrings, Unicode helpers at UCD 18.0.0), session 2026-12-03 (orchestrator Opus 5.5)
Base: 0e35e82c  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u2 (wks_5a8020df2d0ef320)  Branche: feat/utf8-u2-common-unicode
Spec: migration-plan.md § 2 row U2 + § 2.1 (UNICODE_VERSION + umwi consistency check); questions.md A2.
Reuse U0's `Aclida.UTF_8.Substitution.To_Well_Formed` (no duplicate decoder). UM1 (umwi hygiene) is out of scope.
Gate (parent instruction, stricter than the plan's lot gate): full closing line incl. `libs/style` dev+release,
prove + prove-diff EVERY crate with summary reached, coverage, lockfiles gnatprove 16.1.0; then ci-local-fast on the VPS.
Split: T1 copy validator + case mapping + generator, regenerate from UCD 18.0.0, version check, tests (no proof
campaign); T2 decoder/table proof; T3 common API off anystrings (String_Vectors, Conversion, String_Error.Message)
+ callers' conversions; T4 Terra review; T5 closing gate.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| U2-T1 | Copy helpers + generator, regen UCD 18.0.0, version check, regression tests | coder 9c81c2bc (Haiku 5.5) | done | 0 | 03ce4dae..0a0635b9; decoder not copied (same policy as U0 To_Well_Formed); Q-U2-1 → A-U2-1 |
| U2-T2 | Validator SPARK On + proofs (validation, case_mapping 5 unproved) + offset LLR clause | coder 2450acdf (Haiku 5.5) | done | 0 | 557eb084..051ba72b; 0 unproved on the 4 units; llr_39_nfr_backlog.14 |
| U2-T3 | common API off anystrings + callers; T3b/T3c length contracts (Q-U2-2 option A hypothesis, A-U2-4) | coder ca7fb15b (Haiku 5.5) | done except Q-U2-3 (human) and 1 float status twin (human baseline OK) | 0 | ..92307ff0; cli NEW 0, common NEW 1 (twin); Conversion.MAX_INPUT_LENGTH = Natural'Last - 63 | bc2687de..ddba4982; test 0, e2e 0, reqs 0, pre-review 0; advisor Astra 21f70f8f |
| U2-T4 | Terra review | r1 f3c335b7 DNS (U2-R1-001 ingress bound, A-U2-5); r2 007a58eb DNS (2 doc claims) → escalation Sonnet e83d638e; r3 5b718dd2 DNS (U2-R3-001 Make_Error bound; Q3 to human, option A hypothesis); r4 3df41953 SHIPS | done | 3 | rebased on main c03bda04 |
| U2-T5 | Closing gate local + ci-local-fast VPS | runner cbe81e50 (Haiku 5.5) r1 | aborted (superseded by A-U2-Q2) | – | partial findings → T7 |
| U2-T6 | A-U2-Q2 explicit-argv Run on native bytes | coder 306449e9 (Sonnet 5.5) | done | 0 | 16324911..104e7f27 |
| U2-T7a | Framed proof under style switches | coder adc971ec (Sonnet 5.5) | done | 0 | 46c5db90 |
| U2-T7b | baselines swap + coverage regressions + README check | coder ec86db82 (Haiku 5.5) | done (12 public overloads not approved → T8) | 0 | 46c5db90..c24b7553 |
| U2-T8 | private Limit seam (public API = 46c5db90) + UTF-8 units coverage | coder 8649e7e4 (Haiku 5.5), session 6 | done | 0 | 401db054..9d27c4ba; check-coverage residual booleans 22, boolean_forms 10, validation.adb 2 (dead guard :121-124, human) |
| U2-T9 | delta Terra review | r5 87932582 DNS (F1 P2 raw-value docs overclaim) → fix Opus b21d3e97 ba2d7913; r6 69f5a379 DNS (F1 still: non-ASCII prefix case) | blocked (ladder exhausted → human via parent) | 5 | T8b A-U2-6 901066d4+82ba3451 |
| U2-T10 | closing gate r2 (driver utf8u2-gate2) + ci-local-fast VPS | runner 5b247fb7 (Haiku 5.5) | r2 local on c65e4d42: all 0 except prove-diff-style 1 NEW (→ T11), coverage + pre-review expected reds; runner archived (background shell) | – | /home/heziode/utf8u2-gate2/*.rc |
| U2-T11 | validation.adb Code_Point bound under style (proof aid) | coder 7fa3ec86 (Haiku 5.5) | done | 0 | 1319ced5; prove-diff common/style 0 NEW |
| U2-T12 | review r9 of 1319ced5 + closing gate r3 (tower closing + local complement) + ci-local-fast VPS | reviewer 37c7a87a SHIPS; runners e4976566, ca8d18d9, b25d0d7f | gate r3 green on ff3a0457 except expected reds; ci-local-fast blocked (VPS /tmp quota) | – | tower ~/remote-gate, /home/heziode/utf8u2-gate3 |

Deferred to U3 (A-U2-7): a non-ASCII argv prefix keeps the received octets (today: text-derived raw).
