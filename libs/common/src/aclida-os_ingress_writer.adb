-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.OS_Ingress_Writer
  with SPARK_Mode
is
   pragma Assertion_Policy (Loop_Invariant => Ignore);

   procedure Put_Run
     (Units : in out Wide_String; Capacity : Natural; Pos : in out Natural; Count : Natural; Value : Wide_Character)
   is
      --  Capacity is read by the contract only.
      pragma Unreferenced (Capacity);
      Start : constant Natural := Pos;
   begin
      for K in 1 .. Count loop
         pragma Loop_Invariant (Pos = Start + (K - 1));
         Units (Pos + 1) := Value;
         Pos := Pos + 1;
      end loop;
   end Put_Run;

end Aclida.OS_Ingress_Writer;
