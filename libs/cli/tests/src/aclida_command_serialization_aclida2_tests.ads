-------------------------------------------------------------------------------
--  Aclida_Command_Serialization_Aclida2_Tests - Command IR dialect aclida-2
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Tests of the facts ADR-0033 added to the Command IR dump, end to end
--  through the hidden __dump-registry subcommand of a Root_Command (the
--  real feed of Handle_Dump_Registry):
--
--    * info: x-aclida-epilogue, x-aclida-unknown-params,
--      x-aclida-collected-argument-warning, x-aclida-conflict-strategy,
--      x-aclida-variadic-terminator, x-aclida-value-providers,
--      x-aclida-shortcuts (static provider entries), x-aclida-hooks
--      (REQ-IRJSON-020);
--    * root base "metadata", built-in markers on commands and options,
--      --help once on the root (REQ-IRJSON-020);
--    * x-aclida-type for every value kind, acceptedValues, defaults as a
--      string / an array / an explicit empty string, the arity maximum
--      omitted when unbounded, the positional value facets
--      (REQ-IRJSON-019);
--    * the x-aclida-environments entry shape (REQ-IRJSON-013);
--    * the root x-aclida-constraints: every relationship kind, a
--      value-driven helper, a generic rule, argument references with their
--      command path (REQ-IRJSON-021);
--    * per-command parser setting overrides (REQ-IRJSON-020).

with AUnit.Test_Suites;

package Aclida_Command_Serialization_Aclida2_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Command_Serialization_Aclida2_Tests;
