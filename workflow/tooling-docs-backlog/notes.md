# tooling-docs-backlog — notes

## Decisions (do not reopen)
- 2026-12-04 parent: scope = 12 items only. Validation header: fix the header comment only, package stays public
  (human decision A; a `private package` variant stays possible later, out of this lot).
- 2026-12-04 parent: heavy gates on the tower (`gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl <branch> closing"`),
  ci-local-fast on the VPS before "ready to merge". Known red on main, out of scope: coverage booleans.adb 20→22 and
  boolean_forms.adb 0→10 (lot 3b frozen).
- 2026-12-04 orchestrator: split into TL1→TL2→TL3 (this worktree, sequential), ST and DOC in their own worktrees
  (disjoint files), OPS = list-then-decide on the VPS. Out of scope although in the parent backlog notes:
  docs/requirements-migration-map.md rewritten by every gate, prove_diff `comm` sort warning (unless fixed as a side
  effect of item 1), reproducible alire.lock lot.

## In flight
(none yet)
