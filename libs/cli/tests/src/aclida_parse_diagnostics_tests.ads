-------------------------------------------------------------------------------
--  Aclida_Parse_Diagnostics_Tests - Parse errors as diagnostics (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Parse_Diagnostics_Tests
--
--  Purpose: The exact stderr of the parse errors (ADR-0030): unknown
--           option and command with their suggestions, missing value,
--           surplus token after an option (KI-007), repeated option
--           (KI-029), out-of-scope option, BSD usage exit code (KI-033),
--           suggestion limits (KI-035 point 3).
--
--  Requirements Coverage: FUNC-DIAG-002, FUNC-DIAG-005, FUNC-DIAG-008,
--                         FUNC-DIAG-010, FUNC-DIAG-011, FUNC-PARSE-023,
--                         FUNC-PARSE-025, FUNC-PARSE-027
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Parse_Diagnostics_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Parse_Diagnostics_Tests;
