-------------------------------------------------------------------------------
--  aclida_docgen - Command_Handlers: library-level dispatch sink (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida_Docgen.Command_Handlers
  with SPARK_Mode => Off
is

   procedure Handle_Parse (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);
   begin
      Ran := True;
   end Handle_Parse;

   procedure Reset is
   begin
      Ran := False;
   end Reset;

end Aclida_Docgen.Command_Handlers;
