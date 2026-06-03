-------------------------------------------------------------------------------
--  Aclida.Style Color_Profile Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Color_Profile_Tests
--
--  Purpose: AUnit test suite for the Color_Profile value type, its slot
--           builders (With_True_Color, With_Color_256), the
--           Empty_Color_Profile constant, Color_Profile_Result hex builder
--           diagnostics, and the §4.1 cross-product slot transition table.
--
--  Responsibilities:
--    * Verify Empty_Color_Profile baseline constant (FUNC-STYLE-071)
--    * Verify With_True_Color RGB / R+G+B / Hex overloads (FUNC-STYLE-072, 073)
--    * Verify Color_Profile_Result Ok / Err accessors (FUNC-STYLE-073)
--    * Verify With_Color_256 slot routing: >15 → 256-slot; ≤15 → 16-slot
--      (FUNC-STYLE-074)
--    * Verify structural equality and §4.1 cross-product slot transitions
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-071) @relation(FUNC-STYLE-072)
--    @relation(FUNC-STYLE-073) @relation(FUNC-STYLE-074)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Color_Profile_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Color_Profile_Tests;
