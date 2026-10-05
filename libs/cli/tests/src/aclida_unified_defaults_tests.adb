with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Command_Line;
with String_Types; use String_Types;
with Aclida.Defaults;
with Termicap.Dimensions;

package body Aclida_Unified_Defaults_Tests is

   use type Ada.Command_Line.Exit_Status;
   use type Aclida.Defaults.String_Default_Func;
   use type Aclida.Defaults.Terminal_Width_Mode;

   package Caller is new AUnit.Test_Caller (Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CONF-010)
   procedure Test_Help_Layout_Constants (T : in out Defaults_Test) is
      --@covers llr_19_config.4
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.Defaults.Default_Terminal_Width.Mode = Aclida.Defaults.Auto,
         "Default_Terminal_Width should default to Auto mode");
      Assert
        (Aclida.Defaults.Default_Terminal_Width.Fallback = Termicap.Dimensions.DEFAULT_COLUMNS,
         "Default_Terminal_Width fallback should be Termicap.Dimensions.DEFAULT_COLUMNS");
      Assert (Aclida.Defaults.Default_Indent = 2, "Default_Indent should be 2");
      Assert (Aclida.Defaults.Default_Option_Width = 24, "Default_Option_Width should be 24");
      Assert (Aclida.Defaults.Default_Definition_List_Gap = 2, "Default_Definition_List_Gap should be 2");
      Assert (Aclida.Defaults.Default_Width_Cap_Percent = 40, "Default_Width_Cap_Percent should be 40");
   end Test_Help_Layout_Constants;

   --  @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
   procedure Test_Help_String_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.6 llr_19_config.7
      pragma Unreferenced (T);
   begin
      Assert (not Is_Empty (Aclida.Defaults.Title_Options_Default), "Title_Options_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Title_Arguments_Default), "Title_Arguments_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Title_Commands_Default), "Title_Commands_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Prefix_Usage_Default), "Prefix_Usage_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Tag_Options_Default), "Tag_Options_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Tag_Command_Default), "Tag_Command_Default should be non-empty");
   end Test_Help_String_Defaults;

   --  @relation(FUNC-CONF-021)
   procedure Test_Error_Threshold_Constants (T : in out Defaults_Test) is
      --@covers llr_19_config.9
      pragma Unreferenced (T);
   begin
      Assert (Aclida.Defaults.Default_Max_Levenshtein_Distance = 3, "Default_Max_Levenshtein_Distance should be 3");
      Assert (Aclida.Defaults.Default_Max_Suggestions = 3, "Default_Max_Suggestions should be 3");
      Assert (Aclida.Defaults.Default_Max_Error_Length = 2_048, "Default_Max_Error_Length should be 2048");
      Assert (Aclida.Defaults.Default_Max_Substitutions = 8, "Default_Max_Substitutions should be 8");
      Assert (Aclida.Defaults.Default_Max_String_Length = 256, "Default_Max_String_Length should be 256");
   end Test_Error_Threshold_Constants;

   --  @relation(FUNC-CONF-020)
   procedure Test_Error_String_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
   begin
      Assert
        (not Is_Empty (Aclida.Defaults.Msg_Unknown_Command_Default), "Msg_Unknown_Command_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Msg_Unknown_Option_Default), "Msg_Unknown_Option_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Msg_Missing_Required_Default),
         "Msg_Missing_Required_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Msg_Invalid_Value_Default), "Msg_Invalid_Value_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Msg_Relationship_Violation_Default),
         "Msg_Relationship_Violation_Default should be non-empty");
   end Test_Error_String_Defaults;

   --  @relation(FUNC-CONF-030)
   procedure Test_Completion_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.10
      pragma Unreferenced (T);
   begin
      Assert (Aclida.Defaults.Default_Max_Completion_Items = 256, "Default_Max_Completion_Items should be 256");
   end Test_Completion_Defaults;

   --  @relation(FUNC-CONF-051)
   procedure Test_Builtin_Command_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.12
      pragma Unreferenced (T);
   begin
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Help_Long_Default), "Builtin_Help_Long_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Help_Description_Default),
         "Builtin_Help_Description_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Version_Long_Default),
         "Builtin_Version_Long_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Version_Description_Default),
         "Builtin_Version_Description_Default should be non-empty");
   end Test_Builtin_Command_Defaults;

   --  @relation(FUNC-CONF-003)
   procedure Test_Config_Default_Initialization (T : in out Defaults_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.Defaults.Config.Terminal_Width.Mode = Aclida.Defaults.Auto,
         "Config.Terminal_Width should default to Auto mode");
      Assert
        (Aclida.Defaults.Config.Terminal_Width.Fallback = Termicap.Dimensions.DEFAULT_COLUMNS,
         "Config.Terminal_Width fallback should be Termicap.Dimensions.DEFAULT_COLUMNS");
      Assert
        (Aclida.Defaults.Resolved_Terminal_Width >= 1, "Resolved_Terminal_Width should be a positive column count");
      Assert
        (Aclida.Defaults.Config.Indent = Aclida.Defaults.Default_Indent, "Config.Indent should equal Default_Indent");
      Assert
        (Aclida.Defaults.Config.Max_Levenshtein_Distance = Aclida.Defaults.Default_Max_Levenshtein_Distance,
         "Config.Max_Levenshtein_Distance should match default");
      Assert (Aclida.Defaults.Config.Title_Options /= null, "Config.Title_Options function pointer should not be null");
      Assert
        (Aclida.Defaults.Config.Msg_Unknown_Command /= null,
         "Config.Msg_Unknown_Command function pointer should not be null");
   end Test_Config_Default_Initialization;

   --  @relation(FUNC-CONF-003)
   procedure Test_Config_Function_Pointer_Override (T : in out Defaults_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);

      function Custom_Title return String_Type is
      begin
         return To_String_Type ("CUSTOM");
      end Custom_Title;

      Saved : constant Aclida.Defaults.String_Default_Func := Aclida.Defaults.Config.Title_Options;
   begin
      Aclida.Defaults.Config.Title_Options := Custom_Title'Unrestricted_Access;
      Assert
        (To_Latin_1 (Aclida.Defaults.Config.Title_Options.all) = "CUSTOM",
         "Config.Title_Options should return CUSTOM after override");
      Aclida.Defaults.Config.Title_Options := Saved;
   end Test_Config_Function_Pointer_Override;

   --  @relation(FUNC-CONF-052)
   procedure Test_Exit_Codes (T : in out Defaults_Test) is
      --@covers llr_19_config.13
      pragma Unreferenced (T);
   begin
      --  The ordering relationship between exit codes is the meaningful invariant.
      --  Suppress always-true warnings for compile-time constant comparisons.
      pragma Warnings (Off);
      Assert
        (Aclida.Defaults.Exit_Success < Aclida.Defaults.Exit_Failure, "Exit_Success should be less than Exit_Failure");
      Assert
        (Aclida.Defaults.Exit_Failure < Aclida.Defaults.Exit_Usage_Error,
         "Exit_Failure should be less than Exit_Usage_Error");
      Assert
        (Aclida.Defaults.Exit_Usage_Error < Aclida.Defaults.Exit_Internal,
         "Exit_Usage_Error should be less than Exit_Internal");
      pragma Warnings (On);
   end Test_Exit_Codes;

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      S : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      S.Add_Test (Caller.Create ("Test_Help_Layout_Constants", Test_Help_Layout_Constants'Access));
      S.Add_Test (Caller.Create ("Test_Help_String_Defaults", Test_Help_String_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Error_Threshold_Constants", Test_Error_Threshold_Constants'Access));
      S.Add_Test (Caller.Create ("Test_Error_String_Defaults", Test_Error_String_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Completion_Defaults", Test_Completion_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Command_Defaults", Test_Builtin_Command_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Config_Default_Initialization", Test_Config_Default_Initialization'Access));
      S.Add_Test
        (Caller.Create ("Test_Config_Function_Pointer_Override", Test_Config_Function_Pointer_Override'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Codes", Test_Exit_Codes'Access));
      return S;
   end Suite;

end Aclida_Unified_Defaults_Tests;
