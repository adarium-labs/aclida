# Task 7.7.5: Add Long_Description for Commands

---
status: completed
started: 2026-01-05
completed: 2026-01-05
important_findings: false
compatibility_issues: false
ad_hoc_delegation: false
---

## Summary

Added support for both short and long descriptions on commands. Help now shows the long description for the current command and short descriptions for subcommands in the "Commands:" listing.

## Implementation Details

### Step 1: Add Long_Description Field
- **`libs/cli/src/aclida-cli-command.ads`**: Added `Long_Description : Ops.Unbounded_String` field to the `Command` record
- **`libs/cli/src/aclida-cli-command.adb`**: Updated `Make_Command` to initialize `Long_Description => Ops.Null_Unbounded_String`

### Step 2: Add Setter/Getter API
- **`libs/cli/src/aclida-cli-command.ads`**: Added expression functions `Get_Long_Description` and `Has_Long_Description`, plus procedure `Set_Long_Description`
- **`libs/cli/src/aclida-cli-command.adb`**: Added implementation of `Set_Long_Description`
- **`libs/cli/src/aclida-cli-commands-root_command.ads/adb`**: Added `Get_Long_Description` and `Set_Long_Description` for `Root_Command_Access`

### Step 3-4: Update Help Generation with Fallback
- **`libs/cli/src/aclida-cli-commands-root_command.adb`**: Modified `Generate_Help_Internal`:
  - Added `Long_Desc` constant to capture long description
  - Updated description section to use `Long_Desc` if set, otherwise fall back to `Desc`
  - Subcommand listings continue to use short description (no changes needed)

### Step 5: Update Examples
- **`libs/cli/examples/git_like_app/src/git_like_app.adb`**: Added long descriptions to:
  - Root command (multi-line description)
  - `remote` subcommand
  - `stash` subcommand
- **`libs/cli/examples/package_manager_app/src/package_manager_app.adb`**: Added long descriptions to:
  - Root command (multi-line description)
  - `install` subcommand
  - `search` subcommand

### Step 6: Add Tests
- **`libs/cli/tests/src/aclida_root_command_tests.ads/adb`**: Added 4 new tests:
  - `Test_Set_Get_Long_Description`
  - `Test_Long_Description_In_Help`
  - `Test_Long_Description_Fallback`
  - `Test_Subcommand_Shows_Short_Desc`

## API Summary

```ada
-- For base Command type:
function Get_Long_Description (Cmd : Command) return String;
function Has_Long_Description (Cmd : Command) return Boolean;
procedure Set_Long_Description (Cmd : in Out Command; Long_Description : String);

-- For Root_Command type:
function Get_Long_Description (Root : Root_Command_Access) return String_Type;
procedure Set_Long_Description (Root : Root_Command_Access; Long_Description : String_Type);
```

## Test Results
- All 498 tests pass
- New Long_Description tests verify all required behaviors

## Files Modified
- `libs/cli/src/aclida-cli-command.ads`
- `libs/cli/src/aclida-cli-command.adb`
- `libs/cli/src/aclida-cli-commands-root_command.ads`
- `libs/cli/src/aclida-cli-commands-root_command.adb`
- `libs/cli/examples/git_like_app/src/git_like_app.adb`
- `libs/cli/examples/package_manager_app/src/package_manager_app.adb`
- `libs/cli/tests/src/aclida_root_command_tests.ads`
- `libs/cli/tests/src/aclida_root_command_tests.adb`
