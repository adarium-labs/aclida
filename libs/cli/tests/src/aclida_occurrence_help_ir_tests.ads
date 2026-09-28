-------------------------------------------------------------------------------
--  Aclida_Occurrence_Help_IR_Tests - Help annotations and Command IR facets
--  of the option occurrence policy
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Occurrence_Help_IR_Tests
--
--  Purpose: AUnit TDD suite for the derived surfaces of OPTION-OCCURRENCE-
--           POLICY (ADR-0029 section 4): the option arity annotation
--           (FUNC-HELP-005), the ellipsis / "(repeatable)" indicators
--           (FUNC-HELP-015) and the Command IR "x-aclida-occurrences" /
--           "required" members (REQ-IRJSON-014).
--
--  Responsibilities:
--    * Unit tests for Help.Get_Option_Arity_Description (all ten
--      combinations) and its translation-seam routing.
--    * Rendered-help tests through Root_Command.Generate_Help.
--    * Serializer tests through Command.Serialization.Serialize_To_JSON
--      with Make_Dump_Input's Default_Occurrences.
--
--  Requirements Coverage:
--    * FUNC-HELP-005 - Arity display (amended for options), AC1..AC8
--      @relation(FUNC-HELP-005)
--    * FUNC-HELP-015 - Multi-value and repeatable indicators
--      @relation(FUNC-HELP-015)
--    * REQ-IRJSON-014 - x-aclida-occurrences facet, declaration-based
--      "required" @relation(REQ-IRJSON-014)
--    * FUNC-PARSE-026 - AC8 (help) and AC9 (IR) @relation(FUNC-PARSE-026)
--    * FUNC-PARSE-024 - AC3 (help / IR part) @relation(FUNC-PARSE-024)
--
--  External Effects: None beyond the process-wide translation seam.
--  Thread Safety: Not thread-safe (library-level spy state).
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Occurrence_Help_IR_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Occurrence_Help_IR_Tests;
