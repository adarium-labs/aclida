-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Env_Read_Seam
  with SPARK_Mode
is

   function Read (Name : String) return Aclida.OS_Ingress.Environment_Results.Result is
      Outcome : Aclida.OS_Ingress.Environment_Results.Result;
   begin
      Aclida.OS_Ingress.Read_Environment (Name, Outcome);
      return Outcome;
   end Read;

end Aclida.CLI.Env_Read_Seam;
