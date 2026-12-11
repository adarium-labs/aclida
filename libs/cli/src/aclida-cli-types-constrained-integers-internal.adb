-------------------------------------------------------------------------------
--  Aclida.CLI.Types.Constrained.Integers.Internal - Ingress-limit seam (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.CLI.Types.Constrained.Integers.Internal is

   procedure Add_Value_From_String
     (Arg     : in out Integer_Argument;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Types.Constrained.Integers.Add_Value_From_String (Arg, Value, Limit, Outcome);
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg     : in out Integer_Option;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Types.Constrained.Integers.Add_Value_From_String (Arg, Value, Limit, Outcome);
   end Add_Value_From_String;

   procedure Add_Value_From_String
     (Arg     : in out Integer_Environment_Variable;
      Value   : Aclida.UTF_8.UTF_8_String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result) is
   begin
      Aclida.CLI.Types.Constrained.Integers.Add_Value_From_String (Arg, Value, Limit, Outcome);
   end Add_Value_From_String;

end Aclida.CLI.Types.Constrained.Integers.Internal;
