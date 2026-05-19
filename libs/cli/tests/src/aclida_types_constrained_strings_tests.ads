-------------------------------------------------------------------------------
--  Aclida_Types_Constrained_Strings_Tests - Tests for String Type System
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Test suite for Aclida.CLI.Types.Constrained.Strings generic package.
--
--  @description
--  Tests the full constrained string package:
--    - Generic instantiation and derived String_Argument / String_Option types
--    - Constructor overloads: no default, single default, default collection
--    - Full metadata coverage on Create_Argument / Create_Option
--    - Typed value accessors: Has_Value, Value_Count, Get_Value, Get_Values,
--      Get_Value_At over captured Argument_Access handles
--    - Built-in mainstream string validation predicates (length, character
--      policy, allowed/forbidden values, prefix, suffix, substring)
--    - Absence of regex-specific built-in API (FUNC-CS-006)
--    - Custom instance-level and type-level validator registration and order
--    - Constraint builder API shape compilation
--    - Relationship helpers API shape compilation
--    - Captured-handle-only access pattern (no Execution_Context)
--    - Help description overrides for built-in constraints
--
--  Requirements covered:
--    FUNC-CS-001, FUNC-CS-002, FUNC-CS-003, FUNC-CS-004, FUNC-CS-005,
--    FUNC-CS-006, FUNC-CS-007, FUNC-CS-008, FUNC-CS-009, FUNC-CS-010,
--    FUNC-CS-011, FUNC-CS-012, FUNC-CS-013

with AUnit.Test_Suites;

package Aclida_Types_Constrained_Strings_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Types_Constrained_Strings_Tests;
