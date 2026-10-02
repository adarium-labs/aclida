-------------------------------------------------------------------------------
--  Aclida_Scoped_Env_Tests - Command-scoped standalone environment variables
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Purpose:
--    Verify the scope of a standalone environment entity declared on a
--    command (FUNC-ENV-014, ADR-0032): binding, defaults and validation in
--    and out of scope, the non-inheritable restriction, the help listing,
--    the declaration check, and the Command IR ownership facet.
--
--  Responsibilities:
--    * Run-time binding only on the declaring command and, when
--      inheritable, its descendants
--    * Help "Environment variables:" section per command
--    * x-aclida-environments on the declaring node, inheritable marker,
--      unbounded dump feed
--
--  Requirements Verification:
--    @relation(FUNC-ENV-014) @relation(REQ-IRJSON-013) @relation(REQ-IRJSON-017)
--    @relation(FUNC-ENV-010)
--
--  SPARK Status: Not applicable (test code)
-------------------------------------------------------------------------------

with AUnit.Test_Suites;

package Aclida_Scoped_Env_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Scoped_Env_Tests;
