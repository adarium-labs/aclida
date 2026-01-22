# Relationships Demo - Constraint System Examples

This directory contains examples demonstrating the **NEW DECLARATIVE CONSTRAINT SYSTEM** for inter-argument validation in Aclida CLI applications.

## Overview

The new constraint system allows you to express complex relationships between command-line arguments declaratively:

- **Mutual exclusion**: Arguments that cannot be used together
- **Dependencies**: Arguments that require other arguments
- **Conditional constraints**: Requirements based on argument values
- **Complex logic**: Boolean combinations (AND/OR/NOT), comparisons, cardinality
- **Declarative rules**: Replace custom validators with one-line constraints!

## Files

### Basic Example (New API)
- **`relationships_demo.adb`** - Demonstrates all constraint types using the new declarative API
- **`relationships_demo_validators.adb`** - DEPRECATED (kept for reference)
- **`relationships_demo_handler.adb`** - Command handler
- **`relationships_demo_types.ads`** - Type definitions

### Advanced Example (New API)
- **`relationships_demo_advanced.adb`** - Showcases advanced capabilities (numeric comparisons, cardinality, etc.)

## The New Declarative API

The new declarative constraint API provides both simple pattern helpers and powerful compositional rules:

```ada
use Aclida.CLI.Validation.Relationships;

-- Simple patterns (same as before, but more flexible)
Add (Constraints, Mutually_Exclusive ([To_Unbounded ("verbose"),
                                       To_Unbounded ("quiet")]));

-- Complex boolean conditions
Add (Constraints,
  Rule (Cond => Equals ("db-host", "prod") and Present ("ssl-enabled"),
        Eff  => Must_Have ([To_Unbounded ("ssl-cert"),
                            To_Unbounded ("ssl-key")]) and
                Must_Not_Have ([To_Unbounded ("debug")]),
        Message => "Production SSL requires certificates and forbids debug"));

-- Numeric comparisons
Add (Constraints,
  Rule (Cond => Greater_Than ("level", "6"),
        Eff  => Must_Have ([To_Unbounded ("output-file")]),
        Message => "High compression requires output file"));

-- Set membership
Add (Constraints,
  Rule (Cond => In_Set ("format", [To_Unbounded ("json"),
                                   To_Unbounded ("xml"),
                                   To_Unbounded ("yaml")]),
        Eff  => Must_Have ([To_Unbounded ("schema")]),
        Message => "Structured formats require schema"));

-- Cardinality constraints
Add (Constraints,
  Rule (Cond => At_Least_N_Present (Input_Files, 3),
        Eff  => Must_Have ([To_Unbounded ("merge-mode")]),
        Message => "3+ inputs require merge mode"));

-- Fluent API
Add (Constraints,
  Requires ("rollback", "snapshot-id")
    .With_Id ("rollback-safety")
    .With_Message ("Rollback requires snapshot ID")
    .As_Warning);
```

**Advantages:**
- ✅ Full boolean logic (AND/OR/NOT)
- ✅ Numeric comparisons (<, >, <=, >=, =, ≠)
- ✅ Set membership checks (∈, ∉)
- ✅ Cardinality constraints (at_least_n, at_most_n, exactly_n)
- ✅ Composite effects (multiple requirements AND forbiddens)
- ✅ Fluent API for customization
- ✅ Type-safe and composable

## Running the Examples

### Basic Demo (New API)

```bash
cd libs/cli/examples/relationships_demo
alr build
./bin/relationships_demo --help

# Valid usage
./bin/relationships_demo --verbose --from-file

# Test constraints
./bin/relationships_demo --verbose --quiet --from-file           # ERROR: mutex
./bin/relationships_demo --encrypt --from-file                   # ERROR: needs --sign
./bin/relationships_demo --compress --from-file                  # ERROR: needs --output
./bin/relationships_demo --login-method=Basic --from-file        # ERROR: needs creds
./bin/relationships_demo --age=15 --nightclub --from-file        # ERROR: age check
```

### Advanced Demo (New API)

```bash
cd libs/cli/examples/relationships_demo
alr build
./bin/relationships_demo_advanced --help

# Valid usage
./bin/relationships_demo_advanced --format=text --output-file=out.txt

# Test advanced constraints
./bin/relationships_demo_advanced --db-host=prod --ssl-enabled   # ERROR: needs SSL certs
./bin/relationships_demo_advanced --compress --level=8           # ERROR: needs output
./bin/relationships_demo_advanced --format=json                  # ERROR: needs schema
./bin/relationships_demo_advanced --production --debug           # ERROR: prod forbids debug
```

## Constraint Types Demonstrated

### 1. Mutual Exclusion
Only one of a set of arguments can be present.

```ada
use Aclida.CLI.Validation.Relationships;

Root.Add_Constraint (App,
  Mutually_Exclusive ([To_Unbounded ("verbose"),
                       To_Unbounded ("quiet")]));
```

### 2. At Least One Required
At least one of a set of arguments must be present.

```ada
use Aclida.CLI.Validation.Relationships;

Root.Add_Constraint (App,
  At_Least_One ([To_Unbounded ("from-file"),
                 To_Unbounded ("from-stdin")]));
```

### 3. Co-Occurring
All or none of a set must be present.

```ada
Root.Add_Constraint (App,
  Co_Occurring ([To_Unbounded ("encrypt"),
                 To_Unbounded ("sign")]));
```

### 4. Requires
One argument requires another.

```ada
Root.Add_Constraint (App,
  Requires ("compress", "output-file"));
```

### 5. Conflicts
Two arguments conflict (bidirectional).

```ada
Root.Add_Constraint (App,
  Conflicts ("json", "xml"));
```

### 6. Value-Based Requirements
Require arguments based on another argument's value.

```ada
Root.Add_Constraint (App,
  When_Value_Requires ("login-method", "basic",
                       [To_Unbounded ("username"),
                        To_Unbounded ("password")]));
```

### 7. Declarative Rules (Replaces Custom Validators!)

The most powerful feature: express complex validation logic declaratively!

**Example - Age Restriction:**
```ada
-- OLD WAY: ~30 lines of custom validator code
-- NEW WAY: One declarative constraint!

Root.Add_Constraint (App,
  Rule (Cond    => Present ("age") and 
                   Less_Than ("age", "18") and
                   Present ("nightclub"),
        Eff     => Fail,
        Message => "--nightclub requires age >= 18"));
```

### 8. Complex Conditions

**Boolean combinations:**
```ada
Add (Constraints,
  Rule (Cond => Present ("age") and Less_Than ("age", "18") and
                Present ("nightclub"),
        Eff  => Fail,
        Message => "Nightclub requires age >= 18"));
```

**Numeric comparisons:**
```ada
Add (Constraints,
  Rule (Cond => Greater_Than ("level", "6"),
        Eff  => Must_Have ([To_Unbounded ("output-file")]),
        Message => "High compression needs output file"));
```

**Set membership:**
```ada
Add (Constraints,
  Rule (Cond => In_Set ("format", Structured_Formats),
        Eff  => Must_Have ([To_Unbounded ("schema")]),
        Message => "Structured formats need schema"));
```

**Cardinality:**
```ada
Add (Constraints,
  Rule (Cond => At_Least_N_Present (Input_Files, 3),
        Eff  => Must_Have ([To_Unbounded ("merge-mode")]),
        Message => "3+ files need merge mode"));
```

**Composite effects:**
```ada
Add (Constraints,
  Rule (Cond => Present ("production"),
        Eff  => Must_Have ([To_Unbounded ("config")]) and
                Must_Not_Have ([To_Unbounded ("debug")]),
        Message => "Production requires config, forbids debug"));
```

## Power of Declarative Constraints

### Replacing Custom Validators

Custom validators are rarely needed with the new API! Here's a dramatic example:

**OLD APPROACH (Custom Validator - ~30 lines):**
```ada
procedure Age_Check
  (Is_Present : not null Argument_Present_Function;
   Get_Value  : Argument_Value_Function;
   Result     : in out Aggregate_Result)
is
   Age_Str : constant String := Get_Value ("age");
   Age     : Natural;
begin
   if Age_Str'Length > 0 and then Is_Present ("nightclub") then
      Age := Natural'Value (Age_Str);
      if Age < 18 then
         Add_Error (Result, "--nightclub requires age >= 18");
      end if;
   end if;
exception
   when Constraint_Error => null;
end Age_Check;

Root.Add_Custom_Validator (App, Age_Check'Access);
```

**NEW APPROACH (Declarative Constraint - 1 line!):**
```ada
use Aclida.CLI.Validation.Relationships;

Add (Constraints,
  Rule (Cond    => Present ("age") and 
                   Less_Than ("age", "18") and
                   Present ("nightclub"),
        Eff     => Fail,
        Message => "--nightclub requires age >= 18"));
```

### Advantages of Declarative Constraints

1. **Concise**: 30 lines → 1 line
2. **Declarative**: Express what you want, not how to check it
3. **Type-safe**: Compile-time structure guarantees
4. **Composable**: Easy to combine conditions with AND/OR/NOT
5. **Maintainable**: Easier to understand and modify
6. **Powerful**: Numeric comparisons, set membership, cardinality

## Architecture

### Formal Foundation

The constraint system is based on formal specification (see `existing/argument-constraints-feature/`):

1. **Condition Language (L_C)**: Boolean expressions over argument state
   - Atomic: present(a), absent(a), val(a) = v, val(a) ∈ S, val(a) < n
   - Composite: c₁ ∧ c₂, c₁ ∨ c₂, ¬c

2. **Effect Language (L_E)**: Required actions
   - require({a₁,...,aₙ}): All must be present
   - require_any({a₁,...,aₙ}): At least one must be present
   - forbid({a₁,...,aₙ}): All must NOT be present

3. **Rules**: Implication semantics
   - r = (condition, effect, message)
   - Semantics: condition → effect
   - Violation: condition is true AND effect is not satisfied

### Implementation

The new implementation uses **Idea 5 (Hybrid approach)**:

- **AST representation**: Conditions and effects are tree structures
- **Pattern helpers**: Common patterns compiled to optimized AST
- **Evaluation engine**: O(n·m) where n = # rules, m = # arguments
- **No dynamic allocation during validation**: All nodes allocated upfront

## Future Enhancements

The architecture supports:

- **Static analysis**: Detect contradictions at compile time
- **Rule introspection**: Generate documentation from rules
- **Explanation mode**: "Why did this constraint fail?"
- **Warning vs Error**: Distinguish severity levels
- **Rule priorities**: Control evaluation order
- **SAT solver integration**: Complex consistency checks

## References

- **Formal specification**: `existing/argument-constraints-feature/formal-specification-argument-constraints.md`
- **Design rationale**: `existing/argument-constraints-feature/possible-solution-argument-constraints.md`
- **New API examples**: `existing/argument-constraints-feature/new-api-examples.md`
- **Implementation**: `libs/cli/src/aclida-cli-validation-relationships.{ads,adb}`

## Support

For questions or issues:
- GitHub Issues: https://github.com/aclida/aclida
- Documentation: https://aclida.dev/docs
