-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Floats_Tests - Tests for Float Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.CLI.Types.Constrained.Floats generic package.
--
--  @description
--  Tests floating-point type system operations:
--  - Generic instantiation with custom floating-point types (e.g., Temperature)
--  - Automatic range validation
--  - Custom validator support (type-level and instance-level)
--  - Value storage and retrieval (single and multiple)
--  - Parse result handling (success and failure paths)
--  - Vaton integration for string-to-float conversion

with AUnit.Test_Suites;

package Aclida_Types_Constrained_Floats_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Types_Constrained_Floats_Tests;
