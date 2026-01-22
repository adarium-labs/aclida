---
agent: Agent_Parsing
task_ref: Task 7.7.7
status: Completed
ad_hoc_delegation: false
compatibility_issues: false
important_findings: true
---

# Task Log: Task 7.7.7 - Fix Numeric Option Ambiguity with Option Definitions

## Summary
Resolved all 4 failing POSIX conformance tests by implementing negative decimal detection and updating tests to use option definitions for numeric option disambiguation. All 577 tests now pass.

## Details
- Added `Looks_Like_Negative_Number` function to detect patterns like `-2.5`, `-123.456`
- Updated tokenization logic to treat negative decimals as arguments, not short options
- Modified 2 POSIX tests to use `Tokenize_Args_With_Options` with option definitions
- Added comprehensive documentation about tokenization modes and numeric options

## Output
- Modified files:
  - `libs/cli/src/aclida-cli-parsing-lexer.ads` (lines 52-76, 190-193, 269-276)
  - `libs/cli/src/aclida-cli-parsing-lexer.adb` (lines 62-105, 534-536, 706-708)
  - `libs/cli/tests/src/aclida_posix_compliance_tests.adb` (lines 29, 39, 96-111, 305-322)

- New function:
```ada
function Looks_Like_Negative_Number (S : String) return Boolean;
--  Detects -DIGIT[DIGIT...].DIGIT[DIGIT...] patterns
```

- Test results: 577/577 passing (100%)

## Issues
None.

## Important Findings
1. **Negative Decimal Detection**: Patterns like `-2.5` must be intercepted early in tokenization to prevent parsing as short option `-2` with value `.5`. The check is performed before `Is_Short_Option_String` in both tokenization paths.

2. **Heuristic vs Option-Aware Trade-offs**:
   - Heuristic mode: Fast, no setup required, but ambiguous for numeric options
   - Option-aware mode: Requires definitions, but provides POSIX Guideline 5 compliance
   - The `Is_Flag_Like_Char` heuristic excludes digits to handle common patterns like `-o123`

3. **Test Design Pattern**: POSIX compliance tests for ambiguous patterns should use `Tokenize_Args_With_Options` with explicit option definitions. This documents expected behavior and ensures tests are deterministic.

4. **Dependency on Task 7.7.6**: The `Is_Valid_Short_Option_Char` function from Task 7.7.6 correctly accepts numeric characters per POSIX, enabling this task's numeric option support.

## Next Steps
- Phase 7 POSIX type-safety tasks complete
- CLI library ready for Phase 8 integration testing
