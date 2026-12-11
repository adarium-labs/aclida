-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Modular.Internal - Ingress-limit seam (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Types.Constrained.Modular.Internal is

   procedure Add_Value_From_String
     (Arg     : in out Modular_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Types.Constrained.Modular.Add_Value_From_String (Arg, Value, Limit, Outcome);
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg     : in out Modular_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Types.Constrained.Modular.Add_Value_From_String (Arg, Value, Limit, Outcome);
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg     : in out Modular_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Types.Constrained.Modular.Add_Value_From_String (Arg, Value, Limit, Outcome);
   end Add_Value_From_String;

end Aclida.CLI.Types.Constrained.Modular.Internal;
