-------------------------------------------------------------------------------
--  Telemetry_Hooks - Hook Procedures that Access Command Data
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  This package demonstrates that hooks CAN read command data in two ways:
--
--    1. Through Execution_Context accessors (command name, phase, errors,
--       exit code, metadata) — always available regardless of package scope.
--    2. Through captured Argument_Access / Flag_Access handles — available
--       when the hook package can see the handles defined by the user
--       (FUNC-VCAR-XXX / FUNC-HCAA-005).
--
--  The On_Post_Handler hook below demonstrates pattern #2 for the 'deploy'
--  subcommand: it reads the env argument, --dry-run flag, and --verbose flag
--  directly from the handles defined in Telemetry_Handlers, WITHOUT using
--  Execution_Context metadata for argument values.
--
--  Requirements: FUNC-HOOK-003 (named hook points)
--                 FUNC-HOOK-004 (hook result / context)
--                 FUNC-HOOK-006 (global lifecycle hooks)
--                 FUNC-HOOK-007 (hook composition)
--                 FUNC-CONF-001 (centralised configuration)
--                 FUNC-VCAR-XXX (captured-handle argument access)
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with Aclida.CLI.Hooks;
with String_Types; use String_Types;

package Telemetry_Hooks is

   --  -----------------------------------------------------------------------
   --  On_Post_Handler Hook
   --  -----------------------------------------------------------------------
   --  Fires after the command handler completes.  Reads the command name,
   --  option values, and execution phase, then emits a telemetry event.
   --
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-004) @relation(FUNC-HOOK-006)
   procedure Telemetry_On_Post_Handler
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result);

   --  -----------------------------------------------------------------------
   --  On_Finalize Hook
   --  -----------------------------------------------------------------------
   --  Fires at application teardown.  Reads the final exit code and error
   --  state, then emits a finalisation telemetry event.
   --
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-004) @relation(FUNC-HOOK-006)
   procedure Telemetry_On_Finalize
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result);

   --  -----------------------------------------------------------------------
   --  On_Validation_Success Hook
   --  -----------------------------------------------------------------------
   --  Fires after validation succeeds.  Demonstrates reading the command
   --  name early in the pipeline.
   --
   --  @relation(FUNC-HOOK-002) @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-004)
   procedure Telemetry_On_Validation_Success
     (Context  : in out Aclida.CLI.Context.Execution_Context;
      Hook_Ctx : in out Aclida.CLI.Hooks.Hook_Context;
      Result   : out Aclida.CLI.Hooks.Hook_Result);

end Telemetry_Hooks;
