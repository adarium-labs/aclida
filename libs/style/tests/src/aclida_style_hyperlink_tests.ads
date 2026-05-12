-------------------------------------------------------------------------------
--  Aclida.Style Hyperlink Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Hyperlink_Tests
--
--  Purpose: AUnit test suite for OSC 8 hyperlink emission and fallback.
--
--  Responsibilities:
--    * Verify Hyperlink_Fallback enumeration (FUNC-STYLE-030)
--    * Verify Hyperlink function signature (FUNC-STYLE-031)
--    * Verify four-state hyperlink support classification (FUNC-STYLE-032)
--    * Verify OSC 8 sequence encoding (FUNC-STYLE-033)
--    * Verify Plain_Text fallback (FUNC-STYLE-034)
--    * Verify Text_Then_URL fallback (FUNC-STYLE-035)
--    * Verify URL minimal validation (FUNC-STYLE-036)
--    * Verify Try_Hyperlink diagnostic variant (FUNC-STYLE-037)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-030) @relation(FUNC-STYLE-031) @relation(FUNC-STYLE-032)
--    @relation(FUNC-STYLE-033) @relation(FUNC-STYLE-034) @relation(FUNC-STYLE-035)
--    @relation(FUNC-STYLE-036) @relation(FUNC-STYLE-037)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Hyperlink_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Hyperlink_Tests;
