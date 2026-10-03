-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Effect_Interface - Abstract Constraint Effects
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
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
--    Callback types operate on captured Argument_Access handles rather than
--    by-name argument lookups, consistent with ADR-0015 and the predecessor
--    HANDLER-CAPTURED-ARG-ACCESS feature.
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
with Aclida.CLI.Validation.Condition_Interface;

package Aclida.CLI.Validation.Effect_Interface is

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   --  Array type for argument display-label strings referenced in effects.
   --  Used by Get_Referenced_Arguments for diagnostic output only (not identity).
   type String_Type_Array is array (Positive range <>) of String_Type;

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
      Get_Value  : Argument_Value_Function := null) return Aclida.CLI.Validation.Validation_Result
   is abstract;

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
   function Get_Referenced_Arguments (Self : Effect_Interface) return String_Type_Array is abstract;

   --  Add to Into the arguments that make this effect fail: the required
   --  arguments that are absent, the forbidden arguments that are present
   --  (Condition_Interface.Role_Missing / Role_Forbidden).  The default adds
   --  nothing, so application-defined effects compile unchanged.
   --  @relation(FUNC-DIAG-007)
   procedure Collect_Involved
     (Self       : Effect_Interface;
      Is_Present : not null Argument_Present_Function;
      Into       : in out Aclida.CLI.Validation.Condition_Interface.Involvement_List)
   is null;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)
   ---------------------------------------------------------------------------

   --  Append to Into the nodes describing this effect, children first; the
   --  node of Self is the last one appended (effect operators:
   --  Condition_Interface.Op_Must_Have .. Op_Fail, Op_And, Op_Or).  The
   --  default appends nothing (application-defined effects compile
   --  unchanged); Describe_Into then records an Op_Unknown node.  No
   --  evaluation.
   --  @relation(FUNC-VAL-014)
   procedure Describe (Self : Effect_Interface; Into : in out Aclida.CLI.Validation.Condition_Interface.Rule_Node_List)
   is null;

   --  Describe Effect into Into and return the index of its root node (an
   --  Op_Unknown node when Effect does not describe itself).
   procedure Describe_Into
     (Effect : Effect_Interface'Class;
      Into   : in out Aclida.CLI.Validation.Condition_Interface.Rule_Node_List;
      Root   : out Positive);

end Aclida.CLI.Validation.Effect_Interface;
