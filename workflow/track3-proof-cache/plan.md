# Track 3 — proof cache (T3-1)

Incremental GNATprove: a VC cache outside `obj/`, per-unit / per-subprogram /
changed-only modes, and a committed findings baseline with a delta gate.
Infrastructure only: no proof was fixed and no Ada source was touched.

Source: `docs/plans/2026-10-05-pre-release-verification.md` § Track 3, packet
T3-1. Status per line: `todo` → `in-progress` → `oracle-passed` / `blocked`.

## Chain

- [x] capability probe — gnatprove 15.1 (FSF 15.0, Why3 1.7.1+git) supports
  `-u` (bare source names), `--limit-subp`, `--limit-line`, `--limit-region`,
  `--replay`, `--memcached-server=file:<dir>` (file-backed VC cache, the
  documented CI option), `-j N`. No "session dir" concept beyond
  `obj/<backend>/gnatprove/`. See `measurements.md`.
- [x] prove.sh — `--unit`, `--subp`, `--changed [BASE]`; persistent
  `.proof-cache/<crate>/vc`; capture + meta per crate; dependency auto-proof;
  degenerate-run detection.
- [x] prove_diff.sh + tools/proof_baseline/ — normalised findings, NEW fails,
  FIXED informs, `--update-baseline`.
- [x] check_prove_flow.sh absorbed — one normaliser, CI job pointed at the
  unified baseline.
- [x] Makefile targets, how-to guide, CLAUDE.md note.
- [x] measurement series (6a–6d).
- [ ] final gate + commit.
