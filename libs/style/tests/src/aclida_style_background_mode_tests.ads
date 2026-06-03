-------------------------------------------------------------------------------
--  Aclida.Style Background_Mode Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Background_Mode_Tests
--
--  Purpose: AUnit test suite for the Background_Mode native ternary
--           enumeration, the lazy detection cache surface
--           (Current_Background_Mode, Refresh_Background_Cache), and the
--           Background_Detection_Strategy round-trip.
--
--  Responsibilities:
--    * Verify Background_Mode ternary literals exist and are correctly
--      ordered (FUNC-STYLE-060)
--    * Verify Current_Background_Mode is callable and returns Unknown in
--      a non-TTY test environment (FUNC-STYLE-063)
--    * Verify Refresh_Background_Cache can be called without exception
--      (FUNC-STYLE-061)
--    * Verify Set/Get Background_Detection_Strategy round-trip (OQ-V2-2)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-060) @relation(FUNC-STYLE-061)
--    @relation(FUNC-STYLE-063)
--
--  External Effects: Calls into the package-level detection cache (clears
--     and re-populates it).  Tests restore strategy state where possible.
--  Thread Safety: N/A — sequential test execution
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Background_Mode_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Background_Mode_Tests;
