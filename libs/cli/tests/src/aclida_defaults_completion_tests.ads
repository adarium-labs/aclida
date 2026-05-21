--------------------------------------------------------------------------------
--  Aclida_Defaults_Completion_Tests - Unit Tests for Completion Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-030) Completion capacity constant

--  @summary
--  Test suite for Aclida.Defaults.Completion constants.

--  @description
--  Verifies that the completion capacity constant declared in
--  Defaults.Completion equals the requirement-specified value.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Defaults_Completion_Tests is

   --  Test fixture for completion defaults tests
   type Completion_Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Completion Capacity Constants  @relation(FUNC-CONF-030)
   ---------------------------------------------------------------------------

   --  Default_Max_Completion_Items equals 256
   procedure Test_Default_Max_Completion_Items (T : in out Completion_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for completion defaults tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Defaults_Completion_Tests;
