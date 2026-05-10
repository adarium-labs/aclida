-------------------------------------------------------------------------------
--  Aclida_Validation_Tests - Tests for Validation Framework
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-006)

with AUnit.Test_Suites;

package Aclida_Validation_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Validation_Tests;
