-------------------------------------------------------------------------------
--  Aclida.Style Visible Width Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Width_Tests
--
--  Purpose: AUnit test suite for Visible_Width Unicode-aware measurement.
--
--  Responsibilities:
--    * Verify Visible_Width function contract (FUNC-STYLE-050)
--    * Verify umwi delegation boundary contract (FUNC-STYLE-051)
--    * Verify render-equivalence invariant (FUNC-STYLE-052)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-050) @relation(FUNC-STYLE-051) @relation(FUNC-STYLE-052)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Width_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Width_Tests;
