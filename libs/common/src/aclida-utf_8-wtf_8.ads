-------------------------------------------------------------------------------
--  Aclida - Ada CLI Framework
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  WTF-8 (generalized UTF-8) of the raw Windows values, and its conversion
--  with UTF-16 code units (ADR-0045 section 4.1, lot utf8-u3w).
--
--  @description
--  A Windows argument or environment value is a sequence of UTF-16 code
--  units, which may hold an unpaired surrogate. WTF-8 keeps it without loss:
--  a surrogate pair is the four-octet form of its scalar, and each other code
--  unit, unpaired surrogate included, is its generalized UTF-8 form (a
--  surrogate is the three-octet triplet ED A0..BF 80..BF). Is_WTF_8 recognises
--  these strings; To_UTF_16 and From_UTF_16 convert in both directions.
--
--  Is_WTF_8 holds for a string in which every octet is covered by a well-formed
--  UTF-8 sequence or by a surrogate triplet, and in which no high-surrogate
--  triplet is immediately followed by a low-surrogate triplet: a pair must be
--  written in its four-octet form.

package Aclida.UTF_8.WTF_8
  with SPARK_Mode, Pure, Always_Terminates
is

   --  True for the empty string and for every sequence of minimal UTF-8
   --  sequences and of generalized surrogate triplets ED A0..BF 80..BF, except
   --  a high-surrogate triplet (ED A0..AF xx) immediately followed by a
   --  low-surrogate triplet (ED B0..BF xx).
   function Is_WTF_8 (S : String) return Boolean
   is (S'Length = 0
       or else ((for all Offset in Natural range 0 .. S'Length - 1 =>
                   Is_Covered (S, Offset)
                   or else (for some Back in Natural range 0 .. 2 =>
                              Back <= Offset
                              and then Offset - Back <= S'Length - 3
                              and then Octet_At (S, Offset - Back) = 16#ED#
                              and then Octet_At (S, Offset - Back + 1) in 16#A0# .. 16#BF#
                              and then Octet_At (S, Offset - Back + 2) in 16#80# .. 16#BF#))
                and then (for all Offset in Natural range 0 .. S'Length - 1 =>
                            not (S'Length >= 6
                                 and then Offset <= S'Length - 6
                                 and then Octet_At (S, Offset) = 16#ED#
                                 and then Octet_At (S, Offset + 1) in 16#A0# .. 16#AF#
                                 and then Octet_At (S, Offset + 2) in 16#80# .. 16#BF#
                                 and then Octet_At (S, Offset + 3) = 16#ED#
                                 and then Octet_At (S, Offset + 4) in 16#B0# .. 16#BF#
                                 and then Octet_At (S, Offset + 5) in 16#80# .. 16#BF#))));

   --  The UTF-16 code units of Raw (inverse of From_UTF_16): a four-octet form
   --  gives a high and a low surrogate, each other form one code unit.
   function To_UTF_16 (Raw : String) return Wide_String
   with Pre => Is_WTF_8 (Raw), Post => To_UTF_16'Result'First = 1 and then To_UTF_16'Result'Length <= Raw'Length;

   --  The WTF-8 form of a sequence of UTF-16 code units (paired surrogates give
   --  four octets, an unpaired surrogate its three-octet generalized form, the
   --  other units their UTF-8 form).
   function From_UTF_16 (Units : Wide_String) return String
   with
     Pre  => Units'Length <= Natural'Last / 3,
     --@covers llr_8_parse.74
     Post =>
       From_UTF_16'Result'First = 1
       and then From_UTF_16'Result'Length <= 3 * Units'Length
       and then Is_WTF_8 (From_UTF_16'Result)
       and then To_UTF_16 (From_UTF_16'Result) = Units;

end Aclida.UTF_8.WTF_8;
