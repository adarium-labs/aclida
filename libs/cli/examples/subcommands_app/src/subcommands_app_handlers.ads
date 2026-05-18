-------------------------------------------------------------------------------
--  Subcommands App Handlers - Library-level Command Handlers
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Package: Subcommands_App_Handlers
--
--  Purpose: Library-level handler procedures and captured argument/flag
--    handles for the subcommands_app example.
--
--  Responsibilities:
--    * Declare all captured Argument_Access / Flag_Access handles shared
--      between the registration site (subcommands_app.adb) and the handler
--      bodies here, per FUNC-HCAA-001..005 and ADR-0015.
--    * Provide handler procedure bodies for each subcommand.
--
--  Design Notes:
--    All argument and flag values are read through captured handles.
--    No by-name context lookup (Ctx.Get_Argument / Get_Flag) is used.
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

package Subcommands_App_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;

   ---------------------------------------------------------------------------
   --  Captured handles — registration site: subcommands_app.adb
   --  @relation(FUNC-HCAA-001)
   ---------------------------------------------------------------------------

   --  Positional argument for "get <key>" and "set <key> ..."
   Key_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("key"),
        Description => To_String_Type ("Configuration key"),
        Arity_In    => Args.Required_Single_Arity);

   --  Positional argument for "set ... <value>"
   Value_Arg : constant Args.Argument_Access :=
     Args.New_Argument
       (Name        => To_String_Type ("value"),
        Description => To_String_Type ("Configuration value"),
        Arity_In    => Args.Required_Single_Arity);

   --  Flag for "list [--all]"
   All_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name => To_String_Type ("all"), Short_Name => 'a', Description => To_String_Type ("Show all values"));

   ---------------------------------------------------------------------------
   --  Handler Procedures
   ---------------------------------------------------------------------------

   --  Handler for "get <key>"
   procedure Handle_Get (Context : in out Ctx.Execution_Context);

   --  Handler for "set <key> <value>"
   procedure Handle_Set (Context : in out Ctx.Execution_Context);

   --  Handler for "list [--all]"
   procedure Handle_List (Context : in out Ctx.Execution_Context);

end Subcommands_App_Handlers;
