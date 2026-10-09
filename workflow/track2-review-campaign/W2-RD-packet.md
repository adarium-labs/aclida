# Remediation packet W2-RD — Run_Core exception handler (human TAKE, A1 (3))

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-rd`, branch `track2/w2-rd-run-core`,
base `afccafe` (`track2/w1-integration` + W2 run state). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

`Run_Core` no longer turns every exception into a silent generic internal
error: the expected exception keeps its controlled exit, anything else is
printed with its identity and fails loudly. Human decision (A1 (3)):
"narrow to expected exceptions, print and fail loudly otherwise; Track 3
removes the exception path later".

## CONTEXT

- `libs/cli/src/aclida-cli-commands-root_command.adb` ~6480-6484:
  ```
  exception
     when others =>
        Emit_Diagnostic (Diag.Error ("internal-error", To_String_Type ("an unexpected error occurred")));
        return Exit_Internal;
  end Run_Core;
  ```
- Callers: `Run_With_Argv` (~6491, fires On_Finalize after `Run_Core`), the
  injected-sink `Run` (~6557, restores the sinks and re-raises in its own
  `when others`).
- The documented exception channel today is X3's: value conversion /
  validation raises `Constraint_Error` and each value source catches it
  (`workflow/ci-green-code-findings/x3-exception-error-channel.md` in the main
  checkout, or `git log --all -- '*x3-exception-error-channel.md'`); a
  `Constraint_Error` that still reaches `Run_Core` is that channel leaking.

## SPEC — orchestrator ruling (human may override)

1. `when E : Constraint_Error =>` — the expected (X3) channel: emit the
   `internal-error` diagnostic WITH the exception message
   (`Ada.Exceptions.Exception_Message (E)`, decoded as the existing handlers
   do), record it as the run's last error, return `Exit_Internal`.
2. `when E : others =>` — print an `internal-error` diagnostic naming the
   exception (`Exception_Name`, `Exception_Message`), then re-raise
   (`raise;`) so the process fails loudly. Before re-raising, run the
   On_Finalize hooks exactly as `Run_With_Argv` would (or move the
   finalization into a construct that runs on both paths) — state in the
   report what happens to On_Finalize on the re-raise path.
3. Requirement: find the statement describing the internal-error exit
   (`grep -rn -i "internal" requirements/llr/llr_7_exit_codes.yaml
   requirements/llr/llr_15*.yaml`); amend it through
   `engine/workflow/tasks/llr.md` to the new behavior (Constraint_Error →
   exit 3 with its message; any other exception → diagnostic then
   propagation), `meta.decision` citing Track 2 A1 (3).
4. Tests FIRST (fail on `afccafe`, then pass), captured-run style:
   - a handler raising `Constraint_Error` with a message → exit 3, stderr
     contains the message;
   - a handler raising `Program_Error` → `Run` propagates `Program_Error`
     (assert it is raised), stderr names `PROGRAM_ERROR` first, the injected
     sinks are restored, On_Finalize behavior as stated in the report.

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RD-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rd-run-core` (Conventional Commits, no Co-Authored-By).
Report: the final handler, On_Finalize behavior on each path, requirement id,
gate tails.

## DO NOT

- Remove the X3 exception channel itself (Track 3); add handlers anywhere else.
- Touch hooks, validation or help (other batches).
- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  `Ada.Text_IO`.
- Delete, skip or weaken a test.
