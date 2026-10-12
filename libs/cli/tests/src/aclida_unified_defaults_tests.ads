--------------------------------------------------------------------------------
--  Aclida_Unified_Defaults_Tests - Unit Tests for Unified Defaults Package
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida_Unified_Defaults_Tests
--
--  Purpose:
--    Verify the unified Aclida.Defaults public interface after the
--    config-v2 rework: the framework-level constants, the one process-wide
--    Terminal_Width setting, the resolver and the built-in exit codes.
--
--  Responsibilities:
--    * Verify the Help_Layout defaults and the Aclida.Defaults dimension
--      constants (llr_19_config.3)
--    * Verify the process-wide Terminal_Width setting and the resolver
--      (llr_19_config.2 / .4)
--    * Verify that a forced terminal width reaches the rendered help
--      (llr_19_config.4)
--    * Verify that no framework cap truncates dynamic completion candidates
--      (llr_19_config.9)
--    * Verify the built-in exit-code constants (llr_19_config.12)
--
--  SPARK Status: Off, test code

with AUnit.Test_Fixtures;
with AUnit.Test_Suites;

package Aclida_Unified_Defaults_Tests is

   --  Test fixture for unified defaults tests.
   type Defaults_Test is new AUnit.Test_Fixtures.Test_Fixture with null record;

   --  Verifies the Help_Layout constants and the default layout record,
   --  plus the auto terminal-width default.
   procedure Test_Default_Help_Layout_Values (T : in out Defaults_Test);

   --  Verifies that Terminal_Width starts at Default_Terminal_Width and that
   --  the resolver always returns a positive width.
   procedure Test_Terminal_Width_Variable_Default (T : in out Defaults_Test);

   --  Verifies the forced and auto modes of the resolver.
   procedure Test_Resolved_Terminal_Width_Modes (T : in out Defaults_Test);

   --  Verifies that a forced Terminal_Width drives Generate_Help's default
   --  width argument.
   procedure Test_Terminal_Width_Reaches_Help (T : in out Defaults_Test);

   --  Verifies that a dynamic completion provider's candidates are all kept
   --  (no framework-level cap).
   procedure Test_Dynamic_Candidates_Not_Capped (T : in out Defaults_Test);

   --  Verifies exit-code constants.
   procedure Test_Exit_Codes (T : in out Defaults_Test);

   --  Returns the unified defaults test suite.
   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Unified_Defaults_Tests;
