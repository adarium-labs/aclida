-------------------------------------------------------------------------------
--  Aclida_Docgen_Format_Selector_Tests - Unit Tests for the Renderer dispatcher
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for the format dispatcher (Aclida_Docgen.Renderer).
--
--  @description
--  Tech spec section 10.2 group 6 / section 4.1 / section 4.7:
--  - Render_Tree routes Format_Man to the man renderer and Format_Markdown to
--    the Markdown renderer, both producing a non-empty shared page set;
--  - the man format yields ".N" filenames and pure-ASCII roff bodies; the
--    Markdown format yields ".md" filenames and UTF-8 GFM bodies;
--  - --separator is shared: it applies identically to both formats;
--  - Format_Image pins the "--format" value spellings;
--  - determinism (FUNC-MKDN-018): two runs per format are byte-identical.
--
--  The parse-level rejection cases (unknown format, man-only flags under
--  --format markdown) live in Aclida_Docgen_Options_Tests because they are
--  argv-validation concerns of Aclida_Docgen.Options.

with AUnit.Test_Suites;

package Aclida_Docgen_Format_Selector_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Format_Selector_Tests;
