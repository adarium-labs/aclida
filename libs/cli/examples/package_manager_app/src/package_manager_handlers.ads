-------------------------------------------------------------------------------
--  Package Manager Handlers - Command Handlers for Package Manager CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Package_Manager_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   type Result_Limit is range 1 .. 100;
   package Limit_Options is new Aclida.CLI.Types.Constrained.Integers (T => Result_Limit);

   --  Help-category constants.  Sites reference these by 'Access to avoid
   --  silently spawning new sections from typos.
   Output_Options_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Output Options:"),
      Description => To_String_Type ("control verbosity and output level"));
   Format_Options_Cat_Storage : aliased constant Args.Category_Description :=
     (Name => To_String_Type ("Format Options:"), Description => Empty_String);

   --  Command-category constants (also at library level so 'Access references
   --  outlive the main procedure stack frame).
   Package_Commands_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Package Commands:"),
      Description => To_String_Type ("modify your installed packages"));
   Discovery_Commands_Cat_Storage : aliased constant Args.Category_Description :=
     (Name        => To_String_Type ("Discovery Commands:"),
      Description =>
        To_String_Type
          ("query the package index and inspect metadata"
           & ASCII.LF
           & "(see also: pkg help <command>)"));

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Increase output verbosity"),
        Category    => Output_Options_Cat_Storage'Access);

   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("quiet"),
        Short_Name  => 'q',
        Description => To_String_Type ("Suppress non-essential output"),
        Category    => Output_Options_Cat_Storage'Access);

   Json_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("json"),
        Description => To_String_Type ("Output in JSON format"),
        Category    => Format_Options_Cat_Storage'Access);

   Install_Package_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to install"),
        Arity_In    => Args.Required_Single_Arity);

   Install_Version_Option : constant Args.Argument_Access :=
     Strings.Create_Option
       (Long_Name => To_String_Type ("version"), Description => To_String_Type ("Specific version to install"));

   Install_Dev_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => To_String_Type ("dev"), Description => To_String_Type ("Install as dev dependency"));

   Remove_Package_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to remove"),
        Arity_In    => Args.Required_Single_Arity);

   Search_Query_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("query"),
        Description => To_String_Type ("Search query"),
        Arity_In    => Args.Required_Single_Arity);

   Search_Limit_Option : constant Args.Argument_Access :=
     Limit_Options.Create_Option
       (Long_Name   => To_String_Type ("limit"),
        Short_Name  => 'l',
        Description => To_String_Type ("Maximum results to show"),
        Default     => 10);

   List_Installed_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("installed"),
        Short_Name  => 'i',
        Description => To_String_Type ("Show only installed packages"));

   List_Available_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("available"),
        Short_Name  => 'a',
        Description => To_String_Type ("Show all available packages"));

   Info_Package_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to show info for"),
        Arity_In    => Args.Required_Single_Arity);

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Install (Context : in out Ctx.Execution_Context);
   procedure Handle_Remove (Context : in out Ctx.Execution_Context);
   procedure Handle_Search (Context : in out Ctx.Execution_Context);
   procedure Handle_List (Context : in out Ctx.Execution_Context);
   procedure Handle_Info (Context : in out Ctx.Execution_Context);
   procedure Handle_Update (Context : in out Ctx.Execution_Context);

end Package_Manager_Handlers;
