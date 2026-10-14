-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Rules - Typed Constraint Rules
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Typed_Rules
--
--  Purpose: Bridge between typed constraints and validation system
--
--  Responsibilities:
--    * Create rules from typed conditions and effects
--    * Generate automatic error messages when none provided
--    * Integrate with existing validation infrastructure
--
--  Design Notes:
--    This package provides the Rule() constructor that users call to
--    create constraint rules.
--
--    Auto-message generation:
--    - If no message provided, generate from condition and effect
--    - Include option names and comparison descriptions
--    - Make messages user-friendly and actionable
--
--  **Usage Example:**
--
--     with Aclida.CLI.Validation.Typed_Rules;
--     use Aclida.CLI.Validation.Typed_Rules;
--     use Aclida.CLI.Validation.Constraints;
--
--     Root.Add_Constraint (App,
--       Rule (Cond => Present(Age_Option) and
--                     Age_Options.Constraints(Age_Option).Less_Than(18),
--             Eff  => Must_Not_Have(Args("nightclub"))));
--     -- Message auto-generated:
--     -- "Option --nightclub is not allowed when --age < 18"
--
--  Requirements Coverage:
--    - FUNC-VAL-014: Rule-based constraint system (condition + effect + message + severity) @relation(FUNC-VAL-014)
--    - FUNC-VAL-015: Constraint validation execution (order, error messages, short-circuit) @relation(FUNC-VAL-015)
--    - FUNC-VCAR-001: Argument-reference callback contract (cascaded to Evaluate formals) @relation(FUNC-VCAR-001)
--
--  External Effects: None (pure rule construction)
--  Thread Safety: Thread-safe (stateless)
--  SPARK Status: N/A

with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.CLI.Validation.Concrete_Effects;

package Aclida.CLI.Validation.Typed_Rules is

   ---------------------------------------------------------------------------
   --  Type Re-exports
   ---------------------------------------------------------------------------

   subtype Condition_Interface_Ref is Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;

   subtype Effect_Interface_Ref is Aclida.CLI.Validation.Effect_Interface.Effect_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Severity Level
   ---------------------------------------------------------------------------

   --  Severity of a rule, weakest first.  Warning is reported but never
   --  blocks.  Error blocks the handler and is collected with the other
   --  failures.  Fatal blocks AND stops evaluation at the first one: the
   --  failures collected so far plus the fatal one are reported together
   --  (Track 2 A8, llr_9_val.17).
   type Severity_Level is (Warning, Error, Fatal);

   ---------------------------------------------------------------------------
   --  Rule Origin (ADR-0033 §9)
   ---------------------------------------------------------------------------

   --  The helper that built a rule: a relationship helper of
   --  Typed_Relationships, a value-driven When_* helper of a constrained
   --  generic, or Origin_Custom for a rule built with Rule ().
   --  @relation(FUNC-VAL-003) @relation(FUNC-VAL-014)
   type Rule_Origin is
     (Origin_Custom,
      Origin_Mutually_Exclusive,
      Origin_At_Least_One,
      Origin_Exactly_One,
      Origin_Co_Occurring,
      Origin_Requires,
      Origin_Implies,
      Origin_Conflicts,
      Origin_Value_Driven);

   --  The argument handles a helper was given, in call order (the source
   --  first for Requires / Implies / value-driven helpers).
   subtype Member_List is Aclida.CLI.Validation.Condition_Interface.Handle_Vectors.Vector;

   subtype Argument_Access_Array is Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   ---------------------------------------------------------------------------
   --  Typed Rule Type
   ---------------------------------------------------------------------------

   --  A typed rule combines a condition and effect with optional message.
   --
   --  When the condition evaluates to true, the effect must be satisfied.
   --  If no message is provided, one is automatically generated based on
   --  the condition and effect descriptions.
   --
   --  Note: This type is publicly visible (not private) to allow:
   --  1. SPARK formal container instantiation (requires visible equality)
   --  2. Future SPARK formal verification (requires visible structure)
   type Typed_Rule is record
      Id        : String_Type := Empty_String;
      Condition : Condition_Interface_Ref := null;
      Effect    : Effect_Interface_Ref := null;
      Message   : String_Type := Empty_String;
      Severity  : Severity_Level := Error;
      Origin    : Rule_Origin := Origin_Custom;
      Members   : Member_List := Aclida.CLI.Validation.Condition_Interface.Handle_Vectors.Empty_Vector;
   end record;

   --  Primitive equality operation for Typed_Rule (required for containers)
   overriding
   function "=" (Left, Right : Typed_Rule) return Boolean;

   ---------------------------------------------------------------------------
   --  Rule Constructors
   ---------------------------------------------------------------------------

   --  Creates a rule: if condition is true, effect must be satisfied.
   --
   --  The message parameter is optional. If not provided (empty string),
   --  an error message will be automatically generated from the condition
   --  and effect when a constraint violation occurs.
   --
   --  **Example auto-generated messages:**
   --    Condition: Present(Age) and Age.Less_Than(18) and Present(Nightclub)
   --    Effect: Fail
   --    → "Constraint violated: (option --age is present) and
   --       (option --age < 18) and (option --nightclub is present)"
   --
   --  @param Cond The condition to check
   --  @param Eff The effect to apply when condition is true
   --  @param Message Optional custom error message
   --  @return A typed rule
   function Rule
     (Cond : Condition_Interface_Ref; Eff : Effect_Interface_Ref; Message : String_Type := Empty_String)
      return Typed_Rule;

   --  Creates a rule with an always-true condition.
   --
   --  This is equivalent to Rule(Always, Eff, Message) but more concise.
   --
   --  @param Eff The effect that must always be satisfied
   --  @param Message Optional custom error message
   --  @return A typed rule
   function Rule (Eff : Effect_Interface_Ref; Message : String_Type := Empty_String) return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Rule Customization (Fluent API)
   ---------------------------------------------------------------------------

   --  Sets a custom identifier for the rule.
   --
   --  Rule IDs can be used for debugging and error reporting.
   --
   --  @param R The rule to customize
   --  @param Id The identifier string
   --  @return Modified rule
   function With_Id (R : Typed_Rule; Id : String_Type) return Typed_Rule;

   --  Sets or updates the error message.
   --
   --  This overrides any previously set message or auto-generated message.
   --
   --  @param R The rule to customize
   --  @param Msg The custom error message
   --  @return Modified rule
   function With_Message (R : Typed_Rule; Msg : String_Type) return Typed_Rule;

   --  Marks the rule as a warning instead of an error.
   --
   --  Warnings are reported but don't stop execution.
   --
   --  @param R The rule to customize
   --  @return Modified rule marked as warning
   function As_Warning (R : Typed_Rule) return Typed_Rule;

   --  Marks the rule as fatal instead of an error.
   --
   --  A fatal failure stops constraint evaluation at the first one: it is
   --  reported together with the failures collected before it, and the
   --  rules declared after it are not evaluated (Track 2 A8,
   --  llr_9_val.17).  It blocks the handler like an error.
   --
   --  @param R The rule to customize
   --  @return Modified rule marked as fatal
   function As_Fatal (R : Typed_Rule) return Typed_Rule;

   --  Records the helper that built the rule and its argument handles.
   --  Called by the relationship and value-driven helpers; it changes no
   --  evaluation.
   --
   --  @param R The rule to tag
   --  @param Origin The helper kind
   --  @param Members The handles given to the helper, in call order
   --  @return R with Origin and Members set
   --  @relation(FUNC-VAL-003)
   function With_Origin (R : Typed_Rule; Origin : Rule_Origin; Members : Argument_Access_Array) return Typed_Rule;

   --  A value-driven rule: Rule (Cond, Eff) tagged Origin_Value_Driven with
   --  Source then Targets as members.  Shared by the When_* helpers of the
   --  constrained generics.
   --  @relation(FUNC-VAL-011)
   function Value_Rule
     (Source  : Aclida.CLI.Validation.Concrete_Effects.Argument_Access;
      Cond    : Condition_Interface_Ref;
      Eff     : Effect_Interface_Ref;
      Targets : Argument_Access_Array) return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)
   ---------------------------------------------------------------------------

   --  Append to Into the nodes of the rule's condition (children first) and
   --  return the index of its root.  A null condition (the rule never
   --  applies) is an Op_Never node.  No evaluation.
   --  @relation(FUNC-VAL-014)
   procedure Describe_Condition
     (R : Typed_Rule; Into : in out Aclida.CLI.Validation.Condition_Interface.Rule_Node_List; Root : out Positive);

   --  Append to Into the nodes of the rule's effect (children first) and
   --  return the index of its root (an Op_Unknown node for a null effect).
   --  @relation(FUNC-VAL-014)
   procedure Describe_Effect
     (R : Typed_Rule; Into : in out Aclida.CLI.Validation.Condition_Interface.Rule_Node_List; Root : out Positive);

   ---------------------------------------------------------------------------
   --  Rule Evaluation (Internal)
   ---------------------------------------------------------------------------

   --  Evaluates the rule's condition and effect.
   --
   --  This is called internally by the validation system.
   --  Callbacks operate on captured Argument_Access handles per FUNC-VCAR-001.
   --
   --  @param R The rule to evaluate
   --  @param Is_Present Callback to check argument presence via captured handle
   --  @param Get_Value Callback to retrieve argument values via captured handle
   --  @return Validation result (Success or Failure with message)
   --  @relation(FUNC-VCAR-001)
   function Evaluate
     (R          : Typed_Rule;
      Is_Present : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
      Get_Value  : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null)
      return Aclida.CLI.Validation.Validation_Result;

   --  Evaluates the rule and reports whether a failure is framework-blocking.
   --
   --  A rule fails when its condition is not definitely false and its effect
   --  is not satisfied.  Blocking is True exactly when the condition's
   --  evaluated outcome on that failing path was Unknown -- a value-dependent
   --  leaf actually read an argument whose conversion failed -- so the
   --  framework cannot decide the rule soundly and stops evaluation at it
   --  (Track 2 A14, llr_9_val.17).  A declared Fatal or a Warning severity is
   --  not part of Blocking; the caller applies it.
   --
   --  @param R The rule to evaluate
   --  @param Is_Present Callback to check argument presence
   --  @param Blocking Set to True when the failure is framework-blocking
   --  @param Get_Value Callback to retrieve argument values
   --  @param Conversion_Failed Callback to check whether a value failed
   --         conversion
   --  @return Validation result (Success or Failure with message)
   --  @relation(FUNC-VCAR-001)
   function Evaluate_With_Blocking
     (R                 : Typed_Rule;
      Is_Present        : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
      Blocking          : out Boolean;
      Get_Value         : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null;
      Conversion_Failed : Aclida.CLI.Validation.Condition_Interface.Argument_Conversion_Failed_Function := null)
      return Aclida.CLI.Validation.Validation_Result;

end Aclida.CLI.Validation.Typed_Rules;
