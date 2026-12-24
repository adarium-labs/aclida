-------------------------------------------------------------------------------
--  Aclida.CLI.I18n.Failure_Test_Seam - Failure-Containment State for the Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.I18n.Failure_Test_Seam
--
--  Purpose:
--    Test-only access to the run-scoped translator-failure state
--    (Aclida.CLI.Translator_Failure, a private child of Aclida.CLI that no
--    client can name). The AUnit suite is a client, so it reaches the guard,
--    the policy and the observer through this seam, the same convention as
--    Aclida.CLI.Help.Test_Seam. The seam is compiled by the TEST project only
--    and is not part of the shipped library.
--
--  External Effects: Sets the process-wide failure state (tests only)
--  SPARK Status:     Not applicable (test seam, SPARK_Mode => Off)
--
--  Requirements Coverage:
--    - llr_16_i18n.8: translator failure containment (test access)

with Aclida.UTF_8;
with String_Types; use String_Types;

package Aclida.CLI.I18n.Failure_Test_Seam is

   --  Set the policy a helper applies to a raising translator.
   procedure Set_Policy (Policy : Aclida.CLI.I18n.Failure_Policy);

   --  The policy currently in effect.
   function Policy_In_Effect return Aclida.CLI.I18n.Failure_Policy;

   --  Install (or clear with null) the failure observer.
   procedure Set_Observer (Observer : Aclida.CLI.I18n.Failure_Observer);

   --  True once the translator has raised in the current run.
   function Translator_Disabled return Boolean;

   --  Clear the guard, as the run does when it starts (test-only).
   procedure Clear_Translator_Disabled;

   --  Register Value as a sensitive value of the current run (test access to the
   --  registry the run fills while it binds the arguments); Clear removes them all.
   procedure Add_Sensitive_Value (Value : String_Type);
   procedure Clear_Sensitive_Values;

   --  The bounded text the observer receives for Message (test access to the
   --  framework's bound, which the suite cannot reach through the translator).
   function Bounded_Message (Message : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.I18n.Failure_Test_Seam;
