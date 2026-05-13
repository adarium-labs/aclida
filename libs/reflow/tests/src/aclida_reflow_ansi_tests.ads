-------------------------------------------------------------------------------
--  Aclida.Reflow ANSI Preservation Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Ansi_Tests
--
--  Purpose: AUnit test suite for ANSI CSI/Fe sequence preservation across
--           line breaks during Wrap.
--
--  Responsibilities:
--     * SGR sequences have visible width 0 in Wrap (FUNC-REFLOW-040)
--     * Preserve_Ansi default is True (FUNC-REFLOW-041)
--     * ESC[0m emitted at end of line when active-style stack is non-empty (FUNC-REFLOW-042)
--     * Active styles replayed after indent on the next line (FUNC-REFLOW-043)
--     * Stray ESC dropped silently (FUNC-REFLOW-044)
--     * Active-style stack stacking / SGR accumulation (FUNC-REFLOW-045)
--     * SGR with param 0 clears active-style stack (FUNC-REFLOW-046)
--     * Preserve_Ansi=False passes through opaquely without injection (FUNC-REFLOW-041)
--     * Golden round-trip fixture: "Hello \x1b[31;1mWorld\x1b[0m of Reflow" wrapped to Width=10
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-040) @relation(FUNC-REFLOW-041) @relation(FUNC-REFLOW-042)
--    @relation(FUNC-REFLOW-043) @relation(FUNC-REFLOW-044) @relation(FUNC-REFLOW-045)
--    @relation(FUNC-REFLOW-046)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Ansi_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Ansi_Tests;
