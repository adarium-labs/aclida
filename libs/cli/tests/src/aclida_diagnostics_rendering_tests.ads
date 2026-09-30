-------------------------------------------------------------------------------
--  Aclida_Diagnostics_Rendering_Tests - Terminal rendering of diagnostics (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Diagnostics_Rendering_Tests
--
--  Purpose: Byte-exact tests of Aclida.CLI.Diagnostics.Rendering: the rustc
--           layout, markers and labels, re-quoting, long lines, blocks
--           without spans, colour on and off.
--
--  Requirements Coverage: FUNC-DIAG-001, FUNC-DIAG-002, FUNC-DIAG-003,
--                         FUNC-DIAG-004, FUNC-DIAG-006
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Diagnostics_Rendering_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Diagnostics_Rendering_Tests;
