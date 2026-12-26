-------------------------------------------------------------------------------
--  Aclida.CLI.Help Pipeline Tests
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Help_Pipeline_Tests
--
--  Purpose:
--    AUnit test suite for the new help pipeline public surface introduced by
--    HELP-PIPELINE-REDESIGN (Phase 3).  Tests cover:
--      Suite A: Help IR construction (Builder)
--      Suite B: Renderer output
--      Suite C: Layout primitives
--      Suite D: Section-level customization API on Root_Command
--      Suite E: End-to-end integration (Generate_Help)
--
--  Design Notes:
--    Covers the implemented Part 1 help pipeline surface, including the
--    runtime options-format configuration behavior and renderer/layout
--    regressions addressed by HELP-PIPELINE-REDESIGN.
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-013)
--    @relation(FUNC-HELP-014)
--    @relation(FUNC-HELP-020)  (Suite I, body-only routines)
--    @relation(FUNC-HELP-021)  (Suite I, body-only routines)
--
--  External Effects: None (test suite definition only)
--  Thread Safety: Not applicable
--  SPARK Status: Not applicable (test code)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Help_Pipeline_Tests is

   --  Common test fixture (stateless — Root_Command created per test).
   type Help_Pipeline_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Suite A: Help IR Construction via Build_Help_Document
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-002)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Returns_Document (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Width_Propagated (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Has_Usage_Section (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Has_Options_Section (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Build_Hidden_Section_Excluded (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Build_Custom_Section_Order (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite B: Renderer Output
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Non_Empty_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Width_Respected (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Render_Custom_Renderer_Invoked (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Hidden_Section_Absent (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite C: Layout Primitives
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Word_Wrap_Wraps_Long_Text (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Word_Wrap_Preserves_Short_Text (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Exact_Width (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Already_Width (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Pad_Right_Counts_Code_Points (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Basic (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Multibyte (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Measure_Definition_Width_Capped (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Render_Definition_List_Aligned (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite D: Section-Level Customization API
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-004)
   procedure Test_Hide_Section_Excludes_From_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Show_Section_Restores_Visibility (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Section_Order_Honored (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Section_Renderer_Invoked (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Clear_Section_Renderer_Restores_Default (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Command_Category_Display_Priority (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Option_Category_Display_Priority (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite F: Pass A — Usage Prefix, Authors Block, and Annotation Regression
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008) @relation(FUNC-SHELL-002-E)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Usage_Line_Starts_With_Program_Name (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Usage_Line_With_Path_Starts_With_Program_Name (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Authors_Single_Line_Two_Authors (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Authors_Empty_No_Authors_Line (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-007)
   procedure Test_Default_Value_Annotation_In_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-006)
   procedure Test_Allowed_Values_Annotation_In_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Annotation_In_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-013)
   procedure Test_Usage_Line_Lists_Positional_Arguments_In_Order (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-014)
   procedure Test_Positional_Arguments_Render_In_Arguments_Section (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Options_Section_Excludes_Positional_Arguments (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-013)
   procedure Test_Required_Variadic_Token_In_Usage_Line (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-013)
   procedure Test_Required_Variadic_Token_Not_Old_Form_In_Usage_Line (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-014)
   procedure Test_Required_Variadic_Token_In_Arguments_Table (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-014)
   procedure Test_Required_Variadic_Token_Not_Old_Form_In_Arguments_Table (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Optional_Variadic_Token_Shape (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-013)
   procedure Test_Non_Variadic_Has_No_Ellipsis_In_Usage_Line (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Variadic_Option_Ellipsis_In_Options_Table (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-013)
   --  @relation(FUNC-HELP-014)
   procedure Test_Variadic_Option_No_Old_Form_In_Options_Table (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Text_Precedes_Description_In_Default_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006) @relation(FUNC-HELP-007)
   --  @relation(FUNC-HELP-008) @relation(FUNC-SHELL-002-E)
   procedure Test_All_Five_Annotations_In_Canonical_Order (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite G: Pass B — Options Format Configuration
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-004)
   procedure Test_Default_Options_Format_Config_Returns_Config (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Get_Options_Format_Config_Roundtrip (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Is_Valid_Options_Format_Config_Valid_Config (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Is_Valid_Options_Format_Config_Duplicate_Field_Invalid (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Field_Description_Placement_New_Line_In_Output (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Annotation_Field_Placement_Left_Is_Invalid (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Set_Options_Format_Config_Invalid_Config_Is_Refused (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite H: Pass A — Group Description Rendering (§4.3.1)
   --  @relation(FUNC-HELP-012)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-012)
   procedure Test_Group_Description_Renders_Between_Title_And_Entries (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-012)
   procedure Test_Group_Description_Blank_Line_Before_Entries (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-012)
   procedure Test_Blank_Line_Between_Groups (T : in out Help_Pipeline_Test);

   --  Suite E: End-to-End Integration via Generate_Help
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-002) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Returns_Non_Empty (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Width_Applied (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Generate_Help_Custom_Order_Reflected (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-004)
   procedure Test_Generate_Help_Hidden_Section_Absent (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Subcommand (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Subcommand_Help_Changes_Text_Length (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-008)
   procedure Test_Deprecated_Positional_Help_Changes_Text_Length (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Suite J: Owning-handle release (W2-RL2 R1)
   --  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Releases_On_Normal_Path (T : in out Help_Pipeline_Test);

   --  @relation(FUNC-HELP-001)
   procedure Test_Generate_Help_Releases_On_Raising_Renderer (T : in out Help_Pipeline_Test);

   ---------------------------------------------------------------------------
   --  Test Suite Registration
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Pipeline_Tests;
