-------------------------------------------------------------------------------
--  Git-Like App Example - Production-Like CLI Structure
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------
--
--  This example demonstrates:
--    - Complex hierarchical command structure with multiple levels
--    - Multiple subcommands with shared and unique options
--    - Real-world CLI patterns inspired by git
--    - Comprehensive help system integration
--
--  Command Structure:
--    mygit
--      status              - Show working tree status
--      commit              - Record changes to repository
--      branch              - List, create, or delete branches
--      remote
--        add <name> <url>  - Add a remote
--        remove <name>     - Remove a remote
--        list              - List remotes
--      stash
--        push              - Stash changes
--        pop               - Apply and remove stash
--        list              - List stashes
--
--  Usage:
--    mygit status
--    mygit commit -m "Initial commit"
--    mygit branch -a
--    mygit remote add origin https://github.com/user/repo.git
--    mygit stash push -m "WIP"
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Ada.Command_Line;

with Aclida.CLI.Command;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Help;

procedure Git_Like_App is

   package IO renames Ada.Text_IO;
   package Cmd renames Aclida.CLI.Command;
   package Par renames Aclida.CLI.Parsing.Parser;
   package Hlp renames Aclida.CLI.Help;

   Registry : Cmd.Command_Registry := Cmd.Create_Registry;

   --  Command IDs
   Root_Id     : Cmd.Command_Id;
   Status_Id   : Cmd.Command_Id;
   Commit_Id   : Cmd.Command_Id;
   Branch_Id   : Cmd.Command_Id;
   Remote_Id   : Cmd.Command_Id;
   Remote_Add_Id    : Cmd.Command_Id;
   Remote_Rm_Id     : Cmd.Command_Id;
   Remote_List_Id   : Cmd.Command_Id;
   Stash_Id    : Cmd.Command_Id;
   Stash_Push_Id    : Cmd.Command_Id;
   Stash_Pop_Id     : Cmd.Command_Id;
   Stash_List_Id    : Cmd.Command_Id;

   --  Commands
   Root_Cmd : Cmd.Command := Cmd.Make_Command
     ("mygit", "A git-like version control tool");

   Status_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("status", "Show the working tree status");

   Commit_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("commit", "Record changes to the repository");

   Branch_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("branch", "List, create, or delete branches");

   Remote_Cmd : Cmd.Command := Cmd.Make_Command
     ("remote", "Manage set of tracked repositories");

   Remote_Add_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("add", "Add a remote named <name> for the repository at <url>");

   Remote_Rm_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("remove", "Remove the remote named <name>");

   Remote_List_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("list", "List existing remotes");

   Stash_Cmd : Cmd.Command := Cmd.Make_Command
     ("stash", "Stash changes in a dirty working directory");

   Stash_Push_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("push", "Save local modifications to a new stash entry");

   Stash_Pop_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("pop", "Remove and apply a single stashed state");

   Stash_List_Cmd : Cmd.Command := Cmd.Make_Direct_Command
     ("list", "List stash entries");

   --  Parse state
   Show_Help  : Boolean := False;
   Verbose    : Boolean := False;
   All_Flag   : Boolean := False;
   Message    : access String := null;
   Subcommand : access String := null;
   Action     : access String := null;
   Arg1       : access String := null;
   Arg2       : access String := null;

   function Starts_With (S, Prefix : String) return Boolean is
   begin
      return S'Length >= Prefix'Length
        and then S (S'First .. S'First + Prefix'Length - 1) = Prefix;
   end Starts_With;

   function Extract_Value (S, Prefix : String) return String is
   begin
      return S (S'First + Prefix'Length .. S'Last);
   end Extract_Value;

begin
   ---------------------------------------------------------------------------
   --  Define Options for Each Command
   ---------------------------------------------------------------------------

   --  Root options
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('h', "help",
                   "Display help information"));
   Cmd.Add_Option (Root_Cmd, Par.Def_Flag ('v', "verbose",
                   "Be more verbose"));

   --  Status options
   Cmd.Add_Option (Status_Cmd, Par.Def_Flag ('s', "short",
                   "Give output in short format"));
   Cmd.Add_Option (Status_Cmd, Par.Def_Flag ('b', "branch",
                   "Show branch information"));

   --  Commit options
   Cmd.Add_Option (Commit_Cmd, Par.Def_Option ('m', "message", True,
                   "Use the given message as the commit message"));
   Cmd.Add_Option (Commit_Cmd, Par.Def_Flag ('a', "all",
                   "Automatically stage modified and deleted files"));
   Cmd.Add_Option (Commit_Cmd, Par.Def_Long_Option
                   ("amend", False, "Amend the previous commit"));

   --  Branch options
   Cmd.Add_Option (Branch_Cmd, Par.Def_Flag ('a', "all",
                   "List both remote and local branches"));
   Cmd.Add_Option (Branch_Cmd, Par.Def_Flag ('d', "delete",
                   "Delete a branch"));
   Cmd.Add_Option (Branch_Cmd, Par.Def_Flag ('r', "remote",
                   "List remote-tracking branches"));

   --  Remote list options
   Cmd.Add_Option (Remote_List_Cmd, Par.Def_Flag ('v', "verbose",
                   "Show remote URL after name"));

   --  Stash push options
   Cmd.Add_Option (Stash_Push_Cmd, Par.Def_Option ('m', "message", True,
                   "Stash message"));
   Cmd.Add_Option (Stash_Push_Cmd, Par.Def_Flag ('k', "keep-index",
                   "Keep changes in the index"));

   --  Stash pop options
   Cmd.Add_Option (Stash_Pop_Cmd, Par.Def_Long_Option
                   ("index", False, "Try to reinstate index changes"));

   ---------------------------------------------------------------------------
   --  Build Command Hierarchy
   ---------------------------------------------------------------------------
   Cmd.Add_Command (Registry, Root_Cmd, Root_Id);

   --  Top-level commands
   Cmd.Add_Subcommand (Registry, Root_Id, Status_Cmd, Status_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Commit_Cmd, Commit_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Branch_Cmd, Branch_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Remote_Cmd, Remote_Id);
   Cmd.Add_Subcommand (Registry, Root_Id, Stash_Cmd, Stash_Id);

   --  Remote subcommands (second level)
   Cmd.Add_Subcommand (Registry, Remote_Id, Remote_Add_Cmd, Remote_Add_Id);
   Cmd.Add_Subcommand (Registry, Remote_Id, Remote_Rm_Cmd, Remote_Rm_Id);
   Cmd.Add_Subcommand (Registry, Remote_Id, Remote_List_Cmd, Remote_List_Id);

   --  Stash subcommands (second level)
   Cmd.Add_Subcommand (Registry, Stash_Id, Stash_Push_Cmd, Stash_Push_Id);
   Cmd.Add_Subcommand (Registry, Stash_Id, Stash_Pop_Cmd, Stash_Pop_Id);
   Cmd.Add_Subcommand (Registry, Stash_Id, Stash_List_Cmd, Stash_List_Id);

   --  Suppress warnings for unused IDs
   pragma Unreferenced (Status_Id, Commit_Id, Branch_Id);
   pragma Unreferenced (Remote_Add_Id, Remote_Rm_Id, Remote_List_Id);
   pragma Unreferenced (Stash_Push_Id, Stash_Pop_Id, Stash_List_Id);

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
            elsif Arg = "-a" or else Arg = "--all" then
               All_Flag := True;
            elsif Arg = "-m" or else Arg = "--message" then
               if I < Ada.Command_Line.Argument_Count then
                  I := I + 1;
                  Message := new String'(Ada.Command_Line.Argument (I));
               end if;
            elsif Starts_With (Arg, "--message=") then
               Message := new String'(Extract_Value (Arg, "--message="));
            elsif Starts_With (Arg, "-m=") then
               Message := new String'(Extract_Value (Arg, "-m="));
            elsif Arg (Arg'First) /= '-' then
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
         Hlp.Add_Example (Help_Data, "Check status",
                          "mygit status");
         Hlp.Add_Example (Help_Data, "Commit with message",
                          "mygit commit -m ""Fix bug""");
         Hlp.Add_Example (Help_Data, "List all branches",
                          "mygit branch -a");
         Hlp.Add_Example (Help_Data, "Add remote",
                          "mygit remote add origin https://...");

         IO.Put_Line (Hlp.To_String (Hlp.Generate_Help
           (Registry, Root_Id, Hlp.Format_Terminal, Help_Data)));
      end;
      return;
   end if;

   --  No command
   if Subcommand = null then
      IO.Put_Line ("usage: mygit <command> [<args>]");
      IO.New_Line;
      IO.Put_Line ("Common commands:");
      IO.Put_Line ("   status   Show the working tree status");
      IO.Put_Line ("   commit   Record changes to the repository");
      IO.Put_Line ("   branch   List, create, or delete branches");
      IO.Put_Line ("   remote   Manage set of tracked repositories");
      IO.Put_Line ("   stash    Stash changes in working directory");
      IO.New_Line;
      IO.Put_Line ("Run 'mygit <command> --help' for command help.");
      return;
   end if;

   --  STATUS command
   if Subcommand.all = "status" then
      if Verbose then
         IO.Put_Line ("[verbose] Checking repository status...");
      end if;
      IO.Put_Line ("On branch main");
      IO.Put_Line ("Your branch is up to date with 'origin/main'.");
      IO.New_Line;
      IO.Put_Line ("nothing to commit, working tree clean");
      return;
   end if;

   --  COMMIT command
   if Subcommand.all = "commit" then
      if Message = null then
         IO.Put_Line ("error: no commit message provided");
         IO.Put_Line ("usage: mygit commit -m <message>");
         return;
      end if;

      if All_Flag then
         IO.Put_Line ("[staging all changes]");
      end if;

      IO.Put_Line ("[main abc1234] " & Message.all);
      IO.Put_Line (" 2 files changed, 15 insertions(+), 3 deletions(-)");
      return;
   end if;

   --  BRANCH command
   if Subcommand.all = "branch" then
      IO.Put_Line ("* main");
      IO.Put_Line ("  develop");
      IO.Put_Line ("  feature/new-feature");
      if All_Flag then
         IO.Put_Line ("  remotes/origin/main");
         IO.Put_Line ("  remotes/origin/develop");
      end if;
      return;
   end if;

   --  REMOTE command
   if Subcommand.all = "remote" then
      if Action = null then
         --  Just "mygit remote" - list remotes
         IO.Put_Line ("origin");
         IO.Put_Line ("upstream");
         return;
      end if;

      if Action.all = "add" then
         if Arg1 = null or else Arg2 = null then
            IO.Put_Line ("usage: mygit remote add <name> <url>");
            return;
         end if;
         IO.Put_Line ("Added remote '" & Arg1.all & "' -> " & Arg2.all);
         return;
      end if;

      if Action.all = "remove" or else Action.all = "rm" then
         if Arg1 = null then
            IO.Put_Line ("usage: mygit remote remove <name>");
            return;
         end if;
         IO.Put_Line ("Removed remote '" & Arg1.all & "'");
         return;
      end if;

      if Action.all = "list" then
         IO.Put_Line ("origin" & (if Verbose
                                  then "  https://github.com/user/repo.git"
                                  else ""));
         IO.Put_Line ("upstream" & (if Verbose
                                    then "  https://github.com/org/repo.git"
                                    else ""));
         return;
      end if;

      IO.Put_Line ("error: unknown remote command '" & Action.all & "'");
      return;
   end if;

   --  STASH command
   if Subcommand.all = "stash" then
      if Action = null then
         --  Default to list
         IO.Put_Line ("stash@{0}: WIP on main: abc1234 Last commit");
         IO.Put_Line ("stash@{1}: On main: def5678 Earlier work");
         return;
      end if;

      if Action.all = "push" then
         IO.Put_Line ("Saved working directory and index state");
         if Message /= null then
            IO.Put_Line ("  " & Message.all);
         end if;
         return;
      end if;

      if Action.all = "pop" then
         IO.Put_Line ("Dropped stash@{0}");
         IO.Put_Line ("On branch main");
         IO.Put_Line ("Changes not staged for commit:");
         IO.Put_Line ("        modified:   src/main.adb");
         return;
      end if;

      if Action.all = "list" then
         IO.Put_Line ("stash@{0}: WIP on main: abc1234 Last commit");
         IO.Put_Line ("stash@{1}: On main: def5678 Earlier work");
         return;
      end if;

      IO.Put_Line ("error: unknown stash command '" & Action.all & "'");
      return;
   end if;

   --  Unknown command
   IO.Put_Line ("mygit: '" & Subcommand.all & "' is not a mygit command.");
   IO.Put_Line ("Run 'mygit --help' for usage.");

end Git_Like_App;
