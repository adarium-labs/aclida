# R2c-F report — full routine-level tag audit (options / occurrences / parsing)

Worktree `~/.paseo/worktrees/17iq30tk/track2-r2c-f`, branch `track2/r2c-f`, base
`bf625a8`. Group F: 8 files, 192 tagged routines. Every tagged routine was read
(body, helpers and the library calls it reaches) and compared with the full text of
each cited statement in `requirements/llr/*.yaml`. Only `--@covers` lines changed.

Rule applied: **behaviour, not plumbing**; **narrowest true statement**; only
`verification: test` statements kept; honesty over coverage.

## `aclida_option_arity_tests.adb` — audited 49, kept 9, retagged 35, none 5

| routine | old | new | reason |
|---|---|---|---|
| `Test_Make_Option_Defaults_Start_Of_Occurrence` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | `none:` | AST record-constructor defaults are not a behaviour stated by a test-verified LLR |
| `Test_Make_Option_And_Flag_Carry_New_Fields` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | `none:` | AST node field plumbing is not a behaviour stated by a test-verified LLR |
| `Test_Nodes_Equal_Compares_New_Fields` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | `none:` | AST node equality plumbing is not a behaviour stated by a test-verified LLR |
| `Test_Def_Max_Values` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | `none:` | flat-parser Option_Def defaults/equality are not a behaviour stated by a test-verified LLR |
| `Test_Parser_Stops_At_Max_Values` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | bounded variadic consumption stops at Max_Values (llr_8_parse.31) |
| `Test_Parser_Marks_Occurrence_Boundaries` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.31 | unbounded variadic greedily consumes following bare tokens (llr_8_parse.31) |
| `Test_Parser_Single_And_Attached_Values` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | arity-1 and attached-word capture rules (llr_8_parse.31) |
| `Test_Factory_Default_Arity_Exactly_One` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.29 | factory default arity is exactly one value per occurrence (llr_8_parse.29) |
| `Test_AC2_Minimum_Zero_Arity_Rejected` | llr_8_parse.16 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.16 llr_8_parse.30 | Option_Arity min-0 predicate (llr_8_parse.30) + positional-only Optional/Any_Count (llr_8_parse.16) |
| `Test_AC12_Option_Arity_Constructors_Unqualified` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.30 | Exactly/At_Least/One_Plus/In_Range stored as Option_Arity (llr_8_parse.30) |
| `Test_Single_Value_Arity_Is_Exactly_One` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.29 | Single_Value_Arity is exactly one (llr_8_parse.29) |
| `Test_Req_AC12_Required_With_Default_Rejected` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.36 | Required + declared default rejected at declaration (llr_8_parse.36) |
| `Test_Is_Required_Follows_Declaration` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.31 llr_8_parse.36 | Required declaration/flag rule (llr_8_parse.36) + arity never makes an option mandatory (llr_8_parse.31) |
| `Test_AC1_Default_Option_Binds_One_Value` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.29 | a default option binds exactly one value per occurrence (llr_8_parse.29) |
| `Test_AC3_Absent_Option_Not_Required` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | an absent option is not mandatory (llr_8_parse.31) |
| `Test_AC4_Exactly_Two_Per_Occurrence` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.29 llr_8_parse.32 | per-occurrence arity (llr_8_parse.29) + arity validated before the handler (llr_8_parse.32) |
| `Test_AC5_Variadic_Stops_At_Next_Option` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | variadic greedy capture up to the next option (llr_8_parse.31) |
| `Test_AC6_Bounded_Variadic_Leaves_Rest_To_Positionals` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | bounded variadic capture up to its maximum (llr_8_parse.31) |
| `Test_AC7_Single_Value_Not_Greedy` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | arity-1 option never consumes a second bare token (llr_8_parse.31) |
| `Test_AC8_Positional_Arity_Unchanged` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.16 | positional declared arity validated before the handler (llr_8_parse.16), not option arity |
| `Test_AC9_Attached_Form_Carries_One_Value` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.31 | attached value carries exactly one word (llr_8_parse.31) |
| `Test_Every_Occurrence_Is_Validated` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.32 | per-occurrence arity validated before the handler (llr_8_parse.32) |
| `Test_Last_Wins_Validates_Surviving_Occurrence` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.32 llr_8_parse.34 | arity validation of surviving/replaced Last_Wins occurrences (llr_8_parse.32/.34) |
| `Test_AC10_Source_List_Is_One_Occurrence` | llr_20_shell.8 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_20_shell.8 llr_8_parse.32 | env/provider list is one occurrence under Single (llr_20_shell.8, llr_8_parse.32) |
| `Test_AC11_Repeatable_Source_Values_Each_One_Occurrence` | llr_20_shell.8 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_20_shell.8 llr_8_parse.32 | env/provider value is one occurrence per value under Repeatable (llr_20_shell.8, llr_8_parse.32) |
| `Test_Req_AC1_Command_Line_Satisfies` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.37 | command line satisfies Required (llr_8_parse.37) |
| `Test_Req_AC2_Environment_Satisfies` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.37 | environment satisfies Required (llr_8_parse.37) |
| `Test_Req_AC3_Provider_Satisfies` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.37 | provider satisfies Required (llr_8_parse.37) |
| `Test_Req_AC4_Default_Does_Not_Satisfy` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.37 | declared default never satisfies Required (llr_8_parse.37) |
| `Test_Req_AC5_Short_Only_Option` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.38 | unsatisfied Required reported as a usage error (llr_8_parse.38) |
| `Test_Req_AC6_No_Default` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.38 | unsatisfied Required reported as a usage error (llr_8_parse.38) |
| `Test_Req_AC7_Help_Wins` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | `none:` | --help short-circuiting required-option validation is not stated by a test-verified LLR |
| `Test_Req_AC10_Fragment_Routed_Through_Callback` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.38 | required-missing fragment routed through the translation seam (llr_8_parse.38) |
| `Test_Req_AC11_Resolved_Path_Scope` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 | llr_8_parse.37 | Required enforced on the resolved path root to leaf (llr_8_parse.37) |
| `Test_AC13_Delimited_Word_Split_Not_Greedy` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.18 llr_8_parse.31 | delimiter splitting (llr_8_parse.18) + One_Word consumes exactly one word (llr_8_parse.31) |
| `Test_AC14_Env_Delimited_Elements` | llr_20_shell.8 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_20_shell.8 llr_8_parse.18 | environment delimited values decoded before splitting (llr_20_shell.8, llr_8_parse.18) |
| `Test_030_AC3_Empty_Integer_Is_Conversion_Error` | llr_8_parse.48 llr_8_parse.49 | llr_8_parse.49 | empty value acceptability decided by conversion (llr_8_parse.49) |
| `Test_030_AC4_Empty_Counts_Toward_Arity` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.48 llr_8_parse.49 | empty element token (llr_8_parse.48) counted toward arity (llr_8_parse.49) |
| `Test_030_AC5_Empty_Positional_Value` | llr_8_parse.26 llr_8_parse.27 llr_8_parse.28 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.26 llr_8_parse.48 llr_8_parse.49 | empty operand binds a positional (llr_8_parse.48/.49); surplus empty token usage error (llr_8_parse.26) |
| `Test_030_AC7_Empty_Env_Unchanged` | llr_20_shell.6 llr_8_parse.48 llr_8_parse.49 | llr_20_shell.6 | empty environment variable handling (llr_20_shell.6), not command-line empty values |

## `aclida_occurrence_policy_tests.adb` — audited 34, kept 4, retagged 28, none 2

| routine | old | new | reason |
|---|---|---|---|
| `Test_Effective_Root_Default_Resolves_To_Root` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | Root_Default resolves to the root policy (llr_8_parse.33) |
| `Test_Effective_Explicit_Declaration_Wins` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | an explicit declaration wins over the root default (llr_8_parse.33) |
| `Test_Arguments_Reexports_Equal_Core_Literals` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | Args re-exports and the recorded declaration literal (llr_8_parse.33) |
| `Test_Root_Default_Policy_Single_And_Settable` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | root default is Single and settable (llr_8_parse.33) |
| `Test_Declared_Occurrences_Default_And_Setter` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | declared policy defaults to Root_Default and is settable (llr_8_parse.33) |
| `Test_New_Flag_Occurrences_Parameter` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | a flag records its Occurrences parameter (llr_8_parse.33) |
| `Test_Effective_Occurrences_Options_And_Flags` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 | effective policy resolution for options and flags (llr_8_parse.33) |
| `Test_Effective_Occurrences_Positional_Is_Single` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | `none:` | positionals being out of the occurrence-policy scope is not stated by a test-verified LLR |
| `Test_Is_Repeatable_Follows_Policy` | llr_20_shell.28 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_20_shell.28 llr_8_parse.33 | Is_Repeatable follows the effective policy (llr_20_shell.28, llr_8_parse.33) |
| `Test_AC1_Long_Repeat_Is_Usage_Error` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | second occurrence under Single rejected (llr_8_parse.34) |
| `Test_AC2_Short_Repeat_Is_Usage_Error` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | second occurrence under Single rejected (llr_8_parse.34) |
| `Test_AC3_Mixed_Spellings_Report_Second` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | second occurrence under Single rejected (llr_8_parse.34) |
| `Test_AC4_Single_Flag_Repeat_Is_Usage_Error` | llr_8_parse.12 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | repeated Single flag rejected (llr_8_parse.34) |
| `Test_AC5_Single_Negated_Repeat_Is_Usage_Error` | llr_8_parse.12 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | repeated Single negated flag rejected (llr_8_parse.34) |
| `Test_AC5_AC17_Last_Wins_Flag_Last_Spelling_Decides` | llr_8_parse.12 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.12 llr_8_parse.35 | negatable flag (llr_8_parse.12) + Last_Wins count from last spelling (llr_8_parse.35) |
| `Test_AC6_Inherited_Option_Counts_Twice` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 llr_8_parse.35 | inherited option at two levels = two occurrences (llr_8_parse.35) with policy semantics (llr_8_parse.34) |
| `Test_AC7_Repeatable_Exactly_One_Not_Greedy` | llr_8_parse.13 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.13 llr_8_parse.31 llr_8_parse.34 | Repeatable repeated specification (llr_8_parse.13); arity-1 not greedy (llr_8_parse.31); append (llr_8_parse.34) |
| `Test_AC8_Last_Wins_Replaces_All_Values` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | Last_Wins replaces earlier values (llr_8_parse.34) |
| `Test_AC9_Environment_Is_Not_An_Occurrence` | llr_20_shell.8 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_20_shell.8 llr_8_parse.35 | environment excluded from occurrence counting (llr_8_parse.35); env-as-value (llr_20_shell.8) |
| `Test_AC10_Root_Default_Last_Wins` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 llr_8_parse.34 | root default applies to an option without explicit policy (llr_8_parse.33) + Last_Wins (llr_8_parse.34) |
| `Test_AC11_Help_Wins_Over_Repeat` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | `none:` | --help short-circuiting the repeated-occurrence check is not stated by a test-verified LLR |
| `Test_AC12_Repeatable_Variadic_Occurrences_Accumulate` | llr_8_parse.13 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.13 llr_8_parse.34 | Repeatable occurrences accumulate (llr_8_parse.13/.34) |
| `Test_AC13_Counting_Flag` | llr_8_parse.12 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.12 llr_8_parse.35 | flag count per policy (llr_8_parse.12/.35) |
| `Test_AC14_Repeat_Msgid_Routed_Through_Callback` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | repeat under Single is a usage error (llr_8_parse.34) |
| `Test_AC15_Surplus_Reported_First` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.34 | surplus check precedes the repeat check (llr_8_parse.34) |
| `Test_AC16_Negation_Resets_Repeatable_Count` | llr_8_parse.12 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.12 llr_8_parse.35 | negated spelling resets a Repeatable count (llr_8_parse.12/.35) |
| `Test_AC18_Single_Flag_Lone_Spellings` | llr_8_parse.12 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.12 llr_8_parse.35 | Single flag count from the lone spelling (llr_8_parse.12/.35) |
| `Test_AC19_Distinct_Declarations_Not_A_Repeat` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.35 llr_8_parse.39 | occurrence counted per bound declaration (llr_8_parse.35) + binding by level (llr_8_parse.39) |
| `Test_Repeatable_Mixed_Spellings_Accumulate` | llr_8_parse.13 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.13 llr_8_parse.34 | every spelling is an occurrence; Repeatable accumulates (llr_8_parse.13/.34) |
| `Test_Single_Occurrence_Accepted` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.33 llr_8_parse.35 | default Single policy (llr_8_parse.33) + Single count from lone spelling (llr_8_parse.35) |

## `aclida_optional_value_tests.adb` — audited 28, kept 0, retagged 26, none 2

| routine | old | new | reason |
|---|---|---|---|
| `Test_String_Overloads_Declare` | llr_12_help.19 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_12_help.19 llr_8_parse.45 | overloads A/B/C/D: one/list implicit values (llr_8_parse.45) + hint storage (llr_12_help.19) |
| `Test_Enumeration_Overloads_Declare` | llr_12_help.19 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_12_help.19 llr_8_parse.45 | overloads A/B/C/D: one/list implicit values (llr_8_parse.45) + hint storage (llr_12_help.19) |
| `Test_Numeric_Generics_Declare` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.45 | Create_Optional_Value_Option exists in every typed generic (llr_8_parse.45) |
| `Test_Implicit_Value_As_String` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.45 | implicit-value accessor of the dedicated declaration (llr_8_parse.45) |
| `Test_Captures_Following_Words_False` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.46 | optional-value option never consumes the following word (llr_8_parse.46) |
| `Test_Consistent_Value_Surface` | llr_12_help.19 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_12_help.19 llr_8_parse.46 | max>1 without delimiters rejected (llr_8_parse.46) + Required with hint rejected (llr_12_help.19) |
| `Test_Add_Option_Rejects_Inconsistent_Surface` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.45 | declaration precondition of the dedicated optional-value declaration (llr_8_parse.45) |
| `Test_AC10_Declaration_Preconditions` | llr_12_help.19 llr_8_parse.17 llr_8_parse.18 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_12_help.19 llr_8_parse.17 llr_8_parse.45 llr_8_parse.46 | delimiter/max rules (llr_8_parse.17/.46) + implicit list (llr_8_parse.45) + Required with hint (llr_12_help.19) |
| `Test_Spelling_Shape_Declarations` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 llr_8_parse.42 llr_8_parse.43 llr_8_parse.44 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.42 | same-command conflicting spellings whatever their shape (llr_8_parse.42) |
| `Test_Spelling_Shape_Nearest_Declaration_Decides` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.39 llr_8_parse.41 | nearest visible declaration decides the shape (llr_8_parse.39/.41) |
| `Test_Make_Option_No_Value_Fields` | llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | `none:` | AST record-constructor state is not a behaviour stated by a test-verified LLR |
| `Test_Def_Option_Optional_Value` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | `none:` | flat-parser Option_Def state/equality is not a behaviour stated by a test-verified LLR |
| `Test_Parser_Bare_Long_Does_Not_Consume` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.46 | bare optional-value occurrence never consumes the next word (llr_8_parse.46) |
| `Test_Parser_Attached_Forms` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.45 | attached forms --color=never/-cnever/-c=never/-c= (llr_8_parse.45) |
| `Test_Parser_Short_Cluster` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.45 llr_8_parse.46 | attached form (llr_8_parse.45) + bare occurrence (llr_8_parse.46) |
| `Test_Parser_Same_Element_Rule` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.46 | a separate word is not the value of the optional-value option (llr_8_parse.46) |
| `Test_AC1_Bare_Occurrence_Binds_Implicit` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.46 | implicit values bound on a bare occurrence with CLI value source (llr_8_parse.46) |
| `Test_AC2_Attached_Value` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.45 | attached forms bind a typed value (llr_8_parse.45) |
| `Test_AC3_Absent_Option_Default` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.47 | default applies only when the option is absent from every source (llr_8_parse.47) |
| `Test_AC4_No_Greedy_Capture` | llr_8_parse.26 llr_8_parse.27 llr_8_parse.28 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.26 llr_8_parse.46 | never consume the following word (llr_8_parse.46) + surplus usage error (llr_8_parse.26) |
| `Test_AC5_Short_Clusters` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.45 llr_8_parse.46 | attached (llr_8_parse.45) + bare (llr_8_parse.46) cluster forms |
| `Test_AC6_Empty_Attached_Value` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.45 | attached empty forms --color= and -c= (llr_8_parse.45) |
| `Test_AC7_Occurrence_Policies` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.34 llr_8_parse.47 | occurrence policy applied as for any option (llr_8_parse.47) + Single/Repeatable/Last_Wins (llr_8_parse.34) |
| `Test_AC8_Environment_Is_Always_A_Value` | llr_20_shell.6 llr_20_shell.8 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_20_shell.6 llr_8_parse.47 | env always a value; empty env handling (llr_8_parse.47, llr_20_shell.6) |
| `Test_AC9_Implicit_Value_List` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.18 llr_8_parse.46 | splitting the attached word (llr_8_parse.18) + bare occurrence binds the implicit list and hands the word on (llr_8_parse.46) |
| `Test_AC11_Bare_Occurrence_Satisfies_Required` | llr_8_parse.36 llr_8_parse.37 llr_8_parse.38 llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.37 llr_8_parse.47 | Required applied as for any option; the command line satisfies it (llr_8_parse.47/.37) |
| `Test_AC12_Operand_After_Double_Dash` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.8 llr_8_parse.47 | the -- terminator (llr_8_parse.8) + default after absence (llr_8_parse.47) |
| `Test_Default_Independent_Of_Implicit` | llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 | llr_8_parse.47 | default independent of the implicit values (llr_8_parse.47) |

## `aclida_option_delimiter_tests.adb` — audited 24, kept 1, retagged 20, none 3

| routine | old | new | reason |
|---|---|---|---|
| `Test_Field_Count_And_Empty_Fields` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.18 llr_8_parse.49 | empty fields kept (llr_8_parse.18) + '' splits into one empty value (llr_8_parse.49) |
| `Test_Field_Spans` | llr_8_parse.17 llr_8_parse.18 | `none:` | field-span bookkeeping is not a behaviour stated by a test-verified LLR |
| `Test_Field_Non_ASCII_Delimiter` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.18 | splitting on a declared non-ASCII delimiter (llr_8_parse.18) |
| `Test_Delimiter_Accessors` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.17 | delimiter set / word-capture accessors of the declaration (llr_8_parse.17) |
| `Test_Split_Option_Value` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.18 llr_8_parse.49 | split on every declared character, empty fields kept (llr_8_parse.18) + '' one empty value (llr_8_parse.49) |
| `Test_Captures_Following_Words` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.17 llr_8_parse.31 | word-capture mode (llr_8_parse.17) + capture rules incl. One_Word/optional (llr_8_parse.31) |
| `Test_Consistent_Value_Surface` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.17 | declaration rejection of delimiters with max 1 / Variadic without delimiters (llr_8_parse.17) |
| `Test_Add_Option_Rejects_Inconsistent` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.17 | the same declaration preconditions enforced via Add_Option (llr_8_parse.17) |
| `Test_Def_Delimiters` | llr_8_parse.17 llr_8_parse.18 | `none:` | flat-parser Option_Def state/equality is not a behaviour stated by a test-verified LLR |
| `Test_Parser_Counts_Fields` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.18 llr_8_parse.31 | split fields counted toward arity (llr_8_parse.18) + variadic capture up to max (llr_8_parse.31) |
| `Test_Typed_Generics_Accept_Delimiters` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.17 | delimiter/word-capture declaration in the typed generics (llr_8_parse.17) |
| `Test_AC6_Delimiters_On_Maximum_One_Rejected` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.17 | delimiters with an arity maximum of 1 rejected at declaration (llr_8_parse.17) |
| `Test_Precondition_Message_Names_The_Fix` | llr_8_parse.17 llr_8_parse.18 | `none:` | the precondition exception message text is not stated by a test-verified LLR |
| `Test_AC11_Variadic_Without_Delimiters_Rejected` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.17 | Variadic without delimiters rejected at declaration (llr_8_parse.17) |
| `Test_AC1_Split_On_Every_Delimiter` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.18 | split on every declared character (llr_8_parse.18) |
| `Test_AC2_Attached_Forms_Split` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.18 | attached/separate delimited words split (llr_8_parse.18) |
| `Test_AC3_Empty_Field_Kept` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.48 llr_8_parse.49 | llr_8_parse.18 | empty fields kept as empty values (llr_8_parse.18) |
| `Test_AC4_Split_Values_Count_Toward_Arity` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.18 llr_8_parse.32 | split values counted toward per-occurrence arity (llr_8_parse.18) + arity validation (llr_8_parse.32) |
| `Test_AC5_No_Delimiter_No_Split` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.18 | no declared delimiter means no split (llr_8_parse.18) |
| `Test_AC7_Repeatable_Occurrences_Split` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 | llr_8_parse.18 llr_8_parse.34 | splitting (llr_8_parse.18) + Repeatable append (llr_8_parse.34) |
| `Test_AC8_Each_Field_Converted` | llr_8_parse.17 llr_8_parse.18 | llr_8_parse.18 | each split field converted, env/provider decoded before splitting (llr_8_parse.18) |
| `Test_AC9_One_Word_Hands_On_Next_Word` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.26 llr_8_parse.27 llr_8_parse.28 | llr_8_parse.18 llr_8_parse.26 llr_8_parse.31 | splitting (llr_8_parse.18) + One_Word consumes one word (llr_8_parse.31) + surplus token error (llr_8_parse.26) |
| `Test_AC10_Variadic_Capture` | llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32 | llr_8_parse.18 llr_8_parse.31 llr_8_parse.32 | splitting/counting (llr_8_parse.18) + variadic capture to max (llr_8_parse.31) + arity validation (llr_8_parse.32) |

## `aclida_conflict_resolution_tests.adb` — audited 20, kept 9, retagged 0, none 11

| routine | old | new | reason |
|---|---|---|---|
| `Test_Add_Flag_To_Subcommand` | llr_8_parse.6 | `none:` | per-command registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6 |
| `Test_Add_Option_To_Subcommand` | llr_8_parse.6 | `none:` | per-command registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6 |
| `Test_Add_Typed_Option_To_Subcommand` | llr_8_parse.6 | `none:` | per-command registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6 |
| `Test_Extended_Option_Default_Origin` | llr_8_parse.6 | `none:` | origin bookkeeping is not a behaviour stated by a test-verified LLR |
| `Test_Extended_Option_Set_Origin` | llr_8_parse.6 | `none:` | origin bookkeeping is not a behaviour stated by a test-verified LLR |
| `Test_Context_Get_Local_Option` | llr_8_parse.6 | `none:` | the level accessors verify llr_8_parse.10, whose verification is review |
| `Test_Context_Get_Root_Option` | llr_8_parse.6 | `none:` | the level accessors verify llr_8_parse.10, whose verification is review |
| `Test_Context_Get_Parent_Option` | llr_8_parse.6 | `none:` | the level accessors verify llr_8_parse.10, whose verification is review |
| `Test_Context_Get_Option_Chain` | llr_8_parse.6 | `none:` | the level accessors verify llr_8_parse.10, whose verification is review |
| `Test_Root_Only_Flag_Still_Works` | llr_8_parse.6 | `none:` | registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6 |
| `Test_Root_Only_Option_Still_Works` | llr_8_parse.6 | `none:` | registration success is setup, not the conflict-resolution behaviour of llr_8_parse.6 |

## `aclida_unknown_parameter_tests.adb` — audited 19, kept 14, retagged 0, none 5

| routine | old | new | reason |
|---|---|---|---|
| `Test_Set_Per_Command_Mode` | llr_8_parse.9 | `none:` | the per-command mode is never read back, and llr_8_parse.9 states no per-command mode override |
| `Test_Context_No_Unknown_Parameters_By_Default` | llr_8_parse.9 | `none:` | fresh-context initial state is not a behaviour stated by llr_8_parse.9 |
| `Test_Context_Add_And_Retrieve_Unknown` | llr_8_parse.9 | `none:` | a direct context storage round-trip is not the collector-mode behaviour of llr_8_parse.9 |
| `Test_AST_Empty_Tree_No_Unknowns` | llr_8_parse.9 | `none:` | empty-tree initial state is not a behaviour stated by llr_8_parse.9 |
| `Test_AST_Add_Unknown` | llr_8_parse.9 | `none:` | a direct AST storage round-trip is not the collector-mode behaviour of llr_8_parse.9 |

## `aclida_option_level_binding_tests.adb` — audited 12, kept 0, retagged 12, none 0

| routine | old | new | reason |
|---|---|---|---|
| `Test_AC1_AC9_Distinct_Declarations_Bind_Per_Level` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.39 | distinct declarations bind per level, nearest visible (llr_8_parse.39) |
| `Test_AC2_Inherited_Declaration_Receives_Both` | llr_8_parse.33 llr_8_parse.34 llr_8_parse.35 llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.34 llr_8_parse.35 llr_8_parse.39 | inherited declaration counts twice (llr_8_parse.35) with policy semantics (llr_8_parse.34) bound by level (llr_8_parse.39) |
| `Test_AC3_Own_Level_Wins` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.39 | each level binds its own declaration (llr_8_parse.39) |
| `Test_AC4_Nearest_Ancestor_Wins` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.39 | the nearest visible ancestor declaration wins (llr_8_parse.39) |
| `Test_AC5_Short_Spellings` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.39 | short spellings bind by level (llr_8_parse.39) |
| `Test_AC6_Non_Inheritable_Not_Visible_Below` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.39 llr_8_parse.40 | ancestor visible only when inheritable (llr_8_parse.39) + out-of-scope unknown-option error (llr_8_parse.40) |
| `Test_AC7_Delimiter_Operand_Never_Bound` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.8 | the -- terminator makes --x an operand (llr_8_parse.8), not a binding/precedence rule |
| `Test_AC10_Option_Before_Its_Subcommand` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.39 llr_8_parse.40 | out-of-scope occurrence under Strict (llr_8_parse.40) + own-level binding (llr_8_parse.39) |
| `Test_AC11_Permissive_And_Collector` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.40 | Permissive ignores / Collector collects out-of-scope occurrences (llr_8_parse.40) |
| `Test_AC12_Sibling_Option_Out_Of_Scope` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.40 | a sibling-only option is out of scope under the three modes (llr_8_parse.40) |
| `Test_AC13_Precedence_Against_Help` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.41 | out-of-scope occurrence reported with unknown-option precedence (llr_8_parse.41) |
| `Test_AC14_Builtins_In_Scope_Everywhere` | llr_8_parse.39 llr_8_parse.40 llr_8_parse.41 | llr_8_parse.41 | built-in --help/-h/--version/-V in scope at every level (llr_8_parse.41) |

## `aclida_radix_literal_tests.adb` — audited 6, kept 0, retagged 6, none 0

| routine | old | new | reason |
|---|---|---|---|
| `Test_AC1_AC3_Modular_Forms` | llr_9_val.18 llr_9_val.19 llr_9_val.20 llr_9_val.21 | llr_9_val.18 llr_9_val.20 | command-line literal forms bind (llr_9_val.18); out-of-range 0x1_0000_0000 rejected (llr_9_val.20) |
| `Test_AC4_AC6_Rejections` | llr_9_val.18 llr_9_val.19 llr_9_val.20 llr_9_val.21 | llr_9_val.18 llr_9_val.20 | literal forms accepted (llr_9_val.18); range/malformed rejection (llr_9_val.20) |
| `Test_AC7_Surrounding_Spaces` | llr_9_val.18 llr_9_val.19 llr_9_val.20 llr_9_val.21 | llr_9_val.18 | leading/trailing spaces ignored by the literal conversion (llr_9_val.18) |
| `Test_AC8_Environment_And_Provider` | llr_9_val.18 llr_9_val.19 llr_9_val.20 llr_9_val.21 | llr_9_val.19 | the radix rule applies to environment and provider sources (llr_9_val.19) |
| `Test_AC9_Full_Modular_64` | llr_9_val.18 llr_9_val.19 llr_9_val.20 llr_9_val.21 | llr_9_val.18 | 0xFFFF_FFFF_FFFF_FFFF accepted for mod 2**64 (llr_9_val.18) |
| `Test_AC10_Help_Stays_Decimal` | llr_9_val.18 llr_9_val.19 llr_9_val.20 llr_9_val.21 | llr_9_val.21 | ranges and defaults rendered in decimal (llr_9_val.21) |

## Totals

- routines audited: **192**
- kept: **37**
- retagged: **126**
- `none:`: **29**

(The per-file tables above reflect the first pass; the four tags changed by the
Terra follow-up are listed in the *Follow-up (Terra review)* section.)

## Review findings

| finding | applied |
|---|---|
| F-001 | The four `Test_Make_*` / `Test_Nodes_Equal` / `Test_Def_Max_Values` / `Test_Def_Delimiters` / `Test_Def_Option_Optional_Value` / `Test_Make_Option_No_Value_Fields` AST/parser-plumbing tests carried the whole `llr_8_parse.29/30/31/32` (or `.45/46/47`) cluster. They assert record fields/defaults, not a behaviour any statement states → `none:`. |
| F-002 | The `Test_Context_*` level accessors of conflict resolution verify `llr_8_parse.10`, whose `verification` is **review** (not `test`). They cannot carry `llr_8_parse.6` → `none:`. |
| F-003 | The per-command registration/origin tests (`Test_Add_*_To_Subcommand`, `Test_Extended_Option_*Origin`, `Test_Root_Only_*`) only exercise setup under `llr_8_parse.6` → `none:`. |
| F-004 | `Test_Req_AC7_Help_Wins` and `Test_AC11_Help_Wins_Over_Repeat` assert that `--help` short-circuits required/repeat validation. No test-verified LLR states that precedence → `none:` (requirement gap, see suspicious). |
| F-005 | `Test_Set_Per_Command_Mode` and the Context/AST `Unknown_Parameter` storage tests only touch initial/round-trip storage; the collector-mode storage behaviour is already verified through the parser Collector tests → `none:`. |
| F-006 | Broad family banners were narrowed to the statement actually asserted, e.g. `Test_Req_AC1..AC4` → `llr_8_parse.37`, `Test_Req_AC5/AC6/AC10` → `.38`, `Test_Req_AC12` → `.36`; the whole occurrence file → `.33` for declaration, `.34` for policy semantics, `.35` for counting, `.12` for flags; the radex file `.18` acceptance / `.20` rejection / `.19` sources / `.21` decimal help. |
| F-007 | `Test_AC8_Positional_Arity_Unchanged` verifies the **positional** declared arity (`llr_8_parse.16`), not option arity → retagged `.16`. |
| F-008 | `Test_AC7_Delimiter_Operand_Never_Bound` verifies the `--` terminator (`llr_8_parse.8`), not level binding → retagged `.8`. |
| F-009 | `.27` / `.28` were dropped from the F routines that cited them (surplus empty, optional-value capture, One_Word handling); they remain covered outside group F (`aclida_parse_diagnostics_tests`, `aclida_delimiter_dispatch_tests`). |

## Newly uncovered statements

**None.** `gmake trace-check` reports exactly the 11 `E-TRACE-UNCOVERED`
statements that were already uncovered at `bf625a8`:

`llr_3_hooks.7`, `llr_6_execution_context_narrow.4`, `.11`, `llr_7_exit_codes.12`,
`llr_8_parse.15`, `llr_17_env.12`, `.13`, `.16`, `.25`, `llr_20_shell.32`,
`llr_21_command_ir_json_dump.10`.

The statements group F stopped citing (`.27`, `.28`, `.10` via the accessors,
`.19`'s rendering clauses) all stay covered by other test files or by the kept
routines of the same file; no statement lost its last test evidence.

## Suspicious routines (findings, no tag change possible)

- `Test_Set_Per_Command_Mode` (`aclida_unknown_parameter_tests`) — asserts only
  that the **root** mode is unchanged after a per-command setter call; it never
  reads back the sub-command mode, so it passes even if the per-command setter
  were a no-op. A real test must run `app sub` and observe the sub-level mode.
- `Test_Req_AC7_Help_Wins` (`aclida_option_arity_tests`) and
  `Test_AC11_Help_Wins_Over_Repeat` (`aclida_occurrence_policy_tests`) — the
  behaviour is real (ADR-0029 §"Occurrence checks" and the run pipeline) but no
  test-verified LLR states the precedence of `--help` over required/repeated
  checks. Either an LLR must be added or the tests stay untagged.
- `Test_Precondition_Message_Names_The_Fix` (`aclida_option_delimiter_tests`) —
  asserts an exact exception message string; no LLR states the message text
  (the rejection itself is covered by `Test_AC6_*` / `Test_AC11_*`).
- `Test_AC2_Minimum_Zero_Arity_Rejected` (`aclida_option_arity_tests`) — the
  `Optional` / `Any_Count` / `At_Most` "does not compile" clause of
  `llr_8_parse.30` cannot be exercised at run time; the routine covers only the
  run-time type predicate (the comment in the test says so).
- The conflict-resolution and unknown-parameter suites contain many
  `Assert (True, ...)` registration/`Assert_Ok`-style routines; those that only
  prove "the call did not raise" are now `none:` (see F-001..F-005).

## Gate

1. `cd libs/cli/tests && alr build` — **Success** (zero errors).
2. `gmake test` — exit 0. cli **2067** run / 2067 successful / 0 failed
   assertions / 0 unexpected errors (identical to `bf625a8`); docgen 311,
   style 182, reflow 87, common 90, aclida_terminal 28, all 0 failures.
3. `gmake trace-check` — `52 file(s): 11 error(s), 0 warning(s)`, all
   `E-TRACE-UNCOVERED`, on exactly the 11 statements of `bf625a8`. No
   `E-TRACE-METHOD`, no new uncovered id.
4. No file outside group F was touched; `requirements/` was not written;
   `gmake signoff` / `signoffs.yaml` were not run or written; no merge, rebase or
   push.

## Commit

Code re-tag commit: `d24cb099a7fd7594f660ed4756ccb35c20034bbb`
(`refactor: retag R2c group F option/parsing test routines`).
This report is committed separately.

## Follow-up (Terra review)

Terra re-sampled 36 group-F routines and found 2 over-broad tags (see
`R2c-F-review.json`). Both findings, plus 2 further accessor-only routines found
while re-sweeping, are fixed. Only `--@covers` lines changed.

Sweep: every group-F routine that does **not** run a parse / lexer / completion
engine / `Root.Run` / splitter / conversion was re-read. Any that cited a
statement whose text describes that runtime behaviour was retagged.

| file | routine | old | new | reason |
|---|---|---|---|---|
| `aclida_optional_value_tests` | `Test_Captures_Following_Words_False` | `llr_8_parse.46` | `none:` | queries only the `Args.Captures_Following_Words` declaration property; no bare optional-value occurrence is parsed |
| `aclida_option_delimiter_tests` | `Test_Captures_Following_Words` | `llr_8_parse.17 llr_8_parse.31` | `llr_8_parse.17` | declaration word-capture property/state; no parse and no one-word handoff |
| `aclida_occurrence_policy_tests` | `Test_Is_Repeatable_Follows_Policy` | `llr_20_shell.28 llr_8_parse.33` | `llr_8_parse.33` | reads the `Is_Repeatable` property; never runs the completion engine that `.28` describes |
| `aclida_option_arity_tests` | `Test_Is_Required_Follows_Declaration` | `llr_8_parse.31 llr_8_parse.36` | `llr_8_parse.36` | reads `Is_Required`; arity-never-mandatory is a declaration property, not a `Run` behaviour |

Accessor-only routines were **kept** on a declaration tag where the cited
statement literally states the clause the routine checks: factory-default arity
(`.29`), positional-only optional arity (`llr_8_parse.16`), `Option_Arity`
(`.30`), Required declaration precondition (`.36`), default-hint precondition
(`llr_12_help.19`), occurrence-policy declaration/effective resolution (`.33`),
delimiter declaration and its declaration-time rejections (`.17`), the
optional-value declaration and its declaration-time rejections (`.45`/`.46`),
the conflict-strategy API (`.6`), the unknown-parameter mode API (`.9`), and
decimal help rendering (`llr_9_val.21`).

### Newly uncovered after the follow-up

**None.** `llr_8_parse.46` stays covered by the parse/`Run` optional-value
tests (`Test_Parser_Bare_Long_Does_Not_Consume`, `Test_Parser_Same_Element_Rule`,
`Test_AC1_Bare_Occurrence_Binds_Implicit`, `Test_AC4_No_Greedy_Capture`,
`Test_AC9_Implicit_Value_List`); `llr_20_shell.28` by the four completion tests
plus `aclida_completion_tests` / `aclida_completion_runtime_tests`;
`llr_8_parse.31` and `.33` by many other routines.

### Gate (follow-up)

- `cd libs/cli/tests && alr build` — Success, zero errors.
- `gmake test` — exit 0: cli **2067 run / 2067 ok / 0 failed / 0 unexpected**
  (unchanged); docgen 311, style 182, reflow 87, common 90, aclida_terminal 28,
  all 0 failures.
- `gmake trace-check` — `52 file(s): 11 error(s), 0 warning(s)`, the same 11
  `E-TRACE-UNCOVERED` statements as `bf625a8`; no new uncovered id, no
  `E-TRACE-METHOD`.

Final group totals: audited **192**, kept **37**, retagged **126**, `none:` **29**.
