-------------------------------------------------------------------------------
--  Subcommands App Example - Hierarchical Command Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Normal mode with subcommand resolution
--    - Hierarchical parent-child command relationships
--    - Multiple subcommands under one root
--    - Subcommand-specific options and arguments
--
--  Command Structure:
--    subcommands_app
--      config
--        get <key>           - Get a configuration value
--        set <key> <value>   - Set a configuration value
--        list [--all]        - List configuration values
--
--  Usage:
--    subcommands_app config get database.host
--    subcommands_app config set database.port 5432
--    subcommands_app config list --all
--    subcommands_app --help
--    subcommands_app config --help
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Subcommands_App is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;

   --  Command IDs
   Root_Id   : Cmd.Command_Id;
   Config_Id : Cmd.Command_Id;
   Get_Id    : Cmd.Command_Id;
   Set_Id    : Cmd.Command_Id;
   List_Id   : Cmd.Command_Id;

   --  Commands (Normal mode - subcommand resolution enabled)
   Root_Cmd : Cmd.Command := Cmd.Make_Command
     ("subcommands_app", "A configuration management tool");

   Config_Cmd : Cmd.Command := Cmd.Make_Command
     ("config", "Manage configuration settings");

   Get_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("get", "Get a configuration value");

   Set_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("set", "Set a configuration value");

   List_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("list", "List configuration values");

   --  Simulated configuration store
   type Config_Item is record
      Key   : access String;
      Value : access String;
   end record;

   Config_Store : array (1 .. 5) of Config_Item :=
     [1 => (new String'("database.host"), new String'("localhost")),
      2 => (new String'("database.port"), new String'("5432")),
      3 => (new String'("database.name"), new String'("myapp")),
      4 => (new String'("app.debug"), new String'("false")),
      5 => (new String'("app.log_level"), new String'("info"))];

   --  Parse state
   Show_Help  : Boolean := False;
   Show_All   : Boolean := False;
   Subcommand : access String := null;
   Action     : access String := null;
   Arg1       : access String := null;
   Arg2       : access String := null;

begin
   ---------------------------------------------------------------------------
   --  Define Command Options
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Show this help message"));
   Cmd.Add_Option (Config_Cmd, Par.Def_Flag ('h', "help",
                   "Show config subcommand help"));
   Cmd.Add_Option (Get_Cmd, Par.Def_Flag ('h', "help",
                   "Show get command help"));
   Cmd.Add_Option (Set_Cmd, Par.Def_Flag ('h', "help",
                   "Show set command help"));
   Cmd.Add_Option (List_Cmd, Par.Def_Flag ('a', "all",
                   "Show all configuration values including defaults"));
   Cmd.Add_Option (List_Cmd, Par.Def_Flag ('h', "help",
                   "Show list command help"));

   ---------------------------------------------------------------------------
   --  Build Command Hierarchy
   ---------------------------------------------------------------------------
   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Config_Cmd, Config_Id);
   Cmd.Add_Subcommand (Registry, Config_Id, Get_Cmd, Get_Id);
   Cmd.Add_Subcommand (Registry, Config_Id, Set_Cmd, Set_Id);
   Cmd.Add_Subcommand (Registry, Config_Id, List_Cmd, List_Id);

   ---------------------------------------------------------------------------
   --  Parse Command Line
   ---------------------------------------------------------------------------
   declare
      I : Natural := 1;
      Positional_Count : Natural := 0;
   begin
      while I <= Ada.Command_Line.Argument_Count loop
         declare
            Arg : constant String := Ada.Command_Line.Argument (I);
         begin
            if Arg = "-h" or else Arg = "--help" then
               Show_Help := True;
            elsif Arg = "-a" or else Arg = "--all" then
               Show_All := True;
            elsif Arg (Arg'First) /= '-' then
               --  Positional argument
               Positional_Count := Positional_Count + 1;
               case Positional_Count is
                  when 1 => Subcommand := new String'(Arg);
                  when 2 => Action := new String'(Arg);
                  when 3 => Arg1 := new String'(Arg);
                  when 4 => Arg2 := new String'(Arg);
                  when others => null;
               end case;
            end if;
         end;
         I := I + 1;
      end loop;
   end;

   ---------------------------------------------------------------------------
   --  Handle Commands
   ---------------------------------------------------------------------------

   --  Root help
   if Show_Help and then Subcommand = null then
      declare
         Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
      begin
         Hlp.Add_Example (Help_Data, "Get a config value",
                          "subcommands_app config get database.host");
         Hlp.Add_Example (Help_Data, "Set a config value",
                          "subcommands_app config set database.port 5432");
         Hlp.Add_Example (Help_Data, "List all config",
                          "subcommands_app config list --all");

         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
      end;
      return;
   end if;

   --  No subcommand provided
   if Subcommand = null then
      IO.Put_Line ("Usage: subcommands_app <command> [options]");
      IO.Put_Line ("");
      IO.Put_Line ("Commands:");
      IO.Put_Line ("  config    Manage configuration settings");
      IO.Put_Line ("");
      IO.Put_Line ("Run 'subcommands_app --help' for more information.");
      return;
   end if;

   --  Handle config subcommand
   if Subcommand.all = "config" then

      --  Config help
      if Show_Help and then Action = null then
         declare
            Help_Data : Hlp.Command_Help_Data := Hlp.Empty_Help_Data;
         begin
            Hlp.Add_Example (Help_Data, "Get database host",
                             "subcommands_app config get database.host");
            Hlp.Add_Example (Help_Data, "Set debug mode",
                             "subcommands_app config set app.debug true");

            IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
              (Registry, Config_Id, Hlp.Format_Terminal, Help_Data)));
         end;
         return;
      end if;

      --  No action provided
      if Action = null then
         IO.Put_Line ("Usage: subcommands_app config <command> [options]");
         IO.Put_Line ("");
         IO.Put_Line ("Commands:");
         IO.Put_Line ("  get <key>          Get a configuration value");
         IO.Put_Line ("  set <key> <value>  Set a configuration value");
         IO.Put_Line ("  list [--all]       List configuration values");
         return;
      end if;

      --  Handle config get
      if Action.all = "get" then
         if Arg1 = null then
            IO.Put_Line ("Error: Missing key argument");
            IO.Put_Line ("Usage: subcommands_app config get <key>");
            return;
         end if;

         for Item of Config_Store loop
            if Item.Key.all = Arg1.all then
               IO.Put_Line (Item.Key.all & " = " & Item.Value.all);
               return;
            end if;
         end loop;

         IO.Put_Line ("Error: Key '" & Arg1.all & "' not found");
         return;
      end if;

      --  Handle config set
      if Action.all = "set" then
         if Arg1 = null then
            IO.Put_Line ("Error: Missing key argument");
            IO.Put_Line ("Usage: subcommands_app config set <key> <value>");
            return;
         end if;

         if Arg2 = null then
            IO.Put_Line ("Error: Missing value argument");
            IO.Put_Line ("Usage: subcommands_app config set <key> <value>");
            return;
         end if;

         --  Find and update (simulated)
         for Item of Config_Store loop
            if Item.Key.all = Arg1.all then
               IO.Put_Line ("Updated: " & Arg1.all & " = " & Arg2.all);
               IO.Put_Line ("(Previous value: " & Item.Value.all & ")");
               return;
            end if;
         end loop;

         IO.Put_Line ("Created: " & Arg1.all & " = " & Arg2.all);
         return;
      end if;

      --  Handle config list
      if Action.all = "list" then
         IO.Put_Line ("=== Configuration ===");
         IO.New_Line;

         if Show_All then
            IO.Put_Line ("All configuration values:");
         else
            IO.Put_Line ("User configuration values:");
         end if;

         IO.New_Line;

         for Item of Config_Store loop
            IO.Put_Line ("  " & Item.Key.all & " = " & Item.Value.all);
         end loop;

         IO.New_Line;
         if not Show_All then
            IO.Put_Line ("(Use --all to show default values)");
         end if;
         return;
      end if;

      --  Unknown action
      IO.Put_Line ("Error: Unknown config command '" & Action.all & "'");
      IO.Put_Line ("Run 'subcommands_app config --help' for usage.");
      return;
   end if;

   --  Unknown subcommand
   IO.Put_Line ("Error: Unknown command '" & Subcommand.all & "'");
   IO.Put_Line ("Run 'subcommands_app --help' for usage.");

end Subcommands_App;
