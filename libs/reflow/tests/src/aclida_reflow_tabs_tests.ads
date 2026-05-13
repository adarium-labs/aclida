-------------------------------------------------------------------------------
--  Aclida.Reflow Tab Expansion Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Tabs_Tests
--
--  Purpose: AUnit test suite for tab expansion semantics during tokenisation:
--           FUNC-REFLOW-060..062.
--
--  Responsibilities:
--     * Tabs expanded to spaces at tokenisation time (FUNC-REFLOW-060)
--     * Post-tokenisation no-tab invariant: no U+0009 in output (FUNC-REFLOW-061)
--     * Tab_Width default = 8; any Positive value accepted (FUNC-REFLOW-062)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-060) @relation(FUNC-REFLOW-061) @relation(FUNC-REFLOW-062)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Tabs_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Tabs_Tests;
