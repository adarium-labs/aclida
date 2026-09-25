-------------------------------------------------------------------------------
--  Aclida_Docgen_Filename_Tests - Unit Tests for Aclida_Docgen.Filename
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  AUnit suite for page-name / filename derivation (Aclida_Docgen.Filename).
--
--  @description
--  Pinning FUNC-MAN-011 / FUNC-MAN-021 / FUNC-MAN-009 / REQ-MAN-008
--  (tech spec §10.2 group 4):
--  - root page name = {command-name} (e.g. "myapp");
--  - child page name = {root}{sep}{child} (e.g. "myapp-install");
--  - deep nesting prepends every ancestor with the same separator
--    (e.g. "myapp-a-b-c").
--  - separator is configurable and applies consistently (FUNC-MAN-021):
--    "myapp_install" under --separator _;
--  - spaces in command names are replaced by the separator;
--  - Page_Filename = Page_Name & "." & section image ("myapp.1", with the
--    same-run section digit);
--  - Page_Filename_With_Extension is the extension-parameterised builder
--    shared by both renderers: "md" yields "myapp.md"/"myapp-install.md",
--    and Page_Filename is its man section-image wrapper (FUNC-MKDN-010/014);
--  - Page_Name IS the shared reference token: filenames and .BR
--    cross-references derive from the same builder (REQ-MAN-008's
--    no-drift rule — refs cannot diverge from files by construction).

with AUnit.Test_Suites;

package Aclida_Docgen_Filename_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Filename_Tests;
