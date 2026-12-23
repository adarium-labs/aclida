-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Fish_Backend - Fish Completion Backend
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Fish completion script generation and output formatting.
--
--  @description
--  Generates a Fish completion script using the "complete -c <app>" command
--  pattern. Fish supports descriptions alongside completion values, displayed
--  natively in its completion menu.
--
--  Output format for __complete: value\tdescription per line (TAB-separated).
--
--  Requirements Coverage:
--    - FUNC-SHELL-001: Shell completion scripts (Fish) @relation(FUNC-SHELL-001)
--    - FUNC-SHELL-010: Description-aware completions @relation(FUNC-SHELL-010)
--    - FUNC-SHELL-013: value\tdescription separator pinned @relation(FUNC-SHELL-013)
--
--  External Effects: None (pure string generation)
--  Thread Safety: Thread-safe
--  SPARK Status: Non-SPARK

with Aclida.UTF_8;

package Aclida.CLI.Completion.Shells.Fish_Backend is

   --  Generate the Fish completion script.
   --  Produces "complete -c <app>" commands that call the binary
   --  with __complete for dynamic completion.
   --
   --  @param App_Name The application binary name
   --  @return Complete Fish script as a string
   function Generate_Script (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Format completion result for Fish.
   --  Line 1: directive code. Lines 2+: value\tdescription per line.
   --  TAB character separates value from description.  A candidate without a
   --  description is emitted as the bare value with no trailing TAB
   --  (canonical Fish completion contract, FUNC-SHELL-013).
   --
   --  @param Result The completion candidates
   --  @return Formatted output string
   --  @relation(FUNC-SHELL-013)
   function Format_Output (Result : Completion_Result) return Aclida.UTF_8.UTF_8_String;

   --  Generate Fish-specific installation instructions.
   --
   --  @param App_Name The application binary name
   --  @return Multi-line instruction text
   function Generate_Install_Instructions (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Completion.Shells.Fish_Backend;
