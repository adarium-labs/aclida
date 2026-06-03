-------------------------------------------------------------------------------
--  Aclida.Style Adaptive_Color Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Adaptive_Color_Tests
--
--  Purpose: AUnit test suite for the Adaptive_Color value type, the
--           Adaptive_Color_For constructors, the Empty_Adaptive_Color
--           constant, and structural equality (OQ-V2-5).
--
--  Responsibilities:
--    * Verify Adaptive_Color_For (Common) stores the profile in both slots
--      (FUNC-STYLE-081)
--    * Verify Adaptive_Color_For (Light, Dark) stores distinct profiles
--      (FUNC-STYLE-082)
--    * Verify Empty_Adaptive_Color baseline constant (FUNC-STYLE-088)
--    * Verify structural equality: reflexivity, round-trip, negative
--      (OQ-V2-5 deferred to Phase 4 — addressed here)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-081) @relation(FUNC-STYLE-082)
--    @relation(FUNC-STYLE-088)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Adaptive_Color_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Adaptive_Color_Tests;
