-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with Aclida.CLI.Text_Seam;

package body Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms.Ingress_Access is

   procedure Store
     (Arg     : in out Aclida.CLI.Arguments.Argument;
      Value   : String_Type;
      Raw     : String;
      Limit   : Natural;
      Outcome : out Aclida.CLI.Types.Validation_Result)
   is
      Parsed  : T;
      Toggles : constant Toggle_Set := (Numeric_On => True, Yes_No_On => True, On_Off_On => True);
   begin
      Parse_And_Store (Arg, Toggles, Aclida.CLI.Text_Seam.To_UTF_8_Text (Value), Raw, Limit, Parsed, Outcome);
   end Store;

end Aclida.CLI.Types.Constrained.Enumerations.Boolean_Forms.Ingress_Access;
