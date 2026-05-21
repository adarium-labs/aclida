--------------------------------------------------------------------------------
--  Aclida_Defaults_Help_Tests - Unit Tests for Help Layout Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-010) Layout dimension constants
--    @relation(FUNC-CONF-011) Section title and tag string constants
--    @relation(FUNC-CONF-012) Annotation format template constants
--    @relation(FUNC-CONF-060) Help IR capacity constants
--    @relation(FUNC-CONF-003) Runtime override record

--  @summary
--  Test suite for Aclida.Defaults.Help constants and records.

--  @description
--  Verifies that every help-layout default, section title, usage-line tag,
--  annotation template, and IR capacity bound declared in Defaults.Help
--  equals the requirement-specified value, and that the Help_Defaults record
--  can be constructed and matches Default_Help_Config.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Defaults_Help_Tests is

   --  Test fixture for help defaults tests
   type Help_Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Layout Dimension Constants  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   --  Default_Terminal_Width equals 80
   procedure Test_Default_Terminal_Width (T : in out Help_Defaults_Test);

   --  Default_Indent equals 2
   procedure Test_Default_Indent (T : in out Help_Defaults_Test);

   --  Default_Option_Width equals 24
   procedure Test_Default_Option_Width (T : in out Help_Defaults_Test);

   --  Default_Definition_List_Gap equals 2
   procedure Test_Default_Definition_List_Gap (T : in out Help_Defaults_Test);

   --  Default_Width_Cap_Percent equals 40
   procedure Test_Default_Width_Cap_Percent (T : in out Help_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Section Title String Constants  @relation(FUNC-CONF-011)
   ---------------------------------------------------------------------------

   --  Title_Options returns "Options:"
   procedure Test_Title_Options (T : in out Help_Defaults_Test);

   --  Title_Arguments returns "Arguments:"
   procedure Test_Title_Arguments (T : in out Help_Defaults_Test);

   --  Title_Commands returns "Commands:"
   procedure Test_Title_Commands (T : in out Help_Defaults_Test);

   --  Title_Environment returns "Environment variables:"
   procedure Test_Title_Environment (T : in out Help_Defaults_Test);

   --  Title_Examples returns "Examples:"
   procedure Test_Title_Examples (T : in out Help_Defaults_Test);

   --  Title_See_Also returns "See Also:"
   procedure Test_Title_See_Also (T : in out Help_Defaults_Test);

   --  Title_Inherited_Options returns "Inherited Options:"
   procedure Test_Title_Inherited_Options (T : in out Help_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Usage-Line Tag String Constants  @relation(FUNC-CONF-011)
   ---------------------------------------------------------------------------

   --  Tag_Options returns "[OPTIONS]"
   procedure Test_Tag_Options (T : in out Help_Defaults_Test);

   --  Tag_Command returns "[COMMAND]"
   procedure Test_Tag_Command (T : in out Help_Defaults_Test);

   --  Prefix_Usage returns "Usage: "
   procedure Test_Prefix_Usage (T : in out Help_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Annotation Format Templates  @relation(FUNC-CONF-012)
   ---------------------------------------------------------------------------

   --  Annotation_Default_Prefix returns "[default: "
   procedure Test_Annotation_Default_Prefix (T : in out Help_Defaults_Test);

   --  Annotation_Default_Suffix returns "]"
   procedure Test_Annotation_Default_Suffix (T : in out Help_Defaults_Test);

   --  Annotation_Allowed_Prefix returns "Allowed: "
   procedure Test_Annotation_Allowed_Prefix (T : in out Help_Defaults_Test);

   --  Annotation_Env_Prefix returns "[env: "
   procedure Test_Annotation_Env_Prefix (T : in out Help_Defaults_Test);

   --  Annotation_Env_Suffix returns "]"
   procedure Test_Annotation_Env_Suffix (T : in out Help_Defaults_Test);

   --  Annotation_Env_Sensitive returns ", sensitive"
   procedure Test_Annotation_Env_Sensitive (T : in out Help_Defaults_Test);

   --  Annotation_Env_Allow_Empty returns ", empty value accepted"
   procedure Test_Annotation_Env_Allow_Empty (T : in out Help_Defaults_Test);

   --  Annotation_Deprecated_Prefix returns "(DEPRECATED: "
   procedure Test_Annotation_Deprecated_Prefix (T : in out Help_Defaults_Test);

   --  Annotation_Deprecated_Suffix returns ")"
   procedure Test_Annotation_Deprecated_Suffix (T : in out Help_Defaults_Test);

   --  Annotation_Deprecated_Bare returns "(DEPRECATED)"
   procedure Test_Annotation_Deprecated_Bare (T : in out Help_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Help IR Capacity Constants  @relation(FUNC-CONF-060)
   ---------------------------------------------------------------------------

   --  Default_Max_Sections equals 16
   procedure Test_Default_Max_Sections (T : in out Help_Defaults_Test);

   --  Default_Max_Annotations_Per_Entry equals 8
   procedure Test_Default_Max_Annotations_Per_Entry (T : in out Help_Defaults_Test);

   --  Default_Max_Entries_Per_Section equals 32
   procedure Test_Default_Max_Entries_Per_Section (T : in out Help_Defaults_Test);

   --  Default_Max_Groups_Per_Section equals 8
   procedure Test_Default_Max_Groups_Per_Section (T : in out Help_Defaults_Test);

   --  Default_Max_Examples equals 16
   procedure Test_Default_Max_Examples (T : in out Help_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Help_Defaults record can be constructed with custom values
   procedure Test_Help_Defaults_Record_Construction (T : in out Help_Defaults_Test);

   --  Default_Help_Config fields match the package-level constants
   procedure Test_Default_Help_Config_Matches_Constants (T : in out Help_Defaults_Test);

   --  Help_Defaults record with custom values produces expected values
   procedure Test_Help_Defaults_Custom_Values (T : in out Help_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for help defaults tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Defaults_Help_Tests;
