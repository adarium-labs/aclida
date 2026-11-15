-------------------------------------------------------------------------------
--  Aclida_Value_State_Tests - Occurrence state and value source matrix (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Value_State_Tests
--
--  Purpose: The State x Source matrix of ADR-0043 (lot L3): the per-occurrence
--           state of a captured handle (Absent, Bare, Empty, Given) against the
--           value source that bound it (CLI, Environment, Configuration_Provider,
--           Default, Unset), with the D12 precedence (a command-line occurrence,
--           bare included, blocks the lower sources).
--
--  Requirements Coverage: llr_4_handler_captured_arg_access.6,
--                         llr_4_handler_captured_arg_access.7,
--                         llr_8_parse.34, llr_8_parse.46, llr_8_parse.47,
--                         llr_18_env_prefix_binding.1, llr_20_shell.3,
--                         llr_8_parse.45, llr_17_env.14
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Value_State_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Value_State_Tests;
