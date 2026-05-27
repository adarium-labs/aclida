-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Formatters - Format-specific Help Renderers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Format-specific help text renderers (Terminal, Man Page, Markdown).
--
--  @description
--  This package provides specialized formatters for different output formats.
--
--  NOTE (Part 2): This package will be rewired to consume Help_Document
--  (from Aclida.CLI.Help) directly in Part 2 (HELP-PIPELINE-EXPORTERS).
--  Until then, it is a separate code path and the active runtime help
--  (--help flag and 'help' subcommand) bypasses it entirely via the new
--  Help.Builder + Help.Renderer pipeline introduced in HELP-PIPELINE-REDESIGN.
--  No pragma Obsolescent is applied (library is pre-release).
--
--  **Terminal_Formatter**:
--    - Plain text output suitable for terminal display
--    - Optional ANSI color codes for enhanced readability
--    - Text wrapping to fit terminal width
--    - Proper indentation and alignment
--
--  **Man_Page_Formatter**:
--    - ROFF format for Unix man pages
--    - Proper section headers (.SH)
--    - Bold/italic formatting (.B, .I)
--    - Standard man page structure
--
--  **Markdown_Formatter**:
--    - GitHub-flavored Markdown
--    - Proper heading levels
--    - Code blocks for commands
--    - Tables for options/commands
--
--  Requirements Coverage:
--    - FUNC-HELP-002: Multi-format export (legacy path; Part 2 rewires to Help_Document) @relation(FUNC-HELP-002)
--
--  Example:
--    Colored_Help : constant String :=
--      Format_Terminal_Color (Registry, Cmd_Id, Width => 100);

with Aclida.CLI.Command;
with Aclida.Defaults.Help;

package Aclida.CLI.Help.Formatters
  with SPARK_Mode
is

   package Cmd renames Aclida.CLI.Command;

   ---------------------------------------------------------------------------
   --  ANSI Color Codes
   ---------------------------------------------------------------------------

   --  Color enumeration for terminal output
   type Terminal_Color is
     (Color_Default,
      Color_Black,
      Color_Red,
      Color_Green,
      Color_Yellow,
      Color_Blue,
      Color_Magenta,
      Color_Cyan,
      Color_White,
      Color_Bold,
      Color_Dim,
      Color_Underline);

   --  Get ANSI escape code for color
   function ANSI_Code (Color : Terminal_Color) return String;

   --  Reset ANSI formatting
   function ANSI_Reset return String;

   --  Apply color to text (wraps with ANSI codes)
   function Colorize
     (Text : String_Type; Color : Terminal_Color) return String;

   --  Apply bold to text
   function Bold (Text : String_Type) return String;

   --  Apply dim to text
   function Dim (Text : String_Type) return String;

   ---------------------------------------------------------------------------
   --  Terminal Formatter
   ---------------------------------------------------------------------------

   --  Format help for plain terminal output
   function Format_Terminal
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Help.Default_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Format help with ANSI colors
   function Format_Terminal_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Help.Default_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Man Page Formatter
   ---------------------------------------------------------------------------

   --  Format help as man page (ROFF format)
   function Format_Man_Page
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Section   : Positive := 1;
      --  Man section (1 = commands)
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Markdown Formatter
   ---------------------------------------------------------------------------

   --  Format help as Markdown
   function Format_Markdown
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Format help as Markdown with table-based options
   function Format_Markdown_Tables
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

end Aclida.CLI.Help.Formatters;
