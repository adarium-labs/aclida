# tooling-docs-backlog — tooling and documentation backlog before utf8 U3

Base: c3fb3460 (main = origin/main)  Worktree: ~/.paseo/worktrees/2sulhz1d/tooling-docs
Branch: chore/tooling-docs-backlog  Paseo workspace: wks_c118588fc82dc269
Orchestrator: Opus 5.5 (reports to the parent orchestrator; no direct human contact).

Scope: the 12 backlog items below, nothing else. No behaviour change of the public Ada API.
No proof or coverage baseline change without explicit human approval (exact diff relayed via the parent).

## Split (one writer per worktree)

| Sub-lot | Worktree / branch | Items | Files (disjoint) |
|---------|-------------------|-------|------------------|
| TL1 prove_diff | tooling-docs / chore/tooling-docs-backlog | 1a 1b 1c | tools/prove_diff.sh, tools/test_prove_tools.sh |
| TL2 remote gate + local closing line | same, after TL1 | 2a 2b 2c, 3 | tools/remote_gate.sh, tools/test_remote_gate.sh, Makefile, AGENTS.md/CLAUDE.md § remote hosts, local driver |
| TL3 format, CI, meta | same, after TL2 | 4 6 7 | Makefile format / tools/format_code.sh, .github/workflows/ci.yml, meta/aclida/alire.toml |
| ST style tests env | new worktree style-env / test/style-env-independent | 5 | libs/style/tests/** only |
| DOC docs | new worktree tooling-docs-doc / docs/tooling-docs-backlog | 8 9 10 11 12 | STATUS.md, docs/requirements/02-functional/cli/exit-codes.sdoc, tools/ci/siblings.txt, README.md or libs/cli/examples hello_cli_handles, libs/common/src/aclida-utf_8-validation.ads (header comment) |
| OPS VPS cleanup | no source change | 2d | ~/workspaces/aclida-remote-gate-* and ~/remote-gate/* on paseo-agents |

Integration: ST and DOC commits cherry-picked onto chore/tooling-docs-backlog by the orchestrator, then rebase on main,
then the closing gate on the tower (fresh slug, exercises 2a/2b/2c) and ci-local-fast on the VPS.

## Status

| # | Task | Agent / role | Status | Refusals | Proof |
|---|------|--------------|--------|----------|-------|
| TL1 | prove_diff.sh 1a/1b/1c (+ prove.sh, prove_lib.sh per A2) | codeur Haiku 15b91e24 | oracle-passed (r1 DNS 42b64f39 F1 P1 dependency RC; r2 SHIPS ca10f3bc) | 1 | 5b9b612b..1990b709; test_prove_tools 49/49, shellcheck 0, prove-diff common/style 0, pre-review 0 (TREE only my plan.md) |
| TL2 | remote_gate.sh 2a/2b/2c + local closing line 3 | codeur Haiku 4edf7485 | oracle-passed (review SHIPS r1 Terra 03048378) | 0 | 7aadcbe3, 6793a8df; test-remote-gate 0 (179), test-local-gate 0 (43), shellcheck 0, dry-runs 0, pre-review 0 |
| TL3 | format vs pre-review 4, CI apt guards 6, meta manifest 7 (+ ci flow via run_prove_flow.sh, local gate via run_detached.py) | codeur Haiku d37495d0 | oracle-passed (r1 DNS b1d96aea F1 P2 AGENTS.md setsid wording; r2 SHIPS 13106ac9) | 1 | e88541f7, ab1739bf, 8fca3eb8, 73710537, 0f44b4bc, 05dd19a8; format-selection 0 (20), test-pre-review 0 (40), gmake format clean, actionlint 0, alr show 0 (base 1), local/remote/run-detached tests 0, shellcheck 0, pre-review 0 |
| ST | style background-mode tests env-independent 5 | codeur Haiku 1fcd3292 | oracle-passed (review SHIPS r1 Terra d869b0b4) | 0 | test/style-env-independent be967dbd, 99f29862, a85ae50d; orchestrator TTY check in a Paseo terminal (/dev/pts/6, COLORFGBG=15;0): `gmake test ALL_TEST_CRATES=libs/style/tests` RC 0 (0 failed); direct binary RC 1 (the 2 documented residual failures) |
| DOC | docs 8 9 10 11 12 | codeur Haiku b0bbe5ae | oracle-passed (review SHIPS r1 Terra 5dea8fce) | 0 | docs/tooling-docs-backlog c3fb3460..f76cec27 (5 commits); readme check 0 (base 1), common build 0, validate-reqs 0, pre-review 0 |
| OPS | VPS stale slug cleanup 2d | runner Haiku (list) + orchestrator decision | done | – | runners a5699e6b (inventory) + a8a087e7: 6 slugs trashed (tools-remote-gate, main, build-utf8-u1-drop-matrix, feat-utf8-u2-common-unicode, remote-gate-ff3a0457f1a1, remote-gate-d3733a5746a8), worktree prune; kept aclida-lot3 (5 GB, manual, not a remote_gate slug) |
| GATE | tower closing (fresh slug) + VPS ci-local-fast on rebased HEAD | runners a2769729 (tower), 196de278 (VPS) | done | – | e430df69 (main c3fb3460 unchanged, no rebase): tower closing 19/20 RC 0, coverage RC 2 = known out-of-scope reds only (booleans 20→22, boolean_forms 0→10); pc-amd@pc-amd-wsl:~/remote-gate/chore-tooling-docs-backlog/*.rc; VPS ci-local-fast RC 0 (1882 s) heziode@paseo-agents:~/remote-gate/chore-tooling-docs-backlog/ci-local-fast.rc; verified by the orchestrator over ssh |
