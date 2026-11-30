# Lot 3 (Track B) — case follow-up + typed Booleans — orchestrator notes

Rule in force: Règle 7 (updated 2026-11-30) — QUESTIONs to the human are self-contained (project + lot purpose,
current behaviour with example, already decided, per option: API/behaviour/tests/reqs/other lots/schedule + cost +
reversibility, outcome without answer; no bare identifiers). Same for ESCALADE sections of sub-agent packets.
Rule in force (parent, 2026-11-30 16:49): NO heavy Track B job on dev (alr build tests, test binaries,
run-all-backends, prove*). Commit WIP → sync_to_remote.sh pc-amd@pc-amd-wsl <branch> → runner on pc-amd-wsl
(srv_0e8e6ZZD7Xzm). Every heavy command on pc-amd-wsl / paseo-agents is wrapped verbatim:
`flock /tmp/aclida-heavy.lock <command>` (put in every runner GATE).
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

## Human answers (2026-11-30, verbatim)
A1 (typed Booleans API): PROPOSITION accepted as you wrote it — Booleans.Create_Argument + Booleans.Create_Option mirroring the enumeration factories (ADR-0015 captured handles); accepted values = the env-var set (true/false always; 1/0, yes/no, on/off default-on and individually disableable; t/f, y/n via Add_Alias_For); case-insensitive with the shared simple lowercase; help/completion/diagnostics show the effective set; serialization Accepted_Values tested on a real positional and option; CONOPS leaf 3.1 covers it, new LLR; out of scope: optional-value option (`--x` alone) and the alias-storage redesign; include the two-declarations test for shared aliases (Codex risk).
A2 (D1): KEEP full Unicode uppercase derivation for env names (straße → STRASSE, as click), specified in llr_18.4 and tested; embedders wanting a portable POSIX name declare it explicitly.

## Refusal counters (per task)
(none yet)

## Next action
Wait a06d62e7 → Terra review 3-A. Then 3-B (A1): requirements (llr) → ads → tests → impl, sequential in this worktree.
