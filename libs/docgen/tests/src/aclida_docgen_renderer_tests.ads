-------------------------------------------------------------------------------
--  Aclida_Docgen_Renderer_Tests - Unit Tests for Aclida_Docgen.Renderer
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for per-command man page assembly
--  (Aclida_Docgen.Man_Renderer, tech spec sections 4.3 / 4.5 / 4.6).
--
--  @description
--  Hand-BUILT models (test-side builders, no JSON per tech spec §10.2
--  group 2) rendered through Man_Renderer.Render_Man_Tree (the man renderer
--  is selected by the shared dispatcher for Format_Man; see
--  Aclida_Docgen_Format_Selector_Tests):
--  - minimal root-only page: exact byte pins for banner/.TH defaults
--    (.TH title = upper-cased root name, source = "<title> <version>",
--    manual = "<title>", pinned Resolved_Date), NAME with escaped hyphen,
--    bare SYNOPSIS, short-description fallback, absent optional sections,
--    exactly one trailing LF;
--  - fixed §4.3 section order (mandatory four lead, canonical optional
--    band, SEE ALWAYS last);
--  - SUBCOMMANDS dedicated section vs SEE ALSO (parent + siblings, sorted,
--    comma-joined; child refs never in SEE ALSO);
--  - SYNOPSIS conventions (COMMAND/OPTIONS placeholders, direct-mode
--    suppression, positional brackets + variadic ellipsis);
--  - OPTIONS .TP heads with value placeholders, fixed annotation order
--    [required; default; env; sensitive; deprecated] and the Deprecated
--    message paragraph; first-encounter .SS category groups;
--  - inherited-options derivation from the dump tree ONLY (nearest wins,
--    own options dropped);
--  - ENVIRONMENT verbatim names (REQ-MAN-007) + envNames fallback +
--    allow-empty note;
--  - EXIT STATUS facts-only; AUTHORS root-only .PP-joined;
--  - topic pages through the same pipeline (REQ-MAN-006);
--  - --no-section suppression effects;
--  - filename collision -> K_Invalid_Dump; empty NAME -> K_Invalid_Dump;
--  - determinism (FUNC-MAN-015): two renders byte-identical;
--  - pure-ASCII output contract (REQ-MAN-004);
--  - Model tree helpers (Chain_Of, Visible_Subcommands, placeholders);
--  - Section_Order / Is_Mandatory / Heading_Image seams (FUNC-MAN-023/024).

with AUnit.Test_Suites;

package Aclida_Docgen_Renderer_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Renderer_Tests;
