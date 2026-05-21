--------------------------------------------------------------------------------
--  Aclida_Defaults_Parsing_Tests - Unit Tests for Parsing Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-040) Parsing capacity constants

--  @summary
--  Test suite for Aclida.Defaults.Parsing constants.

--  @description
--  Verifies that every parsing capacity constant declared in Defaults.Parsing
--  equals the requirement-specified value.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Defaults_Parsing_Tests is

   --  Test fixture for parsing defaults tests
   type Parsing_Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Parsing Capacity Constants  @relation(FUNC-CONF-040)
   ---------------------------------------------------------------------------

   --  Default_Max_Tokens equals 1000
   procedure Test_Default_Max_Tokens (T : in out Parsing_Defaults_Test);

   --  Default_Max_Option_Defs equals 100
   procedure Test_Default_Max_Option_Defs (T : in out Parsing_Defaults_Test);

   --  Default_Max_Options equals 100
   procedure Test_Default_Max_Options (T : in out Parsing_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for parsing defaults tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Defaults_Parsing_Tests;
