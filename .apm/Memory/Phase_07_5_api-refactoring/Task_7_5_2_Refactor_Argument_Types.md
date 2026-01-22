# Task 7.5.2 - Refactor Argument Types with Abstract Base

## Status: COMPLETED

## Objective
Create a polymorphic argument type hierarchy with an abstract base for all argument types, enabling `Add_Argument(Command, Argument_Access)` to work with any argument type and supporting automatic help generation via dispatching operations.

## Implementation Summary

### Step 1: Abstract_Argument Base Package
- Created `Abstract_Argument` abstract tagged type in `aclida-cli-arguments.ads`
- Defined common interface: `Get_Name`, `Get_Description`, `Is_Required`, `Is_Variadic`, `Get_Arity`
- Added abstract primitives: `Is_Set`, `Add_Value_From_String`, `Reset`, `Validate`
- Added help generation primitives: `Get_Allowed_Values_Description`, `Get_Default_Value_As_String`
- Added property setters: `Set_Name`, `Set_Description`, `Set_Arity` for derived type initialization
- Created `Argument_Access` class-wide access type for polymorphic storage

### Step 2: Concrete Argument/Option/Flag Types
- **Argument**: Concrete type for positional arguments with string value storage
- **Option**: Extends Argument with `Short_Name` support (e.g., `-p`, `--port`)
- **Flag**: Boolean flags with negation support (`--no-X`), occurrence counting, and default values
- Factory functions: `New_Argument`, `New_Option`, `New_Flag` returning `Argument_Access` or `Flag_Access`
- Value accessors: `Get_Value`, `Get_Values`, `Get_Flag`, `Get_Flag_Count`
- Type checking: `Is_Flag`, `Is_Argument`, `Is_Option`

### Step 3: Typed Generic Package
- Created `Typed` generic package nested in `Aclida.CLI.Types.Constrained`
- Generic parameters:
  - `Value_T`: The Ada type for parsed values
  - `Parse_Results`: Instantiation of `CLI.Types.Parse_Results` for `Value_T`
  - `From_String`: Parsing function
  - `To_String`: Display function
  - `Allowed_Image`: Type description for help text
  - `Validate_Value`: Domain validation function
- **Typed_Argument**: Extends `Argument` with typed value storage
- **Typed_Option**: Extends `Option` with typed value storage
- Factory functions: `Create`, `Create_Option` returning polymorphic `Argument_Access`
- Validator support: `Add_Validator`, `Validate_With_Context`
- Value accessors: `Get_Value`, `Get_Values`, `Has_Value`, `Iterate_Values`

## Files Modified

### Core Files
- `libs/cli/src/aclida-cli-arguments.ads` - Polymorphic type hierarchy definition
- `libs/cli/src/aclida-cli-arguments.adb` - Implementation of all primitives
- `libs/cli/src/aclida-cli-types-constrained.ads` - Added Typed generic package
- `libs/cli/src/aclida-cli-types-constrained.adb` - Typed generic implementation

## Key Design Decisions

1. **Inheritance Hierarchy**:
   - `Abstract_Argument` (abstract) -> `Argument` (concrete) -> `Option` (concrete)
   - `Abstract_Argument` (abstract) -> `Flag` (concrete)
   - `Argument` -> `Typed_Argument`, `Option` -> `Typed_Option` (in Typed generic)

2. **Property Access via Setters**:
   - Private record fields in parent types are not visible in child packages
   - Added `Set_Name`, `Set_Description`, `Set_Arity`, `Set_Short_Name` for derived type initialization
   - Derived types call parent implementations for `Add_Value_From_String` and `Reset`

3. **Polymorphic Storage**:
   - All factory functions return `Argument_Access` for uniform handling
   - `Flag_Access` provided for flag-specific operations
   - `To_Argument_Access` conversion for flags

4. **Validation Integration**:
   - Uses `Aclida.CLI.Types.Validation_Result` for consistency
   - Type-level validation via generic parameter
   - Instance-level validators via `Argument_Validator_Function`

## Test Results
- All 428 CLI tests pass
- All examples build successfully
- Backward compatibility maintained with existing child packages (Integers, Floats, etc.)

## Dependencies
- `Aclida.CLI.Arity` - Existing arity specification
- `Aclida.CLI.Types` - Validation_Result, Parse_Results
- `SPARK.Containers.Formal.Unbounded_Vectors` - Value storage
- `Aclida.String_Types` - String_Type, Empty_String

## Notes
- Child packages (Integers, Floats, Modular, Fixed_Point, Enumerations) continue to work with their own holder types
- Future work could migrate child packages to use the Typed generic for additional polymorphism benefits
- The Typed generic provides a template for creating new constrained type packages
