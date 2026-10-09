# Remediation packet W2-RD2 — finalization on the loud-failure path (Q9 / A8, absorbs T4)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rd`, branch `track2/w2-rd-run-core`,
on top of `c2fef81` (W2-RD). ONE attempt: a gate still red after 3 local fix
tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

On every run path — success, handler error, parse / validation errors,
`Constraint_Error`, and the loud re-raise of any other exception — the
On_Finalize hooks run exactly once, for the right command, and a failing
finalizer never replaces the original exception.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RD-report.md` and the findings in
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q9,
A8; W2-triage T4):
- RRD-F1: `Finalize_Run` (`libs/cli/src/aclida-cli-commands-root_command.adb`
  ~6525-6549) calls `Hks.Execute_Hooks_At_Point` unguarded, then `raise;`
  (~6558-6560): an On_Finalize hook raising during a `Program_Error` unwind
  replaces it. `Run_Core` sets `Run_Finalized := True` only after its own
  finalizer returns (~6351-6361) → a raising hook is caught and
  `Run_With_Argv` finalizes again.
- RRD-F2 / T4: the exceptional-path finalizer uses `Command_Id =>
  Root_Cmd.Root_Id` (~6542); the normal path uses `Resolved_Cmd_Id` (~6354) →
  subcommand-scoped On_Finalize hooks never run on error / re-raise paths.

## SPEC (human A8: option A)

1. Set the "finalization started" state (`Run_Finalized`, or a dedicated
   flag) BEFORE invoking the On_Finalize hooks, on every path, so no path can
   finalize twice.
2. Exceptional path: save the original occurrence
   (`Ada.Exceptions.Save_Occurrence`), run the finalizer in a block whose
   handler prints an internal-error diagnostic naming the finalizer failure
   (never silent) and does not propagate it, then
   `Ada.Exceptions.Reraise_Occurrence` the ORIGINAL.
3. Record the resolved command id in run-level state as soon as resolution
   succeeds; every finalizer (normal and exceptional) uses it, the root id
   only before resolution.
4. Tests FIRST (fail on `c2fef81`, then pass), captured-run style, tagged with
   the hook / exit-code LLR ids involved (llr_3_hooks On_Finalize statement,
   llr_7_exit_codes.17):
   - handler raises `Program_Error` and an On_Finalize hook raises too →
     `Program_Error` propagates (not the hook's exception), the hook failure
     is printed, the finalizer ran once;
   - a raising On_Finalize hook on the normal path → finalizer ran once;
   - a subcommand-scoped On_Finalize hook runs on: success, a validation
     error of that subcommand, a handler `Constraint_Error`, a handler
     `Program_Error` (re-raise path).

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RD-report.md`, section "## W2-RD2")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rd-run-core` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the `Constraint_Error` / other-exception policy of W2-RD; touch the
  hook outcome API (`Execute_Hooks_At_Point` keeps its current signature on
  this branch — W2-RA changes it on another branch, the wave merge
  reconciles); touch validation, help, prerequisites.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or
  anything outside the repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  `Ada.Text_IO`; a handler that swallows the ORIGINAL exception.
- Delete, skip or weaken a test.
