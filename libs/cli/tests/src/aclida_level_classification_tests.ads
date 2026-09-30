-------------------------------------------------------------------------------
--  Aclida_Level_Classification_Tests - Classification by command level (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Level_Classification_Tests
--
--  Purpose: The lexer and the parser read each argv element with the
--           declarations of its command level (KI-024), sub-command words
--           are resolved before positional binding, direct mode included
--           (KI-026), and every token records its argv location (ADR-0030).
--
--  Requirements Coverage: FUNC-PARSE-027 (amended), FUNC-PARSE-028
--                         (amended), FUNC-CMD-006 (amended), FUNC-DIAG-001
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Level_Classification_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Level_Classification_Tests;
