-------------------------------------------------------------------------------
--  Aclida.Style ANSI Stripping Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_Ansi_Tests
--
--  Purpose: AUnit test suite for Strip_Ansi tolerant ANSI parser.
--
--  Responsibilities:
--    * Verify Strip_Ansi function contract (FUNC-STYLE-040)
--    * Verify CSI sequence removal (FUNC-STYLE-041)
--    * Verify OSC sequence removal (FUNC-STYLE-042)
--    * Verify DCS/SOS/PM/APC sequence removal (FUNC-STYLE-043)
--    * Verify single-character ESC sequence removal (FUNC-STYLE-044)
--    * Verify tolerant handling of malformed sequences (FUNC-STYLE-045)
--    * Verify idempotence invariant (FUNC-STYLE-046)
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-040) @relation(FUNC-STYLE-041) @relation(FUNC-STYLE-042)
--    @relation(FUNC-STYLE-043) @relation(FUNC-STYLE-044) @relation(FUNC-STYLE-045)
--    @relation(FUNC-STYLE-046)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_Ansi_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_Ansi_Tests;
