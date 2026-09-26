-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells - Shell Backend Interface
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Shell backend dispatching for completion script generation and output
--  formatting.
--
--  @description
--  This package provides the shell-specific layer of the completion system.
--  It defines:
--
--    - Shell_Kind: Enumeration of supported shells
--    - Generate_Script: Produce the shell completion script that the user
--      sources into their shell. The script calls back into the binary
--      via the hidden __complete subcommand.
--    - Format_Output: Format completion candidates in the format expected
--      by the shell-specific completion script.
--    - Parse_Shell_Name: Convert a string to Shell_Kind (for the
--      "completion <shell>" subcommand).
--
--  Each shell backend (Bash, Zsh, Fish, PowerShell) is implemented in a
--  child package. This parent package dispatches to the correct backend
--  based on Shell_Kind.
--
--  Requirements Coverage:
--    - FUNC-SHELL-001: Shell completion scripts @relation(FUNC-SHELL-001)
--    - FUNC-SHELL-004: Built-in completion subcommand @relation(FUNC-SHELL-004)
--    - FUNC-SHELL-009: Extensible shell backend @relation(FUNC-SHELL-009)
--    - FUNC-SHELL-012: Deterministic golden-output Format_Output/Generate_Script @relation(FUNC-SHELL-012)
--    - FUNC-SHELL-013: Fish value<TAB>description contract pinned @relation(FUNC-SHELL-013)
--    - FUNC-SHELL-016: XDG-path install guidance regenerated here @relation(FUNC-SHELL-016)
--
--  Architecture:
--    - ADR-0014: Shell Completion Architecture
--
--  External Effects: None (pure string generation)
--  Thread Safety: Thread-safe (no mutable state)
--  SPARK Status: Non-SPARK (complex string operations)

with String_Types; use String_Types;

package Aclida.CLI.Completion.Shells is

   ---------------------------------------------------------------------------
   --  Shell Kind
   ---------------------------------------------------------------------------

   --  Supported shell types for completion script generation.
   --  @relation(FUNC-SHELL-001)
   type Shell_Kind is (Bash, Zsh, Fish, Powershell);

   ---------------------------------------------------------------------------
   --  Shell Name Parsing
   ---------------------------------------------------------------------------

   --  Parse a shell name string into Shell_Kind.
   --  Accepts case-insensitive names: "bash", "zsh", "fish", "powershell",
   --  "pwsh" (alias for Powershell).
   --
   --  @param Name The shell name to parse
   --  @param Shell Output: the parsed Shell_Kind
   --  @return True if the name was recognized, False otherwise
   function Parse_Shell_Name (Name : String_Type; Shell : out Shell_Kind) return Boolean;

   ---------------------------------------------------------------------------
   --  Script Generation
   ---------------------------------------------------------------------------

   --  Generate the shell completion script that the user sources.
   --  The generated script registers a completion function that calls
   --  back into the binary via: <app_name> __complete -- <words...>
   --
   --  Usage:
   --    eval "$(myapp completion bash)"
   --    myapp completion zsh > ~/.zfunc/_myapp
   --    myapp completion fish > ~/.config/fish/completions/myapp.fish
   --
   --  @param Shell The target shell
   --  @param App_Name The application binary name (used in the script)
   --  @return The complete shell script as a string
   --  @relation(FUNC-SHELL-004) @relation(FUNC-SHELL-012)
   function Generate_Script (Shell : Shell_Kind; App_Name : String_Type) return String_Type;

   ---------------------------------------------------------------------------
   --  Output Formatting
   ---------------------------------------------------------------------------

   --  Format a completion result for the shell script to parse.
   --  Each shell expects a different output format from the __complete
   --  hidden subcommand.
   --
   --  Output format:
   --    Line 1: Directive code (decimal integer)
   --    Lines 2+: One candidate per line (format varies by shell)
   --
   --  @param Shell The target shell
   --  @param Result The completion candidates to format
   --  @return Formatted output string (written to stdout by caller)
   --  @relation(FUNC-SHELL-012) @relation(FUNC-SHELL-013)
   function Format_Output (Shell : Shell_Kind; Result : Completion_Result) return String_Type;

   ---------------------------------------------------------------------------
   --  Installation Instructions
   ---------------------------------------------------------------------------

   --  Generate installation instructions for a specific shell.
   --  Shown when the user runs "myapp completion" without a shell argument,
   --  or when "myapp completion --help" is invoked.
   --
   --  @param Shell The target shell
   --  @param App_Name The application binary name
   --  @return Multi-line instruction text
   --  @relation(FUNC-SHELL-016)
   function Generate_Install_Instructions (Shell : Shell_Kind; App_Name : String_Type) return String_Type;

   --  Generate usage text listing all supported shells with install hints.
   --  Shown when no shell argument is provided to the completion subcommand.
   --
   --  @param App_Name The application binary name
   --  @return Multi-line usage text
   function Generate_Usage (App_Name : String_Type) return String_Type;

end Aclida.CLI.Completion.Shells;
