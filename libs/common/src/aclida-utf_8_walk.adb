-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_Walk
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   --------------
   -- Steps_To --
   --------------

   function Steps_To (S : String; Offset : Natural) return Natural
   is (if Offset = 0 then 0 else Steps_To (S, Previous (S, Offset)) + 1);

   ------------
   -- Out_At --
   ------------

   function Out_At (S : String; Offset : Natural) return Natural
   is (if Offset = 0 then 0 else Out_At (S, Previous (S, Offset)) + Emit_Width (S, Previous (S, Offset)));

   ------------------
   -- Lemma_Unfold --
   ------------------

   procedure Lemma_Unfold (S : String; Offset : Natural) is null;

end Aclida.UTF_8_Walk;
