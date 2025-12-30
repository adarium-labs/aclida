-------------------------------------------------------------------------------
--  Git-Like App Example - Production-Like CLI Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Complex hierarchical command structure
--    - Multiple subcommands with unique options
--    - Real-world CLI patterns inspired by git
--    - Root_Command with Add_Subcommand and Handler pattern
--
--  Command Structure:
--    mygit
--      status              - Show working tree status
--      commit              - Record changes to repository
--      branch              - List, create, or delete branches
--      remote [action]     - Manage remotes (add/remove/list)
--      stash [action]      - Stash changes (push/pop/list)
--
--  Usage:
--    mygit status
--    mygit commit -m "Initial commit"
--    mygit branch -a
--    mygit remote add origin https://github.com/user/repo.git
--    mygit stash push -m "WIP"
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with Aclida.String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Parsing.Parser;
with Git_Like_App_Handlers;

procedure Git_Like_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Handler renames Git_Like_App_Handlers;

   use Aclida.String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access := Root.New_Root_Command
     (Name        => To_String_Type ("mygit"),
      Description => To_String_Type ("A git-like version control tool"),
      Handler     => Handler.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Subcommands
   ---------------------------------------------------------------------------

   Status_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("status", "Show the working tree status");

   Commit_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("commit", "Record changes to the repository");

   Branch_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("branch", "List, create, or delete branches");

   Remote_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("remote", "Manage set of tracked repositories");

   Stash_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("stash", "Stash changes in a dirty working directory");

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Add Global Flags to Root
   ---------------------------------------------------------------------------
   Root.Add_Flag (App, Args.New_Flag
     (Long_Name   => To_String_Type ("verbose"),
      Short_Name  => 'v',
      Description => To_String_Type ("Be more verbose")));

   ---------------------------------------------------------------------------
   --  Configure Status Command
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Status_Cmd, Par.Def_Flag
     ('s', "short", "Give output in short format"));
   Cmd.Add_Option (Status_Cmd, Par.Def_Flag
     ('b', "branch", "Show branch information"));
   Root.Add_Subcommand (App, Status_Cmd, Handler.Handle_Status'Access);

   ---------------------------------------------------------------------------
   --  Configure Commit Command
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Commit_Cmd, Par.Def_Option
     ('m', "message", True, "Use the given message as the commit message"));
   Cmd.Add_Option (Commit_Cmd, Par.Def_Flag
     ('a', "all", "Automatically stage modified and deleted files"));
   Cmd.Add_Option (Commit_Cmd, Par.Def_Long_Option
     ("amend", False, "Amend the previous commit"));
   Root.Add_Subcommand (App, Commit_Cmd, Handler.Handle_Commit'Access);

   ---------------------------------------------------------------------------
   --  Configure Branch Command
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Branch_Cmd, Par.Def_Flag
     ('a', "all", "List both remote and local branches"));
   Cmd.Add_Option (Branch_Cmd, Par.Def_Flag
     ('d', "delete", "Delete a branch"));
   Cmd.Add_Option (Branch_Cmd, Par.Def_Flag
     ('r', "remote", "List remote-tracking branches"));
   Root.Add_Subcommand (App, Branch_Cmd, Handler.Handle_Branch'Access);

   ---------------------------------------------------------------------------
   --  Configure Remote Command (actions parsed as positional args)
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Remote_Cmd, Par.Def_Flag
     ('v', "verbose", "Show remote URL after name"));
   Root.Add_Subcommand (App, Remote_Cmd, Handler.Handle_Remote'Access);

   ---------------------------------------------------------------------------
   --  Configure Stash Command (actions parsed as positional args)
   ---------------------------------------------------------------------------
   Cmd.Add_Option (Stash_Cmd, Par.Def_Option
     ('m', "message", True, "Stash message"));
   Cmd.Add_Option (Stash_Cmd, Par.Def_Flag
     ('k', "keep-index", "Keep changes in the index"));
   Root.Add_Subcommand (App, Stash_Cmd, Handler.Handle_Stash'Access);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Git_Like_App;
