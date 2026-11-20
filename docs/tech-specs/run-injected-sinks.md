# Tech Spec — Run with Injected Output Sinks (FUNC-CMD-022, KI-010 layer 2)

Status: Draft (2026-09-29, session S2). Requirement FUNC-CMD-022 (Draft).

## Decision (maintainer, 2026-09-29)

`Run` overload scoped to one call. No setter on `Root_Command`, no output
context record.

```ada
function Run
  (Root_Cmd : Root_Command_Access;
   Argv     : Aclida.Containers.String_Vectors.Vector;
   Stdout   : aliased in out Aclida.Terminal.Terminal;
   Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code;
```

`aliased`: `Aclida.Terminal.Terminal` is an untagged limited record, so the
body can only reference the caller's object for the duration of the call
through an explicitly aliased parameter (RM 6.1(23/3)); the caller declares
`Out : aliased Term.Terminal := Term.Open (Term.Capture, Term.Never);`.
Rejected: GNAT `'Unrestricted_Access` (non-portable), making `Terminal`
tagged (changes a sibling crate for one caller).

## Body

* The two package-level sinks become `Default_Stdout_Sink` /
  `Default_Stderr_Sink : aliased Term.Terminal` (opened at elaboration, as
  today).
* `Active_Stdout` / `Active_Stderr : Terminal_Ptr` (`access all
  Term.Terminal`) point to them; every emission site writes through
  `Active_Stdout.all` / `Active_Stderr.all` (about 60 sites, all in
  `aclida-cli-commands-root_command.adb`; no other unit writes).
* The new overload saves both pointers, points them at the actuals
  (`'Unchecked_Access`; the pointers never outlive the call), calls
  `Run_With_Argv`, and restores the saved pointers on return and in an
  `others` handler that re-raises. Saving (not resetting to the defaults)
  keeps sequential calls correct.

> **Amendment (2026-11-20, Track 2 remnants study § H Q1).** The original
> wording said the save/restore "keeps nested runs correct". That is
> withdrawn: a nested public `Run` is rejected permanently (llr_1_cmd.18,
> ADR-0013), so the save/restore protects sequential calls only (a call that
> raises, then a later call on the same process). Every public `Run`
> overload, this one included, tests `Nested_Run_Rejected`
> (`libs/cli/src/aclida-cli-commands-root_command.adb`, gate at about
> line 646, called first in each overload) before it saves or swaps
> `Active_Stdout` / `Active_Stderr`, so a nested call never installs its
> sinks and the outer run's sinks stay in place. Full re-entrancy is
> dropped.

## Framework survey

* clap: `Command::try_get_matches_from` returns an `Error` whose `render()`
  the caller prints; tests read the rendered `StyledStr` — output is a value,
  not a stream.
* click: `CliRunner.invoke` swaps `sys.stdout` / `sys.stderr` for the call
  (per-call scope, restored in `finally`) — the shape chosen here.
* cobra: `cmd.SetOut` / `SetErr` setters on the command (persistent state).
* picocli: `CommandLine.setOut` / `setErr` (persistent state).

## Test support (tests only)

`Aclida_Integration_Support` (libs/cli/tests/src):

* `Run_Captured (Root, Argv) return Captured_Run` — two `Capture` sinks
  opened with `Color => Never`; returns `Code`, `Stdout`, `Stderr`.
* Environment: `Set_Env`, `Clear_Env` record the previous state;
  `Restore_Env` puts every recorded variable back (call from `Tear_Down`).
* Scratch directory: `Make_Scratch_Dir` (unique directory under `TMPDIR`
  or `/tmp`), `Remove_Scratch_Dir`; `Use_Scratch_Home (Dir)` sets `HOME` and
  clears `XDG_DATA_HOME` / `XDG_CONFIG_HOME`.

## Risks

* Help text colour is decided by the help builder from Termicap, not by the
  sink (ADR-0019 migration not finished): with `FORCE_COLOR` set in the test
  environment, captured help contains ANSI. Integration tests that compare
  help text set `NO_COLOR` and clear `FORCE_COLOR` / `CLICOLOR_FORCE`
  through the environment helpers.
* `completion --install` writes the script with `Ada.Text_IO.Put`; scripts
  are ASCII today, so the KI-021 double encoding does not apply.
