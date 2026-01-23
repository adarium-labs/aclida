# Relationships Demo - Type-Safe Constraint System

This example demonstrates inter-argument validation using Aclida's **two-level constraint API**.

## Overview

The Aclida CLI framework provides two complementary APIs for constraint validation:

### 1. **Relationship API** (for flag-only constraints)
Simple pattern helpers for common flag relationships:
- `Mutually_Exclusive` - Only one flag from a set
- `At_Least_One` - At least one flag required
- `Co_Occurring` - All or none
- `Requires` - One flag requires another
- `Conflicts` - Two flags cannot coexist

### 2. **Typed Constraint API** (for value-based constraints)
Type-safe constraints on option values:
- ✅ **Compile-time type checking** - No string typos
- ✅ **Automatic error messages** - Generated from constraints
- ✅ **Ergonomic helpers** - Concise syntax
- ✅ **Runtime efficiency** - No string parsing

## Files

- **`relationships_demo.adb`** - Main example showcasing both APIs
- **`relationships_demo_handler.adb`** - Command handler
- **`relationships_demo_types.ads`** - Typed option definitions

## Running the Example

```bash
cd libs/cli/examples/relationships_demo
alr build
./bin/relationships_demo --help

# Valid usage
./bin/relationships_demo --verbose --from-file

# Test various constraints
./bin/relationships_demo --verbose --quiet --from-file           # ERROR: mutually exclusive
./bin/relationships_demo --encrypt --from-file                   # ERROR: needs --sign
./bin/relationships_demo --login-method=basic --from-file        # ERROR: needs credentials
./bin/relationships_demo --age=15 --nightclub --from-file        # ERROR: age < 18
./bin/relationships_demo --mode=restricted --admin --from-file   # ERROR: admin forbidden
```

## API Examples

### Flag-Only Constraints (Relationship API)

```ada
use Aclida.CLI.Validation.Relationships;

-- Mutually exclusive flags
Root.Add_Constraint (App,
  Mutually_Exclusive ([To_Unbounded_String ("verbose"),
                       To_Unbounded_String ("quiet")]));

-- Require at least one
Root.Add_Constraint (App,
  At_Least_One ([To_Unbounded_String ("from-file"),
                 To_Unbounded_String ("from-stdin")]));

-- Co-occurring (all or none)
Root.Add_Constraint (App,
  Co_Occurring ([To_Unbounded_String ("encrypt"),
                 To_Unbounded_String ("sign")]));

-- One requires another
Root.Add_Constraint (App,
  Requires ("compress", "output-file"));

-- Conflicts
Root.Add_Constraint (App,
  Conflicts ("json", "xml"));
```

### Value-Based Constraints (Typed API)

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
    [To_String_Type("username"), To_String_Type("password")]));

-- Integer constraint: If age < 18, forbid nightclub
Root.Add_Constraint (App,
  Age_Options.When_Less_Than_Forbids(
    Age_Option, 18,
    [To_String_Type("nightclub")]));

-- Float constraint: If temperature > 100.0, require cooling
Root.Add_Constraint (App,
  Temp_Options.When_Greater_Than_Requires(
    Temp_Option, 100.0,
    [To_String_Type("cooling-system")]));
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
-- ❌ Old API: String-based (typos not caught)
When_Value_Requires("login-method", "Basix", ...)  -- Typo!

-- ✅ New API: Type-checked
Login_Method_Options.When_Value_Requires(
  Login_Method_Option, Basix, ...)  -- Compile error: Basix not in Login_Method
```

### Automatic Error Messages
```ada
-- ❌ Old API: Manual message
Rule (Cond => Present("age") and Less_Than("age", "18"),
      Eff  => Must_Not_Have(["nightclub"]),
      Message => "Nightclub requires age >= 18")  -- Manually written

-- ✅ New API: Auto-generated
Age_Options.When_Less_Than_Forbids(Age_Option, 18, ["nightclub"])
-- Generates: "Forbidden option --nightclub is not allowed [when age < 18]"
```

### Concise Syntax
```ada
-- ❌ Old API: Verbose
Root.Add_Constraint (App,
  Rule (Cond => Present(Age_Option) and
                Age_Options.Constraints(Age_Option).Less_Than(18) and
                Present(Nightclub_Flag),
        Eff  => Fail));

-- ✅ New API: Concise
Root.Add_Constraint (App,
  Age_Options.When_Less_Than_Forbids(Age_Option, 18, ["nightclub"]));
```

## Architecture Highlights

### Type Flow
```
User Code (compile-time)
   ↓
Type-Safe API: Age_Options.When_Less_Than_Forbids(Age, 18, ["nightclub"])
   ↓
Typed Constraint: Stores comparison + typed value
   ↓
Polymorphic Storage: Condition_Interface_Ref
   ↓
Runtime Evaluation:
   1. Extract typed value from option
   2. Perform typed comparison
   3. Evaluate effect if condition true
   ↓
Result: Pass/Fail + Error Messages
```

### Design Philosophy
- **Use the right tool**: Relationship API for flags, Typed API for values
- **Type safety first**: Catch errors at compile time
- **Ergonomic**: Minimal boilerplate
- **Automatic**: Generate error messages from constraints
- **Consistent**: Same patterns across all numeric types

## When to Use Which API

| Use Case | API | Example |
|----------|-----|---------|
| Flag presence rules | Relationship | `Mutually_Exclusive(["verbose", "quiet"])` |
| Enum value constraints | Typed | `Login_Options.When_Value_Requires(...)` |
| Integer comparisons | Typed | `Age_Options.When_Less_Than_Forbids(...)` |
| Float ranges | Typed | `Temp_Options.When_In_Range_Requires(...)` |
| Complex boolean logic | Manual | `Rule(Cond => A and (B or not C), ...)` |

## Support

- **GitHub**: https://github.com/aclida/aclida
- **Documentation**: https://aclida.dev/docs
- **Issues**: https://github.com/aclida/aclida/issues
