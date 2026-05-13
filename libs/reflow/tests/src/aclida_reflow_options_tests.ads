-------------------------------------------------------------------------------
--  Aclida.Reflow Options Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Options_Tests
--
--  Purpose: AUnit test suite for Wrap_Options defaults and the
--           Default_Wrap_Options constant.
--
--  Responsibilities:
--     * Verify Long_Word_Mode enum literals (FUNC-REFLOW-005)
--     * Verify Wrap_Options.Width default = 80 (FUNC-REFLOW-006)
--     * Verify Wrap_Options.Initial_Indent default = empty (FUNC-REFLOW-006)
--     * Verify Wrap_Options.Subsequent_Indent default = empty (FUNC-REFLOW-007)
--     * Verify Wrap_Options.Tab_Width default = 8 (FUNC-REFLOW-008)
--     * Verify Wrap_Options.Break_On_Hyphens default = True (FUNC-REFLOW-009)
--     * Verify Wrap_Options.Preserve_Ansi default = True (FUNC-REFLOW-009)
--     * Verify Wrap_Options.Ambiguous_Wide default = False (FUNC-REFLOW-009)
--     * Verify Wrap_Options.Long_Word_Policy default = Overflow (FUNC-REFLOW-005)
--     * Verify Default_Wrap_Options equals aggregate default (FUNC-REFLOW-005..009)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-005) @relation(FUNC-REFLOW-006) @relation(FUNC-REFLOW-007)
--    @relation(FUNC-REFLOW-008) @relation(FUNC-REFLOW-009)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Options_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Options_Tests;
