-------------------------------------------------------------------------------
--  Aclida_Option_Delimiter_Tests - Declared option delimiters and word
--  capture
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Option_Delimiter_Tests
--
--  Purpose: AUnit TDD suite for the delimiter half of the option value
--           surface (ADR-0031, tech spec option-value-surface.md): an option
--           declares delimiter characters, every value word is split on
--           them, and the values obtained count toward the per-occurrence
--           arity.
--
--  Responsibilities:
--    * Unit tests for Aclida.CLI.Arity.Delimited_Field_Count /
--      Delimited_Field / Delimited_Field_Span (empty fields, multi-character
--      sets, a non-ASCII delimiter, code-point spans).
--    * Unit tests for the Aclida.CLI.Arguments accessors (Set/Get_Delimiters,
--      Has_Delimiters, Canonical_Delimiter, Get_Word_Capture, re-exports,
--      Split_Option_Value, Captures_Following_Words,
--      Has_Consistent_Value_Surface) and the Add_Option precondition.
--    * Unit tests for the parser definitions (Def_* Delimiters,
--      Options_Equal) and the field-counting variadic loop.
--    * Declaration checks of the six typed generics (Delimiters /
--      Word_Capture on Create_Option).
--    * End-to-end tests through Root_Command.Run for FUNC-PARSE-015
--      AC1..AC11.
--
--  Requirements Coverage:
--    * FUNC-PARSE-015 - Delimiter-Separated Values, AC1..AC11
--      @relation(FUNC-PARSE-015)
--    * FUNC-PARSE-024 - Option arity counts the values after splitting
--      @relation(FUNC-PARSE-024)
--    * FUNC-PARSE-030 - Empty fields are values @relation(FUNC-PARSE-030)
--    * FUNC-PARSE-023 - Surplus token after a delimited option (list hint)
--      @relation(FUNC-PARSE-023)
--
--  External Effects: Run prints help / diagnostics.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Option_Delimiter_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Option_Delimiter_Tests;
