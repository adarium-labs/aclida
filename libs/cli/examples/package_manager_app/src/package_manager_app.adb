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
--    - Root_Command with Handler pattern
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
--    pkg install aunit --version=2.0
--    pkg search json --limit=5
--    pkg list --installed
--    pkg info gnatcoll --json
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.Parser;
with Package_Manager_Handlers;

procedure Package_Manager_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Handler renames Package_Manager_Handlers;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access := Root.New_Root_Command
     (Name        => To_String_Type ("pkg"),
      Description => To_String_Type ("A package manager for Ada libraries"),
      Handler     => Handler.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommands
   ---------------------------------------------------------------------------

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

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   --  Set long description for detailed help output
   Root.Set_Long_Description (App, To_String_Type
     ("A package manager for Ada libraries and dependencies." & ASCII.LF &
      "Use 'pkg install' to add packages, 'pkg search' to find packages," &
      ASCII.LF &
      "and 'pkg list' to see what's installed. Run 'pkg update' to refresh" &
      ASCII.LF &
      "the package index."));

   ---------------------------------------------------------------------------
   --  Add Global Flags to Root
   ---------------------------------------------------------------------------
   Root.Add_Flag (App, Args.New_Flag
     (Long_Name   => To_String_Type ("verbose"),
      Short_Name  => 'v',
      Description => To_String_Type ("Increase output verbosity")));

   Root.Add_Flag (App, Args.New_Flag
     (Long_Name   => To_String_Type ("quiet"),
      Short_Name  => 'q',
      Description => To_String_Type ("Suppress non-essential output")));

   Root.Add_Flag (App, Args.New_Flag
     (Long_Name   => To_String_Type ("json"),
      Description => To_String_Type ("Output in JSON format")));

   ---------------------------------------------------------------------------
   --  Configure Install Command
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description (Install_Cmd,
     "Install a package and all its dependencies from the package index." &
     ASCII.LF &
     "Use --version to install a specific version. The package will be" &
     ASCII.LF &
     "added to your project's dependencies.");
   Cmd.Add_Option (Install_Cmd, Par.Def_Long_Option
     ("version", True, "Specific version to install"));
   Cmd.Add_Option (Install_Cmd, Par.Def_Long_Option
     ("dev", False, "Install as dev dependency"));
   Root.Add_Subcommand (App, Install_Cmd, Handler.Handle_Install'Access);

   ---------------------------------------------------------------------------
   --  Configure Remove Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Remove_Cmd, Handler.Handle_Remove'Access);

   ---------------------------------------------------------------------------
   --  Configure Search Command
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description (Search_Cmd,
     "Search for packages in the index by name or description." & ASCII.LF &
     "Use --limit to control the number of results returned.");
   Cmd.Add_Option (Search_Cmd, Par.Def_Option
     ('l', "limit", True, "Maximum results to show (default: 10)"));
   Root.Add_Subcommand (App, Search_Cmd, Handler.Handle_Search'Access);

   ---------------------------------------------------------------------------
   --  Configure List Command
   ---------------------------------------------------------------------------
   Cmd.Add_Option (List_Cmd, Par.Def_Flag
     ('i', "installed", "Show only installed packages"));
   Cmd.Add_Option (List_Cmd, Par.Def_Flag
     ('a', "available", "Show all available packages"));
   Root.Add_Subcommand (App, List_Cmd, Handler.Handle_List'Access);

   ---------------------------------------------------------------------------
   --  Configure Info Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Info_Cmd, Handler.Handle_Info'Access);

   ---------------------------------------------------------------------------
   --  Configure Update Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Update_Cmd, Handler.Handle_Update'Access);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Package_Manager_App;
