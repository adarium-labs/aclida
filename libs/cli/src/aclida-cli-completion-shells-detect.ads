-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Detect - Automatic Shell Detection
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Registry-driven detection of the invoking shell and its version.
--
--  @description
--  This package lets the `completion` subcommand emit the right script when
--  the user does not name a shell explicitly.  Detection consults the shell
--  backends registered on the root command: each backend supplies its own
--  version variables, edition markers, weak hints, $SHELL suffixes and
--  minimum version, so registering a backend requires no change here
--  (llr_20_shell.49, ADR-0038).
--
--  Detection is split into two layers, mirroring the
--  Aclida.CLI.Completion.Install design:
--
--    - Detect_Shell_From_Env: a pure function that takes a registry handle
--      and the relevant environment values as an array of Name/Value bindings
--      (empty value means "unset").  This keeps the detection logic fully
--      unit-testable with injected values and free of process-environment
--      reads.
--    - Detect_Shell: a convenience wrapper that collects every variable named
--      by the registered backends, reads the live process environment via the
--      the raw-octet environment seam Aclida.OS_Ingress (raw octets, Aclida.CLI.Env_Text) and
--      delegates to the pure core.
--
--  Detection order (first match wins): the four built-ins first as
--  Zsh, Bash, Fish, PowerShell (Probe_Priority), then any additional backend
--  in registration order.  Algorithm:
--
--    1. Version variables of the ordered backends, in order and per-backend
--       variable order -> the backend, with the variable value as version
--       (gated by the backend's Is_Version_Supported / Minimum_Version).
--    2. Edition variables of any backend -> the backend with no version info
--       (e.g. PSEDITION announces PowerShell Core and outranks a stale
--       inherited $SHELL login-shell value).
--    3. Basename of $SHELL (case-insensitive, ".exe" stripped) matched
--       against each backend's Shell_Name_Suffixes -> the matching backend; an
--       unmatched basename yields Unrecognized_Shell.
--    4. Hint variables of any backend -> the backend, no version.
--    otherwise Not_Detected
--
--  Requirements Coverage:
--    - FUNC-SHELL-016: automatic shell detection @relation(FUNC-SHELL-016)
--    - FUNC-SHELL-001: minimum supported-version gate
--      @relation(FUNC-SHELL-001)
--    - FUNC-SHELL-009: registry-driven detection order @relation(FUNC-SHELL-009)
--
--  Architecture:
--    - ADR-0038: Application-Registered Completion Shell Backends behind an
--      Abstract Interface and a Per-Root Registry
--    - ADR-0014: Shell Completion Architecture
--
--  External Effects: None in the pure core; the Detect_Shell wrapper reads
--                    the process environment via Aclida.CLI.Env_Text.
--  Thread Safety: Thread-safe (no mutable state)
--  SPARK Status: Non-SPARK (string operations / environment reads)

with Aclida.CLI.Completion.Shells.Backend;
with Aclida.CLI.Completion.Shells.Registry;
with Aclida.CLI.Native_Vectors;
with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;

package Aclida.CLI.Completion.Shells.Detect
  with SPARK_Mode => Off
is

   ---------------------------------------------------------------------------
   --  Probe Priority
   ---------------------------------------------------------------------------

   --  The four built-in shells probed via their version environment
   --  variables, in fixed priority order: earlier entries win when several
   --  version variables are exported at once (nested shells).  Custom
   --  backends follow, in registration order.  @relation(FUNC-SHELL-016)
   Probe_Priority : constant Shell_Kind_Array := [Zsh, Bash, Fish, Powershell];

   ---------------------------------------------------------------------------
   --  Environment Bindings (pure-core input)
   ---------------------------------------------------------------------------

   --  One environment variable observation: probe name plus its value
   --  (empty means "unset or empty").  The value is the raw octets as received (A5 of U3); the name is the
   --  UTF-8 probe name.  @relation(FUNC-SHELL-016)
   type Env_Binding is private;

   --  The observation of the variable Name whose value is Value, taken as the octets received.
   --  @relation(FUNC-SHELL-016)
   function Make_Env_Binding (Name : Aclida.UTF_8.UTF_8_String; Value : String) return Env_Binding;

   --  The probe name of a binding.  @relation(FUNC-SHELL-016)
   function Name_Of (Binding : Env_Binding) return Aclida.UTF_8.UTF_8_String;

   --  The value of a binding, the octets as received (empty: unset or empty).  @relation(FUNC-SHELL-016)
   function Value_Of (Binding : Env_Binding) return String;

   --  Observed environment: name/value pairs fed to the pure core; when
   --  the same name is bound twice, the first binding wins.
   --  @relation(FUNC-SHELL-016)
   type Env_Binding_Array is array (Positive range <>) of Env_Binding;

   ---------------------------------------------------------------------------
   --  Detection Result
   ---------------------------------------------------------------------------

   --  Outcome of a shell-detection attempt.  @relation(FUNC-SHELL-016)
   type Detection_Status is
     (Detected,             --  A supported backend was identified
      Not_Detected,         --  No usable signal found in the environment
      Unrecognized_Shell,   --  $SHELL named a shell outside the registry
      Unsupported_Version); --  Backend identified but below its minimum version

   --  Full detection outcome: the identified backend plus, when relevant, the
   --  detected version and the offending shell name (set when Status is
   --  Unrecognized_Shell), both raw octets as received.  The backend is null for
   --  Not_Detected and Unrecognized_Shell; it identifies the backend for Detected and
   --  Unsupported_Version.  A custom backend has no Shell_Kind, so the
   --  identification is the non-owning backend handle itself (ADR-0015).
   --  @relation(FUNC-SHELL-016) @relation(FUNC-SHELL-009)
   type Shell_Detection is private;

   --  The status of the detection.  @relation(FUNC-SHELL-016)
   function Status_Of (Detection : Shell_Detection) return Detection_Status;

   --  The identified backend (null when Status_Of is Not_Detected or Unrecognized_Shell).
   --  @relation(FUNC-SHELL-016)
   function Backend_Of
     (Detection : Shell_Detection) return Aclida.CLI.Completion.Shells.Backend.Nullable_Shell_Backend_Access;

   --  The detected version, the octets as received (empty when none).  @relation(FUNC-SHELL-016)
   function Version_Of (Detection : Shell_Detection) return String;

   --  The offending shell basename, the octets as received (empty unless Unrecognized_Shell).
   --  @relation(FUNC-SHELL-009)
   function Shell_Name_Of (Detection : Shell_Detection) return String;

   ---------------------------------------------------------------------------
   --  Detection Core
   ---------------------------------------------------------------------------

   --  Pure detection core over a registry handle and injected environment
   --  bindings (empty value means "unset"; the first binding of a name wins).
   --  Shell_Var_Name selects the login-shell variable consulted for the
   --  basename suffix matching.  See the package header for the algorithm; a
   --  recognized backend below its minimum version yields Unsupported_Version
   --  with Backend set, and a $SHELL basename outside the registered suffixes
   --  yields Unrecognized_Shell with Shell_Name set to that basename.
   --
   --  @param Registry       Non-owning handle to the root's backend registry.
   --  @param Env            Injected environment observations.
   --  @param Shell_Var_Name The login-shell variable name (default "SHELL").
   --  @return The detection outcome.
   --  @relation(FUNC-SHELL-016) @relation(FUNC-SHELL-001) @relation(FUNC-SHELL-009)
   function Detect_Shell_From_Env
     (Registry       : Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry_Access;
      Env            : Env_Binding_Array;
      Shell_Var_Name : Aclida.UTF_8.UTF_8_String := "SHELL") return Shell_Detection;

   --  Detect the shell of the current process: gather every variable named by
   --  the registered backends and read it through Aclida.CLI.Env_Text
   --  (raw octets, Aclida.CLI.Env_Text).
   --
   --  @param Registry Non-owning handle to the root's backend registry.
   --  @return The detection outcome.
   --  @relation(FUNC-SHELL-016) @relation(FUNC-SHELL-009)
   function Detect_Shell
     (Registry : Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry_Access) return Shell_Detection;

private

   --  Each raw component is none or one element of a raw-octet vector, an empty vector being the empty text.
   type Env_Binding is record
      Name  : Aclida.UTF_8_Storage.Stored_String;
      Value : Aclida.CLI.Native_Vectors.Vector;
   end record;

   type Shell_Detection is record
      Status     : Detection_Status := Not_Detected;
      Backend    : Aclida.CLI.Completion.Shells.Backend.Nullable_Shell_Backend_Access := null;
      Version    : Aclida.CLI.Native_Vectors.Vector;
      Shell_Name : Aclida.CLI.Native_Vectors.Vector;
   end record;

end Aclida.CLI.Completion.Shells.Detect;
