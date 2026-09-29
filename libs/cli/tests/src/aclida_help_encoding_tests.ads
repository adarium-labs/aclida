-------------------------------------------------------------------------------
--  Aclida_Help_Encoding_Tests - UTF-8 bytes of generated help (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Help_Encoding_Tests
--
--  Purpose: The variadic ellipsis of a positional placeholder reaches the
--           generated help as one U+2026 (UTF-8 e2 80 a6) on every backend
--           and in every help layout (KI-021).
--
--  Requirements Coverage: FUNC-HELP-013, FUNC-HELP-014
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Help_Encoding_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Help_Encoding_Tests;
