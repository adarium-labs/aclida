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
   package Dsc renames Aclida.CLI.Validation.Descriptions;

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

   function Describe_Of (Effect : Effect_Interface'Class) return Dsc.Description is
      --  A fresh description per dispatch: an override assigns it, and a
      --  description that was never assigned reads as Unknown.
      Result : Dsc.Description;
   begin
      Describe (Effect, Result);
      return Result;
   end Describe_Of;

   function Describe_Ref (Effect : Effect_Interface_Ref) return Dsc.Description is
   begin
      if Effect = null then
         return Dsc.Unknown;
      end if;
      return Describe_Of (Effect.all);
   end Describe_Ref;

end Aclida.CLI.Validation.Effect_Interface;
