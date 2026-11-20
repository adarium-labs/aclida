# Remediation packet W2-RD3 — re-entrant runs, double-guarded failure report (Q12 / A12, absorbs N5)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rd`, branch `track2/w2-rd-run-core`,
on top of `ab0d6c0` (W2-RD2). ONE attempt: a gate still red after 3 local fix
tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

> **History (2026-11-20).** This goal was superseded by A15 (2026-10-09): a nested `Run` is rejected, and since 2026-11-20 permanently (Track 2 remnants study § H Q1, ADR-0013). Nested chains inside one run stay supported.

`Run` is re-entrant: a handler (or middleware) that calls `Run` again cannot
disturb the outer run's bookkeeping, finalization or middleware chain; and
the loud-failure path re-raises the original exception even if reporting the
finalizer failure itself fails.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RD-report.md` (W2-RD, W2-RD2) and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q12,
A12):
- RRD2-F1: run bookkeeping is package-level state in
  `libs/cli/src/aclida-cli-commands-root_command.adb` — `Run_Initialized`,
  `Run_Finalized`, `Run_Skip_Finalize` (~136-138), `Run_Last_Error` (~141),
  and `Run_Finalize_Cmd_Id` (added by W2-RD2) — reset by every
  `Run_With_Argv`; a nested run overwrites the outer run's state (outer
  finalizer skipped, outer resolved id lost if the outer handler raises).
- RRD2-F2: in the guarded finalizer block (~6588-6600) the
  `Emit_Diagnostic (... Exception_Identity_Text (F))` inside
  `when F : others` has no second guard → it can replace the saved original.
- RRD2-F3: the subcommand success test already passed before W2-RD2; no
  nested-run test.
- N5 (W2 triage, opus F23): the middleware chain runs through package-level
  `Chain_State : Middleware_Chain_State` (`libs/cli/src/aclida-cli-execution.adb`
  ~259-268, used ~340-343), a copy of the engine — not re-entrant; a
  middleware calling `Next` twice runs the handler twice.

## SPEC (human A12: option A)

1. One per-invocation run-state record holding all of the run bookkeeping
   (initialized, finalized / finalization started, skip-finalize, last error,
   resolved command id). Either pass it explicitly through `Run_Core` /
   `Finalize_Run` / the helpers that set it, or keep a single "current run"
   object that `Run_With_Argv` saves on entry and restores on every exit
   (normal return AND exception). Prefer explicit passing; justify the choice
   in the report. The injected-sink `Run` keeps restoring its sinks.
2. RRD2-F2: a second guard around the finalizer-failure report — if building
   or emitting it raises, drop the report and still
   `Reraise_Occurrence` the original. The original is re-raised on every
   exceptional exit.
3. N5: the middleware chain state is per invocation (no package-level
   `Chain_State`): nested runs and nested chains are independent; `Next`
   called twice by the same middleware does not run the handler twice
   (second call is a no-op or a documented contract violation — pick the
   provable one and say so).
4. Tests FIRST (fail on `ab0d6c0`, then pass), captured-run style, tagged with
   llr_3_hooks On_Finalize / llr_7_exit_codes.17 / the middleware LLR id
   (grep `requirements/llr` for middleware):
   - outer subcommand handler runs an inner `Run` (another subcommand), then
     raises `Program_Error` → the outer On_Finalize hook for the outer
     subcommand runs exactly once, the inner one ran once for the inner
     command, `Program_Error` propagates;
   - outer run returns normally after an inner run → outer finalization
     intact, outer last error intact;
   - a failure-report path that raises (inject via a hook whose exception
     message makes the report fail if feasible; else document why it cannot
     be triggered and rely on review) → original re-raised;
   - a middleware calling `Next` twice → handler runs once; nested chains
     independent;
   - replace / strengthen RRD2-F3's non-discriminating test so it fails on
     the pre-W2-RD2 behavior.

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RD-report.md`, section "## W2-RD3")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (middleware / hook examples green).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rd-run-core` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the exception policy (Constraint_Error → exit 3, others → loud
  re-raise) or the finalization guarantees of W2-RD2; touch the hook outcome
  API (`Execute_Hooks_At_Point` signature — W2-RA changes it on another
  branch; the wave merge reconciles), validation, help, prerequisites.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or
  anything outside the repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  `Ada.Text_IO`; any handler that swallows the ORIGINAL exception.
- Delete, skip or weaken a test.
