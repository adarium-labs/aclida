-------------------------------------------------------------------------------
--  Aclida.Reflow Indent/Dedent Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Indent_Dedent_Tests
--
--  Purpose: AUnit test suite for the Indent and Dedent functions.
--
--  Responsibilities:
--     * Indent: empty lines pass through unchanged (FUNC-REFLOW-025)
--     * Indent: prefix prepended to each non-empty line (FUNC-REFLOW-025)
--     * Indent: idempotent composition Indent(Indent(T,P),P) = Indent(T, P&P) (FUNC-REFLOW-025)
--     * Dedent: common leading whitespace stripped (FUNC-REFLOW-026)
--     * Dedent: empty lines ignored when computing common prefix (FUNC-REFLOW-027)
--     * Dedent: no-op when no common prefix (FUNC-REFLOW-028)
--     * Dedent: idempotent Dedent(Dedent(T)) = Dedent(T) (FUNC-REFLOW-028)
--     * ANSI bytes pass through unchanged in both functions (FUNC-REFLOW-029)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-025) @relation(FUNC-REFLOW-026) @relation(FUNC-REFLOW-027)
--    @relation(FUNC-REFLOW-028) @relation(FUNC-REFLOW-029)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Indent_Dedent_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Indent_Dedent_Tests;
