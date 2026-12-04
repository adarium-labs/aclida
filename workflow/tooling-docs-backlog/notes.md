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

## In flight (2026-12-04)
- TL1 coder 15b91e24 (Haiku) in tooling-docs.
- ST coder 1fcd3292 (Haiku), worktree ~/.paseo/worktrees/2sulhz1d/style-env, branch test/style-env-independent,
  Paseo wks_9094ce8290575989.
- DOC coder b0bbe5ae (Haiku), worktree ~/.paseo/worktrees/2sulhz1d/tooling-docs-doc, branch docs/tooling-docs-backlog,
  Paseo wks_17e4cf33d19b98ed.
- OPS runner a5699e6b (Haiku): read-only VPS slug inventory.

## OPS findings (2026-12-04)
- VPS /tmp is tmpfs with `usrquota`: the U2 ci-local-fast "Disk quota exceeded" in tools/ci/run-local.sh staging is a
  per-user /tmp quota invisible to df (`quota` tool not installed). Host change → parent/human decision, not this lot.
- VPS ~/.local/share/Trash = 705 MB after the cleanup (not emptied). ~/workspaces/aclida-lot3 (5 GB, da6078f9, ancestor
  of main, no state dir) kept: not a remote_gate slug.

## TL2 notes (2026-12-04)
- Coder question (toolchain pin in slug prep): orchestrator answer = no pin in the prep step; the hosts' alr toolchain
  is user-global (switched to GNAT 16.1.0 during U2) and the gnatprove pin =16.1.0 is in the manifests; the real tower
  closing run records the resolved toolchain and is the check.
- For TL3: switch ci.yml's inline flow logic to tools/ci/run_prove_flow.sh; local_gate.sh to use tools/run_detached.py
  (from ST) instead of `setsid -w` when available (macOS has no setsid); 2a leak audit of other steps is covered by the
  closing run's last step (pre-review TREE on the same host worktree).

## Integration (2026-12-04)
- DOC (c3fb3460..f76cec27) and ST (c3fb3460..a85ae50d) cherry-picked onto chore/tooling-docs-backlog, no conflict.
- TL3 follow-ups out of scope (for the parent): wire `gmake test-format-selection` (and other tool self-tests) into
  CI?; meta/aclida lists only aclida_cli (style/reflow/layout crates not listed), caret ^0.1.0 vs 0.1.0-dev warning.

## Closing gate (2026-12-04) on e430df69
- Tower closing (new preset, 20 rows, fresh slug chore-tooling-docs-backlog): all RC 0 except coverage RC 2 =
  booleans.adb 20→22 and boolean_forms.adb 0→10 (known, lot 3b frozen). Item checks: host worktree `git status`
  empty (flow log in the state dir), 7 "Summary logged in" in prove.log, prove-diff per crate 0 (common 8, style 8,
  cli 112 all baselined). Slug resolved its own alire.lock; under `alr exec` GNAT 16.1.0 + gnatprove 16.1.0 although
  `alr toolchain` lists 15.2.1 as Default on the tower (cosmetic, noted). First three resumed steps were reused
  from the same commit's earlier run (controller died twice, --resume).
- VPS ci-local-fast RC 0 (1882 s), /tmp quota not hit this time.
- Lot ready to merge pending the parent's decision. No baseline change requested.
