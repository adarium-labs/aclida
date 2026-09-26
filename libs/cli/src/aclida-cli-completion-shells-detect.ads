-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Detect - Automatic Shell Detection
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Environment-based detection of the invoking shell and its version.
--
--  @description
--  This package lets the `completion` subcommand emit the right script when
--  the user does not name a shell explicitly.  The per-shell probe facts
--  (version variables, edition markers, weak hints, $SHELL endings) live in
--  the parent shell catalog (Aclida.CLI.Completion.Shells), so registering
--  a new shell requires NO change in this package beyond, optionally, one
--  row in Probe_Priority below.
--
--  Detection is split into two layers, mirroring the
--  Aclida.CLI.Completion.Install design:
--
--    - Detect_Shell_From_Env: a pure function that takes the relevant
--      environment values as an array of Name/Value bindings (empty value
--      means "unset").  This keeps the detection logic fully unit-testable
--      with injected values and free of process-environment reads.
--    - Detect_Shell: a convenience wrapper that collects every variable
--      named by the shell catalog, reads the live process environment via
--      the anystrings `String_Types.Environment` API (Get_Env / Env_Exists)
--      and delegates to the pure core.  This keeps all environment access
--      on the project-standard String_Type boundary and fully
--      backend-portable.
--
--  Algorithm (first match wins):
--
--    1. Version variables of Probe_Priority shells, in priority order and
--       per-shell variable order -> the shell, with the variable value as
--       version (gated by Shells.Is_Version_Supported).
--    2. Edition variables of any shell -> the shell with no version info
--       (e.g. PSEDITION announces PowerShell Core and outranks a stale
--       inherited $SHELL login-shell value).
--    3. Basename of $SHELL (case-insensitive, ".exe" stripped) matched
--       against Shells.Shell_Name_Suffixes -> the matching shell; an
--       unmatched basename yields Unrecognized_Shell.
--    4. Hint variables of any shell -> the shell, no version
--       (e.g. COMSPEC as a Windows PowerShell hint).
--    otherwise Not_Detected
--
--  Requirements Coverage:
--    - FUNC-SHELL-016: automatic shell detection @relation(FUNC-SHELL-016)
--    - FUNC-SHELL-001: minimum supported-version gate
--      @relation(FUNC-SHELL-001)
--
--  Architecture:
--    - ADR-0014: Shell Completion Architecture
--
--  External Effects: None in the pure core; the Detect_Shell wrapper reads
--                    the process environment via String_Types.Environment.
--  Thread Safety: Thread-safe (no mutable state)
--  SPARK Status: Non-SPARK (string operations / environment reads)

with String_Types; use String_Types;

package Aclida.CLI.Completion.Shells.Detect is

   ---------------------------------------------------------------------------
   --  Probe Priority
   ---------------------------------------------------------------------------

   --  Shells probed via their version environment variables, in priority
   --  order: earlier entries win when several version variables are
   --  exported at once (nested shells).  Every shell that publishes version
   --  variables must appear exactly once; shells without version variables
   --  are harmless placeholders (their Shells.Version_Env_Vars array is
   --  empty and they are skipped).  @relation(FUNC-SHELL-016)
   Probe_Priority : constant Shell_Kind_Array := (Zsh, Bash, Fish, Powershell);

   ---------------------------------------------------------------------------
   --  Environment Bindings (pure-core input)
   ---------------------------------------------------------------------------

   --  One environment variable observation: probe name plus its value
   --  (empty means "unset or empty").  @relation(FUNC-SHELL-016)
   type Env_Binding is record
      Name  : String_Type := Empty_String;
      Value : String_Type := Empty_String;
   end record;

   --  Observed environment: name/value pairs fed to the pure core; when
   --  the same name is bound twice, the first binding wins.
   --  @relation(FUNC-SHELL-016)
   type Env_Binding_Array is array (Positive range <>) of Env_Binding;

   ---------------------------------------------------------------------------
   --  Detection Result
   ---------------------------------------------------------------------------

   --  Outcome of a shell-detection attempt.  @relation(FUNC-SHELL-016)
   type Detection_Status is
     (Detected,             --  A supported shell was identified
      Not_Detected,         --  No usable signal found in the environment
      Unrecognized_Shell,   --  $SHELL named a shell outside the supported set
      Unsupported_Version); --  Shell identified but below its minimum version

   --  Full detection outcome: an identification plus, when relevant, the
   --  detected version string and the offending shell name (set when
   --  Status is Unrecognized_Shell).  @relation(FUNC-SHELL-016)
   type Shell_Detection is record
      Status     : Detection_Status := Not_Detected;
      Kind       : Shell_Kind       := Bash;
      Version    : String_Type      := Empty_String;
      Shell_Name : String_Type      := Empty_String;
   end record;

   ---------------------------------------------------------------------------
   --  Detection Core
   ---------------------------------------------------------------------------

   --  Pure detection core over injected environment bindings (empty value
   --  means "unset"; the first binding of a name wins).  Shell_Var_Name
   --  selects the login-shell variable consulted for the basename suffix
   --  matching.  See the package header for the algorithm; a recognized
   --  shell below its minimum version (Shells.Minimum_Version) yields
   --  Unsupported_Version, and a $SHELL basename outside the catalog
   --  suffixes yields Unrecognized_Shell with Shell_Name set to that
   --  basename.  @relation(FUNC-SHELL-016) @relation(FUNC-SHELL-001)
   function Detect_Shell_From_Env
     (Env            : Env_Binding_Array;
      Shell_Var_Name : String_Type := To_String_Type ("SHELL")) return Shell_Detection;

   --  Detect the shell of the current process: gather every variable named
   --  by the shell catalog and read it through String_Types.Environment
   --  (Get_Env / Env_Exists).  @relation(FUNC-SHELL-016)
   function Detect_Shell return Shell_Detection;

end Aclida.CLI.Completion.Shells.Detect;
