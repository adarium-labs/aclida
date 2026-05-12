-------------------------------------------------------------------------------
--  Aclida.Style Color Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Color_Tests
--
--  Purpose: AUnit test suite for color value types and convenience constructors.
--
--  Responsibilities:
--    * Verify Hex convenience constructor (#RRGGBB and #RGB forms)
--    * Verify named 16-color convenience constructors return correct indices
--    * Verify no-local-color-model invariant (all color types from Termicap)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-005) @relation(FUNC-STYLE-006) @relation(FUNC-STYLE-007)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Color_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Color_Tests;
