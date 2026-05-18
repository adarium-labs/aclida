-------------------------------------------------------------------------------
--  Git-Like App Handlers - Command Handlers for Git-Like CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Git_Like_App_Handlers
--
--  Purpose: Library-level command handlers and captured argument/flag handles
--    for the git-like example CLI.
--
--  Responsibilities:
--    * Declare all captured Flag_Access / Argument_Access handles used by
--      both the handler bodies (read site) and git_like_app.adb (registration
--      site), per FUNC-HCAA-001..005 and ADR-0015.
--    * Provide handler procedure bodies for each subcommand.
--
--  Design Notes:
--    All argument and flag values are read through the captured handles
--    declared here.  No by-name context lookup (Ctx.Get_Flag / Get_Option_Or /
--    Get_Argument) is used in the handler bodies.
--
--    Positional arguments for "remote add <name> <url>" and
--    "remote remove <name>" are registered as captured Argument_Access handles
--    (Remote_Add_Name_Arg, Remote_Add_URL_Arg, Remote_Remove_Name_Arg).
--
--  External Effects: None
--  Thread Safety:    Not applicable (single-threaded example)
--  SPARK Status:     Compatible
--
--  Requirements Coverage:
--    @relation(FUNC-HCAA-001)  -- Capturable registration handles
--    @relation(FUNC-HCAA-002)  -- Typed value access via captured handles
--    @relation(FUNC-HCAA-003)  -- Flag state via captured Flag_Access
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with String_Types; use String_Types;

package Git_Like_App_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;

   ---------------------------------------------------------------------------
   --  Global (root-level) flags
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   --  --verbose / -v: passed to status, remote, remote list handlers.
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("verbose"), Short_Name => 'v', Description => To_String_Type ("Be more verbose"));

   ---------------------------------------------------------------------------
   --  Status subcommand flags
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Status_Short_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("short"),
        Short_Name  => 's',
        Description => To_String_Type ("Give output in short format"));

   Status_Branch_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("branch"),
        Short_Name  => 'b',
        Description => To_String_Type ("Show branch information"));

   ---------------------------------------------------------------------------
   --  Commit subcommand option and flags
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Commit_Message_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("message"),
        Short_Name  => 'm',
        Description => To_String_Type ("Use the given message as the commit message"));

   Commit_All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("all"),
        Short_Name  => 'a',
        Description => To_String_Type ("Automatically stage modified and deleted files"));

   Commit_Amend_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => To_String_Type ("amend"), Description => To_String_Type ("Amend the previous commit"));

   ---------------------------------------------------------------------------
   --  Branch subcommand flags
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Branch_All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("all"),
        Short_Name  => 'a',
        Description => To_String_Type ("List both remote and local branches"));

   Branch_Delete_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("delete"), Short_Name => 'd', Description => To_String_Type ("Delete a branch"));

   Branch_Remote_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("remote"),
        Short_Name  => 'r',
        Description => To_String_Type ("List remote-tracking branches"));

   ---------------------------------------------------------------------------
   --  Remote subcommand flag
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Remote_Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Show remote URL after name"));

   ---------------------------------------------------------------------------
   --  Remote add positional arguments
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Remote_Add_Name_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Remote name"),
        Arity_In    => Args.Required_Single_Arity);

   Remote_Add_URL_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("url"),
        Description => To_String_Type ("Repository URL"),
        Arity_In    => Args.Required_Single_Arity);

   ---------------------------------------------------------------------------
   --  Remote remove positional argument
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Remote_Remove_Name_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Remote name to remove"),
        Arity_In    => Args.Required_Single_Arity);

   ---------------------------------------------------------------------------
   --  Remote list flag
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Remote_List_Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("verbose"), Short_Name => 'v', Description => To_String_Type ("Show remote URLs"));

   ---------------------------------------------------------------------------
   --  Stash push option and flag
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Stash_Push_Message_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name => To_String_Type ("message"), Short_Name => 'm', Description => To_String_Type ("Stash message"));

   Stash_Push_Keep_Index_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("keep-index"),
        Short_Name  => 'k',
        Description => To_String_Type ("Keep changes in the index"));

   ---------------------------------------------------------------------------
   --  Handler Procedures
   ---------------------------------------------------------------------------

   --  Root command handler (when no subcommand is given)
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

   --  Top-level subcommand handlers
   procedure Handle_Status (Context : in out Ctx.Execution_Context);
   procedure Handle_Commit (Context : in out Ctx.Execution_Context);
   procedure Handle_Branch (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Remote subcommand handlers (nested under "remote")
   ---------------------------------------------------------------------------

   --  mygit remote (no subcommand) - lists remotes
   procedure Handle_Remote (Context : in out Ctx.Execution_Context);

   --  mygit remote add <name> <url>
   procedure Handle_Remote_Add (Context : in out Ctx.Execution_Context);

   --  mygit remote remove <name>
   procedure Handle_Remote_Remove (Context : in out Ctx.Execution_Context);

   --  mygit remote list
   procedure Handle_Remote_List (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Stash subcommand handlers (nested under "stash")
   ---------------------------------------------------------------------------

   --  mygit stash (no subcommand) - lists stashes
   procedure Handle_Stash (Context : in out Ctx.Execution_Context);

   --  mygit stash push [-m <message>]
   procedure Handle_Stash_Push (Context : in out Ctx.Execution_Context);

   --  mygit stash pop
   procedure Handle_Stash_Pop (Context : in out Ctx.Execution_Context);

   --  mygit stash list
   procedure Handle_Stash_List (Context : in out Ctx.Execution_Context);

end Git_Like_App_Handlers;
