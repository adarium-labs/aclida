---
agent: Agent_Parsing
task_ref: Task 7.7.6
status: Completed
ad_hoc_delegation: false
compatibility_issues: false
important_findings: true
---

# Task Log: Task 7.7.6 - POSIX-Compliant Short Option Character Set

## Summary
Implemented POSIX-compliant short option character validation, allowing any visible ASCII character (33-126) except `-`, `:`, and `;` as short option names. Critical `-?` help fallback now works correctly.

## Details
- Added `Is_Valid_Short_Option_Char` function accepting `'!'..'~'` except `-`, `:`, `;`
- Created `Is_Flag_Like_Char` helper for heuristic combined-option detection
- Updated `Process_Short_Options` to use POSIX validation
- Updated `Process_Short_Options_With_Defs` to use POSIX validation
- Renamed `All_Option_Letters` to `All_Short_Option_Chars` with POSIX-aware logic
- Added 17 new tests covering special characters, regression, and prohibited chars

## Output
- Modified files:
  - `libs/cli/src/aclida-cli-parsing-lexer.ads` (lines 195-203)
  - `libs/cli/src/aclida-cli-parsing-lexer.adb` (lines 38-60, 256-261, 353-377)
  - `libs/cli/tests/src/aclida_cli_parsing_lexer_tests.adb` (17 new tests added)

- New character validation function:
```ada
function Is_Valid_Short_Option_Char (C : Character) return Boolean
is (C in '!' .. '~' and then C /= '-' and then C /= ':' and then C /= ';');
```

- Test results: 573/577 passing (99.3%)

## Issues
None blocking. 4 pre-existing POSIX test failures related to numeric option ambiguity (require option definitions to resolve).

## Important Findings
1. **Heuristic vs Option-Aware Tokenization**: The lexer has two modes:
   - Heuristic mode (`Tokenize`): Uses `Is_Flag_Like_Char` for combined option detection
   - Option-aware mode (`Tokenize_Args_With_Options`): Uses option definitions for precise POSIX Guideline 5 compliance

2. **Character Set Design**:
   - `Is_Valid_Short_Option_Char`: Permissive POSIX set for validation
   - `Is_Flag_Like_Char`: Restrictive set for heuristic (letters + common special chars `?@+#!`)
   - This dual approach prevents `-ofile.txt` from being expanded as combined options while still allowing `-?@+` as combined special flags

3. **Numeric Options**: POSIX allows numeric short options (`-1`, `-2`), which creates ambiguity for patterns like `-12` (bundled flags or option with value?). The 4 failing tests represent these inherently ambiguous cases that require option definitions.

## Next Steps
- Task 7.7.7 can now implement `-?` as help fallback since it's recognized as valid short option
- Consider documenting the heuristic vs option-aware tokenization difference for users
