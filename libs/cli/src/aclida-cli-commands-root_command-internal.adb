-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command.Internal - Non-copying registry snapshot
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Ingress;

with Aclida.CLI.Terminal_Seam;

package body Aclida.CLI.Commands.Root_Command.Internal
  with SPARK_Mode => Off
is

   procedure Copy_Registry (Root : Root_Command_Access; Registry : out Aclida.CLI.Command.Command_Registry) is
   begin
      --  Assignment from the component, not from a function result: GNAT
      --  writes it straight into the destination, so no ~9 MB temporary
      --  lands in this frame (KI-037).
      Registry := Root.Registry;
   end Copy_Registry;

   function Run_With_Limit
     (Root_Cmd : Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Limit    : Natural;
      Stdout   : aliased in out Aclida.CLI.Terminal_Seam.Terminal;
      Stderr   : aliased in out Aclida.CLI.Terminal_Seam.Terminal) return Exit_Code
   is (Aclida.CLI.Commands.Root_Command.Run_With_Limit (Root_Cmd, Argv, Limit, Stdout, Stderr));

   function Oversized_Env_Diagnostic return Aclida.CLI.Diagnostics.Diagnostic is
   begin
      return Aclida.CLI.Diagnostics.Error ("invalid-env-value", To_String_Type (Aclida.CLI.Ingress.Oversized_Message));
   end Oversized_Env_Diagnostic;

end Aclida.CLI.Commands.Root_Command.Internal;
