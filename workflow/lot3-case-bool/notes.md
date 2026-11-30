# Lot 3 (Track B) — case follow-up + typed Booleans — orchestrator notes

Rule in force: Règle 7 (updated 2026-11-30) — QUESTIONs to the human are self-contained (project + lot purpose,
current behaviour with example, already decided, per option: API/behaviour/tests/reqs/other lots/schedule + cost +
reversibility, outcome without answer; no bare identifiers). Same for ESCALADE sections of sub-agent packets.
Rule in force (parent, 2026-11-30 16:49): NO heavy Track B job on dev (alr build tests, test binaries,
run-all-backends, prove*). Commit WIP → sync_to_remote.sh pc-amd@pc-amd-wsl <branch> → runner on pc-amd-wsl
(srv_0e8e6ZZD7Xzm). Every heavy command on pc-amd-wsl / paseo-agents is wrapped verbatim:
`flock /tmp/aclida-heavy.lock <command>` (put in every runner GATE). Since 2026-11-30 ~17:40 the same lock
applies on dev (flock allowed in lean-ctx): every heavy command on dev = `flock /tmp/aclida-heavy.lock <command>`.
Host worktree (parent, 2026-11-30): push branch to pc-amd@pc-amd-wsl:~/git/aclida-next.git only (never the
force-checkout sync script); runner uses `git -C ~/workspaces/aclida-next worktree add ~/workspaces/aclida-lot3 <branch>`
(sibling level), seed `.proof-cache` from ~/workspaces/aclida-next if present. Track A uses ~/workspaces/aclida-k2. 16:52: killed 3-A coder's local run-all-backends (its EXIT trap restored both alire.toml, .bak gone).

- Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/lot3-case-bool (wks_68c708180551719f, host dev)
- Branch: lot3-case-followup-typed-bool, base main 15bbf899. VC cache seeded.
- Scope: plan row 3 (docs/plans/2026-11-22-road-to-1.0.0.md:74) + typed Booleans
  (workflow/track2-p7e/study.md:29, human 2026-11-22).
- Constraints: no edit of tools/proof_baseline/cli.txt, tools/coverage_baseline.json, STATUS.md, plan.
  No merge. Escalation to human only via QUESTION: to parent.

## Agents
- 47326a34 [explore] code & requirements state — DONE (report via get_agent_activity limit 1)
- 1e3986f1 [explore] frameworks survey — DONE (click only auto-derives; bool clap/click wide set, insensitive)
- cfb3e254 [advisor] Codex Astra 6.2 high, Q1 env policy / Q2 Lowered / Q3 typed Bool / Q4 scope — DONE: Q1 keep full upper; Q2 registry Lowered already aligned, Lowered_Image ASCII-only stays; Q3 Booleans.Create_Argument/Create_Option, reuse env literal set; Q4 cut optional-value overloads
- a06d62e7 [code] 3-A case follow-up (Haiku) — IN FLIGHT
## Resumption
- 2026-11-30 16:05 orchestrator 3aee991c archived by mistake; resumed by new orchestrator session.

## Decisions
- D1 (orch., 2026-11-30): env-name derivation keeps full Unicode upper (click-aligned, Codex agrees); spec in llr_18.4 + tests. Confirmed by A2.
- D2 (orch.): completion Lowered already Simple_To_Lower → closed; serialization Lowered_Image ASCII-only, unchanged.
- Typed-Boolean sub-lot is named "3-B" (human, 2026-11-30; plan lot 3b = KI-049/KI-050, unrelated). Case sub-lot = "3-A".

## Progress
- 3-A: commits 6a0a8d02, ad91ee57, 14639a6e. Review r1 Terra 1012e163: SHIPS (0 findings). DO NOT SHIP count 0.
- 3-A gate runner 9dfb89fb (pc-amd-wsl, ~/workspaces/aclida-lot3, wks_493bcbbdd6cfb771) @d789ee27: run 1 blocked —
  fresh alr solve in the new worktree pulled libgnutls (apt/sudo). Fix: copied every crate's alire/alire.lock from
  ~/workspaces/aclida-next (gotcha for any new host worktree). Run 2: standard build rc0, 2950 tests 0 fail, 4 new
  tests OK; uxstring/wide backends impossible on tower (uxstrings→simple_components→libgnutls system pkg, no sudo);
  trace-check fails on tower (engine/ada_tracer env: vss_text gpr not found). 1 warning line
  `shared.gpr:3:09: no sources of language "Ada"` (pre-existing? checking).
- 3-A backends+trace runner 86d2ae8d on paseo-agents (srv_o6Z0bY7MONr7, wks_564d3cfa4c8d0c0d, ~/workspaces/aclida-lot3
  detached d789ee27, locks copied; VPS has libgnutls28-dev). Partial: build rc0 (1 warning from sibling
  termicap/gpr/shared.gpr "no sources of language Ada" — not lot code); uxstring 2950/0/0, wide_wide_string
  2950/0/0, tree clean. trace-check RC0 (52 files, 0 err/warn), pre-review RC0 (all PASS). 3-A gate GREEN at
  d789ee27 (pre-rebase). Closing gate must re-run on final rebased HEAD.
- 3-B: dc30e7d3 llr_40_typed_booleans.1-.9 (5c580a85); dabce5d0 .ads factories (5f9a6cb0; full build pending —
  spec has no bodies yet, so any full build must be at d789ee27 until impl lands).
- 3-B open: alias visibility in help/completion/diag/serialization (llr_40 .5-.8 say YES, conflicts llr_21.22 and
  enum convention llr_11.7) → advisor Terra 74a18b83: split by surface (enum code does exactly that).
  D3 (orchestrator, 2026-11-30, corrected after code check enumerations.adb:815-829/:858/:997 and advisor's
  revised note): ONLY the rejection diagnostic includes registered aliases; help, completion, acceptedValues
  list true/false + enabled built-in pairs only; aliases serialize in x-aclida-type.values (llr_21.22). Not a new
  human decision: A1 read with the existing enumeration convention; reported to parent as FYI.
  llr agent 5c580a85 amended .5-.8 → a9674865.
- 3-B spec review r1 Terra 40bd23c6: DO NOT SHIP (B3-P1-001: .3 "no other spelling" vs Add_Alias_For any
  spelling). 3-B spec DO-NOT-SHIP count = 1. Fix 0715ad4d (CONFIRMED). r2 Terra a3d7049b delta: SHIPS.
- 3-B tests: 2030ffec → 8118abd9 (11 tests), 632ce6d8 (exit 2 pinned, positional completion, unique alias
  probes; t/f default-rejection no longer asserted — process-wide alias store; reviewer may raise).
- 3-B impl: agent 73c87458 (Haiku) BLOCKED, nothing committed: per-declaration toggles need per-entity spelling
  state, but Enum_Argument/Enum_Option are private (enumerations.ads:981,:1033), alias map per instantiation
  (enumerations.adb:194). Options A expose hook / B local types / C drop toggles; orchestrator added D generic child
  of Enumerations. Design advisor Astra high 9243df1a: recommends D (public generic child
  Enumerations.Boolean_Forms, derived Enum_Argument/Enum_Option with toggle record, overrides Add_Value_From_String,
  Get_Allowed_Values_*, Get_Completion_Values, Get_Accepted_Values, Get_Type_Info; parent-private refactors of
  init + alias lookup; widen serialization Emit_Type_Info guard ~:1502). Public API grows → QUESTION Q2 sent to
  parent (D / C drop toggles / split 3-B from lot 3). Waiting A3.

- Rebased on main 1246b703 (no conflict) after cd4108c0 committed the Boolean_Forms spec (now d5628e7b).
- Boolean_Forms spec review r1 Terra d19cb722: DO NOT SHIP (P1-01 pair mapping reversed in docs, P1-02 llr_40.9
  implemented_by missing Boolean_Forms, P1-03 CHANGELOG ahead of bodies — orch. suggests REFUTE per A4 one
  delivery). Task "Boolean_Forms spec" DNS count = 1. Fix 6fa32aae (P1-01, P1-02 CONFIRMED); P1-03 REFUTED →
  d19cb722 ACCEPTED. r2 Terra 86832628 delta: SHIPS.
- 3-B impl resumed: 73c87458 (Haiku) with A3 design (child body, 2 behaviour-neutral refactors, serialization
  guard, booleans.adb delegation). Task "3-B impl" DNS count = 0.
  Result: 180d3c5f refactor (enum suites green, prove-changed 0 new); feature uncommitted, 7/11 typed tests pass.
  Orchestrator decisions D4 (test-side issues): Q1 test registers `unregistered-probe` once; Q2 Boolean help uses
  the enumeration help form `Allowed: …` (true/false + enabled pairs, no aliases) — llr_40.6 to be reworded
  (llr_12_help.5 bracket example is stale vs code: separate defect, NOT fixed in lot 3); Q3 test extraction fix.
  Completion failure: test-side argv (needs `__complete -- --` for positional). Feature WIP commit 11899547.
  Test fixes + llr_40.6 rewording → test author 2030ffec → 0786a4e2 (standard 2961/2961); map f5e50c80.
  3-B impl review r1 Terra affaa340 (6fa32aae..f5e50c80): SHIPS, 0 findings.
- CLOSING gate: fresh runner 6fd31e0e on paseo-agents (srv_o6Z0bY7MONr7) @1cd8a213 (all backends, e2e all
  backends, prove + prove-diff with fixed prove.sh, trace-check, pre-review). Cross-host notify may be lost:
  check get_agent_status with serverId.
  20:40: builds dev+release done; run-all-backends ALL 2961/0/0 on each backend; e2e log 171 ok, 0 not ok, but
  stops at "rebuilding with the default backends" with no RC — runner was stuck in a self-matching pgrep loop.
  Steered (interrupt): get/re-run e2e with .rc file, then proof, prove-diff, trace-check, pre-review.
  Lesson for runner packets: wait on PID or .rc file, never `pgrep -f` a pattern in own command line.
  21:25 e2e --all-backends rerun RC 0 (171 ok, 0 not ok). 21:45 prove.sh queued on flock behind another
  track's e2e. Heartbeat c1c0a5c1 exhausted; new safety net heartbeat created.
  CLOSING gate #1 result @1cd8a213: builds 0 (sibling termicap notice only); all 5 backends 2961/0/0; e2e 171 ok
  RC0; prove.sh RC0 (cli 112, common 26, style 26, others 0) prove-diff NEW 0 all crates; trace-check 0;
  validate-reqs 0; pre-review RC2: MASKING (new SPARK_Mode Off boolean_forms.adb:11, .ads:92) + FORMAT
  (command-serialization.adb). Enum-test diff = 3-A commits only (23bd31f5, c0aee788), refactor 180d3c5f touches
  no test → behaviour-neutral evidence holds (orchestrator's step-7 grep was too broad).
  → impl agent 73c87458: 01e6faeb gnatformat serialization (main copy also not clean → whole-file churn),
  af72632f Boolean_Forms spec SPARK On (prove-unit 0 unproved). Remaining MASKING: boolean_forms.adb:11 body Off.
  Delta review r2 Terra 766ce402 (1cd8a213..af72632f): SHIPS, 0 findings. QUESTION Q3 (body Off) sent to parent.
  After A5: f3fc025f comment + docs/proof/boundaries.md B-BOOL-1. Review r3 Terra 6cb7674e: DO NOT SHIP (F1
  precondition claim overstated) → ea468bb1 CONFIRMED → r4 Terra 6dccd792: SHIPS. Task "A5 doc" DNS count = 1.
  Closing gate #2: fresh runner 49a84c84 (VPS) @da6078f9; ea468bb1 is docs-only after it → re-run pre-review,
  trace-check, validate-reqs on final HEAD.
  Gate #2 @da6078f9 GREEN: builds 0/0 (sibling notice only); 5 backends 2961/0/0; e2e 171 ok 0 not ok RC0;
  prove.sh RC0, prove-diff RC0 NEW 0 (cli 112=112, common 26=26, style 26=26, others 0); trace-check 0;
  validate-reqs 0; PRE_REVIEW_ALLOW=MASKING pre-review RC0; plain pre-review RC2 with exactly ONE MASKING
  location boolean_forms.adb:19 (= the A5 body Off; line moved 11→19 by the A5 comment in f3fc025f);
  baselines untouched; tree clean. Final-HEAD delta check (docs-only ea468bb1 + notes) by a fresh runner on dev. Next: Terra review of 1246b703..HEAD src (3-B impl),
  then closing gate (fresh runner, VPS) on final HEAD.
- Before closing gate: rebase on main 1246b703 (prove.sh obj-dir fix; tools-only delta), proofs with fixed tool.

## Human answers (2026-11-30, verbatim)
A1 (typed Booleans API): PROPOSITION accepted as you wrote it — Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases (Codex risk).
A3 (implementation of the per-declaration switches): option 1 — new public opt-in generic child `Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms`, instantiated by Booleans; derived types override value parsing, help, completion, accepted values and type info; two private refactorings in the enumerations body with NO behaviour change (prove it with the existing enumeration tests unchanged and green); widen the serialization guard for boolean Values; requirements and tests unchanged (A1 applied as is).
A4 (schedule): (a) deliver lot 3 as ONE delivery on the current branch (case + typed Booleans together).
Consequences to apply (human): the new generic is public API → document it in the .ads with contracts, add it to CHANGELOG [Unreleased]; its spec is reviewed by a fresh Terra round before bodies are trusted. Keep the 3-A gate results (backends green on the VPS) but the closing gate must re-run on the final HEAD. Escalation counts continue per task.
A5: option 1 — the body of Enumerations.Boolean_Forms (aclida-cli-types-constrained-enumerations-boolean_forms.adb:11) stays `SPARK_Mode => Off`, same boundary as the enumerations parent body (enumerations.adb:21) and Booleans (booleans.adb:10); it joins the Off set the T3 proof lots will handle with the enumerations body. Make the decision traceable in the code: a comment at the Off pragma citing this human decision (date + "A5, lot 3") and the T3 follow-up, consistent with how the neighbouring Off boundaries are justified (check docs/proof-boundaries.md or the project's Off register, if any, and add the entry there too).
Closing gate on the final HEAD: `PRE_REVIEW_ALLOW=MASKING gmake pre-review` is authorised for THIS single Off block only — the runner must paste the MASKING line and verify it lists exactly boolean_forms.adb:11 and nothing else (no baseline change). Then the full closing gate by a fresh runner, then report ready-to-merge.
A2 (D1): KEEP full Unicode uppercase derivation for env names (straße → STRASSE, as click), specified in llr_18.4 and tested; embedders wanting a portable POSIX name declare it explicitly.

## Refusal counters (per task)
(none yet)

## Next action
Wait a06d62e7 → Terra review 3-A. Then 3-B (A1): requirements (llr) → ads → tests → impl, sequential in this worktree.
