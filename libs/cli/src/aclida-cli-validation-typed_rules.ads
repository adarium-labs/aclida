-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Rules - Typed Constraint Rules
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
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
--    create constraint rules. It bridges our new typed constraint system
--    with the existing validation framework.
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
--  External Effects: None (pure rule construction)
--  Thread Safety: Thread-safe (stateless)
--  SPARK Status: Not Applicable (uses access types)

with Aclida.CLI.Validation.Condition_Interface;
with Aclida.CLI.Validation.Effect_Interface;
with Aclida.String_Types; use Aclida.String_Types;

package Aclida.CLI.Validation.Typed_Rules is

   ---------------------------------------------------------------------------
   --  Type Re-exports
   ---------------------------------------------------------------------------

   subtype Condition_Interface_Ref is
     Aclida.CLI.Validation.Condition_Interface.Condition_Interface_Ref;
   
   subtype Effect_Interface_Ref is
     Aclida.CLI.Validation.Effect_Interface.Effect_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Typed Rule Type
   ---------------------------------------------------------------------------

   --  A typed rule combines a condition and effect with optional message.
   --
   --  When the condition evaluates to true, the effect must be satisfied.
   --  If no message is provided, one is automatically generated based on
   --  the condition and effect descriptions.
   type Typed_Rule is private;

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
     (Cond    : Condition_Interface_Ref;
      Eff     : Effect_Interface_Ref;
      Message : String := "") return Typed_Rule;

   --  Creates a rule with an always-true condition.
   --
   --  This is equivalent to Rule(Always, Eff, Message) but more concise.
   --
   --  @param Eff The effect that must always be satisfied
   --  @param Message Optional custom error message
   --  @return A typed rule
   function Rule
     (Eff     : Effect_Interface_Ref;
      Message : String := "") return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Rule Customization (Fluent API)
   ---------------------------------------------------------------------------

   --  Sets a custom identifier for the rule.
   --
   --  Rule IDs can be used for debugging and selective rule disabling.
   --
   --  @param R The rule to customize
   --  @param Id The identifier string
   --  @return Modified rule
   function With_Id (R : Typed_Rule; Id : String) return Typed_Rule;

   --  Sets or updates the error message.
   --
   --  This overrides any previously set message or auto-generated message.
   --
   --  @param R The rule to customize
   --  @param Msg The custom error message
   --  @return Modified rule
   function With_Message (R : Typed_Rule; Msg : String) return Typed_Rule;

   --  Marks the rule as a warning instead of an error.
   --
   --  Warnings are reported but don't stop execution.
   --
   --  @param R The rule to customize
   --  @return Modified rule marked as warning
   function As_Warning (R : Typed_Rule) return Typed_Rule;

   ---------------------------------------------------------------------------
   --  Rule Evaluation (Internal)
   ---------------------------------------------------------------------------

   --  Evaluates the rule's condition and effect.
   --
   --  This is called internally by the validation system.
   --
   --  @param R The rule to evaluate
   --  @param Is_Present Callback to check argument presence
   --  @param Get_Value Callback to retrieve argument values
   --  @return Validation result (Success or Failure with message)
   function Evaluate
     (R          : Typed_Rule;
      Is_Present : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
      Get_Value  : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null)
      return Aclida.CLI.Validation.Validation_Result;

private

   ---------------------------------------------------------------------------
   --  Severity Level
   ---------------------------------------------------------------------------

   type Severity_Level is (Error, Warning);

   ---------------------------------------------------------------------------
   --  Private Rule Implementation
   ---------------------------------------------------------------------------

   type Typed_Rule is record
      Id        : String_Type := Empty_String;
      Condition : Condition_Interface_Ref := null;
      Effect    : Effect_Interface_Ref := null;
      Message   : String_Type := Empty_String;
      Severity  : Severity_Level := Error;
   end record;

   ---------------------------------------------------------------------------
   --  Rule Comparison
   ---------------------------------------------------------------------------

   --  Compares two rules for equality.
   --
   --  Two rules are considered equal if their condition and effect references
   --  point to the same objects (pointer equality).
   --
   --  @param Left First rule
   --  @param Right Second rule
   --  @return True if rules are equal
   function "=" (Left, Right : Typed_Rule) return Boolean;

end Aclida.CLI.Validation.Typed_Rules;
