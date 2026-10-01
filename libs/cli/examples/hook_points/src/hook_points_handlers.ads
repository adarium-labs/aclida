-------------------------------------------------------------------------------
--  Hook Points Handlers - Procedure Definitions for Hook Points Example
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package defines all hook procedures and command handlers for the
--  hook_points_example. Procedures are declared at library level because
--  'Access references are taken for Hook_Procedure and Handler_Procedure
--  access types, which require accessibility level 0 (library-level).
--
--  Hook procedures follow the Hook_Procedure signature:
--    procedure (Context : in out Execution_Context;
--               Hook_Ctx : in out Hook_Context;
--               Result   : out Hook_Result)
--
--  Command handlers follow the Handler_Procedure signature:
--    procedure (Context : in out Execution_Context)
--
--  Requirements: FUNC-HOOK-001..007
--
-------------------------------------------------------------------------------

with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Hook_Points_Handlers is

   package Hks renames Aclida.CLI.Hooks;
   package Ctx renames Aclida.CLI.Context;
   package Args renames Aclida.CLI.Arguments;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;

   ---------------------------------------------------------------------------
   --  Captured Handles for Arguments and Options
   --
   --  These are library-level constants following the captured-handle pattern
   --  (FUNC-HCAA-001..005). Registration handles == execution handles.
   ---------------------------------------------------------------------------

   --  Positional argument: the target environment (production, staging, dev)
   --  @relation(FUNC-HCAA-001)
   Environment_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("env"),
        Description => To_String_Type ("Target environment (production, staging, dev)"),
        Arity_In    => Args.Required_Single_Arity);

   --  Dry-run flag: skip actual deployment, just show what would happen
   --  @relation(FUNC-HCAA-001)
   Dry_Run_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("dry-run"),
        Short_Name  => 'd',
        Description => To_String_Type ("Show what would be deployed without deploying"));

   --  Verbose flag: enable detailed output
   --  @relation(FUNC-HCAA-001)
   Verbose_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("verbose"),
        Short_Name  => 'v',
        Description => To_String_Type ("Enable verbose output"));

   ---------------------------------------------------------------------------
   --  Named Hook Point Procedures (FUNC-HOOK-003, FUNC-HOOK-004)
   --
   --  Each hook follows the Hook_Procedure signature:
   --    (Context : in out Execution_Context;
   --     Hook_Ctx : in out Hook_Context;
   --     Result   : out Hook_Result)
   ---------------------------------------------------------------------------

   --  (a) On_Initialize: Global hook for app startup and config loading.
   --  Runs before parsing (Guaranteed category).
   --  @relation(FUNC-HOOK-006)
   procedure On_Initialize_Load_Config
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  (b) On_Finalize: Global hook for statistics and cleanup.
   --  Runs after everything else (Guaranteed category; fires on error).
   --  @relation(FUNC-HOOK-006)
   procedure On_Finalize_Print_Stats
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  On_Parse_Error: global event hook, fired when the command line cannot
   --  be parsed (before On_Finalize).  @relation(FUNC-HOOK-006)
   procedure On_Parse_Error_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  (c) On_Pre_Handler: Per-command authentication check for 'deploy'.
   --  Demonstrates per-command hook registration (Lifecycle category).
   --  @relation(FUNC-HOOK-003)
   procedure On_Pre_Handler_Auth_Check
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  (d) On_Validation_Success: Global hook to log validated arguments.
   --  Fires after all argument validation passes (Lifecycle category).
   --  @relation(FUNC-HOOK-002)
   procedure On_Validation_Success_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  (e) On_Pre_Handler: Dry-run short-circuit for 'deploy'.
   --  Returns Hook_Short_Circuit when --dry-run is set, demonstrating how
   --  to skip the remaining hooks at a lifecycle point (the handler still
   --  runs; Short_Circuit does not cancel the next phase).
   --  @relation(FUNC-HOOK-004)
   procedure On_Pre_Handler_Dry_Run_Check
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  On_Post_Handler: Global hook for post-deployment reporting.
   --  Reads metadata written by handlers to produce output.
   procedure On_Post_Handler_Report
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   ---------------------------------------------------------------------------
   --  Command Handlers
   ---------------------------------------------------------------------------

   --  Handler for 'deploy' command -- the main deployment action
   procedure Handle_Deploy (Context : in out Ctx.Execution_Context);

   --  Handler for 'rollback' command
   procedure Handle_Rollback (Context : in out Ctx.Execution_Context);

   --  Handler for 'status' command
   procedure Handle_Status (Context : in out Ctx.Execution_Context);

end Hook_Points_Handlers;
