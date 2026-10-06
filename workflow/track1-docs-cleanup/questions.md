# Track 1 — questions to the human (append-only)

Format: `Q<n>` (asker, date) — question; `A<n>` — the human's answer, written
back by the orchestrator. An unanswered question blocks the task that raised it.

## Carry-over decisions from Track 0 (already answered — do not re-ask)

- Legacy `.sdoc` files under `docs/requirements/` stay as the frozen lineage
  baseline (migration_check reads them).
- `requirements/backlog/` holds the 33 not-implemented statements.
- NFR-COMPAT-002 mandates Ada 2012 minimum while the project builds Ada 2022:
  pass-3 proposes an amendment; the human decides.
