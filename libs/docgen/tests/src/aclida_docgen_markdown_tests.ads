-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Tests - Unit Tests for Aclida_Docgen.Markdown
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the deterministic Markdown output buffer
--  (Aclida_Docgen.Markdown).
--
--  @description
--  Tech spec section 10.2 / sections 4.1-4.4 (FUNC-MKDN-002/018):
--  - Buffer: empty by default, append order is output order, Image joins with
--    LF and ends with exactly one trailing LF;
--  - fixed HTML-comment banner (no timestamp);
--  - ATX heading emitter (H1/H2/H3+);
--  - body/paragraph model: blank-line split, all-indented paragraphs become
--    fenced code blocks, 3+ consecutive blank output lines collapse to one,
--    plain lines escaped line-by-line;
--  - GFM table header/row emitters;
--  - bare and language-tagged fence emitters;
--  - bullet-list emitter.

with AUnit.Test_Suites;

package Aclida_Docgen_Markdown_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Markdown_Tests;
