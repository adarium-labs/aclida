-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Integers_Tests - Tests for Integer Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.CLI.Types.Constrained.Integers generic package.
--
--  @description
--  Tests integer type system operations:
--  - Generic instantiation with custom range types (e.g., Port, Percentage)
--  - Automatic range validation
--  - Custom validator support (type-level and instance-level)
--  - Value storage and retrieval (single and multiple)
--  - Parse result handling (success and failure paths)
--  - Extensibility verification for future Float/Fixed_Point implementations

with AUnit.Test_Suites;

package Aclida_Types_Constrained_Integers_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Types_Constrained_Integers_Tests;
