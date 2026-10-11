with AUnit.Assertions; use AUnit.Assertions;
with AUnit.Test_Caller;

with Ada.Command_Line;
with String_Types; use String_Types;
with Aclida.Defaults;
with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Types.Constrained.Strings;
with Termicap.Dimensions;

package body Aclida_Unified_Defaults_Tests is

   use type Ada.Command_Line.Exit_Status;
   use type Aclida.Defaults.String_Default_Func;
   use type Aclida.Defaults.Terminal_Width_Mode;

   package Arg renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package String_Args is new Aclida.CLI.Types.Constrained.Strings;

   package Caller is new AUnit.Test_Caller (Defaults_Test);

   --  Returns True when Sub appears in Text.
   function Contains (Text : String_Type; Sub : String_Type) return Boolean
   is (Index (Text, Sub) > 0);

   ---------------------------------------------------------------------------
   --  Test Bodies
   ---------------------------------------------------------------------------

   --  @relation(FUNC-CONF-010)
   procedure Test_Help_Layout_Constants (T : in out Defaults_Test) is
      --@covers llr_19_config.3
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
      --  llr_19_config.3 also requires the matching Config fields to be
      --  initialised to those constants.
      Assert
        (Aclida.Defaults.Config.Terminal_Width.Mode = Aclida.Defaults.Auto,
         "Config.Terminal_Width should default to Auto mode");
      Assert
        (Aclida.Defaults.Config.Terminal_Width.Fallback = Termicap.Dimensions.DEFAULT_COLUMNS,
         "Config.Terminal_Width fallback should be the Termicap fallback");
      Assert
        (Aclida.Defaults.Config.Indent = Aclida.Defaults.Default_Indent,
         "Config.Indent should be initialised from Default_Indent");
      Assert
        (Aclida.Defaults.Config.Option_Width = Aclida.Defaults.Default_Option_Width,
         "Config.Option_Width should be initialised from Default_Option_Width");
      Assert
        (Aclida.Defaults.Config.Definition_List_Gap = Aclida.Defaults.Default_Definition_List_Gap,
         "Config.Definition_List_Gap should be initialised from Default_Definition_List_Gap");
      Assert
        (Aclida.Defaults.Config.Width_Cap_Percent = Aclida.Defaults.Default_Width_Cap_Percent,
         "Config.Width_Cap_Percent should be initialised from Default_Width_Cap_Percent");
   end Test_Help_Layout_Constants;

   --  @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
   procedure Test_Help_String_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.5
      pragma Unreferenced (T);
   begin
      Assert (not Is_Empty (Aclida.Defaults.Title_Options_Default), "Title_Options_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Title_Arguments_Default), "Title_Arguments_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Title_Commands_Default), "Title_Commands_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Prefix_Usage_Default), "Prefix_Usage_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Tag_Options_Default), "Tag_Options_Default should be non-empty");
      Assert (not Is_Empty (Aclida.Defaults.Tag_Command_Default), "Tag_Command_Default should be non-empty");
      --  llr_19_config.5 also requires the matching Config function fields.
      --  This routine verifies their INITIALISATION only; it does not render
      --  help, so it makes no claim about consumers.
      Assert
        (Aclida.Defaults.Config.Title_Options.all = Aclida.Defaults.Title_Options_Default,
         "Config.Title_Options should be initialised from Title_Options_Default");
      Assert
        (Aclida.Defaults.Config.Title_Arguments.all = Aclida.Defaults.Title_Arguments_Default,
         "Config.Title_Arguments should be initialised from Title_Arguments_Default");
      Assert
        (Aclida.Defaults.Config.Title_Commands.all = Aclida.Defaults.Title_Commands_Default,
         "Config.Title_Commands should be initialised from Title_Commands_Default");
      Assert
        (Aclida.Defaults.Config.Title_Topics.all = Aclida.Defaults.Title_Topics_Default,
         "Config.Title_Topics should be initialised from Title_Topics_Default");
      Assert
        (Aclida.Defaults.Config.Title_Environment.all = Aclida.Defaults.Title_Environment_Default,
         "Config.Title_Environment should be initialised from Title_Environment_Default");
      Assert
        (Aclida.Defaults.Config.Title_Exit_Status.all = Aclida.Defaults.Title_Exit_Status_Default,
         "Config.Title_Exit_Status should be initialised from Title_Exit_Status_Default");
      Assert
        (Aclida.Defaults.Config.Title_Examples.all = Aclida.Defaults.Title_Examples_Default,
         "Config.Title_Examples should be initialised from Title_Examples_Default");
      Assert
        (Aclida.Defaults.Config.Title_See_Also.all = Aclida.Defaults.Title_See_Also_Default,
         "Config.Title_See_Also should be initialised from Title_See_Also_Default");
      Assert
        (Aclida.Defaults.Config.Title_Inherited_Options.all = Aclida.Defaults.Title_Inherited_Options_Default,
         "Config.Title_Inherited_Options should be initialised from Title_Inherited_Options_Default");
      Assert
        (Aclida.Defaults.Config.Tag_Options.all = Aclida.Defaults.Tag_Options_Default,
         "Config.Tag_Options should be initialised from Tag_Options_Default");
      Assert
        (Aclida.Defaults.Config.Tag_Command.all = Aclida.Defaults.Tag_Command_Default,
         "Config.Tag_Command should be initialised from Tag_Command_Default");
      Assert
        (Aclida.Defaults.Config.Prefix_Usage.all = Aclida.Defaults.Prefix_Usage_Default,
         "Config.Prefix_Usage should be initialised from Prefix_Usage_Default");
   end Test_Help_String_Defaults;

   --  @relation(FUNC-CONF-021)
   procedure Test_Error_Threshold_Constants (T : in out Defaults_Test) is
      --@covers llr_19_config.8
      pragma Unreferenced (T);
   begin
      Assert (Aclida.Defaults.Default_Max_Levenshtein_Distance = 3, "Default_Max_Levenshtein_Distance should be 3");
      Assert (Aclida.Defaults.Default_Max_Suggestions = 3, "Default_Max_Suggestions should be 3");
      Assert (Aclida.Defaults.Default_Max_Error_Length = 2_048, "Default_Max_Error_Length should be 2048");
      Assert (Aclida.Defaults.Default_Max_Substitutions = 8, "Default_Max_Substitutions should be 8");
      Assert (Aclida.Defaults.Default_Max_String_Length = 256, "Default_Max_String_Length should be 256");
      --  llr_19_config.8 also requires the matching Config fields.
      Assert
        (Aclida.Defaults.Config.Max_Levenshtein_Distance = Aclida.Defaults.Default_Max_Levenshtein_Distance,
         "Config.Max_Levenshtein_Distance should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Max_Suggestions = Aclida.Defaults.Default_Max_Suggestions,
         "Config.Max_Suggestions should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Max_Error_Length = Aclida.Defaults.Default_Max_Error_Length,
         "Config.Max_Error_Length should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Max_Substitutions = Aclida.Defaults.Default_Max_Substitutions,
         "Config.Max_Substitutions should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Max_String_Length = Aclida.Defaults.Default_Max_String_Length,
         "Config.Max_String_Length should be initialised from its default");
   end Test_Error_Threshold_Constants;

   --  @relation(FUNC-CONF-020)
   procedure Test_Error_String_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.7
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
      --  llr_19_config.7 also requires the matching Config fields.
      --  This routine verifies their INITIALISATION only; it does not report
      --  errors, so it makes no claim about consumers.
      Assert
        (Aclida.Defaults.Config.Msg_Unknown_Command.all = Aclida.Defaults.Msg_Unknown_Command_Default,
         "Config.Msg_Unknown_Command should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Msg_Unknown_Option.all = Aclida.Defaults.Msg_Unknown_Option_Default,
         "Config.Msg_Unknown_Option should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Msg_Missing_Required.all = Aclida.Defaults.Msg_Missing_Required_Default,
         "Config.Msg_Missing_Required should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Msg_Invalid_Value.all = Aclida.Defaults.Msg_Invalid_Value_Default,
         "Config.Msg_Invalid_Value should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Msg_Relationship_Violation.all = Aclida.Defaults.Msg_Relationship_Violation_Default,
         "Config.Msg_Relationship_Violation should be initialised from its default");
   end Test_Error_String_Defaults;

   --  @relation(FUNC-CONF-030)
   procedure Test_Completion_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.9
      pragma Unreferenced (T);
   begin
      Assert (Aclida.Defaults.Default_Max_Completion_Items = 256, "Default_Max_Completion_Items should be 256");
      --  llr_19_config.9 also requires the matching Config field.  This
      --  routine verifies its INITIALISATION only; it does not exercise the
      --  completion subsystem, so it makes no claim about consumers.
      Assert
        (Aclida.Defaults.Config.Max_Completion_Items = Aclida.Defaults.Default_Max_Completion_Items,
         "Config.Max_Completion_Items should be initialised from its default");
   end Test_Completion_Defaults;

   --  @relation(FUNC-CONF-051)
   procedure Test_Builtin_Command_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.11
      pragma Unreferenced (T);
   begin
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Help_Long_Default), "Builtin_Help_Long_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Help_Description_Default),
         "Builtin_Help_Description_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Version_Long_Default), "Builtin_Version_Long_Default should be non-empty");
      Assert
        (not Is_Empty (Aclida.Defaults.Builtin_Version_Description_Default),
         "Builtin_Version_Description_Default should be non-empty");
      --  llr_19_config.11 also requires the matching Config fields.  This
      --  routine verifies their INITIALISATION only; it does not render help,
      --  so it makes no claim about consumers.
      Assert
        (Aclida.Defaults.Config.Builtin_Help_Long.all = Aclida.Defaults.Builtin_Help_Long_Default,
         "Config.Builtin_Help_Long should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Builtin_Help_Description.all = Aclida.Defaults.Builtin_Help_Description_Default,
         "Config.Builtin_Help_Description should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Builtin_Version_Long.all = Aclida.Defaults.Builtin_Version_Long_Default,
         "Config.Builtin_Version_Long should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Builtin_Version_Description.all = Aclida.Defaults.Builtin_Version_Description_Default,
         "Config.Builtin_Version_Description should be initialised from its default");
   end Test_Builtin_Command_Defaults;

   --  @relation(FUNC-CONF-012)
   procedure Test_Annotation_Template_Defaults (T : in out Defaults_Test) is
      --@covers llr_19_config.6
      pragma Unreferenced (T);
   begin
      Assert
        (Aclida.Defaults.Config.Annotation_Default_Prefix.all = Aclida.Defaults.Annotation_Default_Prefix_Default,
         "Config.Annotation_Default_Prefix should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Annotation_Default_Suffix.all = Aclida.Defaults.Annotation_Default_Suffix_Default,
         "Config.Annotation_Default_Suffix should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Annotation_Allowed_Prefix.all = Aclida.Defaults.Annotation_Allowed_Prefix_Default,
         "Config.Annotation_Allowed_Prefix should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Annotation_Env_Prefix.all = Aclida.Defaults.Annotation_Env_Prefix_Default,
         "Config.Annotation_Env_Prefix should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Annotation_Env_Suffix.all = Aclida.Defaults.Annotation_Env_Suffix_Default,
         "Config.Annotation_Env_Suffix should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Annotation_Env_Sensitive.all = Aclida.Defaults.Annotation_Env_Sensitive_Default,
         "Config.Annotation_Env_Sensitive should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Annotation_Env_Allow_Empty.all = Aclida.Defaults.Annotation_Env_Allow_Empty_Default,
         "Config.Annotation_Env_Allow_Empty should be initialised from its default");
      Assert
        (Aclida.Defaults.Config.Deprecated_Label.all = Aclida.Defaults.Deprecated_Label_Default,
         "Config.Deprecated_Label should be initialised from its default");
   end Test_Annotation_Template_Defaults;

   --  Mutates the package-global Config then renders help; the whole Config is
   --  restored on the normal path and via an exception handler that re-raises,
   --  so a failing assertion or a render error cannot leak the override.
   --  The long option description wraps differently at 45 and at the wide
   --  width, so the Config-driven render is discriminated from either.
   --  @relation(FUNC-CONF-010)
   procedure Test_Config_Terminal_Width_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.3
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Terminal width"));
      Opt : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name   => To_String_Type ("verbose"),
           Description => To_String_Type
             ("A deliberately long option description that wraps at different column widths so the"
              & " rendered help text is not byte-identical between the narrow and the wide render"));
      Saved        : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Default_Help : String_Type;
   begin
      Root.Add_Option (App, Opt);
      begin
         Aclida.Defaults.Config.Terminal_Width := (Mode => Aclida.Defaults.Forced, Value => 45);
         Default_Help := Root.Generate_Help (App);
      exception
         when others =>
            Aclida.Defaults.Config := Saved;
            raise;
      end;
      Aclida.Defaults.Config := Saved;
      declare
         Explicit_45 : constant String_Type := Root.Generate_Help (App, Width => 45);
         Wide_Help   : constant String_Type := Root.Generate_Help (App, Width => 120);
      begin
         Assert
           (Default_Help = Explicit_45,
            "Generate_Help must derive its default width from Config.Terminal_Width");
         Assert
           (Default_Help /= Wide_Help,
            "The Config-driven render must be the 45-column render, not the wide one");
      end;
   end Test_Config_Terminal_Width_Reaches_Help;

   --  Consumer: the Options section title must come from Config.  Mutates the
   --  package-global Config and restores the whole record on every path.
   --  @relation(FUNC-CONF-011)
   procedure Test_Config_Title_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.5
      pragma Unreferenced (T);

      function Custom_Title return String_Type is
      begin
         return To_String_Type ("CUSTOM_OPTIONS_TITLE");
      end Custom_Title;

      App       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Title"));
      Opt       : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("alpha"), Description => To_String_Type ("Alpha option"));
      Saved     : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Help_Text : String_Type;
   begin
      Root.Add_Option (App, Opt);
      begin
         Aclida.Defaults.Config.Title_Options := Custom_Title'Unrestricted_Access;
         Help_Text := Root.Generate_Help (App);
      exception
         when others =>
            Aclida.Defaults.Config := Saved;
            raise;
      end;
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Help_Text, To_String_Type ("CUSTOM_OPTIONS_TITLE")),
         "The rendered Options section title must come from Config.Title_Options");
   end Test_Config_Title_Reaches_Help;

   --  Consumer: the deprecated annotation label must come from Config.  Mutates
   --  the package-global Config and restores the whole record on every path.
   --  @relation(FUNC-CONF-012)
   procedure Test_Config_Deprecated_Label_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.6
      pragma Unreferenced (T);

      function Custom_Label return String_Type is
      begin
         return To_String_Type ("OBSOLETE_LABEL");
      end Custom_Label;

      App       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Deprecated"));
      Opt       : constant Arg.Argument_Access :=
        String_Args.Create_Option
          (Long_Name => To_String_Type ("legacy"), Description => To_String_Type ("Legacy option"));
      Saved     : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Help_Text : String_Type;
   begin
      Arg.Set_Deprecated (Opt.all, True);
      Root.Add_Option (App, Opt);
      begin
         Aclida.Defaults.Config.Deprecated_Label := Custom_Label'Unrestricted_Access;
         Help_Text := Root.Generate_Help (App);
      exception
         when others =>
            Aclida.Defaults.Config := Saved;
            raise;
      end;
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Help_Text, To_String_Type ("OBSOLETE_LABEL")),
         "The deprecated annotation label must come from Config.Deprecated_Label");
   end Test_Config_Deprecated_Label_Reaches_Help;

   --  Consumer: the built-in help description must come from Config.
   --  @relation(FUNC-CONF-051)
   --  Consumer: the built-in help description must come from Config.  Mutates
   --  the package-global Config and restores the whole record on every path.
   --  @relation(FUNC-CONF-051)
   procedure Test_Config_Builtin_Description_Reaches_Help (T : in out Defaults_Test) is
      --@covers llr_19_config.11
      pragma Unreferenced (T);

      function Custom_Description return String_Type is
      begin
         return To_String_Type ("CUSTOM_BUILTIN_DESC");
      end Custom_Description;

      App       : constant Root.Root_Command_Access :=
        Root.New_Root_Command (Name => To_String_Type ("app"), Description => To_String_Type ("Builtin"));
      Saved     : constant Aclida.Defaults.Defaults_Configuration := Aclida.Defaults.Config;
      Help_Text : String_Type;
   begin
      begin
         Aclida.Defaults.Config.Builtin_Help_Description := Custom_Description'Unrestricted_Access;
         Help_Text := Root.Generate_Help (App);
      exception
         when others =>
            Aclida.Defaults.Config := Saved;
            raise;
      end;
      Aclida.Defaults.Config := Saved;
      Assert
        (Contains (Help_Text, To_String_Type ("CUSTOM_BUILTIN_DESC")),
         "The built-in --help description must come from Config.Builtin_Help_Description");
   end Test_Config_Builtin_Description_Reaches_Help;

   --  @relation(FUNC-CONF-003)
   procedure Test_Config_Default_Initialization (T : in out Defaults_Test) is
      --@covers llr_19_config.2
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
      --@covers llr_19_config.2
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
      --@covers llr_19_config.12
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
      S.Add_Test (Caller.Create ("Test_Annotation_Template_Defaults", Test_Annotation_Template_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Error_Threshold_Constants", Test_Error_Threshold_Constants'Access));
      S.Add_Test (Caller.Create ("Test_Error_String_Defaults", Test_Error_String_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Completion_Defaults", Test_Completion_Defaults'Access));
      S.Add_Test (Caller.Create ("Test_Builtin_Command_Defaults", Test_Builtin_Command_Defaults'Access));
      S.Add_Test
        (Caller.Create ("Test_Config_Terminal_Width_Reaches_Help", Test_Config_Terminal_Width_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Config_Title_Reaches_Help", Test_Config_Title_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create ("Test_Config_Deprecated_Label_Reaches_Help", Test_Config_Deprecated_Label_Reaches_Help'Access));
      S.Add_Test
        (Caller.Create
           ("Test_Config_Builtin_Description_Reaches_Help", Test_Config_Builtin_Description_Reaches_Help'Access));
      S.Add_Test (Caller.Create ("Test_Config_Default_Initialization", Test_Config_Default_Initialization'Access));
      S.Add_Test
        (Caller.Create ("Test_Config_Function_Pointer_Override", Test_Config_Function_Pointer_Override'Access));
      S.Add_Test (Caller.Create ("Test_Exit_Codes", Test_Exit_Codes'Access));
      return S;
   end Suite;

end Aclida_Unified_Defaults_Tests;
