# gnat16-toolchain — notes (orchestrator)

## Decisions
- 2026-12-01 orchestrator: private sandbox /home/heziode/workspaces/gnat16/ (aclida worktree + sibling git
  worktrees at CI pins; termicap on branch build/gnat16-sparklib from 2883ec6). Reason: path pins `../../../<sib>`
  would otherwise build GNAT 16 objects inside the shared sibling checkouts used by the frozen lots (GNAT 15).
- 2026-12-01 orchestrator: never change the machine-global Alire selection (stays 15.2.1); the crates must
  resolve gnat_native 16.1.0 by themselves (manifest constraint, T1 SPEC 4) so remote hosts need no config change.
- Paseo workspace wks_10544075238b84cd (local, path above).

## In flight
- T1 coder Haiku fa5f83d8-e2d0-4cd3-a1a3-9c054e5acb7c DONE (c5cfa430, fa141649; termicap 8516092). Keep for review fix rounds only.
- T2 coder Haiku 29b41da2-679d-473a-bbdd-08bb4c63f19e (termicap rebase on edef90f, tools, CI, docs, requirement). Refusals: 0.
- Next: Terra review r1 of 8214bf34..T2 HEAD + termicap diff, then T3 (prove), T4 (closing gate).

## Pitfalls
- Hook blocks any command line containing the literal word for the prover binary outside `alr exec --`.
