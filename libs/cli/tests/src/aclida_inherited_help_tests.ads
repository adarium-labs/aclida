-------------------------------------------------------------------------------
--  Aclida_Inherited_Help_Tests - Inherited Options section of sub-command
--  help (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements Verification:
--    @relation(FUNC-HELP-018)

with AUnit.Test_Suites;

package Aclida_Inherited_Help_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Inherited_Help_Tests;
