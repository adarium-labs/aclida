-------------------------------------------------------------------------------
--  Aclida_Run_Reset_Tests - Per-run state reset of a Root_Command (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Run_Reset_Tests
--
--  Purpose: Two runs on one root: the second run must not see the bound
--           values, value sources or flag counts of the first, and the
--           built-in surface installed by Run must not be duplicated
--           (KI-009).
--
--  Requirements Coverage: FUNC-CMD-011
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Run_Reset_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Run_Reset_Tests;
