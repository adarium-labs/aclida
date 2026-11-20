-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Rules - Typed Constraint Rules
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-014)
--    @relation(FUNC-VAL-015)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida.CLI.Validation.Typed_Rules is

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   use type Aclida.CLI.Validation.Concrete_Effects.Argument_Access_Array;

   ---------------------------------------------------------------------------
   --  Helper: Generate Automatic Error Message
   ---------------------------------------------------------------------------

   function Generate_Auto_Message (Cond : Condition_Interface_Ref; Eff : Effect_Interface_Ref) return String_Type is
      use type Condition_Interface_Ref;
      use type Effect_Interface_Ref;
      --  The "always" / "no effect" fallbacks below are internal literals
      --  for null Condition/Effect refs — unreachable from Typed_Rules.
      --  Evaluate (which early-returns on both) — left untranslated.
      Cond_Desc : constant String_Type := (if Cond /= null then Cond.To_String else To_String_Type ("always"));
      Eff_Desc  : constant String_Type := (if Eff /= null then Eff.To_String else To_String_Type ("no effect"));
   begin
      --  Generate a message based on the condition and effect.
      --  Format: "Effect_Description when Condition_Description"

      --  Special case: if condition is Always, just use effect description.
      if Cond = null then
         return Eff_Desc;
      end if;

      --  Special case: if effect is Fail, describe the invalid condition.
      --  EXCLUSION (I18N-LOCALIZATION): "unconditional failure" is an
      --  INTERNAL sentinel compared here by exact bytes — it is compared,
      --  never rendered, and must NOT be translated (otherwise this
      --  sentinel match silently breaks).
      if Eff_Desc = To_String_Type ("unconditional failure") then
         --  I18N-LOCALIZATION (§4.6.Q, ctxt "error", D4 identity).
         return
           I18n_Calls.Tr_Template
             (Msgid   => "this combination is not allowed: {0}",
              Ctxt    => "error",
              Params  => [1 => Cond_Desc],
              Default => To_String_Type ("this combination is not allowed: ") & Cond_Desc);
      end if;

      --  General case: describe what's required and when.
      --  I18N-LOCALIZATION (§4.6.Q, D4): the "when" join is routed as one
      --  template carrying the two already-translated descriptions.
      return
        I18n_Calls.Tr_Template
          (Msgid   => "{0} when {1}",
           Ctxt    => "error",
           Params  => [Eff_Desc, Cond_Desc],
           Default => Eff_Desc & To_String_Type (" when ") & Cond_Desc);
   end Generate_Auto_Message;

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
        Left.Id = Right.Id
        and then Left.Condition = Right.Condition
        and then Left.Effect = Right.Effect
        and then Left.Message = Right.Message
        and then Left.Severity = Right.Severity
        and then Left.Origin = Right.Origin
        and then Aclida.CLI.Validation.Condition_Interface.Handle_Vectors."=" (Left.Members, Right.Members);
   end "=";

   ---------------------------------------------------------------------------
   --  Rule Constructors
   ---------------------------------------------------------------------------

   function Rule
     (Cond : Condition_Interface_Ref; Eff : Effect_Interface_Ref; Message : String_Type := Empty_String)
      return Typed_Rule is
   begin
      return
        Typed_Rule'
          (Id        => Empty_String,
           Condition => Cond,
           Effect    => Eff,
           Message   => (if Length (Message) > 0 then Message else Empty_String),
           Severity  => Error,
           Origin    => Origin_Custom,
           Members   => Aclida.CLI.Validation.Condition_Interface.Handle_Vectors.Empty_Vector);
   end Rule;

   function Rule (Eff : Effect_Interface_Ref; Message : String_Type := Empty_String) return Typed_Rule is
   begin
      --  Always condition
      return Rule (Cond => Aclida.CLI.Validation.Concrete_Conditions.Always, Eff => Eff, Message => Message);
   end Rule;

   ---------------------------------------------------------------------------
   --  Rule Customization
   ---------------------------------------------------------------------------

   function With_Id (R : Typed_Rule; Id : String_Type) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Id := Id;
      return Result;
   end With_Id;

   function With_Message (R : Typed_Rule; Msg : String_Type) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Message := Msg;
      return Result;
   end With_Message;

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

   procedure Describe_Condition (R : Typed_Rule; Into : in out Cond_If.Rule_Node_List; Root : out Positive) is
      use type Condition_Interface_Ref;
   begin
      if R.Condition = null then
         --  Evaluate treats a null condition as never true.
         Cond_If.Append_Leaf (Into, Cond_If.Op_Never);
         Root := Cond_If.Rule_Node_Vectors.Last_Index (Into);
      else
         Cond_If.Describe_Into (R.Condition.all, Into, Root);
      end if;
   end Describe_Condition;

   procedure Describe_Effect (R : Typed_Rule; Into : in out Cond_If.Rule_Node_List; Root : out Positive) is
      use type Effect_Interface_Ref;
   begin
      if R.Effect = null then
         Cond_If.Append_Leaf (Into, Cond_If.Op_Unknown);
         Root := Cond_If.Rule_Node_Vectors.Last_Index (Into);
      else
         Aclida.CLI.Validation.Effect_Interface.Describe_Into (R.Effect.all, Into, Root);
      end if;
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
      use type Condition_Interface_Ref;
      use type Effect_Interface_Ref;
      use type Cond_If.Condition_Outcome;
      Cond_Outcome : Cond_If.Condition_Outcome;
   begin
      Blocking := False;

      --  A null condition never applies (never true).
      if R.Condition = null then
         return Validation_Success;
      end if;

      Cond_Outcome := R.Condition.Evaluate_Outcome (Is_Present, Get_Value, Conversion_Failed);
      if Cond_Outcome = Cond_If.Condition_False then
         --  Condition is false, rule doesn't apply
         return Validation_Success;
      end if;

      --  True or Unknown: the rule is checked.  Unknown only becomes a
      --  blocking failure if the effect fails (the failing path).
      Blocking := Cond_Outcome = Cond_If.Condition_Unknown;

      if R.Effect = null then
         --  No effect means success
         Blocking := False;
         return Validation_Success;
      end if;

      --  Evaluate the effect.  Effect_Interface.Argument_Value_Function is the
      --  same type as the condition's (N3), so the callbacks forward directly.
      declare
         Effect_Result : constant Validation_Result := R.Effect.Evaluate (Is_Present, Get_Value);
      begin
         if Single_Results.Is_Success (Effect_Result) then
            Blocking := False;
            return Validation_Success;
         end if;

         --  Effect failed - generate appropriate error message
         if Length (R.Message) > 0 then
            --  Use custom message if provided
            return Validation_Failure (R.Message);
         else
            --  Use effect's own error message, or generate one
            declare
               use Single_Results;
               Effect_Error : constant String_Type :=
                 (if Is_Failure (Effect_Result) then Get_Error (Effect_Result).Message else Empty_String);
            begin
               if Length (Effect_Error) > 0 then
                  --  Effect generated its own message - use it,
                  --  enhanced with condition context.
                  --  I18N-LOCALIZATION (§4.6.Q, D4): the " when …" suffix
                  --  is a routed template carrying the condition
                  --  description.
                  return
                    Validation_Failure
                      (I18n_Calls.Tr_Template
                         (Msgid   => "{0} when {1}",
                          Ctxt    => "error",
                          Params  => [Aclida.CLI.I18n.Call_Sites.Opaque (Effect_Error), R.Condition.To_String],
                          Default => Effect_Error & To_String_Type (" when ") & R.Condition.To_String));
               else
                  --  Generate message from condition and effect
                  return Validation_Failure (Generate_Auto_Message (R.Condition, R.Effect));
               end if;
            end;
         end if;
      end;
   end Evaluate_With_Blocking;

end Aclida.CLI.Validation.Typed_Rules;
