# Typed Constraints System - Feasibility Analysis

**Date**: 2026-01-17
**Status**: Research / Decision Pending

## Goal

Transform the current string-based constraint API:

```ada
Root.Add_Constraint (App,
   Rule (Cond    => Present ("age") and
                    Less_Than ("age", "18") and
                    Present ("nightclub"),
         Eff     => Fail,
         Message => "--nightclub is not allowed when --age is less than 18"));
```

Into a strongly-typed API:

```ada
Root.Add_Constraint (App,
   Rule (Cond    => Present (Age_Option) and
                    Age_Option.Less_Than (18) and  -- uses Age_Range type
                    Present (Nightclub_Flag),
         Eff     => Fail,
         Message => "--nightclub is not allowed when --age is less than 18")); -- the message should be optional, by default, the system should generate a meaningful error message
```

---

## Current Architecture

### Constraint System (3-Layer Design)

| Layer | Purpose | Examples |
|-------|---------|----------|
| **Conditions** | Boolean expressions over argument state | `Present`, `Less_Than`, `Equals`, `and`, `or` |
| **Effects** | Required actions when condition is true | `Must_Have`, `Must_Not_Have`, `Fail` |
| **Rules** | Condition → Effect mappings | Custom messages, severity levels |

### Internal Representation

Conditions are stored as discriminated records with **string values**:

```ada
type Condition_Node (Kind : Condition_Kind) is record
   case Kind is
      when Cond_Less_Than | Cond_Greater_Than | ... =>
         Cmp_Arg   : Ops.Unbounded_String;
         Cmp_Value : Ops.Unbounded_String;  -- Stored as STRING
      -- ...
   end case;
end record;
```

Numeric comparisons happen at runtime via `Integer'Value` conversion.

### Type Erasure Problem

Options are created with strong typing but stored polymorphically:

```ada
-- Created as strongly-typed
Age_Option : Argument_Access := Age_Options.Create_Option (...);

-- Stored in command as Argument_Access (type erased)
Root.Add_Option (App, Age_Option);

-- Type information LOST - constraint evaluator only sees strings
```

### Value Flow

```
CLI Input ("--age 25")
    ↓
Parser: Splits into ("age", "25")
    ↓
Type Conversion: Integer'Value("25") = 25, stored as Age_Range
    ↓
Storage: Vector<Age_Range> inside Integer_Option
    ↓
Registration: Type erased to Argument_Access
    ↓
Constraint Evaluation: Get_Value("age") → "25" (back to string!)
    ↓
Compare_Numeric("25", "18", Lt) → runtime comparison
```

---

## Feasible Approaches

### Approach 1: Typed Wrapper Layer (Recommended)

Create a generic package that wraps the string-based system:

```ada
generic
   type T is range <>;
   Option_Name : String;
package Typed_Option_Constraints is
   package Rel renames Aclida.CLI.Validation.Relationships;

   function Less_Than (Value : T) return Rel.Condition is
     (Rel.Less_Than (Option_Name, T'Image (Value)));

   function Greater_Or_Equal (Value : T) return Rel.Condition is
     (Rel.Greater_Or_Equal (Option_Name, T'Image (Value)));

   function In_Range (Min, Max : T) return Rel.Condition is
     (Rel.Greater_Or_Equal (Option_Name, T'Image (Min)) and
      Rel.Less_Or_Equal (Option_Name, T'Image (Max)));

   function Equals (Value : T) return Rel.Condition is
     (Rel.Equals (Option_Name, T'Image (Value)));
end Typed_Option_Constraints;
```

**Instantiation:**

```ada
package Age_Constraints is new Typed_Option_Constraints
  (T => Age_Range, Option_Name => "age");

package Port_Constraints is new Typed_Option_Constraints
  (T => Port_Number, Option_Name => "port");
```

**Usage:**

```ada
Root.Add_Constraint (App,
   Rule (Cond    => Age_Constraints.Less_Than (18),
         Eff     => Fail,
         Message => "Must be 18 or older"));
```

| Pros | Cons |
|------|------|
| Compile-time type checking for values | Option name still hard-coded as string |
| No core changes needed | No verification that option exists |
| Clean, reusable pattern | Separate package from option definition |
| Easy to implement (~200 lines) | |

---

### Approach 2: Option-Integrated Constraints

Extend the generic option packages to include constraint builders:

```ada
generic
   type T is range <>;
package Aclida.CLI.Types.Constrained.Integers is
   -- Existing API...

   -- NEW: Constraint builders that know the option's name
   type Constraint_Builder is tagged private;

   function Constraints (Arg : Argument_Access) return Constraint_Builder;

   function Less_Than (Self : Constraint_Builder; Value : T) return Condition;
   function Greater_Or_Equal (Self : Constraint_Builder; Value : T) return Condition;
   function In_Range (Self : Constraint_Builder; Min, Max : T) return Condition;
end Aclida.CLI.Types.Constrained.Integers;
```

**Usage (closer to goal):**

```ada
Root.Add_Constraint (App,
   Rule (Cond    => Age_Options.Constraints(Age_Option).Less_Than (18),
         Eff     => Fail,
         Message => "Must be 18 or older"));
```

| Pros | Cons |
|------|------|
| Closer to desired syntax | Requires modifying core type packages |
| Links constraints to actual option instance | More complex implementation |
| Better IDE support | Still converts to strings internally |

---

### Approach 3: Enumeration Constraints

For enum types, a similar pattern applies:

```ada
generic
   type T is (<>);
   Option_Name : String;
package Typed_Enum_Constraints is
   function Equals (Value : T) return Rel.Condition is
     (Rel.Equals (Option_Name, T'Image (Value)));

   function Not_Equals (Value : T) return Rel.Condition is
     (Rel.Not_Equals (Option_Name, T'Image (Value)));

   function In_Set (Values : T_Array) return Rel.Condition;
   -- Converts each value via T'Image
end Typed_Enum_Constraints;
```

**Usage:**

```ada
package Login_Constraints is new Typed_Enum_Constraints
  (T => Login_Method, Option_Name => "login-method");

Root.Add_Constraint (App,
   Rule (Cond    => Login_Constraints.Equals (Basic),
         Eff     => Must_Have (["username", "password"]),
         Message => "Basic auth requires credentials"));
```

---

### Approach 4: Full Type-Safe Redesign (Not Recommended)

Would require:
- Typed AST nodes with type descriptors
- Generic constraint system with type parameters
- Complete rework of evaluation engine
- Breaking all existing code

**Effort**: 1000+ lines, major architectural change
**Risk**: High complexity, harder to maintain

---

## Key Limitations

### What We Can Achieve

1. **Compile-time value validation**: `Age_Constraints.Less_Than(18)` ensures 18 is valid for `Age_Range`
2. **Type-safe API**: Cannot accidentally pass a string where an integer is expected
3. **Better IDE support**: Autocomplete, documentation
4. **Reusable patterns**: Generic packages work for any typed option

### What We Cannot Easily Achieve

1. **Compile-time option name verification**: The string name still needs runtime validation
2. **True polymorphic typed constraints**: Ada's type system erases generics at storage
3. **Unified syntax**: `Age_Option.Less_Than(18)` would require tagged type dispatch

---

## Questions for Decision

1. **Is compile-time value checking sufficient?**
   Or do you also need verification that the option name matches a registered option?

2. **Where should constraint builders live?**
   - Separate companion packages (Approach 1)
   - Inside the option packages themselves (Approach 2)
   - Both options available

3. **Should we add a `Present` overload that takes `Argument_Access`?**
   ```ada
   function Present (Arg : Argument_Access) return Condition;
   -- Extracts name from the argument
   ```

4. **Do you want automatic constraint package generation?**
   Could create a convention where instantiating `Integers` also creates constraints.

---

## Implementation Estimate

| Approach | New Code | Core Changes | Risk |
|----------|----------|--------------|------|
| Wrapper packages (Approach 1) | ~200-300 lines | None | Low |
| Option-integrated (Approach 2) | ~400-500 lines | Modify type packages | Medium |
| Add option registry validation | ~300-400 lines | Add validation layer | Low |
| Full redesign | 1000+ lines | Complete rewrite | High |

---

## Recommendation

**Start with Approach 1** (Typed Wrapper Layer):
- Quick to implement
- No risk to existing code
- Proves the pattern works
- Can evolve to Approach 2 later if desired

The wrapper approach gives you **compile-time validation of constraint values** while keeping the simple string-based evaluation engine intact. This is a proven pattern that adds genuine value without architectural risk.
