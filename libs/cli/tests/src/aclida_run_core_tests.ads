-------------------------------------------------------------------------------
--  Aclida_Run_Core_Tests - Run_Core second-half behaviours (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida_Run_Core_Tests
--
--  Purpose: Public-path tests (Root_Command.Run with captured sinks) for
--           the deprecation warnings of commands and options
--           (llr_15_diagnostics.12), the raising On_Validation_Failure and
--           On_Validation_Success hooks (llr_3_hooks.18), the Collector
--           unknown-parameter mode (llr_8_parse.40), a translator failure
--           after a handler-chosen exit code (llr_7_exit_codes.20), a topic
--           with no handler, on a sub-command (llr_13_help_topics.9), the
--           refusal of Mode_Topic on the root (llr_1_cmd.65), and a
--           user-defined -V (llr_1_cmd.15).
--
--  Requirements Coverage: llr_1_cmd.15, llr_1_cmd.65, llr_3_hooks.18,
--                         llr_7_exit_codes.20, llr_8_parse.40,
--                         llr_13_help_topics.9, llr_15_diagnostics.12
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Run_Core_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Run_Core_Tests;
