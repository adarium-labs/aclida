-------------------------------------------------------------------------------
--  Aclida_Reflow_Tests - Test Runner for Aclida Reflow Library
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;

with Aclida_Reflow_Options_Tests;
with Aclida_Reflow_Wrap_Tests;
with Aclida_Reflow_Fill_Tests;
with Aclida_Reflow_Indent_Dedent_Tests;
with Aclida_Reflow_Truncate_Tests;
with Aclida_Reflow_Ansi_Tests;
with Aclida_Reflow_Width_Tests;
with Aclida_Reflow_Tabs_Tests;
with Aclida_Reflow_High_Bounds_Tests;

use type AUnit.Status;

procedure Aclida_Reflow_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Reflow_Options_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Wrap_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Fill_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Indent_Dedent_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Truncate_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Ansi_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Width_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_Tabs_Tests.Suite);
      Result.Add_Test (Aclida_Reflow_High_Bounds_Tests.Suite);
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
end Aclida_Reflow_Tests;
