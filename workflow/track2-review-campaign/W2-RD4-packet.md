# Remediation packet W2-RD4 — nested Run unsupported and detected; middleware Next per invocation (Q15 / A15)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-rd`,
branch `track2/w2-rd-run-core`, on top of `304aa01` (W2-RD3). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.
Requirements / ADR may be edited (A8), each change with a `meta.decision` citing Track 2 A15.

## GOAL

A nested `Run` (from a handler, hook or middleware, on any root) can never silently corrupt
the outer run: it is detected and fails cleanly and loudly. Within ONE run, nested middleware
chains work and a middleware calling `Next` twice never re-dispatches.

## CONTEXT

Read `workflow/track2-review-campaign/W2-RD-report.md` (W2-RD … RD3) and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q15, A15).
Full re-entrancy is impossible without an architecture change: a run writes parsed values
into the declaration objects (`Reset_Run_State (Root_Cmd)`) and mutates process-wide state
(`Current_Root`, `Diag.Clear_Reported`, `I18n.Activate`, `Run_Locations`,
`Run_Conversion_Failed`). RRD3-F2: the W2-RD3 `Run_State` snapshot / `Restore` is not
exception-safe. RRD3-F3: `Finished` (`libs/cli/src/aclida-cli-execution.adb` ~354-365) makes
a second `Next` a no-op only if the first reached the handler.

## SPEC (human A15: option B)

1. A process-wide "run in progress" flag set at the very start of `Run_With_Argv` and cleared
   on every exit; a nested `Run` (any overload, any root) does not touch any state and fails
   cleanly and loudly: an `internal-error` diagnostic ("nested Run is not supported") and a
   defined result — choose between a contract (`Pre => not Run_In_Progress`, callers prove)
   and a defined error exit (`Exit_Internal`); justify in the report; never silent.
2. Remove the W2-RD3 partial `Run_State` snapshot / `Restore` that this makes unnecessary
   (keep the W2-RD2 finalization guarantees and the double-guarded failure report).
3. Middleware: `Next` consumption per middleware invocation (the continuation a middleware
   received is consumed by its first call; a second call is a no-op) — correct even when a
   downstream middleware short-circuits; nested chains inside one run stay independent.
4. Requirements: amend / add the Root_Command LLR stating that nested `Run` is not supported
   and is detected (and how); keep `llr_1_cmd.17` for the chain; add a dated ADR note
   (choose the ADR that owns `Run` — grep docs/adr for Run / entry point, e.g. ADR-0013)
   recording the limitation and that full re-entrancy (per-run argument storage) is a
   post-release architecture item (history; dropped 2026-11-20, Track 2 remnants study § H Q1).
5. Tests FIRST (fail on `304aa01`, then pass): a handler calling `Run` → the inner call fails
   loudly, the outer run's values / finalization / last error intact; a hook and a middleware
   calling `Run` → same; outer middleware A calls `Next`, inner B short-circuits, A calls
   `Next` again → handler not run; existing nested-chain test still green. Replace W2-RD3's
   nested-run tests that asserted support with tests asserting the rejection (explain).

## GATE (tails into `workflow/track2-review-campaign/W2-RD-report.md`, section "## W2-RD4")

1. `cd libs/cli && alr build` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh`.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors.

Commit on `track2/w2-rd-run-core` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change the exception policy or the On_Finalize exactly-once guarantees; touch the hook
  outcome API, validation, help, prerequisites.
- Merge, rebase, push, touch `main`, `config/*_config.*`, lockfiles, or anything outside the
  repository (toolchains, `~/.local/share/alire`).
- `pragma Assume`, `Annotate ... Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`;
  a handler swallowing the original exception. Weaken a test without explaining the
  decision-driven rewrite.
