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

`prove_diff.sh cli`: "no new finding in cli". The proof is unchanged by the exception
policy: the catch lives in the Off bodies, and the new `Outcome_Callback_Raised` value
is only tested in unproved (Off) code.

## NEW: none

No finding is NEW. Nothing to classify by reachability.

## FIXED (24)

All 24 are in `libs/cli/src/aclida-cli-hooks.ads`:

| Count | Message | Cause that is gone |
|---|---|---|
| 12 | `equality on access types is not allowed in SPARK` (`Hooks_Equal`, the M2 errors of the layer 1 audit) | `Hook_Entry` stored access values. It now stores handles of private type, whose predefined equality GNATprove accepts. |
| 12 | `violation of aspect SPARK_Mode at line N` | Consequential: the same expression function, reported once per access-equality error. |

M2 (layer 1 `aclida-cli-hooks.ads:273-275`) is closed. M3 (`Chain_State`) and the T3-5
`Evaluate_All` finding are untouched and still reported.

## Cycles found and how they were broken

1. **Hooks <-> handle (design-time).** `Hook_Entry` stores a handle; a handle's profile
   names `Hook_Context` and `Hook_Result`, declared in `Aclida.CLI.Hooks`. Broken by moving
   the types into the leaf package `Aclida.CLI.Hook_Types`. `Aclida.CLI.Hooks` renames it as
   `Hook_Types`. GNAT never reported a cycle.
2. **Premature use.** Each handle type is in its own package, so the vector instance in
   `Hooks` never sees a handle before its full view (ADR-0042 § 5). Not hit.

## Exception policy of hooks: decided (human, 2026-11-05)

ADR-0042 § 3 applies to hooks. Each dispatch body (`Invoke`, `Run`) catches the exception.
The outcome is `Outcome_Callback_Raised`, with the exception name and message. It covers
every kind: named hooks, legacy pre and post hooks, `On_Finalize`, and error hooks.
The run reports `callback-error` (exit code 3, `Exit_Internal`), and no exception leaves
`Run` for a hook failure. The message keeps the exception text.

### Ordering rule (first failure wins)

- A raising hook makes a run that would otherwise exit 0 exit 3 (a finalizer after a
  successful handler, a pre or post hook, `On_Initialize`, `On_Pre_Parse`, and so on).
- A run that already failed keeps its exit code. This covers a parse or validation error
  and a handler error, and a hook that rejected. The hook failure is still printed on
  standard error.

Implementation: `Report_Raised_Hook` prints the diagnostic and sets `Current_Run.Hook_Raised`.
`Run_With_Argv` overrides the code to `Exit_Internal` only when `Hook_Raised` is set and
the code from `Run_Core` is 0. The sites that cannot continue (lifecycle points before the
handler) return `Exit_Internal` directly. A raising `On_Pre_Handler` or `On_Post_Handler`
hook goes through the existing `Exec_Callback_Error` path.

The alternative "the hook failure always wins" was not chosen: it would hide the first
error of a run, and the parse and validation paths already print it before hooks run.

## Gate

| Gate | Result |
|---|---|
| `alr build` (libs/cli) | exit 0, zero messages |
| `alr build --release` (libs/cli) | exit 0, zero messages |
| Tests, standard | 2344 run, 2344 successful, 0 failed assertions, 0 unexpected errors (3 new hook tests) |
| `run-all-backends.sh uxstring wide_wide_string` | uxstring 2344/2344, wide_wide_string 2344/2344, exit 0 |
| `tools/run_e2e.sh` | **not run**: blocked by the shell allowlist (`run_e2e.sh`) |
| hook examples (`hook_points`, `showcase_app`, `telemetry_hook`) built directly | exit 0 each |
| `tools/format_code.sh` | **not run**: blocked by the shell allowlist (`format_code.sh`) |
| `regen_pot.sh --check` | up to date after regeneration; one new msgid (`the hook at {0} raised the exception '{1}': {2}`), no msgid removed |
| `make migration-check` | exit 0, violations 0, lost 0 |
| `make trace-check` | exit 0 |
| `make validate-reqs` | exit 0, 52 files, 0 errors, 0 warnings |
| `tools/prove.sh cli -- -k` | exit 1 (expected: `libs/cli` does not pass GNATprove yet, KI-039) |
| `tools/prove_diff.sh cli` | baseline 136 (92 errors, 44 unproved); now 112 (68 errors, 44 unproved); FIXED 24; NEW 0 |
