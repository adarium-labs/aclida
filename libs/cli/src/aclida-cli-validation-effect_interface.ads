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
with Aclida.CLI.Validation.Descriptions;
with Aclida.UTF_8;

with Ada.Containers.Indefinite_Vectors;

package Aclida.CLI.Validation.Effect_Interface is

   --  The structural description of an effect (see Descriptions).
   subtype Description is Aclida.CLI.Validation.Descriptions.Description;

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;

   --  Array type for argument display-label strings referenced in effects.
   --  Used by Get_Referenced_Arguments for diagnostic output only (not identity).
   package Text_Vectors is new
     Ada.Containers.Indefinite_Vectors (Index_Type => Positive, Element_Type => Aclida.UTF_8.UTF_8_String);

   --  The ordered UTF-8 texts, in order of appearance (no capacity).
   subtype String_Type_Array is Text_Vectors.Vector;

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
   --
   --  One callback type per concept (N3): the effect interface reuses the
   --  condition interface's types instead of redeclaring identical profiles,
   --  so no conversion is needed when a typed rule forwards its callbacks.
   subtype Argument_Present_Function is Condition_Interface.Argument_Present_Function;

   --  Retrieves the parsed value of a registered argument as UTF-8 text.
   --
   --  Returns the empty text when the argument was not provided.
   --
   --  @param Argument_Ref Captured handle obtained at registration time.
   --                       Must not be null.
   --  @return The argument value as UTF_8_String, or the empty text if absent
   --  @relation(FUNC-VCAR-001)
   subtype Argument_Value_Function is Condition_Interface.Argument_Value_Function;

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
   --
   --  This is an abstract tagged type (not an Ada interface) so that the
   --  obsolescent Get_Referenced_Arguments can carry a neutral default: an Ada
   --  interface function primitive must be abstract.
   type Effect_Interface is abstract tagged null record;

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
   function To_String (Self : Effect_Interface) return Aclida.UTF_8.UTF_8_String is abstract;

   --  Lists the argument names referenced by this effect.
   --
   --  Used for error message generation to show which arguments are
   --  involved in the constraint violation.
   --
   --  OBSOLESCENT: not used by the framework; kept for source compatibility.
   --  Diagnostics now go through Describe / Collect_Involved (ADR-0030,
   --  ADR-0033), and this primitive has no consumer outside its own
   --  overrides.  The default returns an empty array, so an application-
   --  defined effect that does not override it compiles unchanged.  Existing
   --  concrete overrides keep dispatching.
   --
   --  @param Self The effect instance
   --  @return Array of argument names, empty by default
   function Get_Referenced_Arguments (Self : Effect_Interface) return String_Type_Array;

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

   --  Describe Self into Into (effect operators: Must_Have, Must_Have_One,
   --  Must_Not_Have, Exactly_One, Fail, Conjoin, Disjoin, built with the
   --  constructors of Descriptions).  The default leaves Into as it is,
   --  which reads as Unknown.  No evaluation.
   --  @relation(FUNC-VAL-014)
   procedure Describe (Self : Effect_Interface; Into : in out Aclida.CLI.Validation.Descriptions.Description) is null;

   --  The description of Effect (Unknown when it does not describe itself).
   --  @relation(FUNC-VAL-014)
   function Describe_Of (Effect : Effect_Interface'Class) return Aclida.CLI.Validation.Descriptions.Description;

   --  Describe_Of for a reference; a null reference is Unknown.
   function Describe_Ref (Effect : Effect_Interface_Ref) return Aclida.CLI.Validation.Descriptions.Description;

end Aclida.CLI.Validation.Effect_Interface;
