-------------------------------------------------------------------------------
--  Aclida_Typed_Env_Vars_Tests - Unit Tests for Typed Environment Variables
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Typed_Env_Vars_Tests
--
--  Purpose: AUnit test suite covering standalone environment variable entities
--    for all typed families (FUNC-ENV-001..013).
--
--  Requirements Verification:
--    @relation(FUNC-ENV-001)
--    @relation(FUNC-ENV-002)
--    @relation(FUNC-ENV-003)
--    @relation(FUNC-ENV-004)
--    @relation(FUNC-ENV-005)
--    @relation(FUNC-ENV-006)
--    @relation(FUNC-ENV-007)
--    @relation(FUNC-ENV-009)
--    @relation(FUNC-ENV-010)
--    @relation(FUNC-ENV-011)
--    @relation(FUNC-ENV-012)
--    @relation(FUNC-ENV-013)

with AUnit.Test_Suites;

package Aclida_Typed_Env_Vars_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Typed_Env_Vars_Tests;
