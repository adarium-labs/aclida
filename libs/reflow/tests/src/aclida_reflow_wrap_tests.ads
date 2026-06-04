-------------------------------------------------------------------------------
--  Aclida.Reflow Wrap Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Wrap_Tests
--
--  Purpose: AUnit test suite for the Wrap single-paragraph word-wrap function.
--
--  Responsibilities:
--     * Empty input returns empty output (FUNC-REFLOW-017)
--     * Single word shorter than width is unchanged (FUNC-REFLOW-014)
--     * Multi-word text that fits on one line is unchanged (FUNC-REFLOW-014)
--     * Multi-word text wraps at the correct boundary (FUNC-REFLOW-014)
--     * Initial_Indent is prepended to the first line only (FUNC-REFLOW-012)
--     * Subsequent_Indent is prepended to all lines except the first (FUNC-REFLOW-011)
--     * Embedded LF is collapsed to space before wrapping (FUNC-REFLOW-010)
--     * Embedded CRLF is collapsed to space before wrapping (FUNC-REFLOW-010)
--     * Long word with Overflow stays on its own line (FUNC-REFLOW-015)
--     * Long word with Break_Anywhere splits at cluster boundaries (FUNC-REFLOW-015)
--     * Break_Anywhere force-takes a single wide cluster wider than budget (FUNC-REFLOW-015)
--     * Break_Anywhere keeps a regional-indicator flag cluster atomic (FUNC-REFLOW-015)
--     * Width=1 edge case does not raise (FUNC-REFLOW-016)
--     * Output has no trailing newline (FUNC-REFLOW-013)
--     * Lines are separated by U+000A (FUNC-REFLOW-013)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-010) @relation(FUNC-REFLOW-011) @relation(FUNC-REFLOW-012)
--    @relation(FUNC-REFLOW-013) @relation(FUNC-REFLOW-014) @relation(FUNC-REFLOW-015)
--    @relation(FUNC-REFLOW-016) @relation(FUNC-REFLOW-017)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Wrap_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Wrap_Tests;
