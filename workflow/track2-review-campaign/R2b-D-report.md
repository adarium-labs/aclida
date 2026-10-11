# R2b Group D report — per-routine `--@covers` narrowing

Worker: codeur-pi. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2b-d`, branch
`track2/r2b-d` (from `track2/r2-retag` @ `562528f`). One attempt.

Packet: `workflow/track2-review-campaign/R2-packet.md` (RULES 1–5) and
`R2-report.md` § R2b grouping → Group D. Human decision **A35** applied per
routine: the tag is the narrowest LLR statement whose text the routine verifies,
or `none: <specific reason>`; every stale suite-banner note
(`--  (covers inherited from the suite banner above; review)`) was removed.
Comment/tag lines only — no test logic, assertion or registration changed.

## Gate

| gate | result |
|---|---|
| `libs/cli/tests` build (via `gmake test`) | `Total Tests Run: 2067`, `Failed Assertions: 0`, `Unexpected Errors: 0` (equal to `562528f`) |
| `gmake test` (all suites) | cli 2067/0, docgen 311/0, style 182/0, reflow 87/0, common 90/0, aclida_terminal 28/0 |
| `gmake trace-check` | `52 file(s): 0 error(s), 0 warning(s)` |

## Census (W3 scripts, fresh inventory at the final state)

Whole `libs/cli/tests/src`:

| census item | before (`562528f`) | after |
|---|---:|---:|
| registered test routines | 2053 | 2053 |
| routines with no `--@covers` | 0 | 0 |
| routines tagged `--@covers none:` | 275 | 321 |
| routines carrying an inherited/banner tag | 753 | 540 |
| routines carrying a routine-level tag | 1300 | 1513 |
| `--@covers` lines | 2069 | 2069 |
| tag ids not found in `requirements/` | 0 | 0 |
| tag ids on non-test-verified LLRs | 0 | 0 |
| reached **only** by inherited tags | 52 | 30 |
| reached only by routine-level tags | 141 | 180 |
| reached by both | 73 | 56 |
| reached by no tag | 145 | **145** |

Group D files — the 222 banner/TAG-GAP routines, before → after. `before`
columns are the census at `562528f` (banner-inherited routines / `none: TAG-GAP`
routines); `after` is the number of routines re-tagged, with the inherited and
TAG-GAP counts now both 0:

| file | before inherited | before `none: TAG-GAP` | after retagged |
|---|---:|---:|---:|
| `aclida_application_diagnostics_tests.adb` | 4 | 0 | 4 |
| `aclida_diagnostics_rendering_tests.adb` | 14 | 0 | 14 |
| `aclida_env_mapping_tests.adb` | 24 | 0 | 24 |
| `aclida_env_prefix_runtime_tests.adb` | 27 | 0 | 27 |
| `aclida_environment_tests.adb` | 19 | 0 | 19 |
| `aclida_execution_tests.adb` | 36 | 0 | 36 |
| `aclida_exit_code_tests.adb` | 23 | 0 | 23 |
| `aclida_help_examples_tests.adb` | 5 | 0 | 5 |
| `aclida_help_layout_tests.adb` | 9 | 0 | 9 |
| `aclida_inherited_help_tests.adb` | 5 | 0 | 5 |
| `aclida_level_classification_tests.adb` | 6 | 0 | 6 |
| `aclida_type_info_tests.adb` | 8 | 0 | 8 |
| `aclida_unicode_error_tests.adb` | 0 | 3 | 3 |
| `aclida_unicode_help_tests.adb` | 0 | 3 | 3 |
| `aclida_utf8_argv_tests.adb` | 0 | 3 | 3 |
| `aclida_value_providers_tests.adb` | 26 | 0 | 26 |
| `test_category_descriptions.adb` | 7 | 0 | 7 |

## LLRs gained routine-level evidence (22) — lost: **0**

The 22 requirements that were reached **only** through banner tags in the Group D
files are now reached at routine level (the set of `reached-only-by-inherited`
LLRs dropped 52 → 30, exactly by these):

`llr_12_help.16`, `llr_15_diagnostics.1`, `llr_15_diagnostics.4`, `llr_15_diagnostics.6`, `llr_15_diagnostics.9`, `llr_15_diagnostics.12`, `llr_18_env_prefix_binding.1`, `llr_18_env_prefix_binding.2`, `llr_18_env_prefix_binding.3`, `llr_18_env_prefix_binding.4`, `llr_18_env_prefix_binding.5`, `llr_18_env_prefix_binding.6`, `llr_18_env_prefix_binding.7`, `llr_18_env_prefix_binding.8`, `llr_21_command_ir_json_dump.18`, `llr_21_command_ir_json_dump.19`, `llr_7_exit_codes.2`, `llr_7_exit_codes.4`, `llr_7_exit_codes.6`, `llr_7_exit_codes.8`, `llr_7_exit_codes.11`, `llr_7_exit_codes.12`

`reached by no tag` is unchanged at 145, and `gmake trace-check` reports
0 errors / 0 warnings: no requirement lost its last test evidence.

## Routines that look wrong (listed, not fixed)

- `aclida_level_classification_tests.adb` — the file name and its header banner
  say “classification by command level”, but the bodies exercise the lexer’s
  level-aware tokenisation, direct-mode command-word resolution and token
  locations. Only `Test_Token_Levels` touches level classification. The banner
  `@relation(FUNC-DIAG-001)` (→ `llr_15_diagnostics.1`) does not describe the
  file at all.
- `aclida_type_info_tests.adb` — banner `@relation(FUNC-HELP-007)` maps to
  `llr_12_help.6` (help default rendering), but every routine calls
  `Abstract_Argument.Get_Type_Info` and never renders help. Re-tagged to
  `llr_21_command_ir_json_dump.22`, which names `Get_Type_Info` explicitly.
- `aclida_inherited_help_tests.adb` — 4 of 5 routines assert the `Inherited
  Options:` help section, whose only statement is the review-verified
  `llr_12_help.17`; they cannot carry a `test` tag and became `none:`.
- `aclida_diagnostics_rendering_tests.adb` — most routines pin the miette block
  layout (`llr_15_diagnostics.2`), minimal POSIX quoting (`llr_15_diagnostics.3`)
  and insertion-span placement (`llr_15_diagnostics.5`), all review-verified;
  only width fitting (`.4`) and multi-error ordering (`.6`) are test-verified.
- `aclida_value_providers_tests.adb` — the file header still says the
  precedence tests are “EXPECTED-RED until the Phase-6 provider binding phase is
  wired into Run”; they are green now and the comment is stale. The
  `Lookup_Result`/`Value_Provider` contract is review-verified
  (`llr_20_shell.10`–`.14`), so those constructor tests became `none:`.
- `aclida_execution_tests.adb` — the banner set `llr_6_execution_context_narrow.11`
  was applied to engine-internal tests (engine construction, handler
  registration) that no test-verified requirement describes; they became
  `none:`. The named-hook-point tests keep `llr_1_cmd.4` / `.17` / `.19`.
- `aclida_help_layout_tests.adb` `Test_Counter_Shows_No_Default` /
  `aclida_exit_code_tests.adb` `Test_Render_Typed_Codes_In_Order` are the only
  routines that can carry `llr_7_exit_codes.12` (backend determinism), yet
  neither runs a second string backend; `gmake trace-check` is satisfied but the
  determinism claim is only exercised on one backend.

## Table

| file | routine | old `--@covers` | new `--@covers` | what it asserts |
|---|---|---|---|---|
| `aclida_execution_tests.adb` | `Test_Create_Empty_Context` | llr_6_execution_context_narrow.11 | none: Execution_Context construction and state have no test-verified requirement | a fresh Execution_Context has No_Command, Not_Started, no exit request, exit code 0 |
| `aclida_execution_tests.adb` | `Test_Create_Context_With_Command` | llr_6_execution_context_narrow.11 | none: Execution_Context construction and state have no test-verified requirement | Create_Context records the command id and starts Not_Started |
| `aclida_execution_tests.adb` | `Test_Context_State_Accessors` | llr_6_execution_context_narrow.11 | none: context phase/error/exit state has no test-verified requirement | Set/Get_Phase, Set/Clear_Error and Request_Exit round-trip through the context |
| `aclida_execution_tests.adb` | `Test_Context_Command_Name` | llr_6_execution_context_narrow.11 | none: context command-name state has no test-verified requirement | Set_Command_Name/Get_Command_Name round-trip |
| `aclida_execution_tests.adb` | `Test_Set_Exit_Code` | llr_6_execution_context_narrow.11 | none: context exit-code state has no test-verified requirement | Set_Exit_Code stores negative codes without requesting exit |
| `aclida_execution_tests.adb` | `Test_Metadata_Access` | llr_6_execution_context_narrow.11 | llr_3_hooks.6 | Set/Has/Get_Metadata round-trip and report absence |
| `aclida_execution_tests.adb` | `Test_Metadata_Update` | llr_6_execution_context_narrow.11 | llr_3_hooks.6 | Set_Metadata overwrites an existing key |
| `aclida_execution_tests.adb` | `Test_Create_Engine` | llr_6_execution_context_narrow.11 | none: internal Execution_Engine construction has no test-verified requirement | a fresh engine has zero handlers, hooks and middleware |
| `aclida_execution_tests.adb` | `Test_Attach_Handler` | llr_6_execution_context_narrow.11 | none: internal handler-registration API has no test-verified requirement | Attach_Handler registers; Has_Handler/Get_Handler agree |
| `aclida_execution_tests.adb` | `Test_Handler_Replacement` | llr_6_execution_context_narrow.11 | none: internal handler-registration API has no test-verified requirement | re-attaching a handler replaces it without growing the count |
| `aclida_execution_tests.adb` | `Test_Has_Handler` | llr_6_execution_context_narrow.11 | none: internal handler-registration API has no test-verified requirement | Has_Handler is scoped per command |
| `aclida_execution_tests.adb` | `Test_Handler_Execution` | llr_6_execution_context_narrow.11 | llr_6_execution_context_narrow.11 | the engine runs the attached handler and succeeds |
| `aclida_execution_tests.adb` | `Test_Handler_Modifies_Context` | llr_6_execution_context_narrow.11 | llr_3_hooks.6 | a handler can set context metadata the caller observes |
| `aclida_execution_tests.adb` | `Test_Execution_No_Handler` | llr_6_execution_context_narrow.11 | llr_1_cmd.19 | executing a command with no handler yields Exec_No_Handler |
| `aclida_execution_tests.adb` | `Test_Handler_Error` | llr_6_execution_context_narrow.11 | llr_1_cmd.19 | a handler that sets an error yields Exec_Handler_Error |
| `aclida_execution_tests.adb` | `Test_Pre_Hook_Execution` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | a pre-hook runs before the handler |
| `aclida_execution_tests.adb` | `Test_Pre_Hook_Order` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | pre-hooks run in ascending priority order |
| `aclida_execution_tests.adb` | `Test_Global_Pre_Hook` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | a global pre-hook runs |
| `aclida_execution_tests.adb` | `Test_Pre_Hook_Abort` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | an aborting pre-hook yields Exec_Pre_Hook_Error and stops the chain |
| `aclida_execution_tests.adb` | `Test_Post_Hook_Execution` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | a post-hook runs after the handler |
| `aclida_execution_tests.adb` | `Test_Post_Hook_Order` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | post-hooks run in ascending priority order |
| `aclida_execution_tests.adb` | `Test_Global_Post_Hook` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | a global post-hook runs |
| `aclida_execution_tests.adb` | `Test_Post_Hook_After_Error` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | a post-hook still runs after a handler error |
| `aclida_execution_tests.adb` | `Test_Full_Hook_Order` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | pre -> handler -> post ordering |
| `aclida_execution_tests.adb` | `Test_Mixed_Hook_Order` | llr_6_execution_context_narrow.11 | llr_1_cmd.4 | global and command-specific hooks interleave by priority |
| `aclida_execution_tests.adb` | `Test_Single_Middleware` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | middleware wraps the handler (before/after) |
| `aclida_execution_tests.adb` | `Test_Middleware_Chain` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | middleware nest in priority order, outermost first |
| `aclida_execution_tests.adb` | `Test_Middleware_Wrapping` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | pre-hooks run before the middleware chain, post-hooks after |
| `aclida_execution_tests.adb` | `Test_Global_Middleware` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | a global middleware wraps the handler |
| `aclida_execution_tests.adb` | `Test_Middleware_Error` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | a failing middleware yields Exec_Middleware_Error and stops the chain |
| `aclida_execution_tests.adb` | `Test_Middleware_Priority` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | middleware priority determines nesting order |
| `aclida_execution_tests.adb` | `Test_Error_From_Handler` | llr_6_execution_context_narrow.11 | llr_1_cmd.19 | a handler error yields Exec_Handler_Error with a non-zero exit code |
| `aclida_execution_tests.adb` | `Test_Error_From_Middleware` | llr_6_execution_context_narrow.11 | llr_1_cmd.19 | a middleware error yields Exec_Middleware_Error |
| `aclida_execution_tests.adb` | `Test_Error_From_Post_Hook` | llr_6_execution_context_narrow.11 | llr_1_cmd.19 | a post-hook error yields Exec_Post_Hook_Error after the handler ran |
| `aclida_execution_tests.adb` | `Test_Full_Execution_Flow` | llr_6_execution_context_narrow.11 | llr_1_cmd.17 | global+local pre-hooks, middleware and post-hooks run in one deterministic order |
| `aclida_execution_tests.adb` | `Test_Execution_Phases` | llr_6_execution_context_narrow.11 | none: Execution_Context phase progression has no test-verified requirement | the context phase ends at Phase_Completed |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Env_Binds_Option_Absent_From_Argv` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.5 | Prefix + env var present + option absent from argv: binds, Value_Source = Environment |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Cli_Value_Wins_Over_Env` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.1 llr_20_shell.3 | CLI value wins over env value; Value_Source = CLI |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Env_Value_Beats_Declared_Default` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Env value beats the declared default; Value_Source = Environment |
| `aclida_env_prefix_runtime_tests.adb` | `Test_No_Env_Variable_Falls_Through_To_Default` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.1 | No env variable: default-count entity is stamped Default |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Empty_Prefix_Disables_Env_Binding` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.4 | Empty prefix: env never read, entity falls through to the Default slot |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Unset_Env_Leaves_Option_Unset` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Env variable unset: option remains Unset after the environment phase |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Provider_Skipped_After_Env_Binding` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 llr_20_shell.3 | Env-filled entity is not consulted by registered value providers |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Explicit_Env_Name_Wins_Over_Derivation` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.4 | Explicit Set_Env_Name wins over prefix derivation at runtime |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Empty_Env_Skipped_Without_Allow_Empty` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Env set to empty string: entity treated as unset without Allow_Empty_Env |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Empty_Env_Bound_With_Allow_Empty_Env` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Env set to empty string: binds '' with Allow_Empty_Env opt-in, Value_Source = Environment |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Malformed_Env_Value_Yields_Usage_Error` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Malformed env value: aggregate error, Exit_Usage_Error, handler not dispatched |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Sensitive_Malformed_Env_Redacts_Value` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 llr_20_shell.7 | Sensitive option with malformed env value: env name reported, raw value never revealed |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Variadic_Env_Value_Splits_On_Colon` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 llr_20_shell.8 | Variadic option: env value 'a:b:c' decodes to three values in order |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Shell_002H_AC4_Repeatable_Delimited_Elements` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_20_shell.8 | 002-H AC4: APP_TAGS=a,b:c Repeatable delimited: occurrences [a, b] and [c] |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Shell_002H_AC5_Declared_Delimiters_Split` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_20_shell.8 | 002-H AC5: APP_TAGS=a;b and a,,b split on the declared ',;' |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Shell_002H_AC6_Single_Delimited_Arity_Violation` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_20_shell.8 | 002-H AC6: APP_PAIR=a,b:c Single exactly 2: three values, arity violation |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Env_Presence_Sets_Flag` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Flag with env var present: Is_Set = True, Value_Source = Environment |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Unset_Env_Leaves_Flag_Unset` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.3 | Flag with env var absent: stays unset |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Named_Positional_Binds_From_Env` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 | Named positional Argument: bound from the prefix-derived env name |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Standalone_Env_Entity_Explicit_Name_Only` | llr_18_env_prefix_binding.1 llr_18_env_prefix_binding.2 llr_18_env_prefix_binding.3 llr_18_env_prefix_binding.4 llr_18_env_prefix_binding.5 | llr_18_env_prefix_binding.5 | Standalone env entities: explicit-name-only binding preserved under a configured prefix |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Help_Annotation_Matches_Resolve_Effective_Name` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 | Help [env: NAME] annotation equals Resolve_Effective_Name output |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Env_Section_Matches_Resolve_Effective_Name` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 | Environment Variables section lists the effective names for explicit + derived mappings |
| `aclida_env_prefix_runtime_tests.adb` | `Test_IR_Dump_Env_Facet_Matches_Resolve_Effective_Name` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.8 | IR dump x-aclida-env facets equal Resolve_Effective_Name results (explicit + derived) |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Resolve_Explicit_Wins_Unit` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.4 | Resolve_Effective_Name: explicit name wins (also with an empty prefix) |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Resolve_Empty_Prefix_Disabled_Unit` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.4 | Resolve_Effective_Name: empty prefix yields Empty_String when not explicit |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Resolve_Empty_Long_Name_Disabled_Unit` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.4 | Resolve_Effective_Name: empty long name yields Empty_String when not explicit |
| `aclida_env_prefix_runtime_tests.adb` | `Test_Resolve_Derivation_Rules_Unit` | llr_18_env_prefix_binding.6 llr_18_env_prefix_binding.7 llr_18_env_prefix_binding.8 | llr_18_env_prefix_binding.4 | Resolve_Effective_Name: derivation upper-cases and replaces '-' with '_' under the prefix |
| `aclida_value_providers_tests.adb` | `Test_Make_Found_Empty_Values` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Found constructor is stated by review-verified llr_20_shell.10 | Make_Found(Empty_Values) is Found with zero values and Sensitive False |
| `aclida_value_providers_tests.adb` | `Test_Make_Found_Multi_Value` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Found constructor is stated by review-verified llr_20_shell.10 | Make_Found carries all values in order |
| `aclida_value_providers_tests.adb` | `Test_Make_Found_Sensitive_True` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Sensitive flag is stated by review-verified llr_20_shell.10 | Make_Found(Sensitive=>True) marks the result sensitive |
| `aclida_value_providers_tests.adb` | `Test_Make_Found_Sensitive_False` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Sensitive flag is stated by review-verified llr_20_shell.10 | Make_Found(Sensitive=>False) is not sensitive |
| `aclida_value_providers_tests.adb` | `Test_Make_Found_Single_Value` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Found constructor is stated by review-verified llr_20_shell.10 | the single-value Make_Found overload carries one value and honours Sensitive |
| `aclida_value_providers_tests.adb` | `Test_Make_Absent_Status` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Absent state is stated by review-verified llr_20_shell.10 | Make_Absent yields the Absent state |
| `aclida_value_providers_tests.adb` | `Test_Make_Skipped_Status` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Skipped state is stated by review-verified llr_20_shell.10 | Make_Skipped yields the Skipped state |
| `aclida_value_providers_tests.adb` | `Test_Inspectors_Mutually_Exclusive` | llr_20_shell.15 llr_20_shell.3 | none: the four Lookup_Result states are stated by review-verified llr_20_shell.10 | each Lookup_Result satisfies exactly one Is_* inspector |
| `aclida_value_providers_tests.adb` | `Test_Make_Failed_Error_Round_Trip` | llr_20_shell.15 llr_20_shell.3 | none: the Lookup_Result Failed payload is stated by review-verified llr_20_shell.10 | Make_Failed carries the error payload |
| `aclida_value_providers_tests.adb` | `Test_Empty_Path_Length_Zero` | llr_20_shell.15 llr_20_shell.3 | none: Command_Path is stated by review-verified llr_20_shell.10 | Empty_Path has length 0 |
| `aclida_value_providers_tests.adb` | `Test_Append_Segment_Grows_Length` | llr_20_shell.15 llr_20_shell.3 | none: Command_Path is stated by review-verified llr_20_shell.10 | Append_Segment grows the path length by one |
| `aclida_value_providers_tests.adb` | `Test_Segment_Preserves_Order` | llr_20_shell.15 llr_20_shell.3 | none: Command_Path is stated by review-verified llr_20_shell.10 | path segments keep insertion order |
| `aclida_value_providers_tests.adb` | `Test_Empty_Values_Length_Zero` | llr_20_shell.15 llr_20_shell.3 | none: Value_Vector is stated by review-verified llr_20_shell.10 | Empty_Values has length 0 |
| `aclida_value_providers_tests.adb` | `Test_Append_Grows_Length` | llr_20_shell.15 llr_20_shell.3 | none: Value_Vector is stated by review-verified llr_20_shell.10 | Append grows the value-vector length |
| `aclida_value_providers_tests.adb` | `Test_Element_Preserves_Order` | llr_20_shell.15 llr_20_shell.3 | none: Value_Vector is stated by review-verified llr_20_shell.10 | value elements keep insertion order |
| `aclida_value_providers_tests.adb` | `Test_Stub_Provider_Name` | llr_20_shell.15 llr_20_shell.3 | none: the provider Name primitive is stated by review-verified llr_20_shell.10 | the provider Name carries the stub- prefix |
| `aclida_value_providers_tests.adb` | `Test_Stub_Provider_Lookup_Found` | llr_20_shell.15 llr_20_shell.3 | none: the provider Lookup primitive is stated by review-verified llr_20_shell.10 | the stub provider Lookup returns its canned value as Found |
| `aclida_value_providers_tests.adb` | `Test_String_Default_Count_And_Value` | llr_20_shell.15 llr_20_shell.3 | llr_21_command_ir_json_dump.22 | a string option reports Default_Count 1 and the declared default |
| `aclida_value_providers_tests.adb` | `Test_Integer_Default_Count_And_Value` | llr_20_shell.15 llr_20_shell.3 | llr_21_command_ir_json_dump.22 | an integer option reports Default_Count 1 and renders its default |
| `aclida_value_providers_tests.adb` | `Test_Enumeration_Default_Count_And_Value` | llr_20_shell.15 llr_20_shell.3 | llr_21_command_ir_json_dump.22 | an enumeration option reports Default_Count 1 and a non-empty default image |
| `aclida_value_providers_tests.adb` | `Test_No_Default_Count_Zero` | llr_20_shell.15 llr_20_shell.3 | llr_21_command_ir_json_dump.22 | an option without a default reports Default_Count 0 |
| `aclida_value_providers_tests.adb` | `Test_Provider_Value_When_Otherwise_Unset` | llr_20_shell.15 llr_20_shell.3 | llr_20_shell.3 | a provider supplies a value only when CLI/env are unset and stamps Configuration_Provider |
| `aclida_value_providers_tests.adb` | `Test_Provider_Beats_Default` | llr_20_shell.15 llr_20_shell.3 | llr_20_shell.3 | a provider value beats the declared default |
| `aclida_value_providers_tests.adb` | `Test_Skipped_And_Absent_Fall_Through` | llr_20_shell.15 llr_20_shell.3 | llr_20_shell.3 | Skipped/Absent providers fall through to the default |
| `aclida_value_providers_tests.adb` | `Test_First_Found_Wins_No_Merge` | llr_20_shell.15 llr_20_shell.3 | none: first-Found-wins and no-merge are stated by review-verified llr_20_shell.12 | the first Found provider wins and values are not merged |
| `aclida_value_providers_tests.adb` | `Test_Failed_Provider_Does_Not_Abort` | llr_20_shell.15 llr_20_shell.3 | none: Failed-provider continuation is stated by review-verified llr_20_shell.13 | a Failed provider does not abort; the next Found provider supplies the value |
| `aclida_env_mapping_tests.adb` | `Test_Set_Env_Name_Stores_Name` | llr_20_shell.6 | llr_18_env_prefix_binding.4 | Set_Env_Name: stored name is retrievable |
| `aclida_env_mapping_tests.adb` | `Test_Set_Env_Name_Sets_Explicit_Flag` | llr_20_shell.6 | llr_18_env_prefix_binding.4 | Set_Env_Name: marks Env_Is_Explicit as True |
| `aclida_env_mapping_tests.adb` | `Test_Default_Env_Is_Not_Explicit` | llr_20_shell.6 | llr_18_env_prefix_binding.4 | New argument: Is_Env_Explicit defaults to False |
| `aclida_env_mapping_tests.adb` | `Test_Default_Sensitive_Is_False` | llr_20_shell.6 | llr_20_shell.7 | New argument: Is_Sensitive defaults to False |
| `aclida_env_mapping_tests.adb` | `Test_Set_Sensitive_True` | llr_20_shell.6 | llr_20_shell.7 | Set_Sensitive True: Is_Sensitive returns True |
| `aclida_env_mapping_tests.adb` | `Test_Default_Allow_Empty_Env_Is_False` | llr_20_shell.6 | llr_18_env_prefix_binding.3 | New argument: Has_Allow_Empty_Env defaults to False |
| `aclida_env_mapping_tests.adb` | `Test_Set_Allow_Empty_Env_True` | llr_20_shell.6 | llr_18_env_prefix_binding.3 | Set_Allow_Empty_Env True: Has_Allow_Empty_Env returns True |
| `aclida_env_mapping_tests.adb` | `Test_Default_Value_Source_Is_Unset` | llr_20_shell.3 | none: the Unset Value_Source default is not stated by any test-verified LLR | Default Value_Source is Unset |
| `aclida_env_mapping_tests.adb` | `Test_Set_Value_Source_CLI` | llr_20_shell.3 | llr_20_shell.3 | Set_Value_Source: CLI is stored |
| `aclida_env_mapping_tests.adb` | `Test_Set_Value_Source_Environment` | llr_20_shell.3 | llr_20_shell.3 | Set_Value_Source: Environment is stored |
| `aclida_env_mapping_tests.adb` | `Test_Set_Value_Source_Default` | llr_20_shell.3 | llr_20_shell.3 | Set_Value_Source: Default is stored |
| `aclida_env_mapping_tests.adb` | `Test_CLI_Enum_Ordinal_Before_Environment` | llr_20_shell.3 | llr_20_shell.3 | CLI enum literal precedes Environment in precedence order |
| `aclida_env_mapping_tests.adb` | `Test_Invalid_Env_Value_Error_Has_Correct_Category` | llr_20_shell.6 | none: the Invalid_Env_Value error category is stated by review-verified llr_20_shell.4 | Invalid_Env_Value_Error: category is Invalid_Env_Value |
| `aclida_env_mapping_tests.adb` | `Test_Invalid_Env_Value_Error_Sensitive_Redacts_Value` | llr_20_shell.6 | llr_20_shell.7 | Invalid_Env_Value_Error: Sensitive=True redacts the value |
| `aclida_env_mapping_tests.adb` | `Test_Invalid_Env_Value_Error_Non_Sensitive_Shows_Value` | llr_20_shell.6 | none: a non-sensitive env error naming its source is stated by review-verified llr_20_shell.4 | Invalid_Env_Value_Error: Sensitive=False shows the value |
| `aclida_env_mapping_tests.adb` | `Test_Missing_Required_With_Env_Hint_Has_Correct_Category` | llr_20_shell.6 | llr_20_shell.6 | Missing_Required_With_Env_Hint: category is Missing_Required_With_Env_Hint |
| `aclida_env_mapping_tests.adb` | `Test_Missing_Required_With_Env_Hint_Includes_Env_Name` | llr_20_shell.6 | llr_20_shell.6 | Missing_Required_With_Env_Hint: formatted message contains env name |
| `aclida_env_mapping_tests.adb` | `Test_Missing_Required_With_Empty_Env_Name_Degrades_Gracefully` | llr_20_shell.6 | llr_20_shell.6 | Missing_Required_With_Env_Hint: empty env name degrades to basic message |
| `aclida_env_mapping_tests.adb` | `Test_Default_Env_Prefix_Is_Empty` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Root_Command: Env_Prefix defaults to empty string |
| `aclida_env_mapping_tests.adb` | `Test_Set_Env_Prefix_Is_Retrievable` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Root_Command: Set_Env_Prefix value is returned by Get_Env_Prefix |
| `aclida_env_mapping_tests.adb` | `Test_Set_Env_Prefix_Empty_Disables_Auto_Naming` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Root_Command: empty prefix disables auto naming (Get_Env_Prefix = empty) |
| `aclida_env_mapping_tests.adb` | `Test_Sensitive_Flag_On_Argument` | llr_20_shell.7 | llr_20_shell.7 | Is_Sensitive returns True after Set_Sensitive(True) |
| `aclida_env_mapping_tests.adb` | `Test_Non_Sensitive_Flag_On_Argument` | llr_20_shell.7 | llr_20_shell.7 | Is_Sensitive returns False after Set_Sensitive(False) |
| `aclida_env_mapping_tests.adb` | `Test_Sensitive_Does_Not_Affect_Env_Name_Storage` | llr_20_shell.7 | llr_18_env_prefix_binding.4 | Sensitive flag does not affect Env_Name storage |
| `aclida_exit_code_tests.adb` | `Test_New_Command_Has_No_Codes` | llr_7_exit_codes.2 llr_7_exit_codes.3 llr_7_exit_codes.4 | llr_7_exit_codes.2 | Make_Command: exit code count defaults to 0 |
| `aclida_exit_code_tests.adb` | `Test_Add_Exit_Code_Appends` | llr_7_exit_codes.2 llr_7_exit_codes.3 llr_7_exit_codes.4 | llr_7_exit_codes.2 | Add_Exit_Code: appends distinct codes |
| `aclida_exit_code_tests.adb` | `Test_Redeclare_Replaces_Description` | llr_7_exit_codes.2 llr_7_exit_codes.3 llr_7_exit_codes.4 | llr_7_exit_codes.3 | Add_Exit_Code: redeclared code replaces description (last-write-wins) |
| `aclida_exit_code_tests.adb` | `Test_Has_Exit_Code_True_Only_After_Add` | llr_7_exit_codes.2 llr_7_exit_codes.3 llr_7_exit_codes.4 | llr_7_exit_codes.2 | Has_Exit_Code: False before Add, True after |
| `aclida_exit_code_tests.adb` | `Test_Get_Exit_Code_Entry_By_Index` | llr_7_exit_codes.2 llr_7_exit_codes.3 llr_7_exit_codes.4 | llr_7_exit_codes.4 | Get_Exit_Code_Entry: index access returns stored entry |
| `aclida_exit_code_tests.adb` | `Test_Reuse_Default_Constants` | llr_7_exit_codes.2 llr_7_exit_codes.3 llr_7_exit_codes.4 | none: reuse of the canonical constants is stated by review-verified llr_7_exit_codes.5 | Defaults constants reused: Exit_Success = 0, Exit_Usage_Error = 2 |
| `aclida_exit_code_tests.adb` | `Test_Style_Plain_Installs_Five` | llr_7_exit_codes.6 llr_7_exit_codes.7 llr_3_hooks.14 | llr_7_exit_codes.6 | Style_Plain: installs conventional 0/1/2/3/4 |
| `aclida_exit_code_tests.adb` | `Test_Style_Sysexits_Installs_15` | llr_7_exit_codes.6 llr_7_exit_codes.7 | llr_7_exit_codes.6 | Style_Sysexits: installs BSD sysexits 64..78 |
| `aclida_exit_code_tests.adb` | `Test_Style_None_Clears_Bundle_Only` | llr_7_exit_codes.6 llr_7_exit_codes.7 | llr_7_exit_codes.7 | Style_None: clears bundle entries, keeps explicit ones |
| `aclida_exit_code_tests.adb` | `Test_Explicit_After_Bundle_Overrides` | llr_7_exit_codes.6 llr_7_exit_codes.7 | llr_7_exit_codes.7 | Explicit Add after bundle overrides the bundle description |
| `aclida_exit_code_tests.adb` | `Test_Explicit_Survives_Style_Change` | llr_7_exit_codes.6 llr_7_exit_codes.7 | llr_7_exit_codes.7 | Explicit declarations survive later style changes |
| `aclida_exit_code_tests.adb` | `Test_Root_Add_Exit_Code` | llr_7_exit_codes.8 | llr_7_exit_codes.4 | Root Add_Exit_Code: stored and retrievable |
| `aclida_exit_code_tests.adb` | `Test_Root_Get_Sorted_Ascending` | llr_7_exit_codes.8 | llr_7_exit_codes.4 | Get_Exit_Codes: ascending by code regardless of declaration order |
| `aclida_exit_code_tests.adb` | `Test_Root_Subcommand_Add` | llr_7_exit_codes.8 | llr_7_exit_codes.4 | Root Add_Exit_Code with Command_Id: declares on the subcommand |
| `aclida_exit_code_tests.adb` | `Test_No_Ancestor_Inheritance` | llr_7_exit_codes.8 | llr_7_exit_codes.8 | REQ-EXIT-005: root codes are NOT inherited by subcommand help surface |
| `aclida_exit_code_tests.adb` | `Test_Root_Set_Exit_Code_Style` | llr_7_exit_codes.8 | llr_7_exit_codes.6 | Root Set_Exit_Code_Style: bundle installed via root API |
| `aclida_exit_code_tests.adb` | `Test_Help_Contains_Exit_Section` | llr_7_exit_codes.8, llr_12_help.22 | llr_7_exit_codes.8, llr_12_help.22 | Build_Help_Document: contains Section_Exit_Codes when codes are declared |
| `aclida_exit_code_tests.adb` | `Test_Help_Exit_Section_Ordered` | llr_7_exit_codes.8, llr_12_help.23 | llr_7_exit_codes.8, llr_12_help.23 | Section_Exit_Codes content: ascending by code |
| `aclida_exit_code_tests.adb` | `Test_Help_Omits_Section_When_None` | llr_7_exit_codes.8 | llr_7_exit_codes.8 | Build_Help_Document: no Section_Exit_Codes when nothing declared |
| `aclida_exit_code_tests.adb` | `Test_Help_Subcommand_Shows_Own_Only` | llr_7_exit_codes.8 | llr_7_exit_codes.8 | Subcommand help shows only its own declared codes |
| `aclida_exit_code_tests.adb` | `Test_Render_Exit_Status_Heading` | llr_7_exit_codes.11 llr_7_exit_codes.12 | llr_7_exit_codes.11 | Renderer emits an 'Exit status:' section heading |
| `aclida_exit_code_tests.adb` | `Test_Render_Typed_Codes_In_Order` | llr_7_exit_codes.11 llr_7_exit_codes.12 | llr_7_exit_codes.11 llr_7_exit_codes.12 | Renderer lists codes as deterministic 'code  description' lines |
| `aclida_exit_code_tests.adb` | `Test_Engine_Propagates_Declared_Code` | llr_7_exit_codes.11 llr_7_exit_codes.12 | none: handler-to-process exit-code propagation is stated by review-verified llr_7_exit_codes.13 | Execution engine propagates the declared code requested by the handler |
| `aclida_environment_tests.adb` | `Test_Read_Returns_Unset_When_Variable_Absent` | llr_20_shell.6 | llr_20_shell.6 | Read: absent variable yields Source = Unset |
| `aclida_environment_tests.adb` | `Test_Read_Returns_Empty_When_Variable_Set_To_Empty_String` | llr_20_shell.6 | llr_20_shell.6 | Read: empty-string variable yields Source = Empty |
| `aclida_environment_tests.adb` | `Test_Read_Returns_Present_With_Value_When_Variable_Set` | llr_20_shell.6 | llr_20_shell.6 | Read: non-empty variable yields Source = Present |
| `aclida_environment_tests.adb` | `Test_Read_Present_Value_Matches_Set_Content` | llr_20_shell.6 | llr_20_shell.6 | Read: Present value field matches environment content |
| `aclida_environment_tests.adb` | `Test_Derive_Env_Name_Uppercases_Long_Name` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Derive_Env_Name: upper-cases the long name |
| `aclida_environment_tests.adb` | `Test_Derive_Env_Name_Replaces_Hyphens_With_Underscores` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Derive_Env_Name: replaces hyphens with underscores |
| `aclida_environment_tests.adb` | `Test_Derive_Env_Name_Prepends_Prefix_With_Separator` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Derive_Env_Name: prepends prefix with underscore separator |
| `aclida_environment_tests.adb` | `Test_Derive_Env_Name_Empty_Prefix_No_Separator` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Derive_Env_Name: no prefix means no leading separator |
| `aclida_environment_tests.adb` | `Test_Derive_Env_Name_Empty_Long_Name_Returns_Empty` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Derive_Env_Name: empty long name returns Empty_String |
| `aclida_environment_tests.adb` | `Test_Resolve_Uses_Explicit_Name_When_Env_Is_Explicit` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Resolve: explicit name returned unchanged when Env_Is_Explicit=True |
| `aclida_environment_tests.adb` | `Test_Resolve_Derives_Name_When_Not_Explicit` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Resolve: derives name from long name + prefix when not explicit |
| `aclida_environment_tests.adb` | `Test_Resolve_Returns_Empty_When_Prefix_Is_Empty_And_Not_Explicit` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Resolve: returns empty when prefix is empty and not explicit |
| `aclida_environment_tests.adb` | `Test_Resolve_Returns_Empty_When_Long_Name_Is_Empty_And_Not_Explicit` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Resolve: returns empty when long name is empty and not explicit |
| `aclida_environment_tests.adb` | `Test_Resolve_Explicit_Name_Overrides_Derivation` | llr_18_env_prefix_binding.4 | llr_18_env_prefix_binding.4 | Resolve: explicit name wins over derived name |
| `aclida_environment_tests.adb` | `Test_Decode_Multi_Value_Single_Element_No_Delimiter` | llr_20_shell.8 | llr_20_shell.8 | Decode_Multi_Value: no delimiter yields single element |
| `aclida_environment_tests.adb` | `Test_Decode_Multi_Value_Splits_On_Delimiter` | llr_20_shell.8 | llr_20_shell.8 | Decode_Multi_Value: splits on every occurrence of delimiter |
| `aclida_environment_tests.adb` | `Test_Decode_Multi_Value_Preserves_Order` | llr_20_shell.8 | llr_20_shell.8 | Decode_Multi_Value: preserves appearance order of values |
| `aclida_environment_tests.adb` | `Test_Decode_Multi_Value_Empty_Raw_Produces_One_Empty_Element` | llr_20_shell.8 | llr_20_shell.8 | Decode_Multi_Value: empty raw string yields one empty element |
| `aclida_environment_tests.adb` | `Test_Decode_Multi_Value_Adjacent_Delimiters_Produce_Empty_Segments` | llr_20_shell.8 | llr_20_shell.8 | Decode_Multi_Value: adjacent delimiters produce empty segments |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Quote_Token` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: Quote_Token's minimal POSIX quoting is stated by review-verified llr_15_diagnostics.3 | Quote_Token: minimal POSIX quoting (FUNC-DIAG-003) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Repeat_Block` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: the miette block layout is stated by review-verified llr_15_diagnostics.2 | Repeat block without color (FUNC-DIAG-002 AC1) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Repeat_Block_Color` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: colour follows the sink, stated by review-verified llr_15_diagnostics.2 | Repeat block with color (FUNC-DIAG-002 AC2) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Highlight_Roles` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: highlight-role styling is stated by review-verified llr_15_diagnostics.2 | Highlight roles, clap styles (FUNC-DIAG-002) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_No_Span` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: span-less block and help/note order are stated by review-verified llr_15_diagnostics.2 | Block without span (FUNC-DIAG-002 AC3) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Insertion` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: insertion-span placement is stated by review-verified llr_15_diagnostics.5 | Insertion point (FUNC-DIAG-005) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Range_In_Token` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: in-token character-range marker is stated by review-verified llr_15_diagnostics.3 | Character range inside a token |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Quoted_Span` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: span over the quoted token form is stated by review-verified llr_15_diagnostics.3 | Span over a quoted token (FUNC-DIAG-003 AC1) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Three_Labels` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: inline and hanging label layout is stated by review-verified llr_15_diagnostics.2 | Inline and hanging labels |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Long_Line_Gaps` | llr_15_diagnostics.4 llr_15_diagnostics.6 | llr_15_diagnostics.4 | Long line: elided gaps (FUNC-DIAG-004 AC1) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Long_Token_Window` | llr_15_diagnostics.4 llr_15_diagnostics.6 | llr_15_diagnostics.4 | Long token: centred window (FUNC-DIAG-004 AC2-3) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Render_All` | llr_15_diagnostics.4 llr_15_diagnostics.6 | none: the one-empty-line block separator is stated by review-verified llr_15_diagnostics.2 | Render_All: blocks and empty line (FUNC-DIAG-006) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Sort_By_Position` | llr_15_diagnostics.4 llr_15_diagnostics.6 | llr_15_diagnostics.6 | Sort_By_Position is stable (FUNC-DIAG-006) |
| `aclida_diagnostics_rendering_tests.adb` | `Test_Translated_Text_Data` | llr_15_diagnostics.4 llr_15_diagnostics.6 | llr_15_diagnostics.1 | Translated_Text keeps the data (FUNC-DIAG-001) |
| `aclida_help_layout_tests.adb` | `Test_Continuation_At_Description_Column` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.15 | FUNC-HELP-016: continuation at description column |
| `aclida_help_layout_tests.adb` | `Test_Annotations_Wrap_At_Description_Column` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.15 | FUNC-HELP-016: Allowed list wraps like the text |
| `aclida_help_layout_tests.adb` | `Test_Epilogue_Wrapped_Line_By_Line` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.15 | FUNC-HELP-016: epilogue wrapped line by line |
| `aclida_help_layout_tests.adb` | `Test_Ellipsis_Counts_One_Column` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.15 | FUNC-HELP-016: ellipsis is one display column |
| `aclida_help_layout_tests.adb` | `Test_Constrained_String_Allowed_Text` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.16 | FUNC-HELP-017: constrained-string allowed text |
| `aclida_help_layout_tests.adb` | `Test_Counter_Shows_No_Default` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.16 | FUNC-HELP-017: counter shows no default |
| `aclida_help_layout_tests.adb` | `Test_Builtin_Rows_Follow_Conflicts` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_12_help.16 | FUNC-HELP-017: built-in rows follow the tree-wide conflicts |
| `aclida_help_layout_tests.adb` | `Test_IR_Builtin_Help_Has_No_Negation` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.18 | REQ-IRJSON-015: registry-only flag has no negation |
| `aclida_help_layout_tests.adb` | `Test_IR_Counter_Has_No_Default` | llr_12_help.15 llr_12_help.16 llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.18 | REQ-IRJSON-015: counter has no default |
| `aclida_type_info_tests.adb` | `Test_Untyped_And_Flag` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Untyped argument and flag |
| `aclida_type_info_tests.adb` | `Test_Integer` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Integer: bounds, radix, validators, three entity types |
| `aclida_type_info_tests.adb` | `Test_Modular` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Modular: bounds and modulus (2**64 too) |
| `aclida_type_info_tests.adb` | `Test_Float` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Float: bounds as help prints them, digits |
| `aclida_type_info_tests.adb` | `Test_Fixed` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Fixed point: bounds and delta |
| `aclida_type_info_tests.adb` | `Test_Enumeration` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Enumeration: values, images, aliases, descriptions |
| `aclida_type_info_tests.adb` | `Test_String` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | String: every built-in constraint |
| `aclida_type_info_tests.adb` | `Test_Boolean` | llr_12_help.6 | llr_21_command_ir_json_dump.22 | Boolean forms and presence |
| `test_category_descriptions.adb` | `Test_No_Description_Backward_Compat` | llr_12_help.11 | llr_12_help.11 | a description-less category renders a plain header and keeps the commands |
| `test_category_descriptions.adb` | `Test_Short_Description_Same_Line` | llr_12_help.11 | llr_12_help.11 | a short category description is carried on the record and shown in help |
| `test_category_descriptions.adb` | `Test_Long_Description_Next_Line` | llr_12_help.11 | llr_12_help.11 | a long category description is stored in full and shown in help |
| `test_category_descriptions.adb` | `Test_Multiline_Description` | llr_12_help.11 | llr_12_help.11 | a multi-line category description preserves LF and both lines render |
| `test_category_descriptions.adb` | `Test_Option_Category_Description` | llr_12_help.11 | llr_12_help.11 | an option category description is carried on the record and shown in help |
| `test_category_descriptions.adb` | `Test_Get_Returns_Empty_When_Not_Set` | llr_12_help.11 | llr_12_help.11 | Get_Category returns null when none was set |
| `test_category_descriptions.adb` | `Test_Set_Category_Convenience` | llr_12_help.11 | llr_12_help.11 | Set_Category with a description-bearing record stores and renders name plus description |
| `aclida_level_classification_tests.adb` | `Test_Sub_Command_Version_Option` | llr_15_diagnostics.1 | llr_8_parse.39 llr_8_parse.41 | Sub-command --version option (027 AC15) |
| `aclida_level_classification_tests.adb` | `Test_Builtin_Version_At_Sub_Level` | llr_15_diagnostics.1 | llr_8_parse.41 | Built-in --version at a sub level (027 AC14) |
| `aclida_level_classification_tests.adb` | `Test_Short_Spelling_Two_Shapes` | llr_15_diagnostics.1 | llr_8_parse.39 | One short spelling, two shapes (027 AC16) |
| `aclida_level_classification_tests.adb` | `Test_Direct_Mode_Sub_Command_Word` | llr_15_diagnostics.1 | llr_8_parse.7 llr_8_parse.8 | Direct mode sub-command word (CMD-006 AC1) |
| `aclida_level_classification_tests.adb` | `Test_Token_Locations` | llr_15_diagnostics.1 | none: lexer Source_Loc fields have no test-verified LLR; the DIAG-001 span payload is verified in aclida_diagnostics_rendering_tests | Token argv locations (DIAG-001) |
| `aclida_level_classification_tests.adb` | `Test_Token_Levels` | llr_15_diagnostics.1 | llr_8_parse.41 | Token levels (027 amended) |
| `aclida_help_examples_tests.adb` | `Test_Help_Shows_Examples` | llr_12_help.18 llr_21_command_ir_json_dump.19 | llr_12_help.18 | FUNC-HELP-019: Examples section, per command |
| `aclida_help_examples_tests.adb` | `Test_Get_Examples_In_Order` | llr_12_help.18 llr_21_command_ir_json_dump.19 | llr_12_help.18 | FUNC-HELP-019: Example_Count / Example_At in declaration order |
| `aclida_help_examples_tests.adb` | `Test_Builtin_Completion_Help` | llr_12_help.18 llr_21_command_ir_json_dump.19 | llr_12_help.18 | FUNC-HELP-019: completion --help examples with the program name |
| `aclida_help_examples_tests.adb` | `Test_Builtin_Help_Help` | llr_12_help.18 llr_21_command_ir_json_dump.19 | llr_12_help.18 | FUNC-HELP-019: help --help examples with the program name |
| `aclida_help_examples_tests.adb` | `Test_Dump_Carries_Examples` | llr_12_help.18 llr_21_command_ir_json_dump.19 | llr_21_command_ir_json_dump.19 | REQ-IRJSON-016: examples in the Command IR |
| `aclida_inherited_help_tests.adb` | `Test_Leaf_Lists_Ancestor_Options` | llr_21_command_ir_json_dump.20 | none: the Inherited Options help section is stated by review-verified llr_12_help.17 | FUNC-HELP-018: leaf lists ancestors' options, nearest first |
| `aclida_inherited_help_tests.adb` | `Test_Middle_Lists_Root_Options` | llr_21_command_ir_json_dump.20 | none: the Inherited Options help section is stated by review-verified llr_12_help.17 | FUNC-HELP-018: middle command lists the root's options |
| `aclida_inherited_help_tests.adb` | `Test_Root_Has_No_Section` | llr_21_command_ir_json_dump.20 | none: the Inherited Options help section is stated by review-verified llr_12_help.17 | FUNC-HELP-018: no section on the root |
| `aclida_inherited_help_tests.adb` | `Test_Section_Can_Be_Disabled` | llr_21_command_ir_json_dump.20 | none: the Inherited Options help section is stated by review-verified llr_12_help.17 | FUNC-HELP-018: Show_Inherited_Options False hides it |
| `aclida_inherited_help_tests.adb` | `Test_Dump_Marks_Non_Inheritable` | llr_21_command_ir_json_dump.20 | llr_21_command_ir_json_dump.20 | REQ-IRJSON-017: the dump marks the non-inheritable option |
| `aclida_application_diagnostics_tests.adb` | `Test_Report_Error` | llr_15_diagnostics.12 llr_15_diagnostics.9 llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.7 llr_3_hooks.8 | llr_15_diagnostics.9 | Report_Error on a captured handle (DIAG-009 AC1) |
| `aclida_application_diagnostics_tests.adb` | `Test_Set_Error` | llr_15_diagnostics.12 llr_15_diagnostics.9 llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.6 | Set_Error message as a diagnostic |
| `aclida_application_diagnostics_tests.adb` | `Test_Deprecated_Option` | llr_15_diagnostics.12 llr_15_diagnostics.9 llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.7 llr_3_hooks.8 | llr_15_diagnostics.12 | Deprecated option warning (DIAG-012) |
| `aclida_application_diagnostics_tests.adb` | `Test_Hooks_Dispatched` | llr_15_diagnostics.12 llr_15_diagnostics.9 llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.8 llr_3_hooks.10 | Hook points dispatched, finalize on all paths (HOOK-006) |
| `aclida_unicode_error_tests.adb` | `Test_Plain_Format_Survives` | none: TAG-GAP, no requirement cited by the legacy test | none: legacy Format_Error is not specified by any test-verified LLR (ADR-0019 byte preservation) | U+2026 and emoji ZWJ bytes survive Format_Error |
| `aclida_unicode_error_tests.adb` | `Test_Color_Format_Survives` | none: TAG-GAP, no requirement cited by the legacy test | none: legacy Format_Error_Color is not specified by any test-verified LLR | U+2026 and emoji ZWJ bytes survive Format_Error_Color |
| `aclida_unicode_error_tests.adb` | `Test_Color_Format_Has_ANSI` | none: TAG-GAP, no requirement cited by the legacy test | none: legacy Format_Error_Color ANSI gate is not specified by any test-verified LLR | Format_Error_Color still emits ANSI escapes (gate intact) |
| `aclida_unicode_help_tests.adb` | `Test_Ellipsis_Survives` | none: TAG-GAP, no requirement cited by the legacy test | llr_12_help.15 | U+2026 ellipsis bytes survive Renderer.Render |
| `aclida_unicode_help_tests.adb` | `Test_Emoji_ZWJ_Survives` | none: TAG-GAP, no requirement cited by the legacy test | llr_12_help.15 | Emoji ZWJ sequence bytes survive Renderer.Render |
| `aclida_unicode_help_tests.adb` | `Test_Renderer_Does_Not_Crash` | none: TAG-GAP, no requirement cited by the legacy test | none: robustness smoke test over Unicode input; no requirement states non-crash | Renderer.Render returns non-empty output for Unicode input |
| `aclida_utf8_argv_tests.adb` | `Test_Option_Value_Non_ASCII` | none: TAG-GAP, no requirement cited by the legacy test | none: non-ASCII argv binding has no dedicated test-verified LLR | --name café binds the same code points (no double encoding) |
| `aclida_utf8_argv_tests.adb` | `Test_Attached_Option_Value_Non_ASCII` | none: TAG-GAP, no requirement cited by the legacy test | none: non-ASCII attached-value binding has no dedicated test-verified LLR | --name=café binds the same code points (attached value) |
| `aclida_utf8_argv_tests.adb` | `Test_Positional_After_Delimiter_Non_ASCII` | none: TAG-GAP, no requirement cited by the legacy test | llr_8_parse.8 | -- café binds the same code points (positional after delimiter) |
