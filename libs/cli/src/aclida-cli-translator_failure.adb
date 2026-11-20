-------------------------------------------------------------------------------
--  Aclida.CLI.Translator_Failure - Run State of a Failing Translator (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-I18N-003)

with Ada.Containers.Vectors;

package body Aclida.CLI.Translator_Failure is

   package Value_Vectors is new Ada.Containers.Vectors (Index_Type => Positive, Element_Type => String_Type);

   Sensitive_Values : Value_Vectors.Vector;

   Disabled_Flag : Boolean := False;

   --  The default policy is Propagate: outside a run, a raising translator
   --  reaches the caller exactly as before (standalone Generate_Help, Q4).
   Policy_Flag : Aclida.CLI.I18n.Failure_Policy := Aclida.CLI.I18n.Propagate;

   Observer_Ref : Aclida.CLI.I18n.Failure_Observer := null;

   function Translator_Disabled return Boolean is
   begin
      return Disabled_Flag;
   end Translator_Disabled;

   procedure Set_Translator_Disabled (Disabled : Boolean) is
   begin
      Disabled_Flag := Disabled;
   end Set_Translator_Disabled;

   function Current_Policy return Aclida.CLI.I18n.Failure_Policy is
   begin
      return Policy_Flag;
   end Current_Policy;

   procedure Set_Policy (Policy : Aclida.CLI.I18n.Failure_Policy) is
   begin
      Policy_Flag := Policy;
   end Set_Policy;

   function Current_Observer return Aclida.CLI.I18n.Failure_Observer is
   begin
      return Observer_Ref;
   end Current_Observer;

   procedure Set_Observer (Observer : Aclida.CLI.I18n.Failure_Observer) is
   begin
      Observer_Ref := Observer;
   end Set_Observer;

   procedure Add_Sensitive_Value (Value : String_Type) is
   begin
      if Length (Value) > 0 then
         Sensitive_Values.Append (Value);
      end if;
   end Add_Sensitive_Value;

   procedure Clear_Sensitive_Values is
   begin
      Sensitive_Values.Clear;
   end Clear_Sensitive_Values;

   procedure Redact (Request : in out Aclida.CLI.I18n.Translation_Request; Redacted : out Boolean) is
      Marker : constant String_Type := To_String_Type (Redaction_Marker);
   begin
      Redacted := False;
      for I in 1 .. Request.Param_Count loop
         if Request.Params (I) = Marker then
            Redacted := True;
         else
            for Value of Sensitive_Values loop
               if Contains (Request.Params (I), Value) then
                  Request.Params (I) := Marker;
                  Redacted := True;
                  exit;
               end if;
            end loop;
         end if;
      end loop;
   end Redact;

   function Bounded_Message (Message : String) return String is
   begin
      if Message'Length <= Max_Failure_Text then
         return Message;
      end if;

      return Message (Message'First .. Message'First + Max_Failure_Text - 1);
   end Bounded_Message;

end Aclida.CLI.Translator_Failure;
