# R2b Group A report — per-routine `--@covers` narrowing (lexer / parser / AST / POSIX / command)

Worker: codeur-pi. Worktree `~/.paseo/worktrees/17iq30tk/track2-r2b-a`, branch
`track2/r2b-a`, from `track2/r2-retag` @ `562528f`.

Packet: `workflow/track2-review-campaign/R2-packet.md` (rules 1–5).
Human decision **A35** applied: for every routine the tag is the narrowest
test-verified LLR the routine actually asserts, or `none:` with the specific
review-verified statement it exercises. No banner `--@covers` dependence
remains in these files.

## Commits

- `8383060` — `test(cli): narrow group A --@covers tags to the statement each routine verifies`
- report commit on top (this file)

## Census — before (`562528f`) → after, my 6 files

| file | routines | banner/inherited before | TAG-GAP before | routine-level before | none after | routine-level after |
|---|---:|---:|---:|---:|---:|---:|
| `aclida_cli_parsing_lexer_tests.adb` | 67 | 59 | 0 | 8 | 10 | 57 |
| `aclida_cli_parsing_parser_tests.adb` | 57 | 43 | 0 | 14 | 34 | 23 |
| `aclida_posix_compliance_tests.adb` | 51 | 0 | 51 | 0 | 1 | 50 |
| `aclida_command_tests.adb` | 42 | 42 | 0 | 0 | 30 | 12 |
| `aclida_arity_tests.adb` | 43 | 38 | 0 | 5 | 1 | 42 |
| `aclida_arguments_tests.adb` | 11 | 8 | 0 | 3 | 4 | 7 |
| **total** | **271** | **190** | **51** | **30** | **80** | **191** |

Inherited/banner dependence: **190 → 0**. TAG-GAP routines: **51 → 0**.
The 80 `none:` tags all carry a specific reason (grouped at the end).

## LLRs gained / lost (across the whole `libs/cli` test suite)

- ~~Gained routine-level evidence: `llr_8_parse.19`~~ — **corrected in R2c (review
  finding A35-003)**: nothing was gained. `562528f` already tagged `llr_8_parse.19` at
  routine level on the three polymorphism routines (`Test_Polymorphic_Argument_Storage`,
  `Test_Argument_Kind_Identification`, `Test_Uniform_Handling`). R2b kept those tags
  and removed the unrelated inherited ones, so `llr_8_parse.19` is still covered by
  those three routines. For the same reason the figures "52 → 51" and "214 → 215"
  below are unsupported: they counted this non-gain.
- **Lost all test evidence: 0.** `gmake trace-check` is `0 error(s), 0 warning(s)`.
- LLRs reached only by inherited tags: ~~52 → 51~~ (see correction above).
  Test-verified LLRs reached at routine level: ~~214 → 215~~ (see correction above).
  LLRs reached by no cli tag: **131 → 131** (unchanged).

> **R2c note.** The per-routine tables below record the R2b state. Several of their
> justifications were wrong, for example "asserts short/long-option token kinds" on
> quoted-word, whitespace and success-only routines; `llr_8_parse.21` given as the
> space-separated-value statement, which is actually `llr_8_parse.24`; and
> `llr_8_parse.7` on routines with no competing positional. Section **R2c** at the
> end supersedes them.

## Tags per routine

### lexer — `aclida_cli_parsing_lexer_tests.adb`

| routine | old tag | new tag | justification |
|---|---|---|---|
| `Test_Single_Positional_Argument` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: positional-argument tokenization is llr_8_parse.2, review-verified` | positional-argument tokenization is llr_8_parse.2, review-verified |
| `Test_Multiple_Positional_Arguments` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: positional-argument tokenization is llr_8_parse.2, review-verified` | positional-argument tokenization is llr_8_parse.2, review-verified |
| `Test_Positional_With_Special_Chars` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: positional-argument tokenization is llr_8_parse.2, review-verified` | positional-argument tokenization is llr_8_parse.2, review-verified |
| `Test_Single_Short_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Multiple_Short_Options` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Combined_Short_Options` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Short_Option_Cluster_Digits` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Short_Option_With_Equals_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Single_Long_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_With_Equals_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_With_Empty_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Multiple_Long_Options` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Options_With_Positional_Args` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Complex_Command_Line` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Delimiter_Forces_Positional` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Stdio_Marker` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: the '-' stdio marker token has no test-verified requirement` | the '-' stdio marker token has no test-verified requirement |
| `Test_Options_After_Delimiter` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Variadic_Separator_Simple` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Separator_With_Args` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Separator_With_Options` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Separator_Multiple` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Separator_At_End` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Separator_Does_Not_Force_Positional` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Double_Quoted_Argument` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Single_Quoted_Argument` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Quoted_With_Spaces` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Escaped_Characters` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Empty_Input` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Whitespace_Only` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Multiple_Spaces` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_With_Hyphens` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_With_Underscores` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Non_ASCII_Letter` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Tokenize_Args` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Tokenize_Args_Non_ASCII` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Leveled_Empty_Element_Is_Argument` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.48` | asserts the empty element/value is bound as a value (.48) |
| `Test_Leveled_Short_Option_Equals_Stripped` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Leveled_Short_Option_Last_In_Cluster` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_Numeric_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_Letter_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_Flag_Then_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_Multi_Flag_Then_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_All_Flags` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_Missing_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Option_Aware_No_Defs_Fallback` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Question_Mark_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Question_Mark_Combined` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Question_Mark_With_Defs` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_At_Sign_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Plus_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Hash_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Exclamation_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Equals_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Combined_Special_Chars` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Special_Char_With_Value` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Regression_Lowercase_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Regression_Uppercase_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Regression_Digit_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Regression_Mixed_Options` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Double_Dash_Not_Short_Option` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Semicolon_Not_Valid` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Colon_Not_Valid` | `llr_8_parse.45 llr_8_parse.46 llr_8_parse.47 llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Capacity_Overflow_Is_Error` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Short_Cluster_No_Exception` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Leveled_Equals_Is_Option` | `llr_8_parse.22` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Quoted_Empty_Word_Is_Argument` | `llr_8_parse.1 llr_8_parse.48` | `llr_8_parse.1 llr_8_parse.48` | asserts short/long-option token kinds |
| `Test_Quoted_Fragment_In_Word` | `llr_8_parse.1` | `llr_8_parse.1` | asserts short/long-option token kinds |

### parser — `aclida_cli_parsing_parser_tests.adb`

| routine | old tag | new tag | justification |
|---|---|---|---|
| `Test_Single_Positional` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Multiple_Positionals` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Empty_Input` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Short_Flag` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Short_Option_With_Value` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Multiple_Short_Flags` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Combined_Short_Flags` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Builtin_Help_Version_Bundle` | `llr_8_parse.48 llr_8_parse.49` | `none: built-in -h/-V flag bundling; llr_1_cmd.12 is review-verified` | built-in -h/-V flag bundling; llr_1_cmd.12 is review-verified |
| `Test_Long_Flag` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Long_Option_With_Equals` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Multiple_Long_Options` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Mixed_Options_And_Args` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Complex_Command` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Delimiter_Forces_Positional` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Stdio_Marker` | `llr_8_parse.48 llr_8_parse.49` | `none: the '-' stdio marker token has no test-verified requirement` | the '-' stdio marker token has no test-verified requirement |
| `Test_Options_After_Delimiter` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Variadic_Separator_In_Tree` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Has_Variadic_Sep_Flag` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Multiple_Variadic_Separators` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Sep_Then_Options` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Variadic_Option_Before_Sep` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.31` | asserts variadic option consumption bounded by the arity (.31) |
| `Test_Variadic_Option_Sep_Then_Option` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.31` | asserts variadic option consumption bounded by the arity (.31) |
| `Test_Parse_String_Simple` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Parse_String_Complex` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Valid_Options` | `llr_8_parse.48 llr_8_parse.49` | `none: generic parse-tree construction is not cited by a test-verified LLR` | generic parse-tree construction is not cited by a test-verified LLR |
| `Test_Unknown_Option_Error` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.40` | asserts unknown-option handling under the mode (.40) |
| `Test_Missing_Value_Error` | `llr_8_parse.48 llr_8_parse.49` | `none: missing required value; llr_8_parse.21 (space-separated value) is review-verified` | missing required value; llr_8_parse.21 (space-separated value) is review-verified |
| `Test_Space_Separated_Long_Option` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Space_Separated_Short_Option` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Space_Separated_Multiple_Options` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Mixed_Equals_And_Space_Syntax` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Space_Sep_Option_Followed_By_Option` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Space_Sep_Option_At_End` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Space_Sep_Option_Before_Delimiter` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Space_Sep_Option_Before_Variadic_Sep` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.23 (the ++ variadic separator) is review-verified` | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| `Test_Space_Sep_With_Positional_Args` | `llr_8_parse.48 llr_8_parse.49` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | llr_8_parse.21 (space-separated option values) is review-verified |
| `Test_Has_Option_Query` | `llr_8_parse.48 llr_8_parse.49` | `none: AST query helpers are not cited by a test-verified LLR` | AST query helpers are not cited by a test-verified LLR |
| `Test_Get_Option_Value_Query` | `llr_8_parse.48 llr_8_parse.49` | `none: AST query helpers are not cited by a test-verified LLR` | AST query helpers are not cited by a test-verified LLR |
| `Test_Has_Flag_Query` | `llr_8_parse.48 llr_8_parse.49` | `none: AST query helpers are not cited by a test-verified LLR` | AST query helpers are not cited by a test-verified LLR |
| `Test_Get_Argument_Query` | `llr_8_parse.48 llr_8_parse.49` | `none: AST query helpers are not cited by a test-verified LLR` | AST query helpers are not cited by a test-verified LLR |
| `Test_Variadic_Option_Multiple_Values` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.31` | asserts variadic option consumption bounded by the arity (.31) |
| `Test_Variadic_Option_Followed_By_Flag` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.31` | asserts variadic option consumption bounded by the arity (.31) |
| `Test_Variadic_Option_Followed_By_Positional` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.31 llr_8_parse.8` | asserts variadic option consumption bounded by the arity (.31) |
| `Test_Make_Option_Empty_Value_Has_Value` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.48` | asserts the empty element/value is bound as a value (.48) |
| `Test_Long_Option_Equals_Empty_Has_Value` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.48` | asserts the empty element/value is bound as a value (.48) |
| `Test_Required_Value_Takes_Empty_Argument` | `llr_8_parse.48 llr_8_parse.49` | `llr_8_parse.48 llr_8_parse.49` | asserts the empty element/value is bound as a value (.48) |
| `Test_Six_Hundred_Positionals_Succeed` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Parser_Capacity_Overflow_Is_Error` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Collector_Capacity_Overflow_Is_Error` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Exactly_Max_Nodes_Succeeds` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Max_Nodes_Plus_One_Errors_Through_Both` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Collector_At_Capacity_Succeeds` | `llr_8_parse.50` | `llr_8_parse.50` | asserts a capacity overflow is a checked usage error (.50) |
| `Test_Flag_Attached_Value_Long_Is_Error` | `llr_8_parse.51` | `llr_8_parse.51` | asserts an attached value on a flag is a usage error (.51) |
| `Test_Flag_Attached_Value_Short_Is_Error` | `llr_8_parse.51` | `llr_8_parse.51` | asserts an attached value on a flag is a usage error (.51) |
| `Test_Value_Option_Attached_Value_Still_Succeeds` | `llr_8_parse.51` | `llr_8_parse.51` | asserts an attached value on a flag is a usage error (.51) |
| `Test_Exact_No_Prefix_Beats_Negation` | `llr_8_parse.12` | `llr_8_parse.12` | asserts negatable-flag / occurrence-count semantics (.12) |
| `Test_No_Prefix_Still_Negates_Counterpart` | `llr_8_parse.12` | `llr_8_parse.12` | asserts negatable-flag / occurrence-count semantics (.12) |

### posix (TAG-GAP) — `aclida_posix_compliance_tests.adb`

| routine | old tag | new tag | justification |
|---|---|---|---|
| `Test_Short_Option_Separated_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Short_Option_Attached_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Short_Option_Negative_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Short_Option_Attached_Negative` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Short_Option_Negative_Float_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Bundled_Flags` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Bundled_With_Attached_Value` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Bundled_With_Separated_Value` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Separate_Then_Bundled` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Separated_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Equals_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Negative_Float` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Equals_Negative` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Empty_Value` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.48` | asserts the empty element/value is bound as a value (.48) |
| `Test_Long_Option_Prefix_Match` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Ambiguous_Prefix` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Unique_Prefix` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Exact_Match_Precedence` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Numeric_Option_With_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Numeric_Option_Attached_Arg` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Numeric_Option_Negative_Value` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Numeric_Bundled_Flags` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Double_Dash_Forces_Positional` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Double_Dash_Mid_Command` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Double_Dash_Alone` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Double_Dash_With_Long_Options` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Strict_Order_Consumes_Next` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Strict_Order_Option_As_Value` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Strict_Order_Mixed` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Multiple_Values_For_Option` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Option_Multiple_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Unknown_Short_Option` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Unknown_Long_Option` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Missing_Required_Argument` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Long_Missing_Required_Argument` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Empty_String_Argument` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.48` | asserts the empty element/value is bound as a value (.48) |
| `Test_Argument_With_Equals` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Argument_With_Spaces` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Dash_Prefixed_Argument` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.8` | asserts -- terminates option/command processing (.8) |
| `Test_Single_Dash_Stdio` | `none: TAG-GAP, no requirement cited by the legacy test` | `none: the '-' stdio marker token has no test-verified requirement` | the '-' stdio marker token has no test-verified requirement |
| `Test_Value_With_Quotes` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Unicode_In_Values` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Git_Style_Command` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Find_Style_Command` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Tar_Style_Combined` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Curl_Style_Headers` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Optional_Argument_Present` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Optional_Argument_Absent` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Partial_Match_Badger_Bat` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |
| `Test_Argparse_Numeric_Options` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.22` | asserts the short-option character set 33-126 minus -, :, ; (.22) |
| `Test_Options_With_Choices` | `none: TAG-GAP, no requirement cited by the legacy test` | `llr_8_parse.1` | asserts short/long-option token kinds |

### command_tests — `aclida_command_tests.adb`

| routine | old tag | new tag | justification |
|---|---|---|---|
| `Test_Make_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: command construction; llr_1_cmd.1 is review-verified` | command construction; llr_1_cmd.1 is review-verified |
| `Test_Make_Root_Command` | `llr_8_parse.7 llr_8_parse.8` | `llr_1_cmd.11` | asserts the root command type (.11) |
| `Test_Command_Accessors` | `llr_8_parse.7 llr_8_parse.8` | `none: accessors are not cited by a test-verified LLR` | accessors are not cited by a test-verified LLR |
| `Test_Command_Aliases` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.2 (command aliases) is review-verified` | llr_1_cmd.2 (command aliases) is review-verified |
| `Test_Matches_Name_With_Aliases` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.2 is review-verified` | llr_1_cmd.2 is review-verified |
| `Test_Case_Insensitive_Matching` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.2 is review-verified` | llr_1_cmd.2 is review-verified |
| `Test_Create_Registry` | `llr_8_parse.7 llr_8_parse.8` | `none: registry construction is not cited by a test-verified LLR` | registry construction is not cited by a test-verified LLR |
| `Test_Add_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: registry construction is not cited by a test-verified LLR` | registry construction is not cited by a test-verified LLR |
| `Test_Get_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: registry access is not cited by a test-verified LLR` | registry access is not cited by a test-verified LLR |
| `Test_Root_Command_Detection` | `llr_8_parse.7 llr_8_parse.8` | `llr_1_cmd.11` | asserts the root command type (.11) |
| `Test_Add_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.1 (command hierarchy) is review-verified` | llr_1_cmd.1 (command hierarchy) is review-verified |
| `Test_Nested_Subcommands_2_Levels` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_8_parse.25 (nested sub-commands) is review-verified` | llr_8_parse.25 (nested sub-commands) is review-verified |
| `Test_Nested_Subcommands_3_Levels` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_8_parse.25 is review-verified` | llr_8_parse.25 is review-verified |
| `Test_Parent_Child_Relationships` | `llr_8_parse.7 llr_8_parse.8` | `none: registry structure is not cited by a test-verified LLR` | registry structure is not cited by a test-verified LLR |
| `Test_Find_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `none: registry navigation is not cited by a test-verified LLR` | registry navigation is not cited by a test-verified LLR |
| `Test_Find_Subcommand_By_Alias` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.2 (command aliases) is review-verified` | llr_1_cmd.2 (command aliases) is review-verified |
| `Test_Find_Unknown_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `none: registry navigation is not cited by a test-verified LLR` | registry navigation is not cited by a test-verified LLR |
| `Test_Get_Parent_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: registry navigation is not cited by a test-verified LLR` | registry navigation is not cited by a test-verified LLR |
| `Test_Resolve_Root_Only` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_8_parse.25 (command resolution) is review-verified` | llr_8_parse.25 (command resolution) is review-verified |
| `Test_Resolve_One_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Resolve_Nested_Subcommands` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Resolve_Unknown_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_8_parse.25 is review-verified` | llr_8_parse.25 is review-verified |
| `Test_Resolve_With_Remaining_Args` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Resolve_Explicit_Root` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Resolve_From_Parse_Tree` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Resolve_Mixed_Commands_Args` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Resolve_No_Root_Error` | `llr_8_parse.7 llr_8_parse.8` | `none: registry precondition check is not cited by a test-verified LLR` | registry precondition check is not cited by a test-verified LLR |
| `Test_Circular_Dependency_Detection` | `llr_8_parse.7 llr_8_parse.8` | `none: cycle detection is not cited by a test-verified LLR` | cycle detection is not cited by a test-verified LLR |
| `Test_Default_Mode_Is_Normal` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6/.7 (command modes) are review-verified` | llr_1_cmd.6/.7 (command modes) are review-verified |
| `Test_Make_Direct_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6 (direct mode) is review-verified` | llr_1_cmd.6 (direct mode) is review-verified |
| `Test_Make_Hybrid_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.7 (hybrid mode) is review-verified` | llr_1_cmd.7 (hybrid mode) is review-verified |
| `Test_Set_Mode` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6/.7 are review-verified` | llr_1_cmd.6/.7 are review-verified |
| `Test_Set_Direct_Mode` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6 is review-verified` | llr_1_cmd.6 is review-verified |
| `Test_Set_Hybrid_Mode` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.7 is review-verified` | llr_1_cmd.7 is review-verified |
| `Test_Direct_Mode_Skips_Resolution` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6 (direct mode) is review-verified` | llr_1_cmd.6 (direct mode) is review-verified |
| `Test_Direct_Mode_Ignores_Subcommands` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6 is review-verified` | llr_1_cmd.6 is review-verified |
| `Test_Direct_Mode_In_Nested_Command` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.6 is review-verified` | llr_1_cmd.6 is review-verified |
| `Test_Hybrid_Mode_Matches_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Hybrid_Mode_Positional_Fallback` | `llr_8_parse.7 llr_8_parse.8` | `none: llr_1_cmd.7 (hybrid mode) is review-verified` | llr_1_cmd.7 (hybrid mode) is review-verified |
| `Test_Hybrid_Mode_Mixed_Resolution` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Subcommand_Priority` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |
| `Test_Ambiguous_Name_As_Subcommand` | `llr_8_parse.7 llr_8_parse.8` | `llr_8_parse.7` | asserts a sub-command word beats positional binding (.7) |

### arity — `aclida_arity_tests.adb`

| routine | old tag | new tag | justification |
|---|---|---|---|
| `Test_Exactly_Constructor` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Least_Constructor` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Most_Constructor` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Range_Constructor` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Convenience_Constructors` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Exactly_Match` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Exactly_Too_Few` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Exactly_Too_Many` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Exactly_One` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Least_Minimum` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Least_Above_Min` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Least_Below_Min` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Least_One` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Most_Maximum` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Most_Below_Max` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Most_Zero` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_At_Most_Exceeded` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Range_Within` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Range_At_Min` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Range_At_Max` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Range_Below` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Range_Above` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Minimum_Required` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Maximum_Allowed` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Describe_Arity` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Satisfies_Arity` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Comma_Delimiter` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Colon_Delimiter` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Semicolon_Delimiter` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Pipe_Delimiter` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Custom_Delimiter` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_No_Delimiter` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Empty_Segments` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Empty_Input` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.18` | asserts splitting on every declared delimiter, empty fields kept (.18) |
| `Test_Parse_And_Validate_Success` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16 llr_8_parse.18` | asserts the declared Arity constructor/validation (.16) |
| `Test_Parse_And_Validate_Failure` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16 llr_8_parse.18` | asserts the declared Arity constructor/validation (.16) |
| `Test_Value_List_Validation` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.16` | asserts the declared Arity constructor/validation (.16) |
| `Test_Integration_With_Validation` | `llr_8_parse.16 llr_8_parse.17 llr_8_parse.18 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `none: the arity/validation-result bridge is not cited by a test-verified LLR` | the arity/validation-result bridge is not cited by a test-verified LLR |
| `Test_Option_Arity_Inherited_Constructors` | `llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.30` | asserts the Option_Arity type and its min>=1 predicate (.30) |
| `Test_Option_Arity_Inherited_Queries` | `llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.30` | asserts the Option_Arity type and its min>=1 predicate (.30) |
| `Test_Option_Arity_Predicate_Rejects_Minimum_Zero` | `llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.30` | asserts the Option_Arity type and its min>=1 predicate (.30) |
| `Test_Option_Arity_Positional_Arity_Unchanged` | `llr_8_parse.16 llr_8_parse.29 llr_8_parse.30 llr_8_parse.31 llr_8_parse.32` | `llr_8_parse.30` | asserts the Option_Arity type and its min>=1 predicate (.30) |
| `Test_Word_Capture_Mode_Literals` | `llr_8_parse.17 llr_8_parse.18` | `llr_8_parse.17` | asserts the One_Word/Variadic word-capture mode (.17) |

### arguments — `aclida_arguments_tests.adb`

| routine | old tag | new tag | justification |
|---|---|---|---|
| `Test_Group_Support` | `llr_8_parse.19` | `none: Set_Group_ID/Get_Group_ID have no test-verified requirement (FUNC-ENV-012 Group_ID part dropped, ADR-0033)` | Set_Group_ID/Get_Group_ID have no test-verified requirement (FUNC-ENV-012 Group_ID part dropped, ADR-0033) |
| `Test_Get_Values` | `llr_8_parse.19` | `none: the positional value-vector accessor is not cited by a test-verified LLR` | the positional value-vector accessor is not cited by a test-verified LLR |
| `Test_Get_Flag_Count` | `llr_8_parse.19` | `llr_8_parse.12` | asserts negatable-flag / occurrence-count semantics (.12) |
| `Test_Get_Default_Value` | `llr_9_val.8 llr_9_val.9` | `llr_9_val.8` | asserts the declared default value (.8) |
| `Test_Set_Flag_Value` | `llr_8_parse.19` | `none: the Set_Flag_Value state accessor is not cited by a test-verified LLR` | the Set_Flag_Value state accessor is not cited by a test-verified LLR |
| `Test_Is_Set` | `llr_8_parse.19` | `none: the Is_Set state accessor is not cited by a test-verified LLR` | the Is_Set state accessor is not cited by a test-verified LLR |
| `Test_Default_Value_As_String` | `llr_9_val.8 llr_9_val.9` | `llr_9_val.9` | asserts the default value is rendered as a string (.9) |
| `Test_Flag_Occurrence_Counting` | `llr_8_parse.12` | `llr_8_parse.12` | asserts negatable-flag / occurrence-count semantics (.12) |
| `Test_Polymorphic_Argument_Storage` | `llr_8_parse.19` | `llr_8_parse.19` | asserts the polymorphic argument hierarchy (.19) |
| `Test_Argument_Kind_Identification` | `llr_8_parse.19` | `llr_8_parse.19` | asserts the polymorphic argument hierarchy (.19) |
| `Test_Uniform_Handling` | `llr_8_parse.19` | `llr_8_parse.19` | asserts the polymorphic argument hierarchy (.19) |

## `none:` reasons (after), grouped

| count | reason |
|---:|---|
| 15 | generic parse-tree construction is not cited by a test-verified LLR |
| 11 | llr_8_parse.23 (the ++ variadic separator) is review-verified |
| 7 | llr_8_parse.21 (space-separated option values) is review-verified |
| 4 | AST query helpers are not cited by a test-verified LLR |
| 3 | positional-argument tokenization is llr_8_parse.2, review-verified |
| 3 | the '-' stdio marker token has no test-verified requirement |
| 3 | registry navigation is not cited by a test-verified LLR |
| 3 | llr_1_cmd.6 is review-verified |
| 2 | llr_1_cmd.2 (command aliases) is review-verified |
| 2 | llr_1_cmd.2 is review-verified |
| 2 | registry construction is not cited by a test-verified LLR |
| 2 | llr_8_parse.25 is review-verified |
| 2 | llr_1_cmd.6 (direct mode) is review-verified |
| 2 | llr_1_cmd.7 (hybrid mode) is review-verified |
| 1 | built-in -h/-V flag bundling; llr_1_cmd.12 is review-verified |
| 1 | missing required value; llr_8_parse.21 (space-separated value) is review-verified |
| 1 | command construction; llr_1_cmd.1 is review-verified |
| 1 | accessors are not cited by a test-verified LLR |
| 1 | registry access is not cited by a test-verified LLR |
| 1 | llr_1_cmd.1 (command hierarchy) is review-verified |
| 1 | llr_8_parse.25 (nested sub-commands) is review-verified |
| 1 | registry structure is not cited by a test-verified LLR |
| 1 | llr_8_parse.25 (command resolution) is review-verified |
| 1 | registry precondition check is not cited by a test-verified LLR |
| 1 | cycle detection is not cited by a test-verified LLR |
| 1 | llr_1_cmd.6/.7 (command modes) are review-verified |
| 1 | llr_1_cmd.6/.7 are review-verified |
| 1 | llr_1_cmd.7 is review-verified |
| 1 | the arity/validation-result bridge is not cited by a test-verified LLR |
| 1 | Set_Group_ID/Get_Group_ID have no test-verified requirement (FUNC-ENV-012 Group_ID part dropped, ADR-0033) |
| 1 | the positional value-vector accessor is not cited by a test-verified LLR |
| 1 | the Set_Flag_Value state accessor is not cited by a test-verified LLR |
| 1 | the Is_Set state accessor is not cited by a test-verified LLR |
| **80** | **total** |

## Routines that look wrong (listed, not fixed — rule 1)

- `aclida_posix_compliance_tests.adb`: `Test_Long_Option_Prefix_Match`,
  `Test_Long_Option_Ambiguous_Prefix`, `Test_Long_Option_Unique_Prefix`,
  `Test_Long_Option_Exact_Match_Precedence` are named for long-option prefix
  matching, but the lexer has no prefix matching and the routines only assert that
  the token stream is produced (their own comments say `TODO: Implement when prefix
  matching is supported`). They are tagged for what they actually assert
  (`llr_8_parse.1`), not for the name.
- `aclida_posix_compliance_tests.adb`: `Test_Bundled_With_Attached_Value`,
  `Test_Strict_Order_Option_As_Value`, `Test_Missing_Required_Argument`,
  `Test_Long_Missing_Required_Argument`, `Test_Optional_Argument_Present`,
  `Test_Optional_Argument_Absent`, `Test_Find_Style_Command`, `Test_Tar_Style_Combined`,
  `Test_Curl_Style_Headers`, `Test_Value_With_Quotes`, `Test_Argument_With_Spaces`,
  `Test_Options_With_Choices` assert only that tokenization succeeds — no token kind
  or count; they prove little beyond `Is_Success`.
- `aclida_command_tests.adb`: `Test_Resolve_No_Root_Error` never calls resolution
  (its comment says the precondition forbids it); it asserts `Has_Root` is False.
- `aclida_arity_tests.adb`: `Test_Integration_With_Validation` exercises the
  arity→validation-result bridge, for which no LLR statement exists.

## Gate results

1. `cd libs/cli/tests && alr build` — **Success**.
2. `gmake test` — all suites green; `libs/cli` **2067 / 2067**, 0 failed assertions,
   0 unexpected errors (identical to `562528f`). Other suites unchanged
   (docgen 311, style 182, reflow 87, common 90, aclida_terminal 28).
3. `gmake trace-check` — **52 file(s): 0 error(s), 0 warning(s)**.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written. Never
merged, rebased or pushed.

## R2c — full re-audit of every Group A routine (human decision A36 / A37)

Worker: Opus (quotidien), same worktree and branch, on top of `bea3bf0`. Every one of the
271 routines of the six files was re-read (what it calls, what it asserts) against the
full text of each statement it cites (`requirements/llr/*.yaml`). A tag is kept only if
the routine verifies that statement's specific behavior. Otherwise it is replaced by the
precise statement or by `none:` with a specific reason. Only `--@covers` lines changed: no
test logic, assertion or registration was touched (`git diff` shows 62 `--@covers`
lines changed and nothing else).

### Review findings applied (`R2b-A-review.json`)

- **A35-001** (lexer quoted words cited `llr_8_parse.1`): `Test_Double_Quoted_Argument`,
  `Test_Single_Quoted_Argument`, `Test_Quoted_With_Spaces` and `Test_Escaped_Characters`
  now carry `none:`. No test-verified LLR states quote removal or escape decoding, and
  they assert no option token.
- **A35-002** (`llr_8_parse.7` without a priority conflict): all ten `llr_8_parse.7` tags
  of `aclida_command_tests.adb` are removed, not just the two that were sampled. No
  routine of that file declares a positional that a sub-command word could compete
  with, so the default priority is never exercised. They now cite `none:` with the
  review-verified statement they exercise (`llr_8_parse.25`, or `llr_1_cmd.7` for
  hybrid mode).
- **A35-003** (the "`llr_8_parse.19` gained" claim): corrected in place in the
  "LLRs gained / lost" section above. A note there also marks the R2b per-routine
  justifications as superseded by this section.

### Other errors found by the full re-audit

- **Wrong statement id in `none:` reasons**: R2b cited `llr_8_parse.21` as "space-separated
  option values". `.21` is short-option cluster tokenization; space-separated values are
  `llr_8_parse.24` (also review-verified). 8 parser routines were fixed.
- **Success-only routines tagged `llr_8_parse.1`**: 15 POSIX routines assert only
  `Is_Success` (no token kind or value); R2b's own "look wrong" list said so but still
  tagged them. They are now `none:`. The same applies to whitespace-splitting routines
  (`Test_Empty_Input`, `Test_Whitespace_Only`, `Test_Multiple_Spaces`) and to argv
  code-point preservation (`Test_Tokenize_Args_Non_ASCII`).
- **`--foo=` cited as `llr_8_parse.48`**: `.48` is the empty command-line *element*
  (`""`). An attached empty value is a long-option token with an optional attached
  value, which is `llr_8_parse.1`. 3 routines were retagged.
- **Capacity routines that never reach the overflow** (`Test_Short_Cluster_No_Exception`,
  `Test_Six_Hundred_Positionals_Succeed`) are now `none:`. The exact-boundary routines
  (`Test_Exactly_Max_Nodes_Succeeds`, `Test_Collector_At_Capacity_Succeeds`) keep
  `llr_8_parse.50`, because they pin where "exceeds" starts.
- **`llr_1_cmd.11` on `Aclida.CLI.Command` registry routines** (`Make_Root_Command`,
  `Is_Root_Command`): that statement is the `Root_Command` type (built-in flags, `Run`,
  metadata), which these routines never touch. Both are now `none:`.
- **Unit-level accessors cited for run-level behavior**: `Get_Flag_Count` without an
  occurrence policy (`llr_8_parse.12`), `Get_Default_Value` (`llr_9_val.8`, which
  requires the default to be *applied*), `Get_Default_Value_As_String`
  (`llr_9_val.9`, which requires the help *output*), `Word_Capture_Mode` literals
  (`llr_8_parse.17`) and `Unknown_Option_Error`, which asserts only a parser error
  (`llr_8_parse.40`).

### Per-routine changes (62 routines; old → new)

### cli_parsing_lexer — `aclida_cli_parsing_lexer_tests.adb`

| routine | old (R2b) | new (R2c) | reason |
|---|---|---|---|
| `Test_Double_Quoted_Argument` | `llr_8_parse.1` | `none: …` | quote removal in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens |
| `Test_Single_Quoted_Argument` | `llr_8_parse.1` | `none: …` | quote removal in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens |
| `Test_Quoted_With_Spaces` | `llr_8_parse.1` | `none: …` | quote removal in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens |
| `Test_Escaped_Characters` | `llr_8_parse.1` | `none: …` | escape decoding in Tokenize has no test-verified LLR; llr_8_parse.1 is about option tokens |
| `Test_Empty_Input` | `llr_8_parse.1` | `none: …` | whitespace word splitting in Tokenize has no test-verified LLR; no option token is asserted |
| `Test_Whitespace_Only` | `llr_8_parse.1` | `none: …` | whitespace word splitting in Tokenize has no test-verified LLR; no option token is asserted |
| `Test_Multiple_Spaces` | `llr_8_parse.1` | `none: …` | whitespace word splitting in Tokenize has no test-verified LLR; no option token is asserted |
| `Test_Tokenize_Args_Non_ASCII` | `llr_8_parse.1` | `none: …` | argv code-point preservation has no test-verified LLR; no option token kind is asserted |
| `Test_Double_Dash_Not_Short_Option` | `llr_8_parse.8` | `none: …` | lexes a lone '--' only; llr_8_parse.8 is about the tokens after it (none here) |
| `Test_Short_Cluster_No_Exception` | `llr_8_parse.50` | `none: …` | a 60-char cluster stays under Max_Tokens; llr_8_parse.50's overflow is not reached |
| `Test_Quoted_Empty_Word_Is_Argument` | `llr_8_parse.1 llr_8_parse.48` | `llr_8_parse.48` | a quoted `""` word becomes one empty Argument token, also after `--` (.48); no option token, so .1 dropped |

### cli_parsing_parser — `aclida_cli_parsing_parser_tests.adb`

| routine | old (R2b) | new (R2c) | reason |
|---|---|---|---|
| `Test_Unknown_Option_Error` | `llr_8_parse.40` | `none: …` | asserts a parser error only; llr_8_parse.40's diagnostic, exit code and modes are unchecked |
| `Test_Missing_Value_Error` | `none: missing required value; llr_8_parse.21 (space-separated value) is review-verified` | `none: …` | a missing option value has no test-verified LLR; llr_8_parse.24 is review-verified |
| `Test_Space_Sep_Option_Followed_By_Option` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | a missing option value has no test-verified LLR; llr_8_parse.24 is review-verified |
| `Test_Space_Sep_Option_At_End` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | a missing option value has no test-verified LLR; llr_8_parse.24 is review-verified |
| `Test_Space_Separated_Long_Option` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | llr_8_parse.24 (space-separated option values) is review-verified |
| `Test_Space_Separated_Short_Option` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | llr_8_parse.24 (space-separated option values) is review-verified |
| `Test_Space_Separated_Multiple_Options` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | llr_8_parse.24 (space-separated option values) is review-verified |
| `Test_Mixed_Equals_And_Space_Syntax` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | llr_8_parse.24 (space-separated option values) is review-verified |
| `Test_Space_Sep_With_Positional_Args` | `none: llr_8_parse.21 (space-separated option values) is review-verified` | `none: …` | llr_8_parse.24 (space-separated option values) is review-verified |
| `Test_Long_Option_Equals_Empty_Has_Value` | `llr_8_parse.48` | `llr_8_parse.1` | `--name=` is a long option with an (empty) attached value (.1); it is not an empty command-line element (.48) |
| `Test_Six_Hundred_Positionals_Succeed` | `llr_8_parse.50` | `none: …` | 600 positionals stay under the node capacity; llr_8_parse.50's overflow is not reached |
| `Test_Value_Option_Attached_Value_Still_Succeeds` | `llr_8_parse.51` | `none: …` | attached value of a value option (llr_8_parse.24, review); llr_8_parse.51 is about flags |

### posix_compliance — `aclida_posix_compliance_tests.adb`

| routine | old (R2b) | new (R2c) | reason |
|---|---|---|---|
| `Test_Short_Option_Attached_Negative` | `llr_8_parse.1` | `llr_8_parse.1 llr_8_parse.22` | asserts the `x` short-option token (.1) and that `-` is not an option character, so `-1` stays the value (.22) |
| `Test_Bundled_With_Attached_Value` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Long_Option_Empty_Value` | `llr_8_parse.48` | `llr_8_parse.1` | `--foo=` is a long option with an (empty) attached value (.1); not an empty element (.48) |
| `Test_Long_Option_Ambiguous_Prefix` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Long_Option_Exact_Match_Precedence` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Double_Dash_Alone` | `llr_8_parse.8` | `none: …` | a lone '--' leaves no operand; llr_8_parse.8 is about the tokens after it |
| `Test_Strict_Order_Option_As_Value` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Missing_Required_Argument` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Long_Missing_Required_Argument` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Empty_String_Argument` | `llr_8_parse.48` | `llr_8_parse.1` | `--foo=` is a long option with an (empty) attached value (.1); not an empty element (.48) |
| `Test_Argument_With_Spaces` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Value_With_Quotes` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Find_Style_Command` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Tar_Style_Combined` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Curl_Style_Headers` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Optional_Argument_Present` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Optional_Argument_Absent` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Partial_Match_Badger_Bat` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |
| `Test_Options_With_Choices` | `llr_8_parse.1` | `none: …` | asserts only that tokenization succeeds; no token kind or value is checked |

### command — `aclida_command_tests.adb`

| routine | old (R2b) | new (R2c) | reason |
|---|---|---|---|
| `Test_Make_Root_Command` | `llr_1_cmd.11` | `none: …` | registry root marker; llr_1_cmd.11 is the Root_Command type (built-ins, Run, metadata) |
| `Test_Root_Command_Detection` | `llr_1_cmd.11` | `none: …` | registry root marker; llr_1_cmd.11 is the Root_Command type (built-ins, Run, metadata) |
| `Test_Resolve_One_Subcommand` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Resolve_Nested_Subcommands` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Resolve_With_Remaining_Args` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Resolve_Explicit_Root` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Resolve_From_Parse_Tree` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Resolve_Mixed_Commands_Args` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Subcommand_Priority` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Ambiguous_Name_As_Subcommand` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_8_parse.25 is review-verified |
| `Test_Hybrid_Mode_Matches_Subcommand` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_1_cmd.7 is review-verified |
| `Test_Hybrid_Mode_Mixed_Resolution` | `llr_8_parse.7` | `none: …` | no positional competes, so llr_8_parse.7 is not exercised; llr_1_cmd.7 is review-verified |

### arity — `aclida_arity_tests.adb`

| routine | old (R2b) | new (R2c) | reason |
|---|---|---|---|
| `Test_No_Delimiter` | `llr_8_parse.18` | `none: …` | No_Split keeps the word whole; llr_8_parse.18 is about splitting a delimited option |
| `Test_Empty_Input` | `llr_8_parse.18` | `none: …` | '' splits to no value; llr_8_parse.49 wants one empty value (R2c finding F1) |
| `Test_Option_Arity_Positional_Arity_Unchanged` | `llr_8_parse.30` | `llr_8_parse.16` | positional `Arity` keeps Optional / Any_Count / At_Most, i.e. the positional-only optional arity of .16; nothing about `Option_Arity` (.30) |
| `Test_Word_Capture_Mode_Literals` | `llr_8_parse.17` | `none: …` | checks the enumeration literals only; llr_8_parse.17's option declaration is not run |

### arguments — `aclida_arguments_tests.adb`

| routine | old (R2b) | new (R2c) | reason |
|---|---|---|---|
| `Test_Get_Flag_Count` | `llr_8_parse.12` | `none: …` | unit counter without a policy; llr_8_parse.12/.35 count Repeatable occurrences via parsing |
| `Test_Flag_Occurrence_Counting` | `llr_8_parse.12` | `none: …` | unit counter without a policy; llr_8_parse.12/.35 count Repeatable occurrences via parsing |
| `Test_Get_Default_Value` | `llr_9_val.8` | `none: …` | reads the stored default; llr_9_val.8 (applied when the value is absent) is not run |
| `Test_Default_Value_As_String` | `llr_9_val.9` | `none: …` | the default's string image; llr_9_val.9's help output is not rendered |

All other routines of the six files keep their R2b tag after re-audit. Those tags were
checked against the statement text and kept:

- `llr_8_parse.1`: option-token kinds and attached values are asserted.
- `.8`: tokens after `--` are operands.
- `.22`: short-option character set accepted or rejected.
- `.12`: exact `--no-x` beats synthesis.
- `.16` / `.18` / `.30`: arity kinds and validation, delimiter splitting, the `Option_Arity` predicate.
- `.19`: polymorphic hierarchy.
- `.31`: greedy variadic consumption.
- `.48` / `.49`: an empty element as a value, counted toward arity.
- `.50`: overflow is a checked error naming the limit.
- `.51`: attached value on a flag.

The kept `none:` reasons were re-read too.

### Uncovered after R2c

**None.** Every test-verified statement whose tag was removed here is still cited by
at least one routine outside Group A (`gmake trace-check`: 0 errors, 0 warnings, so no
`E-TRACE-UNCOVERED`). Whether those outside routines verify the statement honestly is
for the owning group's R2c. Three are worth pointing at:

- `llr_8_parse.7` (sub-command priority over a positional): its only remaining evidence
  is 25 routines of `aclida_delimiter_dispatch_tests.adb`. If that group finds they
  create no positional/sub-command conflict, the statement becomes uncovered. A real
  test must declare a positional argument *and* a sub-command on one command, pass the
  sub-command's name, and check that the sub-command runs and the positional stays
  unbound.
- `llr_9_val.8` / `llr_9_val.9` (default applied / shown in help): their only remaining
  evidence is `aclida_help_tests.adb` and `aclida_help_pipeline_tests.adb` (one routine
  each; `aclida_help_tests.adb` belongs to the config-v2 exclusion list).
- `llr_1_cmd.11`: still covered by `aclida_root_command_tests.adb` (11) and
  `aclida_run_reset_tests.adb` (8).

### Findings (listed, not fixed — rule 1)

- **F1** — `aclida_arity_tests.adb` `Test_Empty_Input`: `Split_By_Delimiter ("", Comma)`
  returns **no** value. `llr_8_parse.49` requires `""` to split into **one** empty value
  for a delimited option. If the binder uses this helper for `--tag ""`, that is a
  defect; if it does not, the helper's contract disagrees with the requirement. Either
  way, it needs a look in R2-T.
- The 15 success-only POSIX routines (now `none:`) prove nothing beyond `Is_Success`.
  They should be completed with token assertions or deleted.
- `aclida_command_tests.adb` now carries no test-verified tag at all (42/42 `none:`): the
  `Aclida.CLI.Command` registry API it exercises is covered only by review-verified
  statements (`llr_1_cmd.1/.2/.6/.7`, `llr_8_parse.25`).

### Census after R2c (six files)

| file | routines | `none:` R2b → R2c | routine-level R2b → R2c |
|---|---:|---:|---:|
| `aclida_cli_parsing_lexer_tests.adb` | 67 | 10 → 20 | 57 → 47 |
| `aclida_cli_parsing_parser_tests.adb` | 57 | 34 → 37 | 23 → 20 |
| `aclida_posix_compliance_tests.adb` | 51 | 1 → 17 | 50 → 34 |
| `aclida_command_tests.adb` | 42 | 30 → 42 | 12 → 0 |
| `aclida_arity_tests.adb` | 43 | 1 → 4 | 42 → 39 |
| `aclida_arguments_tests.adb` | 11 | 4 → 8 | 7 → 3 |
| **total** | **271** | **80 → 128** | **191 → 143** |

Banner / inherited dependence stays 0, TAG-GAP stays 0, and every `none:` names its
reason.

### R2c gate

1. Tests build (`gmake test` builds every suite): **success**.
2. `gmake test`: `libs/cli` **2067 / 2067**, 0 failed assertions, 0 unexpected errors
   (identical). docgen 311, style 182, reflow 87, common 90, aclida_terminal 28: all green.
3. `gmake trace-check` → **`52 file(s): 0 error(s), 0 warning(s)`**. Run as
   `gmake -o build-tracer trace-check`: the plain target's tracer *rebuild* failed in the
   shared Alire cache (`gprlib: library path should not be specified` / `could not build
   library for project gnatcoll_iconv`, probably a race with the parallel R2c
   worktrees). The already-built `engine/ada_tracer/bin/ada_tracer` was used unchanged.

`gmake signoff` / `requirements/signoffs.yaml` were not run or written. Nothing was
merged, rebased or pushed.
