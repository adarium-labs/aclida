-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Enumerations_Tests - Tests for Enumeration Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.CLI.Types.Constrained.Enumerations generic package.
--
--  @description
--  Tests enumeration type system operations:
--  - Generic instantiation with custom enumeration types (e.g., Log_Level)
--  - Case-insensitive string-to-enum conversion
--  - Custom validator support (type-level and instance-level)
--  - Value storage and retrieval (single and multiple)
--  - Parse result handling (success and failure paths)

with AUnit.Test_Suites;

package Aclida_Types_Constrained_Enumerations_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Types_Constrained_Enumerations_Tests;
