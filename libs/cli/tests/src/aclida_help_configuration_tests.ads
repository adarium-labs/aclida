-------------------------------------------------------------------------------
--  Aclida_Help_Configuration_Tests - Per-root help layout and palette (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Help_Configuration_Tests
--
--  Purpose:
--    Verify the per-root help configuration after config-v2: Help_Layout and
--    Help_Styles snapshotted into the help document, the fixed help msgids
--    and the built-in long names read from the parser's flag objects.
--
--  Responsibilities:
--    * Verify every Help_Layout field reaches the rendered help
--      (llr_19_config.3, llr_12_help.15)
--    * Verify the layout snapshot (llr_19_config.3)
--    * Verify Layout_Of / Styles_Of and the section-renderer view
--      (llr_12_help.22)
--    * Verify every Help_Styles role reaches the rendered help
--      (llr_19_config.13)
--    * Verify the fixed help msgids (llr_19_config.5) and annotation
--      templates (llr_19_config.6)
--    * Verify the built-in long names match the parser (llr_19_config.11)

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Help_Configuration_Tests is

   --  Test fixture.
   type Help_Configuration_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   procedure Test_Help_Layout_Indent_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Layout_Gap_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Layout_Cap_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Layout_Snapshot (T : in out Help_Configuration_Test);
   procedure Test_Help_Layout_Extremes_Render (T : in out Help_Configuration_Test);
   procedure Test_Help_Layout_Roots_Isolated (T : in out Help_Configuration_Test);
   procedure Test_Layout_Of_Returns_Snapshot (T : in out Help_Configuration_Test);
   procedure Test_Section_Renderer_Sees_Layout (T : in out Help_Configuration_Test);

   procedure Test_Default_Help_Styles_Values (T : in out Help_Configuration_Test);
   procedure Test_New_Root_Has_Default_Help_Styles (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Section_Header_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Usage_Prefix_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Literal_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Placeholder_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Command_Name_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Required_Marker_Reaches_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Annotations_Reach_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Value_Styles_Reach_Help (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Snapshot (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Plain_Palette (T : in out Help_Configuration_Test);
   procedure Test_Help_Styles_Roots_Isolated (T : in out Help_Configuration_Test);
   procedure Test_Styles_Of_Returns_Snapshot (T : in out Help_Configuration_Test);
   procedure Test_Section_Renderer_Sees_Styles (T : in out Help_Configuration_Test);
   procedure Test_Arity_Description_Required_Marker_Parameter (T : in out Help_Configuration_Test);

   procedure Test_Fixed_Help_Msgids_Without_Translator (T : in out Help_Configuration_Test);
   procedure Test_Annotation_Templates_Are_Fixed_Msgids (T : in out Help_Configuration_Test);
   procedure Test_Override_Callback_Renames_Help_Texts (T : in out Help_Configuration_Test);

   procedure Test_Builtin_Long_Names_Match_Parser (T : in out Help_Configuration_Test);
   procedure Test_Builtin_Long_Names_Before_Run (T : in out Help_Configuration_Test);

   --  Returns the suite.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Configuration_Tests;
