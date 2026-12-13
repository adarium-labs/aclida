-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The provenance lemma of a WTF-8 value: its octets are the raw octets of the walk
--  of its UTF-16 code units (private, SPARK, lot utf8-u3w W3).
--
--  @description
--  A WTF-8 value that came from UTF-16 keeps that provenance: its text, its
--  scalar count and its boundaries are those of the walk of its code units
--  (an unpaired surrogate is one scalar of three octets), not those of the
--  substitution of its octets (three U+FFFD). The walk is sound because the octets
--  of the code units have exactly the raw length of the walk: the encoder writes
--  the raw octets of the walk.

with Aclida.UTF_16_Walk;
with Aclida.UTF_8_WTF8_Kernel;

private package Aclida.UTF_16_Walk_Provenance
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   --  The WTF-8 form of Units has exactly the raw length of the walk of Units: the encoder and the
   --  walk take the same steps.
   procedure Lemma_Raw_Length (Units : Wide_String)
   with
     Ghost,
     Global => null,
     Pre    => Units'Length <= Aclida.UTF_16_Walk.MAX_UNITS,
     Post   => Aclida.UTF_8_WTF8_Kernel.From_UTF_16 (Units)'Length = Aclida.UTF_16_Walk.Raw_Length (Units);

end Aclida.UTF_16_Walk_Provenance;
