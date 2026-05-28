--------------------------------------------------------------------------------
--  Aclida_Unified_Defaults_Tests - Unit Tests for Unified Defaults Package
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida_Unified_Defaults_Tests
--
--  Purpose:
--    Verify the unified Aclida.Defaults public interface.
--
--  Responsibilities:
--    * Verify numeric default constants
--    * Verify expression-function string defaults
--    * Verify runtime Config initialization and mutation behavior
--    * Verify built-in exit-code constants
--
--  SPARK Status: Off, test code

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Unified_Defaults_Tests is

   --  Test fixture for unified defaults tests.
   type Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  Verifies help layout constants. @relation(FUNC-CONF-010)
   procedure Test_Help_Layout_Constants (T : in out Defaults_Test);

   --  Verifies help string expression functions. @relation(FUNC-CONF-011) @relation(FUNC-CONF-012)
   procedure Test_Help_String_Defaults (T : in out Defaults_Test);

   --  Verifies error-threshold constants. @relation(FUNC-CONF-021)
   procedure Test_Error_Threshold_Constants (T : in out Defaults_Test);

   --  Verifies error string expression functions. @relation(FUNC-CONF-020)
   procedure Test_Error_String_Defaults (T : in out Defaults_Test);

   --  Verifies completion threshold constant. @relation(FUNC-CONF-030)
   procedure Test_Completion_Defaults (T : in out Defaults_Test);

   --  Verifies built-in command string defaults. @relation(FUNC-CONF-051)
   procedure Test_Builtin_Command_Defaults (T : in out Defaults_Test);

   --  Verifies Config is initialized from package defaults. @relation(FUNC-CONF-003)
   procedure Test_Config_Default_Initialization (T : in out Defaults_Test);

   --  Verifies string default function pointers can be overridden. @relation(FUNC-CONF-003)
   procedure Test_Config_Function_Pointer_Override (T : in out Defaults_Test);

   --  Verifies exit code constants. @relation(FUNC-CONF-052)
   procedure Test_Exit_Codes (T : in out Defaults_Test);

   --  Returns the unified defaults test suite.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Unified_Defaults_Tests;
