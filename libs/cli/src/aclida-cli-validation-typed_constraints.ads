-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Constraints - Generic Type-Safe Constraints
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Typed_Constraints
--
--  Purpose: Generic package for creating type-safe constraint conditions
--
--  Responsibilities:
--    * Provide typed comparison operations for constraint values
--    * Bridge between typed options and polymorphic condition system
--    * Enable compile-time type checking of constraint values
--
--  Design Notes:
--    This generic package is instantiated for each constrained type
--    (integers, enumerations, floats, etc.) to provide type-safe constraint
--    building operations.
--
--    The key innovation is storing a reference to the option instance along
--    with a comparator function, allowing type information to be recovered
--    during evaluation despite polymorphic storage.
--
--  **Usage Example:**
--
--     type Port_Number is range 0 .. 65_535;
--
--     package Port_Constraints is new Aclida.CLI.Validation.Typed_Constraints
--       (T => Port_Number);
--
--     --  Create a typed condition
--     Condition : Condition_Interface_Ref :=
--       Port_Constraints.Make_Less_Than_Condition
--         (Option_Instance => Port_Option,
--          Value           => 1024);
--
--  Requirements Coverage:
--    - FUNC-VAL-010: Typed constraint API (compile-time type checking) @relation(FUNC-VAL-010)
--    - FUNC-VAL-011: Value-based conditional constraints (comparison operations) @relation(FUNC-VAL-011)
--
--  External Effects: None (pure generic package)
--  Thread Safety: Thread-safe (generic package, instantiation-dependent)
--  SPARK Status: N/A

with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.UTF_8;

generic
   type T is private;  --  The constraint value type (Integer, Enum, Float, etc.)

   --  Required operation: Convert T to UTF-8 text for error messages
   with function Image (Value : T) return Aclida.UTF_8.UTF_8_String is <>;

   --  Required operation: Compare two values for less-than
   --  (Not needed for all types, but we'll make it optional via default)
   with function "<" (Left, Right : T) return Boolean is <>;
   with function ">" (Left, Right : T) return Boolean is <>;
   with function "<=" (Left, Right : T) return Boolean is <>;
   with function ">=" (Left, Right : T) return Boolean is <>;
   with function "=" (Left, Right : T) return Boolean is <>;

   --  Required operations: Typed value accessors (for constraint evaluation)
   with function Has_Typed_Value (Arg : Aclida.CLI.Arguments.Argument_Access) return Boolean;
   with function Get_Typed_Value (Arg : Aclida.CLI.Arguments.Argument_Access) return T;

package Aclida.CLI.Validation.Typed_Constraints
is

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;
   subtype Condition_Interface_Ref is Cond_If.Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Comparison Operations
   ---------------------------------------------------------------------------

   --  Comparison kind for generic comparisons
   type Comparison_Kind is (Lt, Le, Gt, Ge, Eq, Ne);

   ---------------------------------------------------------------------------
   --  Typed Condition Factories
   ---------------------------------------------------------------------------

   --  Creates a "less than" condition: option < value
   --
   --  This creates a condition that is true when the option's value
   --  is less than the specified value.
   --
   --  @param Option_Instance The option to compare
   --  @param Value The threshold value
   --  @return A polymorphic condition that can be used in rules
   function Make_Less_Than_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref;

   --  Creates a "less than or equal" condition: option <= value
   function Make_Less_Or_Equal_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref;

   --  Creates a "greater than" condition: option > value
   function Make_Greater_Than_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref;

   --  Creates a "greater than or equal" condition: option >= value
   function Make_Greater_Or_Equal_Condition
     (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref;

   --  Creates an "equals" condition: option = value
   function Make_Equals_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref;

   --  Creates a "not equals" condition: option /= value
   function Make_Not_Equals_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref;

   --  Creates a "in range" condition: min <= option <= max
   function Make_In_Range_Condition
     (Option_Instance : Argument_Access; Min_Value : T; Max_Value : T) return Condition_Interface_Ref;

   --  Creates a generic comparison condition
   --
   --  This is a more flexible version that takes a comparison kind.
   --  Used internally by the specific comparison factories.
   --
   --  @param Option_Instance The option to compare
   --  @param Comparison The type of comparison to perform
   --  @param Value The value to compare against
   --  @return A polymorphic condition
   function Make_Comparison_Condition
     (Option_Instance : Argument_Access; Comparison : Comparison_Kind; Value : T) return Condition_Interface_Ref;

private

   ---------------------------------------------------------------------------
   --  Internal: Typed Comparison Condition Implementation
   ---------------------------------------------------------------------------

   --  Internal type that implements the Condition_Interface for typed
   --  comparisons. This type stores the option reference, comparison kind,
   --  and the typed value to compare against.
   type Typed_Comparison_Condition is new Cond_If.Condition_Interface with record
      Option_Ref : Argument_Access;
      Comparison : Comparison_Kind;
      Value      : T;
   end record;

   overriding
   function Evaluate
     (Self       : Typed_Comparison_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function Evaluate_Outcome
     (Self              : Typed_Comparison_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome;

   overriding
   function To_String (Self : Typed_Comparison_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Typed_Comparison_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Typed_Comparison_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : Typed_Comparison_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   ---------------------------------------------------------------------------
   --  Internal: Range Condition Implementation
   ---------------------------------------------------------------------------

   --  Internal type for range checks (min <= value <= max)
   type Typed_Range_Condition is new Cond_If.Condition_Interface with record
      Option_Ref : Argument_Access;
      Min_Value  : T;
      Max_Value  : T;
   end record;

   overriding
   function Evaluate
     (Self       : Typed_Range_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function Evaluate_Outcome
     (Self              : Typed_Range_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome;

   overriding
   function To_String (Self : Typed_Range_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Typed_Range_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Typed_Range_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : Typed_Range_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

end Aclida.CLI.Validation.Typed_Constraints;
