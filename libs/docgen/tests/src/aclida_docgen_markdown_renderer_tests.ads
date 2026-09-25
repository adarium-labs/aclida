-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Renderer_Tests - Unit Tests for Markdown_Renderer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for per-command GFM page assembly
--  (Aclida_Docgen.Markdown_Renderer).
--
--  @description
--  Hand-BUILT models (test-side builders, no JSON per tech spec section 10.2
--  group 5) rendered through Render_Markdown_Tree, pinning the fixed section
--  layout and the facet matrix (sections 4.3 / 4.6):
--  - H1 rules: root page = info.title (fallback root name); non-root page =
--    the qualified command name, both in code spans;
--  - header: summary paragraph, Version <v>, Authors: a, b (absent omitted);
--  - Usage (FUNC-MKDN-006): always present, bare fence, [COMMAND]/[OPTIONS]
--    placeholders, direct-mode suppression, positional <NAME>/[NAME]/"...";
--  - Options (FUNC-MKDN-008): table, code-spanned spellings + value
--    placeholder, fixed annotation order, category grouping, hidden filtered;
--  - Options inherited (FUNC-MKDN-015): dump-tree derivation, nearest-wins
--    dedup, own names dropped, flat table;
--  - Arguments (FUNC-MKDN-009): table, annotations, optional kind;
--  - Commands (FUNC-MKDN-010): relative .md links, aliases, (topic),
--    category grouping, registration order;
--  - Environment (FUNC-MKDN-012): one table, entity/bound/roll-up ordering,
--    verbatim names, effect texts;
--  - Exit status (FUNC-MKDN-011): declaration order, omitted when absent;
--  - See also (FUNC-MKDN-014): parent first, then siblings in registration
--    order, children never duplicated;
--  - topic commands (FUNC-MKDN-013) as first-class pages;
--  - conditional omission (FUNC-MKDN-019) and the ASCII "..." pin
--    (FUNC-MKDN-006);
--  - escaped pipes in table cells (FUNC-MKDN-016);
--  - determinism (FUNC-MKDN-018), hidden exclusion, filename collision;
--  - filenames use the ".md" extension via the shared Filename builder;
--  - Section_Order / Is_Mandatory / Heading_Image catalogue seams.

with AUnit.Test_Suites;

package Aclida_Docgen_Markdown_Renderer_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Markdown_Renderer_Tests;
