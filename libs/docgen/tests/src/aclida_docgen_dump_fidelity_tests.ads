-------------------------------------------------------------------------------
--  Aclida_Docgen_Dump_Fidelity_Tests - JSON -> reader -> renderers (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  End-to-end tests from a hand-authored aclida-2 dump (ADR-0033) through
--  Json_Reader.Read to the man and Markdown pages, so a facet the reader
--  drops cannot be masked by a model built by hand:
--
--    * positional x-aclida-env: Arguments annotation and ENVIRONMENT row
--      (REQ-MAN-009, FUNC-MKDN-009, FUNC-MAN-016);
--    * positional x-aclida-type: the Markdown "kind" annotation
--      (FUNC-MKDN-009, ADR-0033 §6);
--    * command x-aclida-category: Markdown Commands grouping
--      (FUNC-MKDN-010, REQ-IRJSON-005);
--    * x-aclida-allowed, x-aclida-type values, acceptedValues, a
--      multi-value default (first value rendered), an unbounded arity
--      (no maximum), base "recursive", x-aclida-builtin (--help listed on
--      every page), base "metadata", the command proposals
--      (x-aclida-long-description, x-aclida-parsing-mode,
--      x-aclida-deprecated, x-aclida-examples) (ADR-0033 §3..§8);
--    * env names derived from the per-object x-aclida-env (no roll-up) and
--      hidden standalone entries skipped (ADR-0033 §3, §6);
--    * man ENVIRONMENT: heading, standalone entities first, one row per
--      name (REQ-MAN-009, FUNC-MAN-016);
--    * reader tolerance: unknown non-x members warned at every level,
--      unknown x-aclida-word-capture value warned, first holder's
--      placeholder, signed exit codes, an exit code without "code"
--      rejected (tech spec section 3.5, REQ-IRJSON-004).

with AUnit.Test_Suites;

package Aclida_Docgen_Dump_Fidelity_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Docgen_Dump_Fidelity_Tests;
