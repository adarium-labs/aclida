-------------------------------------------------------------------------------
--  Aclida_Conversion_Failure_Tests - Conversion failure branches (ADR-0041)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Purpose: every argument kind (positional, option, environment variable) of
--           the integer, modular, float and fixed-point families returns the
--           failure of Add_Value_From_String for a text that is not a number
--           and for a value above or below the range, and accepts a value in
--           the range, leaving the argument unchanged after a rejection.
--
--  Requirements Coverage: llr_9_val.32
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Conversion_Failure_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Conversion_Failure_Tests;
