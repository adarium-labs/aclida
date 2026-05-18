-------------------------------------------------------------------------------
--  Git-Like App Handlers - Implementation
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Demonstrates nested subcommand handlers with the new Add_Subcommand API.
--  All argument and flag values are read through captured handles declared in
--  Git_Like_App_Handlers (FUNC-HCAA-001..005).  No by-name context lookup is
--  used.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;
with String_Types; use String_Types;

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
      pragma Unreferenced (Context);
      --  @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Verbose_Flag.Is_Set;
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
      --  @relation(FUNC-HCAA-002) @relation(FUNC-HCAA-003)
      Message_Set : constant Boolean := Commit_Message_Option.Is_Set;
      Message_Str : constant String :=
        (if Message_Set then To_Latin_1 (Args.Get_Value (Commit_Message_Option)) else "");
      All_Set     : constant Boolean := Commit_All_Flag.Is_Set;
   begin
      if not Message_Set or else Message_Str = "" then
         IO.Put_Line ("error: no commit message provided");
         IO.Put_Line ("usage: mygit commit -m <message>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      if All_Set then
         IO.Put_Line ("[staging all changes]");
      end if;

      IO.Put_Line ("[main abc1234] " & Message_Str);
      IO.Put_Line (" 2 files changed, 15 insertions(+), 3 deletions(-)");
   end Handle_Commit;

   ---------------------------------------------------------------------------
   --  Branch Handler
   ---------------------------------------------------------------------------

   procedure Handle_Branch (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      --  @relation(FUNC-HCAA-003)
      All_Set : constant Boolean := Branch_All_Flag.Is_Set;
   begin
      IO.Put_Line ("* main");
      IO.Put_Line ("  develop");
      IO.Put_Line ("  feature/new-feature");
      if All_Set then
         IO.Put_Line ("  remotes/origin/main");
         IO.Put_Line ("  remotes/origin/develop");
      end if;
   end Handle_Branch;

   ---------------------------------------------------------------------------
   --  Remote Handlers (nested subcommands)
   ---------------------------------------------------------------------------

   --  mygit remote - lists remotes (when no subcommand given)
   procedure Handle_Remote (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      --  @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Remote_Verbose_Flag.Is_Set;
   begin
      IO.Put_Line ("origin" & (if Verbose then "  https://github.com/user/repo.git" else ""));
      IO.Put_Line ("upstream" & (if Verbose then "  https://github.com/org/repo.git" else ""));
   end Handle_Remote;

   --  mygit remote add <name> <url>
   procedure Handle_Remote_Add (Context : in out Ctx.Execution_Context) is
      --  @relation(FUNC-HCAA-002)
      Name_Set : constant Boolean := Remote_Add_Name_Arg.Is_Set;
      URL_Set  : constant Boolean := Remote_Add_URL_Arg.Is_Set;
   begin
      if not Name_Set or else not URL_Set then
         IO.Put_Line ("usage: mygit remote add <name> <url>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      IO.Put_Line
        ("Added remote '"
         & To_Latin_1 (Args.Get_Value (Remote_Add_Name_Arg))
         & "' -> "
         & To_Latin_1 (Args.Get_Value (Remote_Add_URL_Arg)));
   end Handle_Remote_Add;

   --  mygit remote remove <name>
   procedure Handle_Remote_Remove (Context : in out Ctx.Execution_Context) is
      --  @relation(FUNC-HCAA-002)
      Name_Set : constant Boolean := Remote_Remove_Name_Arg.Is_Set;
   begin
      if not Name_Set then
         IO.Put_Line ("usage: mygit remote remove <name>");
         Ctx.Set_Exit_Code (Context, 1);
         return;
      end if;

      IO.Put_Line ("Removed remote '" & To_Latin_1 (Args.Get_Value (Remote_Remove_Name_Arg)) & "'");
   end Handle_Remote_Remove;

   --  mygit remote list
   procedure Handle_Remote_List (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      --  @relation(FUNC-HCAA-003)
      Verbose : constant Boolean := Remote_List_Verbose_Flag.Is_Set;
   begin
      IO.Put_Line ("origin" & (if Verbose then "  https://github.com/user/repo.git (fetch)" else ""));
      IO.Put_Line ("origin" & (if Verbose then "  https://github.com/user/repo.git (push)" else ""));
      IO.Put_Line ("upstream" & (if Verbose then "  https://github.com/org/repo.git (fetch)" else ""));
      IO.Put_Line ("upstream" & (if Verbose then "  https://github.com/org/repo.git (push)" else ""));
   end Handle_Remote_List;

   ---------------------------------------------------------------------------
   --  Stash Handlers (nested subcommands)
   ---------------------------------------------------------------------------

   --  mygit stash - lists stashes (when no subcommand given)
   procedure Handle_Stash (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("stash@{0}: WIP on main: abc1234 Last commit");
      IO.Put_Line ("stash@{1}: On main: def5678 Earlier work");
   end Handle_Stash;

   --  mygit stash push [-m <message>]
   procedure Handle_Stash_Push (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
      --  @relation(FUNC-HCAA-002)
      Message_Set : constant Boolean := Stash_Push_Message_Option.Is_Set;
      Message_Str : constant String :=
        (if Message_Set then To_Latin_1 (Args.Get_Value (Stash_Push_Message_Option)) else "");
   begin
      IO.Put_Line ("Saved working directory and index state");
      if Message_Str /= "" then
         IO.Put_Line ("  " & Message_Str);
      end if;
   end Handle_Stash_Push;

   --  mygit stash pop
   procedure Handle_Stash_Pop (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("Dropped stash@{0}");
      IO.Put_Line ("On branch main");
      IO.Put_Line ("Changes not staged for commit:");
      IO.Put_Line ("        modified:   src/main.adb");
   end Handle_Stash_Pop;

   --  mygit stash list
   procedure Handle_Stash_List (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("stash@{0}: WIP on main: abc1234 Last commit");
      IO.Put_Line ("stash@{1}: On main: def5678 Earlier work");
   end Handle_Stash_List;

end Git_Like_App_Handlers;
