-------------------------------------------------------------------------------
--  Aclida_Docgen_Doc_Facts_Tests - documentation facts in the IR (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  The documentation facts of ADR-0035: the reader (REQ-IRJSON-022 members,
--  shapes, errors, tolerated content), the aclida-doc precedence (option >
--  info.x-aclida-man > derived default), the SEE ALSO merge, and the man
--  (REQ-MAN-017) and Markdown (REQ-MKDN-013) sections, their order and
--  their --no-section suppression.
--
--  @relation(REQ-IRJSON-022) @relation(REQ-MAN-017) @relation(REQ-MKDN-013)

with AUnit.Test_Suites;

package Aclida_Docgen_Doc_Facts_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Doc_Facts_Tests;
