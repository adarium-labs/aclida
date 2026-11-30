# KI-051 K2 — orchestrator notes (Track A)

Base: 15bbf899 (main)  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/ki-051-k2
Branch: feat/ki-051-k2-identities-arena  Paseo workspace: wks_c0836558fe30c8fc (dev, srv_tKppX7rQUaTw)

## Decisions
- 2026-11-30 developer = Opus 5.5 (medium) per PLAN.md Summary row K2 (planned model Opus); escalation after
  2 DO NOT SHIP → human (already top of the ladder).
- 2026-11-30 coder gate on dev = pre-review, both profiles build, prove-unit both units (std + wws + vss counts),
  std tests, bk uxstring+wide_wide_string, reqs, pot, dco. Closing gate (fresh Haiku runner, tower pc-amd-wsl
  srv_0e8e6ZZD7Xzm, after sync_to_remote.sh): full row K2 (std, flow, diff, cov, bk, e2e-all, reqs, pot, dco).
- Allowed existing files: libs/cli/alire.toml, test suite registration, tests .gpr, CHANGELOG, lessons file.
  Anything else under libs/ → stop and ask (Track B overlap).

## Tasks
| # | Task | Agent | Status | Refusals | Proof |
|---|------|-------|--------|----------|-------|
| 1 | K2 dev | 4f8e5521-11f5-4027-a759-0028423d68e0 (dev host) | in-progress | 0 | |

## Next action
Wait for dev report → verify git log/status in worktree → fresh Terra reviewer (profile Reviewer).

## Log
- 2026-11-30 16:05 orchestrator resumed (prev 7d893a0f archived); dev 4f8e5521 still running (uncommitted identities .ads/.adb + alire Max_Arguments); report-request queued to re-route notifications.
- 2026-11-30 notes moved from root checkout to this worktree (root must stay clean).
- 2026-11-30 Rule 7 update: every human QUESTION self-contained (project+lot in one sentence, current behaviour
  with example, already decided, per option: API/behaviour/tests/reqs/other lots/schedule + cost + reversibility,
  outcome without answer; no bare identifiers). Same in sub-agent packets (ESCALADE section).
- 2026-11-30 16:50 parent: 5 commits cc245316..7688fdc2; dev host shared with Track B proof → steered coder:
  finish current gprbuild, no more heavy steps on dev, report steps not run. Remaining heavy gates → fresh runner
  on pc-amd-wsl after sync. Commit this notes file with the lot.
- 2026-11-30 rule: on pc-amd-wsl / paseo-agents every heavy command wrapped `flock /tmp/aclida-heavy.lock <command>`
  — put verbatim in every runner packet GATE.
