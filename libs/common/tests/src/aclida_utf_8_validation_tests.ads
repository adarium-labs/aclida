-------------------------------------------------------------------------------
--  Aclida_UTF_8_Validation_Tests - Unit Tests for Aclida.UTF_8.Validation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Validate, the UTF-8 validator with the index of the first
--  octet of the ill-formed sequence.
--
--  @description
--  Each invalid class of the validator gets an exact error and an exact
--  offset, including a truncated sequence at the end of the input, an
--  overlong encoding, a surrogate, a scalar above U+10FFFF, a bare
--  continuation octet and an invalid continuation. Each case also checks the
--  verdict against Is_Well_Formed. Inputs with a lower bound other than 1
--  check that the offset is an index of the input.

with AUnit.Test_Suites;

package Aclida_UTF_8_Validation_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_UTF_8_Validation_Tests;
