---
task_id: "Task 7.6.4"
task_title: "Fix Help Display for Custom Option Long Names"
agent: "Agent_UX"
status: "completed"
important_findings: true
compatibility_issues: false
ad_hoc_delegation: false
---

# Task 7.6.4: Fix Help Display for Custom Option Long Names

## Summary

Fixed help generation in `Root_Command.Generate_Help` to properly display `<VALUE>` placeholder for options (non-flags). Updated padding width from 16 to 24 characters to match the standard help system.

## Details

### Root Cause

The `Generate_Help` function in `libs/cli/src/aclida-cli-commands-root_command.adb` was missing the logic to add `<VALUE>` placeholder for options. The code correctly handled negatable flags but never checked if the argument was an option that required a value indicator.

### Changes Made

1. **Added `<VALUE>` placeholder for options** (lines 572-575):
   ```ada
   --  Add value placeholder for options (non-flags)
   if not Args.Is_Flag (Arg) then
      Append (Name_Part, " <VALUE>");
   end if;
   ```

2. **Increased padding width from 16 to 24 chars** (line 580-581):
   ```ada
   Padding : constant Natural :=
     (if Name_Str'Length < 24 then 24 - Name_Str'Length else 2);
   ```

3. **Updated hardcoded help/version flags** (lines 568, 571) to use consistent 24-char alignment.

### Files Modified

- `libs/cli/src/aclida-cli-commands-root_command.adb`

## Output

Help output now correctly displays:
```
Options:
  -h, --help              Display this help message and exit
  -V, --version           Display version information and exit
  -p, --port <VALUE>      Server port number
  -f, --format <VALUE>    Output format
```

## Important Findings

**Pre-existing bug discovered in `Args.New_Option`**: The function uses a local access type `type Option_Access is access all Option` inside the function body. When converting to `Argument_Access` on return, the `Name` field appears empty. This is likely an Ada accessibility issue with local access types. The typed options packages (e.g., `Constrained.Integers.Typed_Options.Create_Option`) work correctly because they use `Set_Name` procedure instead of direct assignment.

This bug does not affect the current fix since production code uses the typed options packages. A separate task should be created to fix `Args.New_Option`.

## Issues

None blocking. The discovered `Args.New_Option` bug is pre-existing and unrelated to this fix.

## Next Steps

1. Consider creating a follow-up task to fix `Args.New_Option` local access type issue
2. The fix is complete and verified with options_demo
