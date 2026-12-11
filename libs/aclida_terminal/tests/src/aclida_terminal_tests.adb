-------------------------------------------------------------------------------
--  Aclida_Terminal_Tests - Test Runner for Aclida.Terminal
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;

with Aclida_Terminal_Buffer_Tests;
with Aclida_Terminal_Render_Tests;
with Aclida_Terminal_Capture_Tests;
with Aclida_Terminal_Sink_Tests;
with Aclida_Terminal_High_Bounds_Tests;
with Aclida_Terminal_Capacity_Tests;

use type AUnit.Status;

procedure Aclida_Terminal_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Terminal_Buffer_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_Render_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_Capture_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_Sink_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_High_Bounds_Tests.Suite);
      Result.Add_Test (Aclida_Terminal_Capacity_Tests.Suite);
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
end Aclida_Terminal_Tests;
