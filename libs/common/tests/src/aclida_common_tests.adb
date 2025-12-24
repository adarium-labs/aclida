-------------------------------------------------------------------------------
--  Aclida_Common_Tests - Test Runner for Aclida Common Library
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Run;
with AUnit.Reporter.Text;
with Aclida_Strings_Tests;

procedure Aclida_Common_Tests is
   procedure Run is new AUnit.Run.Test_Runner (Aclida_Strings_Tests.Suite);
   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   Run (Reporter);
end Aclida_Common_Tests;
