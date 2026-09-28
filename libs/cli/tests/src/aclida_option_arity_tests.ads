-------------------------------------------------------------------------------
--  Aclida_Option_Arity_Tests - Per-occurrence option arity and required
--  options
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Option_Arity_Tests
--
--  Purpose: AUnit TDD suite for the arity half of OPTION-OCCURRENCE-POLICY
--           (ADR-0029 section 1, KI-003): option arity counts the values of
--           ONE occurrence, and "required" is a separate declaration.
--
--  Responsibilities:
--    * Unit tests for the parse-tree occurrence boundaries
--      (Parsed_Option.Is_Continuation / Position, Parsed_Flag.Position,
--      Nodes_Equal) and the parser's bounded variadic capture
--      (Option_Def.Max_Values).
--    * Unit tests for the typed option factories: default arity exactly 1,
--      minimum-0 precondition, Required parameter, Is_Required / Set_Required.
--    * End-to-end tests through Root_Command.Run for every acceptance
--      criterion of FUNC-PARSE-024 and FUNC-PARSE-026, and the option
--      criteria of FUNC-SHELL-002-H (environment / provider value lists).
--
--  Requirements Coverage:
--    * FUNC-PARSE-024 - Option Arity Counts Values per Occurrence, AC1..AC11
--      @relation(FUNC-PARSE-024)
--    * FUNC-PARSE-026 - Required Options, AC1..AC7, AC10, AC11 (AC8 / AC9 in
--      Aclida_Occurrence_Help_IR_Tests) @relation(FUNC-PARSE-026)
--    * FUNC-PARSE-014 - Arity per occurrence, minimum >= 1, validated for
--      options @relation(FUNC-PARSE-014)
--    * FUNC-SHELL-002-H - Multi-value environment decoding, AC1..AC3
--      @relation(FUNC-SHELL-002-H)
--
--  External Effects: Run prints help / diagnostics; env variables are set
--                    and cleared by the environment scenarios.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Option_Arity_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Option_Arity_Tests;
