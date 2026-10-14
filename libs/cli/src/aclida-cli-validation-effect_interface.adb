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

   ---------------------------------------------------------------------------
   --  Obsolescent interface default (T8)
   ---------------------------------------------------------------------------

   --  Not used by the framework; the neutral default saves application effect
   --  types from implementing it.  The concrete effects still override it for
   --  source compatibility.
   function Get_Referenced_Arguments (Self : Effect_Interface) return String_Type_Array is
      pragma Unreferenced (Self);
   begin
      return Result : String_Type_Array (1 .. 0) do
         null;
      end return;
   end Get_Referenced_Arguments;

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
