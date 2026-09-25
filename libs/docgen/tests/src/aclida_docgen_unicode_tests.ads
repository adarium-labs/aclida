-------------------------------------------------------------------------------
--  Aclida_Docgen_Unicode_Tests - Unit Tests for Aclida_Docgen.Unicode
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the shared UTF-8 codec (Aclida_Docgen.Unicode).
--
--  @description
--  Tech spec section 10.2 group 1 / section 3.3:
--  - Is_Scalar: the Unicode scalar domain, surrogate block rejected;
--  - Encode: shortest-form UTF-8 for ASCII (1 byte), Latin (2), BMP (3) and
--    astral (4) scalars, byte-exact;
--  - Decode_Next: round-trips every Encode length, advances the index past
--    the scalar, and reports malformed input (truncated, overlong, surrogate
--    bytes, stray continuation) with Ok = False;
--  - Is_Valid_UTF8: whole-string well-formedness (empty valid, shortest form
--    enforced, no surrogates/truncation/orphaned bytes);
--  - Roff_Image: the man render side's golden-preserving image — BMP scalars
--    zero-padded to four lowercase hex digits, astral scalars minimal-width;
--  - surrogate rejection at the scalar predicate.
--
--  Plain String bytes only (the tool's single-backend contract, section 11).

with AUnit.Test_Suites;

package Aclida_Docgen_Unicode_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Unicode_Tests;
