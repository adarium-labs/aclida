-------------------------------------------------------------------------------
--  Aclida.UTF_8_WTF8_Steps_Tests - Unit Tests for the WTF-8 step helpers
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the private helpers of Aclida.UTF_8_WTF8_Steps: the surrogate
--  triplet test, the width and the step width of malformed octets.
--
--  @description
--  The vectors are malformed octet sequences that the helpers must classify
--  without a precondition: a surrogate triplet is ED A0..BF 80..BF, and any
--  octet that breaks one of its conjuncts is not a triplet. The tests are pure
--  functions and run on every host.

with AUnit.Test_Suites;

package Aclida.UTF_8_WTF8_Steps_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.UTF_8_WTF8_Steps_Tests;
