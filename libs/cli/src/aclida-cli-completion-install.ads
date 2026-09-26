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
--      the live process environment via the anystrings `String_Types.Environment`
--      API (Get_Env / Env_Exists) and delegates to the pure resolver.  This
--      keeps all environment access on the project-standard String_Type
--      boundary and fully backend-portable.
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
--                    process environment via String_Types.Environment.
--  Thread Safety: Thread-safe (no mutable state).
--  SPARK Status: Non-SPARK (path concatenation / environment reads).

with String_Types; use String_Types;
with Aclida.CLI.Completion.Shells;

package Aclida.CLI.Completion.Install is

   ---------------------------------------------------------------------------
   --  Install Status
   ---------------------------------------------------------------------------

   --  Result of attempting to determine an install path for a shell.
   --
   --  Supported      — a target path was determined and the shell supports
   --                   auto-install.
   --  Unsupported    — the shell does not support auto-install (PowerShell
   --                   cannot be reliably placed on all platforms; the user
   --                   must append to $PROFILE instead).
   --  Undeterminable — the shell is supported but a required environment
   --                   value (e.g. HOME behind an XDG default) is unavailable.
   --
   --  @relation(FUNC-SHELL-016)
   type Install_Status is (Supported, Unsupported, Undeterminable);

   ---------------------------------------------------------------------------
   --  Resolved Install Path
   ---------------------------------------------------------------------------

   --  Outcome of resolving a per-shell install target path.
   --
   --  @relation(FUNC-SHELL-016)
   type Resolved_Install_Path is record
      Status : Install_Status   := Supported;
      Path   : String_Type      := Empty_String;
   end record;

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
   function Resolve_Install_Path
     (Shell           : Shells.Shell_Kind;
      App_Name        : String_Type;
      Home            : String_Type;
      XDG_Data_Home   : String_Type;
      XDG_Config_Home : String_Type) return Resolved_Install_Path;

   ---------------------------------------------------------------------------
   --  Environment-Driven Resolution
   ---------------------------------------------------------------------------

   --  Resolve the install target path for a shell, reading $HOME,
   --  $XDG_DATA_HOME, and $XDG_CONFIG_HOME from the live process environment
   --  via String_Types.Environment (Get_Env / Env_Exists).  Unset/empty values
   --  are passed as Empty_String to the pure resolver.
   --
   --  @param Shell    The target shell.
   --  @param App_Name The application binary name.
   --  @return Resolved_Install_Path; Path is Empty_String when Status is not
   --          Supported.
   --  @relation(FUNC-SHELL-016)
   function Resolve_Install_Path_From_Environment
     (Shell : Shells.Shell_Kind; App_Name : String_Type) return Resolved_Install_Path;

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
   function Reload_Hint (Shell : Shells.Shell_Kind) return String_Type;

   --  Return a short human-readable explanation of why --install is not
   --  supported for a shell (used for PowerShell), including what to do
   --  instead.  No trailing newline.
   --
   --  @param Shell    The target shell.
   --  @param App_Name The application binary name.
   --  @return Unsupported-install message, or Empty_String if the shell is
   --          supported.
   --  @relation(FUNC-SHELL-016)
   function Unsupported_Message (Shell : Shells.Shell_Kind; App_Name : String_Type) return String_Type;

end Aclida.CLI.Completion.Install;
