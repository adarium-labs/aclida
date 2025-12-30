-------------------------------------------------------------------------------
--  Git-Like App Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: MIT OR Apache-2.0
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Git_Like_App_Handlers is

   package IO renames Ada.Text_IO;

   ---------------------------------------------------------------------------
   --  Root Handler
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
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
   end Handle_Root;

   ---------------------------------------------------------------------------
   --  Status Handler
   ---------------------------------------------------------------------------

   procedure Handle_Status (Context : in out Ctx.Execution_Context) is
      Verbose : constant Boolean := Ctx.Get_Flag (Context, "verbose");
   begin
      if Verbose then
         IO.Put_Line ("[verbose] Checking repository status...");
      end if;
      IO.Put_Line ("On branch main");
      IO.Put_Line ("Your branch is up to date with 'origin/main'.");
      IO.New_Line;
      IO.Put_Line ("nothing to commit, working tree clean");
   end Handle_Status;

   ---------------------------------------------------------------------------
   --  Commit Handler
   ---------------------------------------------------------------------------

   procedure Handle_Commit (Context : in out Ctx.Execution_Context) is
      Message_Str : constant String :=
        Ctx.Get_Option_Or (Context, "message", "");
      All_Flag : constant Boolean := Ctx.Get_Flag (Context, "all");
   begin
      if Message_Str = "" then
         IO.Put_Line ("error: no commit message provided");
         IO.Put_Line ("usage: mygit commit -m <message>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      if All_Flag then
         IO.Put_Line ("[staging all changes]");
      end if;

      IO.Put_Line ("[main abc1234] " & Message_Str);
      IO.Put_Line (" 2 files changed, 15 insertions(+), 3 deletions(-)");
   end Handle_Commit;

   ---------------------------------------------------------------------------
   --  Branch Handler
   ---------------------------------------------------------------------------

   procedure Handle_Branch (Context : in out Ctx.Execution_Context) is
      All_Flag : constant Boolean := Ctx.Get_Flag (Context, "all");
   begin
      IO.Put_Line ("* main");
      IO.Put_Line ("  develop");
      IO.Put_Line ("  feature/new-feature");
      if All_Flag then
         IO.Put_Line ("  remotes/origin/main");
         IO.Put_Line ("  remotes/origin/develop");
      end if;
   end Handle_Branch;

   ---------------------------------------------------------------------------
   --  Remote Handler - Parses action from positional arguments
   ---------------------------------------------------------------------------

   procedure Handle_Remote (Context : in out Ctx.Execution_Context) is
      Verbose   : constant Boolean := Ctx.Get_Flag (Context, "verbose");
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      --  No action: just list remotes
      if Arg_Count = 0 then
         IO.Put_Line ("origin" &
           (if Verbose then "  https://github.com/user/repo.git" else ""));
         IO.Put_Line ("upstream" &
           (if Verbose then "  https://github.com/org/repo.git" else ""));
         return;
      end if;

      --  Get the action
      declare
         Action_Result : constant Ctx.Argument_Result :=
           Ctx.Get_Argument (Context, 1);
      begin
         if not Ctx.Has_Value (Action_Result) then
            IO.Put_Line ("usage: mygit remote [add|remove|list]");
            return;
         end if;

         declare
            Action : constant String := Ctx.Get_Value (Action_Result);
         begin
            if Action = "add" then
               if Arg_Count < 3 then
                  IO.Put_Line ("usage: mygit remote add <name> <url>");
                  Ctx.Set_Exit_Code (Context, 1);
                  return;
               end if;

               declare
                  Name_Result : constant Ctx.Argument_Result :=
                    Ctx.Get_Argument (Context, 2);
                  URL_Result  : constant Ctx.Argument_Result :=
                    Ctx.Get_Argument (Context, 3);
               begin
                  if Ctx.Has_Value (Name_Result) and then
                     Ctx.Has_Value (URL_Result)
                  then
                     IO.Put_Line ("Added remote '" &
                       Ctx.Get_Value (Name_Result) & "' -> " &
                       Ctx.Get_Value (URL_Result));
                  end if;
               end;

            elsif Action = "remove" or else Action = "rm" then
               if Arg_Count < 2 then
                  IO.Put_Line ("usage: mygit remote remove <name>");
                  Ctx.Set_Exit_Code (Context, 1);
                  return;
               end if;

               declare
                  Name_Result : constant Ctx.Argument_Result :=
                    Ctx.Get_Argument (Context, 2);
               begin
                  if Ctx.Has_Value (Name_Result) then
                     IO.Put_Line ("Removed remote '" &
                       Ctx.Get_Value (Name_Result) & "'");
                  end if;
               end;

            elsif Action = "list" then
               IO.Put_Line ("origin" &
                 (if Verbose then "  https://github.com/user/repo.git"
                  else ""));
               IO.Put_Line ("upstream" &
                 (if Verbose then "  https://github.com/org/repo.git"
                  else ""));

            else
               IO.Put_Line ("error: unknown remote command '" & Action & "'");
               Ctx.Set_Exit_Code (Context, 1);
            end if;
         end;
      end;
   end Handle_Remote;

   ---------------------------------------------------------------------------
   --  Stash Handler - Parses action from positional arguments
   ---------------------------------------------------------------------------

   procedure Handle_Stash (Context : in out Ctx.Execution_Context) is
      Message_Str : constant String :=
        Ctx.Get_Option_Or (Context, "message", "");
      Arg_Count : constant Natural := Ctx.Argument_Count (Context);
   begin
      --  No action: default to list
      if Arg_Count = 0 then
         IO.Put_Line ("stash@{0}: WIP on main: abc1234 Last commit");
         IO.Put_Line ("stash@{1}: On main: def5678 Earlier work");
         return;
      end if;

      --  Get the action
      declare
         Action_Result : constant Ctx.Argument_Result :=
           Ctx.Get_Argument (Context, 1);
      begin
         if not Ctx.Has_Value (Action_Result) then
            IO.Put_Line ("usage: mygit stash [push|pop|list]");
            return;
         end if;

         declare
            Action : constant String := Ctx.Get_Value (Action_Result);
         begin
            if Action = "push" then
               IO.Put_Line ("Saved working directory and index state");
               if Message_Str /= "" then
                  IO.Put_Line ("  " & Message_Str);
               end if;

            elsif Action = "pop" then
               IO.Put_Line ("Dropped stash@{0}");
               IO.Put_Line ("On branch main");
               IO.Put_Line ("Changes not staged for commit:");
               IO.Put_Line ("        modified:   src/main.adb");

            elsif Action = "list" then
               IO.Put_Line ("stash@{0}: WIP on main: abc1234 Last commit");
               IO.Put_Line ("stash@{1}: On main: def5678 Earlier work");

            else
               IO.Put_Line ("error: unknown stash command '" & Action & "'");
               Ctx.Set_Exit_Code (Context, 1);
            end if;
         end;
      end;
   end Handle_Stash;

end Git_Like_App_Handlers;
