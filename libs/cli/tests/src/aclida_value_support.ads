-------------------------------------------------------------------------------
--  Aclida_Value_Support - Test helper that feeds accepted values to arguments
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.UTF_8;
with Aclida.CLI.Arguments;

--  Test support for ADR-0041. Add_Value_From_String reports a rejected value
--  as a failure outcome, not as an exception. Tests that feed a value which
--  must convert call Add_Accepted: it calls the primitive and asserts that
--  the outcome is Ok, so a conversion that unexpectedly fails is reported as
--  a test failure with the translated diagnostic. Tests that expect a
--  rejection call Aclida.CLI.Arguments.Add_Value_From_String and inspect the
--  outcome.

package Aclida_Value_Support is

   procedure Add_Accepted
     (Argument_Instance : in out Aclida.CLI.Arguments.Abstract_Argument'Class; Value : Aclida.UTF_8.UTF_8_String);

   --  Feeds Value through the primitive and returns the translated diagnostic
   --  of the rejection, or the empty string when the conversion was accepted.
   function Rejection_Message
     (Argument_Instance : access Aclida.CLI.Arguments.Abstract_Argument'Class; Value : Aclida.UTF_8.UTF_8_String)
      return String;

end Aclida_Value_Support;
