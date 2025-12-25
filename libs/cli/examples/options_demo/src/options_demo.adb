-------------------------------------------------------------------------------
--  Options Demo Example - Value Options with Type Parsing
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Options with string values (--name value, -n value)
--    - Options with integer values (--port 8080, -p 8080)
--    - Options with enumeration values (--format json|xml|text)
--    - Default values for options
--    - Multiple option forms (--option=value, --option value)
--
--  Usage:
--    options_demo --name Alice --port 8080
--    options_demo -n Bob -p 3000 --format json
--    options_demo --output=result.txt --port=9000
--    options_demo --help
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Options_Demo is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;
   Root_Id  : Cmd.Command_Id;

   Root_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("options_demo", "Demonstrates value options with type parsing");

   --  Option values (using access to allow null)
   Name_Value   : access String := null;
   Port_Value   : access String := null;
   Format_Value : access String := null;
   Output_Value : access String := null;
   Show_Help    : Boolean := False;

   --  Helper to check if string starts with prefix
   function Starts_With (S : String; Prefix : String) return Boolean is
   begin
      return S'Length >= Prefix'Length
        and then S (S'First .. S'First + Prefix'Length - 1) = Prefix;
   end Starts_With;

   --  Helper to extract value after "="
   function Extract_Value (S : String; Prefix : String) return String is
   begin
      return S (S'First + Prefix'Length .. S'Last);
   end Extract_Value;

begin
   ---------------------------------------------------------------------------
   --  Define Options
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('n', "name", True,
                   "User name (string value)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('p', "port", True,
                   "Port number (integer value, default: 8080)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('f', "format", True,
                   "Output format: text, json, or xml (default: text)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Option ('o', "output", True,
                   "Output file path (default: stdout)"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Show this help message"));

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
            elsif Arg = "-n" or else Arg = "--name" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Name_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--name=") then
               Name_Value := new String'(Extract_Value (Arg, "--name="));
            elsif Arg = "-p" or else Arg = "--port" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Port_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--port=") then
               Port_Value := new String'(Extract_Value (Arg, "--port="));
            elsif Arg = "-f" or else Arg = "--format" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Format_Value := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--format=") then
               Format_Value := new String'(Extract_Value (Arg, "--format="));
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

   --  Handle --help
   if Show_Help then
      declare
         Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
      begin
         Hlp.Add_Example (Help_Data, "Basic usage",
                          "options_demo --name Alice --port 8080");
         Hlp.Add_Example (Help_Data, "With format option",
                          "options_demo -n Bob -p 3000 --format json");
         Hlp.Add_Example (Help_Data, "Using = syntax",
                          "options_demo --output=result.txt --port=9000");

         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
      end;
      return;
   end if;

   ---------------------------------------------------------------------------
   --  Display Option Values
   ---------------------------------------------------------------------------
   IO.Put_Line ("=== Option Values ===");
   IO.New_Line;

   IO.Put ("Name (-n, --name):    ");
   if Name_Value /= null then
      IO.Put_Line (Name_Value.all);
   else
      IO.Put_Line ("(not provided)");
   end if;

   IO.Put ("Port (-p, --port):    ");
   if Port_Value /= null then
      IO.Put_Line (Port_Value.all);
   else
      IO.Put_Line ("8080 (default)");
   end if;

   IO.Put ("Format (-f, --format): ");
   if Format_Value /= null then
      IO.Put_Line (Format_Value.all);
   else
      IO.Put_Line ("text (default)");
   end if;

   IO.Put ("Output (-o, --output): ");
   if Output_Value /= null then
      IO.Put_Line (Output_Value.all);
   else
      IO.Put_Line ("stdout (default)");
   end if;

   IO.New_Line;
   IO.Put_Line ("Configuration complete.");

end Options_Demo;
