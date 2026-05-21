-------------------------------------------------------------------------------
--  Defaults Demo Example - Project-Wide Configuration & Constants
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Defaults_Demo (main procedure)
--
--  Purpose:
--    Demonstrates the Aclida.Defaults configuration surface — a centralised
--    collection of named constants, string templates, capacity bounds, and
--    runtime-override records that replace scattered magic numbers and inline
--    string literals throughout the framework.
--
--  Scenarios:
--    1. Help Layout Dimensions — numeric constants (width, indent, etc.)
--    2. Help Section Titles and Tags — string_Type constants for titles/tags
--    3. Annotation Format Templates — prefix/suffix constants for help metadata
--    4. Custom Help Configuration — building a Help_Defaults override record
--    5. Error Message Templates — prefix string_Type constants for errors
--    6. Suggestion Thresholds — numeric constants for "did you mean?" limits
--    7. Capacity Bounds — parsing, command, and completion limits
--    8. Built-in Flag Names — help/version string_Type constants
--    9. Exit Codes — named Exit_Code constants instead of magic numbers
--
--  Requirements Coverage:
--    @relation(FUNC-CONF-001) @relation(FUNC-CONF-002)
--    @relation(FUNC-CONF-003) @relation(FUNC-CONF-010)
--    @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
--    @relation(FUNC-CONF-020) @relation(FUNC-CONF-021)
--    @relation(FUNC-CONF-030) @relation(FUNC-CONF-040)
--    @relation(FUNC-CONF-050) @relation(FUNC-CONF-051)
--    @relation(FUNC-CONF-052) @relation(FUNC-CONF-060)
--    @relation(FUNC-CONF-061)
--
--  External Effects: Writes to Ada.Text_IO standard output
--  Thread Safety: Single-threaded (main procedure)
--  SPARK Status: Not Applicable (example application)
--
--  Usage:
--    defaults_demo          # prints all scenario outputs
--
-------------------------------------------------------------------------------

with Ada.Command_Line;
with Ada.Text_IO;

with String_Types; use String_Types;

with Aclida.Defaults.Help;
with Aclida.Defaults.Errors;
with Aclida.Defaults.Completion;
with Aclida.Defaults.Parsing;
with Aclida.Defaults.Commands;

procedure Defaults_Demo is

   package IO renames Ada.Text_IO;
   package DH renames Aclida.Defaults.Help;
   package DE renames Aclida.Defaults.Errors;
   package DCmpl renames Aclida.Defaults.Completion;
   package DP renames Aclida.Defaults.Parsing;
   package DCmd renames Aclida.Defaults.Commands;

   Separator : constant String := "----------------------------------------------------------------------";

   ---------------------------------------------------------------------------
   --  Helper: print a labelled Natural value
   ---------------------------------------------------------------------------
   procedure Print_Natural (Label : String; Value : Natural) is
   begin
      IO.Put_Line ("  " & Label & ": " & Natural'Image (Value));
   end Print_Natural;

   ---------------------------------------------------------------------------
   --  Helper: print a labelled Positive value
   ---------------------------------------------------------------------------
   procedure Print_Positive (Label : String; Value : Positive) is
   begin
      IO.Put_Line ("  " & Label & ": " & Positive'Image (Value));
   end Print_Positive;

   ---------------------------------------------------------------------------
   --  Helper: print a labelled String_Type value
   ---------------------------------------------------------------------------
   procedure Print_String (Label : String; Value : String_Type) is
   begin
      IO.Put_Line ("  " & Label & ": """ & To_Latin_1 (Value) & """");
   end Print_String;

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
   IO.Put_Line ("Aclida.Defaults Configuration Constants -- Demo Application");
   IO.Put_Line ("Demonstrating project-wide defaults (FUNC-CONF-001 .. FUNC-CONF-061)");
   IO.New_Line;

   -------------------------------------------------------------------------
   --  Scenario 1: Help Layout Dimensions  @relation(FUNC-CONF-010)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 1: Help Layout Dimensions");

   Print_Positive ("Default_Terminal_Width", DH.Default_Terminal_Width);
   Print_Natural ("Default_Indent", DH.Default_Indent);
   Print_Natural ("Default_Option_Width", DH.Default_Option_Width);
   Print_Natural ("Default_Definition_List_Gap", DH.Default_Definition_List_Gap);
   Print_Natural ("Default_Width_Cap_Percent", DH.Default_Width_Cap_Percent);

   -------------------------------------------------------------------------
   --  Scenario 2: Help Section Titles and Usage Tags  @relation(FUNC-CONF-011)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 2: Help Section Titles and Usage Tags");

   Print_String ("Title_Options", DH.Title_Options);
   Print_String ("Title_Arguments", DH.Title_Arguments);
   Print_String ("Title_Commands", DH.Title_Commands);
   Print_String ("Title_Environment", DH.Title_Environment);
   Print_String ("Title_Examples", DH.Title_Examples);
   Print_String ("Title_See_Also", DH.Title_See_Also);
   Print_String ("Title_Inherited_Options", DH.Title_Inherited_Options);

   IO.New_Line;
   Print_String ("Tag_Options", DH.Tag_Options);
   Print_String ("Tag_Command", DH.Tag_Command);
   Print_String ("Prefix_Usage", DH.Prefix_Usage);

   -------------------------------------------------------------------------
   --  Scenario 3: Annotation Format Templates  @relation(FUNC-CONF-012)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 3: Annotation Format Templates");

   Print_String ("Annotation_Default_Prefix", DH.Annotation_Default_Prefix);
   Print_String ("Annotation_Default_Suffix", DH.Annotation_Default_Suffix);
   Print_String ("Annotation_Allowed_Prefix", DH.Annotation_Allowed_Prefix);
   Print_String ("Annotation_Env_Prefix", DH.Annotation_Env_Prefix);
   Print_String ("Annotation_Env_Suffix", DH.Annotation_Env_Suffix);
   Print_String ("Annotation_Env_Sensitive", DH.Annotation_Env_Sensitive);
   Print_String ("Annotation_Env_Allow_Empty", DH.Annotation_Env_Allow_Empty);
   Print_String ("Annotation_Deprecated_Prefix", DH.Annotation_Deprecated_Prefix);
   Print_String ("Annotation_Deprecated_Suffix", DH.Annotation_Deprecated_Suffix);
   Print_String ("Annotation_Deprecated_Bare", DH.Annotation_Deprecated_Bare);

   -------------------------------------------------------------------------
   --  Scenario 4: Custom Help Configuration (Runtime Override)
   --  @relation(FUNC-CONF-003)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 4: Custom Help Configuration (Runtime Override)");

   --  The Default_Help_Config constant provides all framework-standard values
   --  in a single record.  Applications can override individual fields and
   --  pass the modified record to entry points that accept Help_Defaults.
   declare
      Framework_Config : constant DH.Help_Defaults := DH.Default_Help_Config;

      --  Override terminal width for wide-format displays,
      --  keep all other defaults unchanged.
      Wide_Terminal_Config : constant DH.Help_Defaults :=
        (Terminal_Width      => 120,
         Indent              => Framework_Config.Indent,
         Option_Width        => Framework_Config.Option_Width,
         Definition_List_Gap => Framework_Config.Definition_List_Gap,
         Width_Cap_Percent   => Framework_Config.Width_Cap_Percent);

      --  Override indentation and option width for compact output.
      Compact_Config : constant DH.Help_Defaults :=
        (Terminal_Width => 60, Indent => 4, Option_Width => 20, Definition_List_Gap => 1, Width_Cap_Percent => 35);
   begin
      IO.Put_Line ("  Framework defaults:");
      Print_Positive ("    Terminal_Width", Framework_Config.Terminal_Width);
      Print_Natural ("    Indent", Framework_Config.Indent);
      Print_Natural ("    Option_Width", Framework_Config.Option_Width);
      Print_Natural ("    Definition_List_Gap", Framework_Config.Definition_List_Gap);
      Print_Natural ("    Width_Cap_Percent", Framework_Config.Width_Cap_Percent);

      IO.New_Line;
      IO.Put_Line ("  Wide-terminal override (width=120):");
      Print_Positive ("    Terminal_Width", Wide_Terminal_Config.Terminal_Width);
      Print_Natural ("    Indent", Wide_Terminal_Config.Indent);

      IO.New_Line;
      IO.Put_Line ("  Compact override (width=60, indent=4):");
      Print_Positive ("    Terminal_Width", Compact_Config.Terminal_Width);
      Print_Natural ("    Indent", Compact_Config.Indent);
      Print_Natural ("    Option_Width", Compact_Config.Option_Width);
   end;

   -------------------------------------------------------------------------
   --  Scenario 5: Help IR Capacity Bounds  @relation(FUNC-CONF-060)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 5: Help IR Capacity Bounds");

   Print_Positive ("Default_Max_Sections", DH.Default_Max_Sections);
   Print_Positive ("Default_Max_Annotations_Per_Entry", DH.Default_Max_Annotations_Per_Entry);
   Print_Positive ("Default_Max_Entries_Per_Section", DH.Default_Max_Entries_Per_Section);
   Print_Positive ("Default_Max_Groups_Per_Section", DH.Default_Max_Groups_Per_Section);
   Print_Positive ("Default_Max_Examples", DH.Default_Max_Examples);

   -------------------------------------------------------------------------
   --  Scenario 6: Error Message Templates  @relation(FUNC-CONF-020)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 6: Error Message Templates");

   Print_String ("Msg_Unknown_Command", DE.Msg_Unknown_Command);
   Print_String ("Msg_Unknown_Option", DE.Msg_Unknown_Option);
   Print_String ("Msg_Missing_Required", DE.Msg_Missing_Required);
   Print_String ("Msg_Invalid_Value", DE.Msg_Invalid_Value);
   Print_String ("Msg_Relationship_Violation", DE.Msg_Relationship_Violation);

   -------------------------------------------------------------------------
   --  Scenario 7: Suggestion Thresholds  @relation(FUNC-CONF-021)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 7: Suggestion Thresholds");

   Print_Natural ("Default_Max_Levenshtein_Distance", DE.Default_Max_Levenshtein_Distance);
   Print_Natural ("Default_Max_Suggestions", DE.Default_Max_Suggestions);
   Print_Natural ("Default_Max_Error_Length", DE.Default_Max_Error_Length);
   Print_Natural ("Default_Max_Substitutions", DE.Default_Max_Substitutions);
   Print_Positive ("Default_Max_String_Length", DE.Default_Max_String_Length);

   --  Demonstrate the Error_Defaults override record  @relation(FUNC-CONF-003)
   declare
      Framework_Error_Config : constant DE.Error_Defaults := DE.Default_Error_Config;

      --  Custom configuration: allow more suggestions and longer error messages
      Verbose_Error_Config : constant DE.Error_Defaults :=
        (Max_Levenshtein_Distance => 5,
         Max_Suggestions          => 5,
         Max_Error_Length         => 4096,
         Max_Substitutions        => Framework_Error_Config.Max_Substitutions,
         Max_String_Length        => Framework_Error_Config.Max_String_Length);
   begin
      IO.New_Line;
      IO.Put_Line ("  Framework error config:");
      Print_Natural ("    Max_Levenshtein_Distance", Framework_Error_Config.Max_Levenshtein_Distance);
      Print_Natural ("    Max_Suggestions", Framework_Error_Config.Max_Suggestions);
      Print_Natural ("    Max_Error_Length", Framework_Error_Config.Max_Error_Length);

      IO.New_Line;
      IO.Put_Line ("  Verbose error override (distance=5, suggestions=5, length=4096):");
      Print_Natural ("    Max_Levenshtein_Distance", Verbose_Error_Config.Max_Levenshtein_Distance);
      Print_Natural ("    Max_Suggestions", Verbose_Error_Config.Max_Suggestions);
      Print_Natural ("    Max_Error_Length", Verbose_Error_Config.Max_Error_Length);
   end;

   -------------------------------------------------------------------------
   --  Scenario 8: Capacity Bounds (Validation, Context, Execution)
   --  @relation(FUNC-CONF-061)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 8: Validation and Execution Capacity Bounds");

   Print_Positive ("Default_Max_Chain_Validators", DE.Default_Max_Chain_Validators);
   Print_Positive ("Default_Max_Collected_Errors", DE.Default_Max_Collected_Errors);
   Print_Positive ("Default_Max_Metadata", DE.Default_Max_Metadata);
   Print_Positive ("Default_Max_Options_Context", DE.Default_Max_Options_Context);
   Print_Positive ("Default_Max_Hooks", DE.Default_Max_Hooks);
   Print_Positive ("Default_Max_Middleware", DE.Default_Max_Middleware);
   Print_Positive ("Default_Max_Handlers", DE.Default_Max_Handlers);

   -------------------------------------------------------------------------
   --  Scenario 9: Completion Capacity  @relation(FUNC-CONF-030)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 9: Completion Capacity");

   Print_Natural ("Default_Max_Completion_Items", DCmpl.Default_Max_Completion_Items);

   -------------------------------------------------------------------------
   --  Scenario 10: Parsing Capacity Bounds  @relation(FUNC-CONF-040)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 10: Parsing Capacity Bounds");

   Print_Positive ("Default_Max_Tokens", DP.Default_Max_Tokens);
   Print_Positive ("Default_Max_Option_Defs", DP.Default_Max_Option_Defs);
   Print_Positive ("Default_Max_Options", DP.Default_Max_Options);

   -------------------------------------------------------------------------
   --  Scenario 11: Command Hierarchy Capacity Bounds  @relation(FUNC-CONF-050)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 11: Command Hierarchy Capacity Bounds");

   Print_Positive ("Default_Max_Commands", DCmd.Default_Max_Commands);
   Print_Positive ("Default_Max_Aliases", DCmd.Default_Max_Aliases);
   Print_Positive ("Default_Max_Subcommands", DCmd.Default_Max_Subcommands);
   Print_Positive ("Default_Max_Path_Depth", DCmd.Default_Max_Path_Depth);
   Print_Positive ("Default_Max_Option_Aliases", DCmd.Default_Max_Option_Aliases);
   Print_Positive ("Default_Max_Stored_Values", DCmd.Default_Max_Stored_Values);
   Print_Positive ("Default_Max_Extended_Options", DCmd.Default_Max_Extended_Options);

   -------------------------------------------------------------------------
   --  Scenario 12: Built-in Flag Names and Descriptions
   --  @relation(FUNC-CONF-051)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 12: Built-in Flag Names and Descriptions");

   Print_String ("Builtin_Help_Long", DCmd.Builtin_Help_Long);
   Print_String ("Builtin_Help_Description", DCmd.Builtin_Help_Description);
   Print_String ("Builtin_Version_Long", DCmd.Builtin_Version_Long);
   Print_String ("Builtin_Version_Description", DCmd.Builtin_Version_Description);

   -------------------------------------------------------------------------
   --  Scenario 13: Exit Code Constants  @relation(FUNC-CONF-052)
   --
   --  Using named Exit_Code constants from Defaults.Commands instead of
   --  raw integer literals improves readability and ensures the values
   --  match the framework's definitions.
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 13: Exit Code Constants");

   IO.Put_Line ("  Exit_Success      =" & Ada.Command_Line.Exit_Status'Image (DCmd.Exit_Success));
   IO.Put_Line ("  Exit_Failure      =" & Ada.Command_Line.Exit_Status'Image (DCmd.Exit_Failure));
   IO.Put_Line ("  Exit_Usage_Error   =" & Ada.Command_Line.Exit_Status'Image (DCmd.Exit_Usage_Error));
   IO.Put_Line ("  Exit_Internal      =" & Ada.Command_Line.Exit_Status'Image (DCmd.Exit_Internal));

   IO.New_Line;
   IO.Put_Line
     ("When a CLI application exits, it should use Exit_Success /"
      & " Exit_Failure / Exit_Usage_Error / Exit_Internal");
   IO.Put_Line ("instead of raw integer literals.  Example:");
   IO.Put_Line ("  Ada.Command_Line.Set_Exit_Status" & " (Ada.Command_Line.Exit_Status (DCmd.Exit_Success));");

   -------------------------------------------------------------------------
   --  All scenarios complete
   -------------------------------------------------------------------------
   IO.New_Line;
   IO.Put_Line (Separator);
   IO.Put_Line ("All defaults-demo scenarios complete.");
   IO.Put_Line (Separator);

   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (DCmd.Exit_Success));

end Defaults_Demo;
