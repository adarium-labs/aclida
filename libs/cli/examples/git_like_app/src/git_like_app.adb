-------------------------------------------------------------------------------
--  Git-Like App Example - Nested Subcommand Demonstration
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates nested subcommands using the Add_Subcommand API,
--  as well as command aliases (FUNC-CMD-002, FUNC-CMD-008):
--
--  Command Structure:
--    mygit
--      status (alias: st)  - Show working tree status
--      commit (alias: ci)  - Record changes to repository
--      branch (alias: br)  - List, create, or delete branches
--      remote              - Manage remotes (parent command)
--        add               - Add a new remote
--        remove (alias: rm)- Remove a remote
--        list (alias: ls)  - List all remotes
--      stash               - Stash changes (parent command)
--        push              - Push changes to stash
--        pop               - Pop changes from stash
--        list (alias: ls)  - List all stashes
--      checkout (alias: co)- Switch branches (DEPRECATED)
--
--  Usage Examples:
--    mygit status                      # or: mygit st
--    mygit commit -m "Initial commit"  # or: mygit ci -m "..."
--    mygit branch -a                   # or: mygit br -a
--    mygit remote                      # lists remotes (no subcommand)
--    mygit remote add origin https://github.com/user/repo.git
--    mygit remote remove origin        # or: mygit remote rm origin
--    mygit remote list -v              # or: mygit remote ls -v
--    mygit stash push -m "WIP"
--    mygit stash pop
--    mygit remote --help               # shows remote's subcommands
--    mygit remote add --help           # shows add's usage
--
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types;
with Aclida.CLI.Arguments;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Git_Like_App_Handlers;

procedure Git_Like_App is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Args renames Aclida.CLI.Arguments;
   package Handler renames Git_Like_App_Handlers;

   use String_Types;

   ---------------------------------------------------------------------------
   --  Create Root Command with Handler
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("mygit"),
        Description => To_String_Type ("A git-like version control tool"),
        Handler     => Handler.Handle_Root'Access);

   ---------------------------------------------------------------------------
   --  Top-Level Subcommands
   ---------------------------------------------------------------------------

   Status_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("status"),
        To_String_Type ("Show the working tree status"));

   Commit_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("commit"),
        To_String_Type ("Record changes to the repository"));

   Branch_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("branch"),
        To_String_Type ("List, create, or delete branches"));

   ---------------------------------------------------------------------------
   --  Command Aliases (FUNC-CMD-002, FUNC-CMD-008)
   --  These are added during elaboration to demonstrate the alias feature
   ---------------------------------------------------------------------------

   --  Remote and Stash use Mode_Normal to enable nested subcommands
   Remote_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (To_String_Type ("remote"),
        To_String_Type ("Manage set of tracked repositories"));

   Stash_Cmd : Cmd.Command :=
     Cmd.Make_Command
       (To_String_Type ("stash"),
        To_String_Type ("Stash changes in a dirty working directory"));

   --  Deprecated command example (like git checkout -> git switch)
   Checkout_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("checkout"), To_String_Type ("Switch branches"));

   ---------------------------------------------------------------------------
   --  Nested Subcommands for Remote
   ---------------------------------------------------------------------------

   Remote_Add_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("add"),
        To_String_Type
          ("Add a remote named <name> for the repository at <url>"));

   Remote_Remove_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("remove"),
        To_String_Type ("Remove the remote named <name>"));

   Remote_List_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("list"),
        To_String_Type ("Show all configured remotes"));

   ---------------------------------------------------------------------------
   --  Nested Subcommands for Stash
   ---------------------------------------------------------------------------

   Stash_Push_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("push"),
        To_String_Type ("Save local modifications to a new stash entry"));

   Stash_Pop_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("pop"),
        To_String_Type ("Remove and apply a single stashed state"));

   Stash_List_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command
       (To_String_Type ("list"), To_String_Type ("List all stash entries"));

   ---------------------------------------------------------------------------
   --  Command IDs for per-command option registration and nesting
   ---------------------------------------------------------------------------

   Status_Id      : Cmd.Command_Id;
   Commit_Id      : Cmd.Command_Id;
   Branch_Id      : Cmd.Command_Id;
   Remote_Id      : Cmd.Command_Id;
   Remote_List_Id : Cmd.Command_Id;
   Stash_Id       : Cmd.Command_Id;
   Stash_Push_Id  : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   ---------------------------------------------------------------------------
   --  Add Command Aliases (FUNC-CMD-002, FUNC-CMD-008)
   --  Aliases allow commands to be invoked using alternative names
   ---------------------------------------------------------------------------
   Cmd.Add_Alias (Status_Cmd, To_String_Type ("st"));
   Cmd.Add_Alias (Commit_Cmd, To_String_Type ("ci"));
   Cmd.Add_Alias (Branch_Cmd, To_String_Type ("br"));
   Cmd.Add_Alias (Checkout_Cmd, To_String_Type ("co"));
   Cmd.Add_Alias (Remote_Remove_Cmd, To_String_Type ("rm"));
   Cmd.Add_Alias (Remote_List_Cmd, To_String_Type ("ls"));
   Cmd.Add_Alias (Stash_List_Cmd, To_String_Type ("ls"));

   ---------------------------------------------------------------------------
   --  Set Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   --  Set long description for detailed help output
   Root.Set_Long_Description
     (App,
      To_String_Type
        ("A git-like version control tool demonstrating nested subcommands."
         & ASCII.LF
         & "This application showcases the Aclida framework's support for"
         & ASCII.LF
         & "multi-level command hierarchies with commands like 'remote add'"
         & ASCII.LF
         & "and 'stash push'."));

   ---------------------------------------------------------------------------
   --  Add Global Flags to Root
   ---------------------------------------------------------------------------
   Root.Add_Flag
     (App,
      Args.New_Flag
        (Long_Name   => To_String_Type ("verbose"),
         Short_Name  => 'v',
         Description => To_String_Type ("Be more verbose")));

   ---------------------------------------------------------------------------
   --  Configure Status Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand
     (App, Status_Cmd, Status_Id, Handler.Handle_Status'Access);
   Root.Add_Flag
     (App,
      Status_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("short"),
         Short_Name  => 's',
         Description => To_String_Type ("Give output in short format")));
   Root.Add_Flag
     (App,
      Status_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("branch"),
         Short_Name  => 'b',
         Description => To_String_Type ("Show branch information")));

   ---------------------------------------------------------------------------
   --  Configure Commit Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand
     (App, Commit_Cmd, Commit_Id, Handler.Handle_Commit'Access);
   Root.Add_Option
     (App,
      Commit_Id,
      Args.New_Option
        (Long_Name   => To_String_Type ("message"),
         Short_Name  => 'm',
         Description =>
           To_String_Type ("Use the given message as the commit message")));
   Root.Add_Flag
     (App,
      Commit_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("all"),
         Short_Name  => 'a',
         Description =>
           To_String_Type ("Automatically stage modified and deleted files")));
   Root.Add_Flag
     (App,
      Commit_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("amend"),
         Description => To_String_Type ("Amend the previous commit")));

   ---------------------------------------------------------------------------
   --  Configure Branch Command
   ---------------------------------------------------------------------------
   Root.Add_Subcommand
     (App, Branch_Cmd, Branch_Id, Handler.Handle_Branch'Access);
   Root.Add_Flag
     (App,
      Branch_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("all"),
         Short_Name  => 'a',
         Description =>
           To_String_Type ("List both remote and local branches")));
   Root.Add_Flag
     (App,
      Branch_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("delete"),
         Short_Name  => 'd',
         Description => To_String_Type ("Delete a branch")));
   Root.Add_Flag
     (App,
      Branch_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("remote"),
         Short_Name  => 'r',
         Description => To_String_Type ("List remote-tracking branches")));

   ---------------------------------------------------------------------------
   --  Configure Deprecated Checkout Command
   --  (Demonstrates deprecation display in help - like git checkout -> switch)
   ---------------------------------------------------------------------------
   Cmd.Set_Deprecated
     (Checkout_Cmd, To_String_Type ("use 'branch' or 'switch' instead"));
   Root.Add_Subcommand (App, Checkout_Cmd, Handler.Handle_Branch'Access);

   ---------------------------------------------------------------------------
   --  Configure Remote Command with Nested Subcommands
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description
     (Remote_Cmd,
      To_String_Type
        ("Manage the set of remote repositories whose branches you track."
         & ASCII.LF
         & "You can add, remove, and list remote repositories. When invoked"
         & ASCII.LF
         & "without a subcommand, displays a list of existing remotes."));
   --  Add remote to root and get its ID for nesting
   Root.Add_Subcommand
     (App, Remote_Cmd, Remote_Id, Handler.Handle_Remote'Access);
   Root.Add_Flag
     (App,
      Remote_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("verbose"),
         Short_Name  => 'v',
         Description => To_String_Type ("Show remote URL after name")));

   --  Add nested subcommands to remote
   Root.Add_Subcommand
     (App, Remote_Id, Remote_Add_Cmd, Handler.Handle_Remote_Add'Access);
   Root.Add_Subcommand
     (App, Remote_Id, Remote_Remove_Cmd, Handler.Handle_Remote_Remove'Access);

   Root.Add_Subcommand
     (App,
      Remote_Id,
      Remote_List_Cmd,
      Remote_List_Id,
      Handler.Handle_Remote_List'Access);
   Root.Add_Flag
     (App,
      Remote_List_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("verbose"),
         Short_Name  => 'v',
         Description => To_String_Type ("Show remote URLs")));

   ---------------------------------------------------------------------------
   --  Configure Stash Command with Nested Subcommands
   ---------------------------------------------------------------------------
   Cmd.Set_Long_Description
     (Stash_Cmd,
      To_String_Type
        ("Stash the changes in a dirty working directory away."
         & ASCII.LF
         & "Use 'stash push' to save your local modifications to a new stash"
         & ASCII.LF
         & "entry and roll them back. Use 'stash pop' to restore them."));

   --  Add stash to root and get its ID for nesting
   Root.Add_Subcommand (App, Stash_Cmd, Stash_Id, Handler.Handle_Stash'Access);

   --  Add nested subcommands to stash
   Root.Add_Subcommand
     (App,
      Stash_Id,
      Stash_Push_Cmd,
      Stash_Push_Id,
      Handler.Handle_Stash_Push'Access);
   Root.Add_Option
     (App,
      Stash_Push_Id,
      Args.New_Option
        (Long_Name   => To_String_Type ("message"),
         Short_Name  => 'm',
         Description => To_String_Type ("Stash message")));
   Root.Add_Flag
     (App,
      Stash_Push_Id,
      Args.New_Flag
        (Long_Name   => To_String_Type ("keep-index"),
         Short_Name  => 'k',
         Description => To_String_Type ("Keep changes in the index")));

   Root.Add_Subcommand
     (App, Stash_Id, Stash_Pop_Cmd, Handler.Handle_Stash_Pop'Access);

   Root.Add_Subcommand
     (App, Stash_Id, Stash_List_Cmd, Handler.Handle_Stash_List'Access);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status
     (Ada.Command_Line.Exit_Status (Exit_Status));

end Git_Like_App;
