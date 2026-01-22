# Memory Log: Task 7.7.9 - Show Allowed Values and Deprecation in Help

## Task Summary
Implemented display of allowed values and deprecation markers in help output for options, flags, and commands.

## Changes Made

### Step 1: Allowed Values Display for Options
**File:** `libs/cli/src/aclida-cli-commands-root_command.adb`
- Added allowed values display on a separate line below description with "Allowed: " prefix
- Added arity description after main description (e.g., "(optional)", "(required)")
- Added default value display after arity as `[default: value]`
- Format: `Description (DEPRECATED: msg) (arity) [default: val]` then `Allowed: values` on next line

### Step 2: Deprecation for Options and Flags
**File:** `libs/cli/src/aclida-cli-commands-root_command.adb`
- Added deprecation marker display for options and flags
- Format: `(DEPRECATED: message)` or `(DEPRECATED)` if no message
- Inserted after description, before arity

### Step 3: Deprecation for Commands
**Files:**
- `libs/cli/src/aclida-cli-command.ads` - Added `Deprecated` and `Deprecated_Msg` fields to Command record
- `libs/cli/src/aclida-cli-command.adb` - Added `Set_Deprecated` procedure and initialization
- `libs/cli/src/aclida-cli-commands-root_command.adb` - Display deprecation in subcommands section

### Step 4: Consistent Formatting
**File:** `libs/cli/src/aclida-cli-help.adb`
- Updated `Format_Option_Or_Flag`, `Format_Flag`, `Format_Argument`, `Build_Subcommands_Section`
- Changed placeholder from `<allowed_values>` to `<VALUE>`
- Changed "Allowed values:" to "Allowed:" for consistency
- Reordered: Description → Deprecation → Arity → Default, then Allowed on next line

### Step 5: Tests
**File:** `libs/cli/tests/src/aclida_help_tests.adb`
- Added `Allowed_Deprecation_Test_Case` with 4 test procedures:
  - `Test_Option_Allowed_Values_Display`
  - `Test_Deprecated_Option_Display`
  - `Test_Deprecated_Flag_Display`
  - `Test_Deprecated_Command_Display`
- All 586 tests pass

### Step 6: Examples
**Files:**
- `libs/cli/examples/validation_app/src/validation_app_types.ads` - Added `Old_Verbose_Flag` deprecated flag
- `libs/cli/examples/validation_app/src/validation_app.adb` - Registered the deprecated flag
- `libs/cli/examples/git_like_app/src/git_like_app.adb` - Added deprecated `checkout` command

## Design Decisions

1. **Allowed values on separate line:** User feedback preferred allowed values below description for readability, especially for enums with many values.

2. **Order of elements:** Description → Deprecation → Arity → Default → (newline) Allowed values

3. **Deprecation format:** `(DEPRECATED: message)` with message, or just `(DEPRECATED)` without.

4. **Default value hiding:** Hide default for boolean flags (always false) to avoid clutter.

## Key Code Patterns

```ada
--  Deprecation marker
if Is_Deprecated then
   if Depr_Msg'Length > 0 then
      Append (Result, " (DEPRECATED: " & Depr_Msg & ")");
   else
      Append (Result, " (DEPRECATED)");
   end if;
end if;

--  Allowed values on separate line
if Allowed_Values'Length > 0 then
   Append (Result, String'(1 .. Opt_Width + 2 => ' '));
   Append (Result, "Allowed: " & Allowed_Values);
   Append (Result, LF);
end if;
```

## Testing Notes
- Used `Par.Def_Option` pattern for creating options in tests (more reliable than `Arg.New_Option`)
- Used `Arg.New_Argument` for positional arguments
- Test output verified through string matching

## Related Tasks
- Task 7.7.8: POSIX-compliant short option character set (prerequisite)
- Task 7.7.10: TBD

## Status
**COMPLETED** - All steps executed successfully, tests pass, examples updated.
