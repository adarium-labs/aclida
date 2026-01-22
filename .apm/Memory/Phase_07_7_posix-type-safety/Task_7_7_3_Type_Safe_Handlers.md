# Task 7.7.3 - Implement Type-Safe Handler Values

## Status: COMPLETED

## Execution Summary

Parser now auto-converts option/argument values to their declared types during parsing. Handlers receive type-safe values directly through `Argument_Access` references stored in the execution context.

## Changes Made

### Core Implementation

#### `libs/cli/src/aclida-cli-commands-root_command.adb`
- Added `use type Args.Argument_Access;` for comparison operators
- Modified option processing (Step 7.4) to:
  - Track matched `Argument_Access` during name resolution
  - Call `Add_Value_From_String` on matched typed arguments (triggers type conversion)
  - Store typed argument reference in context via `Add_Typed_Arg_Ref`
- Added Step 7.4.1: Ensure all registered typed args have references in context for default value access

#### `libs/cli/src/aclida-cli-context.ads`
- Added `with Aclida.CLI.Arguments;` import
- Added `package Args renames Aclida.CLI.Arguments;`
- Added `Max_Typed_Args : constant := 64;`
- Added storage types:
  - `Typed_Arg_Entry` record (Name + Argument_Access reference)
  - `Typed_Arg_Array` and `Typed_Args_Storage`
- Added `Typed_Args` field to `Execution_Context` record
- Added procedure `Add_Typed_Arg_Ref` (SPARK_Mode => Off)
- Added function `Get_Argument_Ref` (SPARK_Mode => Off)
- Added function `Has_Typed_Arg` (SPARK_Mode => Off)

#### `libs/cli/src/aclida-cli-context.adb`
- Added `use type Args.Argument_Access;`
- Updated `Create_Context` to initialize `Typed_Args` field
- Implemented `Add_Typed_Arg_Ref` procedure
- Implemented `Get_Argument_Ref` function (case-insensitive lookup)
- Implemented `Has_Typed_Arg` function (case-insensitive lookup)

### Example Refactoring

#### `libs/cli/examples/options_demo/src/options_demo_handler.adb`
**Before (manual string conversion):**
```ada
Port_Str := Ctx.Get_Option_Or (Context, "port", "8080");
Port_Value := Types.Port_Number'Value (Port_Str);  -- Manual conversion
```

**After (type-safe access):**
```ada
Port_Value := Types.Port_Options.Get_Value
  (Ctx.Get_Argument_Ref (Context, "port"));
-- Direct typed value, no manual conversion
```

### Tests Added

#### `libs/cli/tests/src/aclida_execution_tests.ads/.adb`
- `Test_Typed_Arg_Access` - Adding and retrieving typed argument references
- `Test_Typed_Arg_Default_Value` - Accessing default values through typed args
- `Test_Has_Typed_Arg` - Checking if typed arg exists (case-insensitive)
- `Test_Typed_Arg_Not_Found` - Returns null for non-existent arg

## API Usage Pattern

```ada
-- Handler receives typed value directly:
Port_Value : constant Port_Number :=
  Port_Args.Get_Value (Ctx.Get_Argument_Ref (Context, "port"));
```

## Type Conversion Flow

1. User provides `--port=1234` on command line
2. Parser matches option to registered `Argument_Access` in `Custom_Args`
3. `Add_Value_From_String` called on typed argument (polymorphic dispatch)
4. For `Integer_Option`, converts "1234" to `Port_Number` and stores typed value
5. Reference stored in context via `Add_Typed_Arg_Ref`
6. Handler retrieves via `Get_Argument_Ref` + typed package's `Get_Value`

## Verification

- All 502 tests pass
- options_demo works with defaults, custom values, and all option syntax variants
- Type conversion errors caught during parsing (not in handler)

## Files Modified

1. `libs/cli/src/aclida-cli-commands-root_command.adb`
2. `libs/cli/src/aclida-cli-context.ads`
3. `libs/cli/src/aclida-cli-context.adb`
4. `libs/cli/examples/options_demo/src/options_demo_handler.adb`
5. `libs/cli/tests/src/aclida_execution_tests.ads`
6. `libs/cli/tests/src/aclida_execution_tests.adb`

## Notes

- SPARK_Mode => Off used for typed argument storage/access (class-wide access types)
- Backward compatible: existing string-based accessors still work
- Sets up foundation for Task 7.7.4 (type conversion error handling at parse time)
