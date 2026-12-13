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
--  have exactly the raw length of the walk: the WTF-8 form of the code units of Raw
--  is Raw (a string of WTF-8 has one decoding), and the encoder writes the raw
--  octets of the walk.

with Aclida.UTF_8.WTF_8;
with Aclida.UTF_8_WTF8_Kernel;

private package Aclida.UTF_16_Walk.Provenance
  with SPARK_Mode, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);

   --  The raw length of the walk of the code units of a WTF-8 string is its length.
   procedure Lemma_Raw_Length (Raw : String)
   with
     Ghost,
     Global => null,
     Pre    => Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw) and then Raw'Length <= MAX_UNITS,
     Post   => Raw_Length (Aclida.UTF_8_WTF8_Kernel.To_UTF_16 (Raw)) = Raw'Length;

end Aclida.UTF_16_Walk.Provenance;
