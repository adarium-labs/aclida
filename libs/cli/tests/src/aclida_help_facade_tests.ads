-------------------------------------------------------------------------------
--  Aclida_Help_Facade_Tests - Public pull-facade tests for the help document
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Help_Facade_Tests
--
--  Purpose:
--    AUnit suite for the help extension contract v2 (ADR-0036): the public
--    query facade over a built Help_Document (llr_12_help.22-24), the
--    Renderer_Func profile and materialisation (llr_12_help.21), the
--    Render_Section helper (llr_12_help.25), the handle lifetime and nested
--    generation (llr_12_help.26), the 8 KiB public-type bound
--    (llr_12_help.27), the private placement of the IR records
--    (llr_12_help.28) and the in-place builder construction
--    (llr_12_help.29).
--
--  Design Notes:
--    The only unit a custom renderer may name is Aclida.CLI.Help; the suite
--    itself also uses the test-project seams (Help.Test_Seam,
--    Help.Builder.Test_Seam) to read the live-allocation counters.
--
--  External Effects: None (test suite definition only)
--  Thread Safety: Not applicable
--  SPARK Status: Not applicable (test code)

with AUnit.Test_Suites;

package Aclida_Help_Facade_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Facade_Tests;
