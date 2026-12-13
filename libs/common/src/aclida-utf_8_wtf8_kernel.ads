-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  The conversions between WTF-8 and UTF-16 with the whole of their proved
--  contracts (private, SPARK, lot utf8-u3w W3).
--
--  @description
--  Aclida.UTF_8.WTF_8 is the public face of these two functions: its bodies are
--  calls to this unit, and its contracts are the ones a client may rely on. The
--  contracts here are stronger, because a ghost model is part of them: To_UTF_16
--  decodes the walk of its octets, and From_UTF_16 has exactly the octets of the
--  walk of its code units. The private seam Aclida.OS_Ingress_Value relies on
--  both: the raw length of a WTF-8 value is the raw length of the walk of its
--  code units (Lemma_Raw_Length), which is the lemma of its provenance.
--
--  The ghost code and the postconditions are not executed (the assertion
--  policy below); GNATprove proves them. The preconditions are checked by the
--  public functions.

with Aclida.UTF_8.WTF_8;
with Aclida.UTF_8_WTF8_Encode;
with Aclida.UTF_8_WTF8_Model;

private package Aclida.UTF_8_WTF8_Kernel
  with SPARK_Mode, Pure, Always_Terminates
is
   pragma Assertion_Policy (Ghost => Ignore, Pre => Ignore, Post => Ignore);

   --  The UTF-16 code units of Raw: the decoding of its walk.
   function To_UTF_16 (Raw : String) return Wide_String
   with
     Global => null,
     Pre    => Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw),
     Post   =>
       To_UTF_16'Result'First = 1
       and then To_UTF_16'Result'Length <= Raw'Length
       and then Aclida.UTF_8_WTF8_Model.Decodes (Raw, To_UTF_16'Result);

   --  The WTF-8 form of Units, with exactly the octets of the walk of its code units.
   function From_UTF_16 (Units : Wide_String) return String
   with
     Global => null,
     Pre    => Units'Length <= Aclida.UTF_8_WTF8_Encode.MAX_UNITS,
     Post   =>
       From_UTF_16'Result'First = 1
       and then From_UTF_16'Result'Length <= 3 * Units'Length
       and then Aclida.UTF_8.WTF_8.Is_WTF_8 (From_UTF_16'Result)
       and then To_UTF_16 (From_UTF_16'Result) = Units
       and then From_UTF_16'Result'Length = Aclida.UTF_8_WTF8_Encode.Octets_From (Units, 0);

   --  The WTF-8 form of the code units of Raw is Raw (llr_8_parse.75).
   procedure Lemma_Round_Trip (Raw : String)
   with
     Ghost,
     Global => null,
     Pre    => Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw) and then Raw'Length <= Aclida.UTF_8_WTF8_Encode.MAX_UNITS,
     Post   => From_UTF_16 (To_UTF_16 (Raw)) = Raw;

end Aclida.UTF_8_WTF8_Kernel;
