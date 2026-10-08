# W2-RA report — hook pipeline (C1, C4, C8, C9, C11)

Branch `track2/w2-ra-hooks`, base `afccafe`. Tests written first against the
unmodified code, then the fix. One commit, no Co-Authored-By.

## Baseline reproduction (tests only, unmodified code)

New tests live in `libs/cli/tests/src/aclida_cli_hooks_tests.adb`, tagged with
the `llr_3_hooks` ids. Baseline run:

```
Total Tests Run:   1987
Successful Tests:  1980
Failed Assertions: 6
Unexpected Errors: 1
```

Per cluster:

| Cluster | Test (baseline result) |
|---|---|
| C1 | `Test_Hook_Context_Shared_Per_Point` FAIL — reader saw the recreated empty context |
| C4 | `Test_Legacy_And_Named_Hooks_Compose_By_Priority` FAIL — got `p100,legacy0,handler` |
| C4 | `Test_Named_Short_Circuit_Stops_Merged_Chain` FAIL — got `handler` (legacy pre skipped) |
| C8 | `Test_Mixed_Priorities_Stable` FAIL — got `p10,p100,legacy0,handler` |
| C8 | `Test_Natural_Last_Priority_Does_Not_Overflow` ERROR — `CONSTRAINT_ERROR aclida-cli-execution.adb:216 overflow check failed` |
| C9 | `Test_Subcommand_On_Initialize_Scope` FAIL — subcommand hook count 0 |
| C11 | `Test_Hook_Error_Without_Message_Rejects_Run` FAIL — the handler ran (Error read as Short_Circuit) |

## Fixes per cluster

### C11 — outcome is carried, never inferred (first)

- New public `Aclida.CLI.Hooks.Hook_Outcome` (`Outcome_Continue`,
  `Outcome_Short_Circuit`, `Outcome_Error`).
- `Execute_Hooks_At_Point` replaced `Aborted : out Boolean` with
  `Outcome : out Hook_Outcome` (message parameter kept). Category logic sets
  the outcome from the hook result; every caller branches on it.
- A `Hook_Error` with no `Set_Error` now gets a generic diagnostic built in
  `Hooks` (`"hook rejected the run at <point>"`), so `Error_Msg` is non-empty
  exactly when `Outcome = Outcome_Error`; `Emit_Hook_Rejection` and the
  `Exec_*_Rejected` render path always print something.
- `Hook_Result`'s `Hook_Short_Circuit` comment was corrected to the per-point
  consequence of `llr_3_hooks.4` (review F7).

### C1 — one Hook_Context per point

`Execute_Hooks_At_Point` now creates one `Hook_Context` per call (outside the
per-entry loop) and passes it to every hook of the point; it leaves scope when
the point completes (`llr_3_hooks.5`).

### C4 + C8 — one merged, sorted registry, no integer scan

- Legacy types are now the `Hooks` access types
  (`Legacy_Pre_Run_Hook` / `Legacy_Post_Run_Hook`); `Execution` keeps
  `Pre_Run_Hook` / `Post_Run_Hook` as subtypes, so the public registration API
  is unchanged.
- `Register_Pre_Hook` / `Register_Global_Pre_Hook` append an `On_Pre_Handler`
  entry; `Register_Post_Hook` / `Register_Global_Post_Hook` append an
  `On_Post_Handler` entry. `Hook_Entry` gained `Legacy_Pre` / `Legacy_Post`
  fields (null for named hooks).
- The separate `Pre_Hooks` / `Post_Hooks` vectors and the
  `Run_Pre_Hooks` / `Run_Post_Hooks` loops were deleted. One
  `(priority ASC, global before per-command, registration order)` insertion
  rule now orders named and legacy hooks together.
- Middleware ordering was the same numeric scan; `Register_Middleware`
  now keeps its registry sorted at registration and
  `Get_Middleware_At_Position` iterates it in index order. No
  `Current_Priority + 1` remains anywhere; `Natural'Last` runs without
  overflow.
- Legacy stop rule kept and documented in the code: a legacy **pre** hook
  stops the point when it sets an error or requests an exit (the old
  `Run_Pre_Hooks` rule) — the adapter returns `Hook_Short_Circuit`, and the
  engine's `Has_Error` / `Should_Exit` checks still classify it as
  `Exec_Pre_Hook_Error` / `Exec_Success`, so legacy semantics are unchanged.
  A legacy **post** hook always continues (the old `Run_Post_Hooks` ran every
  entry).

### C9 — subcommand On_Initialize

After command resolution, when `Resolved_Cmd_Id /= Root_Id`, the engine fires
`On_Initialize` with `Command_Id => Resolved_Cmd_Id` and the new
`Exact_Command_Scope` (matches that command only, excludes global and every
other command). Global and root-scoped hooks still fire exactly once before
resolution (`llr_3_hooks.9`). The dispatch is documented in the code. Scope is
the resolved **leaf**; a hook registered on an intermediate ancestor of a
nested path is not fired (the requirement's "resolved subcommand" is read as
the resolved command).

## API changes

`Aclida.CLI.Hooks`:

- new `Hook_Outcome`, `Hook_Scope`, `Legacy_Pre_Run_Hook`,
  `Legacy_Post_Run_Hook`;
- `Hook_Entry` gained `Legacy_Pre` / `Legacy_Post` (default null);
- new `Register_Legacy_Pre_Hook_In_Vector` /
  `Register_Legacy_Post_Hook_In_Vector`;
- `Execute_Hooks_At_Point` signature: `Outcome : out Hook_Outcome` instead of
  `Aborted : out Boolean`, plus the defaulted `Scope : Hook_Scope`.

`Aclida.CLI.Execution`:

- `Pre_Run_Hook` / `Post_Run_Hook` are now subtypes of the `Hooks` legacy
  access types (was: independent access types);
- removed `Pre_Hook_Entry`/`Pre_Hook_Vectors`/`Pre_Hook_Vector` and the
  `Post_*` counterparts;
- `Execution_Engine` lost its `Pre_Hooks` / `Post_Hooks` components;
- `Pre_Hook_Count` / `Post_Hook_Count` now count the mapped named points;
- `Execute_Hooks_At_Point` wrapper follows the new Hooks signature;
- private `Run_Pre_Hooks` / `Run_Post_Hooks` removed.

`docs/tech-specs/hook-points.md` §4.1/§4.2 updated to the new signature and
legacy mapping.

## Changed test assertions (with reason)

- Six existing unit tests that called `Hks.Execute_Hooks_At_Point` were
  mechanically migrated from `Aborted : Boolean` to
  `Outcome : Hks.Hook_Outcome`, and their assertions translated:
  `not Aborted` → `Outcome = Hks.Outcome_Continue`,
  `Aborted` → `Outcome = Hks.Outcome_Error`. Reason: the boolean was replaced
  by the explicit outcome (C11). `Test_Lifecycle_Stops_On_Short_Circuit` also
  gained a positive `Outcome_Short_Circuit` assertion (additive, not a
  weakening).
- `Test_Hooks_Equal_Ignores_Access_Field`'s three `Hook_Entry` aggregates
  gained the two new null fields. Reason: new record components.
- No test was deleted, skipped or weakened.
- The `Hook_Entry` aggregate in `hooks.adb` registrations spells out the new
  fields (Ada requires every component in an aggregate).

## Gates

### 1. `cd libs/cli && alr build`

```
Build Libraries
   [gprlib]       aclida_cli.lexch
   [archive]      libaclida_cli.a
   [index]        libaclida_cli.a
Success: Build finished successfully in 9.49 seconds.
```

Zero compiler messages from Ada. The only line in the log other than source
names is the pre-existing project-structure note
`shared.gpr:3:09: warning: there are no sources of language "Ada" in this
project` (present on the untouched baseline too).

### 2. `cd libs/cli/tests && alr build && ./bin/standard/aclida_cli_tests`

```
Success: Build finished successfully in 30.08 seconds.

Total Tests Run:   1987
Successful Tests:  1987
Failed Assertions: 0
Unexpected Errors: 0
```

### 3. `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string`

```
Successful Tests:  1987
Failed Assertions: 0
Unexpected Errors: 0
ok: backend wide_wide_string — 1987 tests passed

=== summary ===
ok  uxstring
ok  wide_wide_string
```

### 4. `TERM=dumb tools/run_e2e.sh`

```
ok    standard          libs/cli/examples/telemetry_hook/tests
ok    standard          libs/cli/examples/validation_app/tests
ok    standard          libs/cli/examples/value-provider-dotenv/tests
ok    standard          libs/reflow/examples/paragraph_demo/tests
ok    standard          libs/style/examples/hyperlink_fallback/tests
ok    standard          libs/docgen/tests/e2e
```

`hook_points` (and `telemetry_hook`, which reads the post-hook phase) stayed
green. The first e2e attempt regressed `telemetry_hook` because the post-hook
phase was entered before the hooks; the phase is now entered after the point,
so named `On_Post_Handler` hooks observe `Phase_Handler` exactly as before,
while a post hook that set an error is still reported as
`Exec_Post_Hook_Error`.

### 5. `gmake validate-reqs` and `gmake trace-check`

```
# validate-reqs
violations: 0
52 file(s): 0 error(s), 0 warning(s)

# trace-check
obj/analysis/test_inventory.json: 122 packages, 2539 checks from 4 inventories
52 file(s): 0 error(s), 0 warning(s)
```

## Notes

- `alire.toml` pins were not touched; the backend script restored both
  manifests. No `config/*_config.*`, lockfile, `requirements/conops.md` or
  reservation-policy change.
- `Max_Hooks` remains a public constant in `Execution` (no longer used by the
  engine); left in place rather than change unrelated API.
- The `--@covers` test tags follow the existing file's `--@covers` form (the
  trace tool's regex accepts both spellings); the compiler's `-gnatyc` emits
  the same pre-existing style notes as the rest of the suite.
