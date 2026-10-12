-------------------------------------------------------------------------------
--  Telemetry Hook Example - Hooks Accessing Command Data
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This example answers the question:
--    "Can a hook access data from the command?"
--
--  ANSWER: YES.
--
--  Every hook receives an Execution_Context parameter that contains:
--    * Command identity      - Get_Command_Name, Get_Command_Id, Get_Command_Path
--    * Execution state       - Get_Phase, Has_Error, Get_Error_Message
--    * Exit code             - Get_Exit_Code
--    * Metadata              - Get_Metadata, Has_Metadata, Set_Metadata
--    * Unknown params        - Unknown_Parameter_Count, Get_Unknown_Parameter
--
--  Option and flag values are read through the captured handles declared in
--  Telemetry_Handlers, not through Execution_Context (ADR-0015).
--
--  This example demonstrates three telemetry hooks:
--    1. On_Validation_Success - reads command name early in pipeline
--    2. On_Post_Handler       - reads command name, phase, error state and (for
--                               deploy) env / --dry-run / --verbose after the
--                               handler completes
--    3. On_Finalize           - reads exit code and final error status
--
--  The telemetry configuration (endpoint, event names, verbosity) is
--  centralised in Telemetry_Config per FUNC-CONF-001.
--
--  Requirements:
--    FUNC-HOOK-001..007  - expanded hook points
--    FUNC-CONF-001       - centralised configuration
--
--  Usage:
--    ./bin/telemetry_hook_example deploy production --verbose
--    ./bin/telemetry_hook_example deploy staging --dry-run
--    ./bin/telemetry_hook_example status
-------------------------------------------------------------------------------

with Ada.Command_Line;

with String_Types; use String_Types;
with Aclida.CLI.Command;
with Aclida.CLI.Commands.Root_Command;
with Aclida.CLI.Hooks;

with Telemetry_Handlers;
with Telemetry_Hooks;

procedure Telemetry_Hook_Example is

   package Cmd renames Aclida.CLI.Command;
   package Root renames Aclida.CLI.Commands.Root_Command;
   package Hks renames Aclida.CLI.Hooks;
   package Handler renames Telemetry_Handlers;

   ---------------------------------------------------------------------------
   --  Application Setup
   ---------------------------------------------------------------------------

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("telemetry_demo"),
        Description => To_String_Type ("Demo: hooks reading command data"),
        Handler     => Handler.Handle_Status'Access);

   Exit_Status : Root.Exit_Code;

   --  Subcommand definitions
   Deploy_Cmd : Cmd.Command :=
     Cmd.Make_Command (To_String_Type ("deploy"), To_String_Type ("Deploy to an environment"));
   Status_Cmd : Cmd.Command := Cmd.Make_Command (To_String_Type ("status"), To_String_Type ("Check system status"));

   Deploy_Id : Cmd.Command_Id;
   Status_Id : Cmd.Command_Id;

begin

   Root.Set_Version (App, To_String_Type ("1.0.0"));
   Root.Add_Author (App, To_String_Type ("Aclida Contributors"));

   ---------------------------------------------------------------------------
   --  Register Telemetry Hooks on Root_Command's Engine
   ---------------------------------------------------------------------------
   --  These hooks read command data from Execution_Context and emit
   --  telemetry events.  They demonstrate that hooks have full read
   --  access to command identity, options, and execution state.
   --
   --  Using Root.Register_Global_Hook stores hooks on the same engine
   --  that Root.Run uses, so they fire at the appropriate lifecycle
   --  points during command execution.

   --  1. Validation success - log which command passed validation
   Root.Register_Global_Hook
     (Root       => App,
      Hook_Point => Hks.On_Validation_Success,
      Hook       => Telemetry_Hooks.Telemetry_On_Validation_Success'Access,
      Priority   => 10);

   --  2. Post-handler - log command execution with option values
   Root.Register_Global_Hook
     (Root       => App,
      Hook_Point => Hks.On_Post_Handler,
      Hook       => Telemetry_Hooks.Telemetry_On_Post_Handler'Access,
      Priority   => 10);

   --  3. Finalize - log final outcome (exit code, error status)
   Root.Register_Global_Hook
     (Root => App, Hook_Point => Hks.On_Finalize, Hook => Telemetry_Hooks.Telemetry_On_Finalize'Access, Priority => 10);

   ---------------------------------------------------------------------------
   --  Register Subcommands
   ---------------------------------------------------------------------------

   Root.Add_Subcommand (App, Deploy_Cmd, Deploy_Id, Handler.Handle_Deploy'Access);

   --  Register captured handles for the deploy subcommand.
   --  These are read by the handler and by the telemetry hooks through the
   --  same handles, not through metadata (FUNC-HCAA-001..005, FUNC-HOOK-004).
   Root.Add_Option (App, Deploy_Id, Handler.Environment_Arg);
   Root.Add_Flag (App, Deploy_Id, Handler.Dry_Run_Flag);
   Root.Add_Flag (App, Deploy_Id, Handler.Verbose_Flag);

   Root.Add_Subcommand (App, Status_Cmd, Status_Id, Handler.Handle_Status'Access);

   ---------------------------------------------------------------------------
   --  Run
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Verify hooks are registered on Root_Command's engine
   ---------------------------------------------------------------------------
   pragma
     Assert
       (Root.Get_Hook_Count (App, Hks.On_Validation_Success) = 1, "On_Validation_Success hook should be registered");
   pragma Assert (Root.Get_Hook_Count (App, Hks.On_Post_Handler) = 1, "On_Post_Handler hook should be registered");
   pragma Assert (Root.Get_Hook_Count (App, Hks.On_Finalize) = 1, "On_Finalize hook should be registered");

   Exit_Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Exit_Status));

end Telemetry_Hook_Example;
