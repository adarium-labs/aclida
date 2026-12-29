-------------------------------------------------------------------------------
--  Aclida_Dump_Capacity_Tests - Capacity of the public dump feeds
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Dump_Capacity_Tests
--
--  Purpose: every public feed of Aclida.CLI.Command.Serialization refuses a
--           call at its Max_Dump_* bound (Max_Registry_Args, Max_Authors for
--           the argument and author feeds): the capacity condition is false
--           before the refused call and the count is unchanged after it.  A
--           dump with every feed at its bound serializes, and so does the
--           __dump-registry of a root holding Root_Command.Max_Metadata pairs.
--
--  Requirements Verification:
--    @relation(REQ-IRJSON-001) @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-020)
--    @relation(REQ-IRJSON-021) @relation(REQ-IRJSON-022)

with AUnit.Test_Suites;

package Aclida_Dump_Capacity_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Dump_Capacity_Tests;
