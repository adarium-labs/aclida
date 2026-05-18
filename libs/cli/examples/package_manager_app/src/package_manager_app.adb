-------------------------------------------------------------------------------
--  Package Manager App Example - Production-Like CLI Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Package manager CLI patterns
--    - Global options (--verbose, --quiet, --json)
--    - Subcommand-specific options and arguments
--    - Root_Command with Handler pattern
--    - Command categories for organized help output
--    - Option categories for organized help output
--    - Captured-handle pattern (FUNC-HCAA-001..005): argument/flag handles
--      are declared in Package_Manager_Handlers and passed to Add_Flag /
--      Add_Option here; handler bodies read values through those handles.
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
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Package_Manager_Handlers;

procedure Package_Manager_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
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
     Cmd.Make_Direct_Command (To_String_Type ("install"), To_String_Type ("Install a package and its dependencies"));

   Remove_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("remove"), To_String_Type ("Remove an installed package"));

   Search_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("search"), To_String_Type ("Search for packages in the index"));

   List_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("list"), To_String_Type ("List available or installed packages"));

   Info_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("info"), To_String_Type ("Display detailed package information"));

   Update_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("update"), To_String_Type ("Update the package index"));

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
   --  Add Global Flags to Root (captured handles from Handler)
   --  @relation(FUNC-HCAA-004)
   ---------------------------------------------------------------------------
   Root.Add_Flag (App, Handler.Verbose_Flag);
   Root.Add_Flag (App, Handler.Quiet_Flag);
   Root.Add_Flag (App, Handler.Json_Flag);

   ---------------------------------------------------------------------------
   --  Configure Install Command and register
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description
     (Install_Cmd,
      To_String_Type
        ("Install a package and all its dependencies from the package index."
         & ASCII.LF
         & "Use --version to install a specific version. The package will be"
         & ASCII.LF
         & "added to your project's dependencies."));
   Root.Add_Subcommand (App, Install_Cmd, Install_Id, Handler.Handle_Install'Access);

   --  Register per-command argument/option handles after Add_Subcommand
   Root.Add_Option (App, Install_Id, Handler.Install_Package_Arg);
   Root.Add_Option (App, Install_Id, Handler.Install_Version_Option);
   Root.Add_Flag (App, Install_Id, Handler.Install_Dev_Flag);

   ---------------------------------------------------------------------------
   --  Configure Remove Command and register
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Remove_Cmd, Remove_Id, Handler.Handle_Remove'Access);
   Root.Add_Option (App, Remove_Id, Handler.Remove_Package_Arg);

   ---------------------------------------------------------------------------
   --  Configure Search Command and register
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description
     (Search_Cmd,
      To_String_Type
        ("Search for packages in the index by name or description."
         & ASCII.LF
         & "Use --limit to control the number of results returned."));
   Root.Add_Subcommand (App, Search_Cmd, Search_Id, Handler.Handle_Search'Access);
   Root.Add_Option (App, Search_Id, Handler.Search_Query_Arg);
   Root.Add_Option (App, Search_Id, Handler.Search_Limit_Option);

   ---------------------------------------------------------------------------
   --  Configure List Command and register
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, List_Cmd, List_Id, Handler.Handle_List'Access);
   Root.Add_Flag (App, List_Id, Handler.List_Installed_Flag);
   Root.Add_Flag (App, List_Id, Handler.List_Available_Flag);

   ---------------------------------------------------------------------------
   --  Configure Info Command and register
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Info_Cmd, Info_Id, Handler.Handle_Info'Access);
   Root.Add_Option (App, Info_Id, Handler.Info_Package_Arg);

   ---------------------------------------------------------------------------
   --  Configure Update Command and register
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Update_Cmd, Update_Id, Handler.Handle_Update'Access);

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

   --  Discovery Commands: with multi-line description (displayed below header)
   Root.Set_Category (App, Search_Id, To_String_Type ("Discovery Commands:"));
   Root.Set_Category (App, List_Id, To_String_Type ("Discovery Commands:"));
   Root.Set_Category (App, Info_Id, To_String_Type ("Discovery Commands:"));
   Root.Set_Command_Category_Description
     (App,
      To_String_Type ("Discovery Commands:"),
      To_String_Type ("query the package index and inspect metadata" & ASCII.LF & "(see also: pkg help <command>)"));

   --  Option category description
   Root.Set_Option_Category_Description
     (App, To_String_Type ("Output Options:"), To_String_Type ("control verbosity and output level"));

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Package_Manager_App;
