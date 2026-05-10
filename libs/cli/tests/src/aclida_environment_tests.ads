-------------------------------------------------------------------------------
--  Aclida_Environment_Tests - Unit Tests for Aclida.CLI.Environment
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Environment_Tests
--
--  Purpose: AUnit test suite for Aclida.CLI.Environment.
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-002)
--    @relation(FUNC-SHELL-002-A)
--    @relation(FUNC-SHELL-002-B)
--    @relation(FUNC-SHELL-002-F)
--    @relation(FUNC-SHELL-002-H)
--
--  Covered sub-requirements:
--    FUNC-SHELL-002-A : Env_Reading.Source = Present when variable is set.
--    FUNC-SHELL-002-B : Derive_Env_Name / Resolve_Effective_Name rules.
--    FUNC-SHELL-002-F : Env_Source distinguishes Unset / Empty / Present.
--    FUNC-SHELL-002-H : Decode_Multi_Value splits on delimiter.

with AUnit.Test_Suites;

package Aclida_Environment_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Environment_Tests;
