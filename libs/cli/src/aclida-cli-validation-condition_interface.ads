-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Condition_Interface - Abstract Constraint Conditions
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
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
--    using callback functions operating on captured Argument_Access handles
--    rather than by-name argument lookups (per ADR-0015).
--
--  Requirements Coverage:
--    - FUNC-VCAR-001: Argument-reference callback contract @relation(FUNC-VCAR-001)
--    - FUNC-VCAR-002: Flag-specific presence callback (satisfied via dispatching Is_Set) @relation(FUNC-VCAR-002)
--    - FUNC-VCAR-007: Removal of by-name callback access types @relation(FUNC-VCAR-007)
--
--  External Effects: None (evaluation delegates to provided callbacks)
--  Thread Safety: Thread-safe (interface only, implementations vary)
--  SPARK Status: N/A

with Aclida.CLI.Arguments;
with String_Types; use String_Types;

package Aclida.CLI.Validation.Condition_Interface is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   ---------------------------------------------------------------------------
   --  Evaluation Context Functions
   ---------------------------------------------------------------------------

   --  Checks whether a registered argument was provided by the user.
   --
   --  Uses the captured handle established at rule-construction time.
   --  A single Argument_Access covers both options and flags: dispatching
   --  Is_Set on the underlying Abstract_Argument yields the correct presence
   --  answer for each concrete type (FUNC-VCAR-002).
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return True if the argument was provided by the user
   --  @relation(FUNC-VCAR-001)
   type Argument_Present_Function is access function (Argument_Ref : Argument_Access) return Boolean;

   --  Retrieves the parsed value of a registered argument as a String_Type.
   --
   --  Returns Empty_String when the argument was not provided.
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return The argument value as String_Type, or Empty_String if absent
   --  @relation(FUNC-VCAR-001)
   type Argument_Value_Function is access function (Argument_Ref : Argument_Access) return String_Type;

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
      Get_Value  : Argument_Value_Function := null) return Boolean
   is abstract;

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
   function Get_Primary_Option_Name (Self : Condition_Interface) return String_Type is abstract;

   ---------------------------------------------------------------------------
   --  Involved Arguments (ADR-0030, FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   --  Why an argument takes part in a failed rule.
   type Involvement_Role is
     (Role_Present,    --  present, it makes the condition true
      Role_Value,      --  its value makes the condition true
      Role_Missing,    --  the effect requires it and it is absent
      Role_Missing_Any, --  the effect requires one of a set, and none is present
      Role_Forbidden); --  the effect forbids it and it is present

   type Involvement is record
      Arg  : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Role : Involvement_Role := Role_Present;
   end record;

   MAX_INVOLVED : constant := 16;

   type Involvement_Array is array (1 .. MAX_INVOLVED) of Involvement;

   --  The arguments that a failed rule involves, in declaration order.
   type Involvement_List is record
      Items : Involvement_Array;
      Count : Natural := 0;
   end record;

   --  Append Arg with Role (ignored beyond MAX_INVOLVED or when already in
   --  the list with that role).
   procedure Add (List : in out Involvement_List; Arg : Argument_Access; Role : Involvement_Role);

   --  Add to Into the arguments that make this condition true (a present
   --  argument, an argument whose value matches).  The default adds
   --  nothing, so application-defined conditions compile unchanged; the
   --  diagnostic then has no span for them.
   --  @relation(FUNC-DIAG-007)
   procedure Collect_Involved
     (Self       : Condition_Interface;
      Is_Present : not null Argument_Present_Function;
      Get_Value  : Argument_Value_Function;
      Into       : in out Involvement_List)
   is null;

end Aclida.CLI.Validation.Condition_Interface;
