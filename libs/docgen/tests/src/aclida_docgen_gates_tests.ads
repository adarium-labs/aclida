-------------------------------------------------------------------------------
--  Aclida_Docgen_Gates_Tests - Tool-crate obligation gates (REQ-MAN-002/003/005)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  @summary
--  AUnit verification of the packaging/schema-only/parse-gate obligations
--  that live OUTSIDE the renderer's unit surface (tech spec section 10.5).
--  @description
--  Three checks, all machine-enforced here instead of being trusting prose:
--
--    1. Project-level schema-only rule (REQ-MAN-002): the crate project
--       and its manifest declare NO aclida_cli dependency at all.  This is
--       the in-suite twin of scripts/check_no_coupling.sh (which adds the
--       deeper ALI-level closure check in CI); both must pass.
--    2. Packaging facts (REQ-MAN-003): own alire.toml crate identity
--       ("aclida_docgen"), the binary target named "aclida-doc", and the
--       absence of aclida_cli from the manifest dependency set.
--    3. Parse-gate machinery (REQ-MAN-005 / REQ-MKDN-003): scripts/
--       groff_gate.sh and scripts/markdown_lint.sh run green.  Each script
--       encodes its requirement's behaviour (formatter/linter probe order;
--       VISIBLE skip when none is installed; ACLIDA_DOCGEN_STRICT=1
--       escalation), so a green run verifies the obligation's machinery
--       end-to-end; style-only findings are tolerated inside the scripts
--       per the parse-validity-only scope.
--
--  The project-level schema-only rule now also carries REQ-MKDN-001: the one
--  generic doc-tool crate and every renderer's closure must stay free of
--  Aclida.CLI.* (the ALI-level closure twin is scripts/check_no_coupling.sh).
--
--  Path convention (mirrors the golden suite): this suite is invoked from
--  libs/docgen/tests (documented invocation), so crate files sit at
--  "../aclida_docgen.gpr", "../alire.toml", "../scripts/groff_gate.sh".
with AUnit.Test_Suites;
package Aclida_Docgen_Gates_Tests is
   function Suite return AUnit.Test_Suites.Access_Test_Suite;
end Aclida_Docgen_Gates_Tests;
