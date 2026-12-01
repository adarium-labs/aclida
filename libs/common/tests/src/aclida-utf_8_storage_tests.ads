-------------------------------------------------------------------------------
--  Aclida.UTF_8_Storage_Tests - Unit Tests for Aclida.UTF_8_Storage
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the private storage package Aclida.UTF_8_Storage.
--
--  @description
--  Aclida.UTF_8_Storage is a private child of Aclida, so only the body of an
--  Aclida unit can name it: this suite is a child of Aclida for that reason.
--  Tests the default value, the round trip through To_Stored and Value
--  (whatever the bounds of the input), and Append.

with AUnit.Test_Suites;

package Aclida.UTF_8_Storage_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida.UTF_8_Storage_Tests;
