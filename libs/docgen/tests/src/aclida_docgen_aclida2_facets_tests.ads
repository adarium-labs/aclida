-------------------------------------------------------------------------------
--  Aclida_Docgen_Aclida2_Facets_Tests - aclida-2 facet rendering (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Dump fidelity for the aclida-2 facets of REQ-MAN-012..016 and
--  REQ-MKDN-008..012: JSON -> reader -> man / Markdown, plus the
--  format-neutral constraint sentence builder.
--
--  @relation(REQ-MAN-012) @relation(REQ-MAN-013) @relation(REQ-MAN-014)
--  @relation(REQ-MAN-015) @relation(REQ-MAN-016)
--  @relation(REQ-MKDN-008) @relation(REQ-MKDN-009) @relation(REQ-MKDN-010)
--  @relation(REQ-MKDN-011) @relation(REQ-MKDN-012)

with AUnit.Test_Suites;

package Aclida_Docgen_Aclida2_Facets_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Aclida2_Facets_Tests;
