-------------------------------------------------------------------------------
--  Aclida.CLI.Validation.Effect_Interface - Structural description (Body)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Implementation:
--    @relation(FUNC-VAL-014)

package body Aclida.CLI.Validation.Effect_Interface is

   package Cond_If renames Aclida.CLI.Validation.Condition_Interface;

   procedure Describe_Into (Effect : Effect_Interface'Class; Into : in out Cond_If.Rule_Node_List; Root : out Positive)
   is
      Before : constant Natural := Natural (Cond_If.Rule_Node_Vectors.Length (Into));
   begin
      Describe (Effect, Into);
      if Natural (Cond_If.Rule_Node_Vectors.Length (Into)) = Before then
         Cond_If.Append_Leaf (Into, Cond_If.Op_Unknown);
      end if;
      Root := Cond_If.Rule_Node_Vectors.Last_Index (Into);
   end Describe_Into;

end Aclida.CLI.Validation.Effect_Interface;
