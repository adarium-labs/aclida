-------------------------------------------------------------------------------
--  Aclida_Handler_Captured_Arg_Access_Tests - Test Suite Specification
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HCAA-001)
--    @relation(FUNC-HCAA-002)
--    @relation(FUNC-HCAA-003)
--    @relation(FUNC-HCAA-004)
--    @relation(FUNC-HCAA-005)

with AUnit;
with AUnit.Test_Suites;

package Aclida_Handler_Captured_Arg_Access_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Handler_Captured_Arg_Access_Tests;
