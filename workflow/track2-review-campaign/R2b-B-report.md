# R2b Group B report — per-routine `--@covers` narrowing

Worker: codeur-pi. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2b-b`, branch
`track2/r2b-b`, from `track2/r2-retag` @ `562528f`.

Packet: `workflow/track2-review-campaign/R2-packet.md`. Overriding decision:
**A35** — copying a banner's tag set onto every routine is not acceptable; every
routine is tagged only with the LLR statement(s) whose text its body actually
verifies (narrowest, `verification: test`), or `--@covers none: <specific reason>`.
Every routine in the seven Group B files now has a routine-level tag and no
routine depends on a suite-banner `--@covers` any more.

Only tag/comment lines changed: for the 204 rows with a new payload the two
`--@covers` / inherited-note lines were replaced by one routine-level line; for the
27 serialization rows whose payload was already the correct LLR, only the inherited
note was removed. `git diff` over the seven files is comment-only.

## Per-routine table (233 in-scope routines)

`old tag` is the tag carried before this pass (a banner payload or a generic
`none:`); `new tag` is the routine-level tag written by this pass. The
justification names the statement text the routine verifies, or the specific
reason no test-verified statement applies.

| file | routine | old tag | new tag | justification |
|---|---|---|---|---|
| aclida_completion_tests.adb | Test_Value_Hint_Kind_Values | none: TAG-GAP, no requirement cited by the legacy test | none: Value_Hint_Kind taxonomy governed by the review-verified llr_20_shell.36 | Value_Hint_Kind taxonomy governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Completion_Directive_Constants | none: TAG-GAP, no requirement cited by the legacy test | none: completion directive constants governed by the review-verified llr_20_shell.37 | completion directive constants governed by the review-verified llr_20_shell.37 |
| aclida_completion_tests.adb | Test_Directive_Combination | none: TAG-GAP, no requirement cited by the legacy test | none: combinable completion directives governed by the review-verified llr_20_shell.37 | combinable completion directives governed by the review-verified llr_20_shell.37 |
| aclida_completion_tests.adb | Test_Completion_Item_Creation | none: TAG-GAP, no requirement cited by the legacy test | none: candidate value/description shape governed by the review-verified llr_20_shell.38 | candidate value/description shape governed by the review-verified llr_20_shell.38 |
| aclida_completion_tests.adb | Test_Empty_Result | none: TAG-GAP, no requirement cited by the legacy test | none: completion-result container shape governed by the review-verified llr_20_shell.38 | completion-result container shape governed by the review-verified llr_20_shell.38 |
| aclida_completion_tests.adb | Test_Single_Result | none: TAG-GAP, no requirement cited by the legacy test | none: completion-result container shape governed by the review-verified llr_20_shell.38 | completion-result container shape governed by the review-verified llr_20_shell.38 |
| aclida_completion_tests.adb | Test_Append_And_Item_Count | none: TAG-GAP, no requirement cited by the legacy test | none: completion-result container shape governed by the review-verified llr_20_shell.38 | completion-result container shape governed by the review-verified llr_20_shell.38 |
| aclida_completion_tests.adb | Test_Completion_Provider_Access_Type | none: TAG-GAP, no requirement cited by the legacy test | none: completion provider callback type governed by the review-verified llr_20_shell.35 | completion provider callback type governed by the review-verified llr_20_shell.35 |
| aclida_completion_tests.adb | Test_Completion_Provider_Assignment | none: TAG-GAP, no requirement cited by the legacy test | none: completion provider callback type governed by the review-verified llr_20_shell.35 | completion provider callback type governed by the review-verified llr_20_shell.35 |
| aclida_completion_tests.adb | Test_Shell_Kind_Enum_Values | none: TAG-GAP, no requirement cited by the legacy test | none: shell backend enum governed by the review-verified llr_20_shell.32 | shell backend enum governed by the review-verified llr_20_shell.32 |
| aclida_completion_tests.adb | Test_Parse_Shell_Name_Values | none: TAG-GAP, no requirement cited by the legacy test | none: Parse_Shell_Name governed by the review-verified llr_20_shell.32 | Parse_Shell_Name governed by the review-verified llr_20_shell.32 |
| aclida_completion_tests.adb | Test_Create_Argument_With_Value_Hint | none: TAG-GAP, no requirement cited by the legacy test | none: argument Value_Hint metadata governed by the review-verified llr_20_shell.36 | argument Value_Hint metadata governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Create_Argument_With_Completion_Provider | none: TAG-GAP, no requirement cited by the legacy test | none: argument completion-provider metadata governed by the review-verified llr_20_shell.35 | argument completion-provider metadata governed by the review-verified llr_20_shell.35 |
| aclida_completion_tests.adb | Test_Create_Option_With_Value_Hint | none: TAG-GAP, no requirement cited by the legacy test | none: option Value_Hint metadata governed by the review-verified llr_20_shell.36 | option Value_Hint metadata governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Set_And_Get_Value_Hint | none: TAG-GAP, no requirement cited by the legacy test | none: Value_Hint getter/setter governed by the review-verified llr_20_shell.36 | Value_Hint getter/setter governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Set_And_Get_Completion_Provider | none: TAG-GAP, no requirement cited by the legacy test | none: completion-provider getter/setter governed by the review-verified llr_20_shell.35 | completion-provider getter/setter governed by the review-verified llr_20_shell.35 |
| aclida_completion_tests.adb | Test_Default_Completion_Metadata | none: TAG-GAP, no requirement cited by the legacy test | none: default Value_Hint / provider metadata governed by the review-verified llr_20_shell.35 / llr_20_shell.36 | default Value_Hint / provider metadata governed by the review-verified llr_20_shell.35 / llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Context_Subcommand_With_Empty_Prefix | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Context_Option_Value_After_Long_Option | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Context_After_Double_Dash | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Context_Option_Prefix | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Context_Flag_Then_Next_Word | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Context_Consumed_Option_Value | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Provider_Invoked_For_Option_Value | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.29 | verifies llr_20_shell.29 — The framework shall complete the values of options with declared |
| aclida_completion_tests.adb | Test_Value_Hint_For_Option_Value | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.29 | verifies llr_20_shell.29 — The framework shall complete the values of options with declared |
| aclida_completion_tests.adb | Test_File_Hint_Directive | none: TAG-GAP, no requirement cited by the legacy test | none: File_Path value hint to file-completion directive mapping governed by the review-verified llr_20_shell.36 | File_Path value hint to file-completion directive mapping governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Dir_Hint_Directive | none: TAG-GAP, no requirement cited by the legacy test | none: Dir_Path value hint to dir-completion directive mapping governed by the review-verified llr_20_shell.36 | Dir_Path value hint to dir-completion directive mapping governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_File_And_Dir_Hints_Differ | none: TAG-GAP, no requirement cited by the legacy test | none: File_Path / Dir_Path directive distinction governed by the review-verified llr_20_shell.36 | File_Path / Dir_Path directive distinction governed by the review-verified llr_20_shell.36 |
| aclida_completion_tests.adb | Test_Positional_Returns_Empty | none: TAG-GAP, no requirement cited by the legacy test | none: positional candidate generation is deferred; no test-verified requirement specifies positional completions | positional candidate generation is deferred; no test-verified requirement specifies positional completions |
| aclida_completion_tests.adb | Test_Hidden_And_Deprecated_Options_Filtered | none: TAG-GAP, no requirement cited by the legacy test | none: hidden/deprecated option exclusion from completion candidates; llr_8_parse.14 covers the help exclusion only | hidden/deprecated option exclusion from completion candidates; llr_8_parse.14 covers the help exclusion only |
| aclida_completion_tests.adb | Test_Global_Option_On_Subcommand | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.25 | verifies llr_20_shell.25 — The framework shall correctly resolve the completion context for a |
| aclida_completion_tests.adb | Test_Version_In_Root_Completions | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Version_Not_On_Subcommand | none: TAG-GAP, no requirement cited by the legacy test | none: subcommand completions exclude the built-in --version; no test-verified requirement states this exclusion | subcommand completions exclude the built-in --version; no test-verified requirement states this exclusion |
| aclida_completion_tests.adb | Test_Complete_Not_Hijacked_By_Help | none: TAG-GAP, no requirement cited by the legacy test | none: __complete bypasses the --help early exit; governed by the review-verified llr_20_shell.24 | __complete bypasses the --help early exit; governed by the review-verified llr_20_shell.24 |
| aclida_completion_tests.adb | Test_Complete_Not_Hijacked_By_Version | none: TAG-GAP, no requirement cited by the legacy test | none: __complete bypasses the --version early exit; governed by the review-verified llr_20_shell.24 | __complete bypasses the --version early exit; governed by the review-verified llr_20_shell.24 |
| aclida_completion_tests.adb | Test_Normal_Help_Still_Works | none: TAG-GAP, no requirement cited by the legacy test | llr_1_cmd.11 | verifies llr_1_cmd.11 — The framework shall provide a root command type that serves as the main |
| aclida_completion_tests.adb | Test_Normal_Version_Still_Works | none: TAG-GAP, no requirement cited by the legacy test | llr_1_cmd.11 | verifies llr_1_cmd.11 — The framework shall provide a root command type that serves as the main |
| aclida_completion_tests.adb | Test_Cursor_At_Last_Word | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Cursor_Mid_Line | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Cursor_At_First_Word | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.28 | verifies llr_20_shell.28 — The framework shall make the runtime completion callback read the words |
| aclida_completion_tests.adb | Test_Format_Output_Trims_Default_Directive | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.33 | verifies llr_20_shell.33 — The framework shall provide deterministic, pinnable golden-output tests |
| aclida_completion_tests.adb | Test_Format_Output_With_Items | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.33 | verifies llr_20_shell.33 — The framework shall provide deterministic, pinnable golden-output tests |
| aclida_completion_tests.adb | Test_Bash_Script_Contains_Shell_Env | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Zsh_Script_Contains_Shell_Env | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Fish_Script_Contains_Shell_Env | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Powershell_Script_Contains_Shell_Env | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Format_Output_With_Items | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.33 | verifies llr_20_shell.33 — The framework shall provide deterministic, pinnable golden-output tests |
| aclida_completion_tests.adb | Test_Zsh_Format_Output_With_Items | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.33 | verifies llr_20_shell.33 — The framework shall provide deterministic, pinnable golden-output tests |
| aclida_completion_tests.adb | Test_Fish_Format_Output_With_Items | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.33 | verifies llr_20_shell.33 — The framework shall provide deterministic, pinnable golden-output tests |
| aclida_completion_tests.adb | Test_Powershell_Format_Output_With_Items | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.33 | verifies llr_20_shell.33 — The framework shall provide deterministic, pinnable golden-output tests |
| aclida_completion_tests.adb | Test_Generate_Completions_Excludes_Hidden_Commands | none: TAG-GAP, no requirement cited by the legacy test | none: hidden subcommand exclusion from Generate_Completions; llr_20_shell.28 covers used-option exclusion only | hidden subcommand exclusion from Generate_Completions; llr_20_shell.28 covers used-option exclusion only |
| aclida_completion_tests.adb | Test_Generate_Script_Does_Not_Expose_Complete_Command | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Generated_Script_Passes_Syntax_Check | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Script_Declares_Completion_Function | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Script_Registers_Complete_Builtin | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Completion_Function_Populates_COMPREPLY | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Zsh_Generated_Script_Passes_Syntax_Check | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Script_Passes_Shellcheck | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Positional_Args_Demo_Version_And_Validation | none: TAG-GAP, no requirement cited by the legacy test | none: required-positional failure and typed positional binding governed by the review-verified llr_8_parse.2 | required-positional failure and typed positional binding governed by the review-verified llr_8_parse.2 |
| aclida_completion_tests.adb | Test_Zsh_Script_Registers_Compdef | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Script_Is_Self_Contained | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Bash_Script_Drops_Program_Name | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Zsh_Script_Drops_Program_Name | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Fish_Script_Drops_Program_Name | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_completion_tests.adb | Test_Powershell_Script_Drops_Program_Name | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_integration_tests.adb | Test_Parse_Resolve_Execute | llr_12_help.3 | llr_1_cmd.19 | verifies llr_1_cmd.19 — The framework shall represent the outcome of executing a command as a |
| aclida_integration_tests.adb | Test_Full_Pipeline_With_Options | llr_12_help.3 | llr_1_cmd.19 | verifies llr_1_cmd.19 — The framework shall represent the outcome of executing a command as a |
| aclida_integration_tests.adb | Test_Full_Pipeline_With_Args | llr_12_help.3 | llr_1_cmd.19 | verifies llr_1_cmd.19 — The framework shall represent the outcome of executing a command as a |
| aclida_integration_tests.adb | Test_Pipeline_Error_Propagation | llr_12_help.3 | none: resolution status only; the unknown-command diagnostic of llr_8_parse.27 is not exercised here | resolution status only; the unknown-command diagnostic of llr_8_parse.27 is not exercised here |
| aclida_integration_tests.adb | Test_Single_Level_Subcommand | llr_12_help.3 | llr_8_parse.7 | verifies llr_8_parse.7 — The framework shall prioritize sub-commands over positional arguments by |
| aclida_integration_tests.adb | Test_Two_Level_Subcommand | llr_12_help.3 | llr_8_parse.7 | verifies llr_8_parse.7 — The framework shall prioritize sub-commands over positional arguments by |
| aclida_integration_tests.adb | Test_Subcommand_With_Options | llr_12_help.3 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_integration_tests.adb | Test_Subcommand_Alias_Resolution | llr_12_help.3 | none: subcommand alias resolution; no test-verified requirement names command aliases | subcommand alias resolution; no test-verified requirement names command aliases |
| aclida_integration_tests.adb | Test_Unknown_Subcommand | llr_12_help.3 | llr_8_parse.27 | verifies llr_8_parse.27 — When the resolved command declares at least one sub-command and the first |
| aclida_integration_tests.adb | Test_Short_Option_With_Value | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Long_Option_With_Value | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Boolean_Flag | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Combined_Short_Options | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Option_With_Equals_Sign | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Multiple_Same_Option | llr_12_help.3 | llr_8_parse.35 | verifies llr_8_parse.35 — The framework shall count occurrences per bound declaration, treat an |
| aclida_integration_tests.adb | Test_Direct_Mode_No_Subcommand | llr_12_help.3 | none: direct command mode; no test-verified requirement describes command modes | direct command mode; no test-verified requirement describes command modes |
| aclida_integration_tests.adb | Test_Hybrid_Mode_Subcommand_Priority | llr_12_help.3 | none: hybrid command mode; no test-verified requirement describes command modes | hybrid command mode; no test-verified requirement describes command modes |
| aclida_integration_tests.adb | Test_Hybrid_Mode_Arg_Fallback | llr_12_help.3 | none: hybrid command mode; no test-verified requirement describes command modes | hybrid command mode; no test-verified requirement describes command modes |
| aclida_integration_tests.adb | Test_Normal_Mode_Strict_Resolution | llr_12_help.3 | none: command modes and unknown-subcommand lookup; no test-verified requirement describes them | command modes and unknown-subcommand lookup; no test-verified requirement describes them |
| aclida_integration_tests.adb | Test_Unknown_Command_With_Suggestion | llr_12_help.3 | llr_8_parse.27 | verifies llr_8_parse.27 — When the resolved command declares at least one sub-command and the first |
| aclida_integration_tests.adb | Test_Unknown_Option_With_Suggestion | llr_12_help.3 | llr_8_parse.40 | verifies llr_8_parse.40 — When no visible declaration exists for an occurrence on its level or on |
| aclida_integration_tests.adb | Test_Missing_Required_Error | llr_12_help.3 | llr_8_parse.38 | verifies llr_8_parse.38 — The framework shall report an unsatisfied required option as a validation |
| aclida_integration_tests.adb | Test_Validation_Error_Integration | llr_12_help.3 | llr_9_val.7 | verifies llr_9_val.7 — The framework shall support built-in value validation including choice |
| aclida_integration_tests.adb | Test_Error_Color_Output | llr_12_help.3 | none: ANSI-colored formatting of the legacy Aclida.CLI.Errors value; no test-verified requirement | ANSI-colored formatting of the legacy Aclida.CLI.Errors value; no test-verified requirement |
| aclida_integration_tests.adb | Test_Error_Context_Information | llr_12_help.3 | none: command-path/argument context of the legacy Aclida.CLI.Errors value; no test-verified requirement | command-path/argument context of the legacy Aclida.CLI.Errors value; no test-verified requirement |
| aclida_integration_tests.adb | Test_Validator_Chain_Integration | llr_12_help.3 | llr_9_val.7 | verifies llr_9_val.7 — The framework shall support built-in value validation including choice |
| aclida_integration_tests.adb | Test_Multiple_Validation_Errors | llr_12_help.3 | llr_9_val.7 | verifies llr_9_val.7 — The framework shall support built-in value validation including choice |
| aclida_integration_tests.adb | Test_Pattern_Validation | llr_12_help.3 | llr_9_val.7 | verifies llr_9_val.7 — The framework shall support built-in value validation including choice |
| aclida_integration_tests.adb | Test_Length_Validation | llr_12_help.3 | llr_9_val.7 | verifies llr_9_val.7 — The framework shall support built-in value validation including choice |
| aclida_integration_tests.adb | Test_Pre_Hook_Execution | llr_12_help.3 | llr_1_cmd.4 | verifies llr_1_cmd.4 — The framework shall support pre-run and post-run hooks for every command |
| aclida_integration_tests.adb | Test_Post_Hook_Execution | llr_12_help.3 | llr_1_cmd.4 | verifies llr_1_cmd.4 — The framework shall support pre-run and post-run hooks for every command |
| aclida_integration_tests.adb | Test_Hook_Execution_Order | llr_12_help.3 | llr_1_cmd.4 | verifies llr_1_cmd.4 — The framework shall support pre-run and post-run hooks for every command |
| aclida_integration_tests.adb | Test_Middleware_Execution | llr_12_help.3 | llr_1_cmd.17 | verifies llr_1_cmd.17 — The framework shall execute a command's middleware chain as per-invocation |
| aclida_integration_tests.adb | Test_Global_Hook_Registration | llr_12_help.3 | llr_1_cmd.4 | verifies llr_1_cmd.4 — The framework shall support pre-run and post-run hooks for every command |
| aclida_integration_tests.adb | Test_Empty_Input | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Only_Options | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Double_Dash_Delimiter | llr_12_help.3 | llr_8_parse.8 | verifies llr_8_parse.8 — The framework shall treat the standard ``--`` delimiter as terminating |
| aclida_integration_tests.adb | Test_Very_Long_Argument | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Special_Characters_In_Value | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Stdio_Marker | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Quoted_Values | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Lexer_All_Token_Types | llr_12_help.3 | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Parser_Error_Recovery | none: TAG-GAP (---invalid classification not specified by any requirement; pins current lexer behavior) | llr_8_parse.1 | verifies llr_8_parse.1 — The framework shall tokenize command-line words into short-option tokens |
| aclida_integration_tests.adb | Test_Context_All_Accessors | llr_12_help.3 | none: execution-context accessors; no test-verified requirement covers the accessor surface | execution-context accessors; no test-verified requirement covers the accessor surface |
| aclida_integration_tests.adb | Test_Registry_Edge_Cases | llr_12_help.3 | none: empty-registry invariants; no test-verified requirement | empty-registry invariants; no test-verified requirement |
| aclida_integration_tests.adb | Test_Execution_All_Statuses | llr_12_help.3 | llr_1_cmd.19 | verifies llr_1_cmd.19 — The framework shall represent the outcome of executing a command as a |
| aclida_command_options_tests.adb | Test_Make_Flag | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Make_Negatable_Flag | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Make_Version_Flag | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Make_Help_Flag | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Make_Option | llr_8_parse.14 llr_8_parse.15 | none: Extended_Option factory and accessors (names, kind, default); the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) | Extended_Option factory and accessors (names, kind, default); the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| aclida_command_options_tests.adb | Test_Make_Long_Option | llr_8_parse.14 llr_8_parse.15 | none: long-only option declaration/accessors; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) | long-only option declaration/accessors; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| aclida_command_options_tests.adb | Test_Make_Multi_Option | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.13 | verifies llr_8_parse.13 — The framework shall support options that accept multiple values through |
| aclida_command_options_tests.adb | Test_Make_Short_Only_Flag | llr_8_parse.14 llr_8_parse.15 | none: short-only flag declaration; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) | short-only flag declaration; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| aclida_command_options_tests.adb | Test_Make_Short_Only_Option | llr_8_parse.14 llr_8_parse.15 | none: short-only option declaration; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) | short-only option declaration; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| aclida_command_options_tests.adb | Test_Make_Short_Only_Multi_Option | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.13 | verifies llr_8_parse.13 — The framework shall support options that accept multiple values through |
| aclida_command_options_tests.adb | Test_Short_Only_No_Long_Match | llr_8_parse.14 llr_8_parse.15 | none: short-only name matching on the extended-option type; no test-verified requirement | short-only name matching on the extended-option type; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Short_Only_Equality | llr_8_parse.14 llr_8_parse.15 | none: Extended_Options_Equal payload equality; no test-verified requirement | Extended_Options_Equal payload equality; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Find_Short_Only_By_Name | llr_8_parse.14 llr_8_parse.15 | none: Find_By_Name / Find_By_Short option-vector lookup; no test-verified requirement | Find_By_Name / Find_By_Short option-vector lookup; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Add_Long_Alias | llr_8_parse.14 llr_8_parse.15 | none: option alias API; no test-verified requirement names aliases | option alias API; no test-verified requirement names aliases |
| aclida_command_options_tests.adb | Test_Add_Short_Alias | llr_8_parse.14 llr_8_parse.15 | none: option alias API; no test-verified requirement names aliases | option alias API; no test-verified requirement names aliases |
| aclida_command_options_tests.adb | Test_Matches_Long_Alias | llr_8_parse.14 llr_8_parse.15 | none: alias matching on the extended-option type; no test-verified requirement names aliases | alias matching on the extended-option type; no test-verified requirement names aliases |
| aclida_command_options_tests.adb | Test_Matches_Short_Alias | llr_8_parse.14 llr_8_parse.15 | none: alias matching on the extended-option type; no test-verified requirement names aliases | alias matching on the extended-option type; no test-verified requirement names aliases |
| aclida_command_options_tests.adb | Test_Matches_Short | llr_8_parse.14 llr_8_parse.15 | none: short-name matching on the extended-option type; no test-verified requirement | short-name matching on the extended-option type; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Matches_Long_Case_Insensitive | llr_8_parse.14 llr_8_parse.15 | none: case-insensitive long-name matching on the extended-option type; no test-verified requirement | case-insensitive long-name matching on the extended-option type; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Matches_Negated | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Matches_Any | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Standard_Flag_Value | llr_8_parse.14 llr_8_parse.15 | none: flag value state accessors (Set_Present / Get_Flag_Value); no test-verified requirement | flag value state accessors (Set_Present / Get_Flag_Value); no test-verified requirement |
| aclida_command_options_tests.adb | Test_Negatable_Flag_Default | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Negatable_Flag_Set | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Negatable_Flag_Negated | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.12 | verifies llr_8_parse.12 — The framework shall support negatable boolean flags with automatic |
| aclida_command_options_tests.adb | Test_Single_Option_Value | llr_8_parse.14 llr_8_parse.15 | none: option value storage accessors; no test-verified requirement | option value storage accessors; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Option_Default_Value | llr_8_parse.14 llr_8_parse.15 | none: declared default accessor on the extended-option type; no test-verified requirement covers this API | declared default accessor on the extended-option type; no test-verified requirement covers this API |
| aclida_command_options_tests.adb | Test_Multiple_Option_Values | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.13 | verifies llr_8_parse.13 — The framework shall support options that accept multiple values through |
| aclida_command_options_tests.adb | Test_Clear_State | llr_8_parse.14 llr_8_parse.15 | none: option state clearing; no test-verified requirement | option state clearing; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Option_Visibility | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.14 | verifies llr_8_parse.14 — The framework shall record an option's visibility (visible, hidden, |
| aclida_command_options_tests.adb | Test_Option_Scope | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Deprecated_Option | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.14 | verifies llr_8_parse.14 — The framework shall record an option's visibility (visible, hidden, |
| aclida_command_options_tests.adb | Test_Find_By_Short | llr_8_parse.14 llr_8_parse.15 | none: option collection lookup; no test-verified requirement | option collection lookup; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Find_By_Long | llr_8_parse.14 llr_8_parse.15 | none: option collection lookup; no test-verified requirement | option collection lookup; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Find_By_Name | llr_8_parse.14 llr_8_parse.15 | none: option collection lookup by name or alias; no test-verified requirement | option collection lookup by name or alias; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Get_Global_Options | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Get_Visible_Options | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.14 | verifies llr_8_parse.14 — The framework shall record an option's visibility (visible, hidden, |
| aclida_command_options_tests.adb | Test_Get_Local_Option | llr_8_parse.14 llr_8_parse.15 | none: hierarchical local option lookup; no test-verified requirement | hierarchical local option lookup; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Get_Option_Chain | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.13 | verifies llr_8_parse.13 — The framework shall support options that accept multiple values through |
| aclida_command_options_tests.adb | Test_To_Basic_Option | llr_8_parse.14 llr_8_parse.15 | none: conversion of extended options to parser Option_Def; no test-verified requirement | conversion of extended options to parser Option_Def; no test-verified requirement |
| aclida_command_options_tests.adb | Test_To_Basic_Options | llr_8_parse.14 llr_8_parse.15 | none: conversion of extended option vectors to parser Option_Def; no test-verified requirement | conversion of extended option vectors to parser Option_Def; no test-verified requirement |
| aclida_command_options_tests.adb | Test_Make_Global_Flag | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Make_Local_Flag | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Get_Global_Options_Mixed | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_options_tests.adb | Test_Make_Global_Option | llr_8_parse.14 llr_8_parse.15 | llr_8_parse.15 | verifies llr_8_parse.15 — The framework shall support global flags defined at the root command |
| aclida_command_serialization_tests.adb | Test_Envelope_Markers_And_Order | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.4 | verifies llr_21_command_ir_json_dump.4 — The framework shall emit the document as a single JSON object with |
| aclida_command_serialization_tests.adb | Test_Info_Identity_Block | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.4 llr_21_command_ir_json_dump.25 | verifies llr_21_command_ir_json_dump.4 — The framework shall emit the document as a single JSON object with; llr_21_command_ir_json_dump.25 — The framework shall emit the documentation facts of llr_14_doc_facts.1 to llr_14_doc_facts.4, |
| aclida_command_serialization_tests.adb | Test_Command_Field_Mapping | llr_21_command_ir_json_dump.5 | llr_21_command_ir_json_dump.5 | verifies llr_21_command_ir_json_dump.5 — The framework shall represent every command in the reachable registry |
| aclida_command_serialization_tests.adb | Test_Parsing_Modes_Four_Values | llr_21_command_ir_json_dump.5 | llr_21_command_ir_json_dump.5 | verifies llr_21_command_ir_json_dump.5 — The framework shall represent every command in the reachable registry |
| aclida_command_serialization_tests.adb | Test_Subcommands_Registration_Order | llr_21_command_ir_json_dump.5 | llr_21_command_ir_json_dump.5 | verifies llr_21_command_ir_json_dump.5 — The framework shall represent every command in the reachable registry |
| aclida_command_serialization_tests.adb | Test_Exit_Codes_Declaration_Order | llr_21_command_ir_json_dump.6 | llr_21_command_ir_json_dump.6 | verifies llr_21_command_ir_json_dump.6 — When a command node declares exit codes, the framework shall carry an |
| aclida_command_serialization_tests.adb | Test_Category_Emit_All_Or_None | llr_21_command_ir_json_dump.7 | llr_21_command_ir_json_dump.7 | verifies llr_21_command_ir_json_dump.7 — The framework shall emit Aclida category metadata on the object it |
| aclida_command_serialization_tests.adb | Test_Option_Category_Emit | llr_21_command_ir_json_dump.7 | llr_21_command_ir_json_dump.7 | verifies llr_21_command_ir_json_dump.7 — The framework shall emit Aclida category metadata on the object it |
| aclida_command_serialization_tests.adb | Test_Explicit_And_Derived_Env_Names | llr_21_command_ir_json_dump.8 | llr_21_command_ir_json_dump.8 | verifies llr_21_command_ir_json_dump.8 — When an environment-variable binding is present in the IR, the framework |
| aclida_command_serialization_tests.adb | Test_No_Binding_Omits_Env_Keys | llr_21_command_ir_json_dump.8 | llr_21_command_ir_json_dump.8 | verifies llr_21_command_ir_json_dump.8 — When an environment-variable binding is present in the IR, the framework |
| aclida_command_serialization_tests.adb | Test_Topic_Facet_Namespace | llr_21_command_ir_json_dump.10 llr_21_command_ir_json_dump.9 | llr_21_command_ir_json_dump.5 llr_21_command_ir_json_dump.9 | verifies llr_21_command_ir_json_dump.5 — The framework shall represent every command in the reachable registry; llr_21_command_ir_json_dump.9 — The framework shall apply the field-name discipline of ADR-0033 §1: |
| aclida_command_serialization_tests.adb | Test_Unknown_Params_Facet | llr_21_command_ir_json_dump.10 llr_21_command_ir_json_dump.9 | llr_21_command_ir_json_dump.23 llr_21_command_ir_json_dump.9 | verifies llr_21_command_ir_json_dump.23 — The framework shall carry the application-wide parser settings, the root; llr_21_command_ir_json_dump.9 — The framework shall apply the field-name discipline of ADR-0033 §1: |
| aclida_command_serialization_tests.adb | Test_Unmatched_Registry_Option_Still_Emits | llr_21_command_ir_json_dump.10 llr_21_command_ir_json_dump.9 | llr_21_command_ir_json_dump.5 llr_21_command_ir_json_dump.10 | verifies llr_21_command_ir_json_dump.5 — The framework shall represent every command in the reachable registry; llr_21_command_ir_json_dump.10 — The framework shall maintain an explicit coverage audit of the CURRENT |
| aclida_command_serialization_tests.adb | Test_Self_Exclusion_By_Id | llr_21_command_ir_json_dump.11 | llr_21_command_ir_json_dump.11 | verifies llr_21_command_ir_json_dump.11 — The framework shall expose a hidden built-in subcommand |
| aclida_command_serialization_tests.adb | Test_Feed_Count_Contracts | llr_21_command_ir_json_dump.11 | llr_21_command_ir_json_dump.11 | verifies llr_21_command_ir_json_dump.11 — The framework shall expose a hidden built-in subcommand |
| aclida_command_serialization_tests.adb | Test_Identity_And_Structural_Escapes | llr_21_command_ir_json_dump.12 | llr_21_command_ir_json_dump.12 | verifies llr_21_command_ir_json_dump.12 — The framework shall emit the document as byte-UTF-8 regardless of the |
| aclida_command_serialization_tests.adb | Test_Control_Char_Escapes | llr_21_command_ir_json_dump.12 | llr_21_command_ir_json_dump.12 | verifies llr_21_command_ir_json_dump.12 — The framework shall emit the document as byte-UTF-8 regardless of the |
| aclida_command_serialization_tests.adb | Test_Non_Ascii_Normalization | llr_21_command_ir_json_dump.12 | llr_21_command_ir_json_dump.12 | verifies llr_21_command_ir_json_dump.12 — The framework shall emit the document as byte-UTF-8 regardless of the |
| aclida_command_serialization_tests.adb | Test_Structural_Balance_Multiple_Docs | llr_21_command_ir_json_dump.13 | llr_21_command_ir_json_dump.13 | verifies llr_21_command_ir_json_dump.13 — The framework shall produce output that is structurally valid and |
| aclida_command_serialization_tests.adb | Test_Golden_Two_Command_Fixture | llr_21_command_ir_json_dump.13 | llr_21_command_ir_json_dump.13 | verifies llr_21_command_ir_json_dump.13 — The framework shall produce output that is structurally valid and |
| aclida_command_serialization_tests.adb | Test_Mutation_Changes_Only_Subtree | llr_21_command_ir_json_dump.13 | llr_21_command_ir_json_dump.13 | verifies llr_21_command_ir_json_dump.13 — The framework shall produce output that is structurally valid and |
| aclida_command_serialization_tests.adb | Test_Registry_Only_Equals_Feed_Form | llr_21_command_ir_json_dump.13 | llr_21_command_ir_json_dump.13 | verifies llr_21_command_ir_json_dump.13 — The framework shall produce output that is structurally valid and |
| aclida_command_serialization_tests.adb | Test_Run_Dump_Registry_Exits_Success | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.11 | verifies llr_21_command_ir_json_dump.11 — The framework shall expose a hidden built-in subcommand |
| aclida_command_serialization_tests.adb | Test_Dump_Builtin_Hidden_Out_Of_Help | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.11 | verifies llr_21_command_ir_json_dump.11 — The framework shall expose a hidden built-in subcommand |
| aclida_command_serialization_tests.adb | Test_Dump_Not_In_Completions | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.11 | verifies llr_21_command_ir_json_dump.11 — The framework shall expose a hidden built-in subcommand |
| aclida_command_serialization_tests.adb | Test_Minimal_Dump_Omits_Empty_Facets | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.4 | verifies llr_21_command_ir_json_dump.4 — The framework shall emit the document as a single JSON object with |
| aclida_command_serialization_tests.adb | Test_Optional_Value_Holder | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.21 | verifies llr_21_command_ir_json_dump.21 — The framework shall carry the option value surface of ADR-0031, so that |
| aclida_command_serialization_tests.adb | Test_Delimiter_And_Word_Capture_Holder | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.21 | verifies llr_21_command_ir_json_dump.21 — The framework shall carry the option value surface of ADR-0031, so that |
| aclida_command_serialization_tests.adb | Test_Holder_Member_Order | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.21 | verifies llr_21_command_ir_json_dump.21 — The framework shall carry the option value surface of ADR-0031, so that |
| aclida_command_serialization_tests.adb | Test_Option_Default_Hint_Member | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.21 | verifies llr_21_command_ir_json_dump.21 — The framework shall carry the option value surface of ADR-0031, so that |
| aclida_command_serialization_tests.adb | Test_Environment_Entity_Default_Hint | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.16 | verifies llr_21_command_ir_json_dump.16 — When a command declares standalone environment entities |
| aclida_command_serialization_tests.adb | Test_Positional_Carries_No_Surface_Members | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.21 | verifies llr_21_command_ir_json_dump.21 — The framework shall carry the option value surface of ADR-0031, so that |
| aclida_command_serialization_tests.adb | Test_Holder_Real_Minimum | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.21 | verifies llr_21_command_ir_json_dump.21 — The framework shall carry the option value surface of ADR-0031, so that |
| aclida_command_serialization_tests.adb | Test_Positional_Declared_Maximum | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.22 | verifies llr_21_command_ir_json_dump.22 — The framework shall carry the value facts of every value-taking entity |
| aclida_command_serialization_tests.adb | Test_Positional_Never_An_Option | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.5 | verifies llr_21_command_ir_json_dump.5 — The framework shall represent every command in the reachable registry |
| aclida_command_serialization_tests.adb | Test_Builtin_Version_Flag | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.18 | verifies llr_21_command_ir_json_dump.18 — When a flag object is emitted, the framework shall describe the flag as |
| aclida_command_serialization_tests.adb | Test_Allowed_With_Details | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.22 | verifies llr_21_command_ir_json_dump.22 — The framework shall carry the value facts of every value-taking entity |
| aclida_command_serialization_tests.adb | Test_Positional_Env_In_Rollup | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.8 | verifies llr_21_command_ir_json_dump.8 — When an environment-variable binding is present in the IR, the framework |
| aclida_command_serialization_tests.adb | Test_Negative_Exit_Code | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.6 | verifies llr_21_command_ir_json_dump.6 — When a command node declares exit codes, the framework shall carry an |
| aclida_command_serialization_tests.adb | Test_Hidden_Flag_Default | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.18 | verifies llr_21_command_ir_json_dump.18 — When a flag object is emitted, the framework shall describe the flag as |
| aclida_command_serialization_tests.adb | Test_Environments_On_Root_Only | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.16 | verifies llr_21_command_ir_json_dump.16 — When a command declares standalone environment entities |
| aclida_command_serialization_tests.adb | Test_Command_Own_Category | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.7 | verifies llr_21_command_ir_json_dump.7 — The framework shall emit Aclida category metadata on the object it |
| aclida_shortcuts_tests.adb | Test_Empty_Tokens_Length_Zero | llr_20_shell.22 llr_20_shell.23 | none: shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) | shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| aclida_shortcuts_tests.adb | Test_Token_Vector_Append_Grows | llr_20_shell.22 llr_20_shell.23 | none: shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) | shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| aclida_shortcuts_tests.adb | Test_Token_Vector_Element_Order | llr_20_shell.22 llr_20_shell.23 | none: shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) | shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| aclida_shortcuts_tests.adb | Test_Empty_Entries_Length_Zero | llr_20_shell.22 llr_20_shell.23 | none: shortcut Entries container round-trip; the provider API it supports is review-verified (llr_20_shell.18) | shortcut Entries container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| aclida_shortcuts_tests.adb | Test_Entries_Append_Round_Trip | llr_20_shell.22 llr_20_shell.23 | none: shortcut Entries container round-trip; the provider API it supports is review-verified (llr_20_shell.18) | shortcut Entries container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| aclida_shortcuts_tests.adb | Test_Make_Found_Round_Trip | llr_20_shell.22 llr_20_shell.23 | none: shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 | shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 |
| aclida_shortcuts_tests.adb | Test_Make_Absent_Status | llr_20_shell.22 llr_20_shell.23 | none: shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 | shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 |
| aclida_shortcuts_tests.adb | Test_Make_Failed_Error_Round_Trip | llr_20_shell.22 llr_20_shell.23 | none: shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 | shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 |
| aclida_shortcuts_tests.adb | Test_Result_Success | llr_20_shell.22 llr_20_shell.23 | none: shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 / llr_20_shell.21 | shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 / llr_20_shell.21 |
| aclida_shortcuts_tests.adb | Test_Result_Failure_Round_Trip | llr_20_shell.22 llr_20_shell.23 | none: shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 / llr_20_shell.21 | shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 / llr_20_shell.21 |
| aclida_shortcuts_tests.adb | Test_Static_Make_Name | llr_20_shell.22 llr_20_shell.23 | none: Static_Shortcut_Provider behaviour governed by the review-verified llr_20_shell.20 | Static_Shortcut_Provider behaviour governed by the review-verified llr_20_shell.20 |
| aclida_shortcuts_tests.adb | Test_Static_Lookup_Empty_Absent | llr_20_shell.22 llr_20_shell.23 | none: Static_Shortcut_Provider behaviour governed by the review-verified llr_20_shell.20 | Static_Shortcut_Provider behaviour governed by the review-verified llr_20_shell.20 |
| aclida_shortcuts_tests.adb | Test_File_Create_Calls_Load | llr_20_shell.22 llr_20_shell.23 | none: File_Shortcut_Provider callback wiring governed by the review-verified llr_20_shell.21 | File_Shortcut_Provider callback wiring governed by the review-verified llr_20_shell.21 |
| aclida_shortcuts_tests.adb | Test_File_Name_Format | llr_20_shell.22 llr_20_shell.23 | none: File_Shortcut_Provider diagnostics name governed by the review-verified llr_20_shell.21 | File_Shortcut_Provider diagnostics name governed by the review-verified llr_20_shell.21 |
| aclida_shortcuts_tests.adb | Test_Stub_Provider_Name_And_Lookup | llr_20_shell.22 llr_20_shell.23 | none: Shortcut_Provider dispatch interface governed by the review-verified llr_20_shell.18 | Shortcut_Provider dispatch interface governed by the review-verified llr_20_shell.18 |
| aclida_shortcuts_tests.adb | Test_Enable_Shortcuts_Idempotent | llr_20_shell.22 llr_20_shell.23 | none: Enable_Shortcuts activation governed by the review-verified llr_20_shell.17 | Enable_Shortcuts activation governed by the review-verified llr_20_shell.17 |
| aclida_shortcuts_tests.adb | Test_Register_Shortcut_Provider_Success | llr_20_shell.22 llr_20_shell.23 | none: multi-provider registration order governed by the review-verified llr_20_shell.19 | multi-provider registration order governed by the review-verified llr_20_shell.19 |
| aclida_shortcuts_tests.adb | Test_Add_Empty_Token_Failure | llr_20_shell.22 llr_20_shell.23 | none: Static.Add token validation governed by the review-verified llr_20_shell.20 | Static.Add token validation governed by the review-verified llr_20_shell.20 |
| aclida_shortcuts_tests.adb | Test_Add_Empty_Expansion_Failure | llr_20_shell.22 llr_20_shell.23 | none: Static.Add expansion validation governed by the review-verified llr_20_shell.20 | Static.Add expansion validation governed by the review-verified llr_20_shell.20 |
| aclida_shortcuts_tests.adb | Test_Remove_Unknown_Token_Failure | llr_20_shell.22 llr_20_shell.23 | none: Static.Remove unknown-token validation governed by the review-verified llr_20_shell.20 | Static.Remove unknown-token validation governed by the review-verified llr_20_shell.20 |
| aclida_shortcuts_tests.adb | Test_Bind_Shortcuts_Basic_Expansion | llr_20_shell.22 llr_20_shell.23 | llr_20_shell.23 | verifies llr_20_shell.23 — The framework shall apply the following rules when performing shortcut |
| aclida_shortcuts_tests.adb | Test_Bind_Shortcuts_First_Found_Wins | llr_20_shell.22 llr_20_shell.23 | llr_20_shell.23 | verifies llr_20_shell.23 — The framework shall apply the following rules when performing shortcut |
| aclida_shortcuts_tests.adb | Test_Bind_Shortcuts_Failed_Provider_Continues | llr_20_shell.22 llr_20_shell.23 | llr_20_shell.23 | verifies llr_20_shell.23 — The framework shall apply the following rules when performing shortcut |
| aclida_shortcuts_tests.adb | Test_Register_Collides_With_Subcommand_Name | llr_20_shell.22 llr_20_shell.23 | llr_20_shell.23 | verifies llr_20_shell.23 — The framework shall apply the following rules when performing shortcut |
| aclida_shortcuts_tests.adb | Test_Register_Collides_With_Alias | llr_20_shell.22 llr_20_shell.23 | none: rejects a shortcut token colliding with a subcommand alias; llr_20_shell.23's collision policy names subcommand names only | rejects a shortcut token colliding with a subcommand alias; llr_20_shell.23's collision policy names subcommand names only |
| aclida_shortcuts_tests.adb | Test_Register_Collides_With_Earlier_Provider | llr_20_shell.22 llr_20_shell.23 | none: rejects a duplicate shortcut token across providers; llr_20_shell.23's collision policy names subcommand names only | rejects a duplicate shortcut token across providers; llr_20_shell.23's collision policy names subcommand names only |
| aclida_shortcuts_tests.adb | Test_File_Add_Persists_Via_Save | llr_20_shell.22 llr_20_shell.23 | none: File.Add Save-callback persistence governed by the review-verified llr_20_shell.21 | File.Add Save-callback persistence governed by the review-verified llr_20_shell.21 |
| aclida_shortcuts_tests.adb | Test_File_Add_Rollback_On_Save_Failure | llr_20_shell.22 llr_20_shell.23 | none: File.Add rollback on Save failure governed by the review-verified llr_20_shell.21 | File.Add rollback on Save failure governed by the review-verified llr_20_shell.21 |
| aclida_shortcuts_tests.adb | Test_Register_Builtin_Adds_Subcommands | llr_20_shell.22 llr_20_shell.23 | llr_20_shell.22 | verifies llr_20_shell.22 — The framework shall provide a `Register_Builtin_Shortcut_Command` |
| aclida_shortcuts_tests.adb | Test_Static_Add_Replaces_Duplicate | llr_20_shell.22 llr_20_shell.23 | none: Static.Add duplicate replacement governed by the review-verified llr_20_shell.20 | Static.Add duplicate replacement governed by the review-verified llr_20_shell.20 |
| aclida_unicode_completion_tests.adb | Test_Bash_Script_Carries_Ellipsis | none: TAG-GAP, no requirement cited by the legacy test | none: Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output determinism, not encoding passthrough | Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output determinism, not encoding passthrough |
| aclida_unicode_completion_tests.adb | Test_Bash_Script_Carries_Emoji_ZWJ | none: TAG-GAP, no requirement cited by the legacy test | none: Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output determinism, not encoding passthrough | Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output determinism, not encoding passthrough |
| aclida_unicode_completion_tests.adb | Test_Bash_Script_Is_Non_Empty | none: TAG-GAP, no requirement cited by the legacy test | llr_20_shell.30 | verifies llr_20_shell.30 — The framework shall generate auto-completion scripts for the major |
| aclida_cli_hooks_tests.adb | Test_Hook_Vector_Is_Formal_Container | none: BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 | none: BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 | BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 |
| aclida_cli_hooks_tests.adb | Test_Hook_Context_Is_Formal_Container | none: BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 | none: BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 | BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 |

## Census for Group B files (before `562528f` → after)

Budgets are routine counts from the W3 census scripts rebuilt at `562528f`
(`tags_before`) and on this branch (`tags_after`).

| file | routines | `none:` before → after | banner/inherited before → after |
|---|---:|---:|---:|
| aclida_completion_tests.adb | 122 | 65 → 27 | 0 → 0 |
| aclida_integration_tests.adb | 46 | 1 → 10 | 45 → 0 |
| aclida_command_options_tests.adb | 48 | 0 → 23 | 45 → 0 |
| aclida_command_serialization_tests.adb | 42 | 0 → 0 | 42 → 0 |
| aclida_shortcuts_tests.adb | 30 | 0 → 25 | 30 → 0 |
| aclida_unicode_completion_tests.adb | 3 | 3 → 2 | 0 → 0 |
| aclida_cli_hooks_tests.adb | 77 | 2 → 2 | 0 → 0 |

Global census (all of `libs/cli/tests/src`), same scripts:

| Census item | before | after |
|---|---:|---:|
| registered test routines | 2053 | 2053 |
| routines with no `--@covers` tag | 0 | 0 |
| `none:` routines | 275 | 293 |
| routines carrying an inherited/banner tag | 753 | 591 |
| `--@covers` lines | 2069 | 2069 |
| tag ids unknown / on non-test LLRs | 0 / 0 | 0 / 0 |
| test-verified LLRs reached only by inherited tags | 52 | 40 |
| reached only by routine-level tags | 141 | 158 |
| reached by both | 73 | 69 |
| reached by no cli tag | 145 | 144 |

## LLRs gained / lost

- **Lost (reached before, unreached after): 0.** No test-verified LLR lost its
  last citation. In particular `llr_12_help.3` is *not* lost: the integration
  banner cited it spuriously, and it is independently reached routine-level by the
  `aclida_help_pipeline_tests.adb` section-customization tests.
- **Gained reach (unreached before, reached after): 1** — `llr_21_command_ir_json_dump.25`.
- **Gained routine-level evidence (were inherited-only or banner-only): 17** —
  `llr_12_help.3`, `llr_20_shell.22`, `llr_20_shell.23`,
  `llr_21_command_ir_json_dump.4/.5/.6/.7/.8/.9/.10/.11/.12/.13/.21/.25`,
  `llr_8_parse.14`, `llr_8_parse.15`.
- `llr_21_command_ir_json_dump.25` also moved from unreached to routine-level (the
  `Test_Info_Identity_Block` license/never-fabricated assertion).

## `none:` reasons written by this pass, grouped

| count | reason |
|---:|---|
| 3 | completion-result container shape governed by the review-verified llr_20_shell.38 |
| 3 | shortcut Lookup_Result three-state round-trip; governed by the review-verified llr_20_shell.18 |
| 3 | shortcut Token_Vector container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| 2 | BACKLOG, verifies FUNC-HOOK-005 migrated to llr_3_hooks_backlog.1 |
| 2 | Bash Generate_Script byte-preservation of a non-Latin-1 app name; llr_20_shell.33 pins output determinism, not encoding passthrough |
| 2 | Static_Shortcut_Provider behaviour governed by the review-verified llr_20_shell.20 |
| 2 | alias matching on the extended-option type; no test-verified requirement names aliases |
| 2 | completion provider callback type governed by the review-verified llr_20_shell.35 |
| 2 | hybrid command mode; no test-verified requirement describes command modes |
| 2 | option alias API; no test-verified requirement names aliases |
| 2 | option collection lookup; no test-verified requirement |
| 2 | shortcut Entries container round-trip; the provider API it supports is review-verified (llr_20_shell.18) |
| 2 | shortcut mutation Result_Type round-trip; governed by the review-verified llr_20_shell.20 / llr_20_shell.21 |
| 1 | ANSI-colored formatting of the legacy Aclida.CLI.Errors value; no test-verified requirement |
| 1 | Dir_Path value hint to dir-completion directive mapping governed by the review-verified llr_20_shell.36 |
| 1 | Enable_Shortcuts activation governed by the review-verified llr_20_shell.17 |
| 1 | Extended_Option factory and accessors (names, kind, default); the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| 1 | Extended_Options_Equal payload equality; no test-verified requirement |
| 1 | File.Add Save-callback persistence governed by the review-verified llr_20_shell.21 |
| 1 | File.Add rollback on Save failure governed by the review-verified llr_20_shell.21 |
| 1 | File_Path / Dir_Path directive distinction governed by the review-verified llr_20_shell.36 |
| 1 | File_Path value hint to file-completion directive mapping governed by the review-verified llr_20_shell.36 |
| 1 | File_Shortcut_Provider callback wiring governed by the review-verified llr_20_shell.21 |
| 1 | File_Shortcut_Provider diagnostics name governed by the review-verified llr_20_shell.21 |
| 1 | Find_By_Name / Find_By_Short option-vector lookup; no test-verified requirement |
| 1 | Parse_Shell_Name governed by the review-verified llr_20_shell.32 |
| 1 | Shortcut_Provider dispatch interface governed by the review-verified llr_20_shell.18 |
| 1 | Static.Add duplicate replacement governed by the review-verified llr_20_shell.20 |
| 1 | Static.Add expansion validation governed by the review-verified llr_20_shell.20 |
| 1 | Static.Add token validation governed by the review-verified llr_20_shell.20 |
| 1 | Static.Remove unknown-token validation governed by the review-verified llr_20_shell.20 |
| 1 | Value_Hint getter/setter governed by the review-verified llr_20_shell.36 |
| 1 | Value_Hint_Kind taxonomy governed by the review-verified llr_20_shell.36 |
| 1 | __complete bypasses the --help early exit; governed by the review-verified llr_20_shell.24 |
| 1 | __complete bypasses the --version early exit; governed by the review-verified llr_20_shell.24 |
| 1 | argument Value_Hint metadata governed by the review-verified llr_20_shell.36 |
| 1 | argument completion-provider metadata governed by the review-verified llr_20_shell.35 |
| 1 | candidate value/description shape governed by the review-verified llr_20_shell.38 |
| 1 | case-insensitive long-name matching on the extended-option type; no test-verified requirement |
| 1 | combinable completion directives governed by the review-verified llr_20_shell.37 |
| 1 | command modes and unknown-subcommand lookup; no test-verified requirement describes them |
| 1 | command-path/argument context of the legacy Aclida.CLI.Errors value; no test-verified requirement |
| 1 | completion directive constants governed by the review-verified llr_20_shell.37 |
| 1 | completion-provider getter/setter governed by the review-verified llr_20_shell.35 |
| 1 | conversion of extended option vectors to parser Option_Def; no test-verified requirement |
| 1 | conversion of extended options to parser Option_Def; no test-verified requirement |
| 1 | declared default accessor on the extended-option type; no test-verified requirement covers this API |
| 1 | default Value_Hint / provider metadata governed by the review-verified llr_20_shell.35 / llr_20_shell.36 |
| 1 | direct command mode; no test-verified requirement describes command modes |
| 1 | empty-registry invariants; no test-verified requirement |
| 1 | execution-context accessors; no test-verified requirement covers the accessor surface |
| 1 | flag value state accessors (Set_Present / Get_Flag_Value); no test-verified requirement |
| 1 | hidden subcommand exclusion from Generate_Completions; llr_20_shell.28 covers used-option exclusion only |
| 1 | hidden/deprecated option exclusion from completion candidates; llr_8_parse.14 covers the help exclusion only |
| 1 | hierarchical local option lookup; no test-verified requirement |
| 1 | long-only option declaration/accessors; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| 1 | multi-provider registration order governed by the review-verified llr_20_shell.19 |
| 1 | option Value_Hint metadata governed by the review-verified llr_20_shell.36 |
| 1 | option collection lookup by name or alias; no test-verified requirement |
| 1 | option state clearing; no test-verified requirement |
| 1 | option value storage accessors; no test-verified requirement |
| 1 | positional candidate generation is deferred; no test-verified requirement specifies positional completions |
| 1 | rejects a duplicate shortcut token across providers; llr_20_shell.23's collision policy names subcommand names only |
| 1 | rejects a shortcut token colliding with a subcommand alias; llr_20_shell.23's collision policy names subcommand names only |
| 1 | required-positional failure and typed positional binding governed by the review-verified llr_8_parse.2 |
| 1 | resolution status only; the unknown-command diagnostic of llr_8_parse.27 is not exercised here |
| 1 | shell backend enum governed by the review-verified llr_20_shell.32 |
| 1 | short-name matching on the extended-option type; no test-verified requirement |
| 1 | short-only flag declaration; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| 1 | short-only name matching on the extended-option type; no test-verified requirement |
| 1 | short-only option declaration; the declaration API is review-verified (llr_8_parse.10 / llr_8_parse.11) |
| 1 | subcommand alias resolution; no test-verified requirement names command aliases |
| 1 | subcommand completions exclude the built-in --version; no test-verified requirement states this exclusion |

## Routines that look wrong (listed, not fixed — rule 1)

1. `aclida_completion_tests.adb` / `Test_Version_Not_On_Subcommand` — asserts the
   built-in `--version` is absent from subcommand completions while
   `llr_8_parse.15` makes `--help`/`--version` global by default; the exclusion is
   stated by no test-verified requirement (tagged `none:`).
2. `aclida_completion_tests.adb` / `Test_Hidden_And_Deprecated_Options_Filtered` and
   `Test_Generate_Completions_Excludes_Hidden_Commands` — hidden/deprecated
   filtering from completion candidates is not stated by a test-verified
   requirement (tagged `none:`).
3. `aclida_completion_tests.adb` / `Test_Context_After_Double_Dash` — tagged
   `llr_20_shell.28` although that statement does not name `--`; only the
   parser-accepted-candidates wording matches.
4. `aclida_completion_tests.adb` / `Test_Positional_Args_Demo_Version_And_Validation`
   — a shell integration test for `positional_args_demo` (required positional and
   typed positional refs), unrelated to completion; governed by the review-verified
   `llr_8_parse.2` (tagged `none:`).
5. `aclida_shortcuts_tests.adb` / `Test_Register_Collides_With_Alias` and
   `Test_Register_Collides_With_Earlier_Provider` — collision policies beyond
   `llr_20_shell.23`'s subcommand-name collision (tagged `none:`).
6. `aclida_integration_tests.adb` / `Test_Pipeline_Error_Propagation` — asserts only
   that the resolution status is not `Resolution_No_Root` (near-tautological).
7. `aclida_integration_tests.adb` / `Test_Context_All_Accessors` and
   `Test_Registry_Edge_Cases` — accessor/empty-registry coverage with no governing
   test-verified requirement.
8. `aclida_command_serialization_tests.adb` suite 12 — the nine routines carried the
   flag-object banner `llr_21_command_ir_json_dump.18`, but four of them
   (`Test_Positional_Declared_Maximum`, `Test_Positional_Never_An_Option`,
   `Test_Allowed_With_Details`, `Test_Positional_Env_In_Rollup`) describe positionals,
   not flags; they are re-tagged to `.22`/`.5`/`.8`.

## Gate

1. `cd libs/cli/tests && alr build` — success.
2. `gmake test` — cli **2067 / 0 assertions failed / 0 unexpected errors**, identical
   to `562528f`; docgen 311, style 182, reflow 87, common 90, aclida_terminal 28, all 0
   failures.
3. `gmake trace-check` — `52 file(s): 0 error(s), 0 warning(s)`.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written.

## R2c

Worker: quotidien (Opus), decision **A36** (a stronger model re-audits every
routine) and **A37** (honesty over coverage). Branch `track2/r2b-b` on top of
`4face42`. Input: `R2b-B-review.json` (Terra sample review, DO NOT SHIP, 6
findings). Rules: `R2-packet.md` RULES 1-5 and A35.

Method: every routine of the seven Group B files (368 routines) was read —
what it calls and what it asserts — against the full text of every statement
it cited (`requirements/llr/*.yaml`, `verification: test` only). A tag was kept
only when the routine verifies what the statement says; otherwise it was
replaced by the precise statement(s) or by `--@covers none: <specific reason>`.
Only `--@covers` lines changed (`git diff` is tag-only); no test logic changed.

### Review findings

| finding | routine / file | action |
|---|---|---|
| R2B-B-001 | integration `Test_Empty_Input` | `llr_8_parse.1` → `none:` (empty-input acceptance; no option word tokenized) |
| R2B-B-002 | integration `Test_Double_Dash_Delimiter` | `llr_8_parse.8` → `none:` (only `Is_Success`; post-`--` words never checked as operands; no logic change allowed) |
| R2B-B-003 | command_options `Test_Make_Multi_Option` | `llr_8_parse.13` → `none:` (factory kind/predicate only) |
| R2B-B-004 | command_options `Test_Make_Local_Flag` | `llr_8_parse.15` → `none:` (local-scope defaults; no root/subcommand tree) |
| R2B-B-005 | command_options `Test_Get_Global_Options_Mixed` | `llr_8_parse.15` → `none:` (in-memory filter by Scope field) |
| R2B-B-006 | this report | trailing blank line at EOF removed |

The serialization suite-12 positionals named in the R2c brief
(`Test_Positional_Declared_Maximum`, `Test_Positional_Never_An_Option`,
`Test_Allowed_With_Details`, `Test_Positional_Env_In_Rollup`) no longer carry
the flag-object `.18`: R2b already re-tagged them `.22` / `.5` / `.22` / `.8`,
and the re-audit confirms those four tags (the review's check agrees).

### Per-routine changes (128 routines)

`old` is the tag at `4face42`; `new` is the R2c tag. The 240 routines not
listed were re-audited and kept their tag (the tag's statement text is what
the routine verifies).

| file | routine | old | new | reason |
|---|---|---|---|---|
| aclida_integration_tests.adb | Test_Parse_Resolve_Execute | llr_1_cmd.19 | none: parse-resolve-execute smoke test asserting only success and handler invocation; handler callbacks are review-verified (llr_1_cmd.9) and the discriminated result of llr_1_cmd.19 is not inspected | only Is_Success / handler-called; .19's variant structure is not asserted |
| aclida_integration_tests.adb | Test_Full_Pipeline_With_Options | llr_1_cmd.19 | none: option/flag values are injected into the context by the test, not bound by the parser; handler callbacks are review-verified (llr_1_cmd.9) and llr_1_cmd.19's result structure is not inspected | values hand-injected; .19 not asserted |
| aclida_integration_tests.adb | Test_Full_Pipeline_With_Args | llr_1_cmd.19 | none: the positional value is injected into a captured handle by the test, not bound by the parser; handler callbacks are review-verified (llr_1_cmd.9) and llr_1_cmd.19's result structure is not inspected | value hand-injected; .19 not asserted |
| aclida_integration_tests.adb | Test_Single_Level_Subcommand | llr_8_parse.7 | none: subcommand resolution in a registry whose root declares no positional argument, so llr_8_parse.7's subcommand-over-positional priority is not discriminated; hierarchy is review-verified (llr_1_cmd.1) | no positional competes with the subcommand word |
| aclida_integration_tests.adb | Test_Two_Level_Subcommand | llr_8_parse.7 | none: nested subcommand resolution with no competing positional, so llr_8_parse.7's priority is not discriminated; hierarchy is review-verified (llr_1_cmd.1) | no positional competes with the subcommand word |
| aclida_integration_tests.adb | Test_Subcommand_With_Options | llr_8_parse.15 | none: a root option before the subcommand word resolves, but the option is not declared global and nothing checks propagation to or binding in the subcommand (llr_8_parse.15) | only Is_Resolved on a plain per-level option |
| aclida_integration_tests.adb | Test_Unknown_Subcommand | llr_8_parse.27 | none: conditional resolution-status check (either Unknown_Cmd or a tautological Remaining_Args >= 0); no unknown-command diagnostic or suggestion of llr_8_parse.27 is produced | no diagnostic; branch makes it always pass |
| aclida_integration_tests.adb | Test_Short_Option_With_Value | llr_8_parse.1 | none: asserts only parse success and a non-empty tree; the short-option token classification of llr_8_parse.1 is not inspected | token kinds not inspected |
| aclida_integration_tests.adb | Test_Long_Option_With_Value | llr_8_parse.1 | none: asserts only parse success; the long-option token classification of llr_8_parse.1 is not inspected | token kinds not inspected |
| aclida_integration_tests.adb | Test_Boolean_Flag | llr_8_parse.1 | none: asserts only parse success; the long-option token classification of llr_8_parse.1 is not inspected | token kinds not inspected |
| aclida_integration_tests.adb | Test_Combined_Short_Options | llr_8_parse.1 | none: asserts only parse success of -vd; the short-option token classification of llr_8_parse.1 is not inspected | token kinds not inspected |
| aclida_integration_tests.adb | Test_Option_With_Equals_Sign | llr_8_parse.1 | none: asserts only parse success of --port=8080; the attached value of llr_8_parse.1 is not inspected | token kinds / value not inspected |
| aclida_integration_tests.adb | Test_Multiple_Same_Option | llr_8_parse.35 | none: asserts only parse success of a repeated option; no occurrence is counted or bound (llr_8_parse.35) | no occurrence count observed |
| aclida_integration_tests.adb | Test_Unknown_Command_With_Suggestion | llr_8_parse.27 | none: formats a legacy Aclida.CLI.Errors value built directly by the test; the parser's choice of the unknown-command diagnostic (llr_8_parse.27) is not exercised and suggestions are review-verified (llr_9_val.5) | no parse/resolution; legacy error builder only |
| aclida_integration_tests.adb | Test_Unknown_Option_With_Suggestion | llr_8_parse.40 | none: formats a legacy Aclida.CLI.Errors value built directly by the test; no occurrence is parsed under an unknown-parameter mode (llr_8_parse.40) and suggestions are review-verified (llr_9_val.5) | no parse; legacy error builder only |
| aclida_integration_tests.adb | Test_Missing_Required_Error | llr_8_parse.38 | none: formats a legacy Aclida.CLI.Errors value built directly by the test; the Validation failed: header, translated fragment and usage exit code of llr_8_parse.38 are not exercised | legacy error builder only |
| aclida_integration_tests.adb | Test_Validation_Error_Integration | llr_9_val.7 | none: converts a hand-built Validation_Result into a legacy Aclida.CLI.Errors value; no built-in validator of llr_9_val.7 runs (error messages are review-verified, llr_9_val.6) | no validator runs |
| aclida_integration_tests.adb | Test_Middleware_Execution | llr_1_cmd.17 | none: a single middleware runs and calls the handler; the per-invocation chain state, nesting and single-Next rules of llr_1_cmd.17 are not exercised (middleware support is review-verified, llr_1_cmd.5) | none of .17's clauses is exercised |
| aclida_integration_tests.adb | Test_Empty_Input | llr_8_parse.1 | none: empty-input parser acceptance; no option word is tokenized, so llr_8_parse.1 does not apply | R2B-B-001 |
| aclida_integration_tests.adb | Test_Only_Options | llr_8_parse.1 | none: asserts only parse success of two long options; the token classification of llr_8_parse.1 is not inspected | token kinds not inspected |
| aclida_integration_tests.adb | Test_Double_Dash_Delimiter | llr_8_parse.8 | none: asserts only parse success; nothing checks that the words after -- are operands rather than options (llr_8_parse.8) | R2B-B-002 (no logic change allowed) |
| aclida_integration_tests.adb | Test_Very_Long_Argument | llr_8_parse.1 | none: asserts only parse success of a 500-character value; the token classification of llr_8_parse.1 is not inspected | robustness only |
| aclida_integration_tests.adb | Test_Special_Characters_In_Value | llr_8_parse.1 | none: asserts only parse success of a slash-bearing value; the token classification of llr_8_parse.1 is not inspected | robustness only |
| aclida_integration_tests.adb | Test_Stdio_Marker | llr_8_parse.1 | none: asserts only parse success of a lone dash; the stdio-marker classification is stated by no test-verified statement and llr_8_parse.1 covers option tokens | token kinds not inspected |
| aclida_integration_tests.adb | Test_Quoted_Values | llr_8_parse.1 | none: asserts only parse success of a quoted value; the token classification of llr_8_parse.1 is not inspected | token kinds not inspected |
| aclida_integration_tests.adb | Test_Lexer_All_Token_Types | llr_8_parse.1 | none: asserts only tokenize success and a non-empty token list per word; the short/long-option token kinds of llr_8_parse.1 are never checked | token kinds not inspected |
| aclida_integration_tests.adb | Test_Parser_Error_Recovery | llr_8_parse.1 | none: pins the positional classification of a triple-dash word, which no test-verified statement specifies (llr_8_parse.1 defines short and long option tokens only) | reverted to the pre-R2b reason |
| aclida_integration_tests.adb | Test_Execution_All_Statuses | llr_1_cmd.19 | none: asserts only the No_Handler status value; the variant exit-code structure of llr_1_cmd.19 is not inspected | status only |
| aclida_command_options_tests.adb | Test_Make_Version_Flag | llr_8_parse.15 | none: the Command.Options Make_Version_Flag factory marks its result global, but Root_Command does not build its built-in --version from it, so the framework's global-by-default built-in of llr_8_parse.15 is not exercised | factory not used by Root_Command; no root/subcommand tree |
| aclida_command_options_tests.adb | Test_Make_Help_Flag | llr_8_parse.15 | none: the Command.Options Make_Help_Flag factory marks its result global, but Root_Command does not build its built-in --help from it, so the framework's global-by-default built-in of llr_8_parse.15 is not exercised | factory not used by Root_Command; no root/subcommand tree |
| aclida_command_options_tests.adb | Test_Make_Multi_Option | llr_8_parse.13 | none: Make_Multi_Option factory kind and Accepts_Multiple predicate only; no occurrence is parsed, accumulated or bound (llr_8_parse.13) | R2B-B-003 |
| aclida_command_options_tests.adb | Test_Make_Short_Only_Multi_Option | llr_8_parse.13 | none: values are appended with Add_Value by the test; no repeated or multi-value occurrence is parsed (llr_8_parse.13) | no parsing |
| aclida_command_options_tests.adb | Test_Multiple_Option_Values | llr_8_parse.13 | none: values are appended with Add_Value by the test; no repeated or multi-value occurrence is parsed and accumulated (llr_8_parse.13) | no parsing |
| aclida_command_options_tests.adb | Test_Option_Scope | llr_8_parse.15 | none: Is_Global reflects the Scope field of a factory-built option; no root command, subcommand or placement is exercised (llr_8_parse.15) | declaration field only |
| aclida_command_options_tests.adb | Test_Get_Global_Options | llr_8_parse.15 | none: filters an in-memory vector by its Scope field (Get_Global_Options is not used by the run path); no root/subcommand propagation or placement (llr_8_parse.15) | collection filter only |
| aclida_command_options_tests.adb | Test_Get_Option_Chain | llr_8_parse.13 | none: hierarchical value lookup of hand-appended values; no repeated or multi-value occurrence is parsed (llr_8_parse.13) | no parsing |
| aclida_command_options_tests.adb | Test_Make_Global_Flag | llr_8_parse.15 | none: Scope_Global factory field and accessors only; no root command, subcommand propagation or placement (llr_8_parse.15) | declaration field only |
| aclida_command_options_tests.adb | Test_Make_Local_Flag | llr_8_parse.15 | none: local-scope declaration defaults; no test-verified LLR applies (no root/subcommand tree, so llr_8_parse.15 is not exercised) | R2B-B-004 |
| aclida_command_options_tests.adb | Test_Get_Global_Options_Mixed | llr_8_parse.15 | none: filters an in-memory vector by its Scope field; no root command, subcommand propagation or placement (llr_8_parse.15) | R2B-B-005 |
| aclida_command_options_tests.adb | Test_Make_Global_Option | llr_8_parse.15 | none: Scope_Global factory field and accessors only; no root command, subcommand propagation or placement (llr_8_parse.15) | declaration field only |
| aclida_command_options_tests.adb | Test_Global_Flag_Propagation | llr_8_parse.15 | none: the test itself copies the filtered globals into a subcommand vector ("simulating propagation"); the framework's root-to-subcommand propagation and placement of llr_8_parse.15 are not exercised | propagation is simulated by test code |
| aclida_command_serialization_tests.adb | Test_Unmatched_Registry_Option_Still_Emits | llr_21_command_ir_json_dump.5 llr_21_command_ir_json_dump.10 | llr_21_command_ir_json_dump.5 | unmatched registry Option_Def entries still emitted in options[] (.5); nothing checks the coverage-audit table of .10 |
| aclida_command_serialization_tests.adb | Test_Feed_Count_Contracts | llr_21_command_ir_json_dump.11 | none: Dump_Input feed counters (Add_Dump_Arg / Add_Excluded_Command); no document is emitted, so neither the __dump-registry behaviour of llr_21_command_ir_json_dump.11 nor the review-verified feed API (llr_21_command_ir_json_dump.3) is test-verified here | counters only, no dump |
| aclida_command_serialization_tests.adb | Test_Registry_Only_Equals_Feed_Form | llr_21_command_ir_json_dump.13 | none: equivalence of the two Serialize_To_JSON entry points on one registry; the entry-point API is review-verified (llr_21_command_ir_json_dump.1 / .3) and no determinism across runs or mutation of .13 is exercised | API overload equivalence |
| aclida_command_serialization_tests.adb | Test_Minimal_Dump_Omits_Empty_Facets | llr_21_command_ir_json_dump.4 | llr_21_command_ir_json_dump.4 llr_21_command_ir_json_dump.5 | envelope on a minimal dump (.4) and every unset command facet omitted (.5) |
| aclida_command_serialization_tests.adb | Test_Environment_Entity_Default_Hint | llr_21_command_ir_json_dump.16 | llr_21_command_ir_json_dump.16 llr_21_command_ir_json_dump.21 | environment entry member order (.16) and its defaultHint only without a default (.21) |
| aclida_command_serialization_tests.adb | Test_Holder_Real_Minimum | llr_21_command_ir_json_dump.21 | llr_21_command_ir_json_dump.22 | holder arity {minimum, maximum} with the declared bounds is the ARITY clause of .22; none of .21's optional-value/delimiter/hint members is involved |
| aclida_command_serialization_tests.adb | Test_Builtin_Version_Flag | llr_21_command_ir_json_dump.18 | llr_21_command_ir_json_dump.8 llr_21_command_ir_json_dump.18 llr_21_command_ir_json_dump.20 llr_21_command_ir_json_dump.23 | built-in --version flag facts (.18), no env name on --version (.8), --help recursive once on the root and --version not recursive (.20), x-aclida-builtin markers (.23) |
| aclida_completion_tests.adb | Test_Shell_Kind_Enum_Values | none: shell backend enum governed by the review-verified llr_20_shell.32 | none: the four built-in Shell_Kind literals exist; no additional shell backend is registered, so the test-verified llr_20_shell.32 (extensible backends) is not exercised | reason corrected: llr_20_shell.32 is test-verified, not review-verified |
| aclida_completion_tests.adb | Test_Parse_Shell_Name_Values | none: Parse_Shell_Name governed by the review-verified llr_20_shell.32 | none: Parse_Shell_Name maps the four built-in names; no additional shell backend is registered, so the test-verified llr_20_shell.32 is not exercised | reason corrected: llr_20_shell.32 is test-verified, not review-verified |
| aclida_completion_tests.adb | Test_Provider_Invoked_For_Option_Value | llr_20_shell.29 | llr_20_shell.28 | the word after a value-taking option is completed from that option's provider; no delimiter or optional-value rule of .29 is involved |
| aclida_completion_tests.adb | Test_Value_Hint_For_Option_Value | llr_20_shell.29 | llr_20_shell.28 | the word after a value-taking option is completed through its value hint; no delimiter or optional-value rule of .29 is involved |
| aclida_completion_tests.adb | Test_Positional_Returns_Empty | none: positional candidate generation is deferred; no test-verified requirement specifies positional completions | llr_20_shell.28 | after -- no option candidate is offered and the undeclared positional has none (.28); the old "deferred" reason is stale |
| aclida_completion_tests.adb | Test_Is_Repeatable_Contract | llr_20_shell.28 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | Is_Repeatable reflects an option's declared occurrence policy against the root default (.33); no completion run (.28), no parsing of occurrences (.34) or counting (.35) |
| aclida_completion_tests.adb | Test_Detect_Via_Zsh_Version | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_Via_Bash_Version | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_Via_Fish_Versions | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_Priority_Order | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_Via_Shell_Var | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_Via_PS_Edition | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_ComSpec_Fallback | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_Unknown_Shell_Var | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Detect_No_Signal | llr_20_shell.34 | none: environment-based shell detection (Shells.Detect) is listed in llr_20_shell.34's implemented_by, but no clause of its text states detection behaviour | no statement text describes detection |
| aclida_completion_tests.adb | Test_Shell_Catalog_Facts | llr_20_shell.32 | none: static facts of the built-in shell catalog (names, aliases, probe variables); no additional backend is registered (llr_20_shell.32) | static catalog only |
| aclida_completion_tests.adb | Test_Supported_Shell_Listings | llr_20_shell.34 | none: catalog-derived listing strings; no install path is resolved or written (llr_20_shell.34) and no backend is registered (llr_20_shell.32) | listing strings only |
| aclida_completion_tests.adb | Test_Parse_Shell_Name_Aliases | llr_20_shell.32 | none: alias and case-insensitive parsing of built-in shell names; no additional backend is registered (llr_20_shell.32) and no completion subcommand runs (llr_20_shell.34) | static catalog only |
| aclida_completion_tests.adb | Test_Generate_Usage_Lists_Catalog | llr_20_shell.32 | llr_20_shell.34 | the completion usage gives per-shell session (source <(...)) and persistent ($PROFILE) install forms (.34); it lists the static catalog, not registered backends (.32) |
| aclida_completion_tests.adb | Test_Typed_Shell_Argument_Parses | llr_20_shell.32 | llr_20_shell.34 | the single positional shell selector accepts catalog names and aliases (.34); no backend registration (.32) |
| aclida_completion_tests.adb | Test_Typed_Shell_Argument_Rejects_Unknown | llr_20_shell.32 | llr_20_shell.34 | the single positional shell selector rejects a non-shell value (.34); no backend registration (.32) |
| aclida_completion_tests.adb | Test_Typed_Shell_Catalog_Text | llr_20_shell.32 | none: representation and description text of the shell enumeration derived from the static catalog; no additional backend is registered (llr_20_shell.32) | static catalog only |
| aclida_unicode_completion_tests.adb | Test_Bash_Script_Is_Non_Empty | llr_20_shell.30 | none: asserts only that the Bash script is non-empty; no content, shell syntax or TAB-completion behaviour of llr_20_shell.30 is checked | non-empty is not script generation for TAB completion |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_Count | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 llr_3_hooks.13 | Get_Hook_Point_Count = 10: the ten named points (.3) through the point-list introspection (.13); no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Initialize | llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.3 llr_3_hooks.11 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.3 | only checks On_Initialize is a named point; no run-time behaviour of .7/.8/.9/.10/.11 |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Pre_Parse | llr_3_hooks.1 llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no pre-lexer execution (.1) or ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Post_Parse | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Validation_Success | llr_3_hooks.2 llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no validation-time hook run (.2) or ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Validation_Failure | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Command_Not_Found | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Parse_Error | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Pre_Handler | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Post_Handler | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | only checks the named point exists; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_On_Finalize | llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.3 llr_3_hooks.11 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.3 | only checks On_Finalize is a named point; no run-time behaviour of .7/.8/.9/.10/.11 |
| aclida_cli_hooks_tests.adb | Test_Hook_Point_Name_Pipeline_Order | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 | enumeration positions of the named points; .11 is hook priority order, not point order |
| aclida_cli_hooks_tests.adb | Test_Get_Hook_Point_Count | llr_3_hooks.3 llr_3_hooks.11 | llr_3_hooks.3 llr_3_hooks.13 | point-list introspection returns the ten named points; no ordering (.11) |
| aclida_cli_hooks_tests.adb | Test_Hook_Result_Continue | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | none: tautological self-equality of the Hook_Continue literal; no propagation between hooks (llr_3_hooks.4) is exercised | X = X on a constant; verifies nothing of .4/.5/.6 |
| aclida_cli_hooks_tests.adb | Test_Hook_Result_Short_Circuit | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | none: tautological self-equality of the Hook_Short_Circuit literal; no propagation between hooks (llr_3_hooks.4) is exercised | X = X on a constant; verifies nothing of .4/.5/.6 |
| aclida_cli_hooks_tests.adb | Test_Hook_Result_Error | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | none: tautological self-equality of the Hook_Error literal; no propagation between hooks (llr_3_hooks.4) is exercised | X = X on a constant; verifies nothing of .4/.5/.6 |
| aclida_cli_hooks_tests.adb | Test_Hook_Result_Enumerations | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | llr_3_hooks.4 | Hook_Result has exactly the three outcomes Continue / Short_Circuit / Error of .4; no Hook_Context (.5) or Set_Metadata (.6) |
| aclida_cli_hooks_tests.adb | Test_Hook_Context_Empty | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | none: empty Hook_Context container length; the per-point scope of llr_3_hooks.5 is not exercised | container property only |
| aclida_cli_hooks_tests.adb | Test_Hook_Context_Insert_And_Retrieve | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | none: Hook_Context container append/element round-trip; the per-point scope of llr_3_hooks.5 is not exercised | container property only |
| aclida_cli_hooks_tests.adb | Test_Hook_Context_Equal_By_Key | llr_3_hooks.4 llr_3_hooks.5 llr_3_hooks.6 | none: key-only equality of Hook_Context entries; no test-verified statement specifies it | no statement names entry equality |
| aclida_cli_hooks_tests.adb | Test_Register_Hook_In_Vector_Increments_Count | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | per-point hook count introspection after a registration; no ordering (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Register_Global_Hook_In_Vector_Increments_Count | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | per-point hook count introspection after a global registration; no ordering (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Hook_Count_Empty_Vector | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | per-point hook count introspection on an empty registry; no ordering (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Multiple_Hooks_Same_Point | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | count of two hooks at one point; no execution order (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Hooks_Different_Points_Counted_Separately | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | per-point counts; no ordering (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Is_Global_Hook_Registered_True | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | global-vs-per-command introspection; no ordering (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Is_Global_Hook_Registered_False_For_Per_Command | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.13 | global-vs-per-command introspection; no ordering (.11) or short-circuit (.12) |
| aclida_cli_hooks_tests.adb | Test_Hook_Priority_Ordering | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.11 | executes hooks in ascending priority; no short-circuit (.12) or introspection (.13) |
| aclida_cli_hooks_tests.adb | Test_Hook_Registration_Order_Tiebreaking | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.11 | equal priorities in registration order; no short-circuit (.12) or introspection (.13) |
| aclida_cli_hooks_tests.adb | Test_Lifecycle_Stops_On_Error | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.12 | lifecycle point stops after an Error; no ordering (.11) or introspection (.13) |
| aclida_cli_hooks_tests.adb | Test_Lifecycle_Stops_On_Short_Circuit | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.4 llr_3_hooks.12 | Short_Circuit skips the remaining hooks of a lifecycle point (.4, .12); no ordering (.11) or introspection (.13) |
| aclida_cli_hooks_tests.adb | Test_Event_Runs_All_Hooks | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.12 | event point runs every hook after an Error; no ordering (.11) or introspection (.13) |
| aclida_cli_hooks_tests.adb | Test_Guaranteed_Stops_Only_On_Error | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.12 | On_Initialize treats Short_Circuit as Continue; no ordering (.11) or introspection (.13) |
| aclida_cli_hooks_tests.adb | Test_On_Initialize_Descriptor_Category | llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.12 | On_Initialize classified in the stop-only-on-Error class of .12; no run of .7/.8/.9/.10, no ordering/introspection |
| aclida_cli_hooks_tests.adb | Test_On_Finalize_Descriptor_Category | llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.12 | On_Finalize classified in the run-every-hook class of .12; no run of .7/.8/.9/.10, no ordering/introspection |
| aclida_cli_hooks_tests.adb | Test_On_Initialize_Descriptor_No_Error | llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.7 llr_3_hooks.8 | none: Runs_On_Error descriptor flag of On_Initialize; no test-verified statement states it and no hook runs | no statement says On_Initialize does not run on error paths |
| aclida_cli_hooks_tests.adb | Test_On_Finalize_Descriptor_Runs_On_Error | llr_3_hooks.9 llr_3_hooks.10 llr_3_hooks.7 llr_3_hooks.8 | llr_3_hooks.8 | descriptor flag states On_Finalize runs on error paths (.8); no run of .7/.9/.10 |
| aclida_cli_hooks_tests.adb | Test_On_Pre_Parse_Receives_Raw_Args | llr_3_hooks.1 llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.1 | descriptor flag states On_Pre_Parse observes the raw invocation (.1); no ordering/short-circuit/introspection |
| aclida_cli_hooks_tests.adb | Test_Error_Points_Are_Event_Category | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.12 | the three error points are classified as .12 event points; no ordering/introspection |
| aclida_cli_hooks_tests.adb | Test_Lifecycle_Points_Category | llr_3_hooks.11 llr_3_hooks.12 llr_3_hooks.13 | llr_3_hooks.12 | the four lifecycle points are classified as .12 lifecycle points; no ordering/introspection |
| aclida_cli_hooks_tests.adb | Test_Pre_Run_Hook_Subtype_Exists | llr_1_cmd.4 llr_3_hooks.3 llr_3_hooks.11 | none: Pre_Run_Hook access type is non-null; no hook is registered or run, so neither llr_1_cmd.4 nor the On_Pre_Handler mapping of llr_3_hooks.3 is exercised | compile-time type existence only |
| aclida_cli_hooks_tests.adb | Test_Post_Run_Hook_Subtype_Exists | llr_1_cmd.4 llr_3_hooks.3 llr_3_hooks.11 | none: Post_Run_Hook access type is non-null; no hook is registered or run, so neither llr_1_cmd.4 nor the On_Post_Handler mapping of llr_3_hooks.3 is exercised | compile-time type existence only |
| aclida_cli_hooks_tests.adb | Test_Hook_Rejection_On_Initialize | llr_3_hooks.14 | llr_3_hooks.14 llr_3_hooks.6 | On_Initialize Error exits 4 with the hook's Set_Error message (.14, .6) |
| aclida_cli_hooks_tests.adb | Test_Hook_Rejection_On_Pre_Parse_Prints_Message | llr_3_hooks.14 | llr_3_hooks.1 llr_3_hooks.14 | a parse-time hook rejects the invocation with a non-zero status (.1) and the declared code + message (.14) |
| aclida_cli_hooks_tests.adb | Test_Hook_Rejection_On_Validation_Success | llr_3_hooks.14 | llr_3_hooks.2 llr_3_hooks.14 | a validation-time hook rejects the validated input (.2) with the declared code + message (.14) |
| aclida_cli_hooks_tests.adb | Test_Hook_Short_Circuit_Pre_Handler_Proceeds | llr_3_hooks.14 | llr_3_hooks.4 | Short_Circuit at On_Pre_Handler proceeds to the handler (.4); no run ends, so .14 does not apply |
| aclida_cli_hooks_tests.adb | Test_Hook_Context_Discarded_Between_Points | llr_3_hooks.5 | llr_3_hooks.5 llr_3_hooks.6 | Hook_Context discarded after its point (.5); Set_Metadata written by a hook survives (.6) |
| aclida_cli_hooks_tests.adb | Test_Named_Short_Circuit_Stops_Merged_Chain | llr_3_hooks.4 llr_3_hooks.11 | llr_3_hooks.4 llr_3_hooks.12 | Short_Circuit stops the remaining On_Pre_Handler hooks and the handler still runs (.4, .12); priority order is not what is asserted (.11) |
| aclida_cli_hooks_tests.adb | Test_Natural_Last_Priority_Does_Not_Overflow | llr_3_hooks.11 | none: robustness of a Natural'Last priority scan (one hook, one middleware); no ordering among hooks of llr_3_hooks.11 is discriminated | a single hook cannot show ascending order |
| aclida_cli_hooks_tests.adb | Test_Hook_Error_Without_Message_Rejects_Run | llr_3_hooks.14 | llr_3_hooks.4 llr_3_hooks.14 | an Error without a message still rejects with the generic point message (.4) and the declared code (.14) |
| aclida_cli_hooks_tests.adb | Test_Short_Circuit_Pre_Parse_Prints_Generic | llr_3_hooks.4 llr_3_hooks.14 | llr_3_hooks.1 llr_3_hooks.4 llr_3_hooks.14 | parse-time Short_Circuit rejection (.1) prints the generic point message (.4) and exits with the declared code (.14) |
| aclida_cli_hooks_tests.adb | Test_Short_Circuit_Post_Parse_Prints_Hook_Message | llr_3_hooks.4 llr_3_hooks.14 | llr_3_hooks.4 llr_3_hooks.6 llr_3_hooks.14 | the hook's Set_Error message (.6) replaces the generic one (.4); declared code (.14) |
| aclida_cli_hooks_tests.adb | Test_Short_Circuit_Validation_Success_Prints_Generic | llr_3_hooks.4 llr_3_hooks.14 | llr_3_hooks.2 llr_3_hooks.4 llr_3_hooks.14 | validation-time rejection (.2), generic point message (.4), declared code (.14) |
| aclida_cli_hooks_tests.adb | Test_Hook_Rejection_Short_Circuit_No_Message | llr_3_hooks.4 llr_3_hooks.14 | llr_3_hooks.1 llr_3_hooks.4 llr_3_hooks.14 | parse-time Short_Circuit rejection (.1), generic point message (.4), declared code (.14) |
| aclida_cli_hooks_tests.adb | Test_Total_Hook_Capacity_Contract | llr_3_hooks.13 | none: Max_Total_Hooks registration contract; no test-verified statement states the bound (llr_3_hooks.13 introspection is not what is asserted) | capacity contract, not introspection |
| aclida_cli_hooks_tests.adb | Test_Finalize_Hook_Error_Warns | llr_3_hooks.12 llr_3_hooks.8 | llr_3_hooks.12 | finalizer runs every hook after an Error and warns (.12); success path only, so the error-path clause of .8 is not exercised |
| aclida_cli_hooks_tests.adb | Test_Legacy_And_Named_Hooks_Compose_By_Priority | llr_3_hooks.3 llr_3_hooks.11 | llr_1_cmd.4 llr_3_hooks.3 llr_3_hooks.11 | legacy pre-run hook runs before the handler (llr_1_cmd.4) as an On_Pre_Handler entry (.3) ordered by priority with named hooks (.11) |

### Uncovered after R2c

These test-verified statements lost their last citation because no routine
verifies what they say. They are the only `E-TRACE-UNCOVERED` errors of
`gmake trace-check`; batch R2-T writes the tests (a failing new test is a code
defect, A37).

1. **`llr_8_parse.15`** (global flags) — before R2c it was cited only by
   declaration-level routines (`Opt.Make_*` factories, `Is_Global`, the
   `Get_Global_Options` vector filter, a test-simulated "propagation", and an
   integration test whose root option is not declared global). None of them
   parses a command line through a root/subcommand tree, and the
   `Command.Options` `Make_Help_Flag` / `Make_Version_Flag` factories are not
   what `Root_Command` uses for its built-ins. A real test must, through
   `Root_Command.Run` (or the parser/resolver it drives): declare a global
   flag on the root, then check that it binds when given **before** the
   sub-command word (`app --verbose sub`) and **after** it (`app sub
   --verbose`), that a nested sub-command (`app sub subsub --verbose`) also
   accepts it, and that the built-in `--help` and `--version` are accepted
   after a sub-command word by default (note: `Test_Version_Not_On_Subcommand`
   in the completion suite asserts the opposite for completion candidates, and
   `llr_21_command_ir_json_dump.18/.20` make `--version` root-only — the test
   will expose which side is the defect).
2. **`llr_20_shell.32`** (extensible shell backends) — every routine exercises
   only the static four-shell catalog; `libs/cli/src` exposes no API to
   register an additional backend at application setup. A real test must
   register a fifth backend (its own `Generate_Script` / `Format_Output`),
   run `app completion <newshell>` and get that backend's script, and check
   that the `completion` usage / unknown-shell listing names it. Expected to
   fail today (no registration API): a code (or requirement) defect.
3. **`llr_21_command_ir_json_dump.10`** (coverage audit of the IR versus the
   document) — formerly cited by `Test_Unmatched_Registry_Option_Still_Emits`,
   which checks unmatched option emission (`.5`), not the audit. A real test
   must check each documented gap as an observable fact of a dump: a
   registered hook is emitted only as `{point, priority, global?, command?}`
   with no description; translatable fields are emitted as plain JSON strings
   (no `{msgid, default}` object); no `@relation` id appears; a custom
   validator appears only as `validators.count`. (The audit table itself is a
   document review item.)

### Routines that look wrong / requirement gaps (listed, not fixed — rule 1)

1. Integration suite: most "integration" routines assert only `Is_Success`
   (option parsing, edge cases, lexer token types) or build legacy
   `Aclida.CLI.Errors` values by hand; they are now `none:` with the precise
   gap. `Test_Unknown_Subcommand` passes on either branch (tautological
   `Remaining_Args >= 0`).
2. `Test_Double_Dash_Delimiter` names `llr_8_parse.8` behaviour in its comment
   but never checks it (R2B-B-002); R2-T could add the operand assertion.
3. `aclida_cli_hooks_tests.adb`: `Test_Hook_Result_Continue/_Short_Circuit/_Error`
   assert `X = X` on constants.
4. Completion: the nine `Test_Detect_*` routines verify environment-based
   shell detection, which `llr_20_shell.34` lists in `implemented_by`
   (`Aclida.CLI.Completion.Shells.Detect`) but whose text never states;
   the statement (or a new one) should describe detection.
5. Completion: the R2b `none:` reasons of `Test_Shell_Kind_Enum_Values` and
   `Test_Parse_Shell_Name_Values` called `llr_20_shell.32` review-verified; it
   is test-verified (reason corrected).
6. Command_options: the `Extended_Option` layer (`Get_Global_Options`,
   `Make_Help_Flag`, `Make_Version_Flag`) is not used by `Root_Command`; its
   tests verify a parallel model, not the run path.

### Census for Group B files (R2b `4face42` → R2c)

| file | routines | `none:` | routine-level statement tags |
|---|---:|---:|---:|
| aclida_completion_tests.adb | 122 | 27 → 39 | 95 → 83 |
| aclida_integration_tests.adb | 46 | 10 → 38 | 36 → 8 |
| aclida_command_options_tests.adb | 48 | 23 → 36 | 25 → 12 |
| aclida_command_serialization_tests.adb | 42 | 0 → 2 | 42 → 40 |
| aclida_shortcuts_tests.adb | 30 | 25 → 25 | 5 → 5 |
| aclida_unicode_completion_tests.adb | 3 | 2 → 3 | 1 → 0 |
| aclida_cli_hooks_tests.adb | 77 | 2 → 13 | 75 → 64 |
| **total** | **368** | **89 → 156** | **279 → 212** |

No routine depends on a suite-banner `--@covers`; no tag cites a non-test
statement; every `none:` names the specific gap. Of the 128 changed routines,
70 now carry `none:` (68 newly, 2 with a corrected reason) and 58 carry a
narrower or more precise statement set.

### Gate (R2c)

1. `cd libs/cli/tests && alr build` (via `gmake test`) — success.
2. `gmake test` — cli **2067 / 0 failed assertions / 0 unexpected errors**,
   identical to `4face42`; docgen 311, style 182, reflow 87, common 90,
   aclida_terminal 28, all 0 failures.
3. `gmake trace-check` — `52 file(s): 3 error(s), 0 warning(s)`, exactly the
   three statements listed under "Uncovered after R2c":

```
llr_20_shell.yaml:861: [ERROR E-TRACE-UNCOVERED] LLR node 'llr_20_shell.32' declares verification 'test' but covered by no TEST and no waiver
llr_21_command_ir_json_dump.yaml:387: [ERROR E-TRACE-UNCOVERED] LLR node 'llr_21_command_ir_json_dump.10' declares verification 'test' but covered by no TEST and no waiver
llr_8_parse.yaml:283: [ERROR E-TRACE-UNCOVERED] LLR node 'llr_8_parse.15' declares verification 'test' but covered by no TEST and no waiver
```

`gmake signoff` / `requirements/signoffs.yaml` were not run or written.

R2c-B follow-up (Terra sample of `d0fa797`, 3 wrong tags): `Test_Provider_Invoked_For_Option_Value` and `Test_Value_Hint_For_Option_Value` (completion) `llr_20_shell.28` → `none:` (`.28` states only the `Allow_Values` fallback with no provider and no hint; providers/hints are review-verified `.35`/`.36`, no other `llr_20_shell.*` fits); `Test_Hook_Result_Enumerations` (hooks) `llr_3_hooks.4` → `none:` (counts the literals only). The other 24 routines tagged `llr_20_shell.28`/`.29` and the 8 tagged `llr_3_hooks.4` were re-checked clause by clause and kept. `none:` total 156 → 159; `gmake test` cli 2067 / 0 / 0 (unchanged); `gmake trace-check` still exactly the 3 listed uncovered statements (no new one).
