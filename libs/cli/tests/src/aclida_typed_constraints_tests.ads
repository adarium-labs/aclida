-------------------------------------------------------------------------------
--  Aclida_Typed_Constraints_Tests - Tests for Typed Constraint System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-VAL-010) @relation(FUNC-VAL-011)

with AUnit;
with AUnit.Test_Suites;

package Aclida_Typed_Constraints_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Typed_Constraints_Tests;
