-------------------------------------------------------------------------------
--  Aclida_Results_Tests - Unit Tests for Aclida.Results
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for the Aclida.Results generic package.
--
--  @description
--  Tests result type operations:
--  - Success path (create success, retrieve value)
--  - Failure path (create failure, retrieve error message)
--  - Error message handling using Aclida.Errors
--  - Pattern matching operations (Is_Success, Is_Failure)

with AUnit.Test_Suites;

package Aclida_Results_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Results_Tests;
