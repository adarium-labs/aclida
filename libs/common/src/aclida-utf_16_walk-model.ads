-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The ghost model of the raw octets of the UTF-16 walk (private, SPARK, lot
--  utf8-u3w W1).
--
--  @description
--  Raw_From (Units, Index) is the number of raw WTF-8 octets of the walk of
--  Units from the step at Index to the end. Its definition is in the body of
--  this child unit only: the loops of Aclida.UTF_16_Walk see the declaration
--  and reach one step of the definition through Lemma_Unfold, so that their
--  proofs carry no recursive definition (the same structure as
--  Aclida.UTF_8_Walk).

private package Aclida.UTF_16_Walk.Model
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore);

   --  The raw octets of the walk of Units from the step at Index to the end.
   function Raw_From (Units : Wide_String; Index : Natural) return Natural
   with
     Ghost,
     Global             => null,
     Pre                => Units'Length <= MAX_UNITS and then Index <= Units'Length,
     Post               =>
       Raw_From'Result <= 3 * (Units'Length - Index) and then Raw_From'Result >= Units'Length - Index,
     Subprogram_Variant => (Decreases => Units'Length - Index);

   --  One step of Raw_From: the step at Index, then the walk from the next one.
   procedure Lemma_Unfold (Units : Wide_String; Index : Natural)
   with
     Ghost,
     Global => null,
     Pre    => Units'Length <= MAX_UNITS and then Index < Units'Length,
     Post   =>
       Raw_From (Units, Index) = Octets_Of_Step (Units, Index) + Raw_From (Units, Index + Units_Of_Step (Units, Index));

end Aclida.UTF_16_Walk.Model;
