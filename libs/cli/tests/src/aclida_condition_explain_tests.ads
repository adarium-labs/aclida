-------------------------------------------------------------------------------
--  Aclida_Condition_Explain_Tests - Direct contract of Explain (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Condition_Explain_Tests
--
--  Purpose: The one-pass Explain primitive of Condition_Interface (lot 1b,
--           D-i) and the private involvement list with its Length and
--           Element accessors (D-m): the default body evaluates once and
--           names witnesses only for a true outcome, and no involvement is
--           lost above sixteen.
--
--  Requirements Coverage: llr_9_val.37 (direct contract of Explain)
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Condition_Explain_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Condition_Explain_Tests;
