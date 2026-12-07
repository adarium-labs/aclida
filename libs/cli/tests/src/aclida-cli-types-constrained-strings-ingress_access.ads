-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test access to Add_Env_Ingress_Bounded of the generic Strings (test crate only).
--
--  @description
--  Add_Env_Ingress_Bounded is declared in the private part of Strings, which this generic child sees. It stores an
--  environment value with a length limit given by the test, so the length boundary is exercised with small texts.

generic
package Aclida.CLI.Types.Constrained.Strings.Ingress_Access is

   --  Stores Value in the environment argument Arg with its raw octets Raw. A text above Limit octets is refused on
   --  its length, before anything is stored; Outcome carries the result.
   procedure Store
     (Arg     : in out Aclida.CLI.Arguments.Abstract_Argument'Class;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

end Aclida.CLI.Types.Constrained.Strings.Ingress_Access;
