# Remediation packet W2-RI2 — exit code tied to the execution status (Q21 / A21)

Worker: codeur-pi, fresh context. Workspace `~/.paseo/worktrees/17iq30tk/track2-w2-ri`,
branch `track2/w2-ri-outcomes`, on top of `b2eb0fa` (W2-RI). ONE attempt: a gate still red
after 3 local fix tries = STOP and report.

Ada conventions (gitignored, main checkout only, read-only):
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-style-guide.md`,
`/Users/heziode/workspaces/Ada/aclida-next/.opencode/ada-lessons-learned.md`.

## CONTEXT

`workflow/track2-review-campaign/W2-RI-report.md` and
`git show track2/w2-review:workflow/track2-review-campaign/questions.md` (Q21, A21).
Finding W2-RI-R1 (P1): `Execution_Result` (`libs/cli/src/aclida-cli-execution.ads` ~284-320)
carries an always-present public `Requested_Code : Requested_Exit_Code (Present : Boolean)`
and `Has_Exit_Code` is `Requested_Code.Present`, so a client aggregate can build
`Exec_No_Handler` with a code or `Exec_Success` without one, and `Exit_Code_Of` accepts it.

## SPEC (human A21: option A)

1. The exit code is a component of the VARIANT PART of `Execution_Result`, present exactly for
   the code-bearing statuses — `Exec_Success`, `Exec_Prerequisite_Error`, `Exec_Pre_Hook_Error`,
   `Exec_Handler_Error`, `Exec_Middleware_Error`, `Exec_Post_Hook_Error` — and absent for
   `Exec_No_Handler`, `Exec_Pre_Hook_Rejected`, `Exec_Post_Hook_Rejected`. `Error_Msg` stays on
   every failure status. Use a structure Ada accepts without warnings (e.g. distinct component
   names per variant with `Exit_Code_Of` reading the right one, or a nested variant part on
   `Status`); keep the defaulted discriminant (mutable objects in the engine).
2. Remove `Requested_Exit_Code`. `Has_Exit_Code (Result)` is an expression function of
   `Result.Status` only (a static subtype / membership); `Exit_Code_Of` keeps
   `Pre => Has_Exit_Code (Result)`.
3. Every construction site in the engine and tests compiles against the new shape; every
   observable exit code stays identical (same `Run_Core` mapping — show it unchanged).
4. Tests FIRST: a test that `Has_Exit_Code` is False for the three non-code statuses and True
   for the six others, independently of how the value was built (it cannot be built otherwise
   — say so); existing W2-RI tests stay green. Update `llr_1_cmd.19` text if it describes the
   holder, and the `docs/features.md` migration note (`meta.decision` cites Track 2 A21).

## GATE (tails into `workflow/track2-review-campaign/W2-RI-report.md`, section "## W2-RI2")

1. `cd libs/cli && alr build` and `alr build --release` — zero compiler messages.
2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests` — 0 failures.
3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`.
4. `TERM=dumb tools/run_e2e.sh` — no golden change.
5. `gmake validate-reqs` and `gmake trace-check` — 0 errors; `tools/prove.sh cli` — error set
   identical to W2-RI's (no new unproved check).

Commit on `track2/w2-ri-outcomes` (Conventional Commits, no Co-Authored-By).

## DO NOT

- Change any observable exit code or message, the prerequisite result, N6 equality, hooks,
  finalization, help.
- Merge, rebase, push, touch `main`, `track2/w2-integration`, other branches,
  `config/*_config.*`, lockfiles, or anything outside the repository.
- `pragma Assume`, suppressed checks, `Warnings (Off)`, `Ada.Text_IO`; weaken a test.
