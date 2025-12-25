-------------------------------------------------------------------------------
--  Help Demo Example - Help System Customization
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Multiple help output formats (terminal, markdown, man page)
--    - Custom examples in help output
--    - See also references to related commands
--    - Customized help data for enhanced documentation
--
--  Usage:
--    help_demo --help                    -> Terminal format (default)
--    help_demo --help --format terminal  -> Terminal format (explicit)
--    help_demo --help --format markdown  -> Markdown format for docs
--    help_demo --help --format man       -> Man page format (roff)
--    help_demo --help --format color     -> Terminal with ANSI colors
--    help_demo --input file.txt          -> Run the process command
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Help_Demo is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;
   Root_Id  : Cmd.Command_Id;

   Root_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("help_demo", "Demonstrates the Aclida CLI help system");

   --  Parse state
   Show_Help     : Boolean := False;
   Format_Value  : access String := null;
   Input_Value   : access String := null;
   Output_Value  : access String := null;
   Verbose_Flag  : Boolean := False;

   --  Helper functions
   function Starts_With (S : String; Prefix : String) return Boolean is
   begin
      return S'Length >= Prefix'Length
        and then S (S'First .. S'First + Prefix'Length - 1) = Prefix;
   end Starts_With;

   function Extract_Value (S : String; Prefix : String) return String is
   begin
      return S (S'First + Prefix'Length .. S'Last);
   end Extract_Value;

   --  Determine help format from string
   function Get_Help_Format (S : String) return Hlp.Help_Format is
   begin
      if S = "markdown" or else S = "md" then
         return Hlp.Format_Markdown;
      elsif S = "man" or else S = "manpage" then
         return Hlp.Format_Man_Page;
      elsif S = "color" then
         return Hlp.Format_Terminal_Color;
      else
         return Hlp.Format_Terminal;
      end if;
   end Get_Help_Format;

begin
   ---------------------------------------------------------------------------
   --  Define Options (comprehensive set for help demo)
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Show this help message"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('f', "format", True,
                   "Help output format: terminal, markdown, json"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('i', "input", True,
                   "Input file path to process"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('o', "output", True,
                   "Output file path (default: stdout)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('v', "verbose",
                   "Enable verbose output"));

   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);

   ---------------------------------------------------------------------------
   --  Parse Command Line
   ---------------------------------------------------------------------------
   declare
      I : Natural := 1;
   begin
      while I <= Ada.Command_Line.Argument_Count loop
         declare
            Arg : constant String := Ada.Command_Line.Argument (I);
         begin
            if Arg = "-h" or else Arg = "--help" then
               Show_Help := True;
            elsif Arg = "-v" or else Arg = "--verbose" then
               Verbose_Flag := True;
            elsif Arg = "-f" or else Arg = "--format" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Format_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--format=") then
               Format_Value := new String'(Extract_Value (Arg, "--format="));
            elsif Arg = "-i" or else Arg = "--input" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Input_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--input=") then
               Input_Value := new String'(Extract_Value (Arg, "--input="));
            elsif Arg = "-o" or else Arg = "--output" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Output_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--output=") then
               Output_Value := new String'(Extract_Value (Arg, "--output="));
            end if;
         end;
         I := I + 1;
      end loop;
   end;

   ---------------------------------------------------------------------------
   --  Handle --help with Custom Help Data
   ---------------------------------------------------------------------------
   if Show_Help then
      declare
         Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
         Format    : Hlp.Help_Format := Hlp.Format_Terminal;
      begin
         --  Determine output format
         if Format_Value /= null then
            Format := Get_Help_Format (Format_Value.all);
         end if;

         --  Add comprehensive examples
         Hlp.Add_Example (Help_Data, "Basic file processing",
                          "help_demo --input data.txt");

         Hlp.Add_Example (Help_Data, "Process with output file",
                          "help_demo -i input.txt -o output.txt");

         Hlp.Add_Example (Help_Data, "Verbose processing",
                          "help_demo --input data.txt --verbose");

         Hlp.Add_Example (Help_Data, "Get markdown help",
                          "help_demo --help --format markdown");

         Hlp.Add_Example (Help_Data, "Get man page help",
                          "help_demo --help --format man");

         --  Add see also references
         Hlp.Add_See_Also (Help_Data, "flags_demo");
         Hlp.Add_See_Also (Help_Data, "options_demo");
         Hlp.Add_See_Also (Help_Data, "validation_app");

         --  Generate and display help
         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Format, Help_Data)));
      end;
      return;
   end if;

   ---------------------------------------------------------------------------
   --  Normal Execution (demo processing)
   ---------------------------------------------------------------------------
   if Input_Value = null then
      IO.Put_Line ("No input file specified. Use --help for usage.");
      return;
   end if;

   IO.Put_Line ("=== Help Demo Processing ===");
   IO.New_Line;

   if Verbose_Flag then
      IO.Put_Line ("[Verbose] Starting file processing...");
   end if;

   IO.Put_Line ("Input:  " & Input_Value.all);
   IO.Put_Line ("Output: " & (if Output_Value /= null
                              then Output_Value.all
                              else "stdout"));

   if Verbose_Flag then
      IO.Put_Line ("[Verbose] Processing complete.");
   end if;

   IO.New_Line;
   IO.Put_Line ("Processing complete. (This is a demo - no actual " &
                "processing occurs.)");
   IO.New_Line;
   IO.Put_Line ("Try 'help_demo --help' to see help customization features.");
   IO.Put_Line ("Try 'help_demo --help --format markdown' for markdown " &
                "output.");

end Help_Demo;
