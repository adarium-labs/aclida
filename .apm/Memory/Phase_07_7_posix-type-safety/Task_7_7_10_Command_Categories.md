# Task 7.7.10: Command Categories for Help Organization

## Status: COMPLETED

## Summary
Implemented command category support for organizing help output, similar to Docker's command grouping. Commands can now be assigned to categories which are displayed with headers in help output.

## Implementation Details

### Step 1: Category Field
- Added `Category : Ops.Unbounded_String` field to `Command` record in `aclida-cli-command.ads:155`
- Added accessor functions `Get_Category` and `Has_Category`
- Default value is empty string (uncategorized)

### Step 2: Setter API
- Added `Set_Category` procedure to base Command type (`aclida-cli-command.ads:348-355`)
- Added `Set_Category` and `Get_Category` to Root_Command for Command_Id access (`aclida-cli-commands-root_command.ads:270-294`)

### Step 3 & 4: Help Generation with Category Grouping
- Refactored subcommands section in `Generate_Help_Internal` (`aclida-cli-commands-root_command.adb:1007-1148`)
- Categories are sorted alphabetically before display
- Categorized commands appear first with their category headers
- Uncategorized commands appear under "Commands:" header at end

### Step 5: Tests
Added 5 new tests to `aclida_root_command_tests`:
- `Test_Set_Get_Category` - Basic API
- `Test_Multiple_Categories_In_Help` - Multiple category headers
- `Test_Mixed_Categorized_Uncategorized` - Mixed handling
- `Test_Uncategorized_Commands_Header` - Default behavior
- `Test_Category_Alphabetical_Order` - Sort verification

All 591 tests pass (including 5 new category tests).

### Step 6: Example Update
Updated `package_manager_app` example with categories:
- Package Commands: install, remove, update
- Discovery Commands: search, list, info

## Files Modified
- `libs/cli/src/aclida-cli-command.ads`
- `libs/cli/src/aclida-cli-command.adb`
- `libs/cli/src/aclida-cli-commands-root_command.ads`
- `libs/cli/src/aclida-cli-commands-root_command.adb`
- `libs/cli/tests/src/aclida_root_command_tests.ads`
- `libs/cli/tests/src/aclida_root_command_tests.adb`
- `libs/cli/examples/package_manager_app/src/package_manager_app.adb`

## Usage Example
```ada
Root.Add_Subcommand (App, Install_Cmd, Install_Id, Handler'Access);
Root.Set_Category (App, Install_Id, To_String_Type ("Package Commands:"));
```

## Help Output Format
```
Package Commands:
  install           Install a package
  remove            Remove a package

Registry Commands:
  login             Log in to a registry

Commands:
  help              Display help for a command
```

## Flags
- important_findings: false
- compatibility_issues: false
- ad_hoc_delegation: false
