-------------------------------------------------------------------------------
--  Aclida_Application_Diagnostics_Tests - Handler diagnostics, hooks (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Application_Diagnostics_Tests
--
--  Purpose: A handler reports a diagnostic on a captured handle
--           (FUNC-DIAG-009); a Set_Error message is a span-less diagnostic;
--           deprecated options warn and still run (FUNC-DIAG-012, KI-034);
--           every hook point is dispatched and On_Finalize runs after a
--           parse error (FUNC-HOOK-006 amended, KI-025).
--
--  Requirements Coverage: FUNC-DIAG-009, FUNC-DIAG-012, FUNC-HOOK-006
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Application_Diagnostics_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Application_Diagnostics_Tests;
