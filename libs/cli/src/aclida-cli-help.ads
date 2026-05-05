-------------------------------------------------------------------------------
--  Aclida.CLI.Help - Auto-generated Help Text System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Help text generation system with multi-format output support.
--
--  @description
--  This package provides automatic help text generation from command
--  metadata with support for multiple output formats:
--
--  **Help Sections**:
--    - Synopsis: Brief command signature
--    - Usage: Full usage pattern with options/arguments
--    - Description: Detailed command description
--    - Arguments: Positional arguments with descriptions
--    - Options: Flags and options (excluding hidden)
--    - Subcommands: Available subcommands with descriptions
--    - Examples: Usage examples (if provided)
--
--  **Output Formats**:
--    - Terminal: Plain text with optional ANSI colors
--    - Man Page: ROFF format for man pages
--    - Markdown: Documentation for websites/README files
--
--  **Customization**:
--    - Template support for overriding default help layout
--    - Section ordering configuration
--    - Width wrapping for terminal display
--
--  Requirements Coverage:
--    - FUNC-HELP-001: Auto-generate help from metadata @relation(FUNC-HELP-001)
--    - FUNC-HELP-002: Multi-format export (terminal, man page, markdown) @relation(FUNC-HELP-002)
--    - FUNC-HELP-003: Usage examples support @relation(FUNC-HELP-003)
--    - FUNC-HELP-004: Custom template support @relation(FUNC-HELP-004)
--    - FUNC-HELP-005: Arity display in help (Get_Arity_Description) @relation(FUNC-HELP-005)
--    - FUNC-HELP-006: Allowed values display (Get_Allowed_Values_Description) @relation(FUNC-HELP-006)
--    - FUNC-HELP-007: Default value display (Get_Default_Value_As_String) @relation(FUNC-HELP-007)
--    - FUNC-HELP-008: Deprecation markers in help @relation(FUNC-HELP-008)
--    - FUNC-HELP-009: Option categories for organized help @relation(FUNC-HELP-009)
--    - FUNC-SHELL-002-E: Env-variable name annotation in help output @relation(FUNC-SHELL-002-E)
--
--  Example:
--    Help_Text : constant String := Generate_Help
--      (Registry, Command_Id, Format => Terminal);

with Ada.Containers;
with SPARK.Containers.Formal.Vectors;
with Aclida.CLI.Arguments;
with Aclida.CLI.Arity;
with Aclida.CLI.Command;
with Aclida.CLI.Command.Options;
with String_Types; use String_Types;

package Aclida.CLI.Help
  with SPARK_Mode
is

   use type Ada.Containers.Count_Type;

   package Args renames Aclida.CLI.Arguments;
   package Ari renames Aclida.CLI.Arity;
   package Cmd renames Aclida.CLI.Command;
   package Opt renames Aclida.CLI.Command.Options;

   ---------------------------------------------------------------------------
   --  Constants
   ---------------------------------------------------------------------------

   --  Maximum number of examples per command
   Max_Examples : constant := 16;

   --  Maximum number of sections in template
   Max_Sections : constant := 16;

   --  Maximum help output length
   Max_Help_Length : constant := 16384;

   --  Default terminal width for text wrapping
   Default_Terminal_Width : constant := 80;

   --  Default indentation for descriptions
   Default_Indent : constant := 2;

   --  Option column width (for alignment)
   Default_Option_Width : constant := 24;

   ---------------------------------------------------------------------------
   --  Help Format Enumeration (FUNC-HELP-002) @relation(FUNC-HELP-002)
   ---------------------------------------------------------------------------

   type Help_Format is
     (Format_Terminal,   --  Plain text for terminal display
      Format_Terminal_Color, --  Terminal with ANSI color codes
      Format_Man_Page,   --  ROFF format for man(1)
      Format_Markdown);  --  Markdown for documentation

   ---------------------------------------------------------------------------
   --  Help Section Types
   ---------------------------------------------------------------------------

   --  Available help sections
   type Section_Kind is
     (Section_Name,        --  Command name header
      Section_Synopsis,    --  Brief signature
      Section_Usage,       --  Full usage pattern
      Section_Description, --  Detailed description
      Section_Arguments,   --  Positional arguments
      Section_Options,     --  Options and flags
      Section_Subcommands, --  Available subcommands
      Section_Examples,    --  Usage examples
      Section_See_Also,    --  Related commands
      Section_Custom);     --  Custom user section

   --  Section content holder
   type Help_Section is record
      Kind    : Section_Kind;
      Title   : String_Type;  --  Section title (for custom)
      Content : String_Type;  --  Section text content
      Visible : Boolean;      --  Whether to include in output
   end record;

   function Sections_Equal (Left, Right : Help_Section) return Boolean
   is (Left.Kind = Right.Kind);

   package Section_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Help_Section, "=" => Sections_Equal);

   subtype Section_Vector is Section_Vectors.Vector;

   --  Get section count
   function Section_Count (Sections : Section_Vector) return Natural
   is (Natural (Section_Vectors.Length (Sections)));

   ---------------------------------------------------------------------------
   --  Example Entry Type (FUNC-HELP-003) @relation(FUNC-HELP-003)
   ---------------------------------------------------------------------------

   --  Usage example for a command
   type Example_Entry is record
      Description : String_Type;  --  What the example does
      Command     : String_Type;  --  The command line
   end record;

   function Examples_Equal (Left, Right : Example_Entry) return Boolean
   is (Left.Command = Right.Command);

   package Example_Vectors is new
     SPARK.Containers.Formal.Vectors (Index_Type => Positive, Element_Type => Example_Entry, "=" => Examples_Equal);

   subtype Example_Vector is Example_Vectors.Vector;

   --  Get example count
   function Example_Count (Examples : Example_Vector) return Natural
   is (Natural (Example_Vectors.Length (Examples)));

   --  Create an example entry
   function Make_Example (Description : String_Type; Command : String_Type) return Example_Entry
   with
     Post =>
       To_Latin_1 (Make_Example'Result.Description) = To_Latin_1 (Description)
       and then To_Latin_1 (Make_Example'Result.Command) = To_Latin_1 (Command);

   ---------------------------------------------------------------------------
   --  Help Template Type (FUNC-HELP-004) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  Section order array
   type Section_Order_Array is array (Positive range <>) of Section_Kind;

   --  Template configuration for help layout
   type Help_Template is record
      --  Section ordering
      Section_Order : Section_Vector (Max_Sections);

      --  Display settings
      Show_Name        : Boolean;  --  Include command name header
      Show_Synopsis    : Boolean;  --  Include brief synopsis
      Show_Usage       : Boolean;  --  Include usage pattern
      Show_Description : Boolean;  --  Include description
      Show_Arguments   : Boolean;  --  Include arguments section
      Show_Options     : Boolean;  --  Include options section
      Show_Subcommands : Boolean;  --  Include subcommands section
      Show_Examples    : Boolean;  --  Include examples section
      Show_See_Also    : Boolean;  --  Include see also section

      --  Formatting settings
      Terminal_Width : Positive;  --  Width for text wrapping
      Indent         : Natural;   --  Left indentation for content
      Option_Width   : Natural;   --  Column width for option names
      Use_Colors     : Boolean;   --  Enable ANSI colors (terminal only)
   end record;

   --  Default template with standard section order
   function Default_Template return Help_Template
   with
     Post =>
       Default_Template'Result.Show_Name
       and then Default_Template'Result.Show_Usage
       and then Default_Template'Result.Show_Options;

   --  Minimal template (name + usage + options only)
   function Minimal_Template return Help_Template
   with
     Post =>
       Minimal_Template'Result.Show_Name
       and then Minimal_Template'Result.Show_Usage
       and then Minimal_Template'Result.Show_Options
       and then not Minimal_Template'Result.Show_Examples;

   ---------------------------------------------------------------------------
   --  Help Configuration Type
   ---------------------------------------------------------------------------

   --  Configuration for help generation
   type Help_Config is record
      Format   : Help_Format;     --  Output format
      Template : Help_Template;   --  Layout template
   end record;

   --  Default configuration (terminal format, default template)
   function Default_Config return Help_Config
   with Post => Default_Config'Result.Format = Format_Terminal;

   --  Create config for specific format
   function Make_Config (Format : Help_Format; Width : Positive := Default_Terminal_Width) return Help_Config;

   ---------------------------------------------------------------------------
   --  Help Text Storage
   ---------------------------------------------------------------------------

   --  Generated help text container
   type Help_Text is record
      Content : String_Type;
      Length  : Natural;
      Format  : Help_Format;
   end record;

   --  Create empty help text
   function Empty_Help return Help_Text
   with Post => Get_Length (Empty_Help'Result) = 0;

   --  Get help text as string
   function To_String (Help : Help_Text) return String
   is (To_Latin_1 (Help.Content));

   --  Get help text length
   function Get_Length (Help : Help_Text) return Natural
   is (Help.Length);

   --  Get help text format
   function Get_Format (Help : Help_Text) return Help_Format
   is (Help.Format);

   --  Check if help text is empty
   function Is_Empty (Help : Help_Text) return Boolean
   is (Help.Length = 0);

   ---------------------------------------------------------------------------
   --  Command Examples Storage
   ---------------------------------------------------------------------------

   --  Extended command record with examples
   type Command_Help_Data is record
      Examples   : Example_Vector (Max_Examples);
      See_Also   : Cmd.Alias_Vector (Cmd.Max_Aliases);  --  Related commands
      Extra_Desc : String_Type;  --  Additional description text
   end record;

   --  Create empty help data
   function Empty_Help_Data return Command_Help_Data;

   --  Add example to help data
   procedure Add_Example (Data : in out Command_Help_Data; Description : String_Type; Command : String_Type)
   with
     Pre  => Example_Count (Data.Examples) < Max_Examples,
     Post => Example_Count (Data.Examples) = Example_Count (Data.Examples)'Old + 1;

   --  Add see also reference
   procedure Add_See_Also (Data : in out Command_Help_Data; Name : String_Type)
   with Pre => Natural (Cmd.Alias_Vectors.Length (Data.See_Also)) < Cmd.Max_Aliases;

   --  Set extended description
   procedure Set_Extra_Description (Data : in out Command_Help_Data; Desc : String_Type);

   ---------------------------------------------------------------------------
   --  Help Generation (FUNC-HELP-001) @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Generate help for a command using default configuration
   function Generate_Help (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id) return Help_Text
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Generate help with specific format
   function Generate_Help
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Format : Help_Format) return Help_Text
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Generate help with full configuration
   function Generate_Help
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Config    : Help_Config;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Text
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Generate help for command with examples
   function Generate_Help
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Format : Help_Format; Help_Data : Command_Help_Data)
      return Help_Text
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Section Extraction
   ---------------------------------------------------------------------------

   --  Extract all sections for a command
   function Extract_Sections
     (Registry : Cmd.Command_Registry; Cmd_Id : Cmd.Command_Id; Help_Data : Command_Help_Data := Empty_Help_Data)
      return Section_Vector
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   --  Extract specific section
   function Extract_Section
     (Registry  : Cmd.Command_Registry;
      Cmd_Id    : Cmd.Command_Id;
      Kind      : Section_Kind;
      Help_Data : Command_Help_Data := Empty_Help_Data) return Help_Section
   with Pre => Natural (Cmd_Id) <= Cmd.Command_Count (Registry);

   ---------------------------------------------------------------------------
   --  Polymorphic Argument Formatting (FUNC-HELP-005) @relation(FUNC-HELP-005)
   ---------------------------------------------------------------------------

   --  Returns human-readable arity description.
   --  Examples: "(optional)", "(required)", "(required, 1 or more values)"
   function Get_Arity_Description (Arity : Ari.Arity) return String;

   --  Format a polymorphic argument for help display.
   --  Includes: name, description, allowed values, default, arity, deprecation.
   function Format_Argument (Arg : Args.Argument_Access; Opt_Width : Natural := Default_Option_Width) return String;

   --  Format an option or flag for help display.
   --  Handles negatable flags as --[no-]flag format.
   function Format_Option_Or_Flag
     (Arg : Args.Argument_Access; Opt_Width : Natural := Default_Option_Width) return String;

   --  Format a flag for help display.
   --  Handles negatable flags as --[no-]flag format.
   function Format_Flag (Flag_Arg : Args.Flag_Access; Opt_Width : Natural := Default_Option_Width) return String;

private

   --  Internal formatting helpers
   function Wrap_Text (Text : String_Type; Width : Positive; Indent : Natural := 0) return String;

   function Pad_Right (Text : String; Width : Positive) return String;

end Aclida.CLI.Help;
