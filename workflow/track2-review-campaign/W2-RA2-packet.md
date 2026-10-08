# Remediation packet W2-RA2 — hook rejections, capacity contracts, event outcomes, error-hook context (Q11 / A8, absorbs T3 + T5)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-ra`, branch `track2/w2-ra-hooks`, on
top of `509490b` (W2-RA). ONE attempt: a gate still red after 3 local fix
tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirement editing allowed (A8) through `engine/workflow/tasks/llr.md`, each
change with a `meta.decision` citing Track 2 A8.

## GOAL

Every hook rejection that ends the run says why; registration contracts are
provable; a hook `Error` at an event or finalizer point is never lost; error
hooks see what failed.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RA-report.md`; decisions in
`git show track2/w2-review:workflow/track2-review-campaign/questions.md`
(Q11, A8) and `W2-triage.md` (T3, T5):
- Q11-a: `Emit_Hook_Rejection` (`libs/cli/src/aclida-cli-commands-root_command.adb`
  ~255) prints only a non-empty message; a terminating `Short_Circuit` at
  On_Pre_Parse / On_Post_Parse / On_Validation_Success exits 78/4 silently; the
  hooks test asserts `Run.Stderr = ""` for that case
  (`aclida_cli_hooks_tests.adb` ~1335); `llr_3_hooks.14` fixes the exit status
  only.
- Q11-b / T5: `Register_Pre_Hook` & co. (`aclida-cli-execution.ads` ~158 and
  the Root_Command registration procedures) check
  `Count < Hks.Max_Hooks_Per_Point` but not
  `Total_Hook_Count < Hks.Max_Total_Hooks` (defaults 16 / 128, 10 points), which
  the vector routine requires (`hooks.ads` ~345-348).
- Q11-c: `Fire_Error_Hooks` (~5133-5146), On_Validation_Failure (~6333) and
  both On_Finalize sites (~6376, ~6548) end with
  `pragma Unreferenced (Outcome, Error_Msg)`.
- T3: On_Parse_Error / On_Command_Not_Found hooks get a fresh empty
  `Execution_Context` (only the command name) — no diagnostic, argv or
  command.

## SPEC (human A8)

1. Q11-a (refined by the human): a terminating `Short_Circuit` ALWAYS prints a
   diagnostic. The hook can set the message to display (reuse the existing
   context error-message channel, or add a dedicated
   `Set_Rejection_Message`; document which); when it set none, the framework
   prints a generic message naming the hook point ("a hook stopped the run at
   On_Pre_Parse"), through `I18n_Calls` (msgid with the point as a
   parameter). Same rule for `Error` without a message (W2-RA already prints a
   generic one — unify). Update the hooks test that asserted silence, the
   R1-era comment, and `llr_3_hooks` (.4 / .14) text.
2. Q11-b / T5: add `Total_Hook_Count (...) < Hks.Max_Total_Hooks` to every
   public registration contract (Execution and Root_Command, legacy and
   named), and expose the count functions the contracts need.
3. Q11-c: event points (On_Parse_Error, On_Command_Not_Found,
   On_Validation_Failure) and On_Finalize keep running every hook and keep
   the exit code; when the outcome is `Outcome_Error`, print a WARNING
   diagnostic naming the point and the hook's message (or a generic one).
   Document the rule in the hook LLRs.
4. T3: build the error-hook context from what failed: the command name, the
   resolved command when known, argv, and the diagnostic message (via the
   context's existing setters); document what an error hook can read.
5. Tests FIRST (fail on `509490b`, then pass), tagged with the llr_3_hooks
   ids: Short_Circuit with and without a hook message at each terminating
   point → the message / the generic one on stderr; 129th hook registration
   fails its contract (assert at the call); an event hook returning Error →
   warning printed, exit code unchanged, later hooks still run; an
   On_Parse_Error hook reads the failing diagnostic text and argv.

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RA-report.md`, section "## W2-RA2")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (hook_points, telemetry_hook green).
5. `tools/i18n_extract/scripts/regen_pot.sh --no-build` + `tools/lint_messages.sh`
   (new msgids); `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-ra-hooks` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the exit codes (78 / 4), the reservation policy, argv immutability
  (llr_3_hooks.10), or `Run_Core`'s exception handler / finalization (W2-RD2).
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or
  anything outside the repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test (rewriting the silent-Short_Circuit assertion
  to the new rule is expected and must be explained).
