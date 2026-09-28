-------------------------------------------------------------------------------
--  Aclida_Occurrence_Policy_Tests - Option and flag occurrence policy
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Occurrence_Policy_Tests
--
--  Purpose: AUnit TDD suite for the occurrence policy of OPTION-OCCURRENCE-
--           POLICY (ADR-0029, KI-003).
--
--  Responsibilities:
--    * Unit tests for Aclida.CLI.Occurrences.Effective, the Arguments
--      occurrence accessors (Set_Occurrences, Get_Declared_Occurrences,
--      Effective_Occurrences, Is_Repeatable) and the Root_Command default
--      policy setter/getter.
--    * End-to-end tests through Root_Command.Run (explicit argv) for every
--      acceptance criterion of FUNC-PARSE-025 (Single / Repeatable /
--      Last_Wins on options and flags, inherited options, environment,
--      root default, help precedence, surplus precedence, translation).
--    * Completion already-used filter derived from the policy
--      (FUNC-SHELL-014 amendment).
--
--  Requirements Coverage:
--    * FUNC-PARSE-025 - Option and Flag Occurrence Policy, AC1..AC19
--      @relation(FUNC-PARSE-025)
--    * FUNC-PARSE-010 - Negatable flags (amended: counting needs Repeatable)
--      @relation(FUNC-PARSE-010)
--    * FUNC-PARSE-011 - Multiple values (amended: repeat needs Repeatable)
--      @relation(FUNC-PARSE-011)
--    * FUNC-SHELL-014 - Already-used filter follows the policy
--      @relation(FUNC-SHELL-014)
--
--  External Effects: Run prints help / diagnostics; env variables are set
--                    and cleared by the environment scenarios.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Occurrence_Policy_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Occurrence_Policy_Tests;
