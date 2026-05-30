-------------------------------------------------------------------------------
--  Aclida_Constrained_Enum_Alias_Tests - Unit Tests for Enumeration Aliases
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Constrained_Enum_Alias_Tests
--
--  Purpose: AUnit test suite for Add_Alias_For alias resolution in typed
--    enumeration arguments and environment variable entities (FUNC-CE-001).
--
--  Requirements Verification:
--    @relation(FUNC-CE-001)

with AUnit.Test_Suites;

package Aclida_Constrained_Enum_Alias_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Constrained_Enum_Alias_Tests;
