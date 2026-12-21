-------------------------------------------------------------------------------
--  Aclida_Validation_Truncation_Tests - Validate_All on a result that holds one error (A-U5b-53-15)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The suite runs on the test build of aclida_cli whose Max_Collected_Errors is 1, the configuration in which a
--  chain of two failing validators fills the result and the second failure is cut.

with AUnit.Test_Suites;

package Aclida_Validation_Truncation_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Validation_Truncation_Tests;
