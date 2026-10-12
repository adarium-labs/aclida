-------------------------------------------------------------------------------
--  Aclida_Static_Default_Value_Tests - Declared default application (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Static_Default_Value_Tests
--
--  Purpose: Prove, through the public Run pipeline, that a static default
--           declared on an option or a positional argument is actually
--           applied when the user gives no explicit value, and that an
--           explicit value always wins over the default (FUNC-VAL-007).
--
--  Requirements Coverage: FUNC-VAL-007 (llr_9_val.8)
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Static_Default_Value_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Static_Default_Value_Tests;
