-------------------------------------------------------------------------------
--  S1_Tests - The ported libs/cli middleware tests (ADR-0042 S1, Off)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: S1_Tests
--
--  Purpose: Run the ported middleware tests of libs/cli
--  (aclida_execution_tests.adb, middleware and error-propagation section)
--  against the S1 driver, and print one PASS or FAIL line per test.
--
--  Design Notes:
--    Library-level, so the middleware and handler bodies can be named with
--    'Access as library-level access values.
--
--  External Effects: Standard output; sets the exit status on failure.
--  Thread Safety:    Not thread-safe.
--  SPARK Status:     Off.

package S1_Tests
  with SPARK_Mode => Off
is

   procedure Run_All;

end S1_Tests;
