-------------------------------------------------------------------------------
--  Aclida.Reflow Truncate Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Reflow_Truncate_Tests
--
--  Purpose: AUnit test suite for the Truncate cluster-walk truncation function.
--
--  Responsibilities:
--     * Text that fits is returned unchanged (FUNC-REFLOW-030)
--     * Truncation appends default ellipsis (U+2026) (FUNC-REFLOW-033)
--     * Truncation with custom ellipsis string (FUNC-REFLOW-033)
--     * Ellipsis wider than Width: returns longest fitting prefix of ellipsis (FUNC-REFLOW-032)
--     * Empty input returns empty output (FUNC-REFLOW-034)
--     * Width=1 edge case does not raise (FUNC-REFLOW-030)
--     * Truncation inside styled text appends ESC[0m (FUNC-REFLOW-031)
--     * Emoji at cut point is dropped entirely, never partially kept (FUNC-REFLOW-030)
--     * Emoji that fits exactly in remaining budget is kept whole (FUNC-REFLOW-030)
--     * Styled emoji + ellipsis round-trip preserves ANSI and cluster atomicity (FUNC-REFLOW-031)
--
--  Requirements Verification:
--    @relation(FUNC-REFLOW-030) @relation(FUNC-REFLOW-031) @relation(FUNC-REFLOW-032)
--    @relation(FUNC-REFLOW-033) @relation(FUNC-REFLOW-034)
--
--  External Effects: None
--  Thread Safety: N/A — pure test code
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Reflow_Truncate_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Reflow_Truncate_Tests;
