-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Escape_Tests - Unit Tests for Markdown_Escape
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for CommonMark escaping (Aclida_Docgen.Markdown_Escape).
--
--  @description
--  Tech spec section 10.2 group 4 / section 3.6 (FUNC-MKDN-016/017):
--  - Code_Span: inline-code wrapping, one backtick by default, a longer fence
--    when the token itself carries backtick runs;
--  - Escape_Text inline metacharacters: \ ` * _ [ ] < > | (backslash first);
--  - Escape_Text block line-start guard: # > - + * ` ~ and ordered-list
--    markers, applied only at a line start (after optional indentation);
--  - Escape_Table_Cell: single-line collapse (no LF survives) plus the
--    guaranteed pipe escaping;
--  - composed order: the escaping set is applied to the source, never to its
--    own output (no double escaping of an inserted backslash);
--  - non-ASCII UTF-8 bytes pass through untouched (FUNC-MKDN-017).

with AUnit.Test_Suites;

package Aclida_Docgen_Markdown_Escape_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Markdown_Escape_Tests;
