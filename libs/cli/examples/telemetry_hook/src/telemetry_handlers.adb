-------------------------------------------------------------------------------
--  Telemetry_Handlers - Command Handler Bodies
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Ada.Text_IO;
with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with String_Types; use String_Types;

package body Telemetry_Handlers is

    ---------------------------------------------------------------------------
   --  Handle_Deploy
   --
   --  Reads argument values through captured handles (FUNC-HCAA-005).
   --  No metadata is written for option/flag values; telemetry hooks read
   --  those directly via the same captured handles (FUNC-VCAR-XXX).
   --
   --  Only computed values (e.g. deployment result) are stored in metadata
   --  since they are not arguments or flags.
   ---------------------------------------------------------------------------
    procedure Handle_Deploy (Context : in out Aclida.CLI.Context.Execution_Context) is
       pragma Unreferenced (Context);
    begin
       --  Read argument values through captured handles (FUNC-HCAA-002).
       --  The handles are populated by the parser; telemetry hooks read
       --  them directly -- no metadata bridge required.

       --  Store only the computed result in metadata (not an argument).
       Aclida.CLI.Context.Set_Metadata (Context, To_String_Type ("deploy_result"), To_String_Type ("success"));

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
