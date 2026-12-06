-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_Decoded
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   -------------------
   -- Decodes_Up_To --
   -------------------

   function Decodes_Up_To (S, T : String; Offset : Natural) return Boolean
   is (Out_At (S, Offset) <= T'Length
       and then (for all P in 0 .. Offset - 1 =>
                   (if Is_Boundary (S, P)
                    then
                      Out_At (S, P) + Emit_Width (S, P) <= Out_At (S, Offset)
                      and then (for all D in 0 .. Emit_Width (S, P) - 1 =>
                                  T (T'First + Out_At (S, P) + D) = Emit_Octet (S, P, D)))));

   -------------------------
   -- Lemma_Decodes_Start --
   -------------------------

   procedure Lemma_Decodes_Start (S, T : String) is null;

   --------------------------
   -- Lemma_Decodes_Extend --
   --------------------------

   procedure Lemma_Decodes_Extend (S, T : String; Offset : Natural) is
      pragma Unreferenced (T);
      Next : constant Natural := Offset + Step_Width (S, Offset);
   begin
      --  No boundary inside the step.
      for Inside in Offset + 1 .. Next - 1 loop
         if Is_Boundary (S, Inside) then
            Lemma_No_Straddle (S, Offset, Inside);
         end if;
         pragma Loop_Invariant (for all Q in Offset + 1 .. Inside => not Is_Boundary (S, Q));
      end loop;
      pragma Assert (for all Q in Offset + 1 .. Next - 1 => not Is_Boundary (S, Q));
   end Lemma_Decodes_Extend;

   -------------------------
   -- Lemma_Decodes_Frame --
   -------------------------

   procedure Lemma_Decodes_Frame (S, Old_T, New_T : String; Offset : Natural) is null;

   ------------------------
   -- Lemma_Decodes_Step --
   ------------------------

   procedure Lemma_Decodes_Step (S, T : String; Offset, P : Natural) is null;

end Aclida.UTF_8_Decoded;
