-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Fixed_Point_Tests - Tests for Fixed-Point Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.CLI.Types.Constrained.Fixed_Point generic package.
--
--  @description
--  Tests fixed-point type system operations:
--  - Generic instantiation with custom fixed-point types (e.g., Currency)
--  - Automatic range validation
--  - Custom validator support (type-level and instance-level)
--  - Value storage and retrieval (single and multiple)
--  - Parse result handling (success and failure paths)
--  - Vaton integration for string-to-fixed-point conversion

with AUnit.Test_Suites;

package Aclida_Types_Constrained_Fixed_Point_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Types_Constrained_Fixed_Point_Tests;
