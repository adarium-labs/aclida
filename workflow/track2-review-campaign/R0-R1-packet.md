# Remediation packet R0 + R1 — hook rejection exit status, silent hook errors

Batch: pre-loaded (Track 2 plan.md, R0 + R1). Worker: codeur-pi, fresh
context. Workspace: `~/.paseo/worktrees/17iq30tk/track2-r0-r1-hooks`
(branch `track2/r0-r1-hooks`, base `193bce1`). One attempt; a red gate you
cannot turn green after 3 local fix tries = STOP and report, never loop.

## GOAL

R0 — Every hook rejection that ends the run exits with ONE declared
hook-rejection status, distinct from the usage-error status, at all SIX
points; the requirement is promoted from the backlog and the status is
declared (help + man page).
R1 — The message of a hook `Error` is no longer dropped: it is printed on
stderr at the four parse/validation hook points.

## CONTEXT

Requirement (verbatim, `requirements/backlog/llr/llr_3_hooks_backlog.yaml`
key 2, status approved): "When a hook rejection ends the run, the framework
shall end the run with a declared hook-rejection exit status that is distinct
from the usage-error status and drawn from the sysexits(3) vocabulary
(EX_CONFIG or EX_SOFTWARE class)." Applies at: On_Initialize (Error);
On_Pre_Parse, On_Post_Parse, On_Validation_Success (Short_Circuit or Error);
On_Pre_Handler, On_Post_Handler (Error). Declared like every exit status, so
it shows in the help exit-status section and the man page (llr_7_exit_codes).

Orchestrator ruling on the exact code (human may override at the gate):
- `Style_Sysexits` installed → **78 (EX_CONFIG)** — 70 (EX_SOFTWARE) is
  already "Internal software error", so EX_CONFIG keeps it distinct.
- otherwise → new constant `Aclida.Defaults.Exit_Hook_Rejected : constant
  Exit_Code := 4;` and `Style_Plain` declares it
  (`Install_Style_Entry (Cmd, Aclida.Defaults.Exit_Hook_Rejected,
  To_String_Type ("Rejected by a hook"))`).
- Mirror `Usage_Code` with a `Hook_Rejection_Code (Root)` helper (returns 78
  when the sysexits bundle entry 78 is From_Style, else Exit_Hook_Rejected).
  Re-export the constant in `Aclida.CLI.Commands.Root_Command` next to
  `Exit_Usage_Error` (root_command.ads:128-131).

Code sites today (baseline 193bce1):
- `libs/cli/src/aclida-cli-commands-root_command.adb` ~5246 (On_Initialize),
  ~5262 (On_Pre_Parse), ~5712 (On_Post_Parse), On_Validation_Success after
  ~6172: each `return Usage_Code (Root_Cmd);` on a hook abort → the hook code.
  Do NOT touch the other `Usage_Code` returns (real usage errors, ~5399,
  ~5443, ~5562, ~5784, ~5851, ~6162).
- `libs/cli/src/aclida-cli-execution.adb` ~446 (On_Pre_Handler) and ~491
  (On_Post_Handler): `Exit_Code => 1` on a hook Error. The Execution engine has
  no Root: carry the code in (e.g. the caller in root_command maps
  `Exec_Pre_Hook_Error` / `Exec_Post_Hook_Error` to `Hook_Rejection_Code`),
  keep the `Ctx.Has_Error` → `Ctx.Get_Exit_Code` path (handler-set errors) as is.
- Short_Circuit vs Error is distinguished by `Error_Msg = Empty_String` after
  `Hks.Execute_Hooks_At_Point` (execution.adb ~445).
- R1: at the four parse/validation points, when `Aborted` and `Error_Msg /=
  Empty_String`, print the message on stderr through the SAME diagnostics
  path root_command uses for its other errors (find how a parse error is
  rendered near ~5390-5400 and reuse it; never `Ada.Text_IO`, ADR-0019). Check
  whether the handler points already surface `Error_Msg`; if not, do the same.
  A Short_Circuit (empty message) prints nothing.

Requirement side (follow `engine/workflow/tasks/llr.md`):
- Move backlog key 2 into `requirements/llr/llr_3_hooks.yaml` as the next key,
  status `implemented`, keep parent/verification/implemented_by, drop the
  "queued for Track 2" status_note, add a `decision` line citing A3(b) and the
  78/4 ruling. Removal from the backlog follows the accepted renumbering rule
  (later keys of that file shift down; engine rejects gaps).
- Update every reference to `llr_3_hooks_backlog.2` (llr_3_hooks.4, .10, .12
  and any other hit of `grep -rn llr_3_hooks_backlog.2 requirements docs libs`)
  to the new id.
- `llr_7_exit_codes.yaml`: if a statement enumerates the plain bundle
  (0/1/2/3), add 4 "Rejected by a hook".
- Never touch `requirements/conops.md` (signed digest).

Code side (follow `engine/workflow/tasks/implementation.md`), tests:
- AUnit tests (libs/cli/tests/src, the existing hooks test package) tagged
  `--@covers llr_3_hooks.<new>`: one per point family (Initialize, Pre_Parse,
  Post_Parse, Validation_Success, Pre_Handler, Post_Handler) asserting the
  plain code 4, one asserting 78 under Style_Sysexits, one asserting a
  Short_Circuit at On_Pre_Handler still proceeds (unchanged), one asserting
  the Error message reaches stderr (R1) and that Short_Circuit prints nothing.
- Update existing tests/goldens that asserted the usage code or 1 for a hook
  rejection, and help/man/e2e goldens that list the plain bundle. Every
  changed assertion must be explained in the report (no silent weakening).

## GATE (all green, run from the worktree; paste the tail of each)

1. `cd libs/cli && alr build` — zero compiler messages (-gnatwe).
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`
   (stderr message path touches strings).
4. `tools/run_e2e.sh` (standard).
5. `gmake validate-reqs` and `gmake trace-check` (repo root) — 0 errors.
6. `gmake check-workflow`.

Commit on `track2/r0-r1-hooks` (Conventional Commits, two commits: `feat(hooks)`
for R0, `fix(hooks)` for R1; no Co-Authored-By line). Write the report to
`workflow/track2-review-campaign/R0-R1-report.md`: files changed, the new
requirement id, the old→new id map, every changed test assertion with reason,
gate outputs.

## DO NOT

- Merge, rebase or push; touch `main`.
- Edit `requirements/conops.md`, `config/*_config.*`, Alire lockfiles.
- Use `pragma Assume`, `Annotate ... Assume`, suppress checks, or
  `pragma Warnings (Off)`.
- Use `Ada.Text_IO` in libs/cli.
- Delete or skip a test to make the gate pass.
- Change the On_Pre_Parse argv semantics (llr_3_hooks.10 — hooks never
  rewrite argv).
- Retry silently: after 3 failed local fixes of the same gate, stop and report.
