-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Context_Contract_Client
  with SPARK_Mode => On
is

   procedure Deduce_Truncated_Shape (Text : Aclida.UTF_8.UTF_8_String) is
   begin
      --  The statement of the public contract: the Post of Is_Prescribed_Cut for the result of Bounded_Failure_Text.
      pragma Assert (Aclida.CLI.Context.Is_Prescribed_Cut (Text, Aclida.CLI.Context.Bounded_Failure_Text (Text)));
   end Deduce_Truncated_Shape;

end Aclida.CLI.Context_Contract_Client;
