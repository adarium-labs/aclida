-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Failure_Test_Seam - Failure-Containment State for the Tests (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Translator_Failure;

package body Aclida.CLI.I18n.Failure_Test_Seam is

   procedure Set_Policy (Policy : Aclida.CLI.I18n.Failure_Policy) is
   begin
      Aclida.CLI.Translator_Failure.Set_Policy (Policy);
   end Set_Policy;

   function Policy_In_Effect return Aclida.CLI.I18n.Failure_Policy is
   begin
      return Aclida.CLI.Translator_Failure.Current_Policy;
   end Policy_In_Effect;

   procedure Set_Observer (Observer : Aclida.CLI.I18n.Failure_Observer) is
   begin
      Aclida.CLI.Translator_Failure.Set_Observer (Observer);
   end Set_Observer;

   function Translator_Disabled return Boolean is
   begin
      return Aclida.CLI.Translator_Failure.Translator_Disabled;
   end Translator_Disabled;

   procedure Clear_Translator_Disabled is
   begin
      Aclida.CLI.Translator_Failure.Set_Translator_Disabled (False);
   end Clear_Translator_Disabled;

   procedure Add_Sensitive_Value (Value : Aclida.UTF_8.UTF_8_String) is
   begin
      Aclida.CLI.Translator_Failure.Add_Sensitive_Value (Value);
   end Add_Sensitive_Value;

   procedure Clear_Sensitive_Values is
   begin
      Aclida.CLI.Translator_Failure.Clear_Sensitive_Values;
   end Clear_Sensitive_Values;

   function Bounded_Message (Message : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String is
   begin
      return Aclida.CLI.Translator_Failure.Bounded_Message (Message);
   end Bounded_Message;

end Aclida.CLI.I18n.Failure_Test_Seam;
