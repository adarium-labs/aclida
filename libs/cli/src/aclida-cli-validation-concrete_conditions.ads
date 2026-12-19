-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Concrete_Conditions - Built-in Condition Types
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Validation.Concrete_Conditions
--
--  Purpose: Provides concrete implementations of common condition types
--
--  Responsibilities:
--    * Implement Present/Absent conditions
--    * Implement logical operators (And, Or, Not)
--    * Implement Always/Never conditions
--
--  Design Notes:
--    These are the non-generic, universally applicable conditions that
--    don't require type-specific knowledge. They work directly with
--    option instances.
--
--    Logical operators allow composition of typed and non-typed conditions:
--      Present(Age_Option) and Age_Constraints.Less_Than(18)
--
--  Requirements Coverage:
--    - FUNC-VAL-012: Composable constraint conditions (AND, OR, NOT operators) @relation(FUNC-VAL-012)
--    - FUNC-VCAR-003: Validation rule stores captured handles (Present/Absent) @relation(FUNC-VCAR-003)
--
--  External Effects: None (pure implementations)
--  Thread Safety: Thread-safe (stateless implementations)
--  SPARK Status: N/A

with Aclida.CLI.Arguments;
with Aclida.CLI.Validation.Condition_Interface;
with Aclida.UTF_8;

package Aclida.CLI.Validation.Concrete_Conditions is

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

   subtype Argument_Access is Aclida.CLI.Arguments.Argument_Access;
   subtype Condition_Interface_Ref is Cond_If.Condition_Interface_Ref;

   --  Make access-type equality directly visible for the null guards below.
   use type Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Presence Conditions
   ---------------------------------------------------------------------------

   --  Creates a condition that checks if an option is present.
   --
   --  This version takes an option instance and extracts its name.
   --
   --  @param Option_Instance The option to check for presence
   --  @return A condition that is true when the option is present
   function Present (Option_Instance : Argument_Access) return Condition_Interface_Ref;

   --  Creates a condition that checks if an option is absent.
   --
   --  @param Option_Instance The option to check for absence
   --  @return A condition that is true when the option is NOT present
   function Absent (Option_Instance : Argument_Access) return Condition_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Logical Operators
   ---------------------------------------------------------------------------

   --  Creates a condition that is true when both conditions are true.
   --
   --  @param Left First condition (must not be null)
   --  @param Right Second condition (must not be null)
   --  @return A condition representing (Left AND Right)
   function Make_And_Condition
     (Left : Condition_Interface_Ref; Right : Condition_Interface_Ref) return Condition_Interface_Ref
   with Pre => Left /= null and then Right /= null;

   --  Creates a condition that is true when either condition is true.
   --
   --  @param Left First condition (must not be null)
   --  @param Right Second condition (must not be null)
   --  @return A condition representing (Left OR Right)
   function Make_Or_Condition
     (Left : Condition_Interface_Ref; Right : Condition_Interface_Ref) return Condition_Interface_Ref
   with Pre => Left /= null and then Right /= null;

   --  Creates a condition that negates another condition.
   --
   --  @param Inner The condition to negate (must not be null)
   --  @return A condition representing (NOT Inner)
   function Make_Not_Condition (Inner : Condition_Interface_Ref) return Condition_Interface_Ref
   with Pre => Inner /= null;

   ---------------------------------------------------------------------------
   --  Logical Operator Overloads (for natural syntax)
   ---------------------------------------------------------------------------

   --  Operator overload for "and" - enables natural syntax:
   --    Present(Age_Option) and Age_Options.Constraints(Age_Option).Less_Than(18)
   function "and" (Left : Condition_Interface_Ref; Right : Condition_Interface_Ref) return Condition_Interface_Ref
   renames Make_And_Condition;

   --  Operator overload for "or" - enables natural syntax:
   --    Present(Verbose_Flag) or Present(Debug_Flag)
   function "or" (Left : Condition_Interface_Ref; Right : Condition_Interface_Ref) return Condition_Interface_Ref
   renames Make_Or_Condition;

   --  Operator overload for "not" - enables natural syntax:
   --    not Present(Quiet_Flag)
   function "not" (Cond : Condition_Interface_Ref) return Condition_Interface_Ref renames Make_Not_Condition;

   ---------------------------------------------------------------------------
   --  Constant Conditions
   ---------------------------------------------------------------------------

   --  Creates a condition that is always true.
   --
   --  Useful as a placeholder or for unconditional rules.
   --
   --  @return A condition that always evaluates to true
   function Always return Condition_Interface_Ref;

   --  Creates a condition that is always false.
   --
   --  Useful for testing or temporarily disabling rules.
   --
   --  @return A condition that always evaluates to false
   function Never return Condition_Interface_Ref;

   --  The condition of a rule as a diagnostic shows it (FUNC-DIAG-007): the
   --  text of the condition without a presence test that a test on the
   --  value of the same option implies ("'--age' < '18'", not
   --  "('--age' is present) and ('--age' < '18')"); "and" / "or" join
   --  the parts, with parentheses around a nested group.
   --  @relation(FUNC-DIAG-007)
   function Rule_Text (Condition : Cond_If.Condition_Interface'Class) return Aclida.UTF_8.UTF_8_String;

private

   ---------------------------------------------------------------------------
   --  Internal Condition Implementations
   ---------------------------------------------------------------------------

   --  Present condition (checks if option was provided)
   --  Stores the captured Argument_Access handle (not the argument name).
   --  @relation(FUNC-VCAR-003)
   type Present_Condition is new Cond_If.Condition_Interface with record
      Target : Argument_Access;
   end record;

   overriding
   function Evaluate
     (Self       : Present_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Present_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Present_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Present_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : Present_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   --  Absent condition (checks if option was NOT provided)
   --  Stores the captured Argument_Access handle (not the argument name).
   --  @relation(FUNC-VCAR-003)
   type Absent_Condition is new Cond_If.Condition_Interface with record
      Target : Argument_Access;
   end record;

   overriding
   function Evaluate
     (Self       : Absent_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Absent_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Absent_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Absent_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : Absent_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   --  AND condition (both must be true)
   type And_Condition is new Cond_If.Condition_Interface with record
      Left  : Condition_Interface_Ref;
      Right : Condition_Interface_Ref;
   end record;

   overriding
   function Evaluate
     (Self       : And_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function Evaluate_Outcome
     (Self              : And_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome;

   overriding
   function To_String (Self : And_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : And_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : And_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : And_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   --  OR condition (at least one must be true)
   type Or_Condition is new Cond_If.Condition_Interface with record
      Left  : Condition_Interface_Ref;
      Right : Condition_Interface_Ref;
   end record;

   overriding
   function Evaluate
     (Self       : Or_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function Evaluate_Outcome
     (Self              : Or_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome;

   overriding
   function To_String (Self : Or_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Or_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Or_Condition; Into : in out Cond_If.Description);

   overriding
   function Explain
     (Self              : Or_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   --  NOT condition (negation)
   type Not_Condition is new Cond_If.Condition_Interface with record
      Inner : Condition_Interface_Ref;
   end record;

   overriding
   function Evaluate
     (Self       : Not_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function Evaluate_Outcome
     (Self              : Not_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome;

   overriding
   function Explain
     (Self              : Not_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome;

   overriding
   function To_String (Self : Not_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Not_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Not_Condition; Into : in out Cond_If.Description);

   --  Always-true condition
   type Always_Condition is new Cond_If.Condition_Interface with null record;

   overriding
   function Evaluate
     (Self       : Always_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Always_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Always_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Always_Condition; Into : in out Cond_If.Description);

   --  Always-false condition
   type Never_Condition is new Cond_If.Condition_Interface with null record;

   overriding
   function Evaluate
     (Self       : Never_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean;

   overriding
   function To_String (Self : Never_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   function Get_Primary_Option_Name (Self : Never_Condition) return Aclida.UTF_8.UTF_8_String;

   overriding
   procedure Describe (Self : Never_Condition; Into : in out Cond_If.Description);

end Aclida.CLI.Validation.Concrete_Conditions;
