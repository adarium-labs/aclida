-------------------------------------------------------------------------------
--  Aclida_Env_Mapping_Tests - Tests for Environment Variable Mapping API
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Env_Mapping_Tests
--
--  Purpose: AUnit test suite validating the environment variable mapping API
--           across Arguments, Value_Source, Errors, and Root_Command.
--
--  Requirements Verification:
--    @relation(FUNC-SHELL-002)
--    @relation(FUNC-SHELL-002-A)
--    @relation(FUNC-SHELL-002-B)
--    @relation(FUNC-SHELL-002-C)
--    @relation(FUNC-SHELL-002-D)
--    @relation(FUNC-SHELL-002-F)
--    @relation(FUNC-SHELL-002-G)
--    @relation(FUNC-SHELL-002-H)
--
--  Sub-requirements covered:
--    FUNC-SHELL-002-A : Set_Env_Name associates an explicit env name.
--    FUNC-SHELL-002-B : Is_Env_Explicit discriminator; Root_Command prefix.
--    FUNC-SHELL-002-C : Value_Source precedence enum (CLI > Env > Default).
--    FUNC-SHELL-002-D : Invalid_Env_Value error category.
--    FUNC-SHELL-002-F : Allow_Empty_Env opt-in; Missing_Required_With_Env_Hint error.
--    FUNC-SHELL-002-G : Sensitive flag; redacted value in error messages.
--    FUNC-SHELL-002-H : (Shared with Aclida_Environment_Tests.)

with AUnit.Test_Suites;

package Aclida_Env_Mapping_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Env_Mapping_Tests;
