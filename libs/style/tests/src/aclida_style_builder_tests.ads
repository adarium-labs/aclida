-------------------------------------------------------------------------------
--  Aclida.Style Builder Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Builder_Tests
--
--  Purpose: AUnit test suite for Style_Type, Default_Style, New_Style,
--           the With_* builder API, and Merge.
--
--  Responsibilities:
--    * Verify Style_Type tagged private record (FUNC-STYLE-010)
--    * Verify Default_Style / New_Style baseline state (FUNC-STYLE-011)
--    * Verify With_Foreground / With_Background immutability (FUNC-STYLE-012/013)
--    * Verify With_Attribute / With_Bold / With_Italic / With_Underline (FUNC-STYLE-015)
--    * Verify Merge parent-override semantics (FUNC-STYLE-016)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-010) @relation(FUNC-STYLE-011)
--    @relation(FUNC-STYLE-012) @relation(FUNC-STYLE-013)
--    @relation(FUNC-STYLE-015) @relation(FUNC-STYLE-016)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Builder_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Builder_Tests;
