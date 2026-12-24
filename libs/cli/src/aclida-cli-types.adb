-------------------------------------------------------------------------------
--  Aclida.CLI.Types - Type System Architecture for CLI Arguments (Body)
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;

package body Aclida.CLI.Types
  with SPARK_Mode
is

   package Seam renames Aclida.CLI.Text_Seam;

   ---------------------------------------------------------------------------
   --  Validation Result Convenience Functions
   ---------------------------------------------------------------------------

   function Validation_Success return Validation_Result is
   begin
      return Validation_Results.Success (True);
   end Validation_Success;

   function Validation_Failure (Message : Aclida.UTF_8.UTF_8_String) return Validation_Result is
   begin
      return Validation_Results.Failure (Aclida.Errors.Make_Error (Message));
   end Validation_Failure;

   ---------------------------------------------------------------------------
   --  Parse_Results Generic Body
   ---------------------------------------------------------------------------

   package body Parse_Results is

      function Failure (Message : String_Type) return Result is
      begin
         return Impl.Failure (Seam.Make_Error (Message));
      end Failure;

   end Parse_Results;

end Aclida.CLI.Types;
