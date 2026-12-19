-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Constraints - Generic Type-Safe Constraints
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;
with Aclida.CLI.Validation.Descriptions;
with Aclida.UTF_8;

package body Aclida.CLI.Validation.Typed_Constraints is

   package Dsc renames Aclida.CLI.Validation.Descriptions;

   use type Cond_If.Argument_Conversion_Failed_Function;

   ---------------------------------------------------------------------------
   --  Helper: Get Option Name
   ---------------------------------------------------------------------------

   function Get_Option_Name (Option_Ref : Argument_Access) return String_Type
   is (To_String_Type (Aclida.CLI.Arguments.Get_Display_Name (Option_Ref)));

   ---------------------------------------------------------------------------
   --  Helper: Get Typed Value from Option
   ---------------------------------------------------------------------------

   --  This is the critical function that recovers type information.
   --  Since we can't know the concrete type here, we need the caller
   --  (the typed option package) to provide a way to retrieve typed values.
   --  For now, we'll work with the string representation and parse it.

   procedure Try_Get_Value
     (Option_Ref : Argument_Access;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function;
      Result     : out T;
      Present    : out Boolean)
   is
      --  Get_Value is part of the generic callback contract but the typed
      --  value is read through the generic formal Get_Typed_Value below, so
      --  the string accessor is genuinely unused here.
      pragma Unreferenced (Get_Value);
   begin
      --  Presence first (llr_9_val.4): a declared default makes
      --  Has_Typed_Value true, but it is not presence, so a value-indexed
      --  condition must not fire on it.
      if not Is_Present (Option_Ref) then
         Present := False;
         return;
      end if;

      --  Check if the option has a typed value using the generic formal accessor
      if not Has_Typed_Value (Option_Ref) then
         Present := False;
         return;
      end if;

      --  Retrieve the typed value directly using the generic formal accessor
      Result := Get_Typed_Value (Option_Ref);
      Present := True;
   end Try_Get_Value;

   ---------------------------------------------------------------------------
   --  Typed_Comparison_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Typed_Comparison_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      Actual_Value : T;
      Present      : Boolean;
   begin
      --  First check if option is present and get its typed value
      Try_Get_Value (Self.Option_Ref, Is_Present, Get_Value, Actual_Value, Present);
      if not Present then
         return False;  --  Not present means condition is false

      end if;

      --  Perform the comparison based on comparison kind
      case Self.Comparison is
         when Lt =>
            return Actual_Value < Self.Value;

         when Le =>
            return Actual_Value <= Self.Value;

         when Gt =>
            return Actual_Value > Self.Value;

         when Ge =>
            return Actual_Value >= Self.Value;

         when Eq =>
            return Actual_Value = Self.Value;

         when Ne =>
            return Actual_Value /= Self.Value;
      end case;
   end Evaluate;

   --  A comparison reads the option's value.  When that value failed
   --  conversion the outcome is Unknown, never a definite False: presence
   --  is not what is compared (Track 2 A14).
   overriding
   function Evaluate_Outcome
     (Self              : Typed_Comparison_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome
   is
      Actual_Value : T;
      Present      : Boolean;
      Satisfied    : Boolean;
   begin
      if Conversion_Failed /= null and then Conversion_Failed (Self.Option_Ref) then
         return Cond_If.Condition_Unknown;
      end if;

      Try_Get_Value (Self.Option_Ref, Is_Present, Get_Value, Actual_Value, Present);
      if not Present then
         return Cond_If.Condition_False;
      end if;

      case Self.Comparison is
         when Lt =>
            Satisfied := Actual_Value < Self.Value;

         when Le =>
            Satisfied := Actual_Value <= Self.Value;

         when Gt =>
            Satisfied := Actual_Value > Self.Value;

         when Ge =>
            Satisfied := Actual_Value >= Self.Value;

         when Eq =>
            Satisfied := Actual_Value = Self.Value;

         when Ne =>
            Satisfied := Actual_Value /= Self.Value;
      end case;

      return (if Satisfied then Cond_If.Condition_True else Cond_If.Condition_False);
   end Evaluate_Outcome;

   overriding
   function To_String (Self : Typed_Comparison_Condition) return String_Type is
      Option_Name : constant String_Type := Get_Option_Name (Self.Option_Ref);
      Operator    : constant String :=
        (case Self.Comparison is
           when Lt => "<",
           when Le => "<=",
           when Gt => ">",
           when Ge => ">=",
           when Eq => "=",
           when Ne => "/=");
      Value_Str   : constant String_Type := Image (Self.Value);
   begin
      return
        To_String_Type ("'")
        & Option_Name
        & To_String_Type ("' ")
        & To_String_Type (Operator)
        & To_String_Type (" '")
        & Value_Str
        & To_String_Type ("'");
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Typed_Comparison_Condition) return String_Type is
   begin
      return To_String_Type (Aclida.CLI.Arguments.Get_Name (Self.Option_Ref));
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Typed_Range_Condition Implementation
   ---------------------------------------------------------------------------

   overriding
   function Evaluate
     (Self       : Typed_Range_Condition;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Get_Value  : Cond_If.Argument_Value_Function := null) return Boolean
   is
      Actual_Value : T;
      Present      : Boolean;
   begin
      Try_Get_Value (Self.Option_Ref, Is_Present, Get_Value, Actual_Value, Present);
      if not Present then
         return False;
      end if;

      return Actual_Value >= Self.Min_Value and then Actual_Value <= Self.Max_Value;
   end Evaluate;

   --  A range check reads the option's value: a conversion failure makes the
   --  outcome Unknown (Track 2 A14).
   overriding
   function Evaluate_Outcome
     (Self              : Typed_Range_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null) return Cond_If.Condition_Outcome
   is
      Actual_Value : T;
      Present      : Boolean;
   begin
      if Conversion_Failed /= null and then Conversion_Failed (Self.Option_Ref) then
         return Cond_If.Condition_Unknown;
      end if;

      Try_Get_Value (Self.Option_Ref, Is_Present, Get_Value, Actual_Value, Present);
      if not Present then
         return Cond_If.Condition_False;
      end if;

      return
        (if Actual_Value >= Self.Min_Value and then Actual_Value <= Self.Max_Value
         then Cond_If.Condition_True
         else Cond_If.Condition_False);
   end Evaluate_Outcome;

   overriding
   function To_String (Self : Typed_Range_Condition) return String_Type is
      Option_Name : constant String_Type := Get_Option_Name (Self.Option_Ref);
      Min_Str     : constant String_Type := Image (Self.Min_Value);
      Max_Str     : constant String_Type := Image (Self.Max_Value);
   begin
      return
        To_String_Type ("'")
        & Option_Name
        & To_String_Type ("'")
        & To_String_Type (" in the range ")
        & Min_Str
        & To_String_Type (" .. ")
        & Max_Str;
   end To_String;

   overriding
   function Get_Primary_Option_Name (Self : Typed_Range_Condition) return String_Type is
   begin
      return To_String_Type (Aclida.CLI.Arguments.Get_Name (Self.Option_Ref));
   end Get_Primary_Option_Name;

   ---------------------------------------------------------------------------
   --  Condition Factory Functions
   ---------------------------------------------------------------------------

   function Make_Comparison_Condition
     (Option_Instance : Argument_Access; Comparison : Comparison_Kind; Value : T) return Condition_Interface_Ref is
   begin
      return new Typed_Comparison_Condition'(Option_Ref => Option_Instance, Comparison => Comparison, Value => Value);
   end Make_Comparison_Condition;

   function Make_Less_Than_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref is
   begin
      return Make_Comparison_Condition (Option_Instance, Lt, Value);
   end Make_Less_Than_Condition;

   function Make_Less_Or_Equal_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref
   is
   begin
      return Make_Comparison_Condition (Option_Instance, Le, Value);
   end Make_Less_Or_Equal_Condition;

   function Make_Greater_Than_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref is
   begin
      return Make_Comparison_Condition (Option_Instance, Gt, Value);
   end Make_Greater_Than_Condition;

   function Make_Greater_Or_Equal_Condition
     (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref is
   begin
      return Make_Comparison_Condition (Option_Instance, Ge, Value);
   end Make_Greater_Or_Equal_Condition;

   function Make_Equals_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref is
   begin
      return Make_Comparison_Condition (Option_Instance, Eq, Value);
   end Make_Equals_Condition;

   function Make_Not_Equals_Condition (Option_Instance : Argument_Access; Value : T) return Condition_Interface_Ref is
   begin
      return Make_Comparison_Condition (Option_Instance, Ne, Value);
   end Make_Not_Equals_Condition;

   function Make_In_Range_Condition
     (Option_Instance : Argument_Access; Min_Value : T; Max_Value : T) return Condition_Interface_Ref is
   begin
      return new Typed_Range_Condition'(Option_Ref => Option_Instance, Min_Value => Min_Value, Max_Value => Max_Value);
   end Make_In_Range_Condition;

   ---------------------------------------------------------------------------
   --  Involved Arguments (ADR-0030)  @relation(FUNC-DIAG-007)
   ---------------------------------------------------------------------------

   --  The witness of a value leaf (D-i, lot 1b): a true outcome, or a false
   --  one on a present option, names the option by its value; a false one on
   --  an absent option names its absence; an Unknown outcome names nothing.
   procedure Name_Value_Witness
     (Option     : Argument_Access;
      Outcome    : Cond_If.Condition_Outcome;
      Is_Present : not null Cond_If.Argument_Present_Function;
      Into       : in out Cond_If.Involvement_List) is
   begin
      case Outcome is
         when Cond_If.Condition_True    =>
            Cond_If.Add (Into, Option, Cond_If.Role_Value);

         when Cond_If.Condition_False   =>
            if Is_Present (Option) then
               Cond_If.Add (Into, Option, Cond_If.Role_Value);
            else
               Cond_If.Add (Into, Option, Cond_If.Role_Absent);
            end if;

         when Cond_If.Condition_Unknown =>
            null;
      end case;
   end Name_Value_Witness;

   --  The compared argument, by its value.
   overriding
   function Explain
     (Self              : Typed_Comparison_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      Outcome : constant Cond_If.Condition_Outcome := Self.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
   begin
      Name_Value_Witness (Self.Option_Ref, Outcome, Is_Present, Into);
      return Outcome;
   end Explain;

   overriding
   function Explain
     (Self              : Typed_Range_Condition;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Into              : in out Cond_If.Involvement_List) return Cond_If.Condition_Outcome
   is
      Outcome : constant Cond_If.Condition_Outcome := Self.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
   begin
      Name_Value_Witness (Self.Option_Ref, Outcome, Is_Present, Into);
      return Outcome;
   end Explain;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)  @relation(FUNC-VAL-014)
   ---------------------------------------------------------------------------

   overriding
   procedure Describe (Self : Typed_Comparison_Condition; Into : in out Cond_If.Description) is
      --  BRIDGE (O-U5b-25, retirer en S5b/S5c): Image is String_Type until its family migrates.
      Value : constant Aclida.UTF_8.UTF_8_String := Aclida.CLI.Text_Seam.Message_Text_Of (Image (Self.Value));
   begin
      case Self.Comparison is
         when Lt =>
            Into := Dsc.Less (Self.Option_Ref, Value);

         when Le =>
            Into := Dsc.Less_Or_Equal (Self.Option_Ref, Value);

         when Gt =>
            Into := Dsc.Greater (Self.Option_Ref, Value);

         when Ge =>
            Into := Dsc.Greater_Or_Equal (Self.Option_Ref, Value);

         when Eq =>
            Into := Dsc.Equal (Self.Option_Ref, Value);

         when Ne =>
            Into := Dsc.Not_Equal (Self.Option_Ref, Value);
      end case;
   end Describe;

   overriding
   procedure Describe (Self : Typed_Range_Condition; Into : in out Cond_If.Description) is
   begin
      --  BRIDGE (O-U5b-25, retirer en S5b/S5c): Image is String_Type until its family migrates.
      Into :=
        Dsc.In_Range
          (Self.Option_Ref,
           Aclida.CLI.Text_Seam.Message_Text_Of (Image (Self.Min_Value)),
           Aclida.CLI.Text_Seam.Message_Text_Of (Image (Self.Max_Value)));
   end Describe;

end Aclida.CLI.Validation.Typed_Constraints;
