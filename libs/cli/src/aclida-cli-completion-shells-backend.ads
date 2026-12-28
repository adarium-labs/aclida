-------------------------------------------------------------------------------
--  Aclida.CLI.Completion.Shells.Backend - Extensible Shell Backend Interface
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Completion.Shells.Backend
--
--  Purpose:
--    Declares the abstract, application-facing Shell_Backend contract through
--    which a developer adds support for a shell beyond the four built-in ones
--    (Bash, Zsh, Fish, PowerShell).  A backend supplies its identity, its
--    version gate, its completion-script generator and output formatter, its
--    environment-detection descriptors and its install-path resolution.  The
--    four built-ins are ordinary instances of this same contract, so the
--    interface cannot rot (ADR-0038).
--
--  Responsibilities:
--    * Declare the abstract tagged limited Shell_Backend type, its class-wide
--      access types and the dispatching primitives that form the contract.
--    * Own the shell-tree-neutral value types Install_Status /
--      Resolved_Install_Path (moved here from Aclida.CLI.Completion.Install).
--      Shell_Name_Array stays declared in the catalog -- this package is a
--      child of Aclida.CLI.Completion.Shells, so the parent cannot `with` it
--      back without a circular dependence -- and is inherited by this
--      interface, by the registry and by the built-in instances as one shared
--      type.
--    * Provide the convenience totals derived from the abstract primitives
--      (Aliases, Matches_Name, Is_Version_Supported,
--      Generate_Install_Instructions, Reload_Hint, Unsupported_Message) and
--      the shared version parser Version_Meets_Minimum.
--
--  Design Notes:
--    Every name, alias, display name, usage example, script and formatted
--    output value crossed by the contract is a UTF_8_String (ADR-0045); no
--    Standard.String appears in a public profile, except for the raw octets of
--    the environment, kept as received (A5 of U3): the version probed from it
--    (Is_Version_Supported, Version_Meets_Minimum), the environment values of
--    the install path (Home, XDG_*) and the path itself
--    (Resolved_Install_Path.Path): String and Raw_Install_Path.
--
--    The type is tagged limited and the framework holds only non-owning
--    access values (ADR-0015): registering a backend copies an access value,
--    never the backend.  A registered instance must outlive the root command
--    and have a compatible accessibility level.
--
--    Install_Status and Resolved_Install_Path live here rather than in the
--    install façade so that Backend carries its own install vocabulary
--    (ADR-0038, plan P5).
--
--    Developer-provided data is bounded by documented contracts: the
--    canonical name, aliases and display name by Max_Name_Length, the usage
--    example and the application name by Max_Text_Length.  The bounds are
--    class-wide postconditions of the identity primitives (and a class-wide
--    precondition on App_Name), which is what lets the derived operations and
--    the registry concatenate them without a run-time error.  End-user input is
--    never bounded by a contract.
--
--    The identity and descriptor primitives that carry a bound are concrete
--    with a neutral default (an empty value): GNATprove cannot establish the
--    feasibility of a postcondition on an abstract function, and an unbounded
--    array result is infeasible even without one.  A concrete backend
--    overrides them.  The derived operations that call a primitive through
--    dispatching (Matches_Name, Is_Version_Supported,
--    Generate_Install_Instructions) are procedures: a function that dispatches
--    carries an implicit Always_Terminates obligation GNATprove cannot discharge
--    for an unknown overriding, whereas a procedure carries none.
--
--    Matches_Name, the other derived operations and Version_Meets_Minimum are
--    total and side-effect free (Global => null).  Concrete built-in bodies that
--    touch script formatting stay Non-SPARK.
--
--  Requirements Coverage:
--    - FUNC-SHELL-009: extensible shell backend interface @relation(FUNC-SHELL-009)
--
--  Architecture:
--    - ADR-0038: Application-Registered Completion Shell Backends behind an
--      Abstract Interface and a Per-Root Registry
--    - ADR-0020: Provider Pattern Conventions
--    - ADR-0015: Captured Handles / non-owning access values
--    - ADR-0045: UTF-8 string representation (UTF_8_String)
--
--  External Effects: None (pure interface; concrete implementations may
--    perform I/O in their generation bodies)
--  Thread Safety: Thread-safe (no mutable state)
--  SPARK Status: Compatible (SPARK_Mode => On; abstract primitives have no
--    bodies, the derived totals are provable)

with Aclida.Containers.String_Vectors;
with Aclida.UTF_8;

private with Aclida.UTF_8_Storage;
private with Aclida.CLI.Native_Vectors;

package Aclida.CLI.Completion.Shells.Backend
  with SPARK_Mode => On
is

   ---------------------------------------------------------------------------
   --  Install Status / Resolved Path
   ---------------------------------------------------------------------------

   --  Result of attempting to determine an install path for a backend.
   --
   --  Supported      - a target path was determined and the backend supports
   --                   auto-install.
   --  Unsupported    - the backend does not support auto-install.
   --  Undeterminable - the backend is supported but a required environment
   --                   value is unavailable.
   --
   --  Moved here from Aclida.CLI.Completion.Install (ADR-0038).
   --  @relation(FUNC-SHELL-009)
   type Install_Status is (Supported, Unsupported, Undeterminable);

   --  Documented upper bound on the length of a backend's canonical name, of
   --  each alias and of its display name.  Developer-provided data only.
   --  @relation(FUNC-SHELL-009)
   Max_Name_Length : constant := 256;

   --  Documented upper bound on the length of a backend's usage example and of
   --  the application name handed to the generators.  Developer-provided data
   --  only.
   --  @relation(FUNC-SHELL-009)
   Max_Text_Length : constant := 4_096;

   --  An install path as raw octets (ADR-0045 A5): the path is built from the
   --  environment values, which need not be well-formed UTF-8, so the storage
   --  carries no UTF-8 predicate (it is not Stored_String).  The octets sit in
   --  a vector of raw octets (Native_Vectors) whose logical size is dynamic.
   --  The default, the empty vector, and a vector holding one empty element
   --  both read as the empty path.
   --  @relation(FUNC-SHELL-009)
   type Raw_Install_Path is private;

   --  The octets of an install path, with lower bound 1 (empty when the path
   --  is empty).
   --  @relation(FUNC-SHELL-009)
   function Raw_Path (Path : Raw_Install_Path) return String
   with Global => null, Post => Raw_Path'Result'First = 1;

   --  Stores a copy of the octets of Raw, whatever their bounds.
   --  @relation(FUNC-SHELL-009)
   function Make_Raw_Install_Path (Raw : String) return Raw_Install_Path
   with Global => null;

   --  Outcome of resolving a backend install target path.  Moved here from
   --  Aclida.CLI.Completion.Install (ADR-0038).  Path is empty when Status is
   --  not Supported.
   --  @relation(FUNC-SHELL-009)
   type Resolved_Install_Path is record
      Status : Install_Status := Supported;
      Path   : Raw_Install_Path;
   end record;

   ---------------------------------------------------------------------------
   --  Shell Backend Interface
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Install Instructions Text
   ---------------------------------------------------------------------------

   --  Install_Instructions_Text - Text returned by Generate_Install_Instructions
   --  (ADR-0045 A9). Its full view is one Stored_String. A backend builds its
   --  answer with To_Install_Instructions_Text; Value reads it back.
   type Install_Instructions_Text is private;

   --  The UTF-8 text of Item, a copy of its octets.
   function Value (Item : Install_Instructions_Text) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  Install_Instructions_Text holding a copy of Text.
   function To_Install_Instructions_Text (Text : Aclida.UTF_8.UTF_8_String) return Install_Instructions_Text
   with Global => null, Post => Value (To_Install_Instructions_Text'Result) = Text;

   --  Abstract base type for every shell backend.  Concrete backends extend
   --  this type and override the abstract primitives.  The type is 'limited'
   --  because a backend may not be copyable; the framework holds only
   --  non-owning references and never copies, frees, or assumes ownership of
   --  a registered backend (ADR-0015).
   --  @relation(FUNC-SHELL-009)
   type Shell_Backend is abstract tagged limited private;

   --  Nullable class-wide reference, used for storage where a default ("no
   --  backend yet") value is required -- e.g. elements of the SPARK formal
   --  vector that holds registered backends, which are default-initialized.
   --  The designated view is constant: the framework holds non-owning handles
   --  and never mutates a backend, and an access-constant handle satisfies the
   --  SPARK ownership policy for formal-container elements (access-to-variable
   --  handles fail its Copy_Element check).
   --  @relation(FUNC-SHELL-009)
   type Nullable_Shell_Backend_Access is access constant Shell_Backend'Class;

   --  Default, recommended non-owning reference to a registered backend.
   --  Registration APIs take this not-null subtype, so the non-null guarantee
   --  is enforced by the type system rather than a precondition.  Mirrors the
   --  Nullable_Argument_Access / Argument_Access idiom in Aclida.CLI.Arguments.
   --  @relation(FUNC-SHELL-009)
   subtype Shell_Backend_Access is not null Nullable_Shell_Backend_Access;

   ---------------------------------------------------------------------------
   --  Identity
   ---------------------------------------------------------------------------

   --  Canonical lower-case shell name ("bash", "powershell"), used in help
   --  text, error messages, registry keys and shell selection.  A backend
   --  must override it: the default is the empty name.
   --
   --  **Postconditions:**
   --    - Length (Result) <= Max_Name_Length
   --
   --  @param Self The backend instance (dispatching).
   --  @return The canonical shell name.
   --  @relation(FUNC-SHELL-009)
   function Name (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String
   with Post'Class => Name'Result'Length <= Max_Name_Length;

   --  Human-facing shell name ("Bash", "PowerShell") for example headers.  A
   --  backend should override it: the default is the empty name.
   --
   --  **Postconditions:**
   --    - Length (Result) <= Max_Name_Length
   --
   --  @param Self The backend instance (dispatching).
   --  @return The display name.
   --  @relation(FUNC-SHELL-009)
   function Display_Name (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String
   with Post'Class => Display_Name'Result'Length <= Max_Name_Length;

   --  Short description ("Bash completion script") used in the supported-shell
   --  listing, the IR per-value descriptions and completion results.
   --
   --  @param Self The backend instance (dispatching).
   --  @return The description.
   --  @relation(FUNC-SHELL-009)
   function Description (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String is abstract;

   --  One-line install/usage example rendered under "Examples:" in the
   --  completion usage text, for the given application name.  A backend
   --  should override it: the default is the empty example.
   --
   --  **Preconditions:**
   --    - Length (App_Name) <= Max_Text_Length
   --
   --  **Postconditions:**
   --    - Length (Result) <= Max_Text_Length
   --
   --  @param Self     The backend instance (dispatching).
   --  @param App_Name The application binary name.
   --  @return The usage example.
   --  @relation(FUNC-SHELL-009)
   function Usage_Example (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with Pre'Class => App_Name'Length <= Max_Text_Length, Post'Class => Usage_Example'Result'Length <= Max_Text_Length;

   --  Additional accepted names for this backend, excluding the canonical
   --  Name (empty array when the backend has no alias).
   --
   --  **Postconditions:**
   --    - every alias is at most Max_Name_Length long
   --
   --  @param Self The backend instance (dispatching).
   --  @return The alias names, in author-declared order.
   --  @relation(FUNC-SHELL-009)
   function Aliases (Self : Shell_Backend) return Shell_Name_Array
   with
     Post'Class =>
       (for all Index in 1 .. Natural (Aclida.Containers.String_Vectors.Length (Aliases'Result)) =>
          Aclida.Containers.String_Vectors.Element (Aliases'Result, Index)'Length <= Max_Name_Length);

   --  Report whether Value matches the canonical Name or any alias of this
   --  backend, case-insensitively.
   --
   --  @param Self    The backend instance (dispatching).
   --  @param Value   The candidate shell name.
   --  @param Matched Output: True on a case-insensitive match.
   --  @relation(FUNC-SHELL-009)
   procedure Matches_Name (Self : Shell_Backend; Value : Aclida.UTF_8.UTF_8_String; Matched : out Boolean)
   with Global => null, Extensions_Visible => True;

   ---------------------------------------------------------------------------
   --  Version Gate
   ---------------------------------------------------------------------------

   --  Minimum version of this backend whose completion generation is
   --  supported, as "major.minor".
   --
   --  @param Self The backend instance (dispatching).
   --  @return The minimum supported version.
   --  @relation(FUNC-SHELL-009)
   function Minimum_Version (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String is abstract;

   --  Report whether Version meets this backend's Minimum_Version.  Only the
   --  leading "major[.minor]" digit run is compared, so decorated values such
   --  as "5.2.15(1)-release" are accepted; an empty version (no version
   --  available from the environment) is treated as supported.
   --
   --  @param Self      The backend instance (dispatching).
   --  @param Version   The observed shell version.
   --  @param Supported Output: True when the version is not below the minimum.
   --  @relation(FUNC-SHELL-009)
   procedure Is_Version_Supported (Self : Shell_Backend; Version : Aclida.UTF_8.UTF_8_String; Supported : out Boolean)
   with Global => null, Extensions_Visible => True;

   --  Shared "major[.minor]" comparison used by the default
   --  Is_Version_Supported and by the built-in catalog.  Total and
   --  side-effect free.
   --
   --  @param Minimum The minimum supported version.
   --  @param Version The observed shell version.
   --  @return True when Version is not below Minimum.
   --  @relation(FUNC-SHELL-009)
   function Version_Meets_Minimum
     (Minimum : Aclida.UTF_8.UTF_8_String; Version : Aclida.UTF_8.UTF_8_String) return Boolean
   with Global => null;

   ---------------------------------------------------------------------------
   --  Generation and Formatting
   ---------------------------------------------------------------------------

   --  Generate the shell completion script that the user sources.  The
   --  generated script registers a completion function that calls back into
   --  the binary via: <app_name> __complete -- <words...>
   --
   --  @param Self     The backend instance (dispatching).
   --  @param App_Name The application binary name (used in the script).
   --  @return The complete shell script as a string.
   --  @relation(FUNC-SHELL-009)
   function Generate_Script
     (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   is abstract;

   --  Format a completion result for the shell script to parse.  Each shell
   --  expects a different output format from the __complete hidden subcommand.
   --
   --  @param Result The completion candidates to format.
   --  @param Self   The backend instance (dispatching).
   --  @return Formatted output string (written to stdout by the caller).
   --  @relation(FUNC-SHELL-009)
   function Format_Output
     (Self : Shell_Backend; Result : Aclida.CLI.Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String
   is abstract;

   --  Generate installation instructions for this backend: shown when the
   --  user runs "myapp completion" without a shell argument.
   --
   --  **Preconditions:**
   --    - Length (App_Name) <= Max_Text_Length
   --
   --  @param Self         The backend instance (dispatching).
   --  @param App_Name     The application binary name.
   --  @param Instructions Output: multi-line instruction text.
   --  @relation(FUNC-SHELL-009)
   --  A procedure with an Install_Instructions_Text out parameter: the text is
   --  built by the backend with To_Install_Instructions_Text, and read with
   --  Value. An out parameter of the unconstrained UTF-8 type would take the
   --  bounds of its actual object, which an Ada caller cannot size before the
   --  call (ADR-0045).
   procedure Generate_Install_Instructions
     (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String; Instructions : out Install_Instructions_Text)
   with Pre'Class => App_Name'Length <= Max_Text_Length, Global => null, Extensions_Visible => True;

   ---------------------------------------------------------------------------
   --  Detection Descriptors
   ---------------------------------------------------------------------------

   --  Environment variables whose non-empty value identifies this backend
   --  AND carries its version, in probe order (first non-empty wins within a
   --  backend).  Empty array when the backend publishes no version variable.
   --
   --  @param Self The backend instance (dispatching).
   --  @return The version variables.
   --  @relation(FUNC-SHELL-009)
   function Version_Env_Vars (Self : Shell_Backend) return Shell_Name_Array;

   --  Environment variables whose presence alone identifies this backend
   --  (e.g. an edition marker), without version info; these outrank the
   --  $SHELL fallback.
   --
   --  @param Self The backend instance (dispatching).
   --  @return The edition variables.
   --  @relation(FUNC-SHELL-009)
   function Edition_Env_Vars (Self : Shell_Backend) return Shell_Name_Array;

   --  Environment variables serving as a last-resort weak identity for this
   --  backend.
   --
   --  @param Self The backend instance (dispatching).
   --  @return The weak hint variables.
   --  @relation(FUNC-SHELL-009)
   function Hint_Env_Vars (Self : Shell_Backend) return Shell_Name_Array;

   --  Basename endings of $SHELL (case-insensitive, ".exe" stripped) that
   --  identify this backend.
   --
   --  @param Self The backend instance (dispatching).
   --  @return The accepted $SHELL basename endings.
   --  @relation(FUNC-SHELL-009)
   function Shell_Name_Suffixes (Self : Shell_Backend) return Shell_Name_Array;

   --  Relative detection priority: among backends that advertise version
   --  variables, the lower number is probed first.  The four built-ins keep
   --  their fixed relative order (Zsh 1, Bash 2, Fish 3, PowerShell 4);
   --  custom backends claim priorities after them.
   --
   --  @param Self The backend instance (dispatching).
   --  @return The detection priority.
   --  @relation(FUNC-SHELL-009)
   function Detection_Priority (Self : Shell_Backend) return Natural is abstract;

   ---------------------------------------------------------------------------
   --  Installation
   ---------------------------------------------------------------------------

   --  Return whether completion --install is supported for this backend.
   --
   --  @param Self The backend instance (dispatching).
   --  @return True when the backend can place its script.
   --  @relation(FUNC-SHELL-009)
   function Is_Install_Supported (Self : Shell_Backend) return Boolean is abstract;

   --  Resolve the install target path for this backend from explicit
   --  environment values.  Empty Home / XDG_Data_Home / XDG_Config_Home are
   --  treated as "unset"; the pure resolver performs no environment reads.
   --
   --  @param Self           The backend instance (dispatching).
   --  @param App_Name       The application binary name.
   --  @param Home           Value of $HOME (empty if unset).
   --  @param XDG_Data_Home  Value of $XDG_DATA_HOME (empty if unset).
   --  @param XDG_Config_Home Value of $XDG_CONFIG_HOME (empty if unset).
   --  @return Resolved_Install_Path; Path is Empty_String when Status is not
   --          Supported.
   --  @relation(FUNC-SHELL-009)
   function Resolve_Install_Path
     (Self            : Shell_Backend;
      App_Name        : Aclida.UTF_8.UTF_8_String;
      Home            : String;
      XDG_Data_Home   : String;
      XDG_Config_Home : String) return Resolved_Install_Path
   is abstract;

   --  Return the follow-up reload/compinit/exec action the user should take
   --  after a completion script is auto-installed, as human-readable text
   --  (without the target path or trailing newline); empty when none.
   --
   --  @param Self The backend instance (dispatching).
   --  @return Follow-up hint text, or Empty_String if none is required.
   --  @relation(FUNC-SHELL-009)
   function Reload_Hint (Self : Shell_Backend) return Aclida.UTF_8.UTF_8_String;

   --  Return a short human-readable explanation of why --install is not
   --  supported for this backend, including what to do instead.  Empty when
   --  the backend is supported.  No trailing newline.
   --
   --  @param Self     The backend instance (dispatching).
   --  @param App_Name The application binary name.
   --  @return Unsupported-install message, or Empty_String if supported.
   --  @relation(FUNC-SHELL-009)
   function Unsupported_Message
     (Self : Shell_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

private

   type Install_Instructions_Text is record
      Stored : Aclida.UTF_8_Storage.Stored_String;
   end record;

   type Raw_Install_Path is record
      Octets : Aclida.CLI.Native_Vectors.Vector;
   end record;

   type Shell_Backend is abstract tagged limited null record;

end Aclida.CLI.Completion.Shells.Backend;
