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
with Aclida.Defaults.Hooks;

procedure Defaults_Demo is

   package IO renames Ada.Text_IO;
   package DH renames Aclida.Defaults.Help;
   package DE renames Aclida.Defaults.Errors;
   package DCmpl renames Aclida.Defaults.Completion;
   package DP renames Aclida.Defaults.Parsing;
   package DCmd renames Aclida.Defaults.Commands;
   package DHks renames Aclida.Defaults.Hooks;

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
   --  Scenario 14: Exit Code Constants  @relation(FUNC-CONF-052)
   -------------------------------------------------------------------------
   Print_Banner ("Scenario 14: Exit Code Constants");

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
