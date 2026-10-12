# R2-T3 — real carriers for llr_9_val.8 (static default application)

Worker: R2-T3, branch `track2/r2-t3`, on top of the integration head `0c20476`.
Tests only; **no library change is committed**.

## Why

After R2 / R2c-H the honest retags left `llr_9_val.8` with no carrier: every
previous `--@covers` citation only read the *stored* default or rendered it in
help, never exercised the default-application branch of `Run`:

| Old carrier | What it actually did |
|---|---|
| `aclida_types_constrained_*_tests` constructor-state routines | read `Get_Default_Value` / `Get_Default_Value_As_String` from the declaration |
| `aclida_arguments_tests.adb:157` (`Test_Get_Default_Value`) | read the stored default |
| `aclida_help_tests` `Test_Default_Value_Preserves_Non_Latin1` | rendered the default in help only |

Clause: `requirements/llr/llr_9_val.yaml`, statement **8** — *"The framework
shall support static default values for options and arguments, applied when the
user does not provide an explicit value."*

## What was added

New suite `libs/cli/tests/src/aclida_static_default_value_tests.{ads,adb}`,
registered in `aclida_cli_tests.adb` (one `with` + one `Add_Test`).

All six routines drive the full public pipeline: a `Root_Command` built with
`Root.New_Root_Command (Handler => Read_Defaults_Handler'Access)`, executed
with `Root.Run` through `Aclida_Integration_Support.Run_Captured`, and the
handler reads each value **through the captured handle only**
(`Is_Set` + typed `Get_Value`, plus `Args.Get_Value_Source`), never through a
context name/index lookup (ADR-0015).

| # | Routine | Clause | Mutation it must catch | Result on current code |
|---|---|---|---|---|
| 1 | `Test_Option_Default_Applied` (string option `--output` default `"dflt"`, absent) | `llr_9_val.8` | "the default is never applied" → `Option_Set` stays False | PASS (value `dflt`, source `Default`) |
| 2 | `Test_Option_Explicit_Beats_Default` (`--output explicit`) | `llr_9_val.8` | "the default overrides the explicit value" → reads `dflt` | PASS (value `explicit`, source `CLI`) |
| 3 | `Test_Positional_Default_Applied` (positional `input`, arity `Optional`, default `"stdin"`, absent) | `llr_9_val.8` | "the default is never applied" | PASS (value `stdin`) |
| 4 | `Test_Positional_Explicit_Beats_Default` (`file.txt`) | `llr_9_val.8` | "the default overrides the explicit value" | PASS (value `file.txt`) |
| 5 | `Test_Integer_Option_Default_Applied` (typed `Port_Number` option `--port` default `8080`, absent) | `llr_9_val.8` | "the default is never applied" | PASS (value `8080`) |
| 6 | `Test_Integer_Option_Explicit_Beats_Default` (`--port 9090`) | `llr_9_val.8` | "the default overrides the explicit value" | PASS (value `9090`) |

No CODE DEFECT: all six pass on the unmodified tree.

## Mutation runs (library branch disabled, then reverted — nothing committed)

**Mutation 1 — "the default is never applied":** the two application loops at
the end of `Apply_Defaults` in
`libs/cli/src/aclida-cli-commands-root_command.adb` were commented out, so no
declared default ever re-enters the coercion path.

- build: exit 0.
- test binary: 2148 run / 2133 successful / 15 failed assertions.
- new carriers: routines **1, 3, 5** FAIL
  (`aclida_static_default_value_tests.adb:165`, `:225`, `:280`), routines
  2, 4, 6 stay OK. The mutation is caught.

**Mutation 2 — "the default overrides the explicit value":** in `Apply`
(`Apply_Defaults`), the `Get_Value_Source (Entity) = Unset` guard was dropped
and the entity was `Reset` before the default was added, so any bound value is
discarded and re-written from the declaration.

- build: exit 0.
- test binary: 2148 run / 2121 successful / 27 failed assertions.
- new carriers: routines **2, 4, 6** FAIL (explicit value replaced by the
  default), routines 1, 3, 5 stay OK. The mutation is caught.

Both mutations were reverted with `git checkout --`; `git diff --stat --
libs/cli/src/` is empty.

## Gate

| Step | Result |
|---|---|
| `cd libs/cli/tests && alr build` | exit 0 |
| `gmake test` | 0 failures — cli 2148, docgen 311, style 182, reflow 87, common 90, aclida_terminal 28 |
| `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string` | exit 0 — `ok uxstring`, `ok wide_wide_string` (incl. the context/help/regex probes) |
| `gmake trace-check` | only the three expected errors remain: `llr_17_env.21`, `llr_17_env.24`, `llr_20_shell.32`. **`llr_9_val.8` is covered.** (52 files: 3 errors, 0 warnings) |
| `gmake format && git diff --exit-code` | clean after commit: `gnatformat` is idempotent, no drift |
| baseline `git diff --stat -- libs/cli/src/` | empty (no library change) |
