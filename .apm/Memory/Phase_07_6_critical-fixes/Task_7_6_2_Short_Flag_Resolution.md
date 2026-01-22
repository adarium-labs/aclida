# Task 7.6.2: Fix Short Flag Resolution in Root_Command

---
status: completed
agent: Agent_CLI
started: 2026-01-03
completed: 2026-01-03
important_findings: true
compatibility_issues: false
ad_hoc_delegation: false
---

## Objective

Enable short flags like `-d` to work correctly. Previously only long form `--debug` worked.

## Summary

Fixed the flag resolution logic in `Root_Command.Run()` to properly resolve short flags (e.g., `-d`) to their registered long names (e.g., `"debug"`). The issue was that when processing flags from the AST, the code was using the raw flag name without looking up the registered custom flags.

## Changes Made

### Primary Fix

**File**: `libs/cli/src/aclida-cli-commands-root_command.adb` (lines 714-791)

**Root Cause**: When processing AST flags in Step 7.4 of `Run()`, the code created `Extended_Option` using the AST flag name directly. For short flags like `-d`, the AST stores `Name = "d"` and `Is_Long = False`, but the code was setting `Long => "d"` without resolving to the registered long name.

**Fix**: Added lookup logic that:
1. Checks `Node.Flag_Data.Is_Long` to detect short vs long flags
2. For short flags: Searches `Root_Cmd.Custom_Args` by short name to find the registered flag's long name
3. For long flags: Also looks up the short name for completeness
4. Creates `Extended_Option` with both resolved `Long` and `Short` names

### Tests Added

**File**: `libs/cli/tests/src/aclida_execution_tests.ads` and `.adb`

Added 4 new tests:
- `Test_Short_Flag_Lookup_By_Long_Name`
- `Test_Short_Flag_Lookup_By_Char`
- `Test_Flag_Long_Name_Only`
- `Test_Multiple_Flags_Short_Long`

All 487 tests pass (including 4 new tests).

## Verification

| Before Fix | After Fix |
|------------|-----------|
| `--debug` ✅ | `--debug` ✅ |
| `-d` ❌ | `-d` ✅ |
| `-v` ❌ | `-v` ✅ |
| `-dvfq` ❌ | `-dvfq` ✅ |

Combined short flags (e.g., `-dvfq`) already worked via the lexer's `Process_Short_Options` which splits them into individual tokens.

## Files Modified

1. `libs/cli/src/aclida-cli-commands-root_command.adb` - Fixed flag resolution logic
2. `libs/cli/tests/src/aclida_execution_tests.ads` - Added test declarations
3. `libs/cli/tests/src/aclida_execution_tests.adb` - Added test implementations

## Important Findings

The fix required understanding the full data flow:
1. **Lexer**: Creates `Tok_Short_Option` with character (e.g., `'d'`)
2. **Parser/AST**: Creates `Parsed_Flag` with `Name = "d"`, `Is_Long = False`
3. **Run()**: Now looks up `Custom_Args` to resolve to registered long name
4. **Handler**: `Get_Flag(Context, "debug")` now correctly finds the flag

The `Is_Long` field in `Parsed_Flag` was the key discriminator that allowed proper resolution.

## Notes

- No breaking changes to existing API
- Combined short flags (`-dvf`) worked without additional changes
- Built-in flags (`-h`, `-V`) continue to work correctly
