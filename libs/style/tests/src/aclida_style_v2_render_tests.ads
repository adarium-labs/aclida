-------------------------------------------------------------------------------
--  Aclida.Style v2 Render Tests
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Style_V2_Render_Tests
--
--  Purpose: AUnit test suite for the v2 Channel_Profile and
--           Channel_Adaptive Render emission paths, last-write-wins
--           channel precedence, With_Unknown_Background_Fallback builder,
--           and the Strip_Ansi round-trip invariant under the v2 channel
--           variants.
--
--  Responsibilities:
--    * Verify Channel_Profile render in STUB phase (FUNC-STYLE-077, 078)
--    * Verify Channel_Adaptive render in STUB phase (FUNC-STYLE-084, 085)
--    * Verify Strip_Ansi round-trip holds for all v2 channel kinds
--      (FUNC-STYLE-089)
--    * Verify last-write-wins channel semantics (FUNC-STYLE-089B)
--    * Verify With_Unknown_Background_Fallback builder (FUNC-STYLE-091)
--
--  STUB NOTICE (Phase 3 body):
--    Channel_Profile and Channel_Adaptive resolution is STUBBED in the
--    Phase 3 body: both paths return Downsampled_Color'(Level => None).
--    Tests in this suite document STUB golden values ("no SGR emitted for
--    the channel").  Phase 6 will replace the body with the full
--    Resolve_Profile / Resolve_Adaptive implementation; at that point the
--    stub-golden tests must be updated to reflect the real emission output.
--    Affected tests are marked with --  STUB GOLDEN — update in Phase 6.
--
--  Requirements Verification:
--    @relation(FUNC-STYLE-077) @relation(FUNC-STYLE-078)
--    @relation(FUNC-STYLE-084) @relation(FUNC-STYLE-085)
--    @relation(FUNC-STYLE-089) @relation(FUNC-STYLE-089B)
--    @relation(FUNC-STYLE-091)
--
--  External Effects: None (Color_Profile / Adaptive_Color channels do not
--     trigger detection in the stub phase)
--  Thread Safety: N/A — sequential test execution
--  SPARK Status: Not Applicable

with AUnit;
with AUnit.Test_Suites;

package Aclida_Style_V2_Render_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Style_V2_Render_Tests;
