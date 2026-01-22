-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Typed_Rules - Typed Constraint Rules
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Aclida.Standard_String_Operations;
with Aclida.CLI.Validation.Concrete_Conditions;

package body Aclida.CLI.Validation.Typed_Rules is

   package Ops renames Aclida.Standard_String_Operations;

   ---------------------------------------------------------------------------
   --  Helper: Generate Automatic Error Message
   ---------------------------------------------------------------------------

   function Generate_Auto_Message
      (Cond : Condition_Interface_Ref;
       Eff  : Effect_Interface_Ref) return String
   is
      use type Condition_Interface_Ref;
      use type Effect_Interface_Ref;
      Cond_Desc : constant String :=
        (if Cond /= null then Ops.To_String (Cond.To_String) else "always");
      Eff_Desc : constant String :=
        (if Eff /= null then Ops.To_String (Eff.To_String) else "no effect");
   begin
      --  Generate a message based on the condition and effect
      --  Format: "Effect_Description when Condition_Description"
      
      --  Special case: if condition is Always, just use effect description
      if Cond = null then
         return Eff_Desc;
      end if;

      --  Special case: if effect is Fail, describe the invalid condition
      if Eff_Desc = "unconditional failure" then
         return "Constraint violated: " & Cond_Desc;
      end if;

      --  General case: describe what's required and when
      return Eff_Desc & " when " & Cond_Desc;
   end Generate_Auto_Message;

   ---------------------------------------------------------------------------
   --  Primitive Equality
   ---------------------------------------------------------------------------

   function "=" (Left, Right : Typed_Rule) return Boolean is
      use type Condition_Interface_Ref;
      use type Effect_Interface_Ref;
   begin
      --  Compare all components
      --  Note: Access type comparisons check pointer equality
      return Aclida.String_Types."=" (Left.Id, Right.Id)
        and then Left.Condition = Right.Condition
        and then Left.Effect = Right.Effect
        and then Aclida.String_Types."=" (Left.Message, Right.Message)
        and then Left.Severity = Right.Severity;
   end "=";

   ---------------------------------------------------------------------------
   --  Rule Constructors
   ---------------------------------------------------------------------------

   function Rule
     (Cond    : Condition_Interface_Ref;
      Eff     : Effect_Interface_Ref;
      Message : String := "") return Typed_Rule
   is
   begin
      return Typed_Rule'
        (Id        => Empty_String,
         Condition => Cond,
         Effect    => Eff,
         Message   => (if Message'Length > 0
                       then Ops.To_Unbounded_String (Message)
                       else Empty_String),
         Severity  => Error);
   end Rule;

   function Rule
     (Eff     : Effect_Interface_Ref;
      Message : String := "") return Typed_Rule
   is
   begin
      --  Always condition
      return Rule
        (Cond    => Aclida.CLI.Validation.Concrete_Conditions.Always,
         Eff     => Eff,
         Message => Message);
   end Rule;

   ---------------------------------------------------------------------------
   --  Rule Customization
   ---------------------------------------------------------------------------

   function With_Id (R : Typed_Rule; Id : String) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Id := Ops.To_Unbounded_String (Id);
      return Result;
   end With_Id;

   function With_Message (R : Typed_Rule; Msg : String) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Message := Ops.To_Unbounded_String (Msg);
      return Result;
   end With_Message;

   function As_Warning (R : Typed_Rule) return Typed_Rule is
      Result : Typed_Rule := R;
   begin
      Result.Severity := Warning;
      return Result;
   end As_Warning;

   ---------------------------------------------------------------------------
   --  Rule Evaluation
   ---------------------------------------------------------------------------

   function Evaluate
      (R          : Typed_Rule;
       Is_Present : not null Aclida.CLI.Validation.Condition_Interface.Argument_Present_Function;
       Get_Value  : Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function := null)
       return Aclida.CLI.Validation.Validation_Result
   is
      use Aclida.CLI.Validation;
      use type Condition_Interface_Ref;
      use type Effect_Interface_Ref;
   begin
      --  First, evaluate the condition
      if R.Condition = null or else
         not R.Condition.Evaluate (Is_Present, Get_Value)
      then
         --  Condition is false, rule doesn't apply
         return Validation_Success;
      end if;

      --  Condition is true, check the effect
      if R.Effect = null then
         --  No effect means success
         return Validation_Success;
      end if;

      --  Evaluate the effect
      --  Note: Effect.Evaluate takes Effect_Interface.Argument_Value_Function
      --  but we have Condition_Interface.Argument_Value_Function.
      --  Since both types are identical (access to function returning String),
      --  we can safely convert through null check.
      declare
         use type Aclida.CLI.Validation.Condition_Interface.Argument_Value_Function;
         Effect_Get_Value : constant Aclida.CLI.Validation.Effect_Interface.Argument_Value_Function :=
           (if Get_Value /= null then
              Aclida.CLI.Validation.Effect_Interface.Argument_Value_Function (Get_Value)
            else null);
         Effect_Result : constant Validation_Result :=
           R.Effect.Evaluate (Is_Present, Effect_Get_Value);
      begin
         if Single_Results.Is_Success (Effect_Result) then
            return Validation_Success;
         end if;

         --  Effect failed - generate appropriate error message
         if Ops.Length (R.Message) > 0 then
            --  Use custom message if provided
            return Validation_Failure (Ops.To_String (R.Message));
         else
            --  Use effect's own error message, or generate one
            declare
               use Single_Results;
               Effect_Error : constant String :=
                 (if Is_Failure (Effect_Result)
                  then Ops.To_String (Get_Error (Effect_Result).Message)
                  else "");
            begin
               if Effect_Error'Length > 0 then
                  --  Effect generated its own message - use it
                  --  But enhance it with condition context if useful
                  return Validation_Failure
                    (Effect_Error & " [when " &
                     Ops.To_String (R.Condition.To_String) & "]");
               else
                  --  Generate message from condition and effect
                  return Validation_Failure
                    (Generate_Auto_Message (R.Condition, R.Effect));
               end if;
            end;
         end if;
      end;
   end Evaluate;

end Aclida.CLI.Validation.Typed_Rules;
