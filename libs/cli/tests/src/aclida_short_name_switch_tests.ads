-------------------------------------------------------------------------------
--  Aclida_Short_Name_Switch_Tests - Unicode short names end to end (Spec)
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--  Package: Aclida_Short_Name_Switch_Tests
--
--  Purpose: The switch from the ASCII short-name character to the
--           Aclida.CLI.Short_Names type (A-U5c-14): a non-ASCII short name
--           parses, shows in the help and in the Command IR; the built-in
--           help and version spellings fall back to no alias at all, and
--           -? is never the help flag.
--
--  Requirements Coverage: llr_1_cmd.15, llr_8_parse.22, llr_21_command_ir_json_dump.5
--  SPARK Status: Not Applicable (test code).

with AUnit.Test_Suites;

package Aclida_Short_Name_Switch_Tests is

   function Suite return AUnit.Test_Suites.Access_Test_Suite;

end Aclida_Short_Name_Switch_Tests;
