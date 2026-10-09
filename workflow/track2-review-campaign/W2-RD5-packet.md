# Remediation packet W2-RD5 — nested Run rejection: no state touched, untranslated, outer stderr (Q17 / A17)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rd`,
branch `track2/w2-rd-run-core`, on top of `527633f` (W2-RD4). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR may be edited (A8), each change with a `meta.decision` citing Track 2 A17.

## GOAL

A nested `Run` (any overload, any root) is rejected BEFORE it touches any state — sinks
included — and its rejection is a fixed, untranslated text written to the OUTER run's
stderr sink, so no application callback (translation seam) can break the rejection.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RD-report.md` (section "## W2-RD4") and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q17, A17).
Findings of the W2-RD4 re-review (`libs/cli/src/aclida-cli-commands-root_command.adb`):
- RRD4-F1: the injected-sink `Run` overload (~6701-6721) sets `Active_Stdout` /
  `Active_Stderr` BEFORE `Run_With_Argv` checks `Run_In_Progress` (~6612) → a nested
  injected Run swaps the sinks and prints its rejection on the nested call's stderr, not the
  outer run's.
- RRD4-F2: `Emit_Nested_Run_Rejection` (~230-236) renders through `Diag_Render.Render`,
  which calls the translation seam (`Calls.Tr ("error", "severity")`) → a raising
  translation callback breaks the clean rejection.

## SPEC (human A17: option A)

1. Every public `Run` overload checks `Run_In_Progress` FIRST, before any sink change or any
   other state access (the parameterless overload may read the OS arguments only if that
   touches no framework state; checking first is simpler). The check in `Run_With_Argv`
   stays as the single owner of the flag (set / clear); factor the "nested → reject" step so
   no overload can diverge.
2. The rejection writes a FIXED, untranslated line (e.g. `error: nested Run is not
   supported` — keep the existing wording / `internal-error` code visible in it) directly on
   the already-active outer stderr sink: no `Diag_Render.Render`, no I18n / `Tr` call, no
   `Current_Run` / `Last_Error` update, no allocation that could fail on caller data (AoRTE).
   If writing to the sink itself raises, the exception is not swallowed silently: decide and
   justify (propagate is acceptable — it is the outer run's sink failing).
   Result: `Exit_Internal`, unchanged.
3. Update `llr_1_cmd.18` (and the ADR-0013 note if it describes the rendering) so the text
   says: detected before any state (sinks included) is touched; fixed untranslated text on
   the outer run's stderr.
4. Tests FIRST (fail on `527633f`, then pass):
   - a handler of an outer injected-sink Run calls the injected-sink `Run` with OTHER sinks
     → those inner sinks receive nothing, the outer stderr receives the rejection line, the
     outer stdout / stderr sinks are still active after the inner call returns
     (`Exit_Internal`), the outer run completes normally;
   - a nested Run while the active translation callback raises → still `Exit_Internal`, the
     rejection line present, no exception escapes the inner call, the outer run's
     `Last_Error` / finalization intact;
   - the existing W2-RD4 nested-Run tests stay green (adapt only the expected text if the
     wording changes, and say so).

## GATE (tails into `workflow/track2-review-campaign/W2-RD-report.md`, section "## W2-RD5")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rd-run-core` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the exception policy, the On_Finalize exactly-once guarantees, the middleware
  `Consumed` / `Activation` logic, the hook outcome API, validation, help, prerequisites.
- Re-introduce any nested-run state snapshot / restore.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or anything outside the
  repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`;
  a handler swallowing the original exception. Weaken a test without explaining it.
