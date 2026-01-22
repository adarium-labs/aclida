# Typed Constraints - Usage Examples

**Status**: Implemented (Phases 1-3 complete)  
**Date**: 2026-01-22

## Overview

The typed constraints system allows you to write type-safe constraint rules for CLI arguments with compile-time validation of constraint values.

## Basic Setup

```ada
with Aclida.CLI.Validation.Constraints;
use Aclida.CLI.Validation.Constraints;

-- Define your types
type Age_Range is range 0 .. 150;
type Login_Method is (None, Basic, Bearer, OAuth);

-- Instantiate option packages
package Age_Options is new Aclida.CLI.Types.Constrained.Integers
  (T => Age_Range);

package Login_Options is new Aclida.CLI.Types.Constrained.Enumerations
  (T => Login_Method);

-- Create options
Age_Option : Argument_Access := Age_Options.Create_Option
  (Long_Name   => "age",
   Short_Name  => 'a',
   Description => "User age");

Method_Option : Argument_Access := Login_Options.Create_Option
  (Long_Name   => "login-method",
   Short_Name  => 'l',
   Description => "Authentication method",
   Default     => None);

Nightclub_Flag : Argument_Access := Flags.Create_Flag
  (Long_Name   => "nightclub",
   Description => "Enter nightclub mode");
```

## Example 1: Simple Integer Constraint

Prevent users under 18 from using the `--nightclub` flag:

```ada
Root.Add_Constraint (App,
  Rule (Cond => Present(Age_Option) and
                Age_Options.Constraints(Age_Option).Less_Than(18) and
                Present(Nightclub_Flag),
        Eff  => Fail));
```

**Auto-generated error message:**
```
Option --age (value: 15) must be >= 18 when --nightclub is present
```

## Example 2: Enum-Based Dependency

When login method is Basic, require username and password:

```ada
Root.Add_Constraint (App,
  Rule (Cond => Login_Options.Constraints(Method_Option).Equals(Basic),
        Eff  => Must_Have(Args("username", "password"))));
```

**Auto-generated error message:**
```
Required options --username and --password are missing
```

## Example 3: Range Validation

Ensure port number is in privileged range:

```ada
type Port_Number is range 0 .. 65_535;
package Port_Options is new Aclida.CLI.Types.Constrained.Integers
  (T => Port_Number);

Port_Option : Argument_Access := Port_Options.Create_Option(...);

Root.Add_Constraint (App,
  Rule (Cond => Present(Port_Option) and
                Port_Options.Constraints(Port_Option).In_Range(1, 1023),
        Eff  => Fail_With_Message("Privileged ports require root access")));
```

## Example 4: Mutual Exclusion

Prevent conflicting flags:

```ada
Root.Add_Constraint (App,
  Rule (Cond => Present(Verbose_Flag) and Present(Quiet_Flag),
        Eff  => Fail_With_Message("--verbose and --quiet are mutually exclusive")));
```

## Example 5: Complex Condition

Multiple checks combined with logical operators:

```ada
Root.Add_Constraint (App,
  Rule (Cond => Present(Age_Option) and
                (Age_Options.Constraints(Age_Option).Less_Than(18) or
                 Age_Options.Constraints(Age_Option).Greater_Than(65)) and
                Present(Extreme_Sports_Flag),
        Eff  => Fail_With_Message("Extreme sports require age 18-65")));
```

## Example 6: Floating-Point Constraints

Temperature validation:

```ada
type Temperature is digits 6 range -273.15 .. 1_000_000.0;
package Temp_Options is new Aclida.CLI.Types.Constrained.Floats
  (T => Temperature);

Temp_Option : Argument_Access := Temp_Options.Create_Option(...);

Root.Add_Constraint (App,
  Rule (Cond => Temp_Options.Constraints(Temp_Option).Less_Than(273.15),
        Eff  => Fail_With_Message("Temperature cannot be below absolute zero")));
```

## Available Constraint Methods

### Integer Types
- `Less_Than(value)`
- `Less_Or_Equal(value)`
- `Greater_Than(value)`
- `Greater_Or_Equal(value)`
- `Equals(value)`
- `Not_Equals(value)`
- `In_Range(min, max)`

### Enumeration Types
- `Equals(value)`
- `Not_Equals(value)`

### Floating-Point Types
Same as Integer types

### Fixed-Point Types
Same as Integer types

### Modular Types
Same as Integer types

## Condition Operators

- `and` - Both conditions must be true
- `or` - At least one condition must be true
- `not` - Negate a condition

## Effect Constructors

- `Must_Have(Args(...))` - Require all listed arguments
- `Must_Have_One(Args(...))` - Require at least one listed argument
- `Must_Not_Have(Args(...))` - Forbid all listed arguments
- `Fail` - Unconditional failure
- `Fail_With_Message(msg)` - Unconditional failure with custom message

## Helper Functions

### Args() Helper

The `Args()` helper constructs String_Type_Array from string literals:

```ada
Must_Have(Args("username"))
Must_Have(Args("username", "password"))
Must_Have(Args("host", "port", "database"))
```

### Present() / Absent()

Check if options are present:

```ada
Present(Age_Option)      -- Check typed option
Present("age")           -- Check by name (string)
Absent(Debug_Flag)       -- Check option not present
```

## Benefits

1. **Compile-time type checking**: `Less_Than(18)` ensures 18 is valid for Age_Range
2. **Auto-generated messages**: No need to write error messages manually
3. **Clean syntax**: Natural Ada operators (and, or, not)
4. **Type safety**: Cannot mix incompatible types
5. **IDE support**: Autocomplete and documentation

## Migration from String-Based API

**Before (Phase 5 will remove this):**
```ada
Add (Constraints,
  Rule (Cond    => Present ("age") and Less_Than ("age", "18"),
        Eff     => Must_Not_Have (("nightclub",)),
        Message => "--nightclub requires age >= 18"));
```

**After (Phases 1-3 complete):**
```ada
Root.Add_Constraint (App,
  Rule (Cond => Present(Age_Option) and
                Age_Options.Constraints(Age_Option).Less_Than(18) and
                Present(Nightclub_Flag),
        Eff  => Fail));
-- Message auto-generated!
```
