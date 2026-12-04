-------------------------------------------------------------------------------
--  Aclida.UTF_8.Validation - Shared UTF-8 byte-sequence validator
--
--  Copyright (c) 2025
--  SPDX-License-Identifier: Apache-2.0
-------------------------------------------------------------------------------

--  @summary
--  Public helper: validates a Standard.String as UTF-8 and returns either Ok
--  or the first error encountered per RFC 3629, with its offset.
--
--  @description
--  Offers Validate, a public SPARK function that walks the octets of a String
--  and reports the first ill-formed sequence (ported from anystrings, see
--  aclida-utf_8-anystrings_provenance.README.md). Clients may call it directly.
--  Within libs/ its only caller is the unit test suite of libs/common
--  (Aclida_UTF_8_Validation_Tests); Aclida.UTF_8 does not call it. The function
--  walks the byte sequence and emits the FIRST error in this precedence order:
--
--    1. Invalid_Lead_Byte      — 10xxxxxx as lead, or >= F8 (5-byte sequence)
--    2. Truncated_Sequence     — multi-byte sequence ends before expected length
--    3. Invalid_Continuation  — non-10xxxxxx byte where continuation expected
--    4. Overlong_Encoding      — encodes a code point that fits in fewer bytes
--    5. Surrogate_Code_Point   — encoded scalar in U+D800..U+DFFF
--    6. Code_Point_Out_Of_Range — encoded scalar > U+10FFFF
--
--  SPARK_Mode On: Validate is proved free of run-time errors (gmake
--  prove-unit). The error offset is requirement llr_39_nfr_backlog.14.
--
--  Usage: call Validate (S). If the returned Boolean is True, S is well-formed
--  UTF-8; otherwise the error variant describes the first problem found.
--
--  This package is deliberately NOT generic (avoids instantiation overhead)
--  and has no public state (thread-safe, no elaboration concerns).
--

package Aclida.UTF_8.Validation
  with SPARK_Mode
is

   type UTF_8_Decode_Error is
     (Invalid_Lead_Byte,
      Truncated_Sequence,
      Invalid_Continuation,
      Overlong_Encoding,
      Surrogate_Code_Point,
      Code_Point_Out_Of_Range);

   --  Result of validation: either Ok (no error) or one of six error variants, with the
   --  index of the first octet of the ill-formed sequence (Offset).
   type Validation_Result (Is_Ok : Boolean := True) is record
      case Is_Ok is
         when True =>
            null;

         when False =>
            Error  : UTF_8_Decode_Error;
            Offset : Integer;   --  index in Source'Range of the first octet of the ill-formed sequence
      end case;
   end record;

   --  @summary Validate Source as a UTF-8 byte sequence.
   --  @param Source  Any Standard.String interpreted as UTF-8 bytes.
   --  @return        Validation_Result with Is_Ok = True on success; otherwise the error and
   --                 Offset (in Source'Range).
   function Validate (Source : String) return Validation_Result;

end Aclida.UTF_8.Validation;
