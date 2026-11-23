-------------------------------------------------------------------------------
--  Aclida_Run_Core_Tests - Run_Core second-half behaviours (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Run_Core_Tests
--
--  Purpose: Public-path tests (Root_Command.Run with captured sinks) for the
--           deprecation warnings of commands and options (llr_15_diagnostics.12),
--           the raised and rejected validation and post-parse hooks
--           (llr_3_hooks.2, .14, .18), and the built-in version flag with a
--           user-defined -V (llr_1_cmd.15).
--
--  Requirements Coverage: llr_1_cmd.15, llr_3_hooks.2, llr_3_hooks.14,
--                         llr_3_hooks.18, llr_15_diagnostics.12
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Run_Core_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Run_Core_Tests;
