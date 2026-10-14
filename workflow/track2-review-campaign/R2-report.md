# R2 report — broad `--@covers` re-tagging of the `libs/cli` test suite

Worker: codeur-pi. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2`, branch
`track2/r2-retag`, from `track2/w2-integration` @ `448ca2f`.

Packet: `workflow/track2-review-campaign/R2-packet.md`.
Follow-up: human decision **A35 (2026-10-11)** — moving a suite banner's tag set to
routine level is not acceptable evidence; see § R2b below.

Commits:
- `2fc77db` — `test(cli): routine-level --@covers tags across the cli suite` (superseded)
- `5eb850a` — `test(cli): keep only the genuinely narrowed --@covers re-tags` (final code state)
- report commit on top (this file)

## What is actually in the final code state

Only **two** files differ from `448ca2f`; in both the tags were narrowed routine by
routine:

1. `aclida_root_command_tests.adb` — the 63 blanket `llr_12_help.9 llr_12_help.10`
   tags (packet obligation) were replaced with the statement each routine exercises
   (`llr_1_cmd.11`, `llr_1_cmd.16`, `llr_12_help.1/.8/.9/.10/.11`,
   `llr_7_exit_codes.16`) or an explicit `none:` reason. The two handler tests keep
   their W3-RF `none:` reason.
2. `aclida_concrete_conditions_effects_tests.adb` — the banner
   `llr_5_validation_callback_arg_ref.1` (callback access types) does not describe the
   file; routines test logical condition composition (`llr_9_val.14`), reusable
   effects (`llr_9_val.15`) and rule-based validation (`llr_9_val.16`), mapped by
   routine name.

Every other file that had its banner-note removed in `2fc77db` was **reverted to its
`448ca2f` state** (banner tags restored), because that edit had only moved the banner
tag set to routine level without narrowing. No test logic, assertion, registration or
`@relation` comment changed; the diff over `libs/cli/tests/src` is comment-only.

The nine config-v2 files were never touched (see § Excluded files).

## Before / after census (same W3 scripts, `448ca2f` → final state)

| Census item | Before (`448ca2f`) | After |
|---|---:|---:|
| registered test routines | 2053 | 2053 |
| routines with no `--@covers` tag | 0 | 0 |
| routines tagged `--@covers none:` | 259 | 275 |
| routines carrying an inherited/suite-banner tag | 875 | 753 |
| routines carrying a routine-level tag | 1178 | 1300 |
| `--@covers` lines in `libs/cli/tests/src` | 2069 | 2069 |
| tag ids not found in `requirements/` | 0 | 0 |
| tag ids on non-test-verified LLRs | 0 | 0 |
| test-verified LLRs (index) | 411 | 411 |
| reached **only** by inherited tags | 54 | 52 |
| reached only by routine-level tags | 138 | 141 |
| reached by both | 74 | 73 |
| reached by no cli tag | 145 | 145 |

The census was rebuilt from a fresh `inventory.json` (the W3 file was built at
`f0f3743` and no longer matched the W3-edited sources).

## LLRs that GAINED routine-level evidence (2)

`llr_12_help.10` (via `aclida_root_command_tests.adb`) and `llr_9_val.16` (via
`aclida_concrete_conditions_effects_tests.adb`). All other 52 only-inherited LLRs are
still reached only through banners and are queued in § R2b.

## LLRs that LOST all test evidence — **0**

`gmake trace-check` is `0 error(s), 0 warning(s)`; "reached by no cli tag" is
unchanged at 145.

## `none:` reasons (after), grouped

| count | payload (reason) |
|---:|---|
| 251 | `TAG-GAP, no requirement cited by the legacy test` |
| 3 | `RETIRED, FUNC-ENV-012 Group_ID part dropped (ADR-0033)` |
| 2 | `BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1` |
| 1 | `TAG-GAP (---invalid classification not specified by any requirement; pins current lexer behavior)` |
| 2 | handler dispatch is governed by the review-verified `llr_1_cmd.9` (existing W3-RF reason) |
| 2 | built-in flag deferred registration is governed by the review-verified `llr_1_cmd.12` / `llr_1_cmd.15` |
| 2 | deferred built-in registration is governed by the review-verified `llr_1_cmd.12` / `llr_1_cmd.15` |
| 2 | built-in flag conflict resolution is governed by the review-verified `llr_1_cmd.15` |
| 2 | the built-in version flag is governed by the review-verified `llr_1_cmd.10` |
| 6 | root author metadata has no test-verified requirement (`llr_21_command_ir_json_dump.14` covers only JSON emission) |
| 5 | arbitrary root metadata has no requirement |

## Excluded files — remaining gaps (follow-up, untouched)

| file | remaining |
|---|---|
| `aclida_help_topic_tests.adb` | 31 inherited tags; 6 LLRs (`llr_13_help_topics.3/.5/.6/.7/.8/.9`) reached only through the banner |
| `aclida_parse_diagnostics_tests.adb` | 14 inherited tags (`llr_8_parse.17/.18/.33/.34/.35/.39/.40/.41`) |
| `aclida_completion_runtime_tests.adb` | 4 inherited tags (`llr_20_shell.28/.29`) |
| `aclida_help_tests.adb` | 3 inherited tags (`llr_12_help.4`) |
| `aclida_error_tests.adb` | 26 `--@covers none: TAG-GAP` routines |
| `aclida_suggestions_tests.adb` | 21 `--@covers none: TAG-GAP` routines |
| `aclida_unified_defaults_tests.adb`, `aclida_help_facade_tests.adb`, `aclida_cli_tests.adb` | no tag gap |

## Raw gate counts (final state)

1. `gmake test` — exit 0; per suite (Total / Failed Assertions / Unexpected Errors):
   cli 2067/0/0, docgen 311/0/0, style 182/0/0, reflow 87/0/0, common 90/0/0,
   aclida_terminal 28/0/0. Counts equal `448ca2f`.
2. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written.

## R2b grouping

The remaining **911** routines (701 banner-tag routines + 210 `TAG-GAP` routines) that
need a genuine per-routine narrowing, split into four balanced groups for parallel
work. Counts are routine counts (banner + gap). Banner tags are the sets currently in
use; `TAG-GAP` files have no banner tag. The nine config-v2 files are excluded.

### Group A — lexer / parser / AST / POSIX / command resolution (241)
- `aclida_cli_parsing_lexer_tests.adb` — 59 — banners `llr_8_parse.1`, `.22`, `.45`, `.46`, `.47`, `.48`, `.49`, `.50`
- `aclida_cli_parsing_parser_tests.adb` — 43 — banners `llr_8_parse.12`, `.48`, `.49`, `.50`, `.51`
- `aclida_posix_compliance_tests.adb` — 51 — all `TAG-GAP`
- `aclida_command_tests.adb` — 42 — banner `llr_8_parse.7 llr_8_parse.8`
- `aclida_arity_tests.adb` — 38 — banners `llr_8_parse.16`, `.17`, `.18`, `.29`–`.32`
- `aclida_arguments_tests.adb` — 8 — banners `llr_8_parse.19`, `.12`; `llr_9_val.8/.9`
- LLR files: `llr_8_parse.yaml`, `llr_1_cmd.yaml`, `llr_9_val.yaml`

### Group B — commands / options / serialization / integration / completions (233)
- `aclida_completion_tests.adb` — 65 — all `TAG-GAP` (feature is covered by `llr_20_shell.*`)
- `aclida_integration_tests.adb` — 46 — banner `llr_12_help.3`; 1 `TAG-GAP`
- `aclida_command_options_tests.adb` — 45 — banners `llr_8_parse.12`, `.14`, `.15`
- `aclida_command_serialization_tests.adb` — 42 — banners `llr_21_command_ir_json_dump.4`–`.13`, `.18`, `.21`
- `aclida_shortcuts_tests.adb` — 30 — banner `llr_20_shell.22 llr_20_shell.23`
- `aclida_unicode_completion_tests.adb` — 3 — all `TAG-GAP`
- `aclida_cli_hooks_tests.adb` — 2 — all `TAG-GAP` (hook-vector/context backlog)
- LLR files: `llr_21_command_ir_json_dump.yaml`, `llr_20_shell.yaml`, `llr_8_parse.yaml`, `llr_12_help.yaml`, `llr_1_cmd.yaml`, `llr_3_hooks.yaml`

### Group C — types / typed env vars / validation / constraints (215)
- `aclida_typed_env_vars_tests.adb` — 46 — banners `llr_17_env.1`, `.7`–`.13`, `.16`–`.27`, `.31`
- `aclida_validation_tests.adb` — 28 — banners `llr_9_val.7`, `.14`, `.15`
- `aclida_typed_constraints_tests.adb` — 18 — banner `llr_9_val.12 llr_9_val.13`
- `aclida_types_constrained_enumerations_tests.adb` — 17 — all `TAG-GAP`
- `aclida_types_constrained_integers_tests.adb` — 17 — all `TAG-GAP`
- `aclida_constraint_introspection_tests.adb` — 15 — banners `llr_9_val.3`, `.4`, `.13`, `.16`
- `aclida_types_constrained_modular_tests.adb` — 15 — all `TAG-GAP`
- `aclida_types_constrained_floats_tests.adb` — 14 — all `TAG-GAP`
- `aclida_types_constrained_fixed_point_tests.adb` — 13 — all `TAG-GAP`
- `aclida_constraint_diagnostics_tests.adb` — 11 — banners `llr_15_diagnostics.7`; `llr_9_val.3/.4/.16/.17`
- `aclida_constrained_enum_description_tests.adb` — 10 — banner `llr_11_constrained_enumerations.5–.8`
- `aclida_constrained_enum_alias_tests.adb` — 8 — banner `llr_11_constrained_enumerations.1–.4`
- `aclida_enum_description_help_tests.adb` — 3 — banner `llr_11_constrained_enumerations.5–.8`
- LLR files: `llr_17_env.yaml`, `llr_9_val.yaml`, `llr_11_constrained_enumerations.yaml`, `llr_10_constrained_strings.yaml`, `llr_15_diagnostics.yaml`

### Group D — env prefix/mapping / diagnostics / help / execution / misc (222)
- `aclida_execution_tests.adb` — 36 — banners `llr_6_execution_context_narrow.4`, `.11`; `llr_1_cmd.17`, `.19`
- `aclida_env_prefix_runtime_tests.adb` — 27 — banner `llr_18_env_prefix_binding.1–.8`
- `aclida_value_providers_tests.adb` — 26 — banners `llr_20_shell.3`, `.15`; `llr_8_parse.17/.18/.29–.32`
- `aclida_env_mapping_tests.adb` — 24 — banners `llr_20_shell.3`, `.6`, `.7`; `llr_18_env_prefix_binding.4`
- `aclida_exit_code_tests.adb` — 23 — banners `llr_7_exit_codes.2`–`.8`, `.11`, `.12`, `.16`; `llr_12_help.22/.23`; `llr_3_hooks.14`
- `aclida_environment_tests.adb` — 19 — banners `llr_20_shell.6`, `.8`; `llr_18_env_prefix_binding.4`
- `aclida_diagnostics_rendering_tests.adb` — 14 — banner `llr_15_diagnostics.4 llr_15_diagnostics.6`
- `aclida_help_layout_tests.adb` — 9 — banners `llr_12_help.8`, `.15`, `.16`; `llr_21_command_ir_json_dump.18`
- `aclida_type_info_tests.adb` — 8 — banner `llr_12_help.6`
- `test_category_descriptions.adb` — 7 — banner `llr_12_help.11`
- `aclida_level_classification_tests.adb` — 6 — banner `llr_15_diagnostics.1`
- `aclida_help_examples_tests.adb` — 5 — banners `llr_12_help.18`; `llr_21_command_ir_json_dump.19`
- `aclida_inherited_help_tests.adb` — 5 — banner `llr_21_command_ir_json_dump.20`
- `aclida_application_diagnostics_tests.adb` — 4 — banner `llr_15_diagnostics.9/.12`; `llr_3_hooks.7–.10`
- `aclida_unicode_error_tests.adb` — 3 — all `TAG-GAP`
- `aclida_unicode_help_tests.adb` — 3 — all `TAG-GAP`
- `aclida_utf8_argv_tests.adb` — 3 — all `TAG-GAP`
- LLR files: `llr_18_env_prefix_binding.yaml`, `llr_20_shell.yaml`, `llr_15_diagnostics.yaml`, `llr_3_hooks.yaml`, `llr_6_execution_context_narrow.yaml`, `llr_1_cmd.yaml`, `llr_7_exit_codes.yaml`, `llr_12_help.yaml`, `llr_21_command_ir_json_dump.yaml`, `llr_8_parse.yaml`, `llr_16_i18n.yaml`

Group totals: A 241, B 233, C 215, D 222 (sum 911).
