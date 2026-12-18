-------------------------------------------------------------------------------
--  Telemetry_Handlers - Command Handler Bodies
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;

package body Telemetry_Handlers is

   ---------------------------------------------------------------------------
   --  Handle_Deploy
   --
   --  The parser has already populated the captured handles for the deploy
   --  subcommand, and the telemetry hooks read those handles directly
   --  (FUNC-HCAA-005).  This body stores only the computed deployment result in
   --  metadata -- it is neither an argument nor a flag -- so the post-handler
   --  hook can report it.
   ---------------------------------------------------------------------------
   procedure Handle_Deploy (Context : in out Aclida.CLI.Context.Execution_Context) is
   begin
      --  Store only the computed result in metadata (not an argument). A new key takes a place only while the
      --  store has room: a full store is reported on standard error, and the result is not stored.
      if Ctx.Has_Metadata (Context, "deploy_result") or else Ctx.Metadata_Count (Context) < Ctx.Max_Metadata then
         Ctx.Set_Metadata (Context, "deploy_result", "success");
      else
         Ada.Text_IO.Put_Line (Ada.Text_IO.Standard_Error, "metadata store full: deploy_result not stored");
      end if;

      Ada.Text_IO.Put_Line ("Deploying to environment...");
   end Handle_Deploy;

   ---------------------------------------------------------------------------
   --  Handle_Status
   ---------------------------------------------------------------------------
   procedure Handle_Status (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Ada.Text_IO.Put_Line ("Status: all systems operational");
   end Handle_Status;

end Telemetry_Handlers;
