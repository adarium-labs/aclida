-------------------------------------------------------------------------------
--  Showcase App Handlers — Spec
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Handler procedures for every subcommand, plus the hook procedures
--  registered against the named hook points (FUNC-HOOK-003).
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;
with Aclida.CLI.Hooks;

package Showcase_App_Handlers is

   package Ctx renames Aclida.CLI.Context;
   package Hks renames Aclida.CLI.Hooks;

   ---------------------------------------------------------------------------
   --  Command handlers
   ---------------------------------------------------------------------------

   procedure Handle_Root      (Context : in out Ctx.Execution_Context);
   procedure Handle_Install   (Context : in out Ctx.Execution_Context);
   procedure Handle_Remove    (Context : in out Ctx.Execution_Context);
   procedure Handle_Config_Get (Context : in out Ctx.Execution_Context);
   procedure Handle_Config_Set (Context : in out Ctx.Execution_Context);
   procedure Handle_Tag       (Context : in out Ctx.Execution_Context);
   procedure Handle_Stats     (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Hook procedures (named hook-point system — FUNC-HOOK-003 / 004 / 007)
   ---------------------------------------------------------------------------

   --  Global On_Pre_Handler hook: log the command path before any handler runs.
   procedure Log_Before_Handler
     (Context  : in out Ctx.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result);

   --  Per-command On_Post_Handler hook (attached to `install`).
   procedure Install_Audit_Hook
     (Context  : in out Ctx.Execution_Context;
      Hook_Ctx : in out Hks.Hook_Context;
      Result   : out Hks.Hook_Result);

end Showcase_App_Handlers;
