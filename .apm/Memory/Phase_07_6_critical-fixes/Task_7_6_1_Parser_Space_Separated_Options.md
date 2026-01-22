---
agent: Agent_Parsing
task_ref: Task 7.6.1
status: Completed
ad_hoc_delegation: false
compatibility_issues: false
important_findings: false
---

# Task Log: Task 7.6.1 - Fix Parser Space-Separated Option Values

## Summary
Enabled parser to accept `--option value` syntax in addition to `--option=value`. Modified `Parse_With_Options` function to check for `Argument` tokens as potential space-separated values when an option requires a value. Added 9 comprehensive tests covering success cases and edge cases.

## Details
- Analyzed current parsing flow to identify root cause: `Next_Is_Value` function only recognized `Option_Value` tokens (created by `=` syntax), not `Argument` tokens (created for space-separated values)
- Modified `Parse_With_Options` in `aclida-cli-parsing-parser.adb` (lines 390-429) to add fallback logic:
  1. First checks for `Option_Value` token (`--opt=value` syntax)
  2. If not found and option requires value, checks if next token is `Argument`
  3. If `Argument`, consumes it as the option value
  4. Otherwise, reports "Option 'X' requires a value" error
- Edge cases are inherently handled by checking token kind: only `Argument` tokens are accepted as space-separated values; `Long_Option`, `Short_Option`, `Delimiter`, `Variadic_Sep`, and `End_Of_Input` all correctly trigger the error path
- Kept basic `Parse` function unchanged (no option definitions = no way to know if value expected)

## Output
- Modified files:
  - `libs/cli/src/aclida-cli-parsing-parser.adb` (lines 390-429)
  - `libs/cli/tests/src/aclida_cli_parsing_parser_tests.adb` (9 new test procedures + suite entries)
- Test results: 483 total tests passing (474 original + 9 new)

New tests added:
| Test | Coverage |
|------|----------|
| Test_Space_Separated_Long_Option | `--port 3000` |
| Test_Space_Separated_Short_Option | `-o output.txt` |
| Test_Space_Separated_Multiple_Options | `--port 3000 --host localhost` |
| Test_Mixed_Equals_And_Space_Syntax | `--port 3000 --name=test -v` |
| Test_Space_Sep_Option_Followed_By_Option | `--port --verbose` (error) |
| Test_Space_Sep_Option_At_End | `--verbose --port` (error) |
| Test_Space_Sep_Option_Before_Delimiter | `--port -- 3000` (error) |
| Test_Space_Sep_Option_Before_Variadic_Sep | `--port ++ 3000` (error) |
| Test_Space_Sep_With_Positional_Args | `--output result.txt input1.txt input2.txt` |

## Issues
None

## Next Steps
None - task fully completed with backward compatibility maintained
