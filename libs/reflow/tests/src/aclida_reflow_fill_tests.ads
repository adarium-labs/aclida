-------------------------------------------------------------------------------
--  Aclida.Reflow Fill Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Fill_Tests
--
--  Purpose: AUnit test suite for the Fill multi-paragraph wrap function.
--
--  Responsibilities:
--     * Single paragraph behaves identically to Wrap (FUNC-REFLOW-020)
--     * Two paragraphs separated by one blank line (FUNC-REFLOW-021)
--     * Three paragraphs with varying blank-line run counts preserved (FUNC-REFLOW-021)
--     * Initial_Indent applies only to first paragraph's first line (FUNC-REFLOW-022)
--     * Embedded newlines within a paragraph are normalised (FUNC-REFLOW-023)
--     * Empty input returns empty output (FUNC-REFLOW-024)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-020) @relation(FUNC-REFLOW-021) @relation(FUNC-REFLOW-022)
--    @relation(FUNC-REFLOW-023) @relation(FUNC-REFLOW-024)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Fill_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Fill_Tests;
