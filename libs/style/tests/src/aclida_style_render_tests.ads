-------------------------------------------------------------------------------
--  Aclida.Style Render Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Render_Tests
--
--  Purpose: AUnit test suite for Render capability-aware SGR emission.
--
--  Responsibilities:
--    * Verify Render function signature and passthrough (FUNC-STYLE-020)
--    * Verify color-level delegation to termicap (FUNC-STYLE-021)
--    * Verify no silent Color_Index_16 upgrade (FUNC-STYLE-022)
--    * Verify SGR color emission forms per level (FUNC-STYLE-023)
--    * Verify combined single SGR sequence (FUNC-STYLE-024)
--    * Verify full reset after every styled span (FUNC-STYLE-025)
--    * Verify no-ANSI passthrough when Color=None (FUNC-STYLE-026)
--    * Verify strip-round-trip invariant (FUNC-STYLE-027)
--    * Verify downsampling delegation (FUNC-STYLE-028)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-020) @relation(FUNC-STYLE-021) @relation(FUNC-STYLE-022)
--    @relation(FUNC-STYLE-023) @relation(FUNC-STYLE-024) @relation(FUNC-STYLE-025)
--    @relation(FUNC-STYLE-026) @relation(FUNC-STYLE-027) @relation(FUNC-STYLE-028)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Render_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Render_Tests;
