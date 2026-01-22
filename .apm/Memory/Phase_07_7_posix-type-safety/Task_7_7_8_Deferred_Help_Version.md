# Task 7.7.8: Deferred Help/Version with Conflict Resolution

---
status: completed
important_findings: false
compatibility_issues: false
ad_hoc_delegation: false
---

## Summary

Implemented deferred help/version flag addition with automatic `-h` to `-?` conflict resolution. Added built-in `help` and `version` subcommands that are created at Run() time to avoid interfering with user setup.

## Details

### Implementation Overview

1. **Help Subcommand** (`libs/cli/src/aclida-cli-commands-root_command.adb:616-643`)
   - Added `Add_Builtin_Help_Subcommand` procedure
   - `Handle_Help` handler resolves command path from positional arguments
   - Supports: `app help`, `app help remote`, `app help remote add`

2. **Version Subcommand** (`libs/cli/src/aclida-cli-commands-root_command.adb:645-662`)
   - Added `Add_Builtin_Version_Subcommand` procedure
   - `Handle_Version` handler prints version info from root command

3. **Deferred Flag Creation** (`libs/cli/src/aclida-cli-commands-root_command.adb:114-131`)
   - Added `Setup_Builtin_Flags` procedure called at start of Run()
   - Flags are `null` until Run() is called
   - This allows conflict detection after user registers their flags

4. **Conflict Detection** (`libs/cli/src/aclida-cli-commands-root_command.adb:98-110`)
   - Added `Has_Short_Name_Conflict` function
   - Checks Custom_Args for existing short names

5. **Fallback Logic**
   - If `-h` conflict: help uses `-?` (`Create_Help_Flag_Fallback`)
   - If `-V` conflict: version uses `--version` only (`Create_Version_Flag_Long_Only`)

6. **Help Text Updates** (`libs/cli/src/aclida-cli-commands-root_command.adb:826-874`)
   - `Generate_Help_Internal` now dynamically shows actual short names
   - Shows `-?, --help` when there's a conflict, `-h, --help` otherwise

7. **Parser Integration** (`libs/cli/src/aclida-cli-commands-root_command.adb:1093-1111`)
   - Built-in help/version flags added to `Parser_Defs` and `Lexer_Defs`
   - Enables `--help`/`-h` to work for subcommands

### Files Modified

- `libs/cli/src/aclida-cli-commands-root_command.ads` - Added declarations for fallback flags, built-in handlers, subcommand procedures
- `libs/cli/src/aclida-cli-commands-root_command.adb` - Implementation of all deferred flag/subcommand functionality
- `libs/cli/tests/src/aclida_root_command_tests.ads` - Added 5 new test declarations
- `libs/cli/tests/src/aclida_root_command_tests.adb` - Updated existing flag tests, added 5 new tests

### Test Results

- **582/582 tests passing** (100%)
- Updated 2 existing tests for deferred flag behavior
- Added 5 new tests for deferred subcommands and conflict detection

## Output

### New APIs

```ada
--  Built-in subcommand handlers
procedure Handle_Help (Context : in out Execution_Context);
procedure Handle_Version (Context : in Out Execution_Context);

--  Subcommand creation (called at Run() time)
procedure Add_Builtin_Help_Subcommand (Root : Root_Command_Access);
procedure Add_Builtin_Version_Subcommand (Root : Root_Command_Access);

--  Fallback flag creators
function Create_Help_Flag_Fallback return Flag_Access;      -- Uses -?
function Create_Version_Flag_Long_Only return Flag_Access;  -- No short form
```

### Usage Examples

```bash
# Help subcommand
app help              # Shows root help
app help remote       # Shows remote subcommand help
app help remote add   # Shows remote add help

# Version subcommand
app version           # Shows version info

# Flags (with conflict resolution)
app --help            # Always works
app -h                # Works if -h not used by user
app -?                # Works if -h IS used by user (fallback)
```

## Issues

None. All functionality working as specified.

## Next Steps

Task 7.7.8 is complete. The implementation provides:
1. Built-in help and version subcommands
2. Deferred flag creation with conflict resolution
3. Automatic `-h` to `-?` fallback for help flag
4. Automatic long-only fallback for version flag when `-V` is taken
