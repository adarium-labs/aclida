-------------------------------------------------------------------------------
--  Aclida_Cli_Validation_Truncation_Tests - Test runner of the Validate_All truncation tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Runs Aclida_Validation_Truncation_Tests against the test build of aclida_cli whose Max_Collected_Errors is 1
--  (A-U5b-53-15); the exit status is the verdict.

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with Aclida_Validation_Truncation_Tests;

procedure Aclida_Cli_Validation_Truncation_Tests is

   use type AUnit.Status;

   function Run is new AUnit.Run.Test_Runner_With_Status (Aclida_Validation_Truncation_Tests.Suite);

   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   Ada.Command_Line.Set_Exit_Status
     (if Run (Reporter) = AUnit.Success then Ada.Command_Line.Success else Ada.Command_Line.Failure);
end Aclida_Cli_Validation_Truncation_Tests;
