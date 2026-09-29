-------------------------------------------------------------------------------
--  Aclida_Declaration_Checks_Tests - Declaration checks at registration (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Declaration_Checks_Tests
--
--  Purpose: The registration calls of Root_Command reject a conflicting
--           same-named declaration and a declaration past MAX_DECLARATIONS
--           through their preconditions (KI-016).
--
--  Requirements Coverage: FUNC-PARSE-028, FUNC-PARSE-027 (AC8)
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Declaration_Checks_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Declaration_Checks_Tests;
