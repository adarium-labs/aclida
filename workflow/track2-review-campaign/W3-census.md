# W3 phase 1 — mechanical census of the AUnit suite (`libs/cli/tests/src`)

Worker: codeur-pi, branch `track2/w3-review` (from `track2/w2-integration` @ `f0f3743`). This is a **measurement**: no test, source, requirement or doc was modified. All scripts and raw JSON live beside this report in `workflow/track2-review-campaign/W3-census/`.

Scope: `libs/cli/tests/src/**` (87 `.adb`), plus the probe wiring under `libs/cli/tests/probe_help_surface/` and `libs/cli/tests/scripts/` read for context. Requirements index built from `requirements/llr/*.yaml` + `requirements/backlog/llr/*.yaml`.

Runner baseline: `Total Tests Run: 2055` (full suite, `standard` backend).

## Summary

| # | Census item | Count | Headline |
|---|---|---|---|
| 1 | Inventory & registration | 2041 test routines + 14 wrappers = 2055 | **reconciles exactly** with the runner |
| 2 | Vacuous / always-true assertions | 43 routines (43 `Assert(True)`) + 62 `condition is always True` + 24 `can only be False` | carried W3-P1 confirmed **and widened** |
| 3 | Routines with no assertion | 3 | 73 more assert only through a helper |
| 4 | Exception swallowing / expected-exception | 1 suspect | no `when others => null`, no other silent handler |
| 5 | Trace tags / TAG-GAP / inherited | 257 TAG-GAP routines, 896 inherited | 0 unknown ids, 0 non-test ids, 0 untagged routines |
| 6 | Duplicates & dead code | 1 dead helper, 32 names across files | no identical bodies, no unregistered file |
| 7 | Runtime-only defects | 7 reserved-code uses (all rejection tests), 141 globals | best effort; no out-of-range initialiser found |
| 8 | Weakening signals | 39 keyword lines | 0 commented-out `Assert` |
| 9 | Size & shape | 4 files >2000 lines | longest routine 132 lines |
| 10 | Test-crate style warnings | 2786 diagnostics | 2057 `-gnatyc` = one per `--@covers` tag |

## Census items

### 1. Inventory and registration

`extract_inventory.py` parses every `procedure`/`function` body (paren-depth, so `;` inside a formal list does not terminate the declaration), classifies a `Test_*` body as a **test routine** when its parameter is an AUnit fixture (`AUnit.Test_Cases.Test_Case'Class` or a `*_Test` type, matching the trace chain's `test_type_pattern`), and records every `Add_Routine` site.

- physical `Test_*` bodies: **2060**
- genuine test routines (AUnit fixture parameter): **2041**
- `Test_*` helpers/callbacks (fixture callbacks + parameterless wrappers): **19**
- registered `Wrap_*` wrappers (each calls one parameterless `Test_*`): **14**
- textual `Add_Routine` call sites: 1138; distinct targets 1093
- runner `Total Tests Run`: **2055**
- reconciliation: `2041 + 14 = 2055` = runner — **delta 0**.

The 14 wrapper cases are all in `aclida_execution_context_narrow_tests.adb`: a `Wrap_*` routine is registered and calls a parameterless `Test_*` helper. Registration is table-driven in places (one body run under several labels), but the distinct-routine count still equals the runner count.

Defined-but-never-registered `Test_*`: **0**.

| file | lines | test routines | helpers |
|---|---:|---:|---:|
| `aclida_completion_tests.adb` | 3742 | 122 | 21 |
| `aclida_help_pipeline_tests.adb` | 2660 | 79 | 2 |
| `aclida_command_serialization_tests.adb` | 2432 | 42 | 14 |
| `aclida_i18n_tests.adb` | 2174 | 51 | 1 |
| `aclida_cli_hooks_tests.adb` | 1963 | 76 | 27 |
| `aclida_types_constrained_strings_tests.adb` | 1886 | 80 | 10 |
| `aclida_root_command_tests.adb` | 1667 | 65 | 1 |
| `aclida_option_arity_tests.adb` | 1536 | 46 | 11 |
| `aclida_integration_tests.adb` | 1522 | 46 | 12 |
| `aclida_env_prefix_runtime_tests.adb` | 1492 | 27 | 7 |
| `aclida_help_layout_tests.adb` | 1467 | 27 | 8 |
| `aclida_captured_run_tests.adb` | 1417 | 31 | 22 |
| `aclida_cli_parsing_lexer_tests.adb` | 1382 | 67 | 3 |
| `aclida_cli_parsing_parser_tests.adb` | 1345 | 57 | 1 |
| `aclida_help_topic_tests.adb` | 1303 | 32 | 11 |
| `aclida_execution_tests.adb` | 1289 | 45 | 30 |
| `aclida_delimiter_dispatch_tests.adb` | 1252 | 39 | 11 |
| `aclida_typed_env_vars_tests.adb` | 1251 | 52 | 10 |
| `aclida_optional_value_tests.adb` | 1243 | 28 | 10 |
| `aclida_concrete_conditions_effects_tests.adb` | 1223 | 62 | 3 |
| `aclida_help_facade_tests.adb` | 1168 | 31 | 3 |
| `aclida_option_delimiter_tests.adb` | 1104 | 24 | 7 |
| `aclida_command_tests.adb` | 1055 | 42 | 0 |
| `aclida_occurrence_policy_tests.adb` | 1049 | 34 | 6 |
| `aclida_exit_code_tests.adb` | 1016 | 28 | 8 |
| `aclida_shortcuts_tests.adb` | 992 | 30 | 4 |
| `aclida_command_options_tests.adb` | 943 | 48 | 0 |
| `aclida_arity_tests.adb` | 914 | 43 | 9 |
| `aclida_validation_callback_arg_ref_tests.adb` | 878 | 27 | 5 |
| `aclida_constraint_diagnostics_tests.adb` | 809 | 18 | 5 |
| `aclida_value_providers_tests.adb` | 792 | 30 | 1 |
| `aclida_command_serialization_aclida2_tests.adb` | 790 | 8 | 3 |
| `aclida_help_tests.adb` | 773 | 13 | 4 |
| `aclida_validation_tests.adb` | 765 | 30 | 5 |
| `aclida_posix_compliance_tests.adb` | 746 | 51 | 1 |
| `aclida_parse_diagnostics_tests.adb` | 725 | 19 | 5 |
| `aclida_env_mapping_tests.adb` | 701 | 24 | 5 |
| `aclida_cli_prerequisites_tests.adb` | 688 | 16 | 8 |
| `aclida_occurrence_help_ir_tests.adb` | 663 | 14 | 3 |
| `aclida_constraint_introspection_tests.adb` | 634 | 15 | 5 |
| `aclida_error_tests.adb` | 613 | 27 | 7 |
| `aclida_diagnostics_rendering_tests.adb` | 609 | 14 | 2 |
| `aclida_environment_tests.adb` | 590 | 19 | 4 |
| `aclida_conflict_resolution_tests.adb` | 585 | 19 | 2 |
| `aclida_execution_context_narrow_tests.adb` | 573 | 0 | 15 |
| `aclida_command_serialization_authors_tests.adb` | 553 | 6 | 2 |
| `aclida_types_constrained_integers_tests.adb` | 551 | 17 | 4 |
| `aclida_option_level_binding_tests.adb` | 507 | 12 | 7 |
| `aclida_env_tests.adb` | 499 | 23 | 0 |
| `aclida_types_constrained_enumerations_tests.adb` | 494 | 17 | 3 |
| `aclida_scoped_constraints_tests.adb` | 457 | 8 | 6 |
| `aclida_scoped_env_tests.adb` | 448 | 9 | 4 |
| `aclida_typed_constraints_tests.adb` | 447 | 18 | 4 |
| `aclida_types_constrained_modular_tests.adb` | 439 | 15 | 3 |
| `aclida_unknown_parameter_tests.adb` | 435 | 19 | 0 |
| `aclida_completion_runtime_tests.adb` | 432 | 8 | 7 |
| `aclida_types_constrained_fixed_point_tests.adb` | 430 | 13 | 3 |
| `aclida_types_constrained_floats_tests.adb` | 423 | 14 | 3 |
| `aclida_constrained_enum_description_tests.adb` | 413 | 10 | 3 |
| `aclida_arguments_tests.adb` | 405 | 11 | 1 |
| `aclida_suggestions_tests.adb` | 400 | 21 | 4 |
| `aclida_typed_relationships_tests.adb` | 370 | 16 | 3 |
| `aclida_handler_captured_arg_access_tests.adb` | 364 | 8 | 3 |
| `aclida_type_info_tests.adb` | 326 | 8 | 1 |
| `aclida_doc_facts_tests.adb` | 321 | 5 | 6 |
| `aclida_declaration_checks_tests.adb` | 319 | 5 | 13 |
| `aclida_run_reset_tests.adb` | 308 | 8 | 3 |
| `aclida_help_stack_probe_tests.adb` | 297 | 3 | 1 |
| `aclida_radix_literal_tests.adb` | 297 | 6 | 5 |
| `test_category_descriptions.adb` | 295 | 7 | 0 |
| `aclida_application_diagnostics_tests.adb` | 290 | 4 | 10 |
| `aclida_occurrence_test_support.adb` | 279 | 0 | 8 |
| `aclida_level_classification_tests.adb` | 271 | 6 | 3 |
| `aclida_inherited_help_tests.adb` | 260 | 5 | 4 |
| `aclida_constrained_enum_alias_tests.adb` | 246 | 8 | 1 |
| `aclida_help_examples_tests.adb` | 245 | 6 | 4 |
| `aclida_cli_tests.adb` | 209 | 0 | 1 |
| `aclida_unified_defaults_tests.adb` | 190 | 9 | 0 |
| `aclida_integration_support.adb` | 185 | 0 | 7 |
| `aclida_help_encoding_tests.adb` | 181 | 3 | 2 |
| `aclida_unicode_error_tests.adb` | 179 | 3 | 1 |
| `aclida_utf8_argv_tests.adb` | 179 | 3 | 2 |
| `aclida_unicode_help_tests.adb` | 171 | 3 | 1 |
| `aclida_enum_description_help_tests.adb` | 141 | 3 | 0 |
| `aclida_unicode_completion_tests.adb` | 128 | 3 | 1 |
| `aclida-cli-help-builder-test_seam.adb` | 72 | 0 | 2 |
| `aclida-cli-help-test_seam.adb` | 67 | 0 | 2 |

### 2. Vacuous or always-true assertions

`analyze_assertions.py` scans each routine body for `Assert (True`, `Assert (not False)` and `Assert (X = X)`. Independently, the compiler's constant-folding warnings (`parse_style_warnings.py`) are the authoritative evidence: `condition is always True` and `condition can only be False`.

**Source patterns: 43 routines, 43 hits** (all `Assert(True)`):

- `aclida_conflict_resolution_tests.adb:159` `Test_Add_Flag_To_Subcommand` — L174
- `aclida_conflict_resolution_tests.adb:178` `Test_Add_Option_To_Subcommand` — L189
- `aclida_conflict_resolution_tests.adb:193` `Test_Add_Typed_Option_To_Subcommand` — L208
- `aclida_conflict_resolution_tests.adb:513` `Test_Root_Only_Flag_Still_Works` — L525
- `aclida_conflict_resolution_tests.adb:529` `Test_Root_Only_Option_Still_Works` — L539
- `aclida_env_tests.adb:376` `Test_Alias_Registration_Accepted` — L385
- `aclida_env_tests.adb:389` `Test_Case_Differing_Alias_Same_Value_Is_No_Op` — L399
- `aclida_root_command_tests.adb:866` `Test_Set_Root_Handler` — L875
- `aclida_root_command_tests.adb:878` `Test_Set_Subcommand_Handler` — L892
- `aclida_typed_relationships_tests.adb:81` `Test_Create_Mutually_Exclusive` — L91
- `aclida_typed_relationships_tests.adb:94` `Test_Create_At_Least_One` — L103
- `aclida_typed_relationships_tests.adb:106` `Test_Create_Exactly_One` — L117
- `aclida_typed_relationships_tests.adb:120` `Test_Create_Co_Occurring` — L129
- `aclida_typed_relationships_tests.adb:132` `Test_Create_Requires_Single` — L141
- `aclida_typed_relationships_tests.adb:144` `Test_Create_Requires_Multiple` — L154
- `aclida_typed_relationships_tests.adb:157` `Test_Create_Implies` — L166
- `aclida_typed_relationships_tests.adb:169` `Test_Create_Conflicts` — L178
- `aclida_typed_relationships_tests.adb:220` `Test_When_Less_Than_Requires` — L230
- `aclida_typed_relationships_tests.adb:233` `Test_When_Less_Than_Forbids` — L243
- `aclida_typed_relationships_tests.adb:246` `Test_When_Greater_Than_Requires` — L256
- `aclida_typed_relationships_tests.adb:259` `Test_When_Greater_Than_Forbids` — L269
- `aclida_typed_relationships_tests.adb:272` `Test_When_In_Range_Requires` — L282
- `aclida_typed_relationships_tests.adb:285` `Test_When_In_Range_Forbids` — L295
- `aclida_typed_relationships_tests.adb:327` `Test_When_Value_Requires` — L341
- `aclida_typed_relationships_tests.adb:344` `Test_When_Value_Forbids` — L355
- `aclida_types_constrained_strings_tests.adb:1076` `Test_No_Builtin_Regex_Function` — L1084
- `aclida_types_constrained_strings_tests.adb:1358` `Test_Constraints_Returns_Builder` — L1365
- `aclida_types_constrained_strings_tests.adb:1369` `Test_Builder_Equals_Compiles` — L1377
- `aclida_types_constrained_strings_tests.adb:1381` `Test_Builder_Not_Equals_Compiles` — L1389
- `aclida_types_constrained_strings_tests.adb:1393` `Test_Builder_One_Of_Compiles` — L1403
- `aclida_types_constrained_strings_tests.adb:1407` `Test_Builder_Length_Conditions_Compile` — L1419
- `aclida_types_constrained_strings_tests.adb:1423` `Test_Builder_Prefix_Suffix_Contains_Compile` — L1433
- `aclida_types_constrained_strings_tests.adb:1437` `Test_Builder_Character_Conditions_Compile` — L1447
- `aclida_types_constrained_strings_tests.adb:1452` `Test_Builder_Has_No_Regex_Operation` — L1460
- `aclida_types_constrained_strings_tests.adb:1520` `Test_When_Value_Requires_Compiles` — L1531
- `aclida_types_constrained_strings_tests.adb:1535` `Test_When_Value_Forbids_Compiles` — L1546
- `aclida_types_constrained_strings_tests.adb:1550` `Test_When_Not_Value_Helpers_Compile` — L1564
- `aclida_types_constrained_strings_tests.adb:1568` `Test_When_One_Of_Helpers_Compile` — L1581
- `aclida_types_constrained_strings_tests.adb:1585` `Test_When_Length_Helpers_Compile` — L1604
- `aclida_types_constrained_strings_tests.adb:1608` `Test_When_Starts_With_Helpers_Compile` — L1620
- `aclida_types_constrained_strings_tests.adb:1624` `Test_When_Ends_With_Helpers_Compile` — L1636
- `aclida_types_constrained_strings_tests.adb:1640` `Test_When_Contains_Helpers_Compile` — L1652
- `aclida_value_providers_tests.adb:344` `Test_Register_Three_Providers` — L360

**Compiler constant-folding warnings: 62 `condition is always True`, 24 `condition can only be False`.** Per file:

| file | always True | can only be False | likeliest routine(s) |
|---|---:|---:|---|
| `aclida_completion_tests.adb` | 21 | 12 | |
| `aclida_unified_defaults_tests.adb` | 12 | 2 | |
| `aclida_root_command_tests.adb` | 6 | 5 | |
| `aclida_cli_hooks_tests.adb` | 6 | 0 | |
| `aclida_validation_callback_arg_ref_tests.adb` | 6 | 0 | |
| `aclida_help_topic_tests.adb` | 4 | 1 | |
| `aclida_command_serialization_tests.adb` | 4 | 1 | |
| `aclida_exit_code_tests.adb` | 3 | 2 | |
| `aclida_integration_tests.adb` | 0 | 1 | |

Full file:line lists are in `style_warnings.json` (`interesting.always_true`, `interesting.can_only_be_false`). The `-gnatwc` warnings include conditions outside `Assert` too; the `Assert(True)` list above is the assertion-only subset.

#### Carried item W3-P1 — `aclida_typed_relationships_tests.adb`

**Confirmed and widened.** The file has 16 test routines; **all 16** assert `Assert (True, "… rule created successfully")` and nothing else, and all 16 `Rule` locals are `assigned but never read` (`-gnatwm`, 18 warnings in this file). Every routine carries `--@covers llr_9_val.16 llr_9_val.17` plus the `(covers inherited from the suite banner above; review)` note. Both LLRs are `verification: test`, `status: implemented` (`.16` = rule-based constraint validation, `.17` = validation executes after parsing). The tests exercise only that the rule-builder calls do not raise — they never validate a parse. This is the strongest single hotspot in the suite.

### 3. Routines with no assertion at all

A routine asserts if its body contains `Assert`/`AUnit.Assertions`, **or** it calls a file-local helper that does (fixpoint over the local call graph). Helpers treated as asserting: any local subprogram whose body reaches an `Assert`. 73 routines assert **only** through such a helper.

**No assertion: 3**

- `aclida_command_serialization_tests.adb:1227` `Test_Identity_And_Structural_Escapes`
- `aclida_command_serialization_tests.adb:1375` `Test_Structural_Balance_Multiple_Docs`
- `aclida_integration_tests.adb:1444` `Test_Parser_Error_Recovery`

`aclida_integration_tests.adb:1444 Test_Parser_Error_Recovery` and the two `aclida_command_serialization_tests` routines assert through no local helper either; they run code and check nothing.

### 4. Exception swallowing and expected-exception tests

- routines containing an `exception` block: 60
- `when others => null;`: **0**
- handlers that neither assert nor re-raise: **1**
- expected-exception tests with no `Assert (False, …)` after the call: **1**

- `aclida_help_tests.adb:570` `Test_Description_Preserves_Non_Latin1` — handlers ['Ada.IO_Exceptions.Data_Error']; the `begin` block has no `Assert (False)`, so the test passes whether or not the exception is raised.

The remaining 59 handlers either assert in the handler, re-raise, or have a `begin`-block `Assert (False, …)` guard. No other swallowing pattern was found.

### 5. Trace tags, TAG-GAP and the inherited census

`census_tags.py` scans each `Test_*` body for `--@covers`, splits the payload, and checks the id against `requirements_index.json` (590 LLR statements: 411 `test`, 179 `review`; 14 backlog). "Inherited" = the tag immediately followed by the `(covers inherited from the suite banner above; review)` note.

- `--@covers` lines in `libs/cli/tests/src`: **2057**
- test routines with **no tag**: **0**
- routines tagged `--@covers none:` (derived): **257** — 252 `TAG-GAP`, 2 `BACKLOG`, 3 `RETIRED`
- routines carrying an **inherited** tag: **896**
- routines carrying a **routine-level** tag: 1145
- ids not found in `requirements/`: **0**
- ids on LLRs whose `verification` is not `test`: **0**

Repo-wide `--@covers none: TAG-GAP` (all test crates) is **468** (matches the R2 plan); the cli suite holds 252 of them. Inherited notes: 896 in cli, 946 repo-wide.

**Test-verified LLRs reached by cli tags** (411 total incl. 14 backlog; repo-wide the trace report has 397 chain LLRs with test evidence):

| reached by | LLRs |
|---|---:|
| an inherited tag only | 55 |
| a routine-level tag only | 137 |
| both | 74 |
| no cli tag (other crates / CODE / backlog) | 145 |

`only_inherited` is the R2 re-tagging queue in cli: `llr_11_constrained_enumerations.5`, `llr_11_constrained_enumerations.6`, `llr_11_constrained_enumerations.7`, `llr_11_constrained_enumerations.8`, `llr_12_help.10`, `llr_12_help.16`, `llr_13_help_topics.3`, `llr_13_help_topics.5`, `llr_13_help_topics.6`, `llr_13_help_topics.7`, `llr_13_help_topics.8`, `llr_13_help_topics.9`, `llr_15_diagnostics.1`, `llr_15_diagnostics.12`, `llr_15_diagnostics.4`, `llr_15_diagnostics.6`, `llr_15_diagnostics.9`, `llr_17_env.10`, `llr_17_env.11`, `llr_17_env.12`, `llr_17_env.13`, `llr_17_env.16`, `llr_17_env.17`, `llr_17_env.25`, `llr_18_env_prefix_binding.1`, `llr_18_env_prefix_binding.2`, `llr_18_env_prefix_binding.3`, `llr_18_env_prefix_binding.4`, `llr_18_env_prefix_binding.5`, `llr_18_env_prefix_binding.6`, `llr_18_env_prefix_binding.7`, `llr_18_env_prefix_binding.8`, `llr_20_shell.22`, `llr_20_shell.23`, `llr_21_command_ir_json_dump.10`, `llr_21_command_ir_json_dump.11`, `llr_21_command_ir_json_dump.18`, `llr_21_command_ir_json_dump.19`, `llr_21_command_ir_json_dump.21`, `llr_21_command_ir_json_dump.5`, `llr_21_command_ir_json_dump.6`, `llr_21_command_ir_json_dump.7`, `llr_21_command_ir_json_dump.9`, `llr_7_exit_codes.11`, `llr_7_exit_codes.12`, `llr_7_exit_codes.2`, `llr_7_exit_codes.4`, `llr_7_exit_codes.6`, `llr_7_exit_codes.8`, `llr_8_parse.14`, `llr_8_parse.19`, `llr_9_val.12`, `llr_9_val.13`, `llr_9_val.16`, `llr_9_val.7`.

TAG-GAP routines (full list):

- `aclida_cli_hooks_tests.adb:1036` `Test_Hook_Vector_Is_Formal_Container`
- `aclida_cli_hooks_tests.adb:1049` `Test_Hook_Context_Is_Formal_Container`
- `aclida_completion_tests.adb:180` `Test_Value_Hint_Kind_Values`
- `aclida_completion_tests.adb:209` `Test_Completion_Directive_Constants`
- `aclida_completion_tests.adb:221` `Test_Directive_Combination`
- `aclida_completion_tests.adb:229` `Test_Completion_Item_Creation`
- `aclida_completion_tests.adb:239` `Test_Empty_Result`
- `aclida_completion_tests.adb:248` `Test_Single_Result`
- `aclida_completion_tests.adb:259` `Test_Append_And_Item_Count`
- `aclida_completion_tests.adb:308` `Test_Completion_Provider_Access_Type`
- `aclida_completion_tests.adb:316` `Test_Completion_Provider_Assignment`
- `aclida_completion_tests.adb:355` `Test_Shell_Kind_Enum_Values`
- `aclida_completion_tests.adb:372` `Test_Parse_Shell_Name_Values`
- `aclida_completion_tests.adb:438` `Test_Create_Argument_With_Value_Hint`
- `aclida_completion_tests.adb:447` `Test_Create_Argument_With_Completion_Provider`
- `aclida_completion_tests.adb:461` `Test_Create_Option_With_Value_Hint`
- `aclida_completion_tests.adb:471` `Test_Set_And_Get_Value_Hint`
- `aclida_completion_tests.adb:481` `Test_Set_And_Get_Completion_Provider`
- `aclida_completion_tests.adb:493` `Test_Default_Completion_Metadata`
- `aclida_completion_tests.adb:563` `Test_Context_Subcommand_With_Empty_Prefix`
- `aclida_completion_tests.adb:587` `Test_Context_Option_Value_After_Long_Option`
- `aclida_completion_tests.adb:609` `Test_Context_After_Double_Dash`
- `aclida_completion_tests.adb:633` `Test_Context_Option_Prefix`
- `aclida_completion_tests.adb:650` `Test_Context_Flag_Then_Next_Word`
- `aclida_completion_tests.adb:674` `Test_Context_Consumed_Option_Value`
- `aclida_completion_tests.adb:788` `Test_Provider_Invoked_For_Option_Value`
- `aclida_completion_tests.adb:817` `Test_Value_Hint_For_Option_Value`
- `aclida_completion_tests.adb:843` `Test_File_Hint_Directive`
- `aclida_completion_tests.adb:856` `Test_Dir_Hint_Directive`
- `aclida_completion_tests.adb:869` `Test_File_And_Dir_Hints_Differ`
- `aclida_completion_tests.adb:879` `Test_Positional_Returns_Empty`
- `aclida_completion_tests.adb:896` `Test_Hidden_And_Deprecated_Options_Filtered`
- `aclida_completion_tests.adb:968` `Test_Global_Option_On_Subcommand`
- `aclida_completion_tests.adb:988` `Test_Version_In_Root_Completions`
- `aclida_completion_tests.adb:1004` `Test_Version_Not_On_Subcommand`
- `aclida_completion_tests.adb:1062` `Test_Complete_Not_Hijacked_By_Help`
- `aclida_completion_tests.adb:1071` `Test_Complete_Not_Hijacked_By_Version`
- `aclida_completion_tests.adb:1080` `Test_Normal_Help_Still_Works`
- `aclida_completion_tests.adb:1089` `Test_Normal_Version_Still_Works`
- `aclida_completion_tests.adb:1133` `Test_Cursor_At_Last_Word`
- `aclida_completion_tests.adb:1155` `Test_Cursor_Mid_Line`
- `aclida_completion_tests.adb:1180` `Test_Cursor_At_First_Word`
- `aclida_completion_tests.adb:1280` `Test_Format_Output_Trims_Default_Directive`
- `aclida_completion_tests.adb:1290` `Test_Format_Output_With_Items`
- `aclida_completion_tests.adb:1306` `Test_Bash_Script_Contains_Shell_Env`
- `aclida_completion_tests.adb:1315` `Test_Zsh_Script_Contains_Shell_Env`
- `aclida_completion_tests.adb:1324` `Test_Fish_Script_Contains_Shell_Env`
- `aclida_completion_tests.adb:1333` `Test_Powershell_Script_Contains_Shell_Env`
- `aclida_completion_tests.adb:1343` `Test_Bash_Format_Output_With_Items`
- `aclida_completion_tests.adb:1353` `Test_Zsh_Format_Output_With_Items`
- `aclida_completion_tests.adb:1364` `Test_Fish_Format_Output_With_Items`
- `aclida_completion_tests.adb:1384` `Test_Powershell_Format_Output_With_Items`
- `aclida_completion_tests.adb:1404` `Test_Generate_Completions_Excludes_Hidden_Commands`
- `aclida_completion_tests.adb:1429` `Test_Generate_Script_Does_Not_Expose_Complete_Command`
- `aclida_completion_tests.adb:1561` `Test_Bash_Generated_Script_Passes_Syntax_Check`
- `aclida_completion_tests.adb:1596` `Test_Bash_Script_Declares_Completion_Function`
- `aclida_completion_tests.adb:1609` `Test_Bash_Script_Registers_Complete_Builtin`
- `aclida_completion_tests.adb:1630` `Test_Bash_Completion_Function_Populates_COMPREPLY`
- `aclida_completion_tests.adb:1778` `Test_Zsh_Generated_Script_Passes_Syntax_Check`
- `aclida_completion_tests.adb:1832` `Test_Bash_Script_Passes_Shellcheck`
- `aclida_completion_tests.adb:1870` `Test_Positional_Args_Demo_Version_And_Validation`
- `aclida_completion_tests.adb:2173` `Test_Zsh_Script_Registers_Compdef`
- `aclida_completion_tests.adb:2185` `Test_Bash_Script_Is_Self_Contained`
- `aclida_completion_tests.adb:2199` `Test_Bash_Script_Drops_Program_Name`
- `aclida_completion_tests.adb:2212` `Test_Zsh_Script_Drops_Program_Name`
- `aclida_completion_tests.adb:2225` `Test_Fish_Script_Drops_Program_Name`
- `aclida_completion_tests.adb:2241` `Test_Powershell_Script_Drops_Program_Name`
- `aclida_error_tests.adb:63` `Test_Make_Basic_Error`
- `aclida_error_tests.adb:72` `Test_Make_Error_With_Context`
- `aclida_error_tests.adb:84` `Test_All_Categories`
- `aclida_error_tests.adb:139` `Test_Unknown_Command_With_Suggestion`
- `aclida_error_tests.adb:154` `Test_Unknown_Command_No_Suggestion`
- `aclida_error_tests.adb:167` `Test_Unknown_Option_With_Suggestion`
- `aclida_error_tests.adb:179` `Test_Unknown_Option_Multiple_Suggestions`
- `aclida_error_tests.adb:227` `Test_Command_Path_In_Error`
- `aclida_error_tests.adb:237` `Test_Argument_Name_In_Error`
- `aclida_error_tests.adb:246` `Test_With_Command_Path_Modifier`
- `aclida_error_tests.adb:255` `Test_Help_Hint_Toggle`
- `aclida_error_tests.adb:307` `Test_Missing_Required_Error`
- `aclida_error_tests.adb:320` `Test_Arity_Error`
- `aclida_error_tests.adb:331` `Test_Invalid_Value_Error`
- `aclida_error_tests.adb:343` `Test_Relationship_Error`
- `aclida_error_tests.adb:356` `Test_Parsing_Error_With_Position`
- `aclida_error_tests.adb:402` `Test_From_Validation_Result_Failure`
- `aclida_error_tests.adb:414` `Test_From_Validation_Result_Success`
- `aclida_error_tests.adb:424` `Test_From_Aggregate_Result`
- `aclida_error_tests.adb:442` `Test_From_Aggregate_Empty`
- `aclida_error_tests.adb:487` `Test_Set_Custom_Message`
- `aclida_error_tests.adb:498` `Test_Template_Single_Placeholder`
- `aclida_error_tests.adb:508` `Test_Template_Multiple_Placeholders`
- `aclida_error_tests.adb:523` `Test_Template_Repeated_Placeholder`
- `aclida_error_tests.adb:564` `Test_Empty_Context`
- `aclida_error_tests.adb:575` `Test_No_Error_Constant`
- `aclida_error_tests.adb:584` `Test_Colored_Output`
- `aclida_posix_compliance_tests.adb:95` `Test_Short_Option_Separated_Arg`
- `aclida_posix_compliance_tests.adb:105` `Test_Short_Option_Attached_Arg`
- `aclida_posix_compliance_tests.adb:122` `Test_Short_Option_Negative_Arg`
- `aclida_posix_compliance_tests.adb:135` `Test_Short_Option_Attached_Negative`
- `aclida_posix_compliance_tests.adb:145` `Test_Short_Option_Negative_Float_Arg`
- `aclida_posix_compliance_tests.adb:160` `Test_Bundled_Flags`
- `aclida_posix_compliance_tests.adb:171` `Test_Bundled_With_Attached_Value`
- `aclida_posix_compliance_tests.adb:182` `Test_Bundled_With_Separated_Value`
- `aclida_posix_compliance_tests.adb:193` `Test_Separate_Then_Bundled`
- `aclida_posix_compliance_tests.adb:207` `Test_Long_Option_Separated_Arg`
- `aclida_posix_compliance_tests.adb:217` `Test_Long_Option_Equals_Arg`
- `aclida_posix_compliance_tests.adb:226` `Test_Long_Option_Negative_Float`
- `aclida_posix_compliance_tests.adb:236` `Test_Long_Option_Equals_Negative`
- `aclida_posix_compliance_tests.adb:247` `Test_Long_Option_Empty_Value`
- `aclida_posix_compliance_tests.adb:262` `Test_Long_Option_Prefix_Match`
- `aclida_posix_compliance_tests.adb:273` `Test_Long_Option_Ambiguous_Prefix`
- `aclida_posix_compliance_tests.adb:282` `Test_Long_Option_Unique_Prefix`
- `aclida_posix_compliance_tests.adb:291` `Test_Long_Option_Exact_Match_Precedence`
- `aclida_posix_compliance_tests.adb:304` `Test_Numeric_Option_With_Arg`
- `aclida_posix_compliance_tests.adb:314` `Test_Numeric_Option_Attached_Arg`
- `aclida_posix_compliance_tests.adb:323` `Test_Numeric_Option_Negative_Value`
- `aclida_posix_compliance_tests.adb:333` `Test_Numeric_Bundled_Flags`
- `aclida_posix_compliance_tests.adb:356` `Test_Double_Dash_Forces_Positional`
- `aclida_posix_compliance_tests.adb:367` `Test_Double_Dash_Mid_Command`
- `aclida_posix_compliance_tests.adb:378` `Test_Double_Dash_Alone`
- `aclida_posix_compliance_tests.adb:387` `Test_Double_Dash_With_Long_Options`
- `aclida_posix_compliance_tests.adb:401` `Test_Strict_Order_Consumes_Next`
- `aclida_posix_compliance_tests.adb:415` `Test_Strict_Order_Option_As_Value`
- `aclida_posix_compliance_tests.adb:424` `Test_Strict_Order_Mixed`
- `aclida_posix_compliance_tests.adb:440` `Test_Multiple_Values_For_Option`
- `aclida_posix_compliance_tests.adb:452` `Test_Long_Option_Multiple_Values`
- `aclida_posix_compliance_tests.adb:468` `Test_Unknown_Short_Option`
- `aclida_posix_compliance_tests.adb:478` `Test_Unknown_Long_Option`
- `aclida_posix_compliance_tests.adb:487` `Test_Missing_Required_Argument`
- `aclida_posix_compliance_tests.adb:496` `Test_Long_Missing_Required_Argument`
- `aclida_posix_compliance_tests.adb:508` `Test_Empty_String_Argument`
- `aclida_posix_compliance_tests.adb:517` `Test_Argument_With_Equals`
- `aclida_posix_compliance_tests.adb:527` `Test_Argument_With_Spaces`
- `aclida_posix_compliance_tests.adb:535` `Test_Dash_Prefixed_Argument`
- `aclida_posix_compliance_tests.adb:544` `Test_Single_Dash_Stdio`
- `aclida_posix_compliance_tests.adb:554` `Test_Value_With_Quotes`
- `aclida_posix_compliance_tests.adb:562` `Test_Unicode_In_Values`
- `aclida_posix_compliance_tests.adb:574` `Test_Git_Style_Command`
- `aclida_posix_compliance_tests.adb:583` `Test_Find_Style_Command`
- `aclida_posix_compliance_tests.adb:591` `Test_Tar_Style_Combined`
- `aclida_posix_compliance_tests.adb:600` `Test_Curl_Style_Headers`
- `aclida_posix_compliance_tests.adb:613` `Test_Optional_Argument_Present`
- `aclida_posix_compliance_tests.adb:622` `Test_Optional_Argument_Absent`
- `aclida_posix_compliance_tests.adb:630` `Test_Partial_Match_Badger_Bat`
- `aclida_posix_compliance_tests.adb:639` `Test_Argparse_Numeric_Options`
- `aclida_posix_compliance_tests.adb:650` `Test_Options_With_Choices`
- `aclida_suggestions_tests.adb:59` `Test_Identical_Strings`
- `aclida_suggestions_tests.adb:71` `Test_Single_Insertion`
- `aclida_suggestions_tests.adb:83` `Test_Single_Deletion`
- `aclida_suggestions_tests.adb:92` `Test_Single_Substitution`
- `aclida_suggestions_tests.adb:101` `Test_Empty_Strings`
- `aclida_suggestions_tests.adb:110` `Test_Case_Insensitive`
- `aclida_suggestions_tests.adb:164` `Test_Command_Typo_Comit`
- `aclida_suggestions_tests.adb:176` `Test_Command_Typo_Statsu`
- `aclida_suggestions_tests.adb:188` `Test_Command_Exact_Match`
- `aclida_suggestions_tests.adb:198` `Test_Command_No_Match`
- `aclida_suggestions_tests.adb:207` `Test_Command_Multiple_Matches`
- `aclida_suggestions_tests.adb:219` `Test_Command_Distance_Threshold`
- `aclida_suggestions_tests.adb:229` `Test_Command_Max_Three_Suggestions`
- `aclida_suggestions_tests.adb:273` `Test_Option_Long_Typo`
- `aclida_suggestions_tests.adb:285` `Test_Option_Short_Typo`
- `aclida_suggestions_tests.adb:296` `Test_Option_No_Prefix`
- `aclida_suggestions_tests.adb:306` `Test_Option_Mixed_Prefix`
- `aclida_suggestions_tests.adb:352` `Test_Has_Suggestions_True`
- `aclida_suggestions_tests.adb:361` `Test_Has_Suggestions_False`
- `aclida_suggestions_tests.adb:370` `Test_Suggestion_Count`
- `aclida_suggestions_tests.adb:379` `Test_Best_Suggestion_Empty`
- `aclida_typed_env_vars_tests.adb:1071` `Test_Group_ID_Default_Empty`
- `aclida_typed_env_vars_tests.adb:1079` `Test_Group_ID_Stored_Via_Factory`
- `aclida_typed_env_vars_tests.adb:1090` `Test_Group_ID_Set_Via_Setter`
- `aclida_types_constrained_enumerations_tests.adb:122` `Test_Create_Option_No_Default`
- `aclida_types_constrained_enumerations_tests.adb:137` `Test_Create_Option_With_Default`
- `aclida_types_constrained_enumerations_tests.adb:152` `Test_Parse_Valid_Enum`
- `aclida_types_constrained_enumerations_tests.adb:162` `Test_Parse_Case_Insensitive`
- `aclida_types_constrained_enumerations_tests.adb:180` `Test_Parse_Invalid_Enum`
- `aclida_types_constrained_enumerations_tests.adb:195` `Test_Multiple_Values`
- `aclida_types_constrained_enumerations_tests.adb:210` `Test_Create_Option_With_Metadata_Parity`
- `aclida_types_constrained_enumerations_tests.adb:252` `Test_Create_Argument_Default_Collection`
- `aclida_types_constrained_enumerations_tests.adb:265` `Test_Create_Option_Default_Collection`
- `aclida_types_constrained_enumerations_tests.adb:278` `Test_Default_Collection_Preserves_Representations`
- `aclida_types_constrained_enumerations_tests.adb:331` `Test_Custom_Validator_Success`
- `aclida_types_constrained_enumerations_tests.adb:342` `Test_Custom_Validator_Failure`
- `aclida_types_constrained_enumerations_tests.adb:396` `Test_Valid_Values_Description`
- `aclida_types_constrained_enumerations_tests.adb:404` `Test_Underscore_Enum`
- `aclida_types_constrained_enumerations_tests.adb:421` `Test_Prefix_And_Suffix_Are_Removed`
- `aclida_types_constrained_enumerations_tests.adb:441` `Test_Separator_Is_Configurable`
- `aclida_types_constrained_enumerations_tests.adb:459` `Test_Explicit_Value_Representation_Is_Used`
- `aclida_types_constrained_fixed_point_tests.adb:106` `Test_Create_Option_No_Default`
- `aclida_types_constrained_fixed_point_tests.adb:121` `Test_Create_Option_With_Default`
- `aclida_types_constrained_fixed_point_tests.adb:136` `Test_Parse_Valid_Currency`
- `aclida_types_constrained_fixed_point_tests.adb:149` `Test_Parse_Invalid_Currency_Out_Of_Range`
- `aclida_types_constrained_fixed_point_tests.adb:176` `Test_Parse_Invalid_Currency_Not_Number`
- `aclida_types_constrained_fixed_point_tests.adb:192` `Test_Multiple_Values`
- `aclida_types_constrained_fixed_point_tests.adb:212` `Test_Create_Option_With_Metadata_Parity`
- `aclida_types_constrained_fixed_point_tests.adb:255` `Test_Create_Argument_Default_Collection`
- `aclida_types_constrained_fixed_point_tests.adb:268` `Test_Create_Option_Default_Collection`
- `aclida_types_constrained_fixed_point_tests.adb:318` `Test_Custom_Validator_Success`
- `aclida_types_constrained_fixed_point_tests.adb:330` `Test_Custom_Validator_Failure`
- `aclida_types_constrained_fixed_point_tests.adb:375` `Test_Duration_Range`
- `aclida_types_constrained_fixed_point_tests.adb:411` `Test_Range_Description`
- `aclida_types_constrained_floats_tests.adb:112` `Test_Create_Option_No_Default`
- `aclida_types_constrained_floats_tests.adb:127` `Test_Create_Option_With_Default`
- `aclida_types_constrained_floats_tests.adb:142` `Test_Parse_Valid_Temp`
- `aclida_types_constrained_floats_tests.adb:152` `Test_Parse_Negative_Temp`
- `aclida_types_constrained_floats_tests.adb:161` `Test_Parse_Invalid_Temp_Out_Of_Range`
- `aclida_types_constrained_floats_tests.adb:177` `Test_Parse_Invalid_Temp_Not_Number`
- `aclida_types_constrained_floats_tests.adb:192` `Test_Multiple_Values`
- `aclida_types_constrained_floats_tests.adb:207` `Test_Create_Option_With_Metadata_Parity`
- `aclida_types_constrained_floats_tests.adb:250` `Test_Create_Argument_Default_Collection`
- `aclida_types_constrained_floats_tests.adb:263` `Test_Create_Option_Default_Collection`
- `aclida_types_constrained_floats_tests.adb:313` `Test_Custom_Validator_Success`
- `aclida_types_constrained_floats_tests.adb:324` `Test_Custom_Validator_Failure`
- `aclida_types_constrained_floats_tests.adb:369` `Test_Percentage_Range`
- `aclida_types_constrained_floats_tests.adb:404` `Test_Range_Description`
- `aclida_types_constrained_integers_tests.adb:113` `Test_Create_Option_No_Default`
- `aclida_types_constrained_integers_tests.adb:128` `Test_Create_Option_With_Default`
- `aclida_types_constrained_integers_tests.adb:143` `Test_Parse_Valid_Port`
- `aclida_types_constrained_integers_tests.adb:153` `Test_Parse_Invalid_Port_Out_Of_Range`
- `aclida_types_constrained_integers_tests.adb:168` `Test_Parse_Invalid_Port_Not_Number`
- `aclida_types_constrained_integers_tests.adb:183` `Test_Multiple_Values`
- `aclida_types_constrained_integers_tests.adb:198` `Test_Reset_Values`
- `aclida_types_constrained_integers_tests.adb:210` `Test_Create_Option_With_Metadata_Parity`
- `aclida_types_constrained_integers_tests.adb:252` `Test_Create_Argument_Default_Collection`
- `aclida_types_constrained_integers_tests.adb:265` `Test_Create_Option_Default_Collection`
- `aclida_types_constrained_integers_tests.adb:329` `Test_Custom_Validator_Success`
- `aclida_types_constrained_integers_tests.adb:340` `Test_Custom_Validator_Failure`
- `aclida_types_constrained_integers_tests.adb:357` `Test_Multiple_Validators`
- `aclida_types_constrained_integers_tests.adb:403` `Test_Type_Validator`
- `aclida_types_constrained_integers_tests.adb:463` `Test_Negative_Values`
- `aclida_types_constrained_integers_tests.adb:492` `Test_Range_Description`
- `aclida_types_constrained_integers_tests.adb:529` `Test_Create_Argument`
- `aclida_types_constrained_modular_tests.adb:115` `Test_Create_Option_No_Default`
- `aclida_types_constrained_modular_tests.adb:130` `Test_Create_Option_With_Default`
- `aclida_types_constrained_modular_tests.adb:145` `Test_Parse_Valid_Hash`
- `aclida_types_constrained_modular_tests.adb:155` `Test_Parse_Large_Hash`
- `aclida_types_constrained_modular_tests.adb:165` `Test_Parse_Invalid_Hash_Negative`
- `aclida_types_constrained_modular_tests.adb:180` `Test_Parse_Invalid_Hash_Too_Large`
- `aclida_types_constrained_modular_tests.adb:196` `Test_Parse_Invalid_Hash_Not_Number`
- `aclida_types_constrained_modular_tests.adb:211` `Test_Multiple_Values`
- `aclida_types_constrained_modular_tests.adb:226` `Test_Create_Option_With_Metadata_Parity`
- `aclida_types_constrained_modular_tests.adb:269` `Test_Create_Argument_Default_Collection`
- `aclida_types_constrained_modular_tests.adb:282` `Test_Create_Option_Default_Collection`
- `aclida_types_constrained_modular_tests.adb:332` `Test_Custom_Validator_Success`
- `aclida_types_constrained_modular_tests.adb:343` `Test_Custom_Validator_Failure`
- `aclida_types_constrained_modular_tests.adb:386` `Test_Byte_Range`
- `aclida_types_constrained_modular_tests.adb:420` `Test_Range_Description`
- `aclida_unicode_completion_tests.adb:92` `Test_Bash_Script_Carries_Ellipsis`
- `aclida_unicode_completion_tests.adb:101` `Test_Bash_Script_Carries_Emoji_ZWJ`
- `aclida_unicode_completion_tests.adb:110` `Test_Bash_Script_Is_Non_Empty`
- `aclida_unicode_error_tests.adb:134` `Test_Plain_Format_Survives`
- `aclida_unicode_error_tests.adb:147` `Test_Color_Format_Survives`
- `aclida_unicode_error_tests.adb:160` `Test_Color_Format_Has_ANSI`
- `aclida_unicode_help_tests.adb:135` `Test_Ellipsis_Survives`
- `aclida_unicode_help_tests.adb:144` `Test_Emoji_ZWJ_Survives`
- `aclida_unicode_help_tests.adb:153` `Test_Renderer_Does_Not_Crash`
- `aclida_utf8_argv_tests.adb:113` `Test_Option_Value_Non_ASCII`
- `aclida_utf8_argv_tests.adb:131` `Test_Attached_Option_Value_Non_ASCII`
- `aclida_utf8_argv_tests.adb:151` `Test_Positional_After_Delimiter_Non_ASCII`

Inherited routines, per file (routine count / names):

- `aclida_application_diagnostics_tests.adb` (4): `Test_Report_Error`, `Test_Set_Error`, `Test_Deprecated_Option`, `Test_Hooks_Dispatched`
- `aclida_arguments_tests.adb` (8): `Test_Group_Support`, `Test_Get_Values`, `Test_Get_Flag_Count`, `Test_Set_Flag_Value`, `Test_Is_Set`, `Test_Polymorphic_Argument_Storage`, `Test_Argument_Kind_Identification`, `Test_Uniform_Handling`
- `aclida_arity_tests.adb` (38): `Test_Exactly_Constructor`, `Test_At_Least_Constructor`, `Test_At_Most_Constructor`, `Test_Range_Constructor`, `Test_Convenience_Constructors`, `Test_Exactly_Match`, `Test_Exactly_Too_Few`, `Test_Exactly_Too_Many`, `Test_Exactly_One`, `Test_At_Least_Minimum`, `Test_At_Least_Above_Min`, `Test_At_Least_Below_Min`, `Test_At_Least_One`, `Test_At_Most_Maximum`, `Test_At_Most_Below_Max`, `Test_At_Most_Zero`, `Test_At_Most_Exceeded`, `Test_Range_Within`, `Test_Range_At_Min`, `Test_Range_At_Max`, `Test_Range_Below`, `Test_Range_Above`, `Test_Minimum_Required`, `Test_Maximum_Allowed`, `Test_Describe_Arity`, `Test_Satisfies_Arity`, `Test_Comma_Delimiter`, `Test_Colon_Delimiter`, `Test_Semicolon_Delimiter`, `Test_Pipe_Delimiter`, `Test_Custom_Delimiter`, `Test_No_Delimiter`, `Test_Empty_Segments`, `Test_Empty_Input`, `Test_Parse_And_Validate_Success`, `Test_Parse_And_Validate_Failure`, `Test_Value_List_Validation`, `Test_Integration_With_Validation`
- `aclida_cli_parsing_lexer_tests.adb` (59): `Test_Single_Positional_Argument`, `Test_Multiple_Positional_Arguments`, `Test_Positional_With_Special_Chars`, `Test_Single_Short_Option`, `Test_Multiple_Short_Options`, `Test_Combined_Short_Options`, `Test_Short_Option_Cluster_Digits`, `Test_Short_Option_With_Equals_Value`, `Test_Single_Long_Option`, `Test_Long_Option_With_Equals_Value`, `Test_Long_Option_With_Empty_Value`, `Test_Multiple_Long_Options`, `Test_Options_With_Positional_Args`, `Test_Complex_Command_Line`, `Test_Delimiter_Forces_Positional`, `Test_Stdio_Marker`, `Test_Options_After_Delimiter`, `Test_Variadic_Separator_Simple`, `Test_Variadic_Separator_With_Args`, `Test_Variadic_Separator_With_Options`, `Test_Variadic_Separator_Multiple`, `Test_Variadic_Separator_At_End`, `Test_Variadic_Separator_Does_Not_Force_Positional`, `Test_Double_Quoted_Argument`, `Test_Single_Quoted_Argument`, `Test_Quoted_With_Spaces`, `Test_Escaped_Characters`, `Test_Empty_Input`, `Test_Whitespace_Only`, `Test_Multiple_Spaces`, `Test_Long_Option_With_Hyphens`, `Test_Long_Option_With_Underscores`, `Test_Long_Option_Non_ASCII_Letter`, `Test_Tokenize_Args`, `Test_Tokenize_Args_Non_ASCII`, `Test_Option_Aware_Numeric_Value`, `Test_Option_Aware_Letter_Value`, `Test_Option_Aware_Flag_Then_Option`, `Test_Option_Aware_Multi_Flag_Then_Option`, `Test_Option_Aware_All_Flags`, `Test_Option_Aware_Missing_Value`, `Test_Option_Aware_No_Defs_Fallback`, `Test_Question_Mark_Option`, `Test_Question_Mark_Combined`, `Test_Question_Mark_With_Defs`, `Test_At_Sign_Option`, `Test_Plus_Option`, `Test_Hash_Option`, `Test_Exclamation_Option`, `Test_Equals_Option`, `Test_Combined_Special_Chars`, `Test_Special_Char_With_Value`, `Test_Regression_Lowercase_Option`, `Test_Regression_Uppercase_Option`, `Test_Regression_Digit_Option`, `Test_Regression_Mixed_Options`, `Test_Double_Dash_Not_Short_Option`, `Test_Semicolon_Not_Valid`, `Test_Colon_Not_Valid`
- `aclida_cli_parsing_parser_tests.adb` (43): `Test_Single_Positional`, `Test_Multiple_Positionals`, `Test_Empty_Input`, `Test_Short_Flag`, `Test_Short_Option_With_Value`, `Test_Multiple_Short_Flags`, `Test_Combined_Short_Flags`, `Test_Builtin_Help_Version_Bundle`, `Test_Long_Flag`, `Test_Long_Option_With_Equals`, `Test_Multiple_Long_Options`, `Test_Mixed_Options_And_Args`, `Test_Complex_Command`, `Test_Delimiter_Forces_Positional`, `Test_Stdio_Marker`, `Test_Options_After_Delimiter`, `Test_Variadic_Separator_In_Tree`, `Test_Has_Variadic_Sep_Flag`, `Test_Multiple_Variadic_Separators`, `Test_Variadic_Sep_Then_Options`, `Test_Variadic_Option_Before_Sep`, `Test_Variadic_Option_Sep_Then_Option`, `Test_Parse_String_Simple`, `Test_Parse_String_Complex`, `Test_Valid_Options`, `Test_Unknown_Option_Error`, `Test_Missing_Value_Error`, `Test_Space_Separated_Long_Option`, `Test_Space_Separated_Short_Option`, `Test_Space_Separated_Multiple_Options`, `Test_Mixed_Equals_And_Space_Syntax`, `Test_Space_Sep_Option_Followed_By_Option`, `Test_Space_Sep_Option_At_End`, `Test_Space_Sep_Option_Before_Delimiter`, `Test_Space_Sep_Option_Before_Variadic_Sep`, `Test_Space_Sep_With_Positional_Args`, `Test_Has_Option_Query`, `Test_Get_Option_Value_Query`, `Test_Has_Flag_Query`, `Test_Get_Argument_Query`, `Test_Variadic_Option_Multiple_Values`, `Test_Variadic_Option_Followed_By_Flag`, `Test_Variadic_Option_Followed_By_Positional`
- `aclida_command_options_tests.adb` (45): `Test_Make_Flag`, `Test_Make_Negatable_Flag`, `Test_Make_Version_Flag`, `Test_Make_Help_Flag`, `Test_Make_Option`, `Test_Make_Long_Option`, `Test_Make_Multi_Option`, `Test_Make_Short_Only_Flag`, `Test_Make_Short_Only_Option`, `Test_Make_Short_Only_Multi_Option`, `Test_Short_Only_No_Long_Match`, `Test_Short_Only_Equality`, `Test_Find_Short_Only_By_Name`, `Test_Add_Long_Alias`, `Test_Add_Short_Alias`, `Test_Matches_Long_Alias`, `Test_Matches_Short_Alias`, `Test_Matches_Short`, `Test_Matches_Long_Case_Insensitive`, `Test_Matches_Negated`, `Test_Matches_Any`, `Test_Standard_Flag_Value`, `Test_Negatable_Flag_Default`, `Test_Negatable_Flag_Set`, `Test_Negatable_Flag_Negated`, `Test_Single_Option_Value`, `Test_Option_Default_Value`, `Test_Multiple_Option_Values`, `Test_Clear_State`, `Test_Option_Visibility`, `Test_Option_Scope`, `Test_Deprecated_Option`, `Test_Find_By_Short`, `Test_Find_By_Long`, `Test_Find_By_Name`, `Test_Get_Global_Options`, `Test_Get_Visible_Options`, `Test_Get_Local_Option`, `Test_Get_Option_Chain`, `Test_To_Basic_Option`, `Test_To_Basic_Options`, `Test_Make_Global_Flag`, `Test_Make_Local_Flag`, `Test_Get_Global_Options_Mixed`, `Test_Make_Global_Option`
- `aclida_command_serialization_tests.adb` (42): `Test_Envelope_Markers_And_Order`, `Test_Info_Identity_Block`, `Test_Command_Field_Mapping`, `Test_Parsing_Modes_Four_Values`, `Test_Subcommands_Registration_Order`, `Test_Exit_Codes_Declaration_Order`, `Test_Category_Emit_All_Or_None`, `Test_Option_Category_Emit`, `Test_Explicit_And_Derived_Env_Names`, `Test_No_Binding_Omits_Env_Keys`, `Test_Topic_Facet_Namespace`, `Test_Unknown_Params_Facet`, `Test_Unmatched_Registry_Option_Still_Emits`, `Test_Self_Exclusion_By_Id`, `Test_Feed_Count_Contracts`, `Test_Identity_And_Structural_Escapes`, `Test_Control_Char_Escapes`, `Test_Non_Ascii_Normalization`, `Test_Structural_Balance_Multiple_Docs`, `Test_Golden_Two_Command_Fixture`, `Test_Mutation_Changes_Only_Subtree`, `Test_Registry_Only_Equals_Feed_Form`, `Test_Run_Dump_Registry_Exits_Success`, `Test_Dump_Builtin_Hidden_Out_Of_Help`, `Test_Dump_Not_In_Completions`, `Test_Minimal_Dump_Omits_Empty_Facets`, `Test_Optional_Value_Holder`, `Test_Delimiter_And_Word_Capture_Holder`, `Test_Holder_Member_Order`, `Test_Option_Default_Hint_Member`, `Test_Environment_Entity_Default_Hint`, `Test_Positional_Carries_No_Surface_Members`, `Test_Holder_Real_Minimum`, `Test_Positional_Declared_Maximum`, `Test_Positional_Never_An_Option`, `Test_Builtin_Version_Flag`, `Test_Allowed_With_Details`, `Test_Positional_Env_In_Rollup`, `Test_Negative_Exit_Code`, `Test_Hidden_Flag_Default`, `Test_Environments_On_Root_Only`, `Test_Command_Own_Category`
- `aclida_command_tests.adb` (42): `Test_Make_Command`, `Test_Make_Root_Command`, `Test_Command_Accessors`, `Test_Command_Aliases`, `Test_Matches_Name_With_Aliases`, `Test_Case_Insensitive_Matching`, `Test_Create_Registry`, `Test_Add_Command`, `Test_Get_Command`, `Test_Root_Command_Detection`, `Test_Add_Subcommand`, `Test_Nested_Subcommands_2_Levels`, `Test_Nested_Subcommands_3_Levels`, `Test_Parent_Child_Relationships`, `Test_Find_Subcommand`, `Test_Find_Subcommand_By_Alias`, `Test_Find_Unknown_Subcommand`, `Test_Get_Parent_Command`, `Test_Resolve_Root_Only`, `Test_Resolve_One_Subcommand`, `Test_Resolve_Nested_Subcommands`, `Test_Resolve_Unknown_Subcommand`, `Test_Resolve_With_Remaining_Args`, `Test_Resolve_Explicit_Root`, `Test_Resolve_From_Parse_Tree`, `Test_Resolve_Mixed_Commands_Args`, `Test_Resolve_No_Root_Error`, `Test_Circular_Dependency_Detection`, `Test_Default_Mode_Is_Normal`, `Test_Make_Direct_Command`, `Test_Make_Hybrid_Command`, `Test_Set_Mode`, `Test_Set_Direct_Mode`, `Test_Set_Hybrid_Mode`, `Test_Direct_Mode_Skips_Resolution`, `Test_Direct_Mode_Ignores_Subcommands`, `Test_Direct_Mode_In_Nested_Command`, `Test_Hybrid_Mode_Matches_Subcommand`, `Test_Hybrid_Mode_Positional_Fallback`, `Test_Hybrid_Mode_Mixed_Resolution`, `Test_Subcommand_Priority`, `Test_Ambiguous_Name_As_Subcommand`
- `aclida_completion_runtime_tests.adb` (4): `Test_Leaf_After_Parent_Option_Value`, `Test_Used_Single_Option_Not_Offered`, `Test_Allowed_Values_Offered`, `Test_Positional_Values_Offered`
- `aclida_concrete_conditions_effects_tests.adb` (59): `Test_Present_Condition_True`, `Test_Present_Condition_False`, `Test_Absent_Condition_True`, `Test_Absent_Condition_False`, `Test_And_Condition_Both_True`, `Test_And_Condition_One_False`, `Test_Or_Condition_One_True`, `Test_Or_Condition_Both_False`, `Test_Not_Condition`, `Test_Always_Condition`, `Test_Never_Condition`, `Test_Condition_To_String`, `Test_Condition_Get_Primary_Option`, `Test_Condition_Argument_Access`, `Test_Must_Have_Success`, `Test_Must_Have_Failure`, `Test_Must_Have_One_Success`, `Test_Must_Have_One_Failure`, `Test_Must_Not_Have_Success`, `Test_Must_Not_Have_Failure`, `Test_Fail_Effect`, `Test_Fail_With_Message`, `Test_And_Effect_Both_Success`, `Test_And_Effect_One_Failure`, `Test_Effect_To_String`, `Test_Effect_Get_Referenced_Arguments`, `Test_Effect_Typed_Argument_Access`, `Test_And_Effect_Both_Failure`, `Test_Must_Have_Multiple_Missing`, `Test_Must_Not_Have_Multiple_Present`, `Test_Must_Have_To_String_Multi`, `Test_Must_Have_One_To_String`, `Test_Must_Not_Have_To_String`, `Test_And_Effect_To_String`, `Test_And_Effect_Get_Refs`, `Test_And_Effect_Left_Only_Fails`, `Test_Fail_Effect_To_String_Custom`, `Test_Format_Argument_List_Multi`, `Test_Must_Have_To_String_Empty`, `Test_Must_Not_Have_To_String_Single`, `Test_Or_Effect_Both_Success`, `Test_Or_Effect_Left_Success`, `Test_Or_Effect_Right_Success`, `Test_Or_Effect_Both_Failure`, `Test_Or_Effect_To_String`, `Test_Or_Effect_Get_Refs`, `Test_Rule_Success`, `Test_Rule_Failure`, `Test_Rule_Condition_False`, `Test_Rule_With_Custom_Message`, `Test_Rule_With_Id`, `Test_Rule_As_Warning`, `Test_Rule_Always_Condition`, `Test_Rule_Null_Condition`, `Test_Rule_Null_Effect`, `Test_Rule_Auto_Message_Generation`, `Test_Rule_Effect_Error_Message`, `Test_Rule_With_Message_Method`, `Test_Rule_Equality`
- `aclida_constrained_enum_alias_tests.adb` (8): `Test_Add_Alias_For_Does_Not_Raise`, `Test_Single_Alias_Resolved_In_Parse`, `Test_Multiple_Aliases_For_Same_Value`, `Test_Alias_Lookup_Is_Case_Insensitive`, `Test_Canonical_Image_Still_Resolves_With_Alias_Present`, `Test_Alias_Does_Not_Leak_Into_Other_Instantiation`, `Test_Bool_Custom_Alias_Resolved_Via_Bool_Enums`, `Test_Env_Var_Entity_Participates_In_Alias_Resolution`
- `aclida_constrained_enum_description_tests.adb` (10): `Test_Description_Of_Empty_Baseline`, `Test_Set_Then_Description_Of_Returns_Exact`, `Test_Reset_Same_Value_Replaces`, `Test_Clear_Value_Description_Removes`, `Test_Reset_Descriptions_Clears_All`, `Test_Description_Is_Display_Only`, `Test_Facets_Are_Independent`, `Test_Detailed_Empty_When_No_Descriptions`, `Test_Detailed_Non_Empty_Labels_And_Descriptions`, `Test_Descriptions_Shared_Across_Entity_Types`
- `aclida_constraint_diagnostics_tests.adb` (11): `Test_Mutually_Exclusive`, `Test_Requires`, `Test_Value_Condition`, `Test_Default_Not_Present`, `Test_Default_Value_Condition_Not_Present`, `Test_Warning_Rule_Does_Not_Block`, `Test_Requires_One_Of`, `Test_Forbids_Value_Condition`, `Test_Requires_Value_Condition`, `Test_String_Value_Condition`, `Test_Exactly_One`
- `aclida_constraint_introspection_tests.adb` (15): `Test_Exactly_One_None`, `Test_Exactly_One_One`, `Test_Exactly_One_Two`, `Test_Exactly_One_Three`, `Test_Degenerate_Groups`, `Test_Relationship_Origins`, `Test_Relationship_Trees`, `Test_Integer_Helper`, `Test_Float_Helper`, `Test_Fixed_Helper`, `Test_Modular_Helper`, `Test_Enumeration_Helper`, `Test_String_Helpers`, `Test_Composed_Rule`, `Test_Composed_Typed_Rule`
- `aclida_diagnostics_rendering_tests.adb` (14): `Test_Quote_Token`, `Test_Repeat_Block`, `Test_Repeat_Block_Color`, `Test_Highlight_Roles`, `Test_No_Span`, `Test_Insertion`, `Test_Range_In_Token`, `Test_Quoted_Span`, `Test_Three_Labels`, `Test_Long_Line_Gaps`, `Test_Long_Token_Window`, `Test_Render_All`, `Test_Sort_By_Position`, `Test_Translated_Text_Data`
- `aclida_enum_description_help_tests.adb` (3): `Test_Descriptions_Appear_In_Pipeline_Help`, `Test_All_Labels_Appear_In_Pipeline_Help`, `Test_No_Descriptions_Single_Line_Fallback`
- `aclida_env_mapping_tests.adb` (24): `Test_Set_Env_Name_Stores_Name`, `Test_Set_Env_Name_Sets_Explicit_Flag`, `Test_Default_Env_Is_Not_Explicit`, `Test_Default_Sensitive_Is_False`, `Test_Set_Sensitive_True`, `Test_Default_Allow_Empty_Env_Is_False`, `Test_Set_Allow_Empty_Env_True`, `Test_Default_Value_Source_Is_Unset`, `Test_Set_Value_Source_CLI`, `Test_Set_Value_Source_Environment`, `Test_Set_Value_Source_Default`, `Test_CLI_Enum_Ordinal_Before_Environment`, `Test_Invalid_Env_Value_Error_Has_Correct_Category`, `Test_Invalid_Env_Value_Error_Sensitive_Redacts_Value`, `Test_Invalid_Env_Value_Error_Non_Sensitive_Shows_Value`, `Test_Missing_Required_With_Env_Hint_Has_Correct_Category`, `Test_Missing_Required_With_Env_Hint_Includes_Env_Name`, `Test_Missing_Required_With_Empty_Env_Name_Degrades_Gracefully`, `Test_Default_Env_Prefix_Is_Empty`, `Test_Set_Env_Prefix_Is_Retrievable`, `Test_Set_Env_Prefix_Empty_Disables_Auto_Naming`, `Test_Sensitive_Flag_On_Argument`, `Test_Non_Sensitive_Flag_On_Argument`, `Test_Sensitive_Does_Not_Affect_Env_Name_Storage`
- `aclida_env_prefix_runtime_tests.adb` (27): `Test_Env_Binds_Option_Absent_From_Argv`, `Test_Cli_Value_Wins_Over_Env`, `Test_Env_Value_Beats_Declared_Default`, `Test_No_Env_Variable_Falls_Through_To_Default`, `Test_Empty_Prefix_Disables_Env_Binding`, `Test_Unset_Env_Leaves_Option_Unset`, `Test_Provider_Skipped_After_Env_Binding`, `Test_Explicit_Env_Name_Wins_Over_Derivation`, `Test_Empty_Env_Skipped_Without_Allow_Empty`, `Test_Empty_Env_Bound_With_Allow_Empty_Env`, `Test_Malformed_Env_Value_Yields_Usage_Error`, `Test_Sensitive_Malformed_Env_Redacts_Value`, `Test_Variadic_Env_Value_Splits_On_Colon`, `Test_Shell_002H_AC4_Repeatable_Delimited_Elements`, `Test_Shell_002H_AC5_Declared_Delimiters_Split`, `Test_Shell_002H_AC6_Single_Delimited_Arity_Violation`, `Test_Env_Presence_Sets_Flag`, `Test_Unset_Env_Leaves_Flag_Unset`, `Test_Named_Positional_Binds_From_Env`, `Test_Standalone_Env_Entity_Explicit_Name_Only`, `Test_Help_Annotation_Matches_Resolve_Effective_Name`, `Test_Env_Section_Matches_Resolve_Effective_Name`, `Test_IR_Dump_Env_Facet_Matches_Resolve_Effective_Name`, `Test_Resolve_Explicit_Wins_Unit`, `Test_Resolve_Empty_Prefix_Disabled_Unit`, `Test_Resolve_Empty_Long_Name_Disabled_Unit`, `Test_Resolve_Derivation_Rules_Unit`
- `aclida_environment_tests.adb` (19): `Test_Read_Returns_Unset_When_Variable_Absent`, `Test_Read_Returns_Empty_When_Variable_Set_To_Empty_String`, `Test_Read_Returns_Present_With_Value_When_Variable_Set`, `Test_Read_Present_Value_Matches_Set_Content`, `Test_Derive_Env_Name_Uppercases_Long_Name`, `Test_Derive_Env_Name_Replaces_Hyphens_With_Underscores`, `Test_Derive_Env_Name_Prepends_Prefix_With_Separator`, `Test_Derive_Env_Name_Empty_Prefix_No_Separator`, `Test_Derive_Env_Name_Empty_Long_Name_Returns_Empty`, `Test_Resolve_Uses_Explicit_Name_When_Env_Is_Explicit`, `Test_Resolve_Derives_Name_When_Not_Explicit`, `Test_Resolve_Returns_Empty_When_Prefix_Is_Empty_And_Not_Explicit`, `Test_Resolve_Returns_Empty_When_Long_Name_Is_Empty_And_Not_Explicit`, `Test_Resolve_Explicit_Name_Overrides_Derivation`, `Test_Decode_Multi_Value_Single_Element_No_Delimiter`, `Test_Decode_Multi_Value_Splits_On_Delimiter`, `Test_Decode_Multi_Value_Preserves_Order`, `Test_Decode_Multi_Value_Empty_Raw_Produces_One_Empty_Element`, `Test_Decode_Multi_Value_Adjacent_Delimiters_Produce_Empty_Segments`
- `aclida_execution_tests.adb` (36): `Test_Create_Empty_Context`, `Test_Create_Context_With_Command`, `Test_Context_State_Accessors`, `Test_Context_Command_Name`, `Test_Set_Exit_Code`, `Test_Metadata_Access`, `Test_Metadata_Update`, `Test_Create_Engine`, `Test_Attach_Handler`, `Test_Handler_Replacement`, `Test_Has_Handler`, `Test_Handler_Execution`, `Test_Handler_Modifies_Context`, `Test_Execution_No_Handler`, `Test_Handler_Error`, `Test_Pre_Hook_Execution`, `Test_Pre_Hook_Order`, `Test_Global_Pre_Hook`, `Test_Pre_Hook_Abort`, `Test_Post_Hook_Execution`, `Test_Post_Hook_Order`, `Test_Global_Post_Hook`, `Test_Post_Hook_After_Error`, `Test_Full_Hook_Order`, `Test_Mixed_Hook_Order`, `Test_Single_Middleware`, `Test_Middleware_Chain`, `Test_Middleware_Wrapping`, `Test_Global_Middleware`, `Test_Middleware_Error`, `Test_Middleware_Priority`, `Test_Error_From_Handler`, `Test_Error_From_Middleware`, `Test_Error_From_Post_Hook`, `Test_Full_Execution_Flow`, `Test_Execution_Phases`
- `aclida_exit_code_tests.adb` (23): `Test_New_Command_Has_No_Codes`, `Test_Add_Exit_Code_Appends`, `Test_Redeclare_Replaces_Description`, `Test_Has_Exit_Code_True_Only_After_Add`, `Test_Get_Exit_Code_Entry_By_Index`, `Test_Reuse_Default_Constants`, `Test_Style_Plain_Installs_Five`, `Test_Style_Sysexits_Installs_15`, `Test_Style_None_Clears_Bundle_Only`, `Test_Explicit_After_Bundle_Overrides`, `Test_Explicit_Survives_Style_Change`, `Test_Root_Add_Exit_Code`, `Test_Root_Get_Sorted_Ascending`, `Test_Root_Subcommand_Add`, `Test_No_Ancestor_Inheritance`, `Test_Root_Set_Exit_Code_Style`, `Test_Help_Contains_Exit_Section`, `Test_Help_Exit_Section_Ordered`, `Test_Help_Omits_Section_When_None`, `Test_Help_Subcommand_Shows_Own_Only`, `Test_Render_Exit_Status_Heading`, `Test_Render_Typed_Codes_In_Order`, `Test_Engine_Propagates_Declared_Code`
- `aclida_help_examples_tests.adb` (5): `Test_Help_Shows_Examples`, `Test_Get_Examples_In_Order`, `Test_Builtin_Completion_Help`, `Test_Builtin_Help_Help`, `Test_Dump_Carries_Examples`
- `aclida_help_layout_tests.adb` (9): `Test_Continuation_At_Description_Column`, `Test_Annotations_Wrap_At_Description_Column`, `Test_Epilogue_Wrapped_Line_By_Line`, `Test_Ellipsis_Counts_One_Column`, `Test_Constrained_String_Allowed_Text`, `Test_Counter_Shows_No_Default`, `Test_Builtin_Rows_Follow_Conflicts`, `Test_IR_Builtin_Help_Has_No_Negation`, `Test_IR_Counter_Has_No_Default`
- `aclida_help_tests.adb` (3): `Test_Arity_Description_Optional`, `Test_Arity_Description_Required`, `Test_Arity_Description_Variadic`
- `aclida_help_topic_tests.adb` (32): `Test_Topic_Mode_Is_Distinct_Literal`, `Test_Is_Topic_Mode_Across_Factories`, `Test_Make_Topic_Carries_Name_Texts_Mode`, `Test_Make_Topic_Default_Parameters_Empty`, `Test_Add_Subcommand_With_Handler_Rejects_Topic`, `Test_Add_Subcommand_Null_Handler_Accepts_Topic`, `Test_Set_Handler_On_Topic_Rejected`, `Test_Nested_Handler_Registration_Rejects_Topic`, `Test_Run_Topic_Dispatch_Exits_Success`, `Test_Run_Topic_Dispatch_Does_Not_Invoke_Hooks`, `Test_Handler_Less_Leaf_Command_Diagnostic`, `Test_Bare_Group_Command_Shows_Help_Success`, `Test_Topic_Triggers_No_Missing_Handler_Diagnostic`, `Test_Builder_Populates_Topics_Section`, `Test_Builder_Topics_Entries_Carry_Name_And_Description`, `Test_Builder_Topics_Registration_Order`, `Test_Builder_Topics_Follows_Subcommands`, `Test_Builder_Omits_Topics_Section_Without_Topics`, `Test_Builder_Excludes_Hidden_Topics`, `Test_Section_Machinery_Accepts_Section_Topics`, `Test_Render_Topics_Heading`, `Test_Render_Topics_Listed_Separately_After_Commands`, `Test_Render_No_Topics_Without_Topics`, `Test_Render_Topics_No_Marker_Decoration`, `Test_Topics_Title_Default`, `Test_Built_In_Help_Topic_Routes_Success`, `Test_Built_In_Help_Command_Unchanged`, `Test_Built_In_Help_Unknown_Unchanged`, `Test_Built_In_Help_Item_Does_Not_Trigger_Diagnostic`, `Test_Completions_Include_Topic_With_Annotation`, `Test_Completions_Prefix_Filter_Topics`, `Test_Completions_Without_Topics_Unannotated`
- `aclida_inherited_help_tests.adb` (5): `Test_Leaf_Lists_Ancestor_Options`, `Test_Middle_Lists_Root_Options`, `Test_Root_Has_No_Section`, `Test_Section_Can_Be_Disabled`, `Test_Dump_Marks_Non_Inheritable`
- `aclida_integration_tests.adb` (46): `Test_Parse_Resolve_Execute`, `Test_Full_Pipeline_With_Options`, `Test_Full_Pipeline_With_Args`, `Test_Pipeline_Error_Propagation`, `Test_Single_Level_Subcommand`, `Test_Two_Level_Subcommand`, `Test_Subcommand_With_Options`, `Test_Subcommand_Alias_Resolution`, `Test_Unknown_Subcommand`, `Test_Short_Option_With_Value`, `Test_Long_Option_With_Value`, `Test_Boolean_Flag`, `Test_Combined_Short_Options`, `Test_Option_With_Equals_Sign`, `Test_Multiple_Same_Option`, `Test_Direct_Mode_No_Subcommand`, `Test_Hybrid_Mode_Subcommand_Priority`, `Test_Hybrid_Mode_Arg_Fallback`, `Test_Normal_Mode_Strict_Resolution`, `Test_Unknown_Command_With_Suggestion`, `Test_Unknown_Option_With_Suggestion`, `Test_Missing_Required_Error`, `Test_Validation_Error_Integration`, `Test_Error_Color_Output`, `Test_Error_Context_Information`, `Test_Validator_Chain_Integration`, `Test_Multiple_Validation_Errors`, `Test_Pattern_Validation`, `Test_Length_Validation`, `Test_Pre_Hook_Execution`, `Test_Post_Hook_Execution`, `Test_Hook_Execution_Order`, `Test_Middleware_Execution`, `Test_Global_Hook_Registration`, `Test_Empty_Input`, `Test_Only_Options`, `Test_Double_Dash_Delimiter`, `Test_Very_Long_Argument`, `Test_Special_Characters_In_Value`, `Test_Stdio_Marker`, `Test_Quoted_Values`, `Test_Lexer_All_Token_Types`, `Test_Parser_Error_Recovery`, `Test_Context_All_Accessors`, `Test_Registry_Edge_Cases`, `Test_Execution_All_Statuses`
- `aclida_level_classification_tests.adb` (6): `Test_Sub_Command_Version_Option`, `Test_Builtin_Version_At_Sub_Level`, `Test_Short_Spelling_Two_Shapes`, `Test_Direct_Mode_Sub_Command_Word`, `Test_Token_Locations`, `Test_Token_Levels`
- `aclida_parse_diagnostics_tests.adb` (14): `Test_Unknown_Option_Suggestion`, `Test_Option_Before_Its_Command`, `Test_Missing_Value`, `Test_Surplus_After_Option`, `Test_Repeated_Option`, `Test_Repeated_Negated_Flag`, `Test_Unknown_Command`, `Test_BSD_Usage_Code`, `Test_Suggestion_Limits`, `Test_Conversion_Error`, `Test_Env_Value_Error`, `Test_Value_Suggestion`, `Test_Collected_Argument_Warning`, `Test_Short_Form_Named_As_Typed`
- `aclida_root_command_tests.adb` (65): `Test_New_Root_Command`, `Test_Builtin_Help_Flag`, `Test_Builtin_Version_Flag`, `Test_Root_Command_Accessors`, `Test_Set_Get_Version`, `Test_Version_In_Help`, `Test_Empty_Version`, `Test_Add_Author`, `Test_Set_Authors`, `Test_Get_Authors`, `Test_Authors_In_Help`, `Test_Multiple_Authors`, `Test_Set_Metadata`, `Test_Get_Metadata`, `Test_Has_Metadata`, `Test_Get_Missing_Metadata`, `Test_Overwrite_Metadata`, `Test_Set_Get_Long_Description`, `Test_Long_Description_In_Help`, `Test_Long_Description_Fallback`, `Test_Subcommand_Shows_Short_Desc`, `Test_Generate_Help_Basic`, `Test_Help_Usage_Line`, `Test_Help_Options_Section`, `Test_Add_Argument_Root_Help`, `Test_Add_Argument_Subcommand_Help`, `Test_Help_For_Subcommand`, `Test_Help_Subcommands_List`, `Test_Help_Hides_Hidden_Subcommands`, `Test_Add_Subcommand`, `Test_Find_Subcommand`, `Test_Subcommand_Count`, `Test_Add_Nested_Subcommand`, `Test_Three_Level_Nesting`, `Test_Find_Nested_Subcommand`, `Test_Nested_Subcommand_Count`, `Test_Get_Path_String`, `Test_Help_Nested_Command_Path`, `Test_Mixed_Parent_With_Handler`, `Test_Set_Root_Handler`, `Test_Set_Subcommand_Handler`, `Test_Exit_Code_Constants`, `Test_Builtin_Subcommands_Deferred`, `Test_Help_In_Commands_List`, `Test_Help_Subcommand_Id_Tracking`, `Test_Conflict_Detection_Setup`, `Test_Fallback_Help_Flag_Character`, `Test_Set_Get_Category`, `Test_Multiple_Categories_In_Help`, `Test_Mixed_Categorized_Uncategorized`, `Test_Uncategorized_Commands_Header`, `Test_Category_Alphabetical_Order`, `Test_Command_Category_Display_Priority_Order`, `Test_Option_Category_Via_Factory`, `Test_Option_Category_Via_Setter`, `Test_Multiple_Option_Categories_In_Help`, `Test_Mixed_Categorized_Uncategorized_Options`, `Test_Uncategorized_Options_With_Builtins`, `Test_Option_Category_Alphabetical_Order`, `Test_Option_Category_Display_Priority_Order`, `Test_Set_Get_Epilogue`, `Test_Single_Line_Epilogue_In_Help`, `Test_Multi_Line_Epilogue_In_Help`, `Test_Empty_Epilogue_No_Output`, `Test_Run_Lifecycle_Ready`
- `aclida_shortcuts_tests.adb` (30): `Test_Empty_Tokens_Length_Zero`, `Test_Token_Vector_Append_Grows`, `Test_Token_Vector_Element_Order`, `Test_Empty_Entries_Length_Zero`, `Test_Entries_Append_Round_Trip`, `Test_Make_Found_Round_Trip`, `Test_Make_Absent_Status`, `Test_Make_Failed_Error_Round_Trip`, `Test_Result_Success`, `Test_Result_Failure_Round_Trip`, `Test_Static_Make_Name`, `Test_Static_Lookup_Empty_Absent`, `Test_File_Create_Calls_Load`, `Test_File_Name_Format`, `Test_Stub_Provider_Name_And_Lookup`, `Test_Enable_Shortcuts_Idempotent`, `Test_Register_Shortcut_Provider_Success`, `Test_Add_Empty_Token_Failure`, `Test_Add_Empty_Expansion_Failure`, `Test_Remove_Unknown_Token_Failure`, `Test_Bind_Shortcuts_Basic_Expansion`, `Test_Bind_Shortcuts_First_Found_Wins`, `Test_Bind_Shortcuts_Failed_Provider_Continues`, `Test_Register_Collides_With_Subcommand_Name`, `Test_Register_Collides_With_Alias`, `Test_Register_Collides_With_Earlier_Provider`, `Test_File_Add_Persists_Via_Save`, `Test_File_Add_Rollback_On_Save_Failure`, `Test_Register_Builtin_Adds_Subcommands`, `Test_Static_Add_Replaces_Duplicate`
- `aclida_type_info_tests.adb` (8): `Test_Untyped_And_Flag`, `Test_Integer`, `Test_Modular`, `Test_Float`, `Test_Fixed`, `Test_Enumeration`, `Test_String`, `Test_Boolean`
- `aclida_typed_constraints_tests.adb` (18): `Test_Create_Less_Than`, `Test_Create_Less_Or_Equal`, `Test_Create_Greater_Than`, `Test_Create_Greater_Or_Equal`, `Test_Create_Equals`, `Test_Create_Not_Equals`, `Test_Create_In_Range`, `Test_Condition_String_Representation`, `Test_Condition_Primary_Option_Name`, `Test_Type_Minimum_Value`, `Test_Type_Maximum_Value`, `Test_Zero_Boundary`, `Test_Float_Comparisons`, `Test_Float_Range`, `Test_Enum_Equals`, `Test_Enum_Not_Equals`, `Test_Enum_All_Values`, `Test_Enum_Condition_Uses_Custom_Representation`
- `aclida_typed_env_vars_tests.adb` (43): `Test_Int_Env_Var_Is_Environment_Variable_Class`, `Test_Enum_Env_Var_Is_Environment_Variable_Class`, `Test_Float_Env_Var_Is_Environment_Variable_Class`, `Test_Fixed_Env_Var_Is_Environment_Variable_Class`, `Test_Modular_Env_Var_Is_Environment_Variable_Class`, `Test_Bool_Value_Env_Var_Is_Environment_Variable_Class`, `Test_Bool_Presence_Env_Var_Is_Environment_Variable_Class`, `Test_Env_Var_Is_Also_Abstract_Argument_Class`, `Test_Factory_Stores_Name_In_Entity`, `Test_Factory_Stores_Description_In_Entity`, `Test_Factory_Sets_Env_Is_Explicit_True`, `Test_Factory_Hidden_Default_Is_False`, `Test_Factory_Hidden_True_When_Requested`, `Test_Factory_Sensitive_Default_Is_False`, `Test_Factory_Sensitive_True_When_Requested`, `Test_Factory_Group_ID_Stored`, `Test_Required_Arity_Minimum_Is_One`, `Test_Optional_Arity_Minimum_Is_Zero`, `Test_One_Or_More_Arity_Accepted`, `Test_Zero_Or_More_Arity_Accepted`, `Test_Get_Arity_Returns_Configured_Arity`, `Test_Bool_Value_Mode_Is_Env_Variable_Class`, `Test_Bool_Presence_Mode_Is_Presence_Type`, `Test_Presence_Means_True_Stored`, `Test_Presence_Means_False_Stored`, `Test_Bool_True_Parsed_From_String_True`, `Test_Bool_True_Parsed_From_String_One`, `Test_Bool_True_Parsed_From_String_Yes`, `Test_Bool_False_Parsed_From_String_Zero`, `Test_Bool_Numeric_Disabled_Does_Not_Accept_One`, `Test_Variadic_Int_Accepts_Multiple_Values`, `Test_Variadic_Enum_Preserves_Order`, `Test_Env_Section_In_Help_Default_False`, `Test_Env_Section_In_Help_Set_True`, `Test_Env_Section_In_Help_Toggled_Back_To_False`, `Test_Sensitive_Default_False_On_Entity`, `Test_Sensitive_True_Via_Factory`, `Test_Sensitive_Set_True_Via_Setter`, `Test_Count_Zero_Before_Any_Registration`, `Test_Count_Increments_After_Add`, `Test_Entity_Retrievable_By_Index`, `Test_Registration_Order_Preserved`, `Test_Sixty_Five_Entities_Accepted`
- `aclida_typed_relationships_tests.adb` (16): `Test_Create_Mutually_Exclusive`, `Test_Create_At_Least_One`, `Test_Create_Exactly_One`, `Test_Create_Co_Occurring`, `Test_Create_Requires_Single`, `Test_Create_Requires_Multiple`, `Test_Create_Implies`, `Test_Create_Conflicts`, `Test_When_Less_Than_Requires`, `Test_When_Less_Than_Forbids`, `Test_When_Greater_Than_Requires`, `Test_When_Greater_Than_Forbids`, `Test_When_In_Range_Requires`, `Test_When_In_Range_Forbids`, `Test_When_Value_Requires`, `Test_When_Value_Forbids`
- `aclida_validation_tests.adb` (28): `Test_Validation_Success`, `Test_Validation_Failure`, `Test_Aggregate_Empty`, `Test_Aggregate_Add_Errors`, `Test_Aggregate_To_Single`, `Test_Get_All_Errors`, `Test_Aggregate_Capacity_Overflow`, `Test_Empty_Chain`, `Test_Single_Validator`, `Test_Multiple_Validators`, `Test_Validate_First_Failure`, `Test_Parameterized_Validators_In_Chain`, `Test_Chain_Capacity_Truncation`, `Test_Not_Empty`, `Test_Not_Blank`, `Test_Max_Length`, `Test_Min_Length`, `Test_Alphanumeric_Only`, `Test_Letters_Only`, `Test_Digits_Only`, `Test_Matches_Pattern`, `Test_Make_Max_Length`, `Test_Make_Min_Length`, `Test_Make_Pattern`, `Test_Multiple_Max_Length_Validators`, `Test_Multiple_Min_Length_Validators`, `Test_Multiple_Pattern_Validators`, `Test_Five_Max_Length_Validators_Independent`
- `aclida_value_providers_tests.adb` (27): `Test_Make_Found_Empty_Values`, `Test_Make_Found_Multi_Value`, `Test_Make_Found_Sensitive_True`, `Test_Make_Found_Sensitive_False`, `Test_Make_Found_Single_Value`, `Test_Make_Absent_Status`, `Test_Make_Skipped_Status`, `Test_Inspectors_Mutually_Exclusive`, `Test_Make_Failed_Error_Round_Trip`, `Test_Empty_Path_Length_Zero`, `Test_Append_Segment_Grows_Length`, `Test_Segment_Preserves_Order`, `Test_Empty_Values_Length_Zero`, `Test_Append_Grows_Length`, `Test_Element_Preserves_Order`, `Test_Register_Three_Providers`, `Test_Stub_Provider_Name`, `Test_Stub_Provider_Lookup_Found`, `Test_String_Default_Count_And_Value`, `Test_Integer_Default_Count_And_Value`, `Test_Enumeration_Default_Count_And_Value`, `Test_No_Default_Count_Zero`, `Test_Provider_Value_When_Otherwise_Unset`, `Test_Provider_Beats_Default`, `Test_Skipped_And_Absent_Fall_Through`, `Test_First_Found_Wins_No_Merge`, `Test_Failed_Provider_Does_Not_Abort`
- `test_category_descriptions.adb` (7): `Test_No_Description_Backward_Compat`, `Test_Short_Description_Same_Line`, `Test_Long_Description_Next_Line`, `Test_Multiline_Description`, `Test_Option_Category_Description`, `Test_Get_Returns_Empty_When_Not_Set`, `Test_Set_Category_Convenience`

### 6. Duplicates and dead code

`census_misc.py`. Normalised (whitespace/comment-stripped) bodies: **0 identical groups**. Routine names occurring in several files: **32** (expected — the same shape is re-tested per fixture or per type). Test files not registered: **0**. Helpers never referenced anywhere in the suite: **1**.

Routine names across files:

- `Test_Add_Subcommand`: `aclida_command_tests.adb:249`, `aclida_root_command_tests.adb:612`
- `Test_Builtin_Version_Flag`: `aclida_command_serialization_tests.adb:2231`, `aclida_root_command_tests.adb:116`
- `Test_Combined_Short_Options`: `aclida_cli_parsing_lexer_tests.adb:148`, `aclida_integration_tests.adb:644`
- `Test_Consistent_Value_Surface`: `aclida_option_delimiter_tests.adb:481`, `aclida_optional_value_tests.adb:442`
- `Test_Create_Argument_Default_Collection`: `aclida_types_constrained_enumerations_tests.adb:252`, `aclida_types_constrained_fixed_point_tests.adb:255`, `aclida_types_constrained_floats_tests.adb:250`, `aclida_types_constrained_integers_tests.adb:252`, `aclida_types_constrained_modular_tests.adb:269`, `aclida_types_constrained_strings_tests.adb:361`
- `Test_Create_Option_Default_Collection`: `aclida_types_constrained_enumerations_tests.adb:265`, `aclida_types_constrained_fixed_point_tests.adb:268`, `aclida_types_constrained_floats_tests.adb:263`, `aclida_types_constrained_integers_tests.adb:265`, `aclida_types_constrained_modular_tests.adb:282`, `aclida_types_constrained_strings_tests.adb:386`
- `Test_Create_Option_No_Default`: `aclida_types_constrained_enumerations_tests.adb:122`, `aclida_types_constrained_fixed_point_tests.adb:106`, `aclida_types_constrained_floats_tests.adb:112`, `aclida_types_constrained_integers_tests.adb:113`, `aclida_types_constrained_modular_tests.adb:115`, `aclida_types_constrained_strings_tests.adb:232`
- `Test_Create_Option_With_Default`: `aclida_types_constrained_enumerations_tests.adb:137`, `aclida_types_constrained_fixed_point_tests.adb:121`, `aclida_types_constrained_floats_tests.adb:127`, `aclida_types_constrained_integers_tests.adb:128`, `aclida_types_constrained_modular_tests.adb:130`
- `Test_Create_Option_With_Metadata_Parity`: `aclida_types_constrained_enumerations_tests.adb:210`, `aclida_types_constrained_fixed_point_tests.adb:212`, `aclida_types_constrained_floats_tests.adb:207`, `aclida_types_constrained_integers_tests.adb:210`, `aclida_types_constrained_modular_tests.adb:226`
- `Test_Custom_Validator_Failure`: `aclida_types_constrained_enumerations_tests.adb:342`, `aclida_types_constrained_fixed_point_tests.adb:330`, `aclida_types_constrained_floats_tests.adb:324`, `aclida_types_constrained_integers_tests.adb:340`, `aclida_types_constrained_modular_tests.adb:343`
- `Test_Custom_Validator_Success`: `aclida_types_constrained_enumerations_tests.adb:331`, `aclida_types_constrained_fixed_point_tests.adb:318`, `aclida_types_constrained_floats_tests.adb:313`, `aclida_types_constrained_integers_tests.adb:329`, `aclida_types_constrained_modular_tests.adb:332`
- `Test_Delimiter_Forces_Positional`: `aclida_cli_parsing_lexer_tests.adb:282`, `aclida_cli_parsing_parser_tests.adb:251`
- `Test_Deprecated_Option`: `aclida_application_diagnostics_tests.adb:196`, `aclida_command_options_tests.adb:535`
- `Test_Empty_Input`: `aclida_arity_tests.adb:631`, `aclida_cli_parsing_lexer_tests.adb:468`, `aclida_cli_parsing_parser_tests.adb:89`, `aclida_integration_tests.adb:1303`
- `Test_Exactly_One`: `aclida_arity_tests.adb:178`, `aclida_constraint_diagnostics_tests.adb:496`
- `Test_Find_Subcommand`: `aclida_command_tests.adb:344`, `aclida_root_command_tests.adb:625`
- `Test_Get_Local_Option`: `aclida_command_options_tests.adb:644`, `aclida_execution_tests.adb:432`
- `Test_Make_Absent_Status`: `aclida_shortcuts_tests.adb:363`, `aclida_value_providers_tests.adb:208`
- `Test_Make_Failed_Error_Round_Trip`: `aclida_shortcuts_tests.adb:375`, `aclida_value_providers_tests.adb:250`
- `Test_Missing_Required_Error`: `aclida_error_tests.adb:307`, `aclida_integration_tests.adb:873`
- `Test_Multiple_Long_Options`: `aclida_cli_parsing_lexer_tests.adb:229`, `aclida_cli_parsing_parser_tests.adb:198`
- `Test_Multiple_Validators`: `aclida_types_constrained_integers_tests.adb:357`, `aclida_validation_tests.adb:238`
- `Test_Multiple_Values`: `aclida_types_constrained_enumerations_tests.adb:195`, `aclida_types_constrained_fixed_point_tests.adb:192`, `aclida_types_constrained_floats_tests.adb:192`, `aclida_types_constrained_integers_tests.adb:183`, `aclida_types_constrained_modular_tests.adb:211`
- `Test_Non_Inheritable_Owner_Only`: `aclida_scoped_constraints_tests.adb:171`, `aclida_scoped_env_tests.adb:200`
- `Test_Options_After_Delimiter`: `aclida_cli_parsing_lexer_tests.adb:309`, `aclida_cli_parsing_parser_tests.adb:275`
- `Test_Post_Hook_Execution`: `aclida_execution_tests.adb:798`, `aclida_integration_tests.adb:1135`
- `Test_Pre_Hook_Execution`: `aclida_execution_tests.adb:724`, `aclida_integration_tests.adb:1104`
- `Test_Range_Description`: `aclida_types_constrained_fixed_point_tests.adb:411`, `aclida_types_constrained_floats_tests.adb:404`, `aclida_types_constrained_integers_tests.adb:492`, `aclida_types_constrained_modular_tests.adb:420`
- `Test_Short_Option_With_Value`: `aclida_cli_parsing_parser_tests.adb:114`, `aclida_integration_tests.adb:616`
- `Test_Stdio_Marker`: `aclida_cli_parsing_lexer_tests.adb:296`, `aclida_cli_parsing_parser_tests.adb:265`, `aclida_integration_tests.adb:1351`
- `Test_Unknown_Command_With_Suggestion`: `aclida_error_tests.adb:139`, `aclida_integration_tests.adb:845`
- `Test_Unknown_Option_With_Suggestion`: `aclida_error_tests.adb:167`, `aclida_integration_tests.adb:860`

Dead helpers:

- `aclida_execution_tests.adb:94` `Exit_Handler`

### 7. Runtime-only defects (best effort)

The test-generation `-gnatc` oracle cannot see elaboration-time range checks. `census_misc.py` scans for the shapes named in the packet.

- range-constrained objects initialised `0` (type ending `Id`/`Index`/…): **0** — the `Command_Id := 0` shape is absent from the current suite (`Command_Id` is `range 1 .. Max_Commands`; no test initialises one to 0).
- `Add_Exit_Code` calls using a reserved numeric code (2, 3, 4, 64, 78): **7** — all use the never-failing `Status` overload and assert `Rejected_Reserved`; these are the policy tests, not defects.

  - `aclida_cli_hooks_tests.adb:1215` — Root.Add_Exit_Code (App, 78, To_String_Type ("Custom config error"), Status);
  - `aclida_cli_hooks_tests.adb:1238` — Root.Add_Exit_Code (App, 64, To_String_Type ("Custom usage"), Status);
  - `aclida_exit_code_tests.adb:903` — Cmd.Add_Exit_Code (C, 2, +"Custom usage", Status);
  - `aclida_exit_code_tests.adb:906` — Cmd.Add_Exit_Code (C, 3, +"Custom internal", Status);
  - `aclida_exit_code_tests.adb:908` — Cmd.Add_Exit_Code (C, 4, +"Custom hook", Status);
  - `aclida_exit_code_tests.adb:930` — Root.Add_Exit_Code (R, 78, +"Custom config error", Status);
  - `aclida_exit_code_tests.adb:932` — Root.Add_Exit_Code (R, 64, +"Custom usage error", Status);

- package-level mutable variables: **141**; 5 are never reassigned after their declaration (constant-like yet not `constant`). A per-test reset matrix is not mechanically recoverable here; the full variable list with `reset_in_setup` / `reset_in_teardown` / `reassigned_after_declaration` flags is in `census_misc.json`.

### 8. Weakening signals

`TODO`/`FIXME`/`skip`/`disabled`/`temporarily`/`known failure`/`workaround`/`flaky`: **39 lines** (many are legitimate test names or fixture data — the reviewers should read them). Commented-out `Assert`: **0**.

- `aclida_command_serialization_tests.adb:1110` [skipped] AUnit.Format ("Excluded captured Id skipped; registry-only form emits it")));    --  @relation(REQ-IRJSON-008)
- `aclida_completion_runtime_tests.adb:414` [skipped] Add (Test_Leaf_After_Parent_Option_Value'Access, "FUNC-SHELL-019: option value skipped, leaf resolved");
- `aclida_completion_tests.adb:1509` [skipped] AUnit.Format ("Generated zsh script passes `zsh -n` syntax check (skipped if absent)")));
- `aclida_completion_tests.adb:1513` [skipped] AUnit.Format ("Generated bash script passes shellcheck (skipped if absent)")));
- `aclida_completion_tests.adb:1568` [skip] --  No bash on this host — skip gracefully (still counts as pass).
- `aclida_completion_tests.adb:1700` [Skip] return;  --  Skip gracefully when bash is not on this host.
- `aclida_completion_tests.adb:1785` [Skip] return;  --  Skip gracefully when zsh is not installed.
- `aclida_completion_tests.adb:1839` [Skip] return;  --  Skip gracefully when shellcheck is not installed.
- `aclida_completion_tests.adb:3422` [skipped] --  Up to three ASCII values (empty actuals are skipped).
- `aclida_constraint_diagnostics_tests.adb:43` [skipped] --  prove that a short-circuit skipped a later rule.
- `aclida_env_prefix_runtime_tests.adb:401` [disabled] --  No Set_Env_Prefix call: derivation is disabled.
- `aclida_env_prefix_runtime_tests.adb:415` [disabled] "With an empty prefix the env variable must never be read (derivation disabled)");
- `aclida_env_prefix_runtime_tests.adb:476` [skipped] "Env-filled entity must keep Value_Source = Environment (provider slot skipped)");
- `aclida_env_prefix_runtime_tests.adb:637` [skipped] Assert (Args.Is_Env_Explicit (Opt), "Set_Env_Name must mark the mapping explicit (derivation skipped)");
- `aclida_env_prefix_runtime_tests.adb:659` [skip] (Long_Name => +"skip-me", Description => +"Empty-env entity without opt-in", Default => +"default-kept");
- `aclida_error_tests.adb:267` [Disabled] "Disabled hint formatting should be 'error: Test', got: " & Formatted_Without);
- `aclida_help_tests.adb:343` [disabled] --  Test 4: env section remains disabled unless explicitly enabled
- `aclida_help_tests.adb:378` [disabled] ("Environment variables section is disabled by default"))); --  @relation(FUNC-SHELL-002-E) @relation(FUNC-HELP-010)
- `aclida_help_tests.adb:535` [skipped] --  assertion is skipped gracefully (test PASSES trivially) -- the
- `aclida_help_tests.adb:655` [XXX] --  XXX(t7-upstream-getters): The U+2026 SURVIVAL in the
- `aclida_help_tests.adb:693` [skip] --  treat the silent '?' substitution on vss: skip
- `aclida_i18n_tests.adb:22` [skipped] --  message families.  Comment-skipped here (see the sweep section header):
- `aclida_i18n_tests.adb:1040` [skipped] --  Comment-skipped families (no test here):
- `aclida_occurrence_policy_tests.adb:492` [Skip] (Long_Name => +"no-section", Description => +"Skip a section", Occurrences => Occ.Repeatable);
- `aclida_occurrence_policy_tests.adb:509` [Skip] (Long_Name => +"no-section", Description => +"Skip a section", Occurrences => Occ.Repeatable);
- `aclida_posix_compliance_tests.adb:264` [TODO] --  TODO: Implement when prefix matching is supported
- `aclida_posix_compliance_tests.adb:275` [TODO] --  TODO: Test ambiguity detection (--ba between --badger and --bat)
- `aclida_posix_compliance_tests.adb:293` [TODO] --  TODO: When --ba option exists alongside --badger
- `aclida_shortcuts_tests.adb:507` [disabled] Assert (not Root.Are_Shortcuts_Enabled (R), "Fresh Root_Command must have shortcuts disabled");
- `aclida_types_constrained_strings_tests.adb:1385` [disabled] Cond : constant Condition_Interface_Ref := String_Args.Constraints (Opt).Not_Equals (To_String_Type ("disabled"));
- `aclida_unicode_error_tests.adb:53` [skip] --  depend on byte preservation must skip when this returns False;
- `aclida_value_providers_tests.adb:63` [Skipped] --  to Absent / Skipped / Failed, or to match only a specific long name.
- `aclida_value_providers_tests.adb:106` [Skipped] when VP.Skipped =>
- `aclida_value_providers_tests.adb:224` [Skipped] Assert (VP.Status (R) = VP.Skipped, "Status must be Skipped");
- `aclida_value_providers_tests.adb:226` [Skipped] Assert (not VP.Is_Found (R), "Skipped is not Found");
- `aclida_value_providers_tests.adb:246` [Skipped] "Skipped result must satisfy only Is_Skipped");
- `aclida_value_providers_tests.adb:445` [Skipped] --  provider hit, honour first-Found-wins (no merge), let Skipped/Absent fall
- `aclida_value_providers_tests.adb:502` [Skipped] P_Skip : aliased Stub_Provider := (VP.Value_Provider with Id => 1, Outcome => VP.Skipped, others => <>);
- `aclida_value_providers_tests.adb:514` [Skipped] (Args.Get_Value_Source (Opt) = VS.Default, "Skipped/Absent providers must fall through to the Default source");

### 9. Size and shape

Files over 2,000 lines:

- `aclida_completion_tests.adb` — 3742 lines, 122 routines
- `aclida_help_pipeline_tests.adb` — 2660 lines, 79 routines
- `aclida_command_serialization_tests.adb` — 2432 lines, 42 routines
- `aclida_i18n_tests.adb` — 2174 lines, 51 routines

15 longest routines:

| lines | routine |
|---:|---|
| 132 | `aclida_help_tests.adb:570` `Test_Description_Preserves_Non_Latin1` |
| 128 | `aclida_completion_tests.adb:1630` `Test_Bash_Completion_Function_Populates_COMPREPLY` |
| 116 | `aclida_command_serialization_aclida2_tests.adb:616` `Test_Constraints` |
| 108 | `aclida_command_serialization_aclida2_tests.adb:376` `Test_Typed_Kinds` |
| 103 | `aclida_completion_tests.adb:1870` `Test_Positional_Args_Demo_Version_And_Validation` |
| 87 | `aclida_env_prefix_runtime_tests.adb:1091` `Test_Standalone_Env_Entity_Explicit_Name_Only` |
| 85 | `aclida_i18n_tests.adb:1390` `Test_Prerequisite_Equals_Callback_Params_Include_Expected_Value` |
| 83 | `aclida_diagnostics_rendering_tests.adb:225` `Test_Highlight_Roles` |
| 80 | `aclida_help_pipeline_tests.adb:2201` `Test_Delimiter_Annotation_IR_And_Order` |
| 67 | `aclida_command_serialization_aclida2_tests.adb:488` `Test_Defaults_Arity_Positionals` |
| 63 | `aclida_constraint_introspection_tests.adb:492` `Test_Composed_Rule` |
| 61 | `aclida_command_serialization_aclida2_tests.adb:200` `Test_Info_Settings` |
| 61 | `aclida_diagnostics_rendering_tests.adb:161` `Test_Repeat_Block_Color` |
| 61 | `aclida_env_prefix_runtime_tests.adb:755` `Test_Sensitive_Malformed_Env_Redacts_Value` |
| 61 | `aclida_i18n_tests.adb:1076` `Test_Arity_Validation_Messages_Identity_Exact` |

Per-file line/routine counts are in the item-1 table above and in `census_misc.json` (`shape.files`).

### 10. Test-crate compiler style warnings

Build: `cd libs/cli/tests && alr build` (default `standard` backend, `Ada_Compiler_Switches` includes `-gnatwa`, `-gnatyc` …, the crate is not built with `-gnatwe` so style warnings do not fail the build). The full compiler log is committed as `W3-census/test_build.log`; the test run output as `W3-census/test_run.log`. `parse_style_warnings.py` groups the compiler diagnostics.

- test-crate diagnostics: **2786** in 84 files
- library diagnostics built as a dependency: 1

| count | kind |
|---:|---|
| 2057 | `(style) -gnatyc two spaces required` |
| 187 | `warning -gnatw_a use of an anonymous access type allocator` |
| 71 | `warning -gnatwj array aggregate using () is an obsolescent syntax, use [] instead` |
| 62 | `warning -gnatwc condition is always True` |
| 54 | `warning -gnatwk "Arg" is not modified, could be declared constant` |
| 40 | `(style) -gnatyO missing "overriding" indicator in body of "Name"` |
| 26 | `(style) -gnatyO missing "overriding" indicator in body of "Register_Tests"` |
| 24 | `warning -gnatwc condition can only be False if invalid values present` |
| 16 | `warning -gnatwm variable "Rule" is assigned but never read` |
| 16 | `warning -gnatwk "Opt" is not modified, could be declared constant` |
| 13 | `warning -gnatwc (see assignment at line N)` |
| 13 | `warning -gnatwk "Root_Command" is not modified, could be declared constant` |
| 13 | `warning -gnatwk "Port_Opt" is not modified, could be declared constant` |
| 12 | `warning -gnatwk "Root_C" is not modified, could be declared constant` |
| 10 | `warning -gnatwk "Amount_Opt" is not modified, could be declared constant` |
| 10 | `warning -gnatwk "Hash_Opt" is not modified, could be declared constant` |
| 10 | `warning -gnatwk "Log_Opt" is not modified, could be declared constant` |
| 7 | `(style) -gnatyM this line is too long: N` |
| 6 | `warning -gnatwu use clause for type "Command_Id_Extended" defined at aclida-cli-command.ads:N has no effect` |
| 6 | `warning -gnatwr redundant with clause in body` |
| 6 | `warning -gnatwu use clause for type "Completion_Provider_Access" defined at aclida-cli-completion.ads:N has no effect` |
| 6 | `warning -gnatwk "Other" is not modified, could be declared constant` |
| 5 | `warning -gnatwb in instantiation at aclida-cli-types-constrained-fixed_point.ads:N` |
| 5 | `warning -gnatwb static fixed-point value is not a multiple of Small` |
| 5 | `warning -gnatwk "Allowed" is not modified, could be declared constant` |
| 4 | `warning -gnatwk "Flag" is not modified, could be declared constant` |
| 3 | `warning -gnatwc condition is always False` |
| 3 | `warning -gnatwk "Engine" is not modified, could be declared constant` |
| 3 | `warning -gnatwk "Result" is not modified, could be declared constant` |
| 3 | `warning -gnatwk "Byte_Opt" is not modified, could be declared constant` |
| 3 | `warning -gnatwk "Format_Opt" is not modified, could be declared constant` |
| 2 | `warning -gnatwu use clause for type "Command_Id" defined at aclida-cli-command.ads:N has no effect` |
| 2 | `warning -gnatwk "Hook_Val" is not modified, could be declared constant` |
| 2 | `warning  aspect Unreferenced specified for "Result" [enabled by default]` |
| 2 | `warning -gnatwk "Astral_Cp" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Provider" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Prob_Opt" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "ArgN" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Defaults" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Forbidden" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Output_Opt" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Fmt" is not modified, could be declared constant` |
| 2 | `warning -gnatwk "Comp_Opt" is not modified, could be declared constant` |
| 1 | `warning -gnatwu use clause for type "Hook_Procedure" defined at aclida-cli-hooks.ads:N has no effect` |
| 1 | `warning -gnatwk "HC" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Hooks" is not modified, could be declared constant` |
| 1 | `warning -gnatwu unit "SPARK.Containers.Formal.Unbounded_Vectors" is not referenced` |
| 1 | `warning -gnatwf formal parameter "Context" is not referenced` |
| 1 | `warning -gnatwu no entities of "Aclida.CLI.Parsing.Lexer" are referenced` |
| 1 | `warning -gnatwu package "Lex" is not referenced` |
| 1 | `warning -gnatwu use clause for type "Resolution_Status" defined at aclida-cli-command.ads:N has no effect` |
| 1 | `warning -gnatwu use clause for type "Argument_Access_Array" defined at aclida-cli-validation-concrete_effects.ads:N has no effect` |
| 1 | `warning -gnatwu use clause for type "Extended_Index" defined at spark-containers-formal-unbounded_vectors.ads:N, instance at aclida-cli-arguments.ads:N has no effect` |
| 1 | `warning -gnatwu procedure "Exit_Handler" is not referenced` |
| 1 | `warning -gnatwk "Context" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Root" is not modified, could be declared constant` |
| 1 | `warning -gnatwm possibly useless assignment to "Shell", value might not be referenced` |
| 1 | `warning -gnatwu function "+" is not referenced` |
| 1 | `warning -gnatwu use clause for type "Options_Format_Config" defined at aclida-cli-commands-root_command.ads:N has no effect` |
| 1 | `warning -gnatwu function "Find_Section" is not referenced` |
| 1 | `warning -gnatwu variable "Output" is not referenced` |
| 1 | `warning -gnatwu unit "Aclida.CLI.Command" is not referenced` |
| 1 | `warning -gnatwm variable "Scratch" is assigned but never read` |
| 1 | `warning -gnatwu unit "Aclida.Defaults" is not referenced` |
| 1 | `warning -gnatwu unit "Aclida.CLI.Types.Constrained.Enumerations" is not referenced` |
| 1 | `warning -gnatwu function "Create_Test_Registry" is not referenced` |
| 1 | `warning -gnatwu no entities of "Aclida.CLI.Help.Layout" are referenced` |
| 1 | `warning -gnatwu package "Lay" is not referenced` |
| 1 | `warning -gnatwu use clause for type "Section_Content_Kind" defined at aclida-cli-help.ads:N has no effect` |
| 1 | `warning -gnatwu use clause for type "AST_Node_Kind" defined at aclida-cli-parsing-ast.ads:N has no effect` |
| 1 | `warning -gnatwu use clause for type "Parse_Status" defined at aclida-cli-parsing-parser.ads:N has no effect` |
| 1 | `warning -gnatwm variable "Middleware_Order" is assigned but never read` |
| 1 | `warning -gnatwu constant "Result" is not referenced` |
| 1 | `warning -gnatwk "Ctx_Obj" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Registry" is not modified, could be declared constant` |
| 1 | `warning -gnatwu unit "Ada.Text_IO" is not referenced` |
| 1 | `warning -gnatwk "Amount_Arg" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Dur_Opt" is not modified, could be declared constant` |
| 1 | `warning -gnatwu unit "Aclida.CLI.Validation.Typed_Rules" is not referenced` |
| 1 | `warning -gnatwk "Pct_Opt" is not modified, could be declared constant` |
| 1 | `warning -gnatwu no entities of "Aclida.CLI.Validation.Concrete_Conditions" are referenced` |
| 1 | `warning -gnatwu no entities of "Aclida.CLI.Validation.Concrete_Effects" are referenced` |
| 1 | `warning -gnatwk "Agg" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Agg_Empty" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Chain" is not modified, could be declared constant` |
| 1 | `warning -gnatwu package "Cond" is not referenced` |
| 1 | `warning -gnatwu package "Eff" is not referenced` |
| 1 | `warning -gnatwk "Port_Arg" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Pct_Arg" is not modified, could be declared constant` |
| 1 | `warning -gnatwu package "Port_Args" is not referenced` |
| 1 | `warning -gnatwk "Hash_Arg" is not modified, could be declared constant` |
| 1 | `warning -gnatwu procedure "Free_List" is not referenced` |
| 1 | `warning -gnatwu procedure "Free_Groups" is not referenced` |
| 1 | `warning -gnatwr "Argument_Present_Function" is already use-visible through previous use_type_clause at line N` |
| 1 | `warning -gnatwu use clause for type "Argument_Present_Function" defined at aclida-cli-validation-effect_interface.ads:N has no effect` |
| 1 | `warning -gnatwr "Argument_Value_Function" is already use-visible through previous use_type_clause at line N` |
| 1 | `warning -gnatwu use clause for type "Argument_Value_Function" defined at aclida-cli-validation-effect_interface.ads:N has no effect` |
| 1 | `warning -gnatwu use clause for type "Category_Access" defined at aclida-cli-arguments.ads:N has no effect` |
| 1 | `warning -gnatwk "Mode_Opt" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Candidates" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Name_Opt" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Svc" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "File" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Url" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Log_Arg" is not modified, could be declared constant` |
| 1 | `warning -gnatwk "Protocol_Opt" is not modified, could be declared constant` |

The **2,057 `-gnatyc` `two spaces required`** warnings are exactly one per `--@covers` line (2057 tag lines): the GNATtest `--@covers` convention has no space after `--` and so violates `-gnatyc`. This is the carried W3/W4 item; no test is at fault, the crate is simply not built with `-gnatwe`.

Per-file diagnostic counts:

| file | diagnostics |
|---|---:|
| `aclida_completion_tests.adb` | 249 |
| `aclida_types_constrained_strings_tests.adb` | 215 |
| `aclida_cli_hooks_tests.adb` | 89 |
| `aclida_help_pipeline_tests.adb` | 89 |
| `aclida_root_command_tests.adb` | 78 |
| `aclida_command_serialization_tests.adb` | 75 |
| `aclida_cli_parsing_lexer_tests.adb` | 67 |
| `aclida_concrete_conditions_effects_tests.adb` | 67 |
| `aclida_typed_env_vars_tests.adb` | 64 |
| `aclida_integration_tests.adb` | 61 |
| `aclida_cli_parsing_parser_tests.adb` | 57 |
| `aclida_help_topic_tests.adb` | 55 |
| `aclida_posix_compliance_tests.adb` | 55 |
| `aclida_arity_tests.adb` | 52 |
| `aclida_execution_tests.adb` | 52 |
| `aclida_i18n_tests.adb` | 51 |
| `aclida_exit_code_tests.adb` | 50 |
| `aclida_command_options_tests.adb` | 48 |
| `aclida_option_arity_tests.adb` | 47 |
| `aclida_command_tests.adb` | 46 |
| `aclida_types_constrained_integers_tests.adb` | 45 |
| `aclida_validation_tests.adb` | 44 |
| `aclida_types_constrained_enumerations_tests.adb` | 43 |
| `aclida_validation_callback_arg_ref_tests.adb` | 42 |
| `aclida_delimiter_dispatch_tests.adb` | 40 |
| `aclida_suggestions_tests.adb` | 40 |
| `aclida_types_constrained_modular_tests.adb` | 40 |
| `aclida_types_constrained_fixed_point_tests.adb` | 39 |
| `aclida_typed_relationships_tests.adb` | 37 |
| `aclida_help_facade_tests.adb` | 35 |
| `aclida_occurrence_policy_tests.adb` | 35 |
| `aclida_captured_run_tests.adb` | 34 |
| `aclida_error_tests.adb` | 34 |
| `aclida_help_layout_tests.adb` | 31 |
| `aclida_shortcuts_tests.adb` | 31 |
| `aclida_env_mapping_tests.adb` | 30 |
| `aclida_env_prefix_runtime_tests.adb` | 30 |
| `aclida_value_providers_tests.adb` | 30 |
| `aclida_optional_value_tests.adb` | 29 |
| `aclida_types_constrained_floats_tests.adb` | 27 |
| `aclida_env_tests.adb` | 25 |
| `aclida_option_delimiter_tests.adb` | 25 |
| `aclida_environment_tests.adb` | 23 |
| `aclida_help_tests.adb` | 23 |
| `aclida_unified_defaults_tests.adb` | 23 |
| `aclida_typed_constraints_tests.adb` | 23 |
| `aclida_arguments_tests.adb` | 21 |
| `aclida_parse_diagnostics_tests.adb` | 20 |
| `aclida_constraint_diagnostics_tests.adb` | 19 |
| `aclida_conflict_resolution_tests.adb` | 19 |
| `aclida_unknown_parameter_tests.adb` | 19 |
| `aclida_cli_prerequisites_tests.adb` | 17 |
| `aclida_constraint_introspection_tests.adb` | 16 |
| `aclida_diagnostics_rendering_tests.adb` | 15 |
| `aclida_occurrence_help_ir_tests.adb` | 15 |
| `aclida_command_serialization_authors_tests.adb` | 14 |
| `aclida_constrained_enum_description_tests.adb` | 13 |
| `aclida_option_level_binding_tests.adb` | 13 |
| `aclida_type_info_tests.adb` | 11 |
| `aclida_scoped_env_tests.adb` | 10 |
| `aclida_completion_runtime_tests.adb` | 9 |
| `aclida_constrained_enum_alias_tests.adb` | 9 |
| `aclida_run_reset_tests.adb` | 9 |
| `aclida_scoped_constraints_tests.adb` | 9 |
| `aclida_command_serialization_aclida2_tests.adb` | 9 |
| `aclida_handler_captured_arg_access_tests.adb` | 8 |
| `aclida_help_examples_tests.adb` | 7 |
| `aclida_level_classification_tests.adb` | 7 |
| `aclida_radix_literal_tests.adb` | 7 |
| `test_category_descriptions.adb` | 7 |
| `aclida_declaration_checks_tests.adb` | 6 |
| `aclida_doc_facts_tests.adb` | 6 |
| `aclida_inherited_help_tests.adb` | 6 |
| `aclida_help_stack_probe_tests.adb` | 6 |
| `aclida_application_diagnostics_tests.adb` | 5 |
| `aclida_unicode_completion_tests.adb` | 5 |
| `aclida_unicode_error_tests.adb` | 5 |
| `aclida_unicode_help_tests.adb` | 5 |
| `aclida_help_encoding_tests.adb` | 4 |
| `aclida_utf8_argv_tests.adb` | 4 |
| `aclida_enum_description_help_tests.adb` | 3 |
| `aclida_execution_context_narrow_tests.adb` | 1 |
| `aclida-cli-help-test_seam.adb` | 1 |
| `aclida-cli-help-builder-test_seam.adb` | 1 |

## Three-slice proposal

Built by `build_slices.py`: files are bucketed by feature area, then areas are assigned greedily to the currently smallest slice, balancing line count and (as a check) flag density. Flag hits = vacuous + `always True` + no-assert + TAG-GAP + dead + weakening.

| slice | reviewer | areas | files | lines | flag hits |
|---|---|---|---:|---:|---:|
| 1 | Terra (correctness vs LLRs) | types-data | 25 | 23568 | 156 |
| 2 | Sol (edge cases / negatives) | parsing, hooks-execution, misc | 27 | 21278 | 95 |
| 3 | Opus (integrity lead) | validation, help | 35 | 23098 | 154 |

### Slice 1 — Terra (correctness vs LLRs)

Areas: types-data — 25 files, 23568 lines, 156 flag hits.

| file | lines | rout | vac | alwaysT | noass | gap | inh | weak | dead | unread |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `aclida_completion_tests.adb` | 3742 | 122 | 0 | 21 | 0 | 65 | 0 | 7 | 0 | 0 |
| `aclida_command_serialization_tests.adb` | 2432 | 42 | 0 | 4 | 2 | 0 | 42 | 1 | 0 | 0 |
| `aclida_i18n_tests.adb` | 2174 | 51 | 0 | 0 | 0 | 0 | 0 | 2 | 0 | 0 |
| `aclida_root_command_tests.adb` | 1667 | 65 | 2 | 6 | 0 | 0 | 65 | 0 | 0 | 0 |
| `aclida_integration_tests.adb` | 1522 | 50 | 0 | 0 | 1 | 0 | 46 | 0 | 0 | 1 |
| `aclida_env_prefix_runtime_tests.adb` | 1492 | 27 | 0 | 0 | 0 | 0 | 27 | 5 | 0 | 0 |
| `aclida_typed_env_vars_tests.adb` | 1251 | 52 | 0 | 0 | 0 | 3 | 43 | 0 | 0 | 0 |
| `aclida_command_tests.adb` | 1055 | 42 | 0 | 0 | 0 | 0 | 42 | 0 | 0 | 0 |
| `aclida_exit_code_tests.adb` | 1016 | 28 | 0 | 3 | 0 | 0 | 23 | 0 | 0 | 0 |
| `aclida_command_options_tests.adb` | 943 | 48 | 0 | 0 | 0 | 0 | 45 | 0 | 0 | 0 |
| `aclida_value_providers_tests.adb` | 792 | 30 | 1 | 0 | 0 | 0 | 27 | 8 | 0 | 0 |
| `aclida_command_serialization_aclida2_tests.adb` | 790 | 8 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_env_mapping_tests.adb` | 701 | 24 | 0 | 0 | 0 | 0 | 24 | 0 | 0 | 0 |
| `aclida_environment_tests.adb` | 590 | 19 | 0 | 0 | 0 | 0 | 19 | 0 | 0 | 0 |
| `aclida_command_serialization_authors_tests.adb` | 553 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_env_tests.adb` | 499 | 23 | 2 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_scoped_env_tests.adb` | 448 | 9 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_completion_runtime_tests.adb` | 432 | 8 | 0 | 0 | 0 | 0 | 4 | 1 | 0 | 0 |
| `aclida_doc_facts_tests.adb` | 321 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `test_category_descriptions.adb` | 295 | 7 | 0 | 0 | 0 | 0 | 7 | 0 | 0 | 0 |
| `aclida_unified_defaults_tests.adb` | 190 | 9 | 0 | 12 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_integration_support.adb` | 185 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_unicode_error_tests.adb` | 179 | 3 | 0 | 0 | 0 | 3 | 0 | 1 | 0 | 0 |
| `aclida_unicode_help_tests.adb` | 171 | 3 | 0 | 0 | 0 | 3 | 0 | 0 | 0 | 0 |
| `aclida_unicode_completion_tests.adb` | 128 | 3 | 0 | 0 | 0 | 3 | 0 | 0 | 0 | 0 |

Hotspots:

- `aclida_completion_tests.adb`: vacuous=0, alwaysTrue=21, noAssert=0, tagGap=65, inherited=0, weakening=7, dead=0, assignedUnread=0
- `aclida_unified_defaults_tests.adb`: vacuous=0, alwaysTrue=12, noAssert=0, tagGap=0, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_value_providers_tests.adb`: vacuous=1, alwaysTrue=0, noAssert=0, tagGap=0, inherited=27, weakening=8, dead=0, assignedUnread=0
- `aclida_root_command_tests.adb`: vacuous=2, alwaysTrue=6, noAssert=0, tagGap=0, inherited=65, weakening=0, dead=0, assignedUnread=0
- `aclida_command_serialization_tests.adb`: vacuous=0, alwaysTrue=4, noAssert=2, tagGap=0, inherited=42, weakening=1, dead=0, assignedUnread=0
- `aclida_env_prefix_runtime_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=0, inherited=27, weakening=5, dead=0, assignedUnread=0
- `aclida_unicode_error_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=3, inherited=0, weakening=1, dead=0, assignedUnread=0
- `aclida_exit_code_tests.adb`: vacuous=0, alwaysTrue=3, noAssert=0, tagGap=0, inherited=23, weakening=0, dead=0, assignedUnread=0

### Slice 2 — Sol (edge cases / negatives)

Areas: parsing, hooks-execution, misc — 27 files, 21278 lines, 95 flag hits.

| file | lines | rout | vac | alwaysT | noass | gap | inh | weak | dead | unread |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `aclida_cli_hooks_tests.adb` | 1963 | 76 | 0 | 6 | 0 | 2 | 0 | 0 | 0 | 0 |
| `aclida_option_arity_tests.adb` | 1536 | 46 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_captured_run_tests.adb` | 1417 | 31 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_cli_parsing_lexer_tests.adb` | 1382 | 67 | 0 | 0 | 0 | 0 | 59 | 0 | 0 | 0 |
| `aclida_cli_parsing_parser_tests.adb` | 1345 | 57 | 0 | 0 | 0 | 0 | 43 | 0 | 0 | 0 |
| `aclida_execution_tests.adb` | 1289 | 45 | 0 | 0 | 0 | 0 | 36 | 0 | 1 | 0 |
| `aclida_delimiter_dispatch_tests.adb` | 1252 | 39 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_optional_value_tests.adb` | 1243 | 28 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_option_delimiter_tests.adb` | 1104 | 24 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_occurrence_policy_tests.adb` | 1049 | 34 | 0 | 0 | 0 | 0 | 0 | 2 | 0 | 0 |
| `aclida_shortcuts_tests.adb` | 992 | 31 | 0 | 0 | 0 | 0 | 30 | 1 | 0 | 0 |
| `aclida_arity_tests.adb` | 914 | 43 | 0 | 0 | 0 | 0 | 38 | 0 | 0 | 0 |
| `aclida_posix_compliance_tests.adb` | 746 | 51 | 0 | 0 | 0 | 51 | 0 | 3 | 0 | 0 |
| `aclida_occurrence_help_ir_tests.adb` | 663 | 14 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_conflict_resolution_tests.adb` | 585 | 19 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_execution_context_narrow_tests.adb` | 573 | 14 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_option_level_binding_tests.adb` | 507 | 12 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_unknown_parameter_tests.adb` | 435 | 19 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_arguments_tests.adb` | 405 | 11 | 0 | 0 | 0 | 0 | 8 | 0 | 0 | 0 |
| `aclida_suggestions_tests.adb` | 400 | 21 | 0 | 0 | 0 | 21 | 0 | 0 | 0 | 0 |
| `aclida_handler_captured_arg_access_tests.adb` | 364 | 8 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_run_reset_tests.adb` | 308 | 8 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_occurrence_test_support.adb` | 279 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_cli_tests.adb` | 209 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_utf8_argv_tests.adb` | 179 | 3 | 0 | 0 | 0 | 3 | 0 | 0 | 0 | 0 |
| `aclida-cli-help-builder-test_seam.adb` | 72 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida-cli-help-test_seam.adb` | 67 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |

Hotspots:

- `aclida_posix_compliance_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=51, inherited=0, weakening=3, dead=0, assignedUnread=0
- `aclida_suggestions_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=21, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_cli_hooks_tests.adb`: vacuous=0, alwaysTrue=6, noAssert=0, tagGap=2, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_conflict_resolution_tests.adb`: vacuous=5, alwaysTrue=0, noAssert=0, tagGap=0, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_utf8_argv_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=3, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_occurrence_policy_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=0, inherited=0, weakening=2, dead=0, assignedUnread=0
- `aclida_shortcuts_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=0, inherited=30, weakening=1, dead=0, assignedUnread=0
- `aclida_execution_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=0, inherited=36, weakening=0, dead=1, assignedUnread=0

### Slice 3 — Opus (integrity lead)

Areas: validation, help — 35 files, 23098 lines, 154 flag hits.

| file | lines | rout | vac | alwaysT | noass | gap | inh | weak | dead | unread |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `aclida_help_pipeline_tests.adb` | 2660 | 79 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_types_constrained_strings_tests.adb` | 1886 | 80 | 17 | 0 | 0 | 0 | 0 | 1 | 0 | 0 |
| `aclida_help_layout_tests.adb` | 1467 | 27 | 0 | 0 | 0 | 0 | 9 | 0 | 0 | 0 |
| `aclida_help_topic_tests.adb` | 1303 | 32 | 0 | 4 | 0 | 0 | 32 | 0 | 0 | 0 |
| `aclida_concrete_conditions_effects_tests.adb` | 1223 | 62 | 0 | 0 | 0 | 0 | 59 | 0 | 0 | 0 |
| `aclida_help_facade_tests.adb` | 1168 | 31 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_validation_callback_arg_ref_tests.adb` | 878 | 27 | 0 | 6 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_constraint_diagnostics_tests.adb` | 809 | 18 | 0 | 0 | 0 | 0 | 11 | 1 | 0 | 0 |
| `aclida_help_tests.adb` | 773 | 13 | 0 | 0 | 0 | 0 | 3 | 5 | 0 | 0 |
| `aclida_validation_tests.adb` | 765 | 30 | 0 | 0 | 0 | 0 | 28 | 0 | 0 | 0 |
| `aclida_parse_diagnostics_tests.adb` | 725 | 19 | 0 | 0 | 0 | 0 | 14 | 0 | 0 | 0 |
| `aclida_cli_prerequisites_tests.adb` | 688 | 16 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_constraint_introspection_tests.adb` | 634 | 15 | 0 | 0 | 0 | 0 | 15 | 0 | 0 | 0 |
| `aclida_error_tests.adb` | 613 | 27 | 0 | 0 | 0 | 27 | 0 | 1 | 0 | 0 |
| `aclida_diagnostics_rendering_tests.adb` | 609 | 14 | 0 | 0 | 0 | 0 | 14 | 0 | 0 | 0 |
| `aclida_types_constrained_integers_tests.adb` | 551 | 17 | 0 | 0 | 0 | 17 | 0 | 0 | 0 | 0 |
| `aclida_types_constrained_enumerations_tests.adb` | 494 | 17 | 0 | 0 | 0 | 17 | 0 | 0 | 0 | 0 |
| `aclida_scoped_constraints_tests.adb` | 457 | 8 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_typed_constraints_tests.adb` | 447 | 18 | 0 | 0 | 0 | 0 | 18 | 0 | 0 | 0 |
| `aclida_types_constrained_modular_tests.adb` | 439 | 15 | 0 | 0 | 0 | 15 | 0 | 0 | 0 | 0 |
| `aclida_types_constrained_fixed_point_tests.adb` | 430 | 13 | 0 | 0 | 0 | 13 | 0 | 0 | 0 | 0 |
| `aclida_types_constrained_floats_tests.adb` | 423 | 14 | 0 | 0 | 0 | 14 | 0 | 0 | 0 | 0 |
| `aclida_constrained_enum_description_tests.adb` | 413 | 10 | 0 | 0 | 0 | 0 | 10 | 0 | 0 | 0 |
| `aclida_typed_relationships_tests.adb` | 370 | 16 | 16 | 0 | 0 | 0 | 16 | 0 | 0 | 16 |
| `aclida_type_info_tests.adb` | 326 | 8 | 0 | 0 | 0 | 0 | 8 | 0 | 0 | 0 |
| `aclida_declaration_checks_tests.adb` | 319 | 5 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_radix_literal_tests.adb` | 297 | 6 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_help_stack_probe_tests.adb` | 297 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 1 |
| `aclida_application_diagnostics_tests.adb` | 290 | 4 | 0 | 0 | 0 | 0 | 4 | 0 | 0 | 0 |
| `aclida_level_classification_tests.adb` | 271 | 6 | 0 | 0 | 0 | 0 | 6 | 0 | 0 | 0 |
| `aclida_inherited_help_tests.adb` | 260 | 5 | 0 | 0 | 0 | 0 | 5 | 0 | 0 | 0 |
| `aclida_constrained_enum_alias_tests.adb` | 246 | 8 | 0 | 0 | 0 | 0 | 8 | 0 | 0 | 0 |
| `aclida_help_examples_tests.adb` | 245 | 6 | 0 | 0 | 0 | 0 | 5 | 0 | 0 | 0 |
| `aclida_help_encoding_tests.adb` | 181 | 3 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| `aclida_enum_description_help_tests.adb` | 141 | 3 | 0 | 0 | 0 | 0 | 3 | 0 | 0 | 0 |

Hotspots:

- `aclida_error_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=27, inherited=0, weakening=1, dead=0, assignedUnread=0
- `aclida_types_constrained_strings_tests.adb`: vacuous=17, alwaysTrue=0, noAssert=0, tagGap=0, inherited=0, weakening=1, dead=0, assignedUnread=0
- `aclida_types_constrained_enumerations_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=17, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_types_constrained_integers_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=17, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_typed_relationships_tests.adb`: vacuous=16, alwaysTrue=0, noAssert=0, tagGap=0, inherited=16, weakening=0, dead=0, assignedUnread=16
- `aclida_types_constrained_modular_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=15, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_types_constrained_floats_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=14, inherited=0, weakening=0, dead=0, assignedUnread=0
- `aclida_types_constrained_fixed_point_tests.adb`: vacuous=0, alwaysTrue=0, noAssert=0, tagGap=13, inherited=0, weakening=0, dead=0, assignedUnread=0

## Artifacts

| script | output |
|---|---|
| `extract_inventory.py` | `inventory.json` |
| `reconcile_inventory.py` | `reconciliation.json` |
| `load_requirements.py` (`engine/requirements/.venv/bin/python`) | `requirements_index.json` |
| `census_tags.py` | `tags.json` |
| `analyze_assertions.py` | `assertions.json` |
| `census_misc.py` | `census_misc.json` |
| `parse_style_warnings.py` | `style_warnings.json` |
| `build_slices.py` | `slices.json` |
| `render_report.py` | this file |
| (evidence) `alr build` log | `test_build.log` |
| (evidence) test-run output | `test_run.log` |

