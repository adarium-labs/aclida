-------------------------------------------------------------------------------
--  Aclida_Option_Level_Binding_Tests - Option binding by command level
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Option_Level_Binding_Tests
--
--  Purpose: AUnit TDD suite for FUNC-PARSE-027 (OPTION-OCCURRENCE-POLICY
--           lot, ADR-0029 section 3): every option / flag occurrence binds to
--           the nearest visible declaration walking from the command level
--           where it appears up to the root; out-of-scope occurrences are
--           handled like unknown options.
--
--  Responsibilities:
--    * End-to-end tests through Root_Command.Run for each acceptance
--      criterion of FUNC-PARSE-027 (distinct / inherited declarations,
--      nested levels, short spellings, Inheritable => False, "--",
--      spelling-shape configuration error, context origin, Strict /
--      Permissive / Collector handling of out-of-scope occurrences,
--      precedence against help, built-ins in scope at every level).
--
--  Requirements Coverage:
--    * FUNC-PARSE-027 - Option Binding by Command Level, AC1..AC14
--      (AC14 "completion --install" is not executed: it would install a
--      completion script into the user's shell configuration)
--      @relation(FUNC-PARSE-027)
--
--  External Effects: Run prints help / version / diagnostics.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Option_Level_Binding_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Option_Level_Binding_Tests;
