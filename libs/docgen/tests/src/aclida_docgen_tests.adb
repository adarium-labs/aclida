-------------------------------------------------------------------------------
--  Aclida_Docgen_Tests - Test Runner for the aclida-doc tool crate
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  AUnit harness for the aclida-doc TOOL crate (generic multi-format
--  documentation tool, ADR-0025): one binary per the single-backend tool
--  contract (tech spec §10.2 / §11), registering the per-module test suites
--  of tech spec §10.2:
--
--    1. Unicode units       — Encode/Decode_Next/Is_Valid_UTF8/Roff_Image
--                             (FUNC-MKDN-017, FUNC-MAN-014).
--    2. Json_Reader units   — envelope gate, tree/order decode, tolerance
--                             policy, decode-to-UTF-8 escape corpus,
--                             malformed corpus (REQ-MAN-001, FUNC-MKDN-017).
--    3. Roff_Escape units   — Protect_Output_Line + Guard_Line_Start
--                             + ASCII purity (FUNC-MAN-013/014, REQ-MAN-004).
--    4. Roff units          — macro emission + buffer contract (FUNC-MAN-002,
--                             012, 015; REQ-MAN-004).
--    5. Filename units      — shared page name / extension helper
--                             (FUNC-MAN-011/021, FUNC-MKDN-010/014).
--    6. Options units       — tool CLI surface incl. --format (§4.7,
--                             REQ-MKDN-006).
--    7. Man_Renderer units  — man page assembly (§4.3/§4.6) incl.
--                             determinism (FUNC-MAN-015).
--    8. Markdown_Escape     — inline/table/block-guard escaping
--                             (FUNC-MKDN-016/017).
--    9. Markdown units      — deterministic Markdown buffer emitters
--                             (FUNC-MKDN-002/018).
--   10. Markdown_Renderer   — per-command GFM page assembly (§4.3/§4.6,
--                             FUNC-MKDN-002..019).
--   11. Format_Selector     — dispatcher routing + per-format determinism
--                             (REQ-MKDN-006, FUNC-MKDN-018).
--   12. Man golden tree     — full byte-compare pipeline over pinned
--                             producer dumps under goldens/man/ (REQ-MAN-006).
--   13. Markdown golden     — full byte-compare pipeline over the same dumps
--                             under goldens/markdown/ (REQ-MKDN-002).
--   14. Gates               — schema-only / packaging / parse-gate
--                             obligations (REQ-MAN-002/003/005, REQ-MKDN-001/003).
--   15. Dump fidelity       — JSON -> reader -> man/Markdown for the facets a
--                             hand-built model would mask (REQ-MAN-009,
--                             FUNC-MKDN-009/010, tolerance policy).
--
--  Invocation (documented contract of this crate):
--
--      cd libs/docgen/tests && alr build && ./bin/aclida_docgen_tests
--
--  Run from ANY directory by pointing ACLIDA_DOCGEN_TEST_DATA_DIR at
--  libs/docgen/test-data (see Aclida_Docgen_Golden_Tests).

with Ada.Command_Line;
with AUnit;
with AUnit.Run;
with AUnit.Reporter.Text;
with AUnit.Test_Suites;
with Aclida_Docgen_Unicode_Tests;
with Aclida_Docgen_Json_Reader_Tests;
with Aclida_Docgen_Roff_Escape_Tests;
with Aclida_Docgen_Roff_Tests;
with Aclida_Docgen_Filename_Tests;
with Aclida_Docgen_Options_Tests;
with Aclida_Docgen_Renderer_Tests;
with Aclida_Docgen_Markdown_Escape_Tests;
with Aclida_Docgen_Markdown_Tests;
with Aclida_Docgen_Markdown_Renderer_Tests;
with Aclida_Docgen_Format_Selector_Tests;
with Aclida_Docgen_Golden_Tests;
with Aclida_Docgen_Markdown_Golden_Tests;
with Aclida_Docgen_Gates_Tests;
with Aclida_Docgen_Dump_Fidelity_Tests;
with Aclida_Docgen_Aclida2_Facets_Tests;
with Aclida_Docgen_Doc_Facts_Tests;

use type AUnit.Status;

procedure Aclida_Docgen_Tests is

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite;

   function All_Tests return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (Aclida_Docgen_Unicode_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Json_Reader_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Roff_Escape_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Roff_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Filename_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Options_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Renderer_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Markdown_Escape_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Markdown_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Markdown_Renderer_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Format_Selector_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Golden_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Markdown_Golden_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Gates_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Dump_Fidelity_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Aclida2_Facets_Tests.Suite);
      Result.Add_Test (Aclida_Docgen_Doc_Facts_Tests.Suite);
      return Result;
   end All_Tests;

   --  Report the AUnit status so a failed assertion or an unexpected error
   --  (a test raising Storage_Error, say) reaches the process exit code:
   --  AUnit.Run.Test_Runner discards it and the binary always exits 0, which
   --  let a red suite pass `gmake test` and CI.
   function Run is new AUnit.Run.Test_Runner_With_Status (All_Tests);
   Reporter : AUnit.Reporter.Text.Text_Reporter;

begin
   Ada.Command_Line.Set_Exit_Status
     (if Run (Reporter) = AUnit.Success
      then Ada.Command_Line.Success
      else Ada.Command_Line.Failure);
end Aclida_Docgen_Tests;
