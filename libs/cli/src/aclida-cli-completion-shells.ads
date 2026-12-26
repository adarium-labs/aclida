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
--    - Shell_Kind: Enumeration of the four built-in shells (the built-in
--      catalog, not the extension mechanism)
--    - The per-kind shell catalog: canonical name, display name, aliases,
--      description, minimum version, usage example, and the environment
--      probes consumed by Aclida.CLI.Completion.Shells.Detect.  Help text,
--      error messages and aggregated listings all derive from this
--      catalog, so they stay in sync with the enumeration automatically.
--    - Generate_Script: Produce the shell completion script that the user
--      sources into their shell. The script calls back into the binary
--      via the hidden __complete subcommand.
--    - Format_Output: Format completion candidates in the format expected
--      by the shell-specific completion script.
--    - Parse_Shell_Name: Convert a string to Shell_Kind (for the
--      "completion <shell>" subcommand), covering canonical names and
--      aliases.
--
--  Each shell backend (Bash, Zsh, Fish, PowerShell) is implemented in a
--  child package. This parent package dispatches to the correct backend
--  based on Shell_Kind.
--
--  Shell_Kind is the built-in catalog; extension goes through
--  Aclida.CLI.Completion.Shells.Backend (the abstract backend contract) and
--  Aclida.CLI.Completion.Shells.Registry (the per-root registry), which
--  together are the FUNC-SHELL-009 extension point (ADR-0038).  The four
--  built-ins are exposed as backend instances by
--  Aclida.CLI.Completion.Shells.Builtins, delegating to this catalog so
--  their scripts, formatted output, install paths, listings and detection
--  results stay byte-identical.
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
with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;

package Aclida.CLI.Completion.Shells is

   ---------------------------------------------------------------------------
   --  Shell Kind
   ---------------------------------------------------------------------------

   --  Supported shell types for completion script generation.
   --  @relation(FUNC-SHELL-001)
   type Shell_Kind is (Bash, Zsh, Fish, Powershell);

   --  List of shell kinds (probe priority lists, iteration helpers).
   type Shell_Kind_Array is array (Positive range <>) of Shell_Kind;

   --  List of shell names / env-variable names.  Declared here (the catalog is
   --  the child Backend's parent, so a parent-child `with` cycle forbids the
   --  reverse placement) and inherited by Aclida.CLI.Completion.Shells.Backend,
   --  Registry, Builtins and Detect, which share this one type.
   subtype Shell_Name_Array is Aclida.Containers.String_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Shell Catalog (single source of truth, FUNC-SHELL-009)
   --
   --  Every per-kind fact lives in these functions; messages, usage text,
   --  name parsing and environment detection all read from them.
   ---------------------------------------------------------------------------

   --  Canonical lower-case shell name ("bash", "powershell").  Used in
   --  help text, error messages and shell selection.
   --  @relation(FUNC-SHELL-009)
   function Kind_Name (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String;

   --  Human-facing shell name ("Bash", "PowerShell") for example headers.
   --  @relation(FUNC-SHELL-009)
   function Kind_Display_Name (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String;

   --  Short description ("Bash completion script") used in the
   --  "Supported shells:" listing and completion results.
   --  @relation(FUNC-SHELL-009)
   function Kind_Description (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String;

   --  Additional accepted names for Parse_Shell_Name, excluding the
   --  canonical Kind_Name (empty array when the shell has no alias).
   --  @relation(FUNC-SHELL-009)
   function Kind_Aliases (Kind : Shell_Kind) return Shell_Name_Array;

   --  One-line install/usage example rendered under "Examples:" in
   --  Generate_Usage, for the given application name.
   --  @relation(FUNC-SHELL-009)
   function Kind_Usage_Example
     (Kind : Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Minimum version of Kind whose completion generation is supported, as
   --  "major.minor" (bash >= 4.4, zsh >= 5.0, fish >= 3.0,
   --  powershell >= 5.1).  @relation(FUNC-SHELL-001)
   function Minimum_Version (Kind : Shell_Kind) return Aclida.UTF_8.UTF_8_String;

   --  True when Version meets Kind's minimum.  Only the leading
   --  "major[.minor]" digit run is compared, so decorated values such as
   --  "5.2.15(1)-release" are accepted.  An empty version (no version
   --  available from the environment) is treated as supported: the
   --  environment gives nothing to check.  @relation(FUNC-SHELL-001)
   function Is_Version_Supported (Kind : Shell_Kind; Version : String_Type) return Boolean;

   ---------------------------------------------------------------------------
   --  Detection Probes (consumed by Aclida.CLI.Completion.Shells.Detect)
   --
   --  Ambient probe facts per shell; the Detective algorithm is generic and
   --  needs no change when a new shell is registered.
   ---------------------------------------------------------------------------

   --  Environment variables whose non-empty value identifies Kind AND
   --  carries its version, in probe order (first non-empty wins within a
   --  shell).  Empty array when the shell publishes no version variable.
   --  @relation(FUNC-SHELL-016)
   function Version_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array;

   --  Environment variables whose presence alone identifies Kind (e.g. an
   --  edition marker) but without version info.  These outrank the $SHELL
   --  fallback.  @relation(FUNC-SHELL-016)
   function Edition_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array;

   --  Environment variables serving as a last-resort weak identity for
   --  Kind, consulted only when neither a version variable, an edition
   --  variable nor $SHELL identified any shell.  @relation(FUNC-SHELL-016)
   function Hint_Env_Vars (Kind : Shell_Kind) return Shell_Name_Array;

   --  Basename endings of $SHELL (case-insensitive, ".exe" stripped) that
   --  identify Kind, first match in enumeration order.
   --  @relation(FUNC-SHELL-016)
   function Shell_Name_Suffixes (Kind : Shell_Kind) return Shell_Name_Array;

   ---------------------------------------------------------------------------
   --  Aggregated Listings (iteration-derived; no literals)
   ---------------------------------------------------------------------------

   --  Canonical names, comma-separated ("bash, zsh, fish, powershell").
   --  Used by the "Unknown shell" error message. @relation(FUNC-SHELL-016)
   function Supported_Shell_Names return Aclida.UTF_8.UTF_8_String;

   --  Canonical names, bar-separated ("bash|zsh|fish|powershell") for the
   --  "Invoke '<app> completion <...>'" error message.
   --  @relation(FUNC-SHELL-016)
   function Supported_Shell_Selectors return Aclida.UTF_8.UTF_8_String;

   --  One-line listing of supported shells and their minimum versions,
   --  e.g. "bash >= 4.4, zsh >= 5.0, fish >= 3.0, powershell >= 5.1".
   --  @relation(FUNC-SHELL-001)
   function Supported_Version_Summary return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Shell Name Parsing
   ---------------------------------------------------------------------------

   --  Parse a shell name string into Shell_Kind.  Accepts case-insensitive
   --  canonical names ("bash", "zsh", "fish", "powershell") plus the
   --  catalog aliases of each kind ("pwsh" for Powershell); the acceptance
   --  set derives from the catalog, so new shells/aliases are automatic.
   --
   --  @param Name The shell name to parse
   --  @param Shell Output: the parsed Shell_Kind
   --  @return True if the name was recognized, False otherwise
   function Parse_Shell_Name (Name : Aclida.UTF_8.UTF_8_String; Shell : out Shell_Kind) return Boolean;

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
   function Generate_Script (Shell : Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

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
   function Format_Output (Shell : Shell_Kind; Result : Completion_Result) return Aclida.UTF_8.UTF_8_String;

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
   function Generate_Install_Instructions
     (Shell : Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  Generate the usage text for the completion subcommand.  The
   --  "Supported shells:" table and the per-shell "Examples:" entries are
   --  built by iterating the shell catalog (FUNC-SHELL-009), so newly
   --  registered shells appear here automatically.
   --
   --  @param App_Name The application binary name
   --  @return Multi-line usage text
   --  @relation(FUNC-SHELL-009) @relation(FUNC-SHELL-016)
   function Generate_Usage (App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Completion.Shells;
