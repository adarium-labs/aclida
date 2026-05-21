--------------------------------------------------------------------------------
--  Aclida_Defaults_Commands_Tests - Unit Tests for Command Defaults
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-CONF-050) Command hierarchy capacity constants
--    @relation(FUNC-CONF-051) Built-in flag names and descriptions
--    @relation(FUNC-CONF-052) Exit code constants

--  @summary
--  Test suite for Aclida.Defaults.Commands constants.

--  @description
--  Verifies that every command-hierarchy capacity constant, built-in flag
--  string constant, and exit-code constant declared in Defaults.Commands
--  equals the requirement-specified value.

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Defaults_Commands_Tests is

   --  Test fixture for commands defaults tests
   type Commands_Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   ---------------------------------------------------------------------------
   --  Test Cases - Command Hierarchy Capacity Constants  @relation(FUNC-CONF-050)
   ---------------------------------------------------------------------------

   --  Default_Max_Commands equals 256
   procedure Test_Default_Max_Commands (T : in out Commands_Defaults_Test);

   --  Default_Max_Aliases equals 8
   procedure Test_Default_Max_Aliases (T : in out Commands_Defaults_Test);

   --  Default_Max_Subcommands equals 64
   procedure Test_Default_Max_Subcommands (T : in out Commands_Defaults_Test);

   --  Default_Max_Path_Depth equals 16
   procedure Test_Default_Max_Path_Depth (T : in out Commands_Defaults_Test);

   --  Default_Max_Option_Aliases equals 4
   procedure Test_Default_Max_Option_Aliases (T : in out Commands_Defaults_Test);

   --  Default_Max_Stored_Values equals 64
   procedure Test_Default_Max_Stored_Values (T : in out Commands_Defaults_Test);

   --  Default_Max_Extended_Options equals 64
   procedure Test_Default_Max_Extended_Options (T : in out Commands_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Built-In Flag Names and Descriptions  @relation(FUNC-CONF-051)
   ---------------------------------------------------------------------------

   --  Builtin_Help_Long returns "help"
   procedure Test_Builtin_Help_Long (T : in out Commands_Defaults_Test);

   --  Builtin_Help_Description returns expected description
   procedure Test_Builtin_Help_Description (T : in out Commands_Defaults_Test);

   --  Builtin_Version_Long returns "version"
   procedure Test_Builtin_Version_Long (T : in out Commands_Defaults_Test);

   --  Builtin_Version_Description returns expected description
   procedure Test_Builtin_Version_Description (T : in out Commands_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Cases - Exit Code Constants  @relation(FUNC-CONF-052)
   ---------------------------------------------------------------------------

   --  Exit_Success equals 0 (normal termination)
   procedure Test_Exit_Success (T : in out Commands_Defaults_Test);

   --  Exit_Failure equals 1 (general error)
   procedure Test_Exit_Failure (T : in out Commands_Defaults_Test);

   --  Exit_Usage_Error equals 2 (usage / argument error)
   procedure Test_Exit_Usage_Error (T : in out Commands_Defaults_Test);

   --  Exit_Internal equals 3 (internal / unexpected failure)
   procedure Test_Exit_Internal (T : in out Commands_Defaults_Test);

   --  Exit codes match the canonical source
   procedure Test_Exit_Codes_Match_Canonical (T : in out Commands_Defaults_Test);

   ---------------------------------------------------------------------------
   --  Test Suite
   ---------------------------------------------------------------------------

   --  Returns the test suite for commands defaults tests
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Defaults_Commands_Tests;
