-------------------------------------------------------------------------------
--  Defaults Demo Example - Framework Defaults, Per-Root Tunables and i18n
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Defaults_Demo (main procedure)
--
--  Purpose:
--    Demonstrate the config-v2 surface:
--      1. the framework default constants kept in Aclida.Defaults;
--      2. the single process-wide setting, Aclida.Defaults.Terminal_Width;
--      3. the per-root help layout and suggestion policy records;
--      4. text overrides through the translation callback plus
--         Aclida.CLI.I18n.Compose_Identity;
--      5. Alire-generated compile-time configuration (Aclida_Cli_Config);
--      6. the Exit_Code constants.
--
--  There is no Aclida.Defaults.Config record any more: tunable numbers are
--  per-root records, and framework wording is overridden only through the
--  i18n seam (ADR-0037).
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-010)
--    @relation(FUNC-CONF-021) @relation(FUNC-CONF-040)
--    @relation(FUNC-CONF-052)
--
--  External Effects: Writes to Ada.Text_IO standard output
--  Thread Safety: Single-threaded (main procedure)
--  SPARK Status: Not Applicable (example application)
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Strings.Fixed;
with Ada.Text_IO;

with String_Types; use String_Types;

with Aclida.CLI.Arguments;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Help;
with Aclida.CLI.Suggestions;
with Aclida.Defaults;
with Aclida_Cli_Config;

with Defaults_Demo_I18n;

procedure Defaults_Demo is

   package IO renames Ada.Text_IO;
   package D renames Aclida.Defaults;
   package ACC renames Aclida_Cli_Config;
   package Args renames Aclida.CLI.Arguments;
   package Root renames Aclida.CLI.Commands.Root_Command;

   Separator : constant String := "----------------------------------------------------------------------";

   ---------------------------------------------------------------------------
   --  Helper: print a labelled Natural value
   ---------------------------------------------------------------------------
   procedure Print_Natural (Label : String; Value : Natural) is
   begin
      IO.Put_Line ("  " & Label & ": " & Ada.Strings.Fixed.Trim (Natural'Image (Value), Ada.Strings.Left));
   end Print_Natural;

   ---------------------------------------------------------------------------
   --  Helper: print a labelled Positive value
   ---------------------------------------------------------------------------
   procedure Print_Positive (Label : String; Value : Positive) is
   begin
      IO.Put_Line ("  " & Label & ": " & Ada.Strings.Fixed.Trim (Positive'Image (Value), Ada.Strings.Left));
   end Print_Positive;

   ---------------------------------------------------------------------------
   --  Helper: print a labelled exit status value
   ---------------------------------------------------------------------------
   procedure Print_Exit_Code (Label : String; Value : Ada.Command_Line.Exit_Status) is
   begin
      IO.Put_Line ("  " & Label & " =" & Ada.Command_Line.Exit_Status'Image (Value));
   end Print_Exit_Code;

   ---------------------------------------------------------------------------
   --  Helper: print a scenario banner
   ---------------------------------------------------------------------------
   procedure Print_Banner (Title : String) is
   begin
      IO.New_Line;
      IO.Put_Line (Separator);
      IO.Put_Line ("=== " & Title);
      IO.Put_Line (Separator);
      IO.New_Line;
   end Print_Banner;

begin
   IO.Put_Line ("Aclida Runtime Configuration -- Demo Application");
   IO.Put_Line ("Constants in Aclida.Defaults, tunables per root, texts through i18n.");
   IO.New_Line;

   -------------------------------------------------------------------------
   --  Scenario 1: Framework Default Constants  @relation(FUNC-CONF-003)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 1: Framework Default Constants");

   IO.Put_Line ("  Aclida.Defaults keeps the framework default constants that seed");
   IO.Put_Line ("  the per-root records, and nothing mutable except the width below.");
   IO.New_Line;

   Print_Natural ("Default_Indent", D.Default_Indent);
   Print_Natural ("Default_Column_Gap", D.Default_Column_Gap);
   Print_Natural ("Default_Left_Column_Cap_Percent", D.Default_Left_Column_Cap_Percent);
   Print_Natural ("Default_Max_Levenshtein_Distance", D.Default_Max_Levenshtein_Distance);
   Print_Natural ("Default_Max_Suggestions", D.Default_Max_Suggestions);

   -------------------------------------------------------------------------
   --  Scenario 2: Process-Wide Terminal Width  @relation(FUNC-CONF-010)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 2: Process-Wide Terminal Width");

   IO.Put_Line ("  Aclida.Defaults.Terminal_Width is the only process-wide setting.");
   IO.Put_Line ("  Assign it at start-up, before the first Run or Generate_Help;");
   IO.Put_Line ("  calling it again while other code is running is unsupported.");
   IO.New_Line;

   IO.Put_Line ("  Mode before assignment: " & D.Terminal_Width_Mode'Image (D.Terminal_Width.Mode));
   D.Terminal_Width := (Mode => D.Forced, Value => 60);
   IO.Put_Line ("  Mode after assignment: " & D.Terminal_Width_Mode'Image (D.Terminal_Width.Mode));
   Print_Positive ("Resolved_Terminal_Width", D.Resolved_Terminal_Width);

   -------------------------------------------------------------------------
   --  Scenario 3: Per-Root Help Layout and Suggestion Policy
   --  @relation(FUNC-CONF-003) @relation(FUNC-CONF-021)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 3: Per-Root Help Layout and Suggestion Policy");

   IO.Put_Line ("  Help layout and suggestion policy are stored per root. A built");
   IO.Put_Line ("  document keeps the layout it was built with.");
   IO.New_Line;

   declare
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("demoapp"),
           Description => To_String_Type ("A demonstration application."),
           Handler     => null);

      Layout : constant Aclida.CLI.Help.Help_Layout := (Indent => 4, Column_Gap => 3, Left_Column_Cap_Percent => 30);

      Policy : constant Aclida.CLI.Suggestions.Suggestion_Policy := (Max_Distance => 2, Max_Count => 1);
   begin
      Root.Set_Help_Layout (App, Layout);
      Root.Set_Suggestion_Policy (App, Policy);

      --  One text override: "Options:" becomes "Flags:".
      Root.Set_Translation_Function (App, Defaults_Demo_I18n.Rename_Options'Access);

      Root.Add_Flag
        (App,
         Args.New_Flag
           (Long_Name   => To_String_Type ("verbose"),
            Short_Name  => 'v',
            Description => To_String_Type ("Enable verbose output")));

      Print_Natural ("Get_Help_Layout.Indent", Root.Get_Help_Layout (App).Indent);
      Print_Natural ("Get_Help_Layout.Column_Gap", Root.Get_Help_Layout (App).Column_Gap);
      Print_Natural ("Get_Help_Layout.Left_Column_Cap_Percent", Root.Get_Help_Layout (App).Left_Column_Cap_Percent);
      Print_Natural ("Get_Suggestion_Policy.Max_Distance", Root.Get_Suggestion_Policy (App).Max_Distance);
      Print_Natural ("Get_Suggestion_Policy.Max_Count", Root.Get_Suggestion_Policy (App).Max_Count);

      IO.New_Line;
      IO.Put_Line ("  Help at width 60, rendered through the translation callback:");
      IO.New_Line;

      IO.Put_Line (To_Latin_1 (Root.Generate_Help (App, Width => 60)));
   end;

   -------------------------------------------------------------------------
   --  Scenario 4: Alire-Generated Configuration  @relation(FUNC-CONF-040)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 4: Alire-Generated Configuration");

   IO.Put_Line ("  Compile-time capacity bounds and crate metadata come from the");
   IO.Put_Line ("  Alire-generated Aclida_Cli_Config unit.");
   IO.New_Line;

   IO.Put_Line ("  Crate_Name: " & ACC.Crate_Name);
   IO.Put_Line ("  Crate_Version: " & ACC.Crate_Version);
   IO.Put_Line ("  Build_Profile: " & ACC.Build_Profile_Kind'Image (ACC.Build_Profile));
   IO.Put_Line ("  Max_Suggestion_Input_Length =" & Positive'Image (ACC.Max_Suggestion_Input_Length));

   -------------------------------------------------------------------------
   --  Scenario 5: Exit Code Constants  @relation(FUNC-CONF-052)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 5: Exit Code Constants");

   Print_Exit_Code ("Exit_Success", D.Exit_Success);
   Print_Exit_Code ("Exit_Failure", D.Exit_Failure);
   Print_Exit_Code ("Exit_Usage_Error", D.Exit_Usage_Error);
   Print_Exit_Code ("Exit_Internal", D.Exit_Internal);

   IO.New_Line;
   IO.Put_Line ("  Use Aclida.Defaults exit-code constants instead of raw numeric literals.");
   IO.Put_Line ("  Example: Ada.Command_Line.Set_Exit_Status (D.Exit_Success);");

   -------------------------------------------------------------------------
   --  All scenarios complete
   -------------------------------------------------------------------------
   IO.New_Line;
   IO.Put_Line (Separator);
   IO.Put_Line ("All defaults-demo scenarios complete.");
   IO.Put_Line (Separator);

   Ada.Command_Line.Set_Exit_Status (D.Exit_Success);

end Defaults_Demo;
