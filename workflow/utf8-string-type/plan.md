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
