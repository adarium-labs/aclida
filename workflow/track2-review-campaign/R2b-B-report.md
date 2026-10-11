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

