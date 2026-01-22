-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Constraints - Convenience Package for Constraints
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Constraints
--  
--  Purpose: Convenience package that re-exports constraint building functions
--
--  Responsibilities:
--    * Provide a single "use" clause for constraint building
--    * Re-export Present, Absent, and logical operators
--    * Re-export Effect constructors
--
--  Design Notes:
--    This package exists purely for user convenience, allowing:
--      use Aclida.CLI.Validation.Constraints;
--    
--    Instead of:
--      use Aclida.CLI.Validation.Concrete_Conditions;
--      use Aclida.CLI.Validation.Concrete_Effects;
--
--  **Usage Example:**
--
--     with Aclida.CLI.Validation.Constraints;
--     use Aclida.CLI.Validation.Constraints;
--
--     --  Now you can use Present, Absent, Must_Have, etc. directly
--     Constraint : Constraint_Rule :=
--       Rule (Cond => Present(Age_Option) and
--                     Age_Options.Constraints(Age_Option).Less_Than(18),
--             Eff  => Must_Not_Have([Nightclub_Flag]));
--
--  External Effects: None (pure re-export package)
--  Thread Safety: Thread-safe (stateless)
--  SPARK Status: Compatible

with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Validation.Concrete_Conditions;
with Aclida.CLI.Validation.Concrete_Effects;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.String_Types; use Aclida.String_Types;

package Aclida.CLI.Validation.Constraints is

   ---------------------------------------------------------------------------
   --  Type Re-exports
   ---------------------------------------------------------------------------

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;
   
   subtype Condition_Interface_Ref is
     Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;
   
   subtype Effect_Interface_Ref is
     Aclida.CLI.Validation.Effect_Interface.Effect_Interface_Ref;
   
   subtype String_Type_Array is
     Aclida.CLI.Validation.Effect_Interface.String_Type_Array;

   ---------------------------------------------------------------------------
   --  Condition Functions (Re-exported)
   ---------------------------------------------------------------------------

   --  Checks if an option is present
   function Present (Option_Instance : Argument_Access)
     return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions.Present;

   --  Checks if an option is present (by name)
   function Present (Option_Name : String)
     return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions.Present;

   --  Checks if an option is absent
   function Absent (Option_Instance : Argument_Access)
     return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions.Absent;

   --  Checks if an option is absent (by name)
   function Absent (Option_Name : String)
     return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions.Absent;

   --  Always true condition
   function Always return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions.Always;

   --  Always false condition
   function Never return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions.Never;

   ---------------------------------------------------------------------------
   --  Logical Operators (Re-exported)
   ---------------------------------------------------------------------------

   function "and"
     (Left, Right : Condition_Interface_Ref) return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions."and";

   function "or"
     (Left, Right : Condition_Interface_Ref) return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions."or";

   function "not"
     (Cond : Condition_Interface_Ref) return Condition_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Conditions."not";

   ---------------------------------------------------------------------------
   --  Effect Functions (Re-exported)
   ---------------------------------------------------------------------------

   --  Require all specified arguments to be present
   function Must_Have (Required_Arguments : String_Type_Array)
     return Effect_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Effects.Must_Have;

   --  Require at least one of the specified arguments
   function Must_Have_One (Required_Arguments : String_Type_Array)
     return Effect_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Effects.Must_Have_One;

   --  Forbid all specified arguments
   function Must_Not_Have (Forbidden_Arguments : String_Type_Array)
     return Effect_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Effects.Must_Not_Have;

   --  Unconditional failure
   function Fail return Effect_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Effects.Fail;

   --  Unconditional failure with custom message
   function Fail_With_Message (Message : String)
     return Effect_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Effects.Fail_With_Message;

   ---------------------------------------------------------------------------
   --  Effect Operators (Re-exported)
   ---------------------------------------------------------------------------

   function "and"
     (Left, Right : Effect_Interface_Ref) return Effect_Interface_Ref
     renames Aclida.CLI.Validation.Concrete_Effects.Make_And_Effect;

   ---------------------------------------------------------------------------
   --  Rule Construction (Re-exported)
   ---------------------------------------------------------------------------

   subtype Typed_Rule is Aclida.CLI.Validation.Typed_Rules.Typed_Rule;

   --  Creates a rule: if condition is true, effect must be satisfied
   function Rule
     (Cond    : Condition_Interface_Ref;
      Eff     : Effect_Interface_Ref;
      Message : String := "") return Typed_Rule
     renames Aclida.CLI.Validation.Typed_Rules.Rule;

   --  Creates a rule with an always-true condition
   function Rule
     (Eff     : Effect_Interface_Ref;
      Message : String := "") return Typed_Rule
     renames Aclida.CLI.Validation.Typed_Rules.Rule;

   --  Rule customization
   function With_Id (R : Typed_Rule; Id : String) return Typed_Rule
     renames Aclida.CLI.Validation.Typed_Rules.With_Id;

   function With_Message (R : Typed_Rule; Msg : String) return Typed_Rule
     renames Aclida.CLI.Validation.Typed_Rules.With_Message;

   function As_Warning (R : Typed_Rule) return Typed_Rule
     renames Aclida.CLI.Validation.Typed_Rules.As_Warning;

   ---------------------------------------------------------------------------
   --  Helper: Array Construction
   ---------------------------------------------------------------------------

   --  Helper to construct String_Type_Array from string literals.
   --  Ada doesn't allow array literals with unbounded strings easily,
   --  so we provide helper functions.

   function Args (A1 : String) return String_Type_Array is
     ([To_String_Type (A1)]);

   function Args (A1, A2 : String) return String_Type_Array is
     ([To_String_Type (A1), To_String_Type (A2)]);

   function Args (A1, A2, A3 : String) return String_Type_Array is
     ([To_String_Type (A1), To_String_Type (A2), To_String_Type (A3)]);

   function Args (A1, A2, A3, A4 : String) return String_Type_Array is
     ([To_String_Type (A1), To_String_Type (A2),
       To_String_Type (A3), To_String_Type (A4)]);

end Aclida.CLI.Validation.Constraints;
