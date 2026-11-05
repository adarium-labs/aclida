# T3-3 layer 2 (ADR-0042, hooks carried in opaque handles): audit of the NEW findings

Scope: `tools/prove_diff.sh cli` after `tools/prove.sh cli -- -k` on the hook handle
design (`Hook_Handle`, `Legacy_Pre_Hook_Handle`, `Legacy_Post_Hook_Handle`, each with a
`.Callbacks` child whose body is `SPARK_Mode => Off` and whose contract is
`Global => (In_Out => User_Code.World)`). Baseline: `tools/proof_baseline/cli.txt`
at main (b082ac9), **not updated**.

## Numbers (both counting methods)

| | errors only | all findings (errors + medium/unproved checks) |
|---|---|---|
| in baseline | 92 | 136 |
| now | 68 | 112 |
| FIXED vs baseline | 24 | 24 |
| NEW vs baseline | 0 | 0 |
| kept from baseline | 68 | 112 |

Consistency: 68 kept + 24 FIXED = 92 baseline; 112 kept + 24 FIXED = 136 baseline.
Unproved checks: 44 before, 44 now.

`prove_diff.sh cli`: "no new finding in cli". Measured on the formatted tree (after
`tools/format_code.sh`), the same numbers as before the P1 fixes.

## NEW: none

No finding is NEW. Nothing to classify by reachability.

## FIXED (24)

All 24 are in `libs/cli/src/aclida-cli-hooks.ads`: 12 `equality on access types is not
allowed in SPARK` (`Hooks_Equal`, the M2 errors of layer 1, closed by the handle fields)
and 12 consequential `violation of aspect SPARK_Mode at line N`.

M3 (`Chain_State`) and the T3-5 `Evaluate_All` finding are untouched and still reported.

## Cycles found and how they were broken

1. **Hooks <-> handle (design-time).** `Hook_Entry` stores a handle; a handle's profile
   names `Hook_Context` and `Hook_Result`, declared in `Aclida.CLI.Hooks`. Broken by the
   leaf package `Aclida.CLI.Hook_Types`. GNAT never reported a cycle.
2. **Premature use.** Each handle type is in its own package (ADR-0042 § 5). Not hit.

## Exception policy of hooks (human decision 2026-11-05, ADR-0042 § 3 applied to hooks)

A raising hook (named, legacy pre and post, `On_Finalize`, error hooks) is caught in the
Off dispatch bodies (`Invoke`, legacy `Run`). The outcome carries the exception name and
message. The run prints `callback-error` on stderr, and no exception leaves `Run` for a
hook failure.

### Ordering rule (first failure wins), as implemented

- A raising hook turns a run that would otherwise exit 0 into exit 3. This includes a
  raising `On_Finalize` on an early-success path (`--help`, `--version`): the flag is read
  after finalization (P1-a).
- A run that already failed keeps its exit code, whether it failed by parse or validation,
  by a handler error, or by a rejecting hook. The hook failure is still printed (P1-b).
- A post-handler hook that raises after the handler failed: the handler's code is returned,
  and the hook exception travels in the result: `Execution_Result` carries the non-variant
  components `Hook_Raised` / `Hook_Message` (default: none), set only on the
  handler-error and middleware-error results. `Run_Core` reports it right after
  `Execute_Command`, before the finalizers and before any diagnostic-driven return, so a
  handler that reported a diagnostic still gets the hook failure on stderr. The former
  context metadata channel (`raised-hook-message`) is gone: a user handler can no longer
  spoof it, and a full metadata table can no longer drop it.
- A post-handler hook that raises after a handler that succeeded with effective exit code 0
  and no error: `Exec_Callback_Error`, exit 3. "Succeeded" means no error AND exit code 0:
  a handler that only called `Set_Exit_Code (4)` keeps 4 (the result is `Exec_Success` with
  code 4 and the `Hook_*` components set; the exception is still reported).
- A hook that raises has its effects on the run's outcome discarded: `Invoke_Hook_Entry`
  (the single dispatch seam for named, legacy pre, legacy post, `On_Finalize` and error
  hooks) snapshots `Context.State` (phase, error message, exit code, should-exit) before the
  hook and restores it when the hook raised. So a hook that calls `Set_Exit_Code` or
  `Set_Error` and then raises cannot replace the handler's code; the decision of "was the
  run successful" is taken on the pre-hook state. A hook that does not raise keeps its
  effects (llr_3_hooks.18).
- The same dispatch seam also snapshots the reported-diagnostics list (`Diagnostics.Reported`)
  and puts it back with `Diagnostics.Restore_Reported` when the hook raised, because
  `Ctx.Report` appends to it and `Clear_Reported` is public: a hook that reports and then
  raises, or clears the list and then raises, leaves the run's reports as they were. The
  restore is total (no precondition a hook could falsify). That list is pre-existing package
  state (F1), not added by layer 2.
- Public mutators a hook can call that the snapshot does NOT cover, by design: `Set_Metadata`,
  `Add_Option`, `Add_Unknown_Parameter`, `Set_Command_Name` (context data, not the run's
  outcome) and the `Prerequisites` component of the context. None of them feeds the exit
  code or the diagnostic list, so a raise leaves them as the hook set them. Output already
  written to the sinks cannot be taken back.
- Audit of the other "did the run succeed" decisions: `Run_With_Argv` overrides only when the
  effective code is `Exit_Success`; `On_Finalize` raises set the same per-run flag and go
  through that override; legacy post hooks run at the same named point; a pre-handler hook
  that raises stops the run before the handler (exit 3, nothing earlier to keep).

## P1-c: per-run state, not package state

The raised flag is no longer package state. `Run_With_Argv` owns a local
`Hook_Raised : aliased Boolean`. It is passed to `Run_Core` as an access parameter
(`Run_Core` is a function, so it cannot take `in out`), and to `Report_Raised_Hook`.
Writes happen through `Raised.all := True`. No package-level variable was added.

### Inventory of package state touched by the hook paths (follow-up F1)

| Package state | Pre-existing? | Hook paths |
|---|---|---|
| `Current_Run : Run_State` (`aclida-cli-commands-root_command.adb`) | **Pre-existing** (hook bookkeeping since FUNC-HOOK-006 / KI-025) | Yes, still. `Report_Raised_Hook` reaches it through `Emit_Diagnostic` (`Completed` reads `Argv` and `Path`; an Error sets `Last_Error`). `Run_Core` hook sites read and set `Initialized`; `Finalize_Run` reads and sets `Finalized`, `Initialized`, `Skip_Finalize`, `Finalize_Cmd_Id`, `Last_Error`. |
| `Run_In_Progress` | Pre-existing (A15) | No hook path reads it. |
| `Active_Stdout` / `Active_Stderr` | Pre-existing (sinks) | `Emit_Diagnostic` writes to the active stderr. |

This change adds no package state, and no hook path reads or writes the removed field: the
raised flag is now the run's own local. The pre-existing `Current_Run` accesses are listed
here as F1 for the package-state inventory; they are not changed by this commit.

## Gate

| Gate | Result |
|---|---|
| `alr build` (libs/cli) | exit 0, zero messages |
| `alr build --release` (libs/cli) | exit 0, zero messages |
| Tests, standard | 2346 run, 2346 successful, 0 failed assertions, 0 unexpected errors |
| `run-all-backends.sh uxstring wide_wide_string` | uxstring 2346/2346, wide_wide_string 2346/2346, exit 0 |
| `tools/run_e2e.sh` | exit 0, 33 scenarios ok |
| `tools/format_code.sh` | exit 0 (four files reformatted; rebuilt and re-tested afterwards) |
| `regen_pot.sh --check` | up to date (reference lines only; no msgid changed) |
| `make migration-check` | exit 0, violations 0, lost 0 |
| `make trace-check` | exit 0 |
| `make validate-reqs` | exit 0, 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` | exit 1 (expected: `libs/cli` does not pass GNATprove yet, KI-039) |
| `tools/prove_diff.sh cli` | baseline 136 (92 errors, 44 unproved); now 112 (68 errors, 44 unproved); FIXED 24; NEW 0 |
