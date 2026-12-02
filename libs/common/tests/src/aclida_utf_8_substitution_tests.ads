-------------------------------------------------------------------------------
--  Aclida_UTF_8_Substitution_Tests - Unit Tests for Aclida.UTF_8.Substitution
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for To_Well_Formed, the U+FFFD substitution of maximal subparts.
--
--  @description
--  Each test compares the exact output octets with the practice of the
--  Unicode Standard, section 3.9 (Table 3-8 and the cases of
--  requirements-changes.md section 4.5): one U+FFFD (EF BF BD) per maximal
--  ill-formed subpart, well-formed input unchanged, lower bound 1.

with AUnit.Test_Suites;

package Aclida_UTF_8_Substitution_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_UTF_8_Substitution_Tests;
