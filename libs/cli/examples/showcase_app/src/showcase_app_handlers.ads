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

   procedure Handle_Root (Context : in out Ctx.Execution_Context);
   procedure Handle_Install (Context : in out Ctx.Execution_Context);
   procedure Handle_Remove (Context : in out Ctx.Execution_Context);
   procedure Handle_Config_Get (Context : in out Ctx.Execution_Context);
   procedure Handle_Config_Set (Context : in out Ctx.Execution_Context);
   procedure Handle_Tag (Context : in out Ctx.Execution_Context);
   procedure Handle_Stats (Context : in out Ctx.Execution_Context);

   ---------------------------------------------------------------------------
   --  Hook procedures (named hook-point system — FUNC-HOOK-003 / 004 / 007)
   ---------------------------------------------------------------------------
   --
   --  One hook per named point, mirroring the pivot showcase document so the
   --  rendered hook documentation shows the full demonstration surface.

   --  Global On_Initialize: application-level setup before any parsing.
   procedure Setup_Audit_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Pre_Parse: argv-level shortcut expansion before lexing.
   procedure Expand_Shortcuts_Pre_Parse
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Parse_Error: lexer/parser diagnostics surface.
   procedure Report_Parse_Error
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Validation_Success: log the resolved value set.
   procedure Log_Validation_Success
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Validation_Failure: surface typed-rule violations.
   procedure Render_Validation_Failure
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Command_Not_Found: nearest-command suggestion surface.
   procedure Suggest_Command_On_Not_Found
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Finalize: guaranteed teardown, flush the audit log.
   procedure Flush_Audit_Log
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Global On_Pre_Handler hook: log the command path before any handler runs.
   procedure Log_Before_Handler
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Per-command On_Post_Handler hook (attached to `install`).
   procedure Install_Audit_Hook
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

   --  Per-command On_Post_Parse hook (attached to `install`): fold
   --  delimiter-separated --tag values into the tagged set.
   procedure Install_Fold_Tags
     (Context : in out Ctx.Execution_Context; Hook_Ctx : in out Hks.Hook_Context; Result : out Hks.Hook_Result);

end Showcase_App_Handlers;
