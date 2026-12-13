-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Types.Constrained.Floats.Ingress_Access is

   procedure Store_Text
     (Arg     : in out Float_Argument;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Text_Within_Limit (Arg, Value, Limit, Outcome);
   end Store_Text;

   procedure Store_Ingress
     (Arg     : in out Float_Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Ingress_Within_Limit (Arg, Value, Raw, Limit, Outcome);
   end Store_Ingress;

   procedure Store_Text
     (Arg     : in out Float_Option;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Text_Within_Limit (Arg, Value, Limit, Outcome);
   end Store_Text;

   procedure Store_Ingress
     (Arg     : in out Float_Option;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Ingress_Within_Limit (Arg, Value, Raw, Limit, Outcome);
   end Store_Ingress;

   procedure Store_Text
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Text_Within_Limit (Arg, Value, Limit, Outcome);
   end Store_Text;

   procedure Store_Ingress
     (Arg     : in out Float_Environment_Variable;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Add_Ingress_Within_Limit (Arg, Value, Raw, Limit, Outcome);
   end Store_Ingress;

end Aclida.CLI.Types.Constrained.Floats.Ingress_Access;
