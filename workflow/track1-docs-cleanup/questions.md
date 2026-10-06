# Track 1 — questions to the human (append-only)

Format: `Q<n>` (asker, date) — question; `A<n>` — the human's answer, written
back by the orchestrator. An unanswered question blocks the task that raised it.

## Carry-over decisions from Track 0 (already answered — do not re-ask)

- Legacy `.sdoc` files under `docs/requirements/` stay as the frozen lineage
  baseline (migration_check reads them).
- `requirements/backlog/` holds the 33 not-implemented statements.
- NFR-COMPAT-002 mandates Ada 2012 minimum while the project builds Ada 2022:
  pass-3 proposes an amendment; the human decides.

## Pass-1 gate (orchestrator, 2026-10-06) — OPEN

Q1 — Approve the dispositions of `staleness-map.md` §1 (ADRs) and §2
(requirements)? The table lists, per question, the orchestrator's
recommendation: Q-G1 (pass-3 may retag `--@covers` comments in test files),
Q-A1–Q-A9 (ADR side), Q-R0–Q-R10 (requirements side, Q-R0 = NFR-COMPAT-002
Draft A amend vs Draft B retire). Q-A4 (SPARK target of `libs/cli`: Gold vs
Silver/AoRTE) has no default. Blocks pass-2 and pass-3.

Q2 — Findings X1–X4 of `staleness-map.md` §3 are code issues outside Track 1
(X1: CI's `check-no-ada-text-io.sh` fails on main today). Route them to
Track 2, or to a separate code task now?
