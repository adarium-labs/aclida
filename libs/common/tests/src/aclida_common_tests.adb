-------------------------------------------------------------------------------
--  Aclida_Common_Tests - Test Runner for Aclida Common Library
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;
with Aclida_Strings_Tests;
with Aclida_Results_Tests;
with Aclida_Containers_Tests;
with Aclida_Conversion_Tests;

procedure Aclida_Common_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Strings_Tests.Suite);
      Result.Add_Test (Aclida_Results_Tests.Suite);
      Result.Add_Test (Aclida_Containers_Tests.Suite);
      Result.Add_Test (Aclida_Conversion_Tests.Suite);
      return Result;
   end All_Tests;

   procedure Run is new AUnit.Run.Test_Runner (All_Tests);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

begin
   Run (Reporter);
end Aclida_Common_Tests;
