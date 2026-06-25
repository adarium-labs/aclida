-------------------------------------------------------------------------------
--  Aclida_Terminal_Tests - Test Runner for Aclida.Terminal
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;

with Aclida_Terminal_Buffer_Tests;
with Aclida_Terminal_Render_Tests;
with Aclida_Terminal_Capture_Tests;

procedure Aclida_Terminal_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Terminal_Buffer_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_Render_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_Capture_Tests.Suite);
      return Result;
   end All_Tests;

   procedure Run is new AUnit.Run.Test_Runner (All_Tests);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

begin
   Run (Reporter);
end Aclida_Terminal_Tests;
