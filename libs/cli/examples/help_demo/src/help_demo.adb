-------------------------------------------------------------------------------
--  Help Demo Example - Help Pipeline Customization API
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Help_Demo (main procedure)
--
--  Purpose:
--    Demonstrates the new help-pipeline public API introduced by
--    HELP-PIPELINE-REDESIGN.  Each scenario is a self-contained block
--    that builds a Root_Command, applies customization, calls Generate_Help,
--    and prints the result.
--
--  Scenarios (implemented in Help_Demo_Scenarios):
--    1. Default rendering -- basic app, Generate_Help (Width => 80)
--    2. Custom section order -- Usage before Description, Examples before Options
--    3. Hide sections -- See_Also and Inherited_Options hidden before rendering
--    4. Custom renderer -- ASCII-box around Section_Description
--    5. Group display priority -- option category ordering
--    6. Width variation -- render at 40 and 120 chars
--    7. String_Type output -- Generate_Help at the resolved terminal width
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-004)
--
--  External Effects: Writes to Ada.Text_IO standard output
--  Thread Safety: Single-threaded (main procedure)
--  SPARK Status: Not Applicable (example application)
--
--  NOTE on Set_Section_Header / Set_Section_Footer:
--    These procedures are NOT part of the approved Phase 3 spec
--    (see docs/tech-specs/help-pipeline-redesign.md section 4.4).  The task
--    description mentioned them but the spec review excluded them.  Scenario 4
--    demonstrates per-section title customization via a custom Renderer_Func
--    pulling the section through the help facade (ADR-0036), which is the
--    supported equivalent.
--
--  Runtime note:
--    This example demonstrates the currently implemented Part 1 help-pipeline
--    customization surface.
--
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Text_IO;
with Help_Demo_Scenarios;

procedure Help_Demo is

   package IO renames Ada.Text_IO;
   package Scen renames Help_Demo_Scenarios;

begin
   IO.Put_Line ("Help Pipeline Customization API -- Demo Application");
   IO.Put_Line ("Part 1 runtime help customization showcase");
   IO.New_Line;

   Scen.Run_All_Scenarios;

   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Success);
end Help_Demo;
