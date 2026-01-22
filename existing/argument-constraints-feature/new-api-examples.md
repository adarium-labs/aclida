# New Constraint System API - Examples

This document demonstrates the capabilities of the newly implemented constraint system based on **Idea 5 (Hybrid approach)**.

## Architecture Overview

The new implementation provides three layers:

1. **Conditions (L_C)**: Boolean expressions over argument state
2. **Effects (L_E)**: Required actions when condition is true  
3. **Rules**: Condition → Effect mappings

## Basic Usage Examples

### Simple Pattern Helpers

```ada
use Aclida.CLI.Validation.Relationships;

Constraints : Constraint_System;

-- Mutually exclusive options
Add (Constraints, Mutually_Exclusive ([
    To_Unbounded ("verbose"),
    To_Unbounded ("quiet")
]));

-- At least one required
Add (Constraints, At_Least_One ([
    To_Unbounded ("input-file"),
    To_Unbounded ("stdin")
]));

-- Co-occurring (all or none)
Add (Constraints, Co_Occurring ([
    To_Unbounded ("username"),
    To_Unbounded ("password")
]));

-- Simple dependency
Add (Constraints, Requires ("compress", "output"));
```

### Value-Based Constraints

```ada
-- If auth-method=basic, require username and password
Add (Constraints, 
    When_Value_Requires ("auth-method", "basic", [
        To_Unbounded ("username"),
        To_Unbounded ("password")
    ]));

-- If mode=readonly, forbid write operations
Add (Constraints, 
    When_Value_Forbids ("mode", "readonly", [
        To_Unbounded ("write"),
        To_Unbounded ("delete")
    ]));
```

### Complex Conditions Using DSL

```ada
-- Age restriction with multiple conditions
Add (Constraints,
    Rule (
        Cond => Present ("age") and Less_Than ("age", "18"),
        Eff  => Must_Not_Have ([To_Unbounded ("alcohol")]),
        Message => "Must be 18+ to purchase alcohol"
    ));

-- JSON formatting constraints
Add (Constraints,
    Rule (
        Cond => Equals ("format", "json") and Present ("pretty"),
        Eff  => Must_Not_Have ([
            To_Unbounded ("compact"),
            To_Unbounded ("minify")
        ]),
        Message => "Pretty JSON is incompatible with compact/minify"
    ));

-- Production mode requirements
Add (Constraints,
    Rule (
        Cond => Present ("production"),
        Eff  => Must_Have ([To_Unbounded ("config-file")]) and
                Must_Not_Have ([
                    To_Unbounded ("debug"),
                    To_Unbounded ("verbose")
                ]),
        Message => "Production mode requires config and forbids debug"
    ));
```

### Conditional Helpers

```ada
-- Cardinality constraints
Add (Constraints,
    Rule (
        Cond => At_Least_N_Present ([
            To_Unbounded ("file1"),
            To_Unbounded ("file2"),
            To_Unbounded ("file3")
        ], 2),
        Eff  => Must_Have ([To_Unbounded ("merge-mode")]),
        Message => "Merging multiple files requires --merge-mode"
    ));

-- Value in set
Add (Constraints,
    Rule (
        Cond => In_Set ("output-format", [
            To_Unbounded ("json"),
            To_Unbounded ("xml")
        ]),
        Eff  => Must_Have ([To_Unbounded ("schema")]),
        Message => "Structured output formats require schema"
    ));
```

### Fluent API for Customization

```ada
-- Add custom identifiers and messages
Add (Constraints,
    Mutually_Exclusive ([
        To_Unbounded ("verbose"),
        To_Unbounded ("quiet")
    ])
    .With_Id ("mutex-vq")
    .With_Message ("Cannot use both --verbose and --quiet")
);

-- Mark as warning instead of error
Add (Constraints,
    Requires ("experimental", "disclaimer")
    .As_Warning
    .With_Message ("Experimental features should have disclaimer")
);
```

## Validation

```ada
-- Run validation
Result : constant Aggregate_Result :=
    Validate (Constraints, Is_Present'Access, Get_Value'Access);

if Has_Errors (Result) then
    Put_Line ("Validation failed:");
    Put_Line (Get_All_Errors (Result));
end if;
```

## Backwards Compatibility

The old API is still supported for seamless migration:

```ada
-- Old API (still works)
Registry : Relationship_Registry := Create_Registry;

Add_Mutually_Exclusive (Registry, "verbose", "quiet");
Add_Requires (Registry, "compress", "output");
Add_Requires_If (Registry, "auth", "basic", "username");

Result : Aggregate_Result := 
    Validate_Relationships (Registry, Is_Present'Access, Get_Value'Access);
```

## Key Improvements Over Old Implementation

### 1. Expressiveness
- **Before**: Limited to fixed patterns (mutually exclusive, requires, conflicts)
- **After**: Full boolean logic with AND/OR/NOT, value comparisons, cardinality

### 2. Composability
- **Before**: Cannot combine conditions
- **After**: Arbitrary composition with `and`, `or`, `not`

### 3. Extensibility
- **Before**: Fixed set of constraint types
- **After**: Easy to add new condition/effect types

### 4. Ergonomics
- **Before**: Separate procedures for each pattern
- **After**: Unified `Add` procedure + pattern helpers

### 5. No Fixed Limits
- **Before**: Max 16 groups, 32 rules, 16 extended rules
- **After**: Single pool of 64 rules (any type)

## Implementation Details

### Internal Representation

Conditions and Effects are represented as AST nodes:

```ada
type Condition_Kind is
  (Cond_Always, Cond_Never, Cond_Present, Cond_Absent,
   Cond_Equals, Cond_Not_Equals, Cond_In_Set,
   Cond_Less_Than, Cond_Less_Or_Equal,
   Cond_Greater_Than, Cond_Greater_Or_Equal,
   Cond_And, Cond_Or, Cond_Not,
   Cond_Count_Present);

type Effect_Kind is
  (Eff_Must_Have, Eff_Must_Have_One,
   Eff_Must_Not_Have, Eff_Fail, Eff_And);
```

### Evaluation Semantics

Rules follow implication semantics:
```
⟦condition⟧ν = true ⟹ check(effect, ν) = satisfied
```

This means:
- If condition is false, rule is satisfied (vacuously true)
- If condition is true, effect must be satisfied
- Violation occurs when: condition ∧ ¬effect

## Performance

- **Validation complexity**: O(n · m) where n = # rules, m = # arguments
- **Pattern helpers**: Compiled to optimized AST at construction time
- **No dynamic allocation during validation**: All nodes allocated upfront

## Future Enhancements

Potential additions for future versions:

1. **Static analysis**: Detect contradictions at compile time
2. **Introspection**: Generate documentation from rules
3. **SAT solver integration**: Complex consistency checks
4. **Warning support**: Distinguish warnings from errors
5. **Rule priorities**: Control evaluation order
6. **Explain mode**: Show which rules triggered

## References

- Formal specification: `existing/argument-constraints-feature/formal-specification-argument-constraints.md`
- Design rationale: `existing/argument-constraints-feature/possible-solution-argument-constraints.md`
- Implementation: `libs/cli/src/aclida-cli-validation-relationships.{ads,adb}`
