-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Stored_String_Vectors;
with Aclida.CLI.Types;

package body Aclida.CLI.Arguments.Ingress_Access is

   function Accepted (Text : String; Limit : Natural) return Boolean is
      Values  : Aclida.CLI.Stored_String_Vectors.Vector;
      Outcome : Aclida.CLI.Types.Validation_Result;
   begin
      Store_Ingress (Values, String_Types.To_String_Type (Text), Text, Ingress_Text_Limit (Limit), Outcome);
      return Aclida.CLI.Types.Validation_Results.Is_Ok (Outcome);
   end Accepted;

end Aclida.CLI.Arguments.Ingress_Access;
