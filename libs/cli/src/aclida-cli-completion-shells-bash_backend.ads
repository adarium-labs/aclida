-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Bash_Backend - Bash Completion Backend
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Bash completion script generation and output formatting.
--
--  @description
--  Generates a Bash completion script using the _<app>_completion() function
--  pattern with compgen/COMPREPLY. The script invokes the application binary
--  with the hidden __complete subcommand on each TAB press.
--
--  Output format for __complete: one value per line (descriptions ignored
--  by Bash's completion system).
--
--  Requirements Coverage:
--    - FUNC-SHELL-001: Shell completion scripts (Bash) @relation(FUNC-SHELL-001)
--
--  External Effects: None (pure string generation)
--  Thread Safety: Thread-safe
--  SPARK Status: Non-SPARK

with Aclida.UTF_8;

package Aclida.CLI.Completion.Shells.Bash_Backend is

   --  Generate the Bash completion script.
   --  Produces a complete() + _<app>_completions() function that calls
   --  the binary with __complete and parses the output.
   --
   --  @param App_Name The application binary name
   --  @return Complete Bash script as a string
   function Generate_Script (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Format completion result for Bash.
   --  Line 1: directive code. Lines 2+: one value per line.
   --  Descriptions are not included (Bash doesn't support them).
   --
   --  @param Result The completion candidates
   --  @return Formatted output string
   function Format_Output (Result : Completion_Result) return Aclida.UTF_8.UTF_8_String;

   --  Generate Bash-specific installation instructions.
   --
   --  @param App_Name The application binary name
   --  @return Multi-line instruction text
   function Generate_Install_Instructions (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Completion.Shells.Bash_Backend;
