-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Types.Constrained.Strings.Ingress_Access is

   procedure Store
     (Arg     : in out Aclida.CLI.Arguments.Abstract_Argument'Class;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
   begin
      Add_Env_Ingress_Bounded (String_Environment_Variable (Arg), Value, Raw, Limit, Outcome);
   end Store;

end Aclida.CLI.Types.Constrained.Strings.Ingress_Access;
