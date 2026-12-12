-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

package body Aclida.UTF_8_WTF8_Encode
  with SPARK_Mode
is
   pragma Assertion_Policy (Ghost => Ignore);

   -----------------
   -- Octets_From --
   -----------------

   function Octets_From (Units : Wide_String; Index : Natural) return Natural
   is (if Index >= Units'Length
       then 0
       else Octets_Of (Units, Index) + Octets_From (Units, Index + Units_Of (Units, Index)));

   ------------------
   -- Lemma_Unfold --
   ------------------

   procedure Lemma_Unfold (Units : Wide_String; Index : Natural) is null;

end Aclida.UTF_8_WTF8_Encode;
