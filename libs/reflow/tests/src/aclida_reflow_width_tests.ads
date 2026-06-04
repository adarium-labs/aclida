-------------------------------------------------------------------------------
--  Aclida.Reflow Umwi Width Boundary Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Width_Tests
--
--  Purpose: AUnit test suite verifying Umwi-driven visible-width policy:
--           FUNC-REFLOW-050..054.
--
--  Responsibilities:
--     * All width measurements must be via Umwi (FUNC-REFLOW-050)
--     * Ambiguous_Wide=False vs True produces different output on ambiguous chars (FUNC-REFLOW-051)
--     * CJK adjacent-wide-cluster break rule (FUNC-REFLOW-052)
--     * 5-CJK paragraph wrap exercises cluster-driven Visible_Width path (FUNC-REFLOW-052)
--     * Latin breaks only at whitespace (primary) and hyphens (secondary) (FUNC-REFLOW-053)
--     * Mixed-script input must not crash or produce malformed output (FUNC-REFLOW-054)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-050) @relation(FUNC-REFLOW-051) @relation(FUNC-REFLOW-052)
--    @relation(FUNC-REFLOW-053) @relation(FUNC-REFLOW-054)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Width_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Width_Tests;
