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
with String_Types; use String_Types;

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

   --  The String_Type text ingress (Add_Value_From_String): a text above Limit octets is refused on its length
   --  before it is converted, and the argument is not modified.  Store_Ingress is the ingress with its raw octets Raw.
   procedure Store_Text
     (Arg     : in out Integer_Argument;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Integer_Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Text
     (Arg     : in out Integer_Option;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Integer_Option;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Text
     (Arg     : in out Integer_Environment_Variable;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Integer_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

end Aclida.CLI.Types.Constrained.Integers.Ingress_Access;
