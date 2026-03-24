-------------------------------------------------------------------------------
--  Package Manager App Example - Production-Like CLI Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Package manager CLI patterns
--    - Global options (--verbose, --quiet, --json)
--    - Subcommand-specific options
--    - Root_Command with Handler pattern
--    - Command categories for organized help output
--    - Option categories for organized help output
--    - Category descriptions (short and multi-line)
--
--  Command Structure:
--    pkg
--      Package Commands:
--        install <package>   - Install a package
--        remove <package>    - Remove a package
--        update              - Update package index
--      Discovery Commands:
--        search <query>      - Search for packages
--        list                - List packages
--        info <package>      - Show package information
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

with String_Types;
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

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("pkg"),
        Description => To_String_Type ("A package manager for Ada libraries"),
        Handler     => Handler.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommands
   ---------------------------------------------------------------------------

   Install_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("install"),
        To_String_Type ("Install a package and its dependencies"));

   Remove_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("remove"),
        To_String_Type ("Remove an installed package"));

   Search_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("search"),
        To_String_Type ("Search for packages in the index"));

   List_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("list"),
        To_String_Type ("List available or installed packages"));

   Info_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("info"),
        To_String_Type ("Display detailed package information"));

   Update_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("update"),
        To_String_Type ("Update the package index"));

   --  Command IDs for setting categories
   Install_Id, Remove_Id, Update_Id : Cmd.Command_Id;
   Search_Id, List_Id, Info_Id      : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   --  Set long description for detailed help output
   Root.Set_Long_Description
     (App,
      To_String_Type
        ("A package manager for Ada libraries and dependencies."
         & ASCII.LF
         & "Use 'pkg install' to add packages, 'pkg search' to find packages,"
         & ASCII.LF
         & "and 'pkg list' to see what's installed."
         & " Run 'pkg update' to refresh"
         & ASCII.LF
         & "the package index."));

   --  Set epilogue with examples and documentation link
   Root.Set_Epilogue
     (App,
      To_String_Type
        ("Examples:"
         & ASCII.LF
         & "  # Install a package"
         & ASCII.LF
         & "  pkg install aunit"
         & ASCII.LF
         & "  # Install a specific version"
         & ASCII.LF
         & "  pkg install gnatcoll --version=2.0"
         & ASCII.LF
         & "  # Search for packages"
         & ASCII.LF
         & "  pkg search json --limit=5"
         & ASCII.LF
         & "  # List installed packages"
         & ASCII.LF
         & "  pkg list --installed"
         & ASCII.LF
         & "For more information, visit: https://example.com/pkg/docs"));

   ---------------------------------------------------------------------------
   --  Add Global Flags to Root (with Categories)
   ---------------------------------------------------------------------------
   Root.Add_Flag
     (App,
      Args.New_Flag
        (Long_Name   => To_String_Type ("verbose"),
         Short_Name  => 'v',
         Description => To_String_Type ("Increase output verbosity"),
         Category    => To_String_Type ("Output Options:")));

   Root.Add_Flag
     (App,
      Args.New_Flag
        (Long_Name   => To_String_Type ("quiet"),
         Short_Name  => 'q',
         Description => To_String_Type ("Suppress non-essential output"),
         Category    => To_String_Type ("Output Options:")));

   Root.Add_Flag
     (App,
      Args.New_Flag
        (Long_Name   => To_String_Type ("json"),
         Description => To_String_Type ("Output in JSON format"),
         Category    => To_String_Type ("Format Options:")));

   ---------------------------------------------------------------------------
   --  Configure Install Command
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description
     (Install_Cmd,
      To_String_Type
        ("Install a package and all its dependencies from the package index."
         & ASCII.LF
         & "Use --version to install a specific version. The package will be"
         & ASCII.LF
         & "added to your project's dependencies."));
   Cmd.Add_Option
     (Install_Cmd,
      Par.Def_Long_Option
        (To_String_Type ("version"),
         True,
         To_String_Type ("Specific version to install")));
   Cmd.Add_Option
     (Install_Cmd,
      Par.Def_Long_Option
        (To_String_Type ("dev"),
         False,
         To_String_Type ("Install as dev dependency")));
   Root.Add_Subcommand
     (App, Install_Cmd, Install_Id, Handler.Handle_Install'Access);

   ---------------------------------------------------------------------------
   --  Configure Remove Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand
     (App, Remove_Cmd, Remove_Id, Handler.Handle_Remove'Access);

   ---------------------------------------------------------------------------
   --  Configure Search Command
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description
     (Search_Cmd,
      To_String_Type
        ("Search for packages in the index by name or description."
         & ASCII.LF
         & "Use --limit to control the number of results returned."));
   Cmd.Add_Option
     (Search_Cmd,
      Par.Def_Option
        ('l',
         To_String_Type ("limit"),
         True,
         To_String_Type ("Maximum results to show (default: 10)")));
   Root.Add_Subcommand
     (App, Search_Cmd, Search_Id, Handler.Handle_Search'Access);

   ---------------------------------------------------------------------------
   --  Configure List Command
   ---------------------------------------------------------------------------
   Cmd.Add_Option
     (List_Cmd,
      Par.Def_Flag
        ('i',
         To_String_Type ("installed"),
         To_String_Type ("Show only installed packages")));
   Cmd.Add_Option
     (List_Cmd,
      Par.Def_Flag
        ('a',
         To_String_Type ("available"),
         To_String_Type ("Show all available packages")));
   Root.Add_Subcommand (App, List_Cmd, List_Id, Handler.Handle_List'Access);

   ---------------------------------------------------------------------------
   --  Configure Info Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Info_Cmd, Info_Id, Handler.Handle_Info'Access);

   ---------------------------------------------------------------------------
   --  Configure Update Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand
     (App, Update_Cmd, Update_Id, Handler.Handle_Update'Access);

   ---------------------------------------------------------------------------
   --  Set Command Categories
   ---------------------------------------------------------------------------
   --  Package Commands: with a short description (displayed on same line)
   Root.Set_Category
     (App,
      Install_Id,
      To_String_Type ("Package Commands:"),
      Description => To_String_Type ("modify your installed packages"));
   Root.Set_Category (App, Remove_Id, To_String_Type ("Package Commands:"));
   Root.Set_Category (App, Update_Id, To_String_Type ("Package Commands:"));

   --  Discovery Commands: with a multi-line description (displayed below header)
   Root.Set_Category (App, Search_Id, To_String_Type ("Discovery Commands:"));
   Root.Set_Category (App, List_Id, To_String_Type ("Discovery Commands:"));
   Root.Set_Category (App, Info_Id, To_String_Type ("Discovery Commands:"));
   Root.Set_Command_Category_Description
     (App,
      To_String_Type ("Discovery Commands:"),
      To_String_Type
        ("query the package index and inspect metadata"
         & ASCII.LF
         & "(see also: pkg help <command>)"));

   --  Option category description
   Root.Set_Option_Category_Description
     (App,
      To_String_Type ("Output Options:"),
      To_String_Type ("control verbosity and output level"));

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Package_Manager_App;
