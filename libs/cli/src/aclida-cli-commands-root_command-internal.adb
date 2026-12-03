-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command.Internal - Non-copying registry snapshot
--  (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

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
      Stdout   : aliased in out Aclida.Terminal.Terminal;
      Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code
   is (Aclida.CLI.Commands.Root_Command.Run_With_Limit (Root_Cmd, Argv, Limit, Stdout, Stderr));

end Aclida.CLI.Commands.Root_Command.Internal;
