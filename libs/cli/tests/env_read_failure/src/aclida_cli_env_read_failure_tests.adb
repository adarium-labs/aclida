-------------------------------------------------------------------------------
--  Aclida_Cli_Env_Read_Failure_Tests - Test runner of the environment read failure tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Runs Aclida.CLI.Environment.Read_Failure_Tests against the test build of aclida_cli (O-U3w-12);
--  the exit status is the verdict.

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with Aclida.CLI.Environment.Read_Failure_Tests;

procedure Aclida_Cli_Env_Read_Failure_Tests is

   use type AUnit.Status;

   function Run is new AUnit.Run.Test_Runner_With_Status (Aclida.CLI.Environment.Read_Failure_Tests.Suite);

   Reporter : AUnit.Reporter.Text.Text_Reporter;
begin
   Ada.Command_Line.Set_Exit_Status
     (if Run (Reporter) = AUnit.Success then Ada.Command_Line.Success else Ada.Command_Line.Failure);
end Aclida_Cli_Env_Read_Failure_Tests;
