-------------------------------------------------------------------------------
--  Aclida_UTF_8_Tests - Unit Tests for Aclida.UTF_8
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the UTF_8_String predicate of Aclida.UTF_8.
--
--  @description
--  Tests the well-formedness predicate on octet strings:
--  - well-formed sequences of every width and the bounds of each row of
--    Unicode Table 3-7
--  - ill-formed input: overlong forms, surrogates, values above U+10FFFF,
--    truncated sequences, lone continuation octets, octets that never occur
--  - independence from the bounds of the string
--  - the subtype membership test agrees with Is_Well_Formed

with AUnit.Test_Suites;

package Aclida_UTF_8_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_UTF_8_Tests;
