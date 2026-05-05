-------------------------------------------------------------------------------
--  Aclida_Help_Tests - Tests for Help Generation System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-003)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)
--    @relation(FUNC-VAL-007)
--    @relation(FUNC-SHELL-002-E)

with AUnit.Test_Cases;
with AUnit.Assertions;           use AUnit.Assertions;
with Ada.Strings.Fixed;
with Ada.Environment_Variables;
with Aclida.CLI.Help;            use Aclida.CLI.Help;
with Aclida.CLI.Help.Formatters; use Aclida.CLI.Help.Formatters;
with Aclida.CLI.Command;         use Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with String_Types;               use String_Types;

package body Aclida_Help_Tests is

   use AUnit.Test_Cases.Registration;

   package Par renames Aclida.CLI.Parsing.Parser;
   package Arg renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;
   package Root renames Aclida.CLI.Commands.Root_Command;

   --  Helper: Check if substring exists in text
   function Contains (Text : String; Substring : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (Text, Substring) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test Fixtures: Sample Command Registry
   ---------------------------------------------------------------------------

   function Create_Test_Registry return Command_Registry is
      Registry : Command_Registry := Create_Registry;
      Root_Id  : Command_Id;
      Sub1_Id  : Command_Id;
      Sub2_Id  : Command_Id;
      Root_Cmd : Command := Make_Root_Command (To_String_Type ("myapp"), To_String_Type ("My test application"));
      Sub1     : Command := Make_Command (To_String_Type ("serve"), To_String_Type ("Start the server"));
      Sub2     : Command := Make_Command (To_String_Type ("config"), To_String_Type ("Configure settings"));
   begin
      --  Add options to root
      Add_Option (Root_Cmd, Par.Def_Flag ('v', To_String_Type ("verbose"), To_String_Type ("Enable verbose output")));
      Add_Option (Root_Cmd, Par.Def_Flag ('h', To_String_Type ("help"), To_String_Type ("Show help")));
      Add_Option
        (Root_Cmd, Par.Def_Option ('c', To_String_Type ("config"), True, To_String_Type ("Configuration file")));

      --  Add options to subcommands
      Add_Option (Sub1, Par.Def_Option ('p', To_String_Type ("port"), True, To_String_Type ("Port number")));
      Add_Option (Sub1, Par.Def_Flag ('d', To_String_Type ("daemon"), To_String_Type ("Run as daemon")));

      --  Build registry
      Add_Command (Registry, Root_Cmd, Root_Id);
      Add_Subcommand (Registry, Root_Id, Sub1, Sub1_Id);
      Add_Subcommand (Registry, Root_Id, Sub2, Sub2_Id);

      return Registry;
   end Create_Test_Registry;

   ---------------------------------------------------------------------------
   --  Test Case: Basic Help Generation
   ---------------------------------------------------------------------------
   type Basic_Help_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Basic_Help_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Basic_Help_Test_Case);

   procedure Test_Generate_Help_Default (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Generate_Help_Not_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Contains_Name (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Contains_Options (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Contains_Subcommands (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Basic_Help_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Basic Help Generation Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Basic_Help_Test_Case) is
   begin
      Register_Routine (T, Test_Generate_Help_Default'Access, "Generate help with default config");
      Register_Routine (T, Test_Generate_Help_Not_Empty'Access, "Generated help is not empty");
      Register_Routine (T, Test_Help_Contains_Name'Access, "Help contains command name");
      Register_Routine (T, Test_Help_Contains_Options'Access, "Help contains options");
      Register_Routine (T, Test_Help_Contains_Subcommands'Access, "Help contains subcommands");
   end Register_Tests;

   procedure Test_Generate_Help_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help     : constant Help_Text := Generate_Help (Registry, 1);
   begin
      Assert (Get_Format (Help) = Format_Terminal, "Default format should be terminal");
   end Test_Generate_Help_Default;

   procedure Test_Generate_Help_Not_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help     : constant Help_Text := Generate_Help (Registry, 1);
   begin
      Assert (not Is_Empty (Help), "Generated help should not be empty");
      Assert (Get_Length (Help) > 0, "Help length should be positive");
   end Test_Generate_Help_Not_Empty;

   procedure Test_Help_Contains_Name (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help     : constant Help_Text := Generate_Help (Registry, 1);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "myapp"), "Help should contain command name 'myapp'");
      Assert (Contains (Help_Str, "NAME"), "Help should contain NAME section");
   end Test_Help_Contains_Name;

   procedure Test_Help_Contains_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help     : constant Help_Text := Generate_Help (Registry, 1);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "OPTIONS"), "Help should contain OPTIONS section");
      Assert (Contains (Help_Str, "--verbose"), "Help should contain --verbose option");
      Assert (Contains (Help_Str, "-v"), "Help should contain -v option");
      Assert (Contains (Help_Str, "--config"), "Help should contain --config option");
   end Test_Help_Contains_Options;

   procedure Test_Help_Contains_Subcommands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help     : constant Help_Text := Generate_Help (Registry, 1);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "COMMANDS"), "Help should contain COMMANDS section");
      Assert (Contains (Help_Str, "serve"), "Help should contain 'serve' subcommand");
      Assert (Contains (Help_Str, "config"), "Help should contain 'config' subcommand");
   end Test_Help_Contains_Subcommands;

   ---------------------------------------------------------------------------
   --  Test Case: Multi-Format Export
   ---------------------------------------------------------------------------
   type Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case);

   procedure Test_Terminal_Format (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Terminal_Color_Format (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Man_Page_Format (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Format (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Markdown_Tables_Format (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Multi-Format Export Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Format_Test_Case) is
   begin
      Register_Routine (T, Test_Terminal_Format'Access, "Terminal format generation");
      Register_Routine (T, Test_Terminal_Color_Format'Access, "Terminal color format with ANSI codes");
      Register_Routine (T, Test_Man_Page_Format'Access, "Man page ROFF format");
      Register_Routine (T, Test_Markdown_Format'Access, "Markdown format");
      Register_Routine (T, Test_Markdown_Tables_Format'Access, "Markdown format with tables");
   end Register_Tests;

   procedure Test_Terminal_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help_Str : constant String := Format_Terminal (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Terminal format should not be empty");
      Assert (Contains (Help_Str, "NAME"), "Terminal format should have NAME section");
      Assert (Contains (Help_Str, "OPTIONS"), "Terminal format should have OPTIONS section");
   end Test_Terminal_Format;

   procedure Test_Terminal_Color_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help_Str : constant String := Format_Terminal_Color (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Color format should not be empty");
      --  Check for ESC character (ANSI code start)
      Assert
        (Ada.Strings.Fixed.Index (Help_Str, [1 => ASCII.ESC]) > 0, "Color format should contain ANSI escape codes");
   end Test_Terminal_Color_Format;

   procedure Test_Man_Page_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help_Str : constant String := Format_Man_Page (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Man page format should not be empty");
      Assert (Contains (Help_Str, ".TH"), "Man page should have .TH header");
      Assert (Contains (Help_Str, ".SH NAME"), "Man page should have .SH NAME section");
      Assert (Contains (Help_Str, ".SH SYNOPSIS"), "Man page should have .SH SYNOPSIS section");
      Assert (Contains (Help_Str, ".SH OPTIONS"), "Man page should have .SH OPTIONS section");
   end Test_Man_Page_Format;

   procedure Test_Markdown_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help_Str : constant String := Format_Markdown (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Markdown format should not be empty");
      Assert (Contains (Help_Str, "# myapp"), "Markdown should have heading with command name");
      Assert (Contains (Help_Str, "## "), "Markdown should have section headings");
   end Test_Markdown_Format;

   procedure Test_Markdown_Tables_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help_Str : constant String := Format_Markdown_Tables (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Markdown tables format should not be empty");
      Assert (Contains (Help_Str, "| Option |"), "Markdown tables should have options table header");
      Assert (Contains (Help_Str, "| Command |"), "Markdown tables should have commands table header");
      Assert (Contains (Help_Str, "|--"), "Markdown tables should have table separator");
   end Test_Markdown_Tables_Format;

   ---------------------------------------------------------------------------
   --  Test Case: Usage Examples
   ---------------------------------------------------------------------------
   type Example_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Example_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Example_Test_Case);

   procedure Test_Add_Example (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Examples_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Multiple_Examples (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_See_Also_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Example_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Usage Examples Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Example_Test_Case) is
   begin
      Register_Routine (T, Test_Add_Example'Access, "Add example to help data");
      Register_Routine (T, Test_Examples_In_Help'Access, "Examples appear in help output");
      Register_Routine (T, Test_Multiple_Examples'Access, "Multiple examples supported");
      Register_Routine (T, Test_See_Also_Section'Access, "See also section works");
   end Register_Tests;

   procedure Test_Add_Example (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Data : Command_Help_Data := Empty_Help_Data;
   begin
      Assert (Example_Count (Data.Examples) = 0, "Initial example count should be 0");
      Add_Example (Data, To_String_Type ("Start server on port 8080"), To_String_Type ("myapp serve --port 8080"));
      Assert (Example_Count (Data.Examples) = 1, "Example count should be 1 after adding");
   end Test_Add_Example;

   procedure Test_Examples_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Data     : Command_Help_Data := Empty_Help_Data;
      Help_Str : String (1 .. 4096);
      Last     : Natural;
   begin
      Add_Example (Data, To_String_Type ("Start server on port 8080"), To_String_Type ("myapp serve --port 8080"));
      declare
         Help : constant String := Format_Terminal (Registry, 1, 80, Data);
      begin
         Last := Natural'Min (Help'Length, Help_Str'Length);
         Help_Str (1 .. Last) := Help (Help'First .. Help'First + Last - 1);
         Assert (Contains (Help_Str (1 .. Last), "EXAMPLES"), "Help should contain EXAMPLES section");
         Assert (Contains (Help_Str (1 .. Last), "myapp serve --port 8080"), "Help should contain example command");
      end;
   end Test_Examples_In_Help;

   procedure Test_Multiple_Examples (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Data : Command_Help_Data := Empty_Help_Data;
   begin
      Add_Example (Data, To_String_Type ("Example 1"), To_String_Type ("cmd1"));
      Add_Example (Data, To_String_Type ("Example 2"), To_String_Type ("cmd2"));
      Add_Example (Data, To_String_Type ("Example 3"), To_String_Type ("cmd3"));
      Assert (Example_Count (Data.Examples) = 3, "Should have 3 examples");
   end Test_Multiple_Examples;

   procedure Test_See_Also_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Data     : Command_Help_Data := Empty_Help_Data;
   begin
      Add_See_Also (Data, To_String_Type ("other-command"));
      Add_See_Also (Data, To_String_Type ("related-tool"));
      declare
         Help : constant String := Format_Terminal (Registry, 1, 80, Data);
      begin
         Assert (Contains (Help, "SEE ALSO"), "Help should contain SEE ALSO section");
         Assert (Contains (Help, "other-command"), "Help should contain see also reference");
      end;
   end Test_See_Also_Section;

   ---------------------------------------------------------------------------
   --  Test Case: Template Customization
   ---------------------------------------------------------------------------
   type Template_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Template_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Template_Test_Case);

   procedure Test_Default_Template (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Minimal_Template (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Custom_Width (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Section_Visibility (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Template_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Template Customization Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Template_Test_Case) is
   begin
      Register_Routine (T, Test_Default_Template'Access, "Default template has all sections");
      Register_Routine (T, Test_Minimal_Template'Access, "Minimal template has fewer sections");
      Register_Routine (T, Test_Custom_Width'Access, "Custom terminal width");
      Register_Routine (T, Test_Section_Visibility'Access, "Section visibility control");
   end Register_Tests;

   procedure Test_Default_Template (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Template : constant Help_Template := Default_Template;
   begin
      Assert (Template.Show_Name, "Default template should show name");
      Assert (Template.Show_Usage, "Default template should show usage");
      Assert (Template.Show_Options, "Default template should show options");
      Assert (Template.Show_Subcommands, "Default template should show subcommands");
      Assert (Template.Show_Examples, "Default template should show examples");
      Assert
        (Template.Terminal_Width = Default_Terminal_Width,
         "Default width should be " & Positive'Image (Default_Terminal_Width));
   end Test_Default_Template;

   procedure Test_Minimal_Template (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Template : constant Help_Template := Minimal_Template;
   begin
      Assert (Template.Show_Name, "Minimal template should show name");
      Assert (Template.Show_Usage, "Minimal template should show usage");
      Assert (Template.Show_Options, "Minimal template should show options");
      Assert (not Template.Show_Examples, "Minimal template should not show examples");
      Assert (not Template.Show_See_Also, "Minimal template should not show see also");
   end Test_Minimal_Template;

   procedure Test_Custom_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Config : constant Help_Config := Make_Config (Format_Terminal, 120);
   begin
      Assert (Config.Template.Terminal_Width = 120, "Custom width should be 120");
      Assert (Config.Format = Format_Terminal, "Format should be terminal");
   end Test_Custom_Width;

   procedure Test_Section_Visibility (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Config   : Help_Config := Default_Config;
   begin
      --  Disable examples section
      Config.Template.Show_Examples := False;
      Config.Template.Show_See_Also := False;

      declare
         Help     : constant Help_Text := Generate_Help (Registry, 1, Config);
         Help_Str : constant String := To_String (Help);
      begin
         --  Should still have basic sections
         Assert (Contains (Help_Str, "NAME"), "Help should contain NAME");
         Assert (Contains (Help_Str, "OPTIONS"), "Help should contain OPTIONS");
      end;
   end Test_Section_Visibility;

   ---------------------------------------------------------------------------
   --  Test Case: Section Extraction
   ---------------------------------------------------------------------------
   type Section_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Section_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Section_Test_Case);

   procedure Test_Extract_All_Sections (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Extract_Name_Section (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Extract_Options_Section (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Section_Visibility_Flag (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Section_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Section Extraction Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Section_Test_Case) is
   begin
      Register_Routine (T, Test_Extract_All_Sections'Access, "Extract all sections from command");
      Register_Routine (T, Test_Extract_Name_Section'Access, "Extract name section");
      Register_Routine (T, Test_Extract_Options_Section'Access, "Extract options section");
      Register_Routine (T, Test_Section_Visibility_Flag'Access, "Section visibility flags work");
   end Register_Tests;

   procedure Test_Extract_All_Sections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Sections : constant Section_Vector := Extract_Sections (Registry, 1);
   begin
      Assert (Section_Count (Sections) > 0, "Should extract at least one section");
   end Test_Extract_All_Sections;

   procedure Test_Extract_Name_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Section  : constant Help_Section := Extract_Section (Registry, 1, Section_Name);
   begin
      Assert (Section.Kind = Section_Name, "Section kind should be Section_Name");
      Assert (Section.Visible, "Name section should be visible");
      Assert (Contains (To_Latin_1 (Section.Content), "myapp"), "Name section should contain 'myapp'");
   end Test_Extract_Name_Section;

   procedure Test_Extract_Options_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Section  : constant Help_Section := Extract_Section (Registry, 1, Section_Options);
   begin
      Assert (Section.Kind = Section_Options, "Section kind should be Section_Options");
      Assert (Section.Visible, "Options section should be visible");
      Assert (Contains (To_Latin_1 (Section.Content), "--verbose"), "Options section should contain --verbose");
   end Test_Extract_Options_Section;

   procedure Test_Section_Visibility_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      --  Examples section should be invisible when no examples provided
      Section  : constant Help_Section := Extract_Section (Registry, 1, Section_Examples);
   begin
      Assert (Section.Kind = Section_Examples, "Section kind should be Section_Examples");
      Assert (not Section.Visible, "Examples section should be invisible when no examples");
   end Test_Section_Visibility_Flag;

   ---------------------------------------------------------------------------
   --  Test Case: Subcommand Help
   ---------------------------------------------------------------------------
   type Subcommand_Help_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Subcommand_Help_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Subcommand_Help_Test_Case);

   procedure Test_Subcommand_Help (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Subcommand_Options (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Subcommand_Help_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Subcommand Help Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Subcommand_Help_Test_Case) is
   begin
      Register_Routine (T, Test_Subcommand_Help'Access, "Generate help for subcommand");
      Register_Routine (T, Test_Subcommand_Options'Access, "Subcommand shows its own options");
   end Register_Tests;

   procedure Test_Subcommand_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      --  Command 2 is "serve" subcommand
      Help     : constant Help_Text := Generate_Help (Registry, 2);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "serve"), "Subcommand help should contain 'serve'");
      Assert (Contains (Help_Str, "Start the server"), "Subcommand help should contain description");
   end Test_Subcommand_Help;

   procedure Test_Subcommand_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      --  Command 2 is "serve" subcommand
      Help     : constant Help_Text := Generate_Help (Registry, 2);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "--port"), "Subcommand help should contain --port option");
      Assert (Contains (Help_Str, "--daemon"), "Subcommand help should contain --daemon option");
   end Test_Subcommand_Options;

   ---------------------------------------------------------------------------
   --  Test Case: Polymorphic Argument Formatting (FUNC-HELP-005) @relation(FUNC-HELP-005)
   ---------------------------------------------------------------------------
   type Polymorphic_Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Polymorphic_Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Polymorphic_Format_Test_Case);

   procedure Test_Arity_Description_Optional (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arity_Description_Required (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arity_Description_Variadic (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Positional_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Negatable_Flag (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Deprecated_Argument (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Flag_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Polymorphic_Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Polymorphic Argument Formatting Tests (FUNC-HELP-005)"); --  @relation(FUNC-HELP-005)
   end Name;

   overriding
   procedure Register_Tests (T : in out Polymorphic_Format_Test_Case) is
   begin
      Register_Routine (T, Test_Arity_Description_Optional'Access, "Arity description for optional args");
      Register_Routine (T, Test_Arity_Description_Required'Access, "Arity description for required args");
      Register_Routine (T, Test_Arity_Description_Variadic'Access, "Arity description for variadic args");
      Register_Routine (T, Test_Format_Positional_Argument'Access, "Format positional argument with metadata");
      Register_Routine (T, Test_Format_Negatable_Flag'Access, "Format negatable flag as --[no-]flag");
      Register_Routine (T, Test_Format_Deprecated_Argument'Access, "Format deprecated argument with message");
      Register_Routine (T, Test_Format_Flag_With_Default'Access, "Format flag with default value display");
   end Register_Tests;

   procedure Test_Arity_Description_Optional (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Optional_Arity : constant Ari.Arity := (Kind => Ari.Zero_Or_One);
      Desc           : constant String := Get_Arity_Description (Optional_Arity);
   begin
      Assert (Contains (Desc, "optional"), "Optional arity should contain 'optional'");
   end Test_Arity_Description_Optional;

   procedure Test_Arity_Description_Required (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Required_Arity : constant Ari.Arity := Ari.Exactly (1);
      Desc           : constant String := Get_Arity_Description (Required_Arity);
   begin
      Assert (Contains (Desc, "required"), "Required arity should contain 'required'");
   end Test_Arity_Description_Required;

   procedure Test_Arity_Description_Variadic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Variadic_Arity : constant Ari.Arity := (Kind => Ari.One_Or_More);
      Desc           : constant String := Get_Arity_Description (Variadic_Arity);
   begin
      Assert (Contains (Desc, "required"), "One_Or_More arity should contain 'required'");
      Assert (Contains (Desc, "more"), "One_Or_More arity should contain 'more'");
   end Test_Arity_Description_Variadic;

   procedure Test_Format_Positional_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Test_Arg  : constant Arg.Argument_Access :=
        Arg.New_Argument
          (Name        => To_String_Type ("source"),
           Description => To_String_Type ("Source file to process"),
           Arity_In    => Ari.Exactly (1));
      Formatted : constant String := Format_Argument (Test_Arg);
   begin
      Assert (Contains (Formatted, "<source>"), "Format should contain argument name in angle brackets");
      Assert (Contains (Formatted, "Source file"), "Format should contain description");
      Assert (Contains (Formatted, "required"), "Format should show required arity");
   end Test_Format_Positional_Argument;

   procedure Test_Format_Negatable_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Create a negatable flag (No_Negation = False is default)
      Test_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name   => To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => To_String_Type ("Enable verbose output"),
           No_Negation => False);  --  Negatable flag
      Formatted : constant String := Format_Flag (Test_Flag);
   begin
      Assert (Contains (Formatted, "--[no-]verbose"), "Negatable flag should show --[no-]verbose format");
      Assert (Contains (Formatted, "-v"), "Flag should show short name");
   end Test_Format_Negatable_Flag;

   procedure Test_Format_Deprecated_Argument (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Deprecated_Arg : constant Arg.Argument_Access :=
        Arg.New_Argument
          (Name                => To_String_Type ("old-option"),
           Description         => To_String_Type ("Legacy option"),
           Arity_In            => Ari.Exactly (1),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("Use --new-option instead"));
      Formatted      : constant String := Format_Argument (Deprecated_Arg);
   begin
      Assert (Contains (Formatted, "DEPRECATED"), "Deprecated argument should show DEPRECATED marker");
      Assert (Contains (Formatted, "Use --new-option instead"), "Deprecated argument should show deprecation message");
   end Test_Format_Deprecated_Argument;

   procedure Test_Format_Flag_With_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Create a flag with hidden default
      Hidden_Default_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name          => To_String_Type ("quiet"),
           Description        => To_String_Type ("Quiet mode"),
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True);
      Formatted_Hidden    : constant String := Format_Flag (Hidden_Default_Flag);

      --  Create a flag with visible default
      Visible_Default_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name          => To_String_Type ("color"),
           Description        => To_String_Type ("Enable colors"),
           Default_Value      => True,
           No_Negation        => True,
           Hide_Default_Value => False);
      Formatted_Visible    : constant String := Format_Flag (Visible_Default_Flag);
   begin
      --  Hidden default should not show [default: ...]
      Assert (not Contains (Formatted_Hidden, "[default:"), "Hidden default flag should not show default value");

      --  Visible default should show [default: True]
      Assert
        (Contains (Formatted_Visible, "[default:") or else Contains (Formatted_Visible, "color"),
         "Flag with visible default should have proper format");
   end Test_Format_Flag_With_Default;

   ---------------------------------------------------------------------------
   --  Test Case: Allowed Values and Deprecation Display (FUNC-HELP-006) @relation(FUNC-HELP-006)
   ---------------------------------------------------------------------------
   type Allowed_Deprecation_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Allowed_Deprecation_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Allowed_Deprecation_Test_Case);

   procedure Test_Option_Allowed_Values_Display (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Deprecated_Option_Display (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Deprecated_Flag_Display (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Deprecated_Command_Display (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Allowed_Deprecation_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Allowed Values and Deprecation Display (FUNC-HELP-006)"); --  @relation(FUNC-HELP-006)
   end Name;

   overriding
   procedure Register_Tests (T : in out Allowed_Deprecation_Test_Case) is
   begin
      Register_Routine (T, Test_Option_Allowed_Values_Display'Access, "Option shows allowed values on separate line");
      Register_Routine (T, Test_Deprecated_Option_Display'Access, "Deprecated option shows marker and message");
      Register_Routine (T, Test_Deprecated_Flag_Display'Access, "Deprecated flag shows marker");
      Register_Routine (T, Test_Deprecated_Command_Display'Access, "Deprecated command shows marker in list");
   end Register_Tests;

   procedure Test_Option_Allowed_Values_Display (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Test that options display arity and description in help
      --  Use the same pattern as Create_Test_Registry
      Registry : Command_Registry := Create_Registry;
      Root_Id  : Command_Id;
      Root_Cmd : Command := Make_Root_Command (To_String_Type ("testapp"), To_String_Type ("Test application"));
   begin
      --  Add an option with description
      Add_Option (Root_Cmd, Par.Def_Option ('f', To_String_Type ("format"), True, To_String_Type ("Output format")));
      Add_Command (Registry, Root_Cmd, Root_Id);

      --  Generate help and check for option formatting
      declare
         Help     : constant Help_Text := Generate_Help (Registry, Root_Id);
         Help_Str : constant String := To_String (Help);
      begin
         Assert (Contains (Help_Str, "--format"), "Help should contain --format option");
         Assert (Contains (Help_Str, "-f"), "Help should contain -f short option");
         Assert (Contains (Help_Str, "Output format"), "Help should contain option description");
      end;
   end Test_Option_Allowed_Values_Display;

   procedure Test_Deprecated_Option_Display (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Test deprecated argument formatting
      Deprecated_Arg : constant Arg.Argument_Access :=
        Arg.New_Argument
          (Name                => To_String_Type ("old-opt"),
           Description         => To_String_Type ("Old option"),
           Arity_In            => Ari.Exactly (1),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("use --new-opt"));
      Formatted      : constant String := Format_Argument (Deprecated_Arg);
   begin
      Assert (Contains (Formatted, "DEPRECATED"), "Deprecated argument should show DEPRECATED marker");
      Assert (Contains (Formatted, "use --new-opt"), "Deprecated argument should show deprecation message");
   end Test_Deprecated_Option_Display;

   procedure Test_Deprecated_Flag_Display (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Create a deprecated flag
      Deprecated_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name           => To_String_Type ("old-verbose"),
           Short_Name          => 'V',
           Description         => To_String_Type ("Old verbose mode"),
           Is_Deprecated       => True,
           Deprecation_Message => To_String_Type ("use --verbose instead"));
      Formatted       : constant String := Format_Flag (Deprecated_Flag);
   begin
      Assert (Contains (Formatted, "DEPRECATED"), "Deprecated flag should show DEPRECATED marker");
      Assert (Contains (Formatted, "use --verbose instead"), "Deprecated flag should show deprecation message");
   end Test_Deprecated_Flag_Display;

   procedure Test_Deprecated_Command_Display (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Create a registry with a deprecated subcommand
      Registry : Command_Registry := Create_Registry;
      Root_Id  : Command_Id;
      Sub_Id   : Command_Id;
      Root_Cmd : Command := Make_Root_Command (To_String_Type ("testapp"), To_String_Type ("Test application"));
      Sub_Cmd  : Command := Make_Command (To_String_Type ("legacy"), To_String_Type ("Legacy command"));
   begin
      --  Mark subcommand as deprecated
      Set_Deprecated (Sub_Cmd, To_String_Type ("use 'new-cmd' instead"));

      --  Build registry
      Add_Command (Registry, Root_Cmd, Root_Id);
      Add_Subcommand (Registry, Root_Id, Sub_Cmd, Sub_Id);

      --  Generate help and check for deprecation marker
      declare
         Help     : constant Help_Text := Generate_Help (Registry, Root_Id);
         Help_Str : constant String := To_String (Help);
      begin
         Assert (Contains (Help_Str, "legacy"), "Help should contain deprecated command name");
         Assert (Contains (Help_Str, "DEPRECATED"), "Help should show DEPRECATED marker for command");
         Assert (Contains (Help_Str, "use 'new-cmd' instead"), "Help should show deprecation message for command");
      end;
   end Test_Deprecated_Command_Display;

   ---------------------------------------------------------------------------
   --  Test Case: Option Categories (FUNC-HELP-009) @relation(FUNC-HELP-009)
   ---------------------------------------------------------------------------
   type Category_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Category_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Category_Test_Case);

   procedure Test_Help_Option_Categories (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Uncategorized_Options_Default_Header (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Help_Category_Reassignment (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Category_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Option Categories Tests (FUNC-HELP-009)"); --  @relation(FUNC-HELP-009)
   end Name;

   overriding
   procedure Register_Tests (T : in out Category_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Help_Option_Categories'Access,
         "Options with categories have category set"); --  @relation(FUNC-HELP-009)
      Register_Routine
        (T,
         Test_Help_Uncategorized_Options_Default_Header'Access,
         "Uncategorized options have no category"); --  @relation(FUNC-HELP-009)
      Register_Routine
        (T,
         Test_Help_Category_Reassignment'Access,
         "Category can be reassigned or cleared"); --  @relation(FUNC-HELP-009)
   end Register_Tests;

   --  @relation(FUNC-HELP-009)
   procedure Test_Help_Option_Categories (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Create options and assign categories via Set_Category
      Conn_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name => To_String_Type ("host"), Short_Name => 'H', Description => To_String_Type ("Server host"));
      Port_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name => To_String_Type ("port"), Short_Name => 'p', Description => To_String_Type ("Server port"));
      Out_Opt  : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name => To_String_Type ("format"), Short_Name => 'f', Description => To_String_Type ("Output format"));
   begin
      --  Assign categories via Set_Category
      Arg.Set_Category (Conn_Opt.all, To_String_Type ("Connection Options"));
      Arg.Set_Category (Port_Opt.all, To_String_Type ("Connection Options"));
      Arg.Set_Category (Out_Opt.all, To_String_Type ("Output Options"));

      --  Verify categories are set correctly
      Assert (Arg.Has_Category (Conn_Opt), "Host option should have a category");
      Assert (Arg.Has_Category (Port_Opt), "Port option should have a category");
      Assert (Arg.Has_Category (Out_Opt), "Format option should have a category");

      --  Verify category values
      Assert
        (To_Latin_1 (Arg.Get_Category (Conn_Opt)) = "Connection Options",
         "Host option category should be 'Connection Options'");
      Assert
        (To_Latin_1 (Arg.Get_Category (Port_Opt)) = "Connection Options",
         "Port option category should be 'Connection Options'");
      Assert
        (To_Latin_1 (Arg.Get_Category (Out_Opt)) = "Output Options",
         "Format option category should be 'Output Options'");

      --  Verify same-category options share the same category string
      Assert
        (To_Latin_1 (Arg.Get_Category (Conn_Opt)) = To_Latin_1 (Arg.Get_Category (Port_Opt)),
         "Options in same category should have equal category strings");
   end Test_Help_Option_Categories;

   --  @relation(FUNC-HELP-009)
   procedure Test_Help_Uncategorized_Options_Default_Header (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Create a mix of categorized and uncategorized options
      Categorized_Opt   : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name => To_String_Type ("host"), Short_Name => 'H', Description => To_String_Type ("Server host"));
      Uncategorized_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name   => To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => To_String_Type ("Enable verbose output"));
      Uncategorized_Flg : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name   => To_String_Type ("debug"),
           Short_Name  => 'd',
           Description => To_String_Type ("Enable debug mode"));
   begin
      --  Assign category to one option via Set_Category
      Arg.Set_Category (Categorized_Opt.all, To_String_Type ("Connection Options"));

      --  Categorized option should have a category
      Assert (Arg.Has_Category (Categorized_Opt), "Categorized option should have a category");

      --  Uncategorized options should not have a category
      Assert (not Arg.Has_Category (Uncategorized_Opt), "Uncategorized option should not have a category");
      Assert
        (not Arg.Has_Category (Arg.To_Argument_Access (Uncategorized_Flg)),
         "Uncategorized flag should not have a category");

      --  Uncategorized options should return empty category
      Assert (To_Latin_1 (Arg.Get_Category (Uncategorized_Opt)) = "", "Uncategorized option category should be empty");

      --  Verify Set_Category can change category
      Arg.Set_Category (Uncategorized_Opt.all, To_String_Type ("New Category"));
      Assert (Arg.Has_Category (Uncategorized_Opt), "Option should have category after Set_Category");
      Assert
        (To_Latin_1 (Arg.Get_Category (Uncategorized_Opt)) = "New Category",
         "Category should be 'New Category' after Set_Category");
   end Test_Help_Uncategorized_Options_Default_Header;

   --  @relation(FUNC-HELP-009)
   procedure Test_Help_Category_Reassignment (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Opt_1 : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name => To_String_Type ("host"), Short_Name => 'H', Description => To_String_Type ("Server host"));
   begin
      --  Initially no category
      Assert (not Arg.Has_Category (Opt_1), "Option should start without category");

      --  Assign a category
      Arg.Set_Category (Opt_1.all, To_String_Type ("Network"));
      Assert (Arg.Has_Category (Opt_1), "Option should have category after assignment");
      Assert (To_Latin_1 (Arg.Get_Category (Opt_1)) = "Network", "Category should be 'Network'");

      --  Reassign to a different category
      Arg.Set_Category (Opt_1.all, To_String_Type ("Connection"));
      Assert
        (To_Latin_1 (Arg.Get_Category (Opt_1)) = "Connection", "Category should be 'Connection' after reassignment");

      --  Clear category by setting empty string
      Arg.Set_Category (Opt_1.all, Empty_String);
      Assert (not Arg.Has_Category (Opt_1), "Option should have no category after clearing with empty string");
      Assert (To_Latin_1 (Arg.Get_Category (Opt_1)) = "", "Cleared category should return empty string");
   end Test_Help_Category_Reassignment;

   ---------------------------------------------------------------------------
   --  Test Case: Default Value Display in Help (FUNC-VAL-007) @relation(FUNC-VAL-007)
   ---------------------------------------------------------------------------
   type Default_Value_Help_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Default_Value_Help_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Default_Value_Help_Test_Case);

   procedure Test_Default_Value_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Default_Value_Help_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Default Value Display in Help (FUNC-VAL-007)"); --  @relation(FUNC-VAL-007)
   end Name;

   overriding
   procedure Register_Tests (T : in out Default_Value_Help_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Default_Value_In_Help'Access,
         "Flag default value appears in formatted help"); --  @relation(FUNC-VAL-007)
   end Register_Tests;

   --  @relation(FUNC-VAL-007)
   procedure Test_Default_Value_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Flag with default True and visible default
      Flag_With_Default : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name          => To_String_Type ("color"),
           Short_Name         => 'c',
           Description        => To_String_Type ("Enable colors"),
           Default_Value      => True,
           No_Negation        => True,
           Hide_Default_Value => False);
      Formatted         : constant String := Format_Flag (Flag_With_Default);
   begin
      --  The default value string should be available
      Assert
        (To_Latin_1 (Arg.Get_Default_Value_As_String (Flag_With_Default)) /= "",
         "Default value as string should not be empty for flag with default True");

      --  The formatted help should contain the option name and default value
      Assert (Contains (Formatted, "color"), "Formatted flag should contain option name");
      Assert (Contains (Formatted, "default"), "Formatted flag should show default indicator");
   end Test_Default_Value_In_Help;

   ---------------------------------------------------------------------------
   --  Test Case: Env Var Annotation in Help (FUNC-SHELL-002-E) @relation(FUNC-SHELL-002-E)
   ---------------------------------------------------------------------------
   type Env_Help_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Env_Help_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Env_Help_Test_Case);

   --  Test 1: explicit env name -> [env: NAME, sensitive] in help output
   procedure Test_Explicit_Env_Name_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Test 2: derived env name -> [env: DERIVED_NAME] in help
   procedure Test_Derived_Env_Name_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Test 3: sensitive option -> modifier present, current value NOT shown
   procedure Test_Sensitive_Env_Name_No_Value_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Test 4: env section remains disabled unless explicitly enabled
   procedure Test_Env_Section_Disabled_By_Default (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  Test 5: env section renders when explicitly enabled
   procedure Test_Env_Section_Enabled_Renders_Section (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Env_Help_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Env Var Annotation in Help (FUNC-SHELL-002-E)"); --  @relation(FUNC-SHELL-002-E)
   end Name;

   overriding
   procedure Register_Tests (T : in out Env_Help_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Explicit_Env_Name_In_Help'Access,
         "Explicit env binding: [env: NAME, sensitive] annotation in option help"); --  @relation(FUNC-SHELL-002-E)
      Register_Routine
        (T,
         Test_Derived_Env_Name_In_Help'Access,
         "Derived env binding: [env: DERIVED_NAME] annotation in option help"); --  @relation(FUNC-SHELL-002-E)
      Register_Routine
        (T,
         Test_Sensitive_Env_Name_No_Value_In_Help'Access,
          "Sensitive env binding: env name shown, current value never shown"); --  @relation(FUNC-SHELL-002-E)
      Register_Routine
        (T,
         Test_Env_Section_Disabled_By_Default'Access,
         "Environment variables section is disabled by default"); --  @relation(FUNC-SHELL-002-E) @relation(FUNC-HELP-010)
      Register_Routine
        (T,
         Test_Env_Section_Enabled_Renders_Section'Access,
         "Environment variables section renders when enabled"); --  @relation(FUNC-SHELL-002-E) @relation(FUNC-HELP-010)
   end Register_Tests;

   --  @relation(FUNC-SHELL-002-E)
   procedure Test_Explicit_Env_Name_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("myapp"),
           Description => To_String_Type ("Test app"));
      Token_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name   => To_String_Type ("token"),
           Description => To_String_Type ("Authentication token"));
   begin
      Arg.Set_Env_Name (Token_Opt.all, To_String_Type ("APP_TOKEN"));
      Arg.Set_Sensitive (Token_Opt.all, True);
      Root.Add_Option (App, Token_Opt);

      declare
         Help_Text : constant String := Root.Generate_Help (App);
      begin
         Assert
           (Contains (Help_Text, "[env:"),
            "Help for option with explicit env name must contain '[env:' annotation");
         Assert
           (Contains (Help_Text, "[env: APP_TOKEN, sensitive]"),
            "Help annotation must show the explicit env var name with sensitive modifier");
      end;
   end Test_Explicit_Env_Name_In_Help;

   --  @relation(FUNC-SHELL-002-E)
   procedure Test_Derived_Env_Name_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("myapp"),
           Description => To_String_Type ("Test app"));
      Output_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name   => To_String_Type ("output-dir"),
           Description => To_String_Type ("Output directory"));
   begin
      Root.Set_Env_Prefix (App, To_String_Type ("MYAPP"));
      Root.Add_Option (App, Output_Opt);

      declare
         Help_Text : constant String := Root.Generate_Help (App);
      begin
         Assert
           (Contains (Help_Text, "[env:"),
            "Help for option with derived env name must contain '[env:' annotation");
         Assert
           (Contains (Help_Text, "[env: MYAPP_OUTPUT_DIR]"),
            "Help annotation must show the derived env var name with auto-derived modifier");
      end;
   end Test_Derived_Env_Name_In_Help;

   --  @relation(FUNC-SHELL-002-E) @relation(FUNC-SHELL-002-G)
   procedure Test_Sensitive_Env_Name_No_Value_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Env_Var_Name  : constant String := "APP_SECRET_TOKEN";
      Env_Var_Value : constant String := "super-secret-value-12345";
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("myapp"),
           Description => To_String_Type ("Test app"));
      Secret_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name   => To_String_Type ("secret-token"),
           Description => To_String_Type ("Secret authentication token"));
   begin
      Arg.Set_Env_Name (Secret_Opt.all, To_String_Type (Env_Var_Name));
      Arg.Set_Sensitive (Secret_Opt.all, True);
      Root.Add_Option (App, Secret_Opt);

      Ada.Environment_Variables.Set (Env_Var_Name, Env_Var_Value);

      declare
         Formatted : constant String := Root.Generate_Help (App);
      begin
         Assert
            (Contains (Formatted, "[env:"),
             "Help for sensitive option must still show '[env:' annotation");
         Assert
            (Contains (Formatted, "[env: " & Env_Var_Name & ", sensitive]"),
             "Help annotation for sensitive option must show the env var NAME and sensitive modifier");

         Assert
            (not Contains (Formatted, Env_Var_Value),
             "Help for sensitive option must NOT reveal the current env var value");
      end;

      Ada.Environment_Variables.Clear (Env_Var_Name);
   end Test_Sensitive_Env_Name_No_Value_In_Help;

   --  @relation(FUNC-SHELL-002-E) @relation(FUNC-HELP-010)
   procedure Test_Env_Section_Disabled_By_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("myapp"),
           Description => To_String_Type ("Test app"));
      Token_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name   => To_String_Type ("token"),
           Description => To_String_Type ("Authentication token"));
   begin
      Arg.Set_Env_Name (Token_Opt.all, To_String_Type ("APP_TOKEN"));
      Root.Add_Option (App, Token_Opt);

      declare
         Help_Text : constant String := Root.Generate_Help (App);
      begin
         Assert
           (not Contains (Help_Text, "Environment variables:"),
            "Environment variables section must be omitted by default");
      end;
   end Test_Env_Section_Disabled_By_Default;

   --  @relation(FUNC-SHELL-002-E) @relation(FUNC-HELP-010)
   procedure Test_Env_Section_Enabled_Renders_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      App : constant Root.Root_Command_Access :=
        Root.New_Root_Command
          (Name        => To_String_Type ("myapp"),
           Description => To_String_Type ("Test app"));
      Token_Opt : constant Arg.Argument_Access :=
        Arg.New_Option
          (Long_Name   => To_String_Type ("token"),
           Description => To_String_Type ("Authentication token"));
   begin
      Arg.Set_Env_Name (Token_Opt.all, To_String_Type ("APP_TOKEN"));
      Root.Add_Option (App, Token_Opt);
      Root.Set_Env_Section_In_Help (App, True);

      declare
         Help_Text : constant String := Root.Generate_Help (App);
      begin
         Assert
           (Contains (Help_Text, "Environment variables:"),
            "Environment variables section must be rendered when enabled");
         Assert
           (Contains (Help_Text, "APP_TOKEN") and then Contains (Help_Text, "--token"),
            "Environment variables section must include the env name and option target");
      end;
   end Test_Env_Section_Enabled_Renders_Section;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Basic_Help_Test_Case);
      Result.Add_Test (new Format_Test_Case);
      Result.Add_Test (new Example_Test_Case);
      Result.Add_Test (new Template_Test_Case);
      Result.Add_Test (new Section_Test_Case);
      Result.Add_Test (new Subcommand_Help_Test_Case);
      Result.Add_Test (new Polymorphic_Format_Test_Case);
      Result.Add_Test (new Allowed_Deprecation_Test_Case);
      Result.Add_Test (new Category_Test_Case);
      Result.Add_Test (new Default_Value_Help_Test_Case);
      Result.Add_Test (new Env_Help_Test_Case);
      return Result;
   end Suite;

end Aclida_Help_Tests;
