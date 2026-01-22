-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Effect_Interface - Abstract Constraint Effects
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Effect_Interface
--  
--  Purpose: Defines the abstract interface for constraint effect evaluation
--
--  Responsibilities:
--    * Provide polymorphic evaluation interface for effects
--    * Enable string representation for error messages
--    * Support effect composition (multiple requirements)
--
--  Design Notes:
--    Effects represent requirements that must be satisfied when their
--    associated condition is true. Common effects include:
--      - Must_Have: Require specific arguments to be present
--      - Must_Not_Have: Forbid specific arguments
--      - Fail: Unconditional violation
--
--    Like conditions, effects are evaluated polymorphically using this
--    interface, allowing different effect types to be stored uniformly.
--
--  External Effects: None (evaluation delegates to provided callbacks)
--  Thread Safety: Thread-safe (interface only, implementations vary)
--  SPARK Status: Not Applicable (uses access types)

with Aclida.String_Types; use Aclida.String_Types;
with Aclida.CLI.Validation;  --  For Validation_Result

package Aclida.CLI.Validation.Effect_Interface is

   --  Array type for argument names referenced in effects
   type String_Type_Array is array (Positive range <>) of String_Type;

   ---------------------------------------------------------------------------
   --  Evaluation Context Functions
   ---------------------------------------------------------------------------

   --  Checks if an argument is present in the parsed command line
   --
   --  @param Argument_Name The name of the argument to check
   --  @return True if the argument was provided by the user
   type Argument_Present_Function is
     access function (Argument_Name : String) return Boolean;

   --  Gets the value of an argument as a string
   --
   --  @param Argument_Name The name of the argument
   --  @return The argument value, or empty string if not present
   type Argument_Value_Function is
     access function (Argument_Name : String) return String;

   ---------------------------------------------------------------------------
   --  Abstract Effect Interface
   ---------------------------------------------------------------------------

   --  Abstract interface for evaluating constraint effects.
   --
   --  Effects define what must be true when their associated condition
   --  is satisfied. They are checked only when the condition evaluates
   --  to True.
   --
   --  **Usage Example:**
   --
   --     Effect : Effect_Interface_Ref := Make_Must_Have_Effect(["username", "password"]);
   --     Result : Validation_Result := Evaluate(Effect.all, Is_Present'Access, Get_Value'Access);
   type Effect_Interface is interface;

   --  Pointer to effect interface for polymorphic storage
   type Effect_Interface_Ref is access all Effect_Interface'Class;

   --  Evaluates the effect against the current argument state.
   --
   --  This function checks whether the effect's requirements are satisfied.
   --  It returns a validation result indicating success or failure with
   --  an appropriate error message.
   --
   --  @param Self The effect instance
   --  @param Is_Present Callback to check argument presence
   --  @param Get_Value Callback to retrieve argument values
   --  @return Validation result (Success or Failure with message)
   function Evaluate
     (Self       : Effect_Interface;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
      return Aclida.CLI.Validation.Validation_Result is abstract;

   --  Generates a human-readable description of the effect.
   --
   --  Used for error message generation and debugging. Should describe
   --  what the effect requires in plain English.
   --
   --  **Example outputs:**
   --    - "options --username and --password must be present"
   --    - "option --admin must not be present"
   --    - "unconditional failure"
   --
   --  @param Self The effect instance
   --  @return Human-readable effect description
   function To_String (Self : Effect_Interface) return String_Type is abstract;

   --  Lists the argument names referenced by this effect.
   --
   --  Used for error message generation to show which arguments are
   --  involved in the constraint violation.
   --
   --  @param Self The effect instance
   --  @return Array of argument names, or empty array for Fail effect
   function Get_Referenced_Arguments
     (Self : Effect_Interface) return String_Type_Array is abstract;

end Aclida.CLI.Validation.Effect_Interface;
