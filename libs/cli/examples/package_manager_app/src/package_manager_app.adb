-------------------------------------------------------------------------------
--  Package Manager App Example - Production-Like CLI Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Package manager CLI patterns
--    - Global options (--verbose, --quiet, --json)
--    - Subcommand-specific options
--    - Required and optional positional arguments
--
--  Command Structure:
--    pkg
--      install <package>   - Install a package
--      remove <package>    - Remove a package
--      search <query>      - Search for packages
--      list                - List packages
--      info <package>      - Show package information
--      update              - Update package index
--
--  Usage:
--    pkg install aunit
--    pkg install aunit --version 2.0
--    pkg search json --limit 5
--    pkg list --installed
--    pkg info gnatcoll --json
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Package_Manager_App is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;

   --  Command IDs
   Root_Id    : Cmd.Command_Id;
   Install_Id : Cmd.Command_Id;
   Remove_Id  : Cmd.Command_Id;
   Search_Id  : Cmd.Command_Id;
   List_Id    : Cmd.Command_Id;
   Info_Id    : Cmd.Command_Id;
   Update_Id  : Cmd.Command_Id;

   --  Commands
   Root_Cmd : Cmd.Command := Cmd.Make_Command
     ("pkg", "A package manager for Ada libraries");

   Install_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("install", "Install a package and its dependencies");

   Remove_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("remove", "Remove an installed package");

   Search_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("search", "Search for packages in the index");

   List_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("list", "List available or installed packages");

   Info_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("info", "Display detailed package information");

   Update_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("update", "Update the package index");

   --  Parse state
   Show_Help    : Boolean := False;
   Verbose      : Boolean := False;
   Quiet        : Boolean := False;
   Json_Output  : Boolean := False;
   Installed    : Boolean := False;
   Version_Str  : access String := null;
   Limit_Str    : access String := null;
   Subcommand   : access String := null;
   Package_Name : access String := null;

   function Starts_With (S, Prefix : String) return Boolean is
   begin
      return S'Length >= Prefix'Length
        and then S (S'First .. S'First + Prefix'Length - 1) = Prefix;
   end Starts_With;

   function Extract_Value (S, Prefix : String) return String is
   begin
      return S (S'First + Prefix'Length .. S'Last);
   end Extract_Value;

   --  Simulated package data
   type Package_Info is record
      Name        : access String;
      Version     : access String;
      Description : access String;
   end record;

   Packages : constant array (1 .. 6) of Package_Info :=
     [1 => (new String'("aunit"),
            new String'("26.0.0"),
            new String'("Ada unit testing framework")),
      2 => (new String'("gnatcoll"),
            new String'("24.0.0"),
            new String'("GNAT component collection")),
      3 => (new String'("json-ada"),
            new String'("0.1.0"),
            new String'("JSON parser for Ada")),
      4 => (new String'("spark_unbound"),
            new String'("0.2.1"),
            new String'("SPARK-compatible unbounded containers")),
      5 => (new String'("vaton"),
            new String'("0.1.0"),
            new String'("Variant type library")),
      6 => (new String'("xmlada"),
            new String'("24.0.0"),
            new String'("XML/Ada parsing library"))];

begin
   ---------------------------------------------------------------------------
   --  Define Options
   ---------------------------------------------------------------------------

   --  Global options
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Show help information"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('v', "verbose",
                   "Increase output verbosity"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('q', "quiet",
                   "Suppress non-essential output"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Long_Option
                   ("json", False, "Output in JSON format"));

   --  Install options
   Cmd.Add_Option (Install_Cmd, Par.Def_Long_Option
                   ("version", True, "Specific version to install"));
   Cmd.Add_Option (Install_Cmd, Par.Def_Long_Option
                   ("dev", False, "Install as dev dependency"));

   --  Search options
   Cmd.Add_Option (Search_Cmd, Par.Def_Option ('l', "limit", True,
                   "Maximum results to show (default: 10)"));

   --  List options
   Cmd.Add_Option (List_Cmd, Par.Def_Flag ('i', "installed",
                   "Show only installed packages"));
   Cmd.Add_Option (List_Cmd, Par.Def_Flag ('a', "available",
                   "Show all available packages"));

   ---------------------------------------------------------------------------
   --  Build Command Hierarchy
   ---------------------------------------------------------------------------
   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Install_Cmd, Install_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Remove_Cmd, Remove_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Search_Cmd, Search_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, List_Cmd, List_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Info_Cmd, Info_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Update_Cmd, Update_Id);

   --  Suppress warnings for unused IDs
   pragma Unreferenced (Install_Id, Remove_Id, Search_Id);
   pragma Unreferenced (List_Id, Info_Id, Update_Id);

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
            elsif Arg = "-v" or else Arg = "--verbose" then
               Verbose := True;
            elsif Arg = "-q" or else Arg = "--quiet" then
               Quiet := True;
            elsif Arg = "--json" then
               Json_Output := True;
            elsif Arg = "-i" or else Arg = "--installed" then
               Installed := True;
            elsif Arg = "--version" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Version_Str := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--version=") then
               Version_Str := new String'(Extract_Value (Arg, "--version="));
            elsif Arg = "-l" or else Arg = "--limit" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Limit_Str := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--limit=") then
               Limit_Str := new String'(Extract_Value (Arg, "--limit="));
            elsif Arg (Arg'First) /= '-' then
               Positional_Count := Positional_Count + 1;
               case Positional_Count is
                  when 1 => Subcommand := new String'(Arg);
                  when 2 => Package_Name := new String'(Arg);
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
         Hlp.Add_Example (Help_Data, "Install a package",
                          "pkg install aunit");
         Hlp.Add_Example (Help_Data, "Install specific version",
                          "pkg install gnatcoll --version 24.0.0");
         Hlp.Add_Example (Help_Data, "Search packages",
                          "pkg search json");
         Hlp.Add_Example (Help_Data, "List installed",
                          "pkg list --installed");

         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
      end;
      return;
   end if;

   --  No command
   if Subcommand = null then
      IO.Put_Line ("pkg - A package manager for Ada libraries");
      IO.New_Line;
      IO.Put_Line ("Usage: pkg <command> [options] [args]");
      IO.New_Line;
      IO.Put_Line ("Commands:");
      IO.Put_Line ("  install   Install a package");
      IO.Put_Line ("  remove    Remove an installed package");
      IO.Put_Line ("  search    Search for packages");
      IO.Put_Line ("  list      List packages");
      IO.Put_Line ("  info      Show package information");
      IO.Put_Line ("  update    Update package index");
      IO.New_Line;
      IO.Put_Line ("Run 'pkg <command> --help' for command help.");
      return;
   end if;

   --  INSTALL command
   if Subcommand.all = "install" then
      if Package_Name = null then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg install <package> [--version X.Y.Z]");
         return;
      end if;

      if not Quiet then
         IO.Put_Line ("Resolving dependencies...");
         if Verbose then
            IO.Put_Line ("  Checking " & Package_Name.all & "...");
         end if;
      end if;

      IO.Put ("Installing " & Package_Name.all);
      if Version_Str /= null then
         IO.Put ("@" & Version_Str.all);
      end if;
      IO.Put_Line ("...");

      IO.Put_Line ("Successfully installed " & Package_Name.all);
      return;
   end if;

   --  REMOVE command
   if Subcommand.all = "remove" or else Subcommand.all = "uninstall" then
      if Package_Name = null then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg remove <package>");
         return;
      end if;

      IO.Put_Line ("Removing " & Package_Name.all & "...");
      IO.Put_Line ("Successfully removed " & Package_Name.all);
      return;
   end if;

   --  SEARCH command
   if Subcommand.all = "search" then
      if Package_Name = null then
         IO.Put_Line ("error: missing search query");
         IO.Put_Line ("usage: pkg search <query> [--limit N]");
         return;
      end if;

      if not Quiet then
         IO.Put_Line ("Searching for '" & Package_Name.all & "'...");
         IO.New_Line;
      end if;

      if Json_Output then
         IO.Put_Line ("{""results"": [");
      end if;

      declare
         Count : Natural := 0;
         Limit : Natural := 10;
         Query : constant String := Package_Name.all;
      begin
         if Limit_Str /= null then
            Limit := Natural'Value (Limit_Str.all);
         end if;

         for Pkg of Packages loop
            --  Simple substring match
            declare
               Name : constant String := Pkg.Name.all;
               Match : Boolean := False;
            begin
               for J in Name'First .. Name'Last - Query'Length + 1 loop
                  if Name (J .. J + Query'Length - 1) = Query then
                     Match := True;
                     exit;
                  end if;
               end loop;

               if Match and then Count < Limit then
                  Count := Count + 1;
                  if Json_Output then
                     IO.Put_Line ("  {""name"": """ & Pkg.Name.all &
                                  """, ""version"": """ & Pkg.Version.all &
                                  """, ""description"": """ &
                                  Pkg.Description.all & """}" &
                                  (if Count < Limit then "," else ""));
                  else
                     IO.Put_Line (Pkg.Name.all & " (" & Pkg.Version.all & ")");
                     IO.Put_Line ("  " & Pkg.Description.all);
                     IO.New_Line;
                  end if;
               end if;
            end;
         end loop;

         if Json_Output then
            IO.Put_Line ("]}");
         else
            IO.Put_Line ("Found " & Natural'Image (Count) & " package(s).");
         end if;
      end;
      return;
   end if;

   --  LIST command
   if Subcommand.all = "list" then
      if Json_Output then
         IO.Put_Line ("{""packages"": [");
      else
         if Installed then
            IO.Put_Line ("Installed packages:");
         else
            IO.Put_Line ("Available packages:");
         end if;
         IO.New_Line;
      end if;

      for I in Packages'Range loop
         declare
            Pkg : Package_Info renames Packages (I);
         begin
            if Json_Output then
               IO.Put_Line ("  {""name"": """ & Pkg.Name.all &
                            """, ""version"": """ & Pkg.Version.all & """}" &
                            (if I < Packages'Last then "," else ""));
            else
               IO.Put_Line ("  " & Pkg.Name.all & " " & Pkg.Version.all);
            end if;
         end;
      end loop;

      if Json_Output then
         IO.Put_Line ("]}");
      end if;
      return;
   end if;

   --  INFO command
   if Subcommand.all = "info" then
      if Package_Name = null then
         IO.Put_Line ("error: missing package name");
         IO.Put_Line ("usage: pkg info <package>");
         return;
      end if;

      for Pkg of Packages loop
         if Pkg.Name.all = Package_Name.all then
            if Json_Output then
               IO.Put_Line ("{");
               IO.Put_Line ("  ""name"": """ & Pkg.Name.all & """,");
               IO.Put_Line ("  ""version"": """ & Pkg.Version.all & """,");
               IO.Put_Line ("  ""description"": """ &
                            Pkg.Description.all & """,");
               IO.Put_Line ("  ""license"": ""Apache-2.0"",");
               IO.Put_Line ("  ""maintainers"": [""ada@example.com""]");
               IO.Put_Line ("}");
            else
               IO.Put_Line ("Name:        " & Pkg.Name.all);
               IO.Put_Line ("Version:     " & Pkg.Version.all);
               IO.Put_Line ("Description: " & Pkg.Description.all);
               IO.Put_Line ("License:     Apache-2.0");
               IO.Put_Line ("Maintainers: ada@example.com");
            end if;
            return;
         end if;
      end loop;

      IO.Put_Line ("error: package '" & Package_Name.all & "' not found");
      return;
   end if;

   --  UPDATE command
   if Subcommand.all = "update" then
      if not Quiet then
         IO.Put_Line ("Updating package index...");
         if Verbose then
            IO.Put_Line ("  Fetching from https://alire.ada.dev/index/...");
         end if;
      end if;
      IO.Put_Line ("Package index updated successfully.");
      IO.Put_Line ("6 packages available.");
      return;
   end if;

   --  Unknown command
   IO.Put_Line ("error: unknown command '" & Subcommand.all & "'");
   IO.Put_Line ("Run 'pkg --help' for usage.");

end Package_Manager_App;
