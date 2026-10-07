# Track 1 — Docs / ADR / requirements cleanup

Source: `docs/plans/2026-10-05-pre-release-verification.md` § Track 1.
One file per statement; status `todo` → `in-progress` → `gate` (awaiting
human) → `oracle-passed` / `blocked`.

## Chain (this track does NOT use the code tasks — it is documentation work)

- [x] pass-1 — staleness map — oracle-passed (2026-10-06: `pass1-adr.md` +
  `pass1-reqs.md` verified; `staleness-map.md` APPROVED by the human, answers
  in `questions.md` A1/A2; commit 7658c1e)
- [x] pass-2 — ADR consolidation — oracle-passed (2026-10-06: quotidien;
  `pass2-report.md`; orchestrator gate script: 35 statuses = index, every
  header link reciprocal, no broken relative link; 0002 tombstone, 0003
  ladder, 0019 exception classes + enforcement sentence aligned with the code
  task's script by the orchestrator, 0021 corrected vaton rule)
- [ ] pass-3 — requirements residue — **gate** (2026-10-06: quotidien;
  `pass3-report.md`; orchestrator re-ran `gmake validate-reqs` (0 errors,
  lost 0, violations 0; 713 → 687 statements) and `gmake trace-check`
  (0 errors), and checked the test diff: 1144 changed lines in 34 files under
  `libs/*/tests/src`, all `--@covers` comments. Ruling during the pass:
  the engine requires contiguous description keys (E-DESCKEY), so removals
  shift the tail of their own container (194 ids in 9 files, id map in the
  report). APPROVED by the human 2026-10-07 (questions.md A3); commit 9b1dbc7)
- [x] pass-4 — consistency sweep + STATUS/AGENTS refresh — oracle-passed
  (2026-10-07: quotidien; `pass4-report.md`; orchestrator re-ran
  validate-reqs (688 statements, lost 0, violations 0), trace-check
  (0 errors), the ADR check, a link check (138 links, 0 broken) and an id
  check (735 citations incl. code comments, 0 unresolved); A3 (b)(c)(e)
  applied, new backlog statement `llr_3_hooks_backlog.2`)
- [ ] post-merge follow-ups (A3) — **final gate** (2026-10-07). Dry run on
  the local throwaway branch `dryrun/track1-integration` (worktree
  `~/.paseo/worktrees/17iq30tk/dryrun-integration`): `track1-docs-cleanup`
  f895bd6 + `--no-ff` merge of `fix/ci-green-code-findings` 7e272fc merged
  without conflict (no file touched by both); follow-up commit 1ba1108
  promotes `llr_36_reflow_ansi.8`, retags the five tests and records the
  merged state in STATUS/AGENTS. On that tree the orchestrator ran:
  validate-reqs (688 statements, lost 0, violations 0), trace-check
  (0 errors), Text_IO check (exit 0), `gmake test` (cli 1938, docgen 310,
  style 172, reflow 87, common 78, aclida_terminal 28, 0 failures). Both
  merges into `main` are held for the human.

## Queued for Track 2 (from Track 1 gates)

- Hook rejection exit class (A3 b): a hook `Short_Circuit`/`Error` that ends
  the run returns `Usage_Code` today (`root_command.adb` ~5245 On_Initialize,
  ~5262 On_Pre_Parse, and the parse/validation hook points); remediation = a
  distinct declared exit class (sysexits, EX_CONFIG/EX_SOFTWARE class per
  CONOPS §4.2) documented in help and the man page; the backlog statement
  written by pass-4 is promoted with it.
- X3 exception error channel: `workflow/ci-green-code-findings/x3-exception-error-channel.md`
  on `fix/ci-green-code-findings`.
- `aclida_style` as the only provider of the root `Aclida` package (W4).
- Broad `--@covers` re-tagging (TAG-GAP, inherited) — Q-G1.
- [x] side task (A2) — code findings X1–X4 + Q-R4 — done on branch
  `fix/ci-green-code-findings` (3b3e1b8, b7703c6, 16a53e1, 6e4c3b9, 7e272fc;
  report `workflow/ci-green-code-findings/report.md` there); verified by the
  orchestrator; not merged
- [ ] pass-4 — consistency sweep + STATUS/AGENTS refresh — blocked on pass-2/3

## Baseline (2026-10-06)

Worktree `track1-docs-cleanup` branched off local `main` cf79393
(= origin/main a6eb16f + this plan + one workflow doc commit; origin/main
lacked the run state). `gmake validate-reqs` green: 61 files 0 errors,
migration_check 0 violations (713 statements; backlog 27 approved / 6 draft),
CONOPS→HLR→LLR trace 0 errors. ADR count is 35 (0001–0035), not the 23 the
plan text cites.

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
