# Typed Constraints System - Implementation Plan (Approach 4)

**Date**: 2026-01-22  
**Status**: Planning  
**Approach**: Full Type-Safe Redesign (Not Recommended → Accepted by User)

## Executive Summary

This plan implements a complete type-safe redesign of the relationship constraints system,
replacing the string-based API with a fully typed system where:

- Constraints are built using option instances: `Age_Option.Less_Than(18)`
- Values are type-checked at compile time
- The evaluator preserves type information throughout
- Error messages are automatically generated with full context
- The string-based API is completely replaced

## Design Decisions (Confirmed)

1. **Syntax**: Option.Method style (`Age_Option.Less_Than(18)`)
2. **Error Messages**: Detailed with context and actual values
3. **Compatibility**: Complete replacement of string-based API
4. **Type Safety**: Full type safety throughout the system

## Architecture Overview

### Current System (String-Based)

```
CLI Input ("--age 25")
    ↓
Parser: Integer'Value("25") = 25
    ↓
Storage: Vector<Age_Range> inside Integer_Option
    ↓
Registration: Type erased to Argument_Access
    ↓
Constraint: Get_Value("age") → "25" (back to string!)
    ↓
Evaluation: Compare_Numeric("25", "18", Lt)
```

**Problem**: Type information lost after registration

### New System (Fully Typed)

```
CLI Input ("--age 25")
    ↓
Parser: Integer'Value("25") = 25
    ↓
Storage: Vector<Age_Range> inside Integer_Option
    ↓
Registration: Type erased to Argument_Access (unchanged)
    ↓
Constraint: Age_Option.Less_Than(18) → Typed_Condition<Age_Range>
    ↓
Evaluation: Retrieve Age_Option, cast to Integer_Option, compare typed values
```

**Solution**: Constraints hold references to option instances, preserving type information

## Key Components

### 1. Typed Constraint Interface (Generic)

```ada
generic
   type T is private;  -- The constraint value type
package Aclida.CLI.Validation.Typed_Constraints is

   -- Opaque typed condition
   type Typed_Condition is private;
   
   -- Opaque typed effect
   type Typed_Effect is private;
   
   -- Typed rule combining condition + effect
   type Typed_Rule is private;
   
   -- Converts to polymorphic constraint rule for storage
   function To_Constraint_Rule (R : Typed_Rule) return Constraint_Rule;

private
   
   -- Stores reference to option + comparison function
   type Value_Comparator is access function 
     (Opt : Argument_Access; Value : T) return Boolean;
   
   type Typed_Condition is record
      Option_Ref : Argument_Access;
      Comparator : Value_Comparator;
      Value      : T;
   end record;

end Aclida.CLI.Validation.Typed_Constraints;
```

### 2. Constraint Builder Mixin (for Option Types)

```ada
-- Add to each constrained type package (Integers, Enumerations, etc.)

generic
   type T is range <>;  -- or (<>) for enums
package Aclida.CLI.Types.Constrained.Integers is

   -- Existing types...
   
   ---------------------------------------------------------------------------
   --  NEW: Constraint Builder Interface
   ---------------------------------------------------------------------------
   
   -- Builds typed conditions referencing this option
   type Constraint_Builder is tagged private;
   
   -- Get constraint builder for an option
   function Constraints (Opt : Argument_Access) return Constraint_Builder;
   
   -- Comparison operators returning typed conditions
   function Less_Than (Self : Constraint_Builder; Value : T) 
     return Typed_Condition;
   
   function Greater_Or_Equal (Self : Constraint_Builder; Value : T) 
     return Typed_Condition;
   
   function Equals (Self : Constraint_Builder; Value : T) 
     return Typed_Condition;
   
   function In_Range (Self : Constraint_Builder; Min, Max : T) 
     return Typed_Condition;
   
   -- Additional operators...
   
private
   
   type Constraint_Builder is tagged record
      Option_Ref : Argument_Access;
   end record;
   
end Aclida.CLI.Types.Constrained.Integers;
```

### 3. Polymorphic Condition System

Instead of discriminated records with strings, use abstract tagged types:

```ada
package Aclida.CLI.Validation.Relationships is

   -- Abstract condition that can be evaluated
   type Condition_Interface is interface;
   
   function Evaluate 
     (Self       : Condition_Interface;
      Is_Present : Argument_Present_Function;
      Get_Value  : Argument_Value_Function) return Boolean is abstract;
   
   function To_String (Self : Condition_Interface) return String is abstract;
   
   -- Concrete typed condition (wraps typed constraint)
   type Typed_Condition_Wrapper is new Condition_Interface with record
      Inner : access constant Typed_Condition;
   end record;
   
   -- Logical operators (still needed)
   type And_Condition is new Condition_Interface with record
      Left, Right : access Condition_Interface'Class;
   end record;
   
   -- Similar for Or_Condition, Not_Condition, etc.
   
end Aclida.CLI.Validation.Relationships;
```

### 4. Automatic Message Generation

```ada
-- In evaluation, when a constraint fails:
function Generate_Error_Message 
  (Cond : Condition_Interface'Class;
   Eff  : Effect_Interface'Class;
   Context : Evaluation_Context) return String
is
begin
   -- For a typed condition like Age_Option.Less_Than(18):
   -- "Option --age (value: 15) must be >= 18 when --nightclub is present"
   
   return "Option " & Get_Option_Name(Cond) 
          & " (value: " & Get_Current_Value(Cond, Context) & ")"
          & " must be " & Get_Comparison_Desc(Cond)
          & Get_Context_Clause(Context);
end Generate_Error_Message;
```

## Implementation Phases

### Phase 1: Core Infrastructure (2-3 days)

**Deliverables**:
- `aclida-cli-validation-typed_constraints.ads/adb` (new generic package)
- `aclida-cli-validation-condition_interface.ads` (abstract interface)
- `aclida-cli-validation-effect_interface.ads` (abstract interface)

**Tasks**:
1. Create abstract Condition_Interface and Effect_Interface
2. Implement generic Typed_Constraints package with:
   - Typed_Condition wrapper
   - Typed_Effect wrapper
   - Conversion to polymorphic constraint rules
3. Create concrete condition types:
   - Typed_Value_Condition (for comparisons)
   - Present_Condition (option-aware)
   - Logical_Condition (And/Or/Not)

**Testing**: Unit tests for each condition type

### Phase 2: Update Option Packages (2 days)

**Files to modify**:
- `aclida-cli-types-constrained-integers.ads/adb`
- `aclida-cli-types-constrained-enumerations.ads/adb`
- `aclida-cli-types-constrained-floats.ads/adb`
- `aclida-cli-types-constrained-fixed_point.ads/adb`
- `aclida-cli-types-constrained-modular.ads/adb`

**For each package, add**:
1. Constraint_Builder tagged type
2. `Constraints(Opt)` function
3. Comparison methods (Less_Than, Equals, In_Set, etc.)
4. Instantiation of Typed_Constraints package

**Example for Integers**:
```ada
package body Aclida.CLI.Types.Constrained.Integers is

   -- Instantiate typed constraints
   package Integer_Constraints is new Aclida.CLI.Validation.Typed_Constraints
     (T => T);
   
   function Constraints (Opt : Argument_Access) return Constraint_Builder is
     (Constraint_Builder'(Option_Ref => Opt));
   
   function Less_Than (Self : Constraint_Builder; Value : T) 
     return Typed_Condition
   is
      function Compare (Opt : Argument_Access; Val : T) return Boolean is
        (Has_Value(Opt) and then Get_Value(Opt) < Val);
   begin
      return Integer_Constraints.Make_Condition
        (Option_Ref => Self.Option_Ref,
         Comparator => Compare'Access,
         Value      => Value,
         Description => "< " & T'Image(Value));
   end Less_Than;
   
   -- Similar for other operators...
   
end Aclida.CLI.Types.Constrained.Integers;
```

**Testing**: Test constraint builders for each type

### Phase 3: Present() Function for Options (1 day)

Currently `Present("age")` uses strings. Add typed version:

```ada
-- In Aclida.CLI.Validation.Relationships
function Present (Opt : Argument_Access) return Condition;

-- Implementation extracts name from option
function Present (Opt : Argument_Access) return Condition is
begin
   return Present_Condition'(Option_Ref => Opt);
end Present;
```

**Testing**: Verify Present() works with option instances

### Phase 4: Auto-Message Generation (1-2 days)

Implement intelligent error message generation in the evaluator:

```ada
package Aclida.CLI.Validation.Message_Generator is

   type Context_Info is record
      Triggering_Options : String_Vector;
      Failed_Condition   : access Condition_Interface'Class;
      Failed_Effect      : access Effect_Interface'Class;
      Current_Values     : Value_Map;  -- option name → value
   end record;
   
   function Generate_Message (Context : Context_Info) return String;
   
   -- Examples:
   -- "Option --age (value: 15) must be >= 18 when --nightclub is present"
   -- "Options --username and --password are required when --login-method=basic"
   -- "Option --admin conflicts with --mode=restricted"

end Aclida.CLI.Validation.Message_Generator;
```

**Testing**: Test message generation for various constraint patterns

### Phase 5: Replace String-Based System (2 days)

**Files to modify**:
- `aclida-cli-validation-relationships.ads/adb`

**Changes**:
1. Remove string-based condition functions (Equals, Less_Than with strings)
2. Remove legacy Target_Array and helper functions
3. Keep only:
   - Abstract interfaces
   - Rule/Constraint_System infrastructure
   - Present(Opt) and logical operators
4. Update package documentation

**Testing**: Ensure no string-based API remains accessible

### Phase 6: Migrate Examples (1-2 days)

**Examples to update**:
- `relationships_demo` - Update to use typed constraints
- `validation_app` - Update to use typed constraints
- Any other examples using constraints

**Before** (string-based):
```ada
Add (Constraints,
  Rule (Cond    => Present ("age") and Less_Than ("age", "18"),
        Eff     => Must_Not_Have (("nightclub",)),
        Message => "Must be 18+ for nightclub"));
```

**After** (typed):
```ada
Add (Constraints,
  Rule (Cond => Present (Age_Option) and 
                Age_Options.Constraints(Age_Option).Less_Than (18) and
                Present (Nightclub_Flag),
        Eff  => Fail));
-- No message needed - auto-generated:
-- "Option --age (value: 15) must be >= 18 when --nightclub is present"
```

**Or with simpler syntax**:
```ada
use Age_Options;

Add (Constraints,
  Rule (Cond => Present (Age_Option) and 
                Constraints(Age_Option).Less_Than (18) and
                Present (Nightclub_Flag),
        Eff  => Fail));
```

**Testing**: Run all examples, verify they compile and work correctly

### Phase 7: Update Tests (2 days)

**Test files to update**:
- `aclida_validation_relationships_tests.ads/adb`
- Create new test suite for typed constraints

**Test coverage**:
1. Integer constraint builders (all operators)
2. Enum constraint builders (Equals, In_Set)
3. Float constraint builders
4. Present() with option instances
5. Logical composition (And/Or/Not)
6. Auto-message generation
7. Complex multi-condition rules
8. Edge cases (missing values, type mismatches)

**Testing**: All tests pass

### Phase 8: Documentation (1 day)

**Documents to update**:
1. Update `typed_constraints_feasibility.md` with "IMPLEMENTED" status
2. Add examples to package documentation
3. Update user guide (if exists)
4. Add migration guide from string-based API

**Completion criteria**: Documentation reflects new API

## Total Effort Estimate

- **Core Development**: 8-10 days
- **Testing**: 3-4 days
- **Documentation**: 1 day
- **Buffer**: 2-3 days

**Total**: ~14-18 days (2-3 weeks)

## Migration Strategy

Since you've chosen complete replacement:

1. **No Backward Compatibility**: Remove all string-based constraint functions
2. **Update All Code**: Examples, tests, documentation updated in same PR
3. **Clear Before/After**: Document the API change clearly
4. **Version Bump**: Mark as breaking change in release notes

## Technical Challenges & Solutions

### Challenge 1: Type Erasure After Registration

**Problem**: Options registered as `Argument_Access` lose type information

**Solution**: Constraint builders hold `Argument_Access` references but know the
concrete type. At evaluation, we downcast:

```ada
function Evaluate_Typed_Condition (Cond : Typed_Condition) return Boolean is
   Int_Opt : Integer_Option_Access := Integer_Option_Access(Cond.Option_Ref);
begin
   return Int_Opt /= null and then Cond.Comparator(Int_Opt.all, Cond.Value);
end Evaluate_Typed_Condition;
```

### Challenge 2: Polymorphic Storage

**Problem**: Need to store different typed conditions in same container

**Solution**: Use abstract interfaces with classwide storage:

```ada
type Condition_Ref is access all Condition_Interface'Class;

type Constraint_Rule is record
   Condition : Condition_Ref;
   Effect    : Effect_Ref;
   -- ...
end record;
```

### Challenge 3: Access Type Management

**Problem**: Constraint builders create access types, potential memory leaks

**Solution**: 
- Use stack-allocated conditions when possible
- Implement finalization for cleanup
- Document lifetime requirements

### Challenge 4: Circular Dependencies

**Problem**: Types.Constrained.* needs Validation.*, Validation needs Arguments

**Solution**: Introduce interface package:

```
Aclida.CLI.Arguments (base types)
    ↓
Aclida.CLI.Validation.Condition_Interface (abstract)
    ↓
Aclida.CLI.Types.Constrained.* (implements builders)
    ↓
Aclida.CLI.Validation.Relationships (uses concrete types)
```

## Success Criteria

1. ✅ All option types have constraint builders
2. ✅ Present(Option_Access) works correctly
3. ✅ Typed comparisons compile and execute correctly
4. ✅ Auto-generated messages are clear and contextual
5. ✅ All examples migrated and working
6. ✅ All tests passing
7. ✅ No string-based constraint API remains
8. ✅ Documentation complete

## Risks & Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| Type system complexity too high | High | Start with simple generic design, iterate |
| Access type memory issues | Medium | Use stack allocation where possible, add finalization |
| Performance degradation | Low | Profile before/after, optimize hot paths |
| Breaking existing code | High | This is expected - complete migration in same PR |

## Next Steps

1. **Review this plan** - Confirm approach is acceptable
2. **Create feature branch** - `feature/typed-constraints`
3. **Implement Phase 1** - Core infrastructure
4. **Checkpoint review** - Validate design before continuing
5. **Continue phases 2-8** - Complete implementation
6. **Final review** - Comprehensive testing
7. **Merge to main** - Document breaking changes

## Questions Before Implementation

1. Should we use a feature branch or work directly on main?
2. Do you want incremental commits or one large commit?
3. Any additional constraint patterns you want supported?
4. Should we add a DSL for very complex constraints?

---

**Ready to proceed?** I'll start with Phase 1 once you confirm the plan.
