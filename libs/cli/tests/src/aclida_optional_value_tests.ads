-------------------------------------------------------------------------------
--  Aclida_Optional_Value_Tests - Optional-value options (FUNC-PARSE-029)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Optional_Value_Tests
--
--  Purpose: AUnit TDD suite for optional-value options (ADR-0031 section 2,
--           option B1, KI-015): ``--color`` / ``--color=never`` declared
--           through Create_Optional_Value_Option, with mandatory implicit
--           value(s) bound by a bare occurrence.
--
--  Responsibilities:
--    * The four factory overloads (A/B/C/D) for strings and enumerations,
--      declaration checks for integers, floats, fixed-point and modular
--      types, and the factory preconditions (FUNC-PARSE-029 AC10).
--    * The Aclida.CLI.Arguments accessors of the value surface:
--      Is_Optional_Value, Implicit_Count, Get_Implicit_Value(_As_String),
--      Captures_Following_Words, Has_Consistent_Value_Surface,
--      Get_Default_Hint.
--    * Parser level: Def_Option (Optional_Value => True), bare occurrence
--      (AST.Make_Option_No_Value), attached forms, the same-element rule,
--      Options_Equal.
--    * Declarations of one spelling with different token shapes
--      (FUNC-PARSE-027/028 amended, FUNC-PARSE-029 "Token shape").
--    * End-to-end tests through Root_Command.Run for every acceptance
--      criterion of FUNC-PARSE-029, and FUNC-SHELL-002-H AC7.
--
--  Requirements Coverage:
--    * FUNC-PARSE-029 - Optional-Value Options, AC1..AC12
--      @relation(FUNC-PARSE-029)
--    * FUNC-PARSE-030 - Explicit Empty Values (``--color=``, ``-c=``)
--      @relation(FUNC-PARSE-030)
--    * FUNC-SHELL-002-H - AC7 (implicit value never bound from the
--      environment) @relation(FUNC-SHELL-002-H)
--    * FUNC-SHELL-002-F - empty environment variable @relation(FUNC-SHELL-002-F)
--    * FUNC-PARSE-025 / FUNC-PARSE-026 / FUNC-PARSE-027 / FUNC-PARSE-028 -
--      occurrence policy, Required, classification by level and declaration
--      checks applied to optional-value options
--      @relation(FUNC-PARSE-025) @relation(FUNC-PARSE-026)
--      @relation(FUNC-PARSE-027) @relation(FUNC-PARSE-028)
--    * FUNC-HELP-020 - Default_Hint of the no-default overloads
--      @relation(FUNC-HELP-020)
--
--  External Effects: Run prints help / diagnostics; the environment
--                    scenarios set and clear APP_COLOR.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Optional_Value_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Optional_Value_Tests;
