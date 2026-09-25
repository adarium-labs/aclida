-------------------------------------------------------------------------------
--  Doc Producer Demo Handlers — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  One-line stand-in bodies.  The purpose of this example is the registry
--  metadata that `__dump-registry` exports, not command behaviour.
--
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Doc_Producer_Demo_Handlers is

   package IO renames Ada.Text_IO;

   procedure Handle_Root (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("doc_producer_demo is a documentation producer; nothing to execute.");
      IO.Put_Line ("Export the registry with: doc_producer_demo __dump-registry");
   end Handle_Root;

   procedure Handle_Config_Get (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("config get: stand-in handler (would print the configuration value).");
   end Handle_Config_Get;

   procedure Handle_Config_Set (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("config set: stand-in handler (would store the configuration value).");
   end Handle_Config_Set;

   procedure Handle_Serve (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("serve: stand-in handler (would run the demo document server).");
   end Handle_Serve;

   procedure Handle_Collect (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("collect: stand-in handler (would gather the given paths).");
   end Handle_Collect;

   procedure Handle_Sync (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("sync: stand-in handler (would synchronise document sources).");
   end Handle_Sync;

   procedure Handle_Introspect (Context : in out Ctx.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      IO.Put_Line ("_introspect: hidden stand-in handler (invisible in help and man pages).");
   end Handle_Introspect;

end Doc_Producer_Demo_Handlers;
