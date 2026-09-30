-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Concrete_Effects - Built-in Effect Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Concrete_Effects
--
--  Purpose: Provides concrete implementations of common effect types
--
--  Responsibilities:
--    * Implement Must_Have, Must_Have_One, Must_Not_Have effects
--    * Implement Fail effect (unconditional violation)
--    * Implement effect composition (And)
--
--  Design Notes:
--    Effects represent requirements that must be satisfied when their
--    associated condition is true. These implementations check argument
--    presence and generate appropriate error messages.
--
--  Requirements Coverage:
--    - FUNC-VAL-013: Constraint effects (Must_Have, Must_Have_One, Must_Not_Have, Fail) @relation(FUNC-VAL-013)
--    - FUNC-VCAR-003: Validation rule stores captured handles (Must_Have* effects) @relation(FUNC-VCAR-003)
--
--  External Effects: None (pure implementations)
--  Thread Safety: Thread-safe (stateless implementations)
--  SPARK Status: N/A

with Aclida.CLI.Validation;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Arguments;
with String_Types; use String_Types;

package Aclida.CLI.Validation.Concrete_Effects is

   package Eff_If renames Aclida.CLI.Validation.Effect_Interface;
   package Args renames Aclida.CLI.Arguments;

   subtype Effect_Interface_Ref is Eff_If.Effect_Interface_Ref;
   subtype String_Type_Array is Eff_If.String_Type_Array;
   subtype Validation_Result is Aclida.CLI.Validation.Validation_Result;
   subtype Argument_Access is Args.Argument_Access;

   --  Array of argument references
   type Argument_Access_Array is array (Positive range <>) of Argument_Access;

   ---------------------------------------------------------------------------
   --  Requirement Effects
   ---------------------------------------------------------------------------

   --  Creates an effect requiring all specified arguments to be present.
   --
   --  When this effect is triggered, all arguments in the array must be
   --  present, otherwise a validation error is generated.
   --
   --  **Usage Example:**
   --
   --     Must_Have([Username_Flag, Password_Flag])
   --
   --  @param Required_Arguments Array of argument references that must be present
   --  @return An effect that enforces presence of all arguments
   function Must_Have (Required_Arguments : Argument_Access_Array) return Effect_Interface_Ref;

   --  Creates an effect requiring at least one of the specified arguments.
   --
   --  When this effect is triggered, at least one argument in the array
   --  must be present, otherwise a validation error is generated.
   --
   --  **Usage Example:**
   --
   --     Must_Have_One([Config_File_Option, Inline_Config_Option])
   --
   --  @param Required_Arguments Array of argument references (at least one required)
   --  @return An effect that enforces presence of at least one argument
   function Must_Have_One (Required_Arguments : Argument_Access_Array) return Effect_Interface_Ref;

   --  Creates an effect forbidding all specified arguments.
   --
   --  When this effect is triggered, none of the arguments in the array
   --  may be present, otherwise a validation error is generated.
   --
   --  **Usage Example:**
   --
   --     Must_Not_Have([Nightclub_Flag])
   --
   --  @param Forbidden_Arguments Array of argument references that must be absent
   --  @return An effect that enforces absence of all arguments
   function Must_Not_Have (Forbidden_Arguments : Argument_Access_Array) return Effect_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Unconditional Failure
   ---------------------------------------------------------------------------

   --  Creates an effect that always fails validation.
   --
   --  This is used for implementing mutual exclusion and other patterns
   --  where the presence of certain argument combinations is invalid.
   --
   --  @return An effect that always produces a validation error
   function Fail return Effect_Interface_Ref;

   --  Creates an effect that always fails with a custom message.
   --
   --  @param Message The custom error message to use
   --  @return An effect that always produces a validation error
   function Fail_With_Message (Message : String_Type) return Effect_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Effect Composition
   ---------------------------------------------------------------------------

   --  Creates a composite effect requiring both effects to be satisfied.
   --
   --  Both effects are evaluated, and all violations are collected.
   --
   --  @param Left First effect
   --  @param Right Second effect
   --  @return A composite effect representing (Left AND Right)
   function Make_And_Effect (Left : Effect_Interface_Ref; Right : Effect_Interface_Ref) return Effect_Interface_Ref;

   --  Creates a composite effect requiring at least one effect to be satisfied.
   --
   --  Both effects are evaluated. If at least one succeeds, the composite succeeds.
   --  If both fail, violations from both are collected.
   --
   --  @param Left First effect
   --  @param Right Second effect
   --  @return A composite effect representing (Left OR Right)
   function Make_Or_Effect (Left : Effect_Interface_Ref; Right : Effect_Interface_Ref) return Effect_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Effect Operator Overload (for natural syntax)
   ---------------------------------------------------------------------------

   --  Operator overload for "and" - enables natural syntax:
   --    Must_Have(Args("username")) and Must_Have(Args("password"))
   function "and" (Left : Effect_Interface_Ref; Right : Effect_Interface_Ref) return Effect_Interface_Ref
   renames Make_And_Effect;

   --  Operator overload for "or" - enables natural syntax:
   --    Must_Have(Args("config-file")) or Must_Have(Args("config-url"))
   function "or" (Left : Effect_Interface_Ref; Right : Effect_Interface_Ref) return Effect_Interface_Ref
   renames Make_Or_Effect;

private

   ---------------------------------------------------------------------------
   --  Internal Effect Implementations
   ---------------------------------------------------------------------------

   --  Must_Have effect (all arguments required)
   --  Stores captured Argument_Access handles for runtime identity dispatch.
   --  @relation(FUNC-VCAR-003)
   type Must_Have_Effect (Count : Natural) is new Eff_If.Effect_Interface with record
      Arguments : Argument_Access_Array (1 .. Count);
   end record;

   overriding
   function Evaluate
     (Self       : Must_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result;

   overriding
   function To_String (Self : Must_Have_Effect) return String_Type;

   overriding
   function Get_Referenced_Arguments (Self : Must_Have_Effect) return String_Type_Array;

   overriding
   procedure Collect_Involved
     (Self       : Must_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List);

   --  Must_Have_One effect (at least one argument required)
   --  Stores captured Argument_Access handles for runtime identity dispatch.
   --  @relation(FUNC-VCAR-003)
   type Must_Have_One_Effect (Count : Natural) is new Eff_If.Effect_Interface with record
      Arguments : Argument_Access_Array (1 .. Count);
   end record;

   overriding
   function Evaluate
     (Self       : Must_Have_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result;

   overriding
   function To_String (Self : Must_Have_One_Effect) return String_Type;

   overriding
   function Get_Referenced_Arguments (Self : Must_Have_One_Effect) return String_Type_Array;

   overriding
   procedure Collect_Involved
     (Self       : Must_Have_One_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List);

   --  Must_Not_Have effect (all arguments forbidden)
   --  Stores captured Argument_Access handles for runtime identity dispatch.
   --  @relation(FUNC-VCAR-003)
   type Must_Not_Have_Effect (Count : Natural) is new Eff_If.Effect_Interface with record
      Arguments : Argument_Access_Array (1 .. Count);
   end record;

   overriding
   function Evaluate
     (Self       : Must_Not_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result;

   overriding
   function To_String (Self : Must_Not_Have_Effect) return String_Type;

   overriding
   function Get_Referenced_Arguments (Self : Must_Not_Have_Effect) return String_Type_Array;

   overriding
   procedure Collect_Involved
     (Self       : Must_Not_Have_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List);

   --  Fail effect (unconditional violation)
   type Fail_Effect is new Eff_If.Effect_Interface with record
      Custom_Message : String_Type := Empty_String;
   end record;

   overriding
   function Evaluate
     (Self       : Fail_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result;

   overriding
   function To_String (Self : Fail_Effect) return String_Type;

   overriding
   function Get_Referenced_Arguments (Self : Fail_Effect) return String_Type_Array;

   --  And effect (both effects must be satisfied)
   type And_Effect is new Eff_If.Effect_Interface with record
      Left  : Effect_Interface_Ref;
      Right : Effect_Interface_Ref;
   end record;

   overriding
   function Evaluate
     (Self       : And_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result;

   overriding
   function To_String (Self : And_Effect) return String_Type;

   overriding
   function Get_Referenced_Arguments (Self : And_Effect) return String_Type_Array;

   overriding
   procedure Collect_Involved
     (Self       : And_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List);

   --  Or effect (at least one effect must be satisfied)
   type Or_Effect is new Eff_If.Effect_Interface with record
      Left  : Effect_Interface_Ref;
      Right : Effect_Interface_Ref;
   end record;

   overriding
   function Evaluate
     (Self       : Or_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Get_Value  : Eff_If.Argument_Value_Function := null) return Validation_Result;

   overriding
   function To_String (Self : Or_Effect) return String_Type;

   overriding
   function Get_Referenced_Arguments (Self : Or_Effect) return String_Type_Array;

   overriding
   procedure Collect_Involved
     (Self       : Or_Effect;
      Is_Present : not null Eff_If.Argument_Present_Function;
      Into       : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List);

end Aclida.CLI.Validation.Concrete_Effects;
