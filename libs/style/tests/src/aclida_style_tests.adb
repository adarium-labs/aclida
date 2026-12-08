-------------------------------------------------------------------------------
--  Aclida_Style_Tests - Test Runner for Aclida Style Library
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;

with Aclida_Style_Color_Tests;
with Aclida_Style_Builder_Tests;
with Aclida_Style_Render_Tests;
with Aclida_Style_Hyperlink_Tests;
with Aclida_Style_Ansi_Tests;
with Aclida_Style_Width_Tests;
with Aclida_Style_Environment_Key_Tests;
with Aclida_Style_High_Bounds_Tests;
with Aclida_Style_Color_Profile_Tests;
with Aclida_Style_Adaptive_Color_Tests;
with Aclida_Style_Background_Mode_Tests;
with Aclida_Style_V2_Render_Tests;

use type AUnit.Status;

procedure Aclida_Style_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Style_Color_Tests.Suite);
      Result.Add_Test (Aclida_Style_Builder_Tests.Suite);
      Result.Add_Test (Aclida_Style_Render_Tests.Suite);
      Result.Add_Test (Aclida_Style_Hyperlink_Tests.Suite);
      Result.Add_Test (Aclida_Style_Ansi_Tests.Suite);
      Result.Add_Test (Aclida_Style_Width_Tests.Suite);
      Result.Add_Test (Aclida_Style_Environment_Key_Tests.Suite);
      Result.Add_Test (Aclida_Style_High_Bounds_Tests.Suite);
      Result.Add_Test (Aclida_Style_Color_Profile_Tests.Suite);
      Result.Add_Test (Aclida_Style_Adaptive_Color_Tests.Suite);
      Result.Add_Test (Aclida_Style_Background_Mode_Tests.Suite);
      Result.Add_Test (Aclida_Style_V2_Render_Tests.Suite);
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
end Aclida_Style_Tests;
