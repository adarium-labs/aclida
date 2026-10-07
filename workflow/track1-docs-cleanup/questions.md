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

## Pass-3 gate (orchestrator, 2026-10-06) — ANSWERED

Q3 — Approve pass-3 as applied (`pass3-report.md`)? Points that need your
eye:
- (a) Renumbering: the engine rejects gaps in description keys (E-DESCKEY),
  so the orchestrator ruled that removals shift the tail of their own
  container; 194 ids moved in 9 files and 555 `--@covers` lines followed.
  Accept, or prefer another scheme?
- (b) K4 (hooks) was resolved toward the code: at the parse/validation hook
  points `Short_Circuit`/`Error` end the run with the usage-error code; at
  the handler hook points `Short_Circuit` only skips the remaining hooks.
  Is ending with the usage-error code on a deliberate `Short_Circuit`
  intended (else it is a code defect for Track 2)?
- (c) New contradiction found: `llr_3_hooks.1` says a parse-time hook can
  rewrite the argument vector, `llr_3_hooks.10` excludes it. Which holds?
  (pass-4 applies the answer.)
- (d) `hlr_7_cli_shell.1` was deleted rather than narrowed (no child left
  after the Q-R5 reparent).
- (e) NFR-COMPAT-002 keeps Draft A's "no compiler-specific package" clause,
  which overlaps `llr_39_nfr.1`. Keep or drop?

A3 (human, 2026-10-07):
- (a) ACCEPT the renumbering scheme (a removal shifts the later statements of
  its own file down; the engine rejects gaps). One-time normalization; the
  map is in `pass3-report.md`.
- (b) A hook rejection gets a DISTINCT exit status. The usage-error code is
  wrong for a deliberate hook `Short_Circuit`/`Error` at `On_Pre_Parse`
  (`root_command.adb` ~5262 `return Usage_Code`): a hook rejection is not a
  usage error of the declared interface. Code remediation is queued for
  Track 2: a distinct declared exit class for hook rejection (sysexits
  vocabulary per CONOPS §4.2, EX_CONFIG/EX_SOFTWARE class, documented in help
  and the manual page), plus the amended requirement. Pass-4 amends the
  requirement text now; the code change waits for Track 2.
- (c) RESOLVED in favor of `llr_3_hooks.10` (no argv rewrite), by code
  inspection: `On_Pre_Parse` hooks run on a preliminary `Ctx.Create_Context`
  that is discarded right after (`root_command.adb` ~5232-5268); the argument
  vector is built before that block and read after it, so hooks cannot mutate
  it. Their only powers are Continue / Short_Circuit / Error. Reword `.1` to
  observe-and-reject semantics, and note that any future argv rewriting
  (e.g. git-style alias expansion) is a first-class feature with its own ADR,
  never a hook side effect.
- (d) ACCEPT the deletion of `hlr_7_cli_shell.1` (childless after the Q-R5
  reparent; lineage traced in the map).
- (e) DROP the duplicated "no compiler-specific package" clause from
  NFR-COMPAT-002 and cite `llr_39_nfr.1` instead.
- Pass-4 may proceed. Its scope also covers the merge follow-ups: after
  merging `track1-docs-cleanup` AND `fix/ci-green-code-findings`, re-run
  `gmake trace-check`, promote `llr_36_reflow_ansi_backlog.1`, and retag the
  five pending reflow tests. Both merges are held for the human gate.

## Pass-3/final gate answers (human, 2026-10-07, via session reviewer)

A3(a) — Renumbering scheme ACCEPTED (removal shifts later statements of its
own file down; one-time normalization).

A3(b) — Hook rejection gets a DISTINCT declared exit status, applied to all
SIX hook points (uniform semantics; the handler points' current status-1
paths fold into the same class). Code remediation in Track 2; requirement
amended in pass-4.

A3(c) — llr_3_hooks.1 REWORDED to observe-and-reject; .10 holds (no argv
rewrite, ever, without a first-class feature + ADR). Confirmed by code
inspection: On_Pre_Parse hooks run on a discarded preliminary context.

A3(d) — Deletion of hlr_7_cli_shell.1 ACCEPTED (childless after Q-R5
reparent; lineage traced).

A3(e) — Duplicated 'no compiler-specific package' clause DROPPED from
NFR-COMPAT-002, cites llr_39_nfr.1.

## Final-gate items (human, 2026-10-07)

- Hook-status scope: all six points (see A3(b)).
- Silent hook errors: code should PRINT the message (diagnosability) rather
  than narrow llr_3_hooks.4 — Track 2.
- Guide rewrite (fluent-API fiction: getting-started, reference, validation
  how-to): dedicated docs task AFTER the review campaign — docs follow code
  reality.
- Tech-specs: merge the two duplicate terminal-layout specs; the 11 specs
  without a roadmap feature stay unmapped until the roadmap is revisited.
- X3: check-then-add design ACCEPTED, Track 3 band (proposal in
  workflow/ci-green-code-findings/x3-exception-error-channel.md).
