# Relationships Demo - Type-Safe Constraint System

This example demonstrates inter-argument validation using Aclida's constraint validation system.

## Overview

The Aclida CLI framework provides a comprehensive constraint validation API with two main approaches:

### 1. **Relationship Patterns** (for flag-only constraints)
Simple pattern helpers for common flag relationships:
- `Mutually_Exclusive` - Only one flag from a set
- `At_Least_One` - At least one flag required
- `Co_Occurring` - All or none
- `Requires` - One flag requires another
- `Conflicts` - Two flags cannot coexist

### 2. **Typed Constraint Helpers** (for value-based constraints)
Type-safe constraints on option values:
- **Compile-time type checking** - No string typos
- **Automatic error messages** - Generated from constraints
- **Ergonomic helpers** - Concise syntax
- **Runtime efficiency** - No string parsing

## Files

- **`relationships_demo.adb`** - Main example showcasing constraint patterns
- **`relationships_demo_handler.adb`** - Command handler
- **`relationships_demo_types.ads`** - Typed option definitions

## Running the Example

```bash
cd libs/cli/examples/relationships_demo
alr build
./bin/relationships_demo --help

# Valid usage (--ssl or --debug is always required by the VCAR `Always` rule)
./bin/relationships_demo --verbose --from-file --debug

# Test various constraints (exit 2; each command satisfies the other rules,
# so it reports exactly the announced error)
./bin/relationships_demo --verbose --quiet --from-file --ssl --cert --key  # ERROR: mutually exclusive
./bin/relationships_demo --encrypt --from-file --debug            # ERROR: needs --sign
./bin/relationships_demo --login-method=basic --from-file --debug # ERROR: needs credentials
./bin/relationships_demo --age=15 --nightclub --from-file --debug # ERROR: age < 18
./bin/relationships_demo --mode=restricted --admin --from-file --debug  # ERROR: admin forbidden
./bin/relationships_demo --from-file                             # ERROR: --ssl or --debug required
```

## API Examples

### Flag-Only Constraints (Relationship Patterns)

```ada
use Aclida.CLI.Validation.Typed_Relationships;

-- Mutually exclusive flags
Root.Add_Constraint (App,
  Mutually_Exclusive ([Argument_Access (Verbose_Flag),
                       Argument_Access (Quiet_Flag)]));

-- Require at least one
Root.Add_Constraint (App,
  At_Least_One ([Argument_Access (From_File_Flag),
                 Argument_Access (From_Stdin_Flag)]));

-- Co-occurring (all or none)
Root.Add_Constraint (App,
  Co_Occurring ([Argument_Access (Encrypt_Flag),
                 Argument_Access (Sign_Flag)]));

-- One requires another
Root.Add_Constraint (App,
  Requires (Argument_Access (Compress_Flag),
            Argument_Access (Output_File_Flag)));

-- Conflicts
Root.Add_Constraint (App,
  Conflicts (Argument_Access (Json_Flag),
             Argument_Access (Xml_Flag)));
```

### Value-Based Constraints (Typed Helpers)

First, define typed options:

```ada
-- In your types package
type Login_Method is (None, Basic, Bearer, OAuth);
package Login_Method_Options is new Enumerations (T => Login_Method);

Login_Method_Option : Argument_Access := Login_Method_Options.Create_Option
  (Long_Name   => To_String_Type ("login-method"),
   Short_Name  => 'l',
   Description => To_String_Type ("Authentication method"),
   Default     => None);
```

Then use the typed constraint helpers:

```ada
-- Enum constraint: If login-method=Basic, require username and password
Root.Add_Constraint (App,
  Login_Method_Options.When_Value_Requires(
    Login_Method_Option, Basic,
    [Argument_Access(Username_Flag), Argument_Access(Password_Flag)]));

-- Integer constraint: If age < 18, forbid nightclub
Root.Add_Constraint (App,
  Age_Options.When_Less_Than_Forbids(
    Age_Option, 18,
    [Argument_Access(Nightclub_Flag)]));

-- Float constraint: If temperature > 100.0, require cooling
Root.Add_Constraint (App,
  Temp_Options.When_Greater_Than_Requires(
    Temp_Option, 100.0,
    [Argument_Access(Cooling_Flag)]));
```

## Available Typed Helpers

### For Enumerations
- `When_Value_Requires(Option, Value, Required_Args)`
- `When_Value_Forbids(Option, Value, Forbidden_Args)`

### For Numeric Types (Integer, Float, Fixed_Point, Modular)
- `When_Less_Than_Requires(Option, Threshold, Required_Args)`
- `When_Less_Than_Forbids(Option, Threshold, Forbidden_Args)`
- `When_Greater_Than_Requires(Option, Threshold, Required_Args)`
- `When_Greater_Than_Forbids(Option, Threshold, Forbidden_Args)`
- `When_In_Range_Requires(Option, Min, Max, Required_Args)`
- `When_In_Range_Forbids(Option, Min, Max, Forbidden_Args)`

## Constraints Demonstrated

| Constraint | Type | Description |
|-----------|------|-------------|
| `--verbose` XOR `--quiet` | Flag | Mutually exclusive |
| `--from-file` OR `--from-stdin` | Flag | At least one required |
| `--encrypt` IFF `--sign` | Flag | Co-occurring (both or neither) |
| `--compress` → `--output-file` | Flag | Requires |
| `--json` ⊥ `--xml` | Flag | Conflicts |
| `login-method=Basic` → `username ∧ password` | Enum | Value-based requirement |
| `mode=Restricted` → `¬admin` | Enum | Value-based restriction |
| `age < 18` → `¬nightclub` | Integer | Numeric constraint |

## Benefits of Typed Constraints

### Compile-Time Safety
```ada
-- Type-checked enum values
Login_Method_Options.When_Value_Requires(
  Login_Method_Option, Basic, ...)  -- 'Basic' is checked at compile time

-- Type-checked numeric values
Age_Options.When_Less_Than_Forbids(
  Age_Option, 18, ...)  -- 18 must be valid Age_Range value
```

### Automatic Error Messages
```ada
-- Constraint generates clear error messages automatically
Age_Options.When_Less_Than_Forbids(Age_Option, 18, [Argument_Access(Nightclub_Flag)])
-- Generates: "Forbidden option --nightclub is not allowed
--             [when (option --age is present) and (option --age < 18)]"
```

### Concise Syntax
```ada
-- Clean, declarative constraint definition
Root.Add_Constraint (App,
  Age_Options.When_Less_Than_Forbids(Age_Option, 18, [Argument_Access(Nightclub_Flag)]));
```

## Architecture Highlights

### Type Flow
```mermaid
flowchart TD
    A[User Code - compile-time] --> B[Type-Safe API: Age_Options.When_Less_Than_Forbids]
    B --> C[Typed Constraint: Stores comparison + typed value]
    C --> D[Polymorphic Storage: Condition_Interface_Ref]
    D --> E[Runtime Evaluation]
    E --> E1[1. Extract typed value from option]
    E1 --> E2[2. Perform typed comparison]
    E2 --> E3[3. Evaluate effect if condition true]
    E3 --> F[Result: Pass/Fail + Error Messages]
```

### Design Philosophy
- **Use the right tool**: Relationship patterns for flags, Typed helpers for values
- **Type safety first**: Catch errors at compile time
- **Ergonomic**: Minimal boilerplate
- **Automatic**: Generate error messages from constraints
- **Consistent**: Same patterns across all numeric types

## When to Use Which Approach

| Use Case | Approach | Example |
|----------|----------|---------|
| Flag presence rules | Relationship Patterns | `Mutually_Exclusive([Verbose_Flag, Quiet_Flag])` |
| Enum value constraints | Typed Helpers | `Login_Options.When_Value_Requires(...)` |
| Integer comparisons | Typed Helpers | `Age_Options.When_Less_Than_Forbids(...)` |
| Float ranges | Typed Helpers | `Temp_Options.When_In_Range_Requires(...)` |
| Complex boolean logic | Manual Rule Building | `Rule(Cond => A and (B or not C), ...)` |
