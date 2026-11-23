-------------------------------------------------------------------------------
--  Aclida_Root_Command_Branch_Tests - Root_Command branches without a
--  requirement before KI-048 P7d-L2 (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Package: Aclida_Root_Command_Branch_Tests
--
--  Purpose: Public-path tests (Root_Command.Run with captured sinks, or the
--           public query of the named subprogram) for the branches of
--           root_command.adb that the P7d-L2 lot gives a requirement:
--           the built-in version output (llr_1_cmd.56, .57, .59), the
--           null-handler sub-command (llr_1_cmd.60), the execution engine
--           and the context path text (llr_1_cmd.61, .62), the options
--           format equality and validity (llr_12_help.31, .32), a
--           deprecated option not given (llr_15_diagnostics.15), a warning
--           rule next to an error rule (llr_9_val.35), a rule that names an
--           environment-sourced option (llr_15_diagnostics.16), a failed
--           field of an environment value (llr_15_diagnostics.17) and a
--           Failed shortcut provider without a raise (llr_20_shell.61).
--
--  Requirements Coverage: llr_1_cmd.56, llr_1_cmd.57, llr_1_cmd.59,
--                         llr_1_cmd.60, llr_1_cmd.61, llr_1_cmd.62,
--                         llr_12_help.31, llr_12_help.32,
--                         llr_15_diagnostics.15, llr_15_diagnostics.16,
--                         llr_15_diagnostics.17, llr_9_val.35,
--                         llr_20_shell.61
--  SPARK Status: Not Applicable (test code).
with AUnit.Test_Suites;

package Aclida_Root_Command_Branch_Tests is
   function Suite return AUnit.Test_Suites.Access_Test_Suite;
end Aclida_Root_Command_Branch_Tests;
