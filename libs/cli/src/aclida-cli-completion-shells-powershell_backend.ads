-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Powershell_Backend - PowerShell Completion Backend
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  PowerShell completion script generation and output formatting.
--
--  @description
--  Generates a PowerShell completion script using the
--  Register-ArgumentCompleter cmdlet. PowerShell supports descriptions
--  alongside completion values via tooltip text.
--
--  Output format for __complete: value\tdescription per line (TAB-separated).
--
--  Requirements Coverage:
--    - FUNC-SHELL-001: Shell completion scripts (PowerShell) @relation(FUNC-SHELL-001)
--    - FUNC-SHELL-010: Description-aware completions @relation(FUNC-SHELL-010)
--
--  External Effects: None (pure string generation)
--  Thread Safety: Thread-safe
--  SPARK Status: Non-SPARK

with Aclida.UTF_8;

package Aclida.CLI.Completion.Shells.Powershell_Backend is

   --  Generate the PowerShell completion script.
   --  Produces a Register-ArgumentCompleter block that calls the binary
   --  with __complete and creates CompletionResult objects.
   --
   --  @param App_Name The application binary name
   --  @return Complete PowerShell script as a string
   function Generate_Script (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Format completion result for PowerShell.
   --  Line 1: directive code. Lines 2+: value\tdescription per line.
   --  TAB character separates value from description.
   --
   --  @param Result The completion candidates
   --  @return Formatted output string
   function Format_Output (Result : Completion_Result) return Aclida.UTF_8.UTF_8_String;

   --  Generate PowerShell-specific installation instructions.
   --
   --  @param App_Name The application binary name
   --  @return Multi-line instruction text
   function Generate_Install_Instructions (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Completion.Shells.Powershell_Backend;
