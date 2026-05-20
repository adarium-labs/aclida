-------------------------------------------------------------------------------
--  Git-Like App Handlers - Command Handlers for Git-Like CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Git_Like_App_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("verbose"), Short_Name => 'v', Description => To_String_Type ("Be more verbose"));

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

   Commit_Message_Option : constant Args.Argument_Access :=
     Strings.Create_Option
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

   Remote_Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Show remote URL after name"));

   Remote_Add_Name_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Remote name"),
        Arity_In    => Args.Required_Single_Arity);

   Remote_Add_URL_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("url"),
        Description => To_String_Type ("Repository URL"),
        Arity_In    => Args.Required_Single_Arity);

   Remote_Remove_Name_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Remote name to remove"),
        Arity_In    => Args.Required_Single_Arity);

   Remote_List_Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("verbose"), Short_Name => 'v', Description => To_String_Type ("Show remote URLs"));

   Stash_Push_Message_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name => To_String_Type ("message"), Short_Name => 'm', Description => To_String_Type ("Stash message"));

   Stash_Push_Keep_Index_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("keep-index"),
        Short_Name  => 'k',
        Description => To_String_Type ("Keep changes in the index"));

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Status (Context : in out Ctx.Execution_Context);
   procedure Handle_Commit (Context : in out Ctx.Execution_Context);
   procedure Handle_Branch (Context : in out Ctx.Execution_Context);
   procedure Handle_Remote (Context : in out Ctx.Execution_Context);
   procedure Handle_Remote_Add (Context : in out Ctx.Execution_Context);
   procedure Handle_Remote_Remove (Context : in out Ctx.Execution_Context);
   procedure Handle_Remote_List (Context : in out Ctx.Execution_Context);
   procedure Handle_Stash (Context : in out Ctx.Execution_Context);
   procedure Handle_Stash_Push (Context : in out Ctx.Execution_Context);
   procedure Handle_Stash_Pop (Context : in out Ctx.Execution_Context);
   procedure Handle_Stash_List (Context : in out Ctx.Execution_Context);

end Git_Like_App_Handlers;
