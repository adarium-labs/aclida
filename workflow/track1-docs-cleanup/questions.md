# Track 1 — questions to the human (append-only)

Format: `Q<n>` (asker, date) — question; `A<n>` — the human's answer, written
back by the orchestrator. An unanswered question blocks the task that raised it.

## Carry-over decisions from Track 0 (already answered — do not re-ask)

- Legacy `.sdoc` files under `docs/requirements/` stay as the frozen lineage
  baseline (migration_check reads them).
- `requirements/backlog/` holds the 33 not-implemented statements.
- NFR-COMPAT-002 mandates Ada 2012 minimum while the project builds Ada 2022:
  pass-3 proposes an amendment; the human decides.

## Pass-1 gate (orchestrator, 2026-10-06) — ANSWERED

Q1 — Approve the dispositions of `staleness-map.md` §1 (ADRs) and §2
(requirements)? The table lists, per question, the orchestrator's
recommendation: Q-G1 (pass-3 may retag `--@covers` comments in test files),
Q-A1–Q-A9 (ADR side), Q-R0–Q-R10 (requirements side, Q-R0 = NFR-COMPAT-002
Draft A amend vs Draft B retire). Q-A4 (SPARK target of `libs/cli`: Gold vs
Silver/AoRTE) has no default. Blocks pass-2 and pass-3.

Q2 — Findings X1–X4 of `staleness-map.md` §3 are code issues outside Track 1
(X1: CI's `check-no-ada-text-io.sh` fails on main today). Route them to
Track 2, or to a separate code task now?

A1 (human, 2026-10-06) — APPROVED with the recommendations of
`staleness-map.md` §5, plus these explicit answers:
- Q-A4: amend ADR-0003 to an explicit ladder — AoRTE/Silver blanket on
  `libs/cli`, Gold on designated core units (lexer first; the list is owned
  by Track 3). `hlr_13_nfr` and NFR-SPARK-001 follow the amendment (pass-3).
- Q-A7: record the two exception classes in ADR-0019 (Float_IO image for
  typed-value rendering; docgen tool file I/O); the script allowlist goes to
  the code task.
- Q-R0: Draft A as drafted (amend to Ada 2022 minimum + GNAT 15 line implied
  by `gnatprove ^15.1.0`).
- Q-R6: retire now; `legacy_dispositions.yaml` notes that a measurable
  embedded target (binary-size budget) may reintroduce it post-release.
- Q-G1: yes, but pass-3 retags only the `--@covers` citations its own
  merges/moves touch; the broad re-tagging (469 TAG-GAP, 975 inherited)
  stays Track 2.
- All other questions: the recommendation stands (Q-A1 retire, Q-A2 yes,
  Q-A3 rewrite in place, Q-A5/Q-A6 keep both, Q-A8 both, Q-A9 yes; Q-R1 yes,
  Q-R2 yes, Q-R3 (b), Q-R4 (a), Q-R5 yes, Q-R7 retire, Q-R8 yes, Q-R9 yes,
  Q-R10 retire).

A2 (human, 2026-10-06) — X1–X4 go to a separate immediate code task
(codeur-pi: Text_IO allowlist wiring, prune unused vaton/radix_literals deps
in the five crates, plus the other code findings), run in parallel with
pass-2/3. A green CI is a precondition for the Track 2 campaign; it does not
block Track 1's merge.
