-------------------------------------------------------------------------------
--  Aclida_Strings_Tests - Unit Tests for Aclida.Strings
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the Aclida.Strings generic package.
--
--  @description
--  Tests string operations using the Standard_Strings instantiation:
--  - Length and Is_Empty queries
--  - Element access
--  - Concatenation operations
--  - Comparison operations

with AUnit.Test_Suites;

package Aclida_Strings_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Strings_Tests;
