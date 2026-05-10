-------------------------------------------------------------------------------
--  Aclida_Help_Tests - Tests for Help Generation System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-002)
--    @relation(FUNC-HELP-003)
--    @relation(FUNC-HELP-004)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--    @relation(FUNC-HELP-009)
--    @relation(FUNC-VAL-007)
--    @relation(FUNC-SHELL-002-E)

with AUnit.Test_Suites;

package Aclida_Help_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Tests;
