# Track 1 — Docs / ADR / requirements cleanup

Source: `docs/plans/2026-10-05-pre-release-verification.md` § Track 1.
One file per statement; status `todo` → `in-progress` → `gate` (awaiting
human) → `oracle-passed` / `blocked`.

## Chain (this track does NOT use the code tasks — it is documentation work)

- [ ] pass-1 — staleness map — todo
- [ ] pass-2 — ADR consolidation — blocked on pass-1 gate
- [ ] pass-3 — requirements residue — blocked on pass-1 gate
- [ ] pass-4 — consistency sweep + STATUS/AGENTS refresh — blocked on pass-2/3

## Rules

- All writes on branch `track1-docs-cleanup` (one worktree workspace,
  merge at the end after the final gate). Nothing merges itself.
- `requirements/conops.md` is SIGNED — its digest anchors the signoffs.
  Do NOT edit it. If a cleanup warrants a CONOPS change, flag it as an
  open question and record that a re-signoff will be required.
- ADRs stay MADR; merges fold amendment content into the target ADR and
  keep explicit `Supersedes:`/`Amends:` links; retired ADRs get a
  tombstone stub pointing at their successor.
- Breaking changes are free (pre-release policy, AGENTS.md) — no
  deprecation shims in docs either.
- Every decision (merge/retire/keep, split) is listed, none silent.

## questions.md

The escalation channel to the human. Unanswered question = blocked task.
