--------------------------------------------------------------------------------
--  Aclida_Defaults_Help_Tests - Unit Tests for Help Layout Defaults (Body)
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

with AUnit.Assertions;
with AUnit.Test_Caller;

with Aclida.Defaults.Help;
with String_Types; use String_Types;

package body Aclida_Defaults_Help_Tests is

   use AUnit.Assertions;
   package DH renames Aclida.Defaults.Help;

   ---------------------------------------------------------------------------
   --  Test Cases - Layout Dimension Constants  @relation(FUNC-CONF-010)
   ---------------------------------------------------------------------------

   procedure Test_Default_Terminal_Width (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Terminal_Width = 80, "Default_Terminal_Width should be 80");
   end Test_Default_Terminal_Width;

   procedure Test_Default_Indent (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Indent = 2, "Default_Indent should be 2");
   end Test_Default_Indent;

   procedure Test_Default_Option_Width (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Option_Width = 24, "Default_Option_Width should be 24");
   end Test_Default_Option_Width;

   procedure Test_Default_Definition_List_Gap (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Definition_List_Gap = 2, "Default_Definition_List_Gap should be 2");
   end Test_Default_Definition_List_Gap;

   procedure Test_Default_Width_Cap_Percent (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Width_Cap_Percent = 40, "Default_Width_Cap_Percent should be 40");
   end Test_Default_Width_Cap_Percent;

   ---------------------------------------------------------------------------
   --  Test Cases - Section Title String Constants  @relation(FUNC-CONF-011)
   ---------------------------------------------------------------------------

   procedure Test_Title_Options (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Title_Options) = "Options:", "Title_Options should be 'Options:'");
   end Test_Title_Options;

   procedure Test_Title_Arguments (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Title_Arguments) = "Arguments:", "Title_Arguments should be 'Arguments:'");
   end Test_Title_Arguments;

   procedure Test_Title_Commands (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Title_Commands) = "Commands:", "Title_Commands should be 'Commands:'");
   end Test_Title_Commands;

   procedure Test_Title_Environment (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Title_Environment) = "Environment variables:",
         "Title_Environment should be 'Environment variables:'");
   end Test_Title_Environment;

   procedure Test_Title_Examples (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Title_Examples) = "Examples:", "Title_Examples should be 'Examples:'");
   end Test_Title_Examples;

   procedure Test_Title_See_Also (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Title_See_Also) = "See Also:", "Title_See_Also should be 'See Also:'");
   end Test_Title_See_Also;

   procedure Test_Title_Inherited_Options (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Title_Inherited_Options) = "Inherited Options:",
         "Title_Inherited_Options should be 'Inherited Options:'");
   end Test_Title_Inherited_Options;

   ---------------------------------------------------------------------------
   --  Test Cases - Usage-Line Tag String Constants  @relation(FUNC-CONF-011)
   ---------------------------------------------------------------------------

   procedure Test_Tag_Options (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Tag_Options) = "[OPTIONS]", "Tag_Options should be '[OPTIONS]'");
   end Test_Tag_Options;

   procedure Test_Tag_Command (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Tag_Command) = "[COMMAND]", "Tag_Command should be '[COMMAND]'");
   end Test_Tag_Command;

   procedure Test_Prefix_Usage (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Prefix_Usage) = "Usage: ", "Prefix_Usage should be 'Usage: '");
   end Test_Prefix_Usage;

   ---------------------------------------------------------------------------
   --  Test Cases - Annotation Format Templates  @relation(FUNC-CONF-012)
   ---------------------------------------------------------------------------

   procedure Test_Annotation_Default_Prefix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Annotation_Default_Prefix) = "[default: ", "Annotation_Default_Prefix should be '[default: '");
   end Test_Annotation_Default_Prefix;

   procedure Test_Annotation_Default_Suffix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Annotation_Default_Suffix) = "]", "Annotation_Default_Suffix should be ']'");
   end Test_Annotation_Default_Suffix;

   procedure Test_Annotation_Allowed_Prefix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Annotation_Allowed_Prefix) = "Allowed: ", "Annotation_Allowed_Prefix should be 'Allowed: '");
   end Test_Annotation_Allowed_Prefix;

   procedure Test_Annotation_Env_Prefix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Annotation_Env_Prefix) = "[env: ", "Annotation_Env_Prefix should be '[env: '");
   end Test_Annotation_Env_Prefix;

   procedure Test_Annotation_Env_Suffix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Annotation_Env_Suffix) = "]", "Annotation_Env_Suffix should be ']'");
   end Test_Annotation_Env_Suffix;

   procedure Test_Annotation_Env_Sensitive (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Annotation_Env_Sensitive) = ", sensitive", "Annotation_Env_Sensitive should be ', sensitive'");
   end Test_Annotation_Env_Sensitive;

   procedure Test_Annotation_Env_Allow_Empty (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Annotation_Env_Allow_Empty) = ", empty value accepted",
         "Annotation_Env_Allow_Empty should be ', empty value accepted'");
   end Test_Annotation_Env_Allow_Empty;

   procedure Test_Annotation_Deprecated_Prefix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Annotation_Deprecated_Prefix) = "(DEPRECATED: ",
         "Annotation_Deprecated_Prefix should be '(DEPRECATED: '");
   end Test_Annotation_Deprecated_Prefix;

   procedure Test_Annotation_Deprecated_Suffix (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (To_Latin_1 (DH.Annotation_Deprecated_Suffix) = ")", "Annotation_Deprecated_Suffix should be ')'");
   end Test_Annotation_Deprecated_Suffix;

   procedure Test_Annotation_Deprecated_Bare (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert
        (To_Latin_1 (DH.Annotation_Deprecated_Bare) = "(DEPRECATED)",
         "Annotation_Deprecated_Bare should be '(DEPRECATED)'");
   end Test_Annotation_Deprecated_Bare;

   ---------------------------------------------------------------------------
   --  Test Cases - Help IR Capacity Constants  @relation(FUNC-CONF-060)
   ---------------------------------------------------------------------------

   procedure Test_Default_Max_Sections (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Max_Sections = 16, "Default_Max_Sections should be 16");
   end Test_Default_Max_Sections;

   procedure Test_Default_Max_Annotations_Per_Entry (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Max_Annotations_Per_Entry = 8, "Default_Max_Annotations_Per_Entry should be 8");
   end Test_Default_Max_Annotations_Per_Entry;

   procedure Test_Default_Max_Entries_Per_Section (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Max_Entries_Per_Section = 32, "Default_Max_Entries_Per_Section should be 32");
   end Test_Default_Max_Entries_Per_Section;

   procedure Test_Default_Max_Groups_Per_Section (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Max_Groups_Per_Section = 8, "Default_Max_Groups_Per_Section should be 8");
   end Test_Default_Max_Groups_Per_Section;

   procedure Test_Default_Max_Examples (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      Assert (DH.Default_Max_Examples = 16, "Default_Max_Examples should be 16");
   end Test_Default_Max_Examples;

   ---------------------------------------------------------------------------
   --  Test Cases - Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   procedure Test_Help_Defaults_Record_Construction (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
      --  Construct a custom record with overridden values
      Custom : constant DH.Help_Defaults :=
        (Terminal_Width => 120, Indent => 4, Option_Width => 30, Definition_List_Gap => 3, Width_Cap_Percent => 50);
   begin
      Assert (Custom.Terminal_Width = 120, "Custom Terminal_Width should be 120");
      Assert (Custom.Indent = 4, "Custom Indent should be 4");
      Assert (Custom.Option_Width = 30, "Custom Option_Width should be 30");
      Assert (Custom.Definition_List_Gap = 3, "Custom Definition_List_Gap should be 3");
      Assert (Custom.Width_Cap_Percent = 50, "Custom Width_Cap_Percent should be 50");
   end Test_Help_Defaults_Record_Construction;

   procedure Test_Default_Help_Config_Matches_Constants (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
   begin
      --  Verify that Default_Help_Config fields match the package-level constants
      Assert
        (DH.Default_Help_Config.Terminal_Width = DH.Default_Terminal_Width,
         "Default_Help_Config.Terminal_Width should match Default_Terminal_Width");
      Assert
        (DH.Default_Help_Config.Indent = DH.Default_Indent, "Default_Help_Config.Indent should match Default_Indent");
      Assert
        (DH.Default_Help_Config.Option_Width = DH.Default_Option_Width,
         "Default_Help_Config.Option_Width should match Default_Option_Width");
      Assert
        (DH.Default_Help_Config.Definition_List_Gap = DH.Default_Definition_List_Gap,
         "Default_Help_Config.Definition_List_Gap should match Default_Definition_List_Gap");
      Assert
        (DH.Default_Help_Config.Width_Cap_Percent = DH.Default_Width_Cap_Percent,
         "Default_Help_Config.Width_Cap_Percent should match Default_Width_Cap_Percent");
   end Test_Default_Help_Config_Matches_Constants;

   procedure Test_Help_Defaults_Custom_Values (T : in out Help_Defaults_Test) is
      pragma Unreferenced (T);
      --  Construct a record overriding only some values, keeping defaults for rest
      Custom : constant DH.Help_Defaults :=
        (Terminal_Width      => 132,
         Indent              => DH.Default_Indent,
         Option_Width        => DH.Default_Option_Width,
         Definition_List_Gap => DH.Default_Definition_List_Gap,
         Width_Cap_Percent   => DH.Default_Width_Cap_Percent);
   begin
      --  Verify custom override takes effect
      Assert (Custom.Terminal_Width = 132, "Custom Terminal_Width should be 132");
      --  Verify defaults are preserved where not overridden
      Assert (Custom.Indent = 2, "Custom Indent should retain default 2");
      Assert (Custom.Option_Width = 24, "Custom Option_Width should retain default 24");
   end Test_Help_Defaults_Custom_Values;

   ---------------------------------------------------------------------------
   --  Test Suite Setup
   ---------------------------------------------------------------------------

   package Caller is new AUnit.Test_Caller (Help_Defaults_Test);

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      --  Layout dimension constants (FUNC-CONF-010)
      S.Add_Test (Caller.Create ("Test_Default_Terminal_Width", Test_Default_Terminal_Width'Access));
      S.Add_Test (Caller.Create ("Test_Default_Indent", Test_Default_Indent'Access));
      S.Add_Test (Caller.Create ("Test_Default_Option_Width", Test_Default_Option_Width'Access));
      S.Add_Test (Caller.Create ("Test_Default_Definition_List_Gap", Test_Default_Definition_List_Gap'Access));
      S.Add_Test (Caller.Create ("Test_Default_Width_Cap_Percent", Test_Default_Width_Cap_Percent'Access));

      --  Section title string constants (FUNC-CONF-011)
      S.Add_Test (Caller.Create ("Test_Title_Options", Test_Title_Options'Access));
      S.Add_Test (Caller.Create ("Test_Title_Arguments", Test_Title_Arguments'Access));
      S.Add_Test (Caller.Create ("Test_Title_Commands", Test_Title_Commands'Access));
      S.Add_Test (Caller.Create ("Test_Title_Environment", Test_Title_Environment'Access));
      S.Add_Test (Caller.Create ("Test_Title_Examples", Test_Title_Examples'Access));
      S.Add_Test (Caller.Create ("Test_Title_See_Also", Test_Title_See_Also'Access));
      S.Add_Test (Caller.Create ("Test_Title_Inherited_Options", Test_Title_Inherited_Options'Access));

      --  Usage-line tag string constants (FUNC-CONF-011)
      S.Add_Test (Caller.Create ("Test_Tag_Options", Test_Tag_Options'Access));
      S.Add_Test (Caller.Create ("Test_Tag_Command", Test_Tag_Command'Access));
      S.Add_Test (Caller.Create ("Test_Prefix_Usage", Test_Prefix_Usage'Access));

      --  Annotation format templates (FUNC-CONF-012)
      S.Add_Test (Caller.Create ("Test_Annotation_Default_Prefix", Test_Annotation_Default_Prefix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Default_Suffix", Test_Annotation_Default_Suffix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Allowed_Prefix", Test_Annotation_Allowed_Prefix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Env_Prefix", Test_Annotation_Env_Prefix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Env_Suffix", Test_Annotation_Env_Suffix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Env_Sensitive", Test_Annotation_Env_Sensitive'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Env_Allow_Empty", Test_Annotation_Env_Allow_Empty'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Deprecated_Prefix", Test_Annotation_Deprecated_Prefix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Deprecated_Suffix", Test_Annotation_Deprecated_Suffix'Access));
      S.Add_Test (Caller.Create ("Test_Annotation_Deprecated_Bare", Test_Annotation_Deprecated_Bare'Access));

      --  Help IR capacity constants (FUNC-CONF-060)
      S.Add_Test (Caller.Create ("Test_Default_Max_Sections", Test_Default_Max_Sections'Access));
      S.Add_Test
        (Caller.Create ("Test_Default_Max_Annotations_Per_Entry", Test_Default_Max_Annotations_Per_Entry'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Entries_Per_Section", Test_Default_Max_Entries_Per_Section'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Groups_Per_Section", Test_Default_Max_Groups_Per_Section'Access));
      S.Add_Test (Caller.Create ("Test_Default_Max_Examples", Test_Default_Max_Examples'Access));

      --  Runtime override record (FUNC-CONF-003)
      S.Add_Test
        (Caller.Create ("Test_Help_Defaults_Record_Construction", Test_Help_Defaults_Record_Construction'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Default_Help_Config_Matches_Constants", Test_Default_Help_Config_Matches_Constants'Access));
      S.Add_Test (Caller.Create ("Test_Help_Defaults_Custom_Values", Test_Help_Defaults_Custom_Values'Access));

      return S;
   end Suite;

end Aclida_Defaults_Help_Tests;
