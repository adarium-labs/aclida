# Integration packet W2-INT — merge the closed W2 lines onto `track2/w2-integration`

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-int`,
branch `track2/w2-integration`, created at `3810de6` (`track2/w1-integration`, W1 closed).
ONE attempt: a gate still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

One branch carrying every closed W2 line, with conflict resolutions that keep the guarantees
of BOTH sides, and the full session-close gate green. No new behavior.

## MERGES (in this order, each `git merge --no-ff`, one commit per merge)

1. `track2/w2-rj-validation-fatal` (contains W2-Q7, W2-RB, W2-RG, W2-RJ / RJ2 / RJ3 text) —
   dry-run: clean.
2. `track2/w2-ra-hooks` (hook outcome API) — dry-run: clean.
3. `track2/w2-re-prereq-i18n` — dry-run conflict: `libs/cli/po/aclida_cli.pot` only.
4. `track2/w2-rd-run-core` (finalization, nested Run rejection, middleware) — dry-run
   conflict: `libs/cli/src/aclida-cli-commands-root_command.adb` (one region, Run_With_Argv).
5. NOT now: `track2/w2-rc-help` (W2-RH re-review still running) — a follow-up message will
   ask for it; expected conflict `.pot` only.

## CONFLICT RULES

- `libs/cli/po/aclida_cli.pot`: never hand-merge; take either side, then regenerate after the
  last merge (`libs/cli/scripts/regen_pot.sh` or the repo's equivalent; W4-T2: on this
  toolchain the extractor may not rebuild — use `--no-build` with an already-built
  extractor, e.g. the one in a sibling worktree's `bin/`; say which). The regenerated `.pot`
  must contain the msgids of both lines (prerequisite msgids keep the expected value — W2-RE;
  hook warnings — W2-RA).
- `aclida-cli-commands-root_command.adb` (W2-RA × W2-RD), a SEMANTIC merge:
  - keep W2-RD's structure: `Current_Run` record (no `Run_Initialized` / `Run_Finalized` /
    `Run_Skip_Finalize` / `Run_Last_Error` globals), `Finalize_Run` called on the normal path
    and before the loud re-raise, finalization CLAIMED before invoking the hooks (exactly
    once), the original exception wins over a failing finalizer, the `Run_In_Progress` gate
    first in every `Run` overload, the fixed untranslated nested-Run rejection;
  - apply W2-RA's hook outcome API at EVERY `Execute_Hooks_At_Point` call site, including
    the ones W2-RD introduced (`Finalize_Run`, any in `aclida-cli-execution.adb`):
    `Outcome : Hks.Hook_Outcome` instead of `Aborted`; On_Finalize never rejects the run, but
    an `Outcome_Error` is reported with `Emit_Hook_Point_Warning (Hks.On_Finalize, Error_Msg)`
    and the exit code kept (llr_3_hooks.12, Q11-c) — on BOTH finalize paths;
  - grep the merged tree for `Aborted` and for any other W2-RA signature change used by
    W2-RD code (compile errors will show most; read the W2-RA report section for the full
    API change list in `workflow/track2-review-campaign/` of `track2/w2-ra-hooks`).
- `docs/requirements-migration-map.md`: regenerate with `gmake validate-reqs` (never
  hand-merge).
- Clean textual merges can still be semantically wrong: after each merge, build, and read
  the diff of files touched by more than one line (`execution.adb`, `hooks.ad?`,
  `prerequisites.adb`, `root_command.adb`).
- Tests: no test edit except a mechanical API migration forced by the other line (list each
  in the report with the reason). Every test of every line must pass.

## GATE (session close; results into `workflow/track2-review-campaign/W2-INT-report.md`)

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages; same for
   every other library crate touched (`libs/docgen`, `libs/style`, `libs/common`, …).
2. `libs/cli/tests/scripts/run-all-backends.sh` (all 5 backends) — 0 failures; report counts.
3. `tools/run_e2e.sh --all-backends` under `TERM=dumb` and under `TERM=xterm-256color`.
4. Other test suites present in the repo (docgen, style, common, reflow, …) — find their
   build/run commands (Makefile / scripts), run each, report counts.
5. `gmake validate-reqs`, `gmake trace-check`, and `gmake check-workflow` if it exists — 0
   errors.

The report lists: each merge commit, each conflict and its resolution with the reason, each
non-conflicting multi-line file reviewed, each test touched, every gate command with counts.
Commit on `track2/w2-integration` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Rebase, squash, push, touch `main` or any `track2/w2-*` line branch; touch
  `config/*_config.*`, lockfiles, or anything outside the repository (toolchains,
  `~/.local/share/alire`).
- Change behavior beyond what a correct merge of the two sides requires; "fix" findings of
  other waves.
- `pragma Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`; weaken a test.

## Gate amendment (2026-10-10, after W2-COV)

6. `gmake report` — exit 0 (the gnatcov-instrumented build of every coverage crate, coverage,
   trace and proof report). Added to the integration gate after W2-COV showed it had been red
   since the W2 execution changes without any gate noticing.
