-------------------------------------------------------------------------------
--  Aclida_Radix_Literal_Tests - Radix literals for integer and modular
--  values (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Radix_Literal_Tests
--
--  Purpose: Constrained integer and modular values accept the Radix_Literals
--           syntax (0x/0o/0b, Ada based literals) from the command line, the
--           environment and configuration providers; help stays decimal
--           (KI-014).
--
--  Requirements Coverage: FUNC-VAL-016
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Radix_Literal_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Radix_Literal_Tests;
