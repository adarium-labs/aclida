-------------------------------------------------------------------------------
--  Package Manager Handlers - Command Handlers for Package Manager CLI
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Package_Manager_Handlers
--
--  Purpose: Library-level handler procedures and captured argument/flag
--    handles for the package_manager_app example.
--
--  Responsibilities:
--    * Declare all captured Argument_Access / Flag_Access handles shared
--      between the registration site (package_manager_app.adb) and the
--      handler bodies here, per FUNC-HCAA-001..005 and ADR-0015.
--    * Provide handler procedure bodies for each subcommand.
--
--  Design Notes:
--    All argument and flag values are read through captured handles.
--    No by-name context lookup (Ctx.Get_Argument / Get_Flag / Get_Option_Or)
--    is used anywhere in the handler bodies.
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

package Package_Manager_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;

   ---------------------------------------------------------------------------
   --  Global Flags (registered on root command)
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Increase output verbosity"),
        Category    => To_String_Type ("Output Options:"));

   Quiet_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("quiet"),
        Short_Name  => 'q',
        Description => To_String_Type ("Suppress non-essential output"),
        Category    => To_String_Type ("Output Options:"));

   Json_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("json"),
        Description => To_String_Type ("Output in JSON format"),
        Category    => To_String_Type ("Format Options:"));

   ---------------------------------------------------------------------------
   --  Install Command Arguments/Options
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Install_Package_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to install"),
        Arity_In    => Args.Required_Single_Arity);

   Install_Version_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name => To_String_Type ("version"), Description => To_String_Type ("Specific version to install"));

   Install_Dev_Flag : constant Args.Flag_Access :=
     Args.New_Flag (Long_Name => To_String_Type ("dev"), Description => To_String_Type ("Install as dev dependency"));

   ---------------------------------------------------------------------------
   --  Remove Command Arguments
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Remove_Package_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to remove"),
        Arity_In    => Args.Required_Single_Arity);

   ---------------------------------------------------------------------------
   --  Search Command Arguments/Options
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Search_Query_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("query"),
        Description => To_String_Type ("Search query"),
        Arity_In    => Args.Required_Single_Arity);

   Search_Limit_Option : constant Args.Argument_Access :=
     Args.New_Option
       (Long_Name   => To_String_Type ("limit"),
        Short_Name  => 'l',
        Description => To_String_Type ("Maximum results to show (default: 10)"));

   ---------------------------------------------------------------------------
   --  List Command Flags
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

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

   ---------------------------------------------------------------------------
   --  Info Command Arguments
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   Info_Package_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("package"),
        Description => To_String_Type ("Package name to show info for"),
        Arity_In    => Args.Required_Single_Arity);

   ---------------------------------------------------------------------------
   --  Handler Procedures
   ---------------------------------------------------------------------------

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Install (Context : in out Ctx.Execution_Context);
   procedure Handle_Remove (Context : in out Ctx.Execution_Context);
   procedure Handle_Search (Context : in out Ctx.Execution_Context);
   procedure Handle_List (Context : in out Ctx.Execution_Context);
   procedure Handle_Info (Context : in out Ctx.Execution_Context);
   procedure Handle_Update (Context : in out Ctx.Execution_Context);

end Package_Manager_Handlers;
