-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Ingress
  with SPARK_Mode
is

   function Length_OK (Length : Natural; Limit : Natural) return Boolean is
   begin
      return Length <= Limit;
   end Length_OK;

end Aclida.CLI.Ingress;
