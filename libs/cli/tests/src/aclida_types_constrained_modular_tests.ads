-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Modular_Tests - Tests for Modular Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.CLI.Types.Constrained.Modular generic package.
--
--  @description
--  Tests modular (unsigned) type system operations:
--  - Generic instantiation with custom modular types (e.g., Hash, Byte)
--  - Automatic range validation (0 to Modulus-1)
--  - Custom validator support (type-level and instance-level)
--  - Value storage and retrieval (single and multiple)
--  - Parse result handling (success and failure paths)
--  - Vaton integration for string-to-modular conversion

with AUnit.Test_Suites;

package Aclida_Types_Constrained_Modular_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Types_Constrained_Modular_Tests;
