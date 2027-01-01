# Private packages study — plan

Study only (documents, no delivered code change). Question (human, 2027-01-01): can the library units used only
internally be made `private package`, is it worth it, and WHEN (likely after lot 2b library split, before 1.0)?

Base: main 9e089926. Branch: docs/private-packages-study.

| # | Task | Agent | Status |
|---|------|-------|--------|
| 1 | Inventory (`inventory.md`) | Sonnet 5.5, read-only | in-progress |
| 2a | Independent study (`claude.md`) | Opus 5.5 (Architect, high) | todo |
| 2b | Independent study (`codex.md`) | codex/gpt-6.2-astra, high, read-only | todo |
| 3a | Review of claude.md by Astra (`review-of-claude-by-astra.md`) | codex/gpt-6.2-astra, fresh | todo |
| 3b | Review of codex.md by Claude (`review-of-codex-by-claude.md`) | Opus 5.5, fresh | todo |
| 4 | `SYNTHESIS.md` | orchestrator | todo |
| 5 | Final review of SYNTHESIS | codex/gpt-6.2-astra, fresh | todo |

Rules: ≤ 2 live agents; one writer in the worktree at a time; reviewers and Codex authors read-only, the
orchestrator commits their text. Refusal counter (task 5): 0.
