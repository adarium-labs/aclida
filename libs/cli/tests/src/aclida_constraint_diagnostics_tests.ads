-------------------------------------------------------------------------------
--  Aclida_Constraint_Diagnostics_Tests - Rule errors as diagnostics (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Constraint_Diagnostics_Tests
--
--  Purpose: The exact stderr of relationship and typed-rule errors
--           (FUNC-DIAG-007): one span per argument involved, the rule's
--           own message kept; a declared default does not make an
--           argument present (KI-032).
--
--  Requirements Coverage: FUNC-DIAG-007, FUNC-VAL-003 (amended)
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Constraint_Diagnostics_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Constraint_Diagnostics_Tests;
