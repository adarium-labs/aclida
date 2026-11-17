-------------------------------------------------------------------------------
--  Aclida.CLI.Translator_Failure - Run State of a Failing Translator (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-I18N-003)

package body Aclida.CLI.Translator_Failure is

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

   function Bounded_Message (Message : String) return String is
   begin
      if Message'Length <= Max_Failure_Text then
         return Message;
      end if;

      return Message (Message'First .. Message'First + Max_Failure_Text - 1);
   end Bounded_Message;

end Aclida.CLI.Translator_Failure;
