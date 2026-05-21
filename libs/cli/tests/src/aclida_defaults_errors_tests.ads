--------------------------------------------------------------------------------
--  Aclida_Defaults_Errors_Tests - Unit Tests for Error Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-020) Error message template constants
--    @relation(FUNC-CONF-021) Suggestion threshold constants
--    @relation(FUNC-CONF-061) Re-exported capacity constants
--    @relation(FUNC-CONF-003) Runtime override record

--  @summary
--  Test suite for Aclida.Defaults.Errors constants and records.

--  @description
--  Verifies that every error-message template, suggestion threshold, and
--  re-exported capacity constant declared in Defaults.Errors equals the
--  requirement-specified value, and that the Error_Defaults record can be
--  constructed and matches Default_Error_Config.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Defaults_Errors_Tests is

   --  Test fixture for error defaults tests
   type Error_Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Error Message Templates  @relation(FUNC-CONF-020)
   ---------------------------------------------------------------------------

   --  Msg_Unknown_Command returns "Unknown command: "
   procedure Test_Msg_Unknown_Command (T : in out Error_Defaults_Test);

   --  Msg_Unknown_Option returns "Unknown option: "
   procedure Test_Msg_Unknown_Option (T : in out Error_Defaults_Test);

   --  Msg_Missing_Required returns "Missing required: "
   procedure Test_Msg_Missing_Required (T : in out Error_Defaults_Test);

   --  Msg_Invalid_Value returns "Invalid value: "
   procedure Test_Msg_Invalid_Value (T : in out Error_Defaults_Test);

   --  Msg_Relationship_Violation returns "Relationship violation: "
   procedure Test_Msg_Relationship_Violation (T : in out Error_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Suggestion Threshold Constants  @relation(FUNC-CONF-021)
   ---------------------------------------------------------------------------

   --  Default_Max_Levenshtein_Distance equals 3
   procedure Test_Default_Max_Levenshtein_Distance (T : in out Error_Defaults_Test);

   --  Default_Max_Suggestions equals 3
   procedure Test_Default_Max_Suggestions (T : in out Error_Defaults_Test);

   --  Default_Max_Error_Length equals 2048
   procedure Test_Default_Max_Error_Length (T : in out Error_Defaults_Test);

   --  Default_Max_Substitutions equals 8
   procedure Test_Default_Max_Substitutions (T : in out Error_Defaults_Test);

   --  Default_Max_String_Length equals 256
   procedure Test_Default_Max_String_Length (T : in out Error_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Re-exported Capacity Constants  @relation(FUNC-CONF-061)
   ---------------------------------------------------------------------------

   --  Default_Max_Chain_Validators equals 16
   procedure Test_Default_Max_Chain_Validators (T : in out Error_Defaults_Test);

   --  Default_Max_Collected_Errors equals 32
   procedure Test_Default_Max_Collected_Errors (T : in out Error_Defaults_Test);

   --  Default_Max_Metadata equals 16
   procedure Test_Default_Max_Metadata (T : in out Error_Defaults_Test);

   --  Default_Max_Options_Context equals 64
   procedure Test_Default_Max_Options_Context (T : in out Error_Defaults_Test);

   --  Default_Max_Hooks equals 16
   procedure Test_Default_Max_Hooks (T : in out Error_Defaults_Test);

   --  Default_Max_Middleware equals 16
   procedure Test_Default_Max_Middleware (T : in out Error_Defaults_Test);

   --  Default_Max_Handlers equals 256
   procedure Test_Default_Max_Handlers (T : in out Error_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Runtime Override Record  @relation(FUNC-CONF-003)
   ---------------------------------------------------------------------------

   --  Error_Defaults record can be constructed with custom values
   procedure Test_Error_Defaults_Record_Construction (T : in out Error_Defaults_Test);

   --  Default_Error_Config fields match the package-level constants
   procedure Test_Default_Error_Config_Matches_Constants (T : in out Error_Defaults_Test);

   --  Error_Defaults record with custom values produces expected values
   procedure Test_Error_Defaults_Custom_Values (T : in out Error_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for error defaults tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Defaults_Errors_Tests;
