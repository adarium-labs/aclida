# Remediation packet W2-RA — hook pipeline (C1, C4, C8, C9, C11)

Worker: codeur-pi, fresh context. Workspace
`~/.paseo/worktrees/17iq30tk/track2-w2-ra`, branch `track2/w2-ra-hooks`,
base `afccafe` (`track2/w1-integration` + W2 run state). ONE attempt: a gate
still red after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## GOAL

The hook pipeline does what `requirements/llr/llr_3_hooks.yaml` says: one
shared Hook_Context per point, legacy pre/post hooks merged into the named
points by priority, no priority scan, subcommand On_Initialize hooks run,
and the hook outcome (Continue / Short_Circuit / Error) is carried, never
inferred from a message.

## CONTEXT — findings (full text: `workflow/track2-review-campaign/W2-review-*.json`; summary `W2-triage.md` C1, C4, C8, C9, C11)

- C1 `libs/cli/src/aclida-cli-hooks.adb` ~119-123: `Hook_Ctx` declared
  inside the per-hook loop → each hook gets an empty context (llr_3_hooks.5).
- C4 `libs/cli/src/aclida-cli-execution.adb` ~434-454, ~481-498: legacy
  `Pre_Run_Hook` / `Post_Run_Hook` (`Engine.Pre_Hooks` / `Post_Hooks`,
  registered ~78-87) run AFTER the named On_Pre_Handler / On_Post_Handler
  hooks, outside their priority order; a Short_Circuit at On_Pre_Handler skips
  every legacy pre hook (llr_3_hooks.3, .11).
- C8 same file ~216, ~241-255 (and the middleware ordering): `while
  Current_Priority <= Max_Priority ... Current_Priority + 1` — scans every
  integer, overflows at `Natural'Last`.
- C9 `aclida-cli-commands-root_command.adb` ~5324-5327: the only On_Initialize
  dispatch uses `Root_Cmd.Root_Id` before resolution → subcommand-scoped
  On_Initialize hooks never run (llr_3_hooks.9: run them "only when that
  subcommand is resolved").
- C11 `execution.adb` ~445, ~489: `Short_Circuit := Aborted and then
  Error_Msg = Empty_String`; `hooks.adb` ~129-131 copies `Error_Msg` from the
  context → a `Hook_Error` without `Set_Error` is a Short_Circuit at the
  handler points (handler still runs, contrary to llr_3_hooks.14) and exits
  78/4 silently at the other points.

## SPEC

1. C11 first (the others build on it): `Hks.Execute_Hooks_At_Point` reports
   the actual outcome — replace / complement `Aborted : out Boolean` with an
   `Outcome : out Hook_Outcome` (`Continue`, `Short_Circuit`, `Error`) plus the
   message; every caller (root_command, execution) branches on the outcome. A
   hook `Error` without a context message gets a generic diagnostic naming the
   hook point ("hook rejected the run at On_Pre_Handler") so stderr is never
   empty on a rejection (R1 printing path, `Emit_Hook_Rejection`).
2. C1: one `Hook_Context` per `Execute_Hooks_At_Point` call, shared by every
   hook of that point, discarded when the point completes.
3. C4 + C8: legacy registrations become entries of the named-point registry
   (`On_Pre_Handler` / `On_Post_Handler`) at registration time, with their
   priority, through an adapter that keeps the legacy procedure profile; the
   separate `Run_Pre_Hooks` / `Run_Post_Hooks` loops go away. Ordering =
   stable sort by priority (ties: registration order) — no integer scan
   anywhere (middleware included: iterate registered entries in sorted
   order). Keep each legacy hook's documented stop rule if it differs, and
   say so in the report.
4. C9: after command resolution, fire On_Initialize for the hooks scoped to
   the resolved command (and only those — global and root-scoped hooks keep
   firing exactly once, before resolution). Document the order in the code
   and, if `llr_3_hooks.9` / `.10` text needs precision, amend through
   `engine/workflow/tasks/llr.md`.
5. Tests FIRST (fail on `afccafe`, then pass), in
   `libs/cli/tests/src/aclida_cli_hooks_tests.adb` (and captured-run tests for
   Run-level behavior), tagged with the llr_3_hooks ids:
   - two hooks at one point: the second reads what the first stored (C1);
   - legacy pre hook priority 0 + named On_Pre_Handler hook priority 100 →
     legacy runs first; a named Short_Circuit stops at its position (C4);
   - a hook registered at `Natural'Last` runs and nothing overflows; ordering
     with mixed priorities is stable (C8);
   - a subcommand-scoped On_Initialize hook runs when that subcommand is
     resolved, not otherwise; root/global ones run once (C9);
   - a hook returning `Hook_Error` without `Set_Error` at On_Pre_Handler →
     the handler does NOT run, exit = hook-rejection code, a diagnostic on
     stderr (C11).

## GATE (paste the tail of each into `workflow/track2-review-campaign/W2-RA-report.md`)

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` (the `hook_points` example must stay green).
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-ra-hooks` (Conventional Commits, no Co-Authored-By).
Report: per cluster reproduced (baseline failure) → fixed; API changes; any
changed test assertion with the reason; gate tails.

## DO NOT

- Merge, rebase, push, touch `main`, `requirements/conops.md`,
  `config/*_config.*`, lockfiles.
- Change hook-rejection exit codes (78 / 4) or the reservation policy; let
  hooks rewrite argv (llr_3_hooks.10); touch validation, help or `Run_Core`'s
  exception handler (other batches).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`,
  masking exception handlers, `Ada.Text_IO`.
- Delete, skip or weaken a test.
