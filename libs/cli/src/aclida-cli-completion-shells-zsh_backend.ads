-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Zsh_Backend - Zsh Completion Backend
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Zsh completion script generation and output formatting.
--
--  @description
--  Generates a Zsh completion script using the #compdef directive and
--  _<app>() function pattern. Zsh supports descriptions alongside
--  completion values, displayed in a menu.
--
--  Output format for __complete: value:description per line.
--
--  Requirements Coverage:
--    - FUNC-SHELL-001: Shell completion scripts (Zsh) @relation(FUNC-SHELL-001)
--    - FUNC-SHELL-010: Description-aware completions @relation(FUNC-SHELL-010)
--
--  External Effects: None (pure string generation)
--  Thread Safety: Thread-safe
--  SPARK Status: Non-SPARK

with Aclida.UTF_8;

package Aclida.CLI.Completion.Shells.Zsh_Backend is

   --  Generate the Zsh completion script.
   --  Produces a #compdef header and _<app>() function that calls
   --  the binary with __complete and uses compadd to present results.
   --
   --  @param App_Name The application binary name
   --  @return Complete Zsh script as a string
   function Generate_Script (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Format completion result for Zsh.
   --  Line 1: directive code. Lines 2+: value:description per line.
   --  Colons in values are escaped as \:.
   --
   --  @param Result The completion candidates
   --  @return Formatted output string
   function Format_Output (Result : Completion_Result) return Aclida.UTF_8.UTF_8_String;

   --  Generate Zsh-specific installation instructions.
   --
   --  @param App_Name The application binary name
   --  @return Multi-line instruction text
   function Generate_Install_Instructions (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Completion.Shells.Zsh_Backend;
