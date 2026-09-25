-------------------------------------------------------------------------------
--  Doc Producer Demo Handlers — Minimal Handlers for the Producer Example
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  doc_producer_demo exists to be EXPORTED, not executed: the registry is the
--  deliverable (`doc_producer_demo __dump-registry`), and every command below
--  carries only a minimal, real handler so the app dispatches like any other
--  example.  The doc-relevant information is in the registration metadata —
--  options, env bindings, exit codes, categories, topics — not in handler
--  behaviour.
--
-------------------------------------------------------------------------------

with Aclida.CLI.Context;

package Doc_Producer_Demo_Handlers is

   package Ctx renames Aclida.CLI.Context;

   --  Called when the app runs without a subcommand: prints the export hint.
   procedure Handle_Root (Context : in out Ctx.Execution_Context);

   --  `config` itself has no handler (parent command, children get/set).
   --  The nested commands print a one-line stand-in for real behaviour.
   procedure Handle_Config_Get (Context : in out Ctx.Execution_Context);
   procedure Handle_Config_Set (Context : in out Ctx.Execution_Context);

   procedure Handle_Serve (Context : in out Ctx.Execution_Context);
   procedure Handle_Collect (Context : in out Ctx.Execution_Context);
   procedure Handle_Sync (Context : in out Ctx.Execution_Context);

   --  Hidden command (_introspect): reachable, documented nowhere.  Its hidden
   --  state is exactly what the man renderer must exclude (FUNC-MAN-004).
   procedure Handle_Introspect (Context : in out Ctx.Execution_Context);

end Doc_Producer_Demo_Handlers;
