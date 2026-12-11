-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test access to the private Add_Raw of the generic Integers (test crate only).
--
--  @description
--  Add_Raw is declared in the private part of Integers, which this generic child sees. It takes the length limit
--  as a parameter, so the length boundary is exercised with small texts instead of the ingress limit.

with Aclida.UTF_8;

generic
package Aclida.CLI.Types.Constrained.Integers.Ingress_Access is

   --  Parses Value and stores it in the argument with its raw octets Raw. A text above Limit octets is refused on its
   --  length before anything is stored; Outcome carries the result.
   procedure Store
     (Arg     : in out Integer_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store
     (Arg     : in out Integer_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store
     (Arg     : in out Integer_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

end Aclida.CLI.Types.Constrained.Integers.Ingress_Access;
