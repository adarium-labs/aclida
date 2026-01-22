-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Condition_Interface - Abstract Constraint Conditions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Condition_Interface
--  
--  Purpose: Defines the abstract interface for constraint condition evaluation
--
--  Responsibilities:
--    * Provide polymorphic evaluation interface for conditions
--    * Enable string representation for error messages
--    * Support logical composition (And/Or/Not)
--
--  Design Notes:
--    This interface enables the type-safe constraint system by allowing
--    different condition implementations (typed comparisons, presence checks,
--    logical operators) to be stored and evaluated polymorphically.
--
--    Conditions are evaluated in the context of parsed command-line arguments,
--    using callback functions to check argument presence and retrieve values.
--
--  External Effects: None (evaluation delegates to provided callbacks)
--  Thread Safety: Thread-safe (interface only, implementations vary)
--  SPARK Status: Not Applicable (uses access types)

with Aclida.String_Types; use Aclida.String_Types;

package Aclida.CLI.Validation.Condition_Interface is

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
   --  Abstract Condition Interface
   ---------------------------------------------------------------------------

   --  Abstract interface for evaluating constraint conditions.
   --
   --  All condition types (typed comparisons, presence checks, logical
   --  operators) must implement this interface to participate in the
   --  constraint evaluation system.
   --
   --  **Usage Example:**
   --
   --     Condition : Condition_Interface_Ref := Make_Less_Than_Condition(...);
   --     Result    : Boolean := Evaluate(Condition.all, Is_Present'Access, Get_Value'Access);
   type Condition_Interface is interface;

   --  Pointer to condition interface for polymorphic storage
   type Condition_Interface_Ref is access all Condition_Interface'Class;

   --  Evaluates the condition against the current argument state.
   --
   --  This is the core evaluation function that determines whether the
   --  condition is satisfied given the current parsed arguments.
   --
   --  @param Self The condition instance
   --  @param Is_Present Callback to check argument presence
   --  @param Get_Value Callback to retrieve argument values
   --  @return True if the condition is satisfied, False otherwise
   function Evaluate
     (Self       : Condition_Interface;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function := null)
      return Boolean is abstract;

   --  Generates a human-readable description of the condition.
   --
   --  Used for error message generation and debugging. Should describe
   --  what the condition checks in plain English.
   --
   --  **Example outputs:**
   --    - "option --age is less than 18"
   --    - "option --login-method equals 'basic'"
   --    - "(option --verbose is present) and (option --quiet is present)"
   --
   --  @param Self The condition instance
   --  @return Human-readable condition description
   function To_String (Self : Condition_Interface) return String_Type is abstract;

   --  Returns the primary option name this condition checks.
   --
   --  Used for error message generation to identify which option triggered
   --  a constraint violation. For compound conditions (And/Or), returns
   --  the name of the first/primary option.
   --
   --  @param Self The condition instance
   --  @return The option name, or empty string for complex conditions
   function Get_Primary_Option_Name
     (Self : Condition_Interface) return String_Type is abstract;

end Aclida.CLI.Validation.Condition_Interface;
