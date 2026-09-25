-------------------------------------------------------------------------------
--  Aclida_Docgen_Roff_Tests - Unit Tests for Aclida_Docgen.Roff
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the man(7) macro writer layer and output buffer
--  (Aclida_Docgen.Roff).
--
--  @description
--  Pinned shapes for the macro emission layer (tech spec §10.2 group 2/3,
--  FUNC-MAN-002/012/015, REQ-MAN-004):
--  - control-line emitters: banner, .TH five-field, .SH, quote-wrapped
--    .SS, .TP, .PP, .RS/.RE, .nf/.fi, .B, .BR (same-run section);
--  - text-line emitters: render-side pass applied as the LAST step
--    (hyphen escaping + line-start guard);
--  - paragraph assembly (§4.4 workbench toBlocks semantics): paragraphs
--    .PP-separated (first block unheaded), all-indented paragraphs become
--    verbatim .RS 4/.nf/escapes/.fi/.RE blocks with embedded HT preserved,
--    3+ consecutive blank lines collapse, empty text appends nothing;
--  - Buffer: append order preserved, Image joins with LF and ends with
--    exactly one trailing LF, empty buffer images to "";
--  - Unicode_Escape emission shape (lowercase hex, no leading zeros) and
--    Is_Valid_Scalar.
--
--  NOTE: Roff is the EMISSION layer; Escape_Line/Guard_Line_Start runs
--  inside Append_Text_Line / Append_Paragraphs.  Append_Br is pinned in
--  its raw form ("name (section)") — the renderer applies the render-side
--  hyphen escapes to reference tokens before emission (layered contract).

with AUnit.Test_Suites;

package Aclida_Docgen_Roff_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Roff_Tests;
