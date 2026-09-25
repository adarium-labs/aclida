-------------------------------------------------------------------------------
--  Aclida_Man_Gates_Tests - Tool-crate obligation gates (REQ-MAN-002/003/005)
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
--       ("aclida_man"), the binary target named "aclida-man", and the
--       absence of aclida_cli from the manifest dependency set.
--    3. Parse-gate machinery (REQ-MAN-005): scripts/groff_gate.sh runs
--       green.  The script itself encodes the REQ-MAN-005 behaviour
--       (probe groff -> mandoc -> capability-checked man; VISIBLE skip
--       when no formatter is installed; ACLIDA_MAN_STRICT=1 escalation),
--       so a green run verifies the obligation's machinery end-to-end;
--       style-only mandoc findings are tolerated inside the script per
--       REQ-MAN-005's parse-validity-only scope.
--
--  Path convention (mirrors the golden suite): this suite is invoked from
--  libs/man/tests (documented invocation), so crate files sit at
--  "../aclida_man.gpr", "../alire.toml", "../scripts/groff_gate.sh".
with AUnit.Test_Suites;
package Aclida_Man_Gates_Tests is
   function Suite return AUnit.Test_Suites.Access_Test_Suite;
end Aclida_Man_Gates_Tests;
