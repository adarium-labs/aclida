-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Install - Completion Script Auto-Install
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  XDG-path resolution and follow-up guidance for the `completion --install`
--  auto-install mode.
--
--  @description
--  This package resolves the per-shell target file path for auto-installing a
--  generated completion script, following the XDG Base Directory spec.  It
--  also reports whether --install is supported for a given shell and the
--  follow-up reload/compinit action the user must take after the script is
--  written.
--
--  Resolution is split into two layers:
--
--    - Resolve_Install_Path: a pure function that takes the relevant
--      environment values as parameters (Home, XDG_Data_Home, XDG_Config_Home;
--      empty means "unset").  This keeps the path logic fully unit-testable
--      with injected values and free of process-environment reads.
--    - Resolve_Install_Path_From_Environment: a convenience wrapper that reads
--      the live process environment (HOME, XDG_DATA_HOME, XDG_CONFIG_HOME) as raw
--      octets, one Aclida.OS_Ingress.Read_Environment per variable (decision A5). It
--      does not use Aclida.CLI.Env_Text on purpose: the install path is built from the
--      raw octets, never from a text value, and an empty or absent variable is unset.
--
--  Per-shell target paths (FUNC-SHELL-016):
--
--    - bash:  ${XDG_DATA_HOME:-~/.local/share}/bash-completion/completions/<app>
--    - zsh:   ~/.zfunc/_<app>
--    - fish:  ${XDG_CONFIG_HOME:-~/.config}/fish/completions/<app>.fish
--    - powershell: not auto-determinable portably; --install is unsupported
--
--  Requirements Coverage:
--    - FUNC-SHELL-016: XDG-path install resolution @relation(FUNC-SHELL-016)
--
--  External Effects: None in the pure resolver; the
--                    Resolve_Install_Path_From_Environment wrapper reads the
--                    process environment (raw octets, via Aclida.OS_Ingress.Read_Environment).
--  Thread Safety: Thread-safe (no mutable state).
--  SPARK Status: Non-SPARK (path concatenation / environment reads).

with Aclida.CLI.Completion.Shells;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.UTF_8;

package Aclida.CLI.Completion.Install is

   ---------------------------------------------------------------------------
   --  Install Status
   ---------------------------------------------------------------------------

   --  Result of attempting to determine an install path for a shell.
   --
   --  The type is defined by the shell backend contract and re-exported here
   --  for source compatibility (ADR-0038); see
   --  Aclida.CLI.Completion.Shells.Backend for the literal meanings.
   --
   --  @relation(FUNC-SHELL-016)
   subtype Install_Status is Aclida.CLI.Completion.Shells.Backend.Install_Status;

   ---------------------------------------------------------------------------
   --  Resolved Install Path
   ---------------------------------------------------------------------------

   --  Outcome of resolving a per-shell install target path.
   --
   --  @relation(FUNC-SHELL-016)
   subtype Resolved_Install_Path is Aclida.CLI.Completion.Shells.Backend.Resolved_Install_Path;

   ---------------------------------------------------------------------------
   --  Support Query
   ---------------------------------------------------------------------------

   --  Return whether the built-in `completion --install` mode is supported
   --  for a given shell.  Currently only Bash, Zsh, and Fish are supported;
   --  PowerShell cannot be auto-placed reliably on all platforms and is
   --  reported unsupported.
   --
   --  @param Shell The target shell.
   --  @return True if --install is supported, False otherwise.
   --  @relation(FUNC-SHELL-016)
   function Is_Install_Supported (Shell : Shells.Shell_Kind) return Boolean;

   ---------------------------------------------------------------------------
   --  Pure Path Resolution (testable with injected env)
   ---------------------------------------------------------------------------

   --  Resolve the install target path for a shell from explicit environment
   --  values.  This is the pure, unit-testable core of path resolution: it
   --  performs no process-environment reads and returns the same result for
   --  the same inputs on every backend.
   --
   --  Empty Home / XDG_Data_Home / XDG_Config_Home are treated as "unset".
   --  XDG defaults follow the XDG Base Directory spec:
   --
   --    - XDG_DATA_HOME defaults to $HOME/.local/share.
   --    - XDG_CONFIG_HOME defaults to $HOME/.config.
   --
   --  @param Shell           The target shell.
   --  @param App_Name        The application binary name (used as the basename).
   --  @param Home            Value of $HOME (empty if unset).
   --  @param XDG_Data_Home   Value of $XDG_DATA_HOME (empty if unset).
   --  @param XDG_Config_Home Value of $XDG_CONFIG_HOME (empty if unset).
   --  @return Resolved_Install_Path; Path is Empty_String when Status is not
   --          Supported.
   --  @relation(FUNC-SHELL-016)
   --  The environment values are raw octets (ADR-0045 A5): they need not be
   --  well-formed UTF-8, and the resulting path keeps their octets.
   function Resolve_Install_Path
     (Shell           : Shells.Shell_Kind;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Resolved_Install_Path;

   ---------------------------------------------------------------------------
   --  Environment-Driven Resolution
   ---------------------------------------------------------------------------

   --  Resolve the install target path for a shell, reading $HOME,
   --  $XDG_DATA_HOME, and $XDG_CONFIG_HOME from the live process environment
   --  via Aclida.OS_Ingress.Read_Environment (raw octets).  Unset/empty values
   --  are passed as Empty_String to the pure resolver.
   --
   --  @param Shell    The target shell.
   --  @param App_Name The application binary name.
   --  @return Resolved_Install_Path; Path is Empty_String when Status is not
   --          Supported.
   --  @relation(FUNC-SHELL-016)
   function Resolve_Install_Path_From_Environment
     (Shell : Shells.Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Resolved_Install_Path;

   --  Resolve the install target path for an arbitrary backend, reading $HOME,
   --  $XDG_DATA_HOME, and $XDG_CONFIG_HOME from the live process environment
   --  via Aclida.OS_Ingress.Read_Environment (raw octets) and delegating the
   --  pure path decision to Backend.Resolve_Install_Path.  This is the
   --  backend-agnostic form used by `completion --install` (llr_20_shell.48).
   --
   --  @param Backend  The selected shell backend (dispatching).
   --  @param App_Name The application binary name.
   --  @return Resolved_Install_Path; Path is Empty_String when Status is not
   --          Supported.
   --  @relation(FUNC-SHELL-009)
   function Resolve_Install_Path_From_Environment
     (Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend'Class; App_Name : Aclida.UTF_8.UTF_8_String)
      return Resolved_Install_Path;

   ---------------------------------------------------------------------------
   --  Follow-Up Guidance
   ---------------------------------------------------------------------------

   --  Return the follow-up reload/compinit/exec action the user should take
   --  after a completion script is auto-installed, as human-readable text
   --  (without the target path or trailing newline).  For shells that need no
   --  reload (fish), an empty string is returned.
   --
   --  @param Shell The target shell.
   --  @return Follow-up hint text, or Empty_String if none is required.
   --  @relation(FUNC-SHELL-016)
   function Reload_Hint (Shell : Shells.Shell_Kind) return Aclida.UTF_8.UTF_8_String;

   --  Return a short human-readable explanation of why --install is not
   --  supported for a shell (used for PowerShell), including what to do
   --  instead.  No trailing newline.
   --
   --  @param Shell    The target shell.
   --  @param App_Name The application binary name.
   --  @return Unsupported-install message, or Empty_String if the shell is
   --          supported.
   --  @relation(FUNC-SHELL-016)
   function Unsupported_Message
     (Shell : Shells.Shell_Kind; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

end Aclida.CLI.Completion.Install;
