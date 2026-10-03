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
with Aclida.Defaults;

package Aclida.CLI.Help.Formatters
  with SPARK_Mode
is

   package Cmd renames Aclida.CLI.Command;

   --  T8c (ADR-0019): the legacy raw-ANSI helpers ANSI_Code, ANSI_Reset,
   --  Colorize, Bold, Dim and the Terminal_Color enum that used to live
   --  here have been deleted. Format_Terminal_Color now builds an
   --  Aclida.Terminal.Terminal_Buffer with semantic Help_Styles spans
   --  and renders it via Aclida.Terminal.Render_To_String_Type, so the
   --  capability gate is respected end-to-end instead of being
   --  bypassed by inline escape sequences.

   ---------------------------------------------------------------------------
   --  Terminal Formatter
   ---------------------------------------------------------------------------

   --  Format help for plain terminal output
   function Format_Terminal
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String_Type
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Format help with ANSI colors.
   --  Side_Effects: reads the live Termicap snapshot (Termicap.Capabilities.Get
   --  fills Termicap's cache) and, when an adaptive style is rendered,
   --  resolves the terminal background mode (Aclida.Style detection cache,
   --  possible OSC 11 probe). SPARK callers write S := Format_Terminal_Color (...);
   function Format_Terminal_Color
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Width     : Positive := Aclida.Defaults.Resolved_Terminal_Width;
      Help_Data : Command_Help_Data := Empty_Help_Data) return String_Type
   with Side_Effects, Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Man Page Formatter
   ---------------------------------------------------------------------------

   --  Format help as man page (ROFF format)
   function Format_Man_Page
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Section   : Positive := 1;
      --  Man section (1 = commands)
      Help_Data : Command_Help_Data := Empty_Help_Data) return String_Type
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Markdown Formatter
   ---------------------------------------------------------------------------

   --  Format help as Markdown
   function Format_Markdown
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return String_Type
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Format help as Markdown with table-based options
   function Format_Markdown_Tables
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return String_Type
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

end Aclida.CLI.Help.Formatters;
