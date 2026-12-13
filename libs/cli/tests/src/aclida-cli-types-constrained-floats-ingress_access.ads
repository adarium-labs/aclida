-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test access to the private String_Type ingress of the generic Floats (test crate only).
--
--  @description
--  Add_Text_Within_Limit and Add_Ingress_Within_Limit are declared in the private part of Floats, which this
--  generic child sees. They take the length limit as a parameter, so the length boundary of the String_Type ingress
--  is exercised with small texts instead of the ingress limit.

with String_Types; use String_Types;

generic
package Aclida.CLI.Types.Constrained.Floats.Ingress_Access is

   --  The String_Type text ingress (Add_Value_From_String): a text above Limit octets is refused on its length
   --  before it is converted, and the argument is not modified; Outcome carries the result.
   --  Store_Ingress is the ingress with its raw octets Raw (Add_Value_From_Ingress).
   procedure Store_Text
     (Arg     : in out Float_Argument;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Float_Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Text
     (Arg     : in out Float_Option;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Float_Option;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Text
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

   procedure Store_Ingress
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result);

end Aclida.CLI.Types.Constrained.Floats.Ingress_Access;
