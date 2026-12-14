-------------------------------------------------------------------------------
--  Aclida_Common_Tests - Test Runner for Aclida Common Library
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;
with Aclida_Results_Tests;
with Aclida_Containers_Tests;
with Aclida_Conversion_Tests;
with Aclida_UTF_8_Tests;
with Aclida.UTF_8_Storage_Tests;
with Aclida_UTF_8_Substitution_Tests;
with Aclida_UTF_8_Validation_Tests;
with Aclida_UTF_8_Case_Mapping_Tests;
with Aclida.UTF_8.SPARKlib_Bridge_Tests;
with Aclida.OS_Ingress_Tests;
with Aclida.OS_Ingress_Env_Tests;
with Aclida.UTF_8.WTF_8_Tests;
with Aclida.UTF_8_WTF8_Steps_Tests;
with Aclida.OS_Ingress_Splitting_Tests;

use type AUnit.Status;

procedure Aclida_Common_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Results_Tests.Suite);
      Result.Add_Test (Aclida_Containers_Tests.Suite);
      Result.Add_Test (Aclida_Conversion_Tests.Suite);
      Result.Add_Test (Aclida_UTF_8_Tests.Suite);
      Result.Add_Test (Aclida.UTF_8_Storage_Tests.Suite);
      Result.Add_Test (Aclida_UTF_8_Substitution_Tests.Suite);
      Result.Add_Test (Aclida_UTF_8_Validation_Tests.Suite);
      Result.Add_Test (Aclida_UTF_8_Case_Mapping_Tests.Suite);
      Result.Add_Test (Aclida.UTF_8.SPARKlib_Bridge_Tests.Suite);
      Result.Add_Test (Aclida.OS_Ingress_Tests.Suite);
      Result.Add_Test (Aclida.OS_Ingress_Env_Tests.Suite);
      Result.Add_Test (Aclida.UTF_8.WTF_8_Tests.Suite);
      Result.Add_Test (Aclida.UTF_8_WTF8_Steps_Tests.Suite);
      Result.Add_Test (Aclida.OS_Ingress_Splitting_Tests.Suite);
      return Result;
   end All_Tests;

   --  Report the AUnit status so a failed assertion or an unexpected error
   --  (a test raising Storage_Error, say) reaches the process exit code:
   --  AUnit.Run.Test_Runner discards it and the binary always exits 0, which
   --  let a red suite pass `gmake test` and CI.
   function Run is new AUnit.Run.Test_Runner_With_Status (All_Tests);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

begin
   Ada.Command_Line.Set_Exit_Status
     (if Run (Reporter) = AUnit.Success then Ada.Command_Line.Success else Ada.Command_Line.Failure);
end Aclida_Common_Tests;
