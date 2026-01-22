# Task 7.6.3 - Add Nested Subcommand Support to Root_Command

---
important_findings: false
compatibility_issues: false
ad_hoc_delegation: false
---

## Task Overview

**Objective:** Enable Root_Command to support nested subcommands like `git remote add origin` where `add` is a subcommand of `remote`.

**Assigned Agent:** Agent_CLI
**Execution Type:** Multi-step (7 steps)

## Execution Summary

### Step 1: Analyze Current Limitation ✅
**Finding:** The underlying `Aclida.CLI.Command` package ALREADY supports nested subcommand hierarchies. The limitation was entirely in the `Root_Command` API layer, which hardcoded `Parent_Id => Root.Root_Id` for all `Add_Subcommand` operations.

### Step 2: Enable Subcommands on Subcommands ✅
**Files Modified:**
- `libs/cli/src/aclida-cli-commands-root_command.ads`
- `libs/cli/src/aclida-cli-commands-root_command.adb`

**New API Added:**
- `Add_Subcommand(Root, Parent_Id, Cmd, Handler)` - Add subcommand to any parent
- `Add_Subcommand(Root, Parent_Id, Cmd, Child_Id, Handler)` - Same, returns child ID
- `Find_Subcommand(Root, Parent_Id, Name)` - Find within specific parent
- `Subcommand_Count(Root, Command_Id)` - Count for any command

### Step 3: Verify Recursive Resolution ✅
**Finding:** `Resolve_Command` in `Aclida.CLI.Command` already implements proper recursive resolution through a loop that updates `Current_Id` at each subcommand match. No changes needed.

**Key Insight:** Parent commands must use `Mode_Normal` (default) to allow nested subcommand resolution. `Mode_Direct` stops resolution immediately.

### Step 4: Update Command Path Tracking ✅
**Files Modified:**
- `libs/cli/src/aclida-cli-context.ads/adb` - Added path accessors
- `libs/cli/src/aclida-cli-commands-root_command.ads/adb` - Added `Get_Path_String`

**New API Added:**
- `Get_Command_Path(Ctx)` - Returns full Command_Path
- `Get_Path_Depth(Ctx)` - Returns path depth
- `Get_Path_Command_Id(Ctx, Index)` - Get ID at position
- `Get_Path_String(Root, Path)` - Convert path to "myapp remote add"

### Step 5: Handle Help at Each Level ✅
**Files Modified:**
- `libs/cli/src/aclida-cli-commands-root_command.ads/adb`

**Changes:**
- Refactored `Generate_Help` to `Generate_Help_Internal` with path parameter
- Added `Generate_Help(Root, Command_Id, Path)` overload
- Usage line now shows full path: "Usage: mygit remote add [OPTIONS]"
- Updated `Run()` to pass `Resolution.Path` to help generation

### Step 6: Refactor git_like_app Example ✅
**Files Modified:**
- `libs/cli/examples/git_like_app/src/git_like_app.adb`
- `libs/cli/examples/git_like_app/src/git_like_app_handlers.ads`
- `libs/cli/examples/git_like_app/src/git_like_app_handlers.adb`

**Changes:**
- Changed `remote` and `stash` from `Make_Direct_Command` to `Make_Command`
- Added nested subcommands: `remote add/remove/list`, `stash push/pop/list`
- Created dedicated handlers for each leaf command
- Both parent commands (`remote`, `stash`) have handlers for no-subcommand case

### Step 7: Add Tests ✅
**Files Modified:**
- `libs/cli/tests/src/aclida_root_command_tests.ads`
- `libs/cli/tests/src/aclida_root_command_tests.adb`

**New Tests Added:**
- `Test_Add_Nested_Subcommand` - 2-level nesting
- `Test_Three_Level_Nesting` - 3-level nesting
- `Test_Find_Nested_Subcommand` - Find within parent
- `Test_Nested_Subcommand_Count` - Count for non-root
- `Test_Get_Path_String` - Path to string
- `Test_Help_Nested_Command_Path` - Help with full path
- `Test_Mixed_Parent_With_Handler` - Mixed case

**Test Results:** All 494 tests pass

## Files Created/Modified

| File | Change Type |
|------|-------------|
| `libs/cli/src/aclida-cli-commands-root_command.ads` | Modified - Added nested subcommand API |
| `libs/cli/src/aclida-cli-commands-root_command.adb` | Modified - Implementations + help refactor |
| `libs/cli/src/aclida-cli-context.ads` | Modified - Added path accessors |
| `libs/cli/src/aclida-cli-context.adb` | Modified - Path accessor implementation |
| `libs/cli/examples/git_like_app/src/git_like_app.adb` | Modified - Nested subcommands |
| `libs/cli/examples/git_like_app/src/git_like_app_handlers.ads` | Modified - New handlers |
| `libs/cli/examples/git_like_app/src/git_like_app_handlers.adb` | Modified - Handler implementations |
| `libs/cli/tests/src/aclida_root_command_tests.ads` | Modified - Test declarations |
| `libs/cli/tests/src/aclida_root_command_tests.adb` | Modified - Test implementations |

## Verification

### Build Status
- CLI library: ✅ Build successful
- git_like_app example: ✅ Build successful
- Tests: ✅ Build successful, all 494 tests pass

### Manual Testing
```bash
# Tested commands:
mygit remote                    # ✅ Lists remotes
mygit remote add origin URL     # ✅ Adds remote
mygit remote --help             # ✅ Shows add/remove/list
mygit remote add --help         # ✅ Shows "Usage: mygit remote add"
mygit stash push                # ✅ Pushes stash
mygit stash --help              # ✅ Shows push/pop/list
```

## Notes

- The underlying infrastructure already supported nesting; this task exposed it through the Root_Command API
- No breaking changes to existing code - all existing Add_Subcommand calls continue to work
- Space-separated option values (`-m WIP`) have a pre-existing issue unrelated to this task
