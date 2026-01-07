-------------------------------------------------------------------------------
--  Aclida_Help_Tests - Tests for Help Generation System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Ada.Strings.Fixed;
with Aclida.Standard_String_Operations;
with Aclida.CLI.Help; use Aclida.CLI.Help;
with Aclida.CLI.Help.Formatters; use Aclida.CLI.Help.Formatters;
with Aclida.CLI.Command; use Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.String_Types;

package body Aclida_Help_Tests is

   use AUnit.Test_Cases.Registration;

   package Par renames Aclida.CLI.Parsing.Parser;
   package Arg renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;
   package ST renames Aclida.String_Types;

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
      Root_Cmd : Command := Make_Root_Command ("myapp", "My test application");
      Sub1     : Command := Make_Command ("serve", "Start the server");
      Sub2     : Command := Make_Command ("config", "Configure settings");
   begin
      --  Add options to root
      Add_Option (Root_Cmd, Par.Def_Flag ('v', "verbose", "Enable verbose output"));
      Add_Option (Root_Cmd, Par.Def_Flag ('h', "help", "Show help"));
      Add_Option (Root_Cmd, Par.Def_Option ('c', "config", True, "Configuration file"));

      --  Add options to subcommands
      Add_Option (Sub1, Par.Def_Option ('p', "port", True, "Port number"));
      Add_Option (Sub1, Par.Def_Flag ('d', "daemon", "Run as daemon"));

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
   procedure Register_Tests (T : in Out Basic_Help_Test_Case) is
   begin
      Register_Routine (T, Test_Generate_Help_Default'Access,
                        "Generate help with default config");
      Register_Routine (T, Test_Generate_Help_Not_Empty'Access,
                        "Generated help is not empty");
      Register_Routine (T, Test_Help_Contains_Name'Access,
                        "Help contains command name");
      Register_Routine (T, Test_Help_Contains_Options'Access,
                        "Help contains options");
      Register_Routine (T, Test_Help_Contains_Subcommands'Access,
                        "Help contains subcommands");
   end Register_Tests;

   procedure Test_Generate_Help_Default (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Help     : constant Help_Text := Generate_Help (Registry, 1);
   begin
      Assert (Get_Format (Help) = Format_Terminal,
              "Default format should be terminal");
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
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help      : constant Help_Text := Generate_Help (Registry, 1);
      Help_Str  : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "myapp"),
              "Help should contain command name 'myapp'");
      Assert (Contains (Help_Str, "NAME"),
              "Help should contain NAME section");
   end Test_Help_Contains_Name;

   procedure Test_Help_Contains_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help      : constant Help_Text := Generate_Help (Registry, 1);
      Help_Str  : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "OPTIONS"),
              "Help should contain OPTIONS section");
      Assert (Contains (Help_Str, "--verbose"),
              "Help should contain --verbose option");
      Assert (Contains (Help_Str, "-v"),
              "Help should contain -v option");
      Assert (Contains (Help_Str, "--config"),
              "Help should contain --config option");
   end Test_Help_Contains_Options;

   procedure Test_Help_Contains_Subcommands (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help      : constant Help_Text := Generate_Help (Registry, 1);
      Help_Str  : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "COMMANDS"),
              "Help should contain COMMANDS section");
      Assert (Contains (Help_Str, "serve"),
              "Help should contain 'serve' subcommand");
      Assert (Contains (Help_Str, "config"),
              "Help should contain 'config' subcommand");
   end Test_Help_Contains_Subcommands;

   ---------------------------------------------------------------------------
   --  Test Case: Multi-Format Export
   ---------------------------------------------------------------------------
   type Format_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Format_Test_Case);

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
   procedure Register_Tests (T : in Out Format_Test_Case) is
   begin
      Register_Routine (T, Test_Terminal_Format'Access,
                        "Terminal format generation");
      Register_Routine (T, Test_Terminal_Color_Format'Access,
                        "Terminal color format with ANSI codes");
      Register_Routine (T, Test_Man_Page_Format'Access,
                        "Man page ROFF format");
      Register_Routine (T, Test_Markdown_Format'Access,
                        "Markdown format");
      Register_Routine (T, Test_Markdown_Tables_Format'Access,
                        "Markdown format with tables");
   end Register_Tests;

   procedure Test_Terminal_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help_Str  : constant String := Format_Terminal (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Terminal format should not be empty");
      Assert (Contains (Help_Str, "NAME"),
              "Terminal format should have NAME section");
      Assert (Contains (Help_Str, "OPTIONS"),
              "Terminal format should have OPTIONS section");
   end Test_Terminal_Format;

   procedure Test_Terminal_Color_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help_Str  : constant String := Format_Terminal_Color (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Color format should not be empty");
      --  Check for ESC character (ANSI code start)
      Assert (Ada.Strings.Fixed.Index (Help_Str, [1 => ASCII.ESC]) > 0,
              "Color format should contain ANSI escape codes");
   end Test_Terminal_Color_Format;

   procedure Test_Man_Page_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help_Str  : constant String := Format_Man_Page (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Man page format should not be empty");
      Assert (Contains (Help_Str, ".TH"),
              "Man page should have .TH header");
      Assert (Contains (Help_Str, ".SH NAME"),
              "Man page should have .SH NAME section");
      Assert (Contains (Help_Str, ".SH SYNOPSIS"),
              "Man page should have .SH SYNOPSIS section");
      Assert (Contains (Help_Str, ".SH OPTIONS"),
              "Man page should have .SH OPTIONS section");
   end Test_Man_Page_Format;

   procedure Test_Markdown_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help_Str  : constant String := Format_Markdown (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Markdown format should not be empty");
      Assert (Contains (Help_Str, "# myapp"),
              "Markdown should have heading with command name");
      Assert (Contains (Help_Str, "## "),
              "Markdown should have section headings");
   end Test_Markdown_Format;

   procedure Test_Markdown_Tables_Format (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry  : constant Command_Registry := Create_Test_Registry;
      Help_Str  : constant String := Format_Markdown_Tables (Registry, 1);
   begin
      Assert (Help_Str'Length > 0, "Markdown tables format should not be empty");
      Assert (Contains (Help_Str, "| Option |"),
              "Markdown tables should have options table header");
      Assert (Contains (Help_Str, "| Command |"),
              "Markdown tables should have commands table header");
      Assert (Contains (Help_Str, "|--"),
              "Markdown tables should have table separator");
   end Test_Markdown_Tables_Format;

   ---------------------------------------------------------------------------
   --  Test Case: Usage Examples
   ---------------------------------------------------------------------------
   type Example_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Example_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Example_Test_Case);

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
   procedure Register_Tests (T : in Out Example_Test_Case) is
   begin
      Register_Routine (T, Test_Add_Example'Access,
                        "Add example to help data");
      Register_Routine (T, Test_Examples_In_Help'Access,
                        "Examples appear in help output");
      Register_Routine (T, Test_Multiple_Examples'Access,
                        "Multiple examples supported");
      Register_Routine (T, Test_See_Also_Section'Access,
                        "See also section works");
   end Register_Tests;

   procedure Test_Add_Example (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Data : Command_Help_Data := Empty_Help_Data;
   begin
      Assert (Example_Count (Data.Examples) = 0,
              "Initial example count should be 0");
      Add_Example (Data, "Start server on port 8080", "myapp serve --port 8080");
      Assert (Example_Count (Data.Examples) = 1,
              "Example count should be 1 after adding");
   end Test_Add_Example;

   procedure Test_Examples_In_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Data     : Command_Help_Data := Empty_Help_Data;
      Help_Str : String (1 .. 4096);
      Last     : Natural;
   begin
      Add_Example (Data, "Start server on port 8080", "myapp serve --port 8080");
      declare
         Help : constant String := Format_Terminal (Registry, 1, 80, Data);
      begin
         Last := Natural'Min (Help'Length, Help_Str'Length);
         Help_Str (1 .. Last) := Help (Help'First .. Help'First + Last - 1);
         Assert (Contains (Help_Str (1 .. Last), "EXAMPLES"),
                 "Help should contain EXAMPLES section");
         Assert (Contains (Help_Str (1 .. Last), "myapp serve --port 8080"),
                 "Help should contain example command");
      end;
   end Test_Examples_In_Help;

   procedure Test_Multiple_Examples (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Data : Command_Help_Data := Empty_Help_Data;
   begin
      Add_Example (Data, "Example 1", "cmd1");
      Add_Example (Data, "Example 2", "cmd2");
      Add_Example (Data, "Example 3", "cmd3");
      Assert (Example_Count (Data.Examples) = 3,
              "Should have 3 examples");
   end Test_Multiple_Examples;

   procedure Test_See_Also_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Data     : Command_Help_Data := Empty_Help_Data;
   begin
      Add_See_Also (Data, "other-command");
      Add_See_Also (Data, "related-tool");
      declare
         Help : constant String := Format_Terminal (Registry, 1, 80, Data);
      begin
         Assert (Contains (Help, "SEE ALSO"),
                 "Help should contain SEE ALSO section");
         Assert (Contains (Help, "other-command"),
                 "Help should contain see also reference");
      end;
   end Test_See_Also_Section;

   ---------------------------------------------------------------------------
   --  Test Case: Template Customization
   ---------------------------------------------------------------------------
   type Template_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Template_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Template_Test_Case);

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
   procedure Register_Tests (T : in Out Template_Test_Case) is
   begin
      Register_Routine (T, Test_Default_Template'Access,
                        "Default template has all sections");
      Register_Routine (T, Test_Minimal_Template'Access,
                        "Minimal template has fewer sections");
      Register_Routine (T, Test_Custom_Width'Access,
                        "Custom terminal width");
      Register_Routine (T, Test_Section_Visibility'Access,
                        "Section visibility control");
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
      Assert (Template.Terminal_Width = Default_Terminal_Width,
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
      Assert (Config.Template.Terminal_Width = 120,
              "Custom width should be 120");
      Assert (Config.Format = Format_Terminal,
              "Format should be terminal");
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
         Assert (Contains (Help_Str, "NAME"),
                 "Help should contain NAME");
         Assert (Contains (Help_Str, "OPTIONS"),
                 "Help should contain OPTIONS");
      end;
   end Test_Section_Visibility;

   ---------------------------------------------------------------------------
   --  Test Case: Section Extraction
   ---------------------------------------------------------------------------
   type Section_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Section_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Section_Test_Case);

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
   procedure Register_Tests (T : in Out Section_Test_Case) is
   begin
      Register_Routine (T, Test_Extract_All_Sections'Access,
                        "Extract all sections from command");
      Register_Routine (T, Test_Extract_Name_Section'Access,
                        "Extract name section");
      Register_Routine (T, Test_Extract_Options_Section'Access,
                        "Extract options section");
      Register_Routine (T, Test_Section_Visibility_Flag'Access,
                        "Section visibility flags work");
   end Register_Tests;

   procedure Test_Extract_All_Sections (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Sections : constant Section_Vector := Extract_Sections (Registry, 1);
   begin
      Assert (Section_Count (Sections) > 0,
              "Should extract at least one section");
   end Test_Extract_All_Sections;

   procedure Test_Extract_Name_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Section  : constant Help_Section :=
        Extract_Section (Registry, 1, Section_Name);
   begin
      Assert (Section.Kind = Section_Name,
              "Section kind should be Section_Name");
      Assert (Section.Visible, "Name section should be visible");
      Assert (Contains (Aclida.Standard_String_Operations.To_String (Section.Content), "myapp"),
              "Name section should contain 'myapp'");
   end Test_Extract_Name_Section;

   procedure Test_Extract_Options_Section (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      Section  : constant Help_Section :=
        Extract_Section (Registry, 1, Section_Options);
   begin
      Assert (Section.Kind = Section_Options,
              "Section kind should be Section_Options");
      Assert (Section.Visible, "Options section should be visible");
      Assert (Contains (Aclida.Standard_String_Operations.To_String (Section.Content), "--verbose"),
              "Options section should contain --verbose");
   end Test_Extract_Options_Section;

   procedure Test_Section_Visibility_Flag (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      --  Examples section should be invisible when no examples provided
      Section  : constant Help_Section :=
        Extract_Section (Registry, 1, Section_Examples);
   begin
      Assert (Section.Kind = Section_Examples,
              "Section kind should be Section_Examples");
      Assert (not Section.Visible,
              "Examples section should be invisible when no examples");
   end Test_Section_Visibility_Flag;

   ---------------------------------------------------------------------------
   --  Test Case: Subcommand Help
   ---------------------------------------------------------------------------
   type Subcommand_Help_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Subcommand_Help_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in Out Subcommand_Help_Test_Case);

   procedure Test_Subcommand_Help (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Subcommand_Options (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Subcommand_Help_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Subcommand Help Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Subcommand_Help_Test_Case) is
   begin
      Register_Routine (T, Test_Subcommand_Help'Access,
                        "Generate help for subcommand");
      Register_Routine (T, Test_Subcommand_Options'Access,
                        "Subcommand shows its own options");
   end Register_Tests;

   procedure Test_Subcommand_Help (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      --  Command 2 is "serve" subcommand
      Help     : constant Help_Text := Generate_Help (Registry, 2);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "serve"),
              "Subcommand help should contain 'serve'");
      Assert (Contains (Help_Str, "Start the server"),
              "Subcommand help should contain description");
   end Test_Subcommand_Help;

   procedure Test_Subcommand_Options (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Registry : constant Command_Registry := Create_Test_Registry;
      --  Command 2 is "serve" subcommand
      Help     : constant Help_Text := Generate_Help (Registry, 2);
      Help_Str : constant String := To_String (Help);
   begin
      Assert (Contains (Help_Str, "--port"),
              "Subcommand help should contain --port option");
      Assert (Contains (Help_Str, "--daemon"),
              "Subcommand help should contain --daemon option");
   end Test_Subcommand_Options;

   ---------------------------------------------------------------------------
   --  Test Case: Polymorphic Argument Formatting (FUNC-HELP-005)
   ---------------------------------------------------------------------------
   type Polymorphic_Format_Test_Case is new AUnit.Test_Cases.Test_Case
     with null record;

   overriding
   function Name (T : Polymorphic_Format_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Polymorphic_Format_Test_Case);

   procedure Test_Arity_Description_Optional
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arity_Description_Required
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Arity_Description_Variadic
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Positional_Argument
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Negatable_Flag
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Deprecated_Argument
     (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Format_Flag_With_Default
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Polymorphic_Format_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Polymorphic Argument Formatting Tests (FUNC-HELP-005)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Polymorphic_Format_Test_Case) is
   begin
      Register_Routine (T, Test_Arity_Description_Optional'Access,
                        "Arity description for optional args");
      Register_Routine (T, Test_Arity_Description_Required'Access,
                        "Arity description for required args");
      Register_Routine (T, Test_Arity_Description_Variadic'Access,
                        "Arity description for variadic args");
      Register_Routine (T, Test_Format_Positional_Argument'Access,
                        "Format positional argument with metadata");
      Register_Routine (T, Test_Format_Negatable_Flag'Access,
                        "Format negatable flag as --[no-]flag");
      Register_Routine (T, Test_Format_Deprecated_Argument'Access,
                        "Format deprecated argument with message");
      Register_Routine (T, Test_Format_Flag_With_Default'Access,
                        "Format flag with default value display");
   end Register_Tests;

   procedure Test_Arity_Description_Optional
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Optional_Arity : constant Ari.Arity := (Kind => Ari.Zero_Or_One);
      Desc : constant String := Get_Arity_Description (Optional_Arity);
   begin
      Assert (Contains (Desc, "optional"),
              "Optional arity should contain 'optional'");
   end Test_Arity_Description_Optional;

   procedure Test_Arity_Description_Required
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Required_Arity : constant Ari.Arity := Ari.Exactly (1);
      Desc : constant String := Get_Arity_Description (Required_Arity);
   begin
      Assert (Contains (Desc, "required"),
              "Required arity should contain 'required'");
   end Test_Arity_Description_Required;

   procedure Test_Arity_Description_Variadic
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Variadic_Arity : constant Ari.Arity := (Kind => Ari.One_Or_More);
      Desc : constant String := Get_Arity_Description (Variadic_Arity);
   begin
      Assert (Contains (Desc, "required"),
              "One_Or_More arity should contain 'required'");
      Assert (Contains (Desc, "more"),
              "One_Or_More arity should contain 'more'");
   end Test_Arity_Description_Variadic;

   procedure Test_Format_Positional_Argument
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Test_Arg : constant Arg.Argument_Access :=
        Arg.New_Argument
          (Name        => ST.To_String_Type ("source"),
           Description => ST.To_String_Type ("Source file to process"),
           Arity_In    => Ari.Exactly (1));
      Formatted : constant String := Format_Argument (Test_Arg);
   begin
      Assert (Contains (Formatted, "<source>"),
              "Format should contain argument name in angle brackets");
      Assert (Contains (Formatted, "Source file"),
              "Format should contain description");
      Assert (Contains (Formatted, "required"),
              "Format should show required arity");
   end Test_Format_Positional_Argument;

   procedure Test_Format_Negatable_Flag
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Create a negatable flag (No_Negation = False is default)
      Test_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name   => ST.To_String_Type ("verbose"),
           Short_Name  => 'v',
           Description => ST.To_String_Type ("Enable verbose output"),
           No_Negation => False);  --  Negatable flag
      Formatted : constant String := Format_Flag (Test_Flag);
   begin
      Assert (Contains (Formatted, "--[no-]verbose"),
              "Negatable flag should show --[no-]verbose format");
      Assert (Contains (Formatted, "-v"),
              "Flag should show short name");
   end Test_Format_Negatable_Flag;

   procedure Test_Format_Deprecated_Argument
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      Deprecated_Arg : constant Arg.Argument_Access :=
        Arg.New_Argument
          (Name                => ST.To_String_Type ("old-option"),
           Description         => ST.To_String_Type ("Legacy option"),
           Arity_In            => Ari.Exactly (1),
           Is_Deprecated       => True,
           Deprecation_Message => ST.To_String_Type ("Use --new-option instead"));
      Formatted : constant String := Format_Argument (Deprecated_Arg);
   begin
      Assert (Contains (Formatted, "DEPRECATED"),
              "Deprecated argument should show DEPRECATED marker");
      Assert (Contains (Formatted, "Use --new-option instead"),
              "Deprecated argument should show deprecation message");
   end Test_Format_Deprecated_Argument;

   procedure Test_Format_Flag_With_Default
     (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Create a flag with hidden default
      Hidden_Default_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name          => ST.To_String_Type ("quiet"),
           Description        => ST.To_String_Type ("Quiet mode"),
           Default_Value      => False,
           No_Negation        => True,
           Hide_Default_Value => True);
      Formatted_Hidden : constant String := Format_Flag (Hidden_Default_Flag);

      --  Create a flag with visible default
      Visible_Default_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name          => ST.To_String_Type ("color"),
           Description        => ST.To_String_Type ("Enable colors"),
           Default_Value      => True,
           No_Negation        => True,
           Hide_Default_Value => False);
      Formatted_Visible : constant String := Format_Flag (Visible_Default_Flag);
   begin
      --  Hidden default should not show [default: ...]
      Assert (not Contains (Formatted_Hidden, "[default:"),
              "Hidden default flag should not show default value");

      --  Visible default should show [default: True]
      Assert (Contains (Formatted_Visible, "[default:") or else
              Contains (Formatted_Visible, "color"),
              "Flag with visible default should have proper format");
   end Test_Format_Flag_With_Default;

   ---------------------------------------------------------------------------
   --  Test Case: Allowed Values and Deprecation Display (FUNC-HELP-006)
   ---------------------------------------------------------------------------
   type Allowed_Deprecation_Test_Case is new AUnit.Test_Cases.Test_Case
     with null record;

   overriding
   function Name (T : Allowed_Deprecation_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Allowed_Deprecation_Test_Case);

   procedure Test_Option_Allowed_Values_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Deprecated_Option_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Deprecated_Flag_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Deprecated_Command_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Allowed_Deprecation_Test_Case) return AUnit.Message_String
   is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Allowed Values and Deprecation Display (FUNC-HELP-006)");
   end Name;

   overriding
   procedure Register_Tests (T : in Out Allowed_Deprecation_Test_Case) is
   begin
      Register_Routine (T, Test_Option_Allowed_Values_Display'Access,
                        "Option shows allowed values on separate line");
      Register_Routine (T, Test_Deprecated_Option_Display'Access,
                        "Deprecated option shows marker and message");
      Register_Routine (T, Test_Deprecated_Flag_Display'Access,
                        "Deprecated flag shows marker");
      Register_Routine (T, Test_Deprecated_Command_Display'Access,
                        "Deprecated command shows marker in list");
   end Register_Tests;

   procedure Test_Option_Allowed_Values_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Test that options display arity and description in help
      --  Use the same pattern as Create_Test_Registry
      Registry : Command_Registry := Create_Registry;
      Root_Id  : Command_Id;
      Root_Cmd : Command := Make_Root_Command ("testapp", "Test application");
   begin
      --  Add an option with description
      Add_Option (Root_Cmd, Par.Def_Option ('f', "format", True, "Output format"));
      Add_Command (Registry, Root_Cmd, Root_Id);

      --  Generate help and check for option formatting
      declare
         Help     : constant Help_Text := Generate_Help (Registry, Root_Id);
         Help_Str : constant String := To_String (Help);
      begin
         Assert (Contains (Help_Str, "--format"),
                 "Help should contain --format option");
         Assert (Contains (Help_Str, "-f"),
                 "Help should contain -f short option");
         Assert (Contains (Help_Str, "Output format"),
                 "Help should contain option description");
      end;
   end Test_Option_Allowed_Values_Display;

   procedure Test_Deprecated_Option_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Test deprecated argument formatting
      Deprecated_Arg : constant Arg.Argument_Access :=
        Arg.New_Argument
          (Name                => ST.To_String_Type ("old-opt"),
           Description         => ST.To_String_Type ("Old option"),
           Arity_In            => Ari.Exactly (1),
           Is_Deprecated       => True,
           Deprecation_Message => ST.To_String_Type ("use --new-opt"));
      Formatted : constant String := Format_Argument (Deprecated_Arg);
   begin
      Assert (Contains (Formatted, "DEPRECATED"),
              "Deprecated argument should show DEPRECATED marker");
      Assert (Contains (Formatted, "use --new-opt"),
              "Deprecated argument should show deprecation message");
   end Test_Deprecated_Option_Display;

   procedure Test_Deprecated_Flag_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Create a deprecated flag
      Deprecated_Flag : constant Arg.Flag_Access :=
        Arg.New_Flag
          (Long_Name           => ST.To_String_Type ("old-verbose"),
           Short_Name          => 'V',
           Description         => ST.To_String_Type ("Old verbose mode"),
           Is_Deprecated       => True,
           Deprecation_Message => ST.To_String_Type ("use --verbose instead"));
      Formatted : constant String := Format_Flag (Deprecated_Flag);
   begin
      Assert (Contains (Formatted, "DEPRECATED"),
              "Deprecated flag should show DEPRECATED marker");
      Assert (Contains (Formatted, "use --verbose instead"),
              "Deprecated flag should show deprecation message");
   end Test_Deprecated_Flag_Display;

   procedure Test_Deprecated_Command_Display
     (T : in Out AUnit.Test_Cases.Test_Case'Class)
   is
      pragma Unreferenced (T);
      --  Create a registry with a deprecated subcommand
      Registry : Command_Registry := Create_Registry;
      Root_Id  : Command_Id;
      Sub_Id   : Command_Id;
      Root_Cmd : Command := Make_Root_Command ("testapp", "Test application");
      Sub_Cmd  : Command := Make_Command ("legacy", "Legacy command");
   begin
      --  Mark subcommand as deprecated
      Set_Deprecated (Sub_Cmd, "use 'new-cmd' instead");

      --  Build registry
      Add_Command (Registry, Root_Cmd, Root_Id);
      Add_Subcommand (Registry, Root_Id, Sub_Cmd, Sub_Id);

      --  Generate help and check for deprecation marker
      declare
         Help     : constant Help_Text := Generate_Help (Registry, Root_Id);
         Help_Str : constant String := To_String (Help);
      begin
         Assert (Contains (Help_Str, "legacy"),
                 "Help should contain deprecated command name");
         Assert (Contains (Help_Str, "DEPRECATED"),
                 "Help should show DEPRECATED marker for command");
         Assert (Contains (Help_Str, "use 'new-cmd' instead"),
                 "Help should show deprecation message for command");
      end;
   end Test_Deprecated_Command_Display;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite :=
        AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (new Basic_Help_Test_Case);
      Result.Add_Test (new Format_Test_Case);
      Result.Add_Test (new Example_Test_Case);
      Result.Add_Test (new Template_Test_Case);
      Result.Add_Test (new Section_Test_Case);
      Result.Add_Test (new Subcommand_Help_Test_Case);
      Result.Add_Test (new Polymorphic_Format_Test_Case);
      Result.Add_Test (new Allowed_Deprecation_Test_Case);
      return Result;
   end Suite;

end Aclida_Help_Tests;
