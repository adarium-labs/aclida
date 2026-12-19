-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Rules - Typed Constraint Rules
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-014)
--    @relation(FUNC-VAL-015)

with Aclida.CLI.Rule_Witnesses;
with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida.CLI.Validation.Typed_Rules is

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Dsc renames Aclida.CLI.Validation.Descriptions;
   use type Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   ---------------------------------------------------------------------------
   --  Rule texts (private component, ADR-0045 A9)
   ---------------------------------------------------------------------------

   package body Rule_Text is

      use type Aclida.UTF_8_Storage.Stored_String;

      function Id (Item : Texts) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Id_Text);
      end Id;

      function Message (Item : Texts) return Aclida.UTF_8.UTF_8_String is
      begin
         return Aclida.UTF_8_Storage.Value (Item.Message_Text);
      end Message;

      function Make (Id_Value, Message_Value : Aclida.UTF_8.UTF_8_String) return Texts is
      begin
         return
           (Id_Text      => Aclida.UTF_8_Storage.To_Stored (Id_Value),
            Message_Text => Aclida.UTF_8_Storage.To_Stored (Message_Value));
      end Make;

      function Same (Left, Right : Texts) return Boolean is
      begin
         return Left.Id_Text = Right.Id_Text and then Left.Message_Text = Right.Message_Text;
      end Same;

   end Rule_Text;

   ---------------------------------------------------------------------------
   --  Primitive Equality
   ---------------------------------------------------------------------------

   overriding
   function "=" (Left, Right : Typed_Rule) return Boolean is
      use type Condition_Interface_Ref;
      use type Effect_Interface_Ref;
   begin
      --  Compare all components
      --  Note: Access type comparisons check pointer equality
      return
        Rule_Text.Same (Left.Text, Right.Text)
        and then Left.Condition = Right.Condition
        and then Left.Effect = Right.Effect
        and then Left.Severity = Right.Severity
        and then Left.Origin = Right.Origin
        and then Aclida.CLI.Validation.Condition_Interface.Handle_Vectors."=" (Left.Members, Right.Members);
   end "=";

   ---------------------------------------------------------------------------
   --  Rule Constructors
   ---------------------------------------------------------------------------

   function Rule
     (Cond : Condition_Interface_Ref; Eff : Effect_Interface_Ref; Message : Aclida.UTF_8.UTF_8_String := "")
      return Typed_Rule is
   begin
      return
        Typed_Rule'
          (Text      => Rule_Text.Make ("", Message),
           Condition => Cond,
           Effect    => Eff,
           Severity  => Error,
           Origin    => Origin_Custom,
           Members   => Aclida.CLI.Validation.Condition_Interface.Handle_Vectors.Empty_Vector);
   end Rule;

   function Rule (Eff : Effect_Interface_Ref; Message : Aclida.UTF_8.UTF_8_String := "") return Typed_Rule is
   begin
      --  Always condition
      return Rule (Cond => Aclida.CLI.Validation.Concrete_Conditions.Always, Eff => Eff, Message => Message);
   end Rule;

   ---------------------------------------------------------------------------
   --  Rule Customization
   ---------------------------------------------------------------------------

   function With_Id (R : Typed_Rule; Id : Aclida.UTF_8.UTF_8_String) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Text := Rule_Text.Make (Id, Rule_Text.Message (R.Text));
      return Result;
   end With_Id;

   function With_Message (R : Typed_Rule; Msg : Aclida.UTF_8.UTF_8_String) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Text := Rule_Text.Make (Rule_Text.Id (R.Text), Msg);
      return Result;
   end With_Message;

   function Id_Of (R : Typed_Rule) return Aclida.UTF_8.UTF_8_String is
   begin
      return Rule_Text.Id (R.Text);
   end Id_Of;

   function Message_Of (R : Typed_Rule) return Aclida.UTF_8.UTF_8_String is
   begin
      return Rule_Text.Message (R.Text);
   end Message_Of;

   function As_Warning (R : Typed_Rule) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Severity := Warning;
      return Result;
   end As_Warning;

   function As_Fatal (R : Typed_Rule) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Severity := Fatal;
      return Result;
   end As_Fatal;

   function With_Origin (R : Typed_Rule; Origin : Rule_Origin; Members : Argument_Access_Array) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Origin := Origin;
      Cond_If.Handle_Vectors.Clear (Result.Members);
      for Member of Members loop
         Cond_If.Handle_Vectors.Append (Result.Members, Member);
      end loop;
      return Result;
   end With_Origin;

   function Value_Rule
     (Source  : Aclida.CLI.Validation.Concrete_Effects.Argument_Access;
      Cond    : Condition_Interface_Ref;
      Eff     : Effect_Interface_Ref;
      Targets : Argument_Access_Array) return Typed_Rule is
   begin
      return With_Origin (Rule (Cond => Cond, Eff => Eff), Origin_Value_Driven, Source & Targets);
   end Value_Rule;

   ---------------------------------------------------------------------------
   --  Structural Description (ADR-0033 §9)
   ---------------------------------------------------------------------------

   function Describe_Condition (R : Typed_Rule) return Dsc.Description is
      use type Condition_Interface_Ref;
   begin
      if R.Condition = null then
         --  Evaluate treats a null condition as never true.
         return Dsc.Never;
      end if;
      return Cond_If.Describe_Of (R.Condition.all);
   end Describe_Condition;

   function Describe_Effect (R : Typed_Rule) return Dsc.Description is
   begin
      return Aclida.CLI.Validation.Effect_Interface.Describe_Ref (R.Effect);
   end Describe_Effect;

   ---------------------------------------------------------------------------
   --  Rule Evaluation
   ---------------------------------------------------------------------------

   function Evaluate
     (R          : Typed_Rule;
      Is_Present : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
      Get_Value  : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null)
      return Aclida.CLI.Validation.Validation_Result
   is
      Blocking : Boolean;
   begin
      return Evaluate_With_Blocking (R, Is_Present, Blocking, Get_Value, null);
   end Evaluate;

   function Evaluate_With_Blocking
     (R                 : Typed_Rule;
      Is_Present        : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
      Blocking          : out Boolean;
      Get_Value         : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null;
      Conversion_Failed : Aclida.CLI.Validation.Condition_Interface.Argument_Conversion_Failed_Function := null)
      return Aclida.CLI.Validation.Validation_Result
   is
      --  The witnesses are not needed here: the diagnostics evaluate through
      --  Aclida.CLI.Rule_Witnesses, which fills them.
      Witnesses : Cond_If.Involvement_List;
   begin
      return
        Aclida.CLI.Rule_Witnesses.Evaluate_With_Witnesses
          (R, Is_Present, Blocking, Get_Value, Conversion_Failed, Witnesses);
   end Evaluate_With_Blocking;

end Aclida.CLI.Validation.Typed_Rules;
