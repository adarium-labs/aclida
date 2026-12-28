-------------------------------------------------------------------------------
--  Aclida.CLI.Rule_Witnesses - Typed rule evaluation with witnesses (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-014)
--    @relation(FUNC-VAL-015)
--    @relation(FUNC-DIAG-007)

with Aclida.CLI.I18n.Call_Sites;
with Aclida.Errors;
with Aclida.UTF_8;

package body Aclida.CLI.Rule_Witnesses is

   use Aclida.CLI.Validation;

   package I18n_Calls renames Aclida.CLI.I18n.Call_Sites;
   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;
   package Rules renames Aclida.CLI.Validation.Typed_Rules;

   subtype Condition_Interface_Ref is Rules.Condition_Interface_Ref;
   subtype Effect_Interface_Ref is Rules.Effect_Interface_Ref;

   ---------------------------------------------------------------------------
   --  Helper: Generate Automatic Error Message (moved from Typed_Rules)
   ---------------------------------------------------------------------------

   --  Invariant (Evaluate_With_Witnesses returns before this call): Cond and
   --  Eff are both non-null, so the condition and the effect are described
   --  directly, with no null fallback.
   function Generate_Auto_Message
     (Cond : Condition_Interface_Ref; Eff : Effect_Interface_Ref) return Aclida.UTF_8.UTF_8_String
   is
      Cond_Desc : constant Aclida.UTF_8.UTF_8_String := Cond.To_String;
      Eff_Desc  : constant Aclida.UTF_8.UTF_8_String := Eff.To_String;
   begin
      --  Generate a message based on the condition and effect.
      --  Format: "Effect_Description when Condition_Description"

      --  Special case: if effect is Fail, describe the invalid condition.
      --  EXCLUSION (I18N-LOCALIZATION): "unconditional failure" is an
      --  INTERNAL sentinel compared here by exact bytes — it is compared,
      --  never rendered, and must NOT be translated (otherwise this
      --  sentinel match silently breaks).
      if Eff_Desc = "unconditional failure" then
         --  I18N-LOCALIZATION (§4.6.Q, ctxt "error", D4 identity).
         return
           I18n_Calls.Tr_Template
             (Msgid   => "this combination is not allowed: {0}",
              Ctxt    => "error",
              Params  => [1 => I18n_Calls.To_Param (Cond_Desc)],
              Default => "this combination is not allowed: " & Cond_Desc);
      end if;

      --  General case: describe what's required and when.
      --  I18N-LOCALIZATION (§4.6.Q, D4): the "when" join is routed as one
      --  template carrying the two already-translated descriptions.
      return
        I18n_Calls.Tr_Template
          (Msgid   => "{0} when {1}",
           Ctxt    => "error",
           Params  => [I18n_Calls.To_Param (Eff_Desc), I18n_Calls.To_Param (Cond_Desc)],
           Default => Eff_Desc & " when " & Cond_Desc);
   end Generate_Auto_Message;

   ---------------------------------------------------------------------------
   --  Rule Evaluation with Witnesses
   ---------------------------------------------------------------------------

   function Evaluate_With_Witnesses
     (R                 : Rules.Typed_Rule;
      Is_Present        : not null Cond_If.Argument_Present_Function;
      Blocking          : out Boolean;
      Get_Value         : Cond_If.Argument_Value_Function := null;
      Conversion_Failed : Cond_If.Argument_Conversion_Failed_Function := null;
      Witnesses         : in out Cond_If.Involvement_List) return Validation_Result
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

      --  The condition is explained once: its outcome and the witnesses of
      --  that outcome (D-i).
      Cond_Outcome := R.Condition.Explain (Is_Present, Get_Value, Conversion_Failed, Witnesses);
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
         if Aclida.CLI.Validation.Typed_Rules.Message_Of (R)'Length > 0 then
            --  Use custom message if provided
            return Validation_Failure (Aclida.CLI.Validation.Typed_Rules.Message_Of (R));
         else
            --  Use effect's own error message, or generate one
            --  Effect_Result is a failure here: the success path returned above,
            --  and Single_Results has exactly two states (Is_Failure is
            --  not Is_Success), so Get_Error is always defined.
            declare
               use Single_Results;
               Effect_Error : constant Aclida.UTF_8.UTF_8_String :=
                 Aclida.Errors.Get_Message (Get_Error (Effect_Result));
            begin
               if Effect_Error'Length > 0 then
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
                          Params  =>
                            [I18n_Calls.To_Param (Aclida.CLI.I18n.Call_Sites.Opaque (Effect_Error)),
                             I18n_Calls.To_Param (R.Condition.To_String)],
                          Default => Effect_Error & " when " & R.Condition.To_String));
               else
                  --  Generate message from condition and effect
                  return Validation_Failure (Generate_Auto_Message (R.Condition, R.Effect));
               end if;
            end;
         end if;
      end;
   end Evaluate_With_Witnesses;

end Aclida.CLI.Rule_Witnesses;
