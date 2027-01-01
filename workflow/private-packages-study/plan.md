# Private packages study — plan

Study only (documents, no delivered code change). Question (human, 2027-01-01): can the library units used only
internally be made `private package`, is it worth it, and WHEN (likely after lot 2b library split, before 1.0)?

Base: main 9e089926. Branch: docs/private-packages-study.

| # | Task | Agent | Status |
|---|------|-------|--------|
| 1 | Inventory (`inventory.md`) a2bf1480 + spike (`spike-report.md`) cf352d63 | Sonnet 5.5 | done |
| 2a | Independent study (`claude.md`) | Opus 5.5 (Architect, high) ffcb6618 | done |
| 2b | Independent study (`codex.md`) | codex/gpt-6.2-astra, high, writes /tmp/pp-study/codex.md 514a46c6 | done |
| 2c | Spike replay via `alr build` only (human rule: never gprbuild directly, no hook bypass): honest note in spike-report.md, helper scripts marked non-compliant, replay 3 key findings | Sonnet 5.5 | done (0ecdc033; R1 R2 replayed, R3 build-tree only, gprinstall cases not replayed) |
| 3a | Review of claude.md by Astra (`review-of-claude-by-astra.md`) | codex/gpt-6.2-astra, fresh 5a22569f | done: DO NOT SHIP (2 P1), folded into SYNTHESIS |
| 3b | Review of codex.md by Claude (`review-of-codex-by-claude.md`) | Opus 5.5, fresh 543f6588 | done: DO NOT SHIP (2 P1), folded into SYNTHESIS |
| 4 | `SYNTHESIS.md` | orchestrator | done |
| 5 | Final review of SYNTHESIS | codex/gpt-6.2-astra, fresh each round | r1 092ddead DO NOT SHIP (3 P1, applied in r2); r2 028c0a10 DO NOT SHIP (2 P1); escalated: r3 by fresh Opus 5.5 Architect 3ffb6aee; r3 review 86c478eb DO NOT SHIP (3 P1); r4 by fresh Opus 5.5 Architect d89468ea; r4 review 15eacd81 SHIPS (0 P0/P1; 3 P2 carried to the PP-2 plan). The r4 brief stated a severity calibration: P1 = would mislead the human decision; sub-lot acceptance refinements = P2/P3 |

Rules: ≤ 2 live agents; one writer in the worktree at a time; reviewers and Codex authors read-only, the
orchestrator commits their text. Refusal counter (task 5): 3, closed by SHIPS at r4.

## Human decisions (2027-01-01)

A-PP-1 = Q1 A, A-PP-2 = Q2 A, A-PP-3 = Q5 A (details: SYNTHESIS.md § 10). Q3, Q4, Q6 open. Merge approved
(FF + push by the parent after K3).

## PP-0 (policy ADR, docs only)

| Step | Status |
|--|--|
| 1. decisions recorded | done |
| 2. ADR-0047 (Proposed) + rule in `.opencode/ada-style-guide.md` | drafted by Sonnet 5.5 3559a635, r3 by Opus 5.5 cfd6e80d |
| 3. review by a fresh Astra | r1 d8255189 DO NOT SHIP (3 P1) → fixed by the drafter; r2 bc706a23 DO NOT SHIP (1 P1) → escalated to a fresh Opus 5.5 (cfd6e80d); r3 c619a743 SHIPS (2 P2 wording left) |
| 4. exact text to the parent for the human (a new ADR is a human decision): separate commit 426b9aef | done: A-PP-4 accepted as written (2027-01-01), status Proposed unchanged, r3 P2 wording not applied |
