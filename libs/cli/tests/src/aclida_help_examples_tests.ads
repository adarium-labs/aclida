-------------------------------------------------------------------------------
--  Aclida_Help_Examples_Tests - Per-command usage examples in the help and
--  the Command IR (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-019) @relation(FUNC-HELP-003) @relation(REQ-IRJSON-016)

with AUnit.Test_Suites;

package Aclida_Help_Examples_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Examples_Tests;
