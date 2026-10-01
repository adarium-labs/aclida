--------------------------------------------------------------------------------
--  Hook Points Example -- Expanded Hook Points API Demonstration
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------
--
--  This example demonstrates the named hook points system from
--  Aclida.CLI.Hooks and Aclida.CLI.Execution (FUNC-HOOK-001..007).
--
--  Hook pipeline demonstrated:
--    On_Initialize -> On_Pre_Parse -> [parse] -> On_Post_Parse ->
--    [validate] -> On_Validation_Success / On_Validation_Failure ->
--    On_Pre_Handler -> [handler] -> On_Post_Handler -> On_Finalize
--
--  Features shown (see Hook_Points_Handlers for procedure bodies):
--    a. On_Initialize hook  -- startup banner, config loading
--    b. On_Finalize hook    -- deployment statistics, cleanup
--    c. On_Pre_Handler hook -- authentication / pre-flight check (per-command)
--    d. On_Validation_Success hook -- log validated arguments
--    e. Hook_Result         -- Hook_Continue, Hook_Short_Circuit, Hook_Error
--    f. Hook_Context        -- scope-limited key/value data flow between hooks
--
--  Command structure:
--    deploy <env>            -- deploy to environment (production, staging, dev)
--    deploy rollback <env>  -- rollback a deployment
--    deploy status <env>    -- check deployment status
--
--  Requirements: FUNC-HOOK-001, FUNC-HOOK-002, FUNC-HOOK-003,
--                FUNC-HOOK-004, FUNC-HOOK-005, FUNC-HOOK-006, FUNC-HOOK-007
--
--  Usage:
--    alr build && ./bin/hook_points_example production
--    alr build && ./bin/hook_points_example staging --dry-run
--    alr build && ./bin/hook_points_example rollback production
--    alr build && ./bin/hook_points_example status staging
--    alr build && ./bin/hook_points_example --help
--
--------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types; use String_Types;

with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Execution;
with Aclida.CLI.Hooks;

with Hook_Points_Handlers;

procedure Hook_Points_Example is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Cmd renames Aclida.CLI.Command;
   package Exe renames Aclida.CLI.Execution;
   package Hks renames Aclida.CLI.Hooks;
   package Handler renames Hook_Points_Handlers;

   ---------------------------------------------------------------------------
   --  Create Root Command (deploy <env>)
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name => To_String_Type ("deploy"), Description => To_String_Type ("Deploy applications to environments"));

   --  Subcommands for rollback and status
   Rollback_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("rollback"), To_String_Type ("Roll back a deployment"));

   Status_Cmd : Cmd.Command :=
     Cmd.Make_Direct_Command (To_String_Type ("status"), To_String_Type ("Check deployment status"));

   --  Command IDs for per-command hook registration
   Deploy_Id   : Cmd.Command_Id;
   Rollback_Id : Cmd.Command_Id;
   Status_Id   : Cmd.Command_Id;

   Exit_Status : Root.Exit_Code;

begin
   --  Hook_Points_Example
   ---------------------------------------------------------------------------
   --  Application Metadata
   ---------------------------------------------------------------------------
   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));
   Root.Set_Long_Description
     (App,
      To_String_Type
        ("A deploy CLI demonstrating the Aclida named hook points system."
         & ASCII.LF
         & "Hook pipeline: On_Initialize -> On_Pre_Parse -> [parse] ->"
         & ASCII.LF
         & "On_Post_Parse -> [validate] -> On_Validation_Success ->"
         & ASCII.LF
         & "On_Pre_Handler -> [handler] -> On_Post_Handler -> On_Finalize"));

   ---------------------------------------------------------------------------
   --  Configure Root Command (direct mode: deploy <env>)
   ---------------------------------------------------------------------------
   Root.Set_Direct_Mode (App);
   Root.Add_Option (App, Handler.Environment_Arg);
   Root.Add_Flag (App, Handler.Dry_Run_Flag);
   Root.Add_Flag (App, Handler.Verbose_Flag);

   ---------------------------------------------------------------------------
   --  Add Subcommands
   ---------------------------------------------------------------------------
   Root.Add_Subcommand (App, Rollback_Cmd, Rollback_Id, Handler.Handle_Rollback'Access);
   Root.Add_Flag (App, Rollback_Id, Handler.Verbose_Flag);
   Root.Add_Option (App, Rollback_Id, Handler.Environment_Arg);

   Root.Add_Subcommand (App, Status_Cmd, Status_Id, Handler.Handle_Status'Access);
   Root.Add_Flag (App, Status_Id, Handler.Verbose_Flag);
   Root.Add_Option (App, Status_Id, Handler.Environment_Arg);

   --  Get Deploy_Id for per-command hook registration
   Root.Set_Handler (App, Handler.Handle_Deploy'Access);
   Deploy_Id := Root.Get_Command_Id (App);

   ---------------------------------------------------------------------------
   --  Register Named Hook Points via Root_Command
   --
   --  This is the core of the example: registering hooks at named lifecycle
   --  points using the expanded Aclida.CLI.Hooks API.
   --
   --  Root.Register_Global_Hook and Root.Register_Hook store hooks directly
   --  on the Root_Command's internal Execution_Engine, so they are invoked
   --  at the appropriate lifecycle points during Root.Run().
   --
   --  Hook categories determine short-circuit behaviour:
   --    Guaranteed -- On_Initialize, On_Finalize: always run, stop only on Error
   --    Lifecycle  -- others: stop on Error or Short_Circuit
   --    Event      -- error paths: always invoke all hooks regardless
   --
   --  Priority determines execution order (lower = first).
   --  Global hooks (Command_Id = No_Command) apply to all commands;
   --  per-command hooks apply only to the specified command.
   ---------------------------------------------------------------------------

   --  (a) On_Initialize: Global hook for app startup and config loading.
   --  Priority 10 -- runs before default-priority hooks.
   --  Guaranteed category: Short_Circuit is treated as Continue.
   --  @relation(FUNC-HOOK-006)
   Root.Register_Global_Hook
     (Root => App, Hook_Point => Hks.On_Initialize, Hook => Handler.On_Initialize_Load_Config'Access, Priority => 10);

   --  (b) On_Finalize: Global hook for statistics and cleanup.
   --  Priority 90 -- runs after most other hooks.
   --  Guaranteed category: fires even on error paths.
   --  @relation(FUNC-HOOK-006)
   Root.Register_Global_Hook
     (Root => App, Hook_Point => Hks.On_Finalize, Hook => Handler.On_Finalize_Print_Stats'Access, Priority => 90);

   --  On_Parse_Error: Global event hook on a rejected command line.
   --  @relation(FUNC-HOOK-006)
   Root.Register_Global_Hook
     (Root => App, Hook_Point => Hks.On_Parse_Error, Hook => Handler.On_Parse_Error_Log'Access, Priority => 50);

   --  (d) On_Validation_Success: Global hook to log validated arguments.
   --  Priority 50 -- default ordering.
   --  Lifecycle category: can short-circuit if needed.
   --  @relation(FUNC-HOOK-002)
   Root.Register_Global_Hook
     (Root       => App,
      Hook_Point => Hks.On_Validation_Success,
      Hook       => Handler.On_Validation_Success_Log'Access,
      Priority   => 50);

   --  (c) On_Pre_Handler: Per-command hook for 'deploy' only.
   --  Priority 10 -- authentication check runs first.
   --  Lifecycle category: can return Hook_Error to abort.
   --  @relation(FUNC-HOOK-003)
   Root.Register_Hook
     (Root       => App,
      Hook_Point => Hks.On_Pre_Handler,
      Hook       => Handler.On_Pre_Handler_Auth_Check'Access,
      Command_Id => Deploy_Id,
      Priority   => 10);

   --  (e) On_Pre_Handler: Dry-run short-circuit for 'deploy'.
   --  Priority 20 -- runs after auth check.
   --  Returns Hook_Short_Circuit when --dry-run is set.
   --  @relation(FUNC-HOOK-004)
   Root.Register_Hook
     (Root       => App,
      Hook_Point => Hks.On_Pre_Handler,
      Hook       => Handler.On_Pre_Handler_Dry_Run_Check'Access,
      Command_Id => Deploy_Id,
      Priority   => 20);

   --  On_Post_Handler: Global hook for post-deployment reporting.
   --  Priority 50 -- default ordering.
   Root.Register_Global_Hook
     (Root => App, Hook_Point => Hks.On_Post_Handler, Hook => Handler.On_Post_Handler_Report'Access, Priority => 50);

   ---------------------------------------------------------------------------
   --  Run Application
   ---------------------------------------------------------------------------
   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Hook_Points_Example;
