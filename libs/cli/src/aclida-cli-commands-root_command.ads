-------------------------------------------------------------------------------
--  Aclida.CLI.Commands.Root_Command - Application Entry Point Command
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  @summary
--  Defines the root command type for CLI applications with built-in features.
--
--  @description
--  This package provides the Root_Command type that serves as the main entry
--  point for CLI applications. It extends the base command functionality with:
--
--    - Automatic --help/-h flag for displaying help text
--    - Automatic --version/-V flag for displaying version information
--    - Version and author metadata support
--    - Extensible metadata key-value storage
--    - Run function as unified entry point
--
--  The Root_Command type wraps a Command_Registry and Execution_Engine,
--  providing a simplified API for building CLI applications.
--
--  Built-in flags use No_Negation => True and Hide_Default_Value => True
--  to ensure clean help text without --no-help or (default: False) displays.
--
--  Requirements Coverage:
--    - FUNC-CMD-010: Version flag (--version/-V) @relation(FUNC-CMD-010)
--    - FUNC-CMD-011: Root command entry point with Run() @relation(FUNC-CMD-011)
--    - FUNC-CMD-012: Built-in help and version flags @relation(FUNC-CMD-012)
--    - FUNC-CMD-013: Built-in help subcommand @relation(FUNC-CMD-013)
--    - FUNC-CMD-014: Built-in version subcommand @relation(FUNC-CMD-014)
--    - FUNC-CMD-015: Deferred help/version flag conflict resolution @relation(FUNC-CMD-015)
--    - FUNC-CMD-003: Command categories for organized help
--      (merged with FUNC-CMD-016) @relation(FUNC-CMD-003)
--      @relation(FUNC-CMD-016)
--    - FUNC-HELP-001: Generate_Help thin wrappers (Builder + Renderer) @relation(FUNC-HELP-001)
--    - FUNC-PARSE-024: Per-occurrence option arity checked in Run (Step 7.6)
--      @relation(FUNC-PARSE-024)
--    - FUNC-PARSE-025: Default occurrence policy setter/getter; repeat
--      detection (Step 7.5.2) @relation(FUNC-PARSE-025)
--    - FUNC-PARSE-026: Required options checked on the resolved path
--      (Step 7.6) @relation(FUNC-PARSE-026)
--    - FUNC-PARSE-027: Option binding by command level (Step 6.1)
--      @relation(FUNC-PARSE-027)
--    - FUNC-HELP-004: Section-level customization API @relation(FUNC-HELP-004)
--    - FUNC-HELP-009: Category display-priority accessors @relation(FUNC-HELP-009)
--    - FUNC-HELP-010: Epilogue text at bottom of help @relation(FUNC-HELP-010)
--    - FUNC-HELP-011: Long description for commands @relation(FUNC-HELP-011)
--    - FUNC-HELP-012: Category descriptions @relation(FUNC-HELP-012)
--    - FUNC-SHELL-016: XDG install guidance on the built-in completion subcommand
--      @relation(FUNC-SHELL-016)
--    - FUNC-HOOK-001: Parse-time hooks invoked in Run pipeline @relation(FUNC-HOOK-001)
--    - FUNC-HOOK-002: Validation-time hooks invoked in Run pipeline @relation(FUNC-HOOK-002)
--    - FUNC-HOOK-003: Named hook points for lifecycle interception @relation(FUNC-HOOK-003)
--    - FUNC-HOOK-006: Global lifecycle hooks (On_Initialize/On_Finalize) @relation(FUNC-HOOK-006)
--    - FUNC-HOOK-007: Hook composition and deterministic ordering @relation(FUNC-HOOK-007)
--    - REQ-TOPIC-003: Handler attachment prevention on topics
--      (Add_Subcommand / Set_Handler preconditions) @relation(REQ-TOPIC-003)
--    - FUNC-I18N-001: gettext-friendly localization extension point on the
--      root command @relation(FUNC-I18N-001)
--    - FUNC-I18N-002: locale override + effective-locale query
--      @relation(FUNC-I18N-002)
--    - FUNC-I18N-003: translation callback storage (builder pattern)
--      @relation(FUNC-I18N-003)
--
--  Architecture:
--    - ADR-0013: Root Command Entry Point Pattern
--    - ADR-0027: Framework-Agnostic Translation Seam (i18n)
--
--  Example:
--    Root : Root_Command_Access := New_Root_Command
--      (Name        => "myapp",
--       Description => "My application");
--    Set_Version (Root, "1.0.0");
--    Add_Subcommand (Root, Cmd);
--    Exit_Code := Run (Root);
--
--  External Effects: Reads Ada.Command_Line, writes to stdout/stderr
--  Thread Safety: Single task. A root is declared and run in one task (ADR-0044 § 1.5): the framework keeps
--                 process-wide run state (the current root, the translation seam), a documented constraint and
--                 not a run-time check. Not thread-safe (single main entry point expected).

with Ada.Assertions;
with SPARK.Containers.Formal.Unbounded_Vectors;
with Ada.Containers.Indefinite_Vectors;
with Aclida.Defaults;
with Aclida.CLI.Arguments;
with Aclida.Containers.String_Vectors;
with Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors;
with Aclida.UTF_8;
with Aclida.CLI.Callback_Outcome;
with Aclida.CLI.Arguments.Handle;
with Aclida.CLI.Command;
with Aclida.CLI.Short_Names;
with Aclida.CLI.Command.Options;
with Aclida.CLI.Completion.Shells.Backend;
with Aclida.CLI.Completion.Shells.Registry;
with Aclida.CLI.Context;
with Aclida.CLI.Diagnostics;
with Aclida.CLI.Help;
with Aclida.CLI.Parsing.Parser;
with Aclida.CLI.Execution;
with Aclida.CLI.Native_Vectors;
with Aclida.CLI.Hooks;
with Aclida.CLI.I18n;
with Aclida.CLI.Occurrences;
with Aclida.CLI.Validation.Typed_Rules;
with Aclida.CLI.Shortcuts;
with Aclida.CLI.Shortcuts.Handle;
with Aclida.CLI.Suggestions;
with Aclida.CLI.Types;
with Aclida.CLI.Value_Providers;
with Aclida.CLI.Value_Providers.Handle;
with Aclida.CLI.Validation;
with Aclida.Terminal;
with Ada.Command_Line;
with Aclida.CLI.Command.Serialization;
with Aclida.CLI.Identities;
private with Aclida.CLI.Argument_Arena;
private with Aclida.UTF_8_Storage;

package Aclida.CLI.Commands.Root_Command is

   use type Aclida.CLI.Identities.Root_Identity;
   use type Aclida.CLI.Hooks.Hook_Procedure;
   use type Aclida.CLI.Hooks.Hook_Outcome;
   use type Aclida.CLI.Value_Providers.Value_Provider_Access;
   use type Aclida.CLI.Execution.Handler_Procedure;

   ---------------------------------------------------------------------------
   --  Forward Declarations and Access Types
   ---------------------------------------------------------------------------

   --  A root command. Limited: no copy of a root exists. A declared root is not live and is reclaimed; Initialize
   --  makes it live, Destroy reclaims it (ADR-0044 § 1). Not tagged: no class-wide view, no extension with new
   --  components, no prefixed call; deriving from it is outside the supported API. Every operation is called
   --  qualified, Root.Operation (App, ...).
   type Root_Command is limited private
   with Default_Initial_Condition => not Is_Live (Root_Command) and then Is_Reclaimed (Root_Command);

   --  Access to a root: the legacy form of the API (New_Root_Command), removed in KI-051 K8 (ADR-0044 § 1).
   type Root_Command_Access is access all Root_Command;

   ---------------------------------------------------------------------------
   --  Exit Code Type
   ---------------------------------------------------------------------------

   --  Exit code returned by Run function
   subtype Exit_Code is Ada.Command_Line.Exit_Status;

   --  Standard exit codes
   Exit_Success       : constant Exit_Code := Aclida.Defaults.Exit_Success;
   Exit_Failure       : constant Exit_Code := Aclida.Defaults.Exit_Failure;
   Exit_Usage_Error   : constant Exit_Code := Aclida.Defaults.Exit_Usage_Error;
   Exit_Internal      : constant Exit_Code := Aclida.Defaults.Exit_Internal;
   Exit_Hook_Rejected : constant Exit_Code := Aclida.Defaults.Exit_Hook_Rejected;

   --  The reader of our output closed the pipe (EPIPE). Reported as
   --  128 + SIGPIPE (13), the status a C tool killed by SIGPIPE leaves
   --  for `PIPESTATUS[0]`, so `prog | head -1` behaves as users expect
   --  instead of printing a spurious internal error (llr_39_nfr.8).
   Exit_Lost_Reader : constant Exit_Code := 141;

   --  The diagnostic of a custom prerequisite predicate that raised (ADR-0042):
   --  an internal error with code "callback-error" that carries the message.
   --  The exit code is Exit_Internal; the handler never ran.
   function Callback_Error_Diagnostic (Message : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Diagnostics.Diagnostic;

   ---------------------------------------------------------------------------
   --  Root Command Creation
   ---------------------------------------------------------------------------

   --  Create a new root command with automatic built-in flags.
   --
   --  Automatically adds:
   --    - --help / -h flag: Display help and exit
   --    - --version / -V flag: Display version and exit
   --    - The four built-in shell backends (Bash, Zsh, Fish, PowerShell), in
   --      that fixed order, on the root's shell backend registry
   --      (llr_20_shell.39)
   --
   --  Both flags use No_Negation => True and Hide_Default_Value => True.
   --
   --  The new root's help layout is Aclida.CLI.Help.Default_Help_Layout, its
   --  help palette Aclida.CLI.Help.Default_Help_Styles and its suggestion
   --  policy Aclida.CLI.Suggestions.Default_Suggestion_Policy.
   --
   --  @param Name Primary command name (application name)
   --  @param Description Brief description for help text
   --  @param Handler Optional handler procedure invoked when command executes
   --  @return Access to newly created root command
   function New_Root_Command
     (Name        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "";
      Handler     : Aclida.CLI.Execution.Command_Handler := null) return Root_Command_Access;

   ---------------------------------------------------------------------------
   --  Root Life Cycle (ADR-0044 § 1, § 2, § 4)
   ---------------------------------------------------------------------------

   --  An opaque reference to a command of one root. It carries the identity of the root that issued it, so a handle
   --  of another root, or of an earlier life of the same root object, is not owned (Owns).
   type Command_Handle is private;

   --  The root is in use: initialized by Initialize, or created by New_Root_Command.
   --
   --  @param Root The root queried
   --  @return True between Initialize (or New_Root_Command) and Destroy
   function Is_Live (Root : Root_Command) return Boolean;

   --  The root holds nothing: declared and not initialized, or destroyed. The opposite of Is_Live. Initialize
   --  also requires an identity available from the issuer (see its precondition).
   --
   --  @param Root The root queried
   --  @return True when the root is not live
   function Is_Reclaimed (Root : Root_Command) return Boolean;

   --  The identity Initialize issued to the root for its current life (NO_IDENTITY for a root that is not
   --  initialized by Initialize: declared, destroyed, or created by New_Root_Command).
   --
   --  @param Root The root queried
   --  @return The identity of the current life
   function Identity (Root : Root_Command) return Aclida.CLI.Identities.Root_Identity;

   --  Membership of a handle: the handle carries the identity of the current life of Root and designates a command
   --  registered on it. Not ghost: a client that cannot prove it can test a handle.
   --
   --  @param Root The root queried
   --  @param Handle The handle tested
   --  @return True when Root owns Handle
   function Owns (Root : Root_Command; Handle : Command_Handle) return Boolean;

   --  Makes a declared (or destroyed) root live, with its main command registered, the built-in shell backends
   --  registered, and a fresh identity issued by Aclida.CLI.Identities (one identity per life).
   --
   --  **Preconditions:**
   --    - The root is reclaimed.
   --    - The identity issuer is not exhausted (Last_Issued < MAX_IDENTITY).
   --
   --  **Postconditions:**
   --    - Last_Issued grows by one (Initialize issues exactly one identity), so the identity of the root is fresh:
   --      the issuer never delivered it before.
   --    - The root is live, its identity is the new Last_Issued, and it owns Main.
   --
   --  @param Root The root initialized
   --  @param Name Primary command name (application name)
   --  @param Main The handle of the main command
   --  @param Description Brief description for help text
   procedure Initialize
     (Root        : in out Root_Command;
      Name        : Aclida.UTF_8.UTF_8_String;
      Main        : out Command_Handle;
      Description : Aclida.UTF_8.UTF_8_String := "")
   with
     Pre  => Is_Reclaimed (Root) and then Aclida.CLI.Identities.Last_Issued < Aclida.CLI.Identities.MAX_IDENTITY,
     --@covers llr_1_cmd.80
     Post =>
       Aclida.CLI.Identities.Last_Issued = Aclida.CLI.Identities.Last_Issued'Old + 1
       and then Is_Live (Root)
       and then Identity (Root) = Aclida.CLI.Identities.Last_Issued
       and then Owns (Root, Main);

   --  Reclaims a root. Total: no precondition. A live root (initialized by Initialize, or created by
   --  New_Root_Command) is emptied and becomes not live and reclaimed: the command registry, the execution engine
   --  and the argument arena with its objects are released, and so are the built-in flags and the captured
   --  arguments of the built-in sub-commands the root allocated. The root never frees what the caller registered
   --  and owns (arguments of the legacy store, value and shortcut providers, translators, shell backends,
   --  constraint trees and handlers): it forgets them, and they stay valid. The process-wide state that
   --  references the root is detached: the current root, the translation seam the root installed (the seam of
   --  another root is kept) and the data of the root's last run. A root that is not live (declared, or already
   --  destroyed) is left as it is. A root created by New_Root_Command keeps the object the allocator gave it:
   --  the caller frees it. A reclaimed root can be initialized again; it never accepts a handle of its previous
   --  life.
   --
   --  @param Root The root destroyed
   procedure Destroy (Root : in out Root_Command)
   with Post => not Is_Live (Root) and then Is_Reclaimed (Root);

   ---------------------------------------------------------------------------
   --  Command Property Accessors
   ---------------------------------------------------------------------------

   --  Get the root command name
   function Get_Name (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   --  Get the root command short description
   function Get_Description (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   --  Get the root command long description (empty if not set) @relation(FUNC-HELP-011)
   function Get_Long_Description (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   --  Set the root command long description for detailed help output. @relation(FUNC-HELP-011)
   --  The long description is shown when the root command's own help is displayed.
   --  Multi-line descriptions are supported and line breaks are preserved.
   procedure Set_Long_Description (Root : Root_Command_Access; Long_Description : Aclida.UTF_8.UTF_8_String);

   --  Set the execution mode for the root command (FUNC-CMD-006,
   --  FUNC-CMD-007). @relation(FUNC-CMD-006) @relation(FUNC-CMD-007)
   --  This determines how arguments are resolved.
   --  See Command_Mode for details.
   --
   --  Mode_Topic is refused: the root command cannot be a topic (llr_1_cmd.65).
   --  The result is then an error naming the refusal, and the mode is unchanged.
   --  Set_Direct_Mode and Set_Hybrid_Mode cannot fail.
   --
   --  @return Success, or an error naming the refused mode.
   --  @relation(FUNC-CMD-006) @relation(FUNC-CMD-007)
   function Set_Mode
     (Root : Root_Command_Access; Mode : Aclida.CLI.Command.Command_Mode) return Aclida.CLI.Types.Validation_Result;

   --  Set direct mode for the root command (FUNC-CMD-006). @relation(FUNC-CMD-006)
   --  In direct mode, all positional arguments are treated as command arguments,
   --  not as potential subcommands. Use for simple commands like: ls dir1 dir2
   procedure Set_Direct_Mode (Root : Root_Command_Access);

   --  Set hybrid mode for the root command (FUNC-CMD-007). @relation(FUNC-CMD-007)
   --  In hybrid mode, subcommands are checked first, but if no match is found,
   --  the argument is treated as a positional argument.
   --  Supports both: git status (subcommand) and git ./path (argument)
   procedure Set_Hybrid_Mode (Root : Root_Command_Access);

   ---------------------------------------------------------------------------
   --  Unknown Parameter Mode (FUNC-PARSE-007) @relation(FUNC-PARSE-007)
   ---------------------------------------------------------------------------

   --  Set the unknown parameter handling mode for the root command.
   --  This mode is inherited by all subcommands unless overridden.
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Root The root command
   --  @param Mode The unknown parameter mode to use
   procedure Set_Unknown_Parameter_Mode
     (Root : Root_Command_Access; Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode);

   --  Get the unknown parameter handling mode for the root command.
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Root The root command
   --  @return The current unknown parameter mode
   function Get_Unknown_Parameter_Mode
     (Root : Root_Command_Access) return Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode;

   --  Override the unknown parameter mode for a specific subcommand.
   --  This overrides the root-level default for this command only.
   --  @relation(FUNC-PARSE-007)
   --
   --  @param Root The root command (provides registry access)
   --  @param Command_Id The command to override
   --  @param Mode The unknown parameter mode for this command
   procedure Set_Unknown_Parameter_Mode
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Mode       : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode);

   --  Collector mode: a surplus argument that the run collects as an
   --  unknown parameter prints a warning ("warning: unexpected argument
   --  'x'"); the exit code does not change.  On by default; this turns it
   --  on or off for the whole application.  @relation(FUNC-DIAG-013)
   procedure Set_Collected_Argument_Warning (Root : Root_Command_Access; Enabled : Boolean);

   --  The same for one command only; it overrides the application setting
   --  for that command.  @relation(FUNC-DIAG-013)
   procedure Set_Collected_Argument_Warning
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Enabled : Boolean);

   ---------------------------------------------------------------------------
   --  Command Infrastructure Accessors
   ---------------------------------------------------------------------------

   --  Get the command ID in the registry
   function Get_Command_Id (Root : Root_Command_Access) return Aclida.CLI.Command.Command_Id;

   --  True when the root's registry holds a root command.  Reads the registry
   --  in place; no copy of it is made (KI-037, ADR-0043 D4).
   --  @relation(FUNC-CMD-011)
   function Has_Root (Root : Root_Command_Access) return Boolean;

   --  Number of commands in the root's registry, the root included.
   --  Reads the registry in place (ADR-0043 D4).
   --  @relation(FUNC-CMD-011)
   function Command_Count (Root : Root_Command_Access) return Natural;

   ---------------------------------------------------------------------------
   --  Built-in reserve (KI-051, sub-lot BI)
   ---------------------------------------------------------------------------

   --  Run installs at most five built-in commands, every one a direct child of the root with its own handler: help
   --  and version (only on a root that declares a command of its own), completion and __complete (when the
   --  completion is enabled, the default), and the hidden __dump-registry.  Each of the three bounded counters
   --  (commands of the registry, direct children of the root, handlers of the engine) thus grows by at most
   --  this number during Run.  The application-facing admission preconditions leave these places free, so
   --  Run always finds room for its built-ins: with the default configuration an application may declare
   --  250 commands besides the root, 59 direct children of the root and 251 handlers.
   Builtin_Command_Reserve : constant := 5;

   --  What Register_Builtin_Shortcut_Command installs once per root: the "shortcut" command and its add, remove
   --  and list subcommands (four commands), one direct child of the root ("shortcut"), and three handlers
   --  (add, remove, list).
   Shortcut_Tree_Command_Count : constant := 4;
   Shortcut_Tree_Root_Children : constant := 1;
   Shortcut_Tree_Handler_Count : constant := 3;

   --  The places Run has still to take in each of the three counters: the number of built-in commands it has
   --  not installed yet, at most Builtin_Command_Reserve.  The reserve is consumed as the built-ins are
   --  installed (completion and __complete count together), so it frees up as Run installs them.  A built-in
   --  Run never installs on this root (help and version on a root with no command of its own, completion when
   --  disabled) keeps its place reserved.
   function Remaining_Builtin_Reserve (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Remaining_Builtin_Reserve'Result <= Builtin_Command_Reserve;

   --  True when Register_Builtin_Shortcut_Command can install its tree on Root, after the places reserved for
   --  Run: the tree is already installed (a new call only replaces the provider), or the registry, the direct
   --  children of the root and the handlers hold room for the four commands, the one child and the three
   --  handlers on top of Remaining_Builtin_Reserve.
   --
   --  **Preconditions:**
   --  * Root is live (Is_Live): a declared or destroyed root holds no registry to count.
   function Has_Shortcut_Command_Capacity (Root : Root_Command) return Boolean
   with Pre => Is_Live (Root);

   --  Access-based overload of Has_Shortcut_Command_Capacity: the same answer for Root.all.
   --
   --  **Preconditions:**
   --  * Root is not null and designates a live root.
   function Has_Shortcut_Command_Capacity (Root : Root_Command_Access) return Boolean
   with Pre => Root /= null and then Is_Live (Root.all);

   --  Compile-time check of the configuration: the built-ins need at least these minima (the help definition
   --  and --install of completion take two option definitions of a command; completion declares five examples).
   pragma
     Compile_Time_Error
       (Aclida.CLI.Command.Max_Commands < Builtin_Command_Reserve + Shortcut_Tree_Command_Count + 1,
        "Max_Commands must be at least Builtin_Command_Reserve + Shortcut_Tree_Command_Count + 1");
   pragma
     Compile_Time_Error
       (Aclida.CLI.Command.Max_Subcommands < Builtin_Command_Reserve + Shortcut_Tree_Root_Children + 1,
        "Max_Subcommands must be at least Builtin_Command_Reserve + Shortcut_Tree_Root_Children + 1");
   pragma
     Compile_Time_Error
       (Aclida.CLI.Execution.Max_Handlers < Builtin_Command_Reserve + Shortcut_Tree_Handler_Count + 1,
        "Max_Handlers must be at least Builtin_Command_Reserve + Shortcut_Tree_Handler_Count + 1");
   pragma
     Compile_Time_Error
       (Aclida.CLI.Help.Max_Examples < 5, "Max_Examples must be at least 5 (the completion built-in declares five)");
   pragma
     Compile_Time_Error
       (Aclida.CLI.Parsing.Parser.Max_Options < 2,
        "Max_Options must be at least 2 (the help definition and --install of completion)");

   --  Get one command of the root's registry by its Id.  Id must name a
   --  command of the registry (Natural (Id) <= Command_Count (Root)), the
   --  same precondition as Aclida.CLI.Command.Get_Command.  Only the one
   --  command is returned; the registry is never copied (KI-037, ADR-0043 D4).
   --  @relation(FUNC-CMD-011)
   function Get_Command
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Aclida.CLI.Command.Command
   with Pre => Natural (Id) <= Command_Count (Root);

   --  True when Command_Id names a declared topic (Mode_Topic).  Reads the
   --  registry in place: a copy of the registry in a precondition would be a
   --  registry-sized stack temporary (the overflow it caused is historical,
   --  KI-037; the heap rule for registries still applies).
   --  @relation(REQ-TOPIC-003)
   function Is_Topic_Command (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Boolean;

   ---------------------------------------------------------------------------
   --  Hook Registration (FUNC-HOOK-001..007)
   --
   --  These procedures expose the internal Execution_Engine's hook vector
   --  so applications can register global or per-command hooks directly
   --  on the Root_Command without managing a separate engine.
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   ---------------------------------------------------------------------------

   --  Register a global hook on the root command's engine.
   --  The hook fires for all commands at the given named point.
   --
   --  @param Root       The root command (provides engine access)
   --  @param Hook_Point The named lifecycle point
   --  @param Hook       The hook procedure to register
   --  @param Priority   Execution priority (lower = first, default 100)
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-006) @relation(FUNC-HOOK-007)
   procedure Register_Global_Hook
     (Root       : Root_Command_Access;
      Hook_Point : Aclida.CLI.Hooks.Hook_Point_Name;
      Hook       : Aclida.CLI.Hooks.Hook_Procedure;
      Priority   : Natural := 100)
   with
     Pre =>
       Hook /= null
       and then Get_Hook_Count (Root, Hook_Point) < Aclida.CLI.Hooks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Root) < Aclida.CLI.Hooks.Max_Total_Hooks;

   --  Register a per-command hook on the root command's engine.
   --  The hook fires only when the specified command is resolved.
   --
   --  @param Root       The root command (provides engine access)
   --  @param Hook_Point The named lifecycle point
   --  @param Hook       The hook procedure to register
   --  @param Command_Id The target command
   --  @param Priority   Execution priority (lower = first, default 100)
   --  @relation(FUNC-HOOK-003) @relation(FUNC-HOOK-007)
   procedure Register_Hook
     (Root       : Root_Command_Access;
      Hook_Point : Aclida.CLI.Hooks.Hook_Point_Name;
      Hook       : Aclida.CLI.Hooks.Hook_Procedure;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Priority   : Natural := 100)
   with
     Pre =>
       Hook /= null
       and then Get_Hook_Count (Root, Hook_Point) < Aclida.CLI.Hooks.Max_Hooks_Per_Point
       and then Total_Hook_Count (Root) < Aclida.CLI.Hooks.Max_Total_Hooks;

   --  Return the number of hooks registered at the given named point
   --  on the root command's engine (both global and per-command).
   --  @relation(FUNC-HOOK-007)
   function Get_Hook_Count (Root : Root_Command_Access; Hook_Point : Aclida.CLI.Hooks.Hook_Point_Name) return Natural;

   --  Return the total number of hooks registered on the root command's
   --  engine across every named point (both global and per-command).
   --  @relation(FUNC-HOOK-007)
   function Total_Hook_Count (Root : Root_Command_Access) return Natural;

   ---------------------------------------------------------------------------
   --  Value Provider Registration  @relation(FUNC-SHELL-003-B)
   ---------------------------------------------------------------------------

   --  The number of value providers a root command accepts.
   Max_Value_Providers : constant := Aclida.CLI.Command.Serialization.Max_Dump_Value_Providers;

   --  The number of value providers registered on Root, at most Max_Value_Providers.
   function Value_Provider_Count (Root : Root_Command) return Natural
   with Post => Value_Provider_Count'Result <= Max_Value_Providers;

   function Value_Provider_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Value_Provider_Count'Result <= Max_Value_Providers;

   --  Register a Value_Provider on the root command.
   --
   --  Registered providers populate the Configuration_Provider slot
   --  (position 3) of the value-source precedence chain and are consulted in
   --  registration order: the first provider registered is the first
   --  consulted, and the first provider that returns Found wins.  This order
   --  is stable and deterministic.
   --
   --  The framework holds only a non-owning reference: the caller retains
   --  ownership of the provider instance and is responsible for its lifetime.
   --  The framework never copies, frees, or assumes ownership of a registered
   --  provider.
   --
   --  **Accessibility:** because the framework stores the access value, the
   --  provider instance MUST outlive the root command and have a compatible
   --  accessibility level.  Declare the provider at library level (e.g. in a
   --  package, following the captured-handle pattern of ADR-0015) or allocate
   --  it on the heap.  The canonical idiom is:
   --
   --     Provider : constant Value_Provider_Access := new My_Provider'(...);
   --     Register_Value_Provider (Root, Provider);
   --
   --  Passing 'Access of a local (stack) provider object will fail an
   --  accessibility check at run time.
   --
   --  Non-null is guaranteed by the Value_Provider_Access subtype, so no
   --  precondition is required.
   --
   --  @param Root     The root command receiving the provider.
   --  @param Provider The provider to register.
   --  @relation(FUNC-SHELL-003-B)
   procedure Register_Value_Provider
     (Root : in out Root_Command; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access)
   with
     Pre  => Value_Provider_Count (Root) < Max_Value_Providers,
     Post => Value_Provider_Count (Root) = Value_Provider_Count (Root)'Old + 1;

   --  Access-based overload, consistent with the rest of the Root_Command API
   --  (most operations take a Root_Command_Access).  Behaves identically to the
   --  in-out form.
   --
   --  Non-null on Provider is guaranteed by the Value_Provider_Access subtype.
   --
   --  **Preconditions:**
   --    - Root /= null
   --    - Value_Provider_Count (Root) < Max_Value_Providers
   --
   --  @param Root     Access to the root command receiving the provider.
   --  @param Provider The provider to register.
   --  @relation(FUNC-SHELL-003-B)
   procedure Register_Value_Provider
     (Root : Root_Command_Access; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access)
   with
     Pre  => Root /= null and then Value_Provider_Count (Root) < Max_Value_Providers,
     Post => Value_Provider_Count (Root) = Value_Provider_Count (Root)'Old + 1;

   ---------------------------------------------------------------------------
   --  Shell Backend Registration (llr_20_shell.39 - .48)
   ---------------------------------------------------------------------------

   --  Register a caller-owned shell backend on the root command.
   --
   --  The backend is appended to the root's registry, preserving registration
   --  order; the framework holds only a non-owning access value and the
   --  caller retains ownership (ADR-0015, ADR-0037).  Registration is
   --  restricted to application setup time: a call after the first Run
   --  returns a failure.  A canonical name or alias that collides,
   --  case-insensitively, with a registered backend also returns a failure
   --  naming the colliding value and leaves the registry unchanged.
   --
   --  There is no removal or replacement operation (llr_20_shell.40).
   --
   --  @param Root    The root command receiving the backend.
   --  @param Backend The caller-owned backend to register.
   --  @param Result  Output: success, or failure naming the collision/sealing.
   --  @relation(FUNC-SHELL-009)
   procedure Register_Shell_Backend
     (Root    : in out Root_Command;
      Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access;
      Result  : out Aclida.CLI.Completion.Shells.Registry.Result_Type);

   --  Access-based overload, consistent with the rest of the Root_Command API.
   --  Behaves identically to the in-out form.
   --
   --  **Preconditions:**
   --    - Root /= null
   --
   --  @param Root    Access to the root command receiving the backend.
   --  @param Backend The caller-owned backend to register.
   --  @return Success, or failure naming the collision/sealing.
   --  @relation(FUNC-SHELL-009)
   function Register_Shell_Backend
     (Root : Root_Command_Access; Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access)
      return Aclida.CLI.Completion.Shells.Registry.Result_Type
   with Pre => Root /= null;

   --  Return the number of shell backends registered on the root command
   --  (the four built-ins plus any application registrations).
   --
   --  @param Root Access to the root command.
   --  @return The registry length.
   --  @relation(FUNC-SHELL-009)
   function Shell_Backend_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null;

   --  Return the Index-th registered shell backend, in registration order
   --  (1-based; the built-ins come first in their fixed order).
   --
   --  **Preconditions:**
   --    - Root /= null
   --    - Index <= Shell_Backend_Count (Root)
   --
   --  @param Root  Access to the root command.
   --  @param Index The 1-based registration position.
   --  @return The backend at Index.
   --  @relation(FUNC-SHELL-009)
   function Shell_Backend_At
     (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access
   with Pre => Root /= null and then Index <= Shell_Backend_Count (Root);

   --  Shortcut Provider Registration  @relation(FUNC-SHELL-011)

   --  The number of shortcut providers a root command accepts.
   Max_Shortcut_Providers : constant := Aclida.CLI.Command.Serialization.Max_Dump_Shortcut_Providers;

   --  The number of shortcut providers registered on Root, at most Max_Shortcut_Providers.
   function Shortcut_Provider_Count (Root : Root_Command) return Natural
   with Post => Shortcut_Provider_Count'Result <= Max_Shortcut_Providers;

   function Shortcut_Provider_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Shortcut_Provider_Count'Result <= Max_Shortcut_Providers;

   --  Enable single-token argv shortcut expansion on this root command.
   --  Idempotent: repeat calls are no-ops.  Zero cost when disabled.
   --  @relation(FUNC-SHELL-011-A)
   procedure Enable_Shortcuts (Self : in out Root_Command);

   --  Access-based overload of Enable_Shortcuts.  @relation(FUNC-SHELL-011-A)
   procedure Enable_Shortcuts (Root : Root_Command_Access)
   with Pre => Root /= null;

   --  Return True if shortcut expansion is enabled on this root command.
   --  @relation(FUNC-SHELL-011-A)
   function Are_Shortcuts_Enabled (Root : Root_Command_Access) return Boolean
   with Pre => Root /= null;

   --  Register a shortcut provider on the root command.
   --
   --  Performs a collision walk: every token returned by Provider.List is
   --  checked against existing subcommand names.  On any collision Result is
   --  set to Failure and the provider is NOT registered (fail-fast, no
   --  partial state).  On success the provider is appended to the
   --  consultation chain (first-registered, first-consulted).
   --
   --  Non-null on Provider is guaranteed by Shortcut_Provider_Access.
   --
   --  Outcome (human decision 2026-11-06, errors as values): Ok, or
   --  Callback_Raised when the provider, or a provider already registered,
   --  raised while its tokens or its name were read. The provider is then not
   --  registered, Result is a failure naming the raise, and no exception
   --  leaves the procedure (ADR-0042 layer 7, llr_20_shell.59).
   --  @relation(FUNC-SHELL-011-B)
   procedure Register_Shortcut_Provider
     (Self     : in out Root_Command;
      Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
      Result   : out Aclida.CLI.Shortcuts.Result_Type;
      Outcome  : out Aclida.CLI.Callback_Outcome.Outcome)
   with
     Pre  => Shortcut_Provider_Count (Self) < Max_Shortcut_Providers,
     Post =>
       Shortcut_Provider_Count (Self)
       = Shortcut_Provider_Count (Self)'Old + Boolean'Pos (Aclida.CLI.Shortcuts.Is_Success (Result));

   --  Access-based overload of Register_Shortcut_Provider.
   --  @relation(FUNC-SHELL-011-B)
   procedure Register_Shortcut_Provider
     (Root     : Root_Command_Access;
      Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
      Result   : out Aclida.CLI.Shortcuts.Result_Type;
      Outcome  : out Aclida.CLI.Callback_Outcome.Outcome)
   with
     Pre  => Root /= null and then Shortcut_Provider_Count (Root) < Max_Shortcut_Providers,
     Post =>
       Shortcut_Provider_Count (Root)
       = Shortcut_Provider_Count (Root)'Old + Boolean'Pos (Aclida.CLI.Shortcuts.Is_Success (Result));

   --  Wire the built-in "shortcut" subcommand tree onto Root.
   --  Provider is the write destination for "shortcut add" and
   --  "shortcut remove"; "shortcut list" reads all registered providers.
   --  Applications must call this explicitly — no auto-registration.
   --
   --  **Preconditions:**
   --  * Root is live (Is_Live) and has the capacity (Has_Shortcut_Command_Capacity).
   --  @relation(FUNC-SHELL-011-F)
   procedure Register_Builtin_Shortcut_Command
     (Root : in out Root_Command; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access)
   with Pre => Is_Live (Root) and then Has_Shortcut_Command_Capacity (Root);

   --  Access-based overload of Register_Builtin_Shortcut_Command.  The tree needs room besides the places
   --  reserved for Run (Has_Shortcut_Command_Capacity); a new call on a root that already holds the tree only
   --  replaces the provider.
   --
   --  **Preconditions:**
   --  * Root is not null, designates a live root (Is_Live) and has the capacity (Has_Shortcut_Command_Capacity).
   --  @relation(FUNC-SHELL-011-F)
   procedure Register_Builtin_Shortcut_Command
     (Root : Root_Command_Access; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access)
   with Pre => Root /= null and then Is_Live (Root.all) and then Has_Shortcut_Command_Capacity (Root);

   --  Add or replace a shortcut mapping on Provider, checking Token first
   --  against this root command and the providers registered on it
   --  (llr_20_shell.97, llr_20_shell.23).  The checks run before any mutation
   --  of Provider and before any save of a file-backed provider.
   --
   --  Refused (Result is a failure; Provider is unchanged; Provider.Add is not
   --  called), in this order, the first that applies being the one reported:
   --    * Provider holds Max_Shortcut_Entries pairs and not Token: the failure is
   --      "the shortcut provider is full", even when Token also collides below.
   --    * Token equals the name or an alias of a sub-command of Self, hidden
   --      sub-commands included.  The failure message has the shape of tech
   --      spec command-shortcuts.md section 8.3:
   --      "shortcut '<token>' shadows existing subcommand '<subcommand>'
   --      (provider '<provider name>')".  For an alias, <subcommand> is the
   --      sub-command that owns the alias.
   --    * Token is listed by another provider registered on Self (Provider
   --      itself is not counted).  The failure message has the provider-token
   --      shape of section 8.3 (no sub-command is involved):
   --      "shortcut token '<token>' already registered by provider
   --      '<Holder.Name>' (adding to provider '<Provider.Name>')".
   --
   --  Accepted: Result is the result of Provider.Add, a replacement of an entry
   --  of Provider included.  An empty Token or an empty Expansion is refused by
   --  Provider.Add.  An exception raised by Provider.Add is a failure Result
   --  carrying the raise (ADR-0042 layer 7, llr_20_shell.55); so is an exception
   --  raised by any other call of a provider (Name, List, Shortcut_Count).  Nothing
   --  leaves the procedure.
   --
   --  Register_Shortcut_Provider checks the seeds of a provider; this operation
   --  checks every later addition.  Provider.Add itself performs no collision
   --  check.
   procedure Add_Shortcut
     (Self      : in out Root_Command;
      Provider  : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Aclida.CLI.Shortcuts.Token_Vector;
      Result    : out Aclida.CLI.Shortcuts.Result_Type);

   --  Access-based overload of Add_Shortcut.  See above.
   procedure Add_Shortcut
     (Root      : not null Root_Command_Access;
      Provider  : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
      Token     : Aclida.UTF_8.UTF_8_String;
      Expansion : Aclida.CLI.Shortcuts.Token_Vector;
      Result    : out Aclida.CLI.Shortcuts.Result_Type);

   --  What Bind_Shortcuts returns: the argv and what the expansion recorded.
   type Shortcut_Binding (Capacity : Aclida.Containers.String_Vectors.Capacity_Range) is private;

   --  Expand Argv (1) through the registered shortcut providers.
   --
   --  When shortcut expansion is disabled (Are_Shortcuts_Enabled is False),
   --  when Argv is empty, or when the first token is "--", the returned
   --  vector is a plain copy of Argv.  Otherwise walks the providers in
   --  registration order; the first Found result wins.  The winning
   --  expansion tokens replace Argv (1), followed by the untouched
   --  Argv (2 .. Length).  A Failed provider is aggregated into
   --  Validation_Errors and the walk continues to the next provider
   --  (matching the Bind_Config_Providers precedent).  Single-pass --
   --  expanded tokens are NOT re-expanded, matching git-alias semantics.
   --
   --  On a successful expansion, Expanded_Of is True, Original_Token_Of
   --  records the pre-expansion Argv (1), and Provider_Name_Of records the
   --  winning provider's Name.  Downstream error paths thread these
   --  through to build the FUNC-SHELL-011-G expansion trace ("expanded
   --  from shortcut X provided by Y").
   --
   --  @param Root_Cmd          Root command carrying the provider vector.
   --  @param Argv              Input argv; index 1 is the first user token.
   --  @param Validation_Errors Aggregate for provider failures.
   --  @return                  The binding: rewritten (or copied) argv and what the
   --                           expansion recorded, read through the *_Of functions.
   --
   --  Outcome_Of (human decision 2026-11-06, errors as values): Ok, or
   --  Callback_Raised when a provider raised while its Lookup or Name was
   --  called. The argv is then returned unexpanded, and no exception leaves
   --  the function (ADR-0042 layer 7, llr_20_shell.58).
   --
   --  @relation(FUNC-SHELL-011-C) @relation(FUNC-SHELL-011-G)
   function Bind_Shortcuts
     (Root_Cmd          : Root_Command_Access;
      Argv              : Aclida.Containers.String_Vectors.Vector;
      Validation_Errors : in out Aclida.CLI.Validation.Aggregate_Result) return Shortcut_Binding
   with Pre => Root_Cmd /= null;

   --  The rewritten (or copied) argv of a binding.
   function Arguments_Of (Binding : Shortcut_Binding) return Aclida.Containers.String_Vectors.Vector;

   --  True iff an expansion was applied.
   function Expanded_Of (Binding : Shortcut_Binding) return Boolean;

   --  The pre-expansion Argv (1); empty when no expansion was applied.
   function Original_Token_Of (Binding : Shortcut_Binding) return Aclida.UTF_8.UTF_8_String;

   --  The winning provider's diagnostic Name; empty when no expansion was applied.
   function Provider_Name_Of (Binding : Shortcut_Binding) return Aclida.UTF_8.UTF_8_String;

   --  Ok, or Callback_Raised when a provider raised.
   function Outcome_Of (Binding : Shortcut_Binding) return Aclida.CLI.Callback_Outcome.Outcome;

   --  True when Command_Id names a command of Root's registry (the root or
   --  an Id returned by Add_Subcommand).  Declared here because the
   --  built-in flag-spelling queries below use it in their preconditions.
   --  @relation(FUNC-ENV-014)
   function Is_Registered_Command
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Boolean;

   ---------------------------------------------------------------------------
   --  Built-in Flag Accessors
   ---------------------------------------------------------------------------

   --  Get the built-in help flag.
   --
   --  The returned handle is created on the first Run and is
   --  borrowed from the root: Get_Help_Flag returns the same access value
   --  before and after any spelling change until the next Destroy of this
   --  root, and the object is never replaced.  Destroy frees the object: the
   --  handle is invalid from that call, and the caller must not keep it.
   --  Its own short name is the framework default 'h'; the
   --  effective per-command short spelling (which may be long-only) is
   --  obtained from Builtin_Help_Short_Name and is what the parser, the help
   --  rows, the usage line and the IR use.
   function Get_Help_Flag (Root : Root_Command_Access) return Aclida.CLI.Arguments.Flag_Access;

   --  Get the built-in version flag.  Same lifetime contract as
   --  Get_Help_Flag: the handle is borrowed, stable until the next Destroy of
   --  the root (which frees the object and invalidates it) and never replaced, and
   --  its own short name stays the framework default 'V'; the effective
   --  root-only spelling (which may be long-only) is obtained from
   --  Builtin_Version_Short_Name.
   function Get_Version_Flag (Root : Root_Command_Access) return Aclida.CLI.Arguments.Flag_Access;

   --  Short name of the built-in help flag for the command Command_Id after
   --  conflict resolution: 'h', or No_Short (long-only) when a declaration visible at that
   --  command's level already takes -h (the command's own declaration, or an
   --  inheritable one on an ancestor; llr_8_parse.39/.41).  A child's
   --  declaration never changes an ancestor's spelling.  Same rule as the
   --  run-time setup, usable before Run (help generation).
   --  @relation(FUNC-HELP-017) @relation(FUNC-PARSE-027)
   function Builtin_Help_Short_Name
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id)
      return Aclida.CLI.Short_Names.Optional_Short_Name
   with Pre => Root /= null and then Is_Registered_Command (Root, Command_Id);

   --  Short name of the root-only built-in version flag after conflict
   --  resolution: 'V', or No_Short (long-only) when a
   --  declaration visible at the root level takes -V.
   --  @relation(FUNC-HELP-017) @relation(FUNC-PARSE-027)
   function Builtin_Version_Short_Name (Root : Root_Command_Access) return Aclida.CLI.Short_Names.Optional_Short_Name
   with Pre => Root /= null;

   --  Long name of the built-in help flag: the long name of the flag object
   --  once the built-in flags exist (after Run starts); before that, the
   --  long name Setup_Builtin_Flags will create it with.  The help builder
   --  displays only this name (llr_19_config.11).
   --
   --  @param Root The root command
   --  @return The built-in help flag's long name
   function Builtin_Help_Long_Name (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String
   with Pre => Root /= null;

   --  Long name of the built-in version flag: same contract as
   --  Builtin_Help_Long_Name (llr_19_config.11).
   --
   --  @param Root The root command
   --  @return The built-in version flag's long name
   function Builtin_Version_Long_Name (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String
   with Pre => Root /= null;

   ---------------------------------------------------------------------------
   --  Declaration Checks (FUNC-PARSE-028)
   ---------------------------------------------------------------------------

   use type Aclida.CLI.Arguments.Flag_Access;

   --  Maximum number of options, flags and positional arguments an
   --  application registers on one root, over the whole command tree.  The
   --  framework's own built-in declarations are kept apart and never count
   --  against it.
   --  @relation(FUNC-PARSE-028)
   MAX_DECLARATIONS : constant := 64;

   --  True when one more Add_Argument / Add_Flag / Add_Option call fits
   --  (fewer than MAX_DECLARATIONS application declarations so far).
   --  @relation(FUNC-PARSE-028)
   function Has_Declaration_Capacity (Root : Root_Command_Access) return Boolean;

   --  True when Arg, an option or a flag, shares a long name or a short name
   --  with an option or flag already registered on the command Command_Id,
   --  whatever their token shapes: one command cannot read one spelling two
   --  ways.  Declarations of one spelling on different commands are
   --  accepted; the classification by level picks the nearest visible one
   --  (FUNC-PARSE-027/028, amended, KI-024).  False for a positional.
   --  @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-027)
   function Has_Conflicting_Declaration
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Arg        : Aclida.CLI.Arguments.Argument_Access) return Boolean;

   --  Same check on the root command.
   --  @relation(FUNC-PARSE-028)
   function Has_Conflicting_Declaration
     (Root : Root_Command_Access; Arg : Aclida.CLI.Arguments.Argument_Access) return Boolean;

   --  True when a positional argument named like Arg is already registered on
   --  the command Command_Id (the name identifies a positional in help, the
   --  Command IR and diagnostics).  False when Arg is not a positional.
   --  @relation(FUNC-PARSE-028)
   function Has_Duplicate_Argument
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Arg        : Aclida.CLI.Arguments.Argument_Access) return Boolean;

   --  Same check on the root command.
   --  @relation(FUNC-PARSE-028)
   function Has_Duplicate_Argument
     (Root : Root_Command_Access; Arg : Aclida.CLI.Arguments.Argument_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Argument, Flag, and Option Management
   ---------------------------------------------------------------------------

   --  Add a positional argument to the root command.
   --  The argument will appear in usage/help output and be bound from
   --  positional tokens in declaration order.
   --
   --  @param Root The root command
   --  @param Arg The positional argument to add (from a package-specific
   --    Create_Argument constructor)
   procedure Add_Argument (Root : Root_Command_Access; Arg : Aclida.CLI.Arguments.Argument_Access)
   with Pre => Has_Declaration_Capacity (Root) and then not Has_Duplicate_Argument (Root, Arg);
   --  @relation(FUNC-PARSE-028)

   --  Add a custom flag to the root command.
   --  The flag will appear in help output; the handler reads it through the
   --  captured handle (Arguments.Get_Flag (Flag), ADR-0015).
   --
   --  @param Root The root command
   --  @param Flag The flag to add (from Arguments.New_Flag)
   procedure Add_Flag (Root : Root_Command_Access; Flag : Aclida.CLI.Arguments.Flag_Access)
   with
     Pre =>
       Flag /= null
       and then Has_Declaration_Capacity (Root)
       and then not Has_Conflicting_Declaration (Root, Aclida.CLI.Arguments.To_Argument_Access (Flag));
   --  @relation(FUNC-PARSE-028)

   --  Add a custom option to the root command.
   --  The option will appear in help output; the handler reads it through
   --  the captured handle (the typed package's Get_Value, ADR-0015).
   --
   --  @param Root The root command
   --  The declared value surface must be consistent
   --  (Has_Consistent_Value_Surface): Set_Arity / Set_Required stay public
   --  and can break a factory-checked declaration afterwards (ADR-0031).
   --
   --  @param Opt The option to add (from a package-specific Create_Option
   --    or Create_Optional_Value_Option constructor)
   procedure Add_Option (Root : Root_Command_Access; Opt : Aclida.CLI.Arguments.Argument_Access)
   with
     Pre =>
       Has_Declaration_Capacity (Root)
       and then not Has_Conflicting_Declaration (Root, Opt)
       and then (Aclida.CLI.Arguments.Has_Consistent_Value_Surface (Opt)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Option: the option breaks a delimiter, implicit value or default hint rule"
                             & " (keep the arity and Required given to the factory;"
                             & " avoid a later Set_Arity or Set_Required)");
   --  @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029) @relation(FUNC-HELP-020)

   ---------------------------------------------------------------------------
   --  Per-Command Argument, Flag, and Option Registration (FUNC-PARSE-005)
   --  @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Add a positional argument to a specific command in the hierarchy.
   --  The argument will appear in that command's usage/help output and be
   --  bound from positional tokens in declaration order.
   --  The three per-command Add_* require Command_Id to be a command of Root
   --  (Is_Registered_Command): the declaration is made on the command object
   --  Add_Subcommand returned, as in clap and cobra (human 2026-11-24).
   --  @relation(FUNC-PARSE-002) @relation(FUNC-PARSE-005)
   --
   --  @param Root The root command
   --  @param Command_Id The command to register the argument on
   --  @param Arg The positional argument to add
   procedure Add_Argument
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Arg        : Aclida.CLI.Arguments.Argument_Access)
   with
     Pre =>
       (Is_Registered_Command (Root, Command_Id)
        or else raise Ada.Assertions.Assertion_Error
                  with
                    "Add_Argument: command"
                    & Aclida.CLI.Command.Command_Id'Image (Command_Id)
                    & " is not a command of the root (use the ID Add_Subcommand returned)")
       and then Has_Declaration_Capacity (Root)
       and then not Has_Duplicate_Argument (Root, Command_Id, Arg);
   --  @relation(FUNC-PARSE-028)

   --  Add a flag to a specific command in the hierarchy.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Root The root command
   --  @param Command_Id The command to register the flag on
   --  @param Flag The flag to add
   procedure Add_Flag
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Flag : Aclida.CLI.Arguments.Flag_Access)
   with
     Pre =>
       Flag /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Flag: command"
                             & Aclida.CLI.Command.Command_Id'Image (Command_Id)
                             & " is not a command of the root (use the ID Add_Subcommand returned)")
       and then Has_Declaration_Capacity (Root)
       and then not Has_Conflicting_Declaration (Root, Command_Id, Aclida.CLI.Arguments.To_Argument_Access (Flag));
   --  @relation(FUNC-PARSE-028)

   --  Add an option to a specific command in the hierarchy.
   --  Accepts any Argument_Access, including typed constrained options
   --  from generic packages (Integers, Enumerations, Floats, etc.).
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Root The root command
   --  @param Command_Id The command to register the option on
   --  The declared value surface must be consistent
   --  (Has_Consistent_Value_Surface, ADR-0031).
   --
   --  @param Opt The option to add
   procedure Add_Option
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Opt        : Aclida.CLI.Arguments.Argument_Access)
   with
     Pre =>
       (Is_Registered_Command (Root, Command_Id)
        or else raise Ada.Assertions.Assertion_Error
                  with
                    "Add_Option: command"
                    & Aclida.CLI.Command.Command_Id'Image (Command_Id)
                    & " is not a command of the root (use the ID Add_Subcommand returned)")
       and then Has_Declaration_Capacity (Root)
       and then not Has_Conflicting_Declaration (Root, Command_Id, Opt)
       and then (Aclida.CLI.Arguments.Has_Consistent_Value_Surface (Opt)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Option: the option breaks a delimiter, implicit value or default hint rule"
                             & " (keep the arity and Required given to the factory;"
                             & " avoid a later Set_Arity or Set_Required)");
   --  @relation(FUNC-PARSE-028) @relation(FUNC-PARSE-015) @relation(FUNC-PARSE-029) @relation(FUNC-HELP-020)

   ---------------------------------------------------------------------------
   --  Standalone Environment Variable Registration  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Scope of a standalone entity (FUNC-ENV-014, ADR-0032): the command it
   --  is declared on and, when Inheritable (the default), every descendant
   --  of that command -- the inheritable-option rule (FUNC-PARSE-027).  An
   --  entity declared on the root with Inheritable => True is global.  Out
   --  of its scope an entity is not read, not defaulted, not reported and
   --  not listed in the help.

   --  True when a standalone entity already registered reads the same
   --  variable name as Var (Get_Env_Name, exact match) and its scope
   --  overlaps the scope Var would get on Command_Id with Inheritable: one
   --  command cannot read one variable through two entities.  Same names
   --  on commands whose scopes are disjoint (siblings, or a non-inheritable
   --  ancestor) are accepted.  False when Command_Id is not registered.
   --  @relation(FUNC-ENV-014)
   function Has_Conflicting_Environment_Variable
     (Root        : Root_Command_Access;
      Command_Id  : Aclida.CLI.Command.Command_Id;
      Var         : Aclida.CLI.Arguments.Argument_Access;
      Inheritable : Boolean := True) return Boolean;

   --  Same check on the root command.
   --  @relation(FUNC-ENV-014)
   function Has_Conflicting_Environment_Variable
     (Root : Root_Command_Access; Var : Aclida.CLI.Arguments.Argument_Access; Inheritable : Boolean := True)
      return Boolean;

   --  The number of standalone environment variable entities a root command accepts.
   Max_Environment_Variables : constant := Aclida.CLI.Command.Serialization.Max_Dump_Environment_Entities;

   --  Returns the number of registered standalone env entities, at most Max_Environment_Variables.
   --  @relation(FUNC-ENV-013)
   function Get_Env_Entity_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Get_Env_Entity_Count'Result <= Max_Environment_Variables;

   --  Register a standalone typed environment variable entity on the root command.
   --
   --  Var must be of type Environment_Variable'Class (returned by a
   --  Create_Environment_Variable factory).  Entities are stored in declaration
   --  order; the binding phase iterates them after CLI token binding
   --  (FUNC-ENV-013) and the help builder routes them to
   --  Section_Environment_Variables (FUNC-ENV-010).  With the default
   --  Inheritable => True the entity is global (every command); False
   --  restricts it to the root command itself (FUNC-ENV-014).
   --
   --  @param Root        The root command
   --  @param Var         Environment_Variable entity from a typed factory
   --  @param Inheritable False to keep the entity off the sub-commands
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-013) @relation(FUNC-ENV-014)
   procedure Add_Environment_Variable
     (Root : Root_Command_Access; Var : Aclida.CLI.Arguments.Argument_Access; Inheritable : Boolean := True)
   with
     Pre  =>
       Root /= null
       and then Get_Env_Entity_Count (Root) < Max_Environment_Variables
       and then (not Has_Conflicting_Environment_Variable (Root, Var, Inheritable)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Environment_Variable: another standalone entity reads this variable in an"
                             & " overlapping scope (give it another name, or declare the two on disjoint commands)"),
     Post => Get_Env_Entity_Count (Root) = Get_Env_Entity_Count (Root)'Old + 1;

   --  Register a standalone typed environment variable entity on the command
   --  Command_Id (the root or an Id returned by Add_Subcommand).  Its scope
   --  is that command and, when Inheritable (default), all its descendants;
   --  Inheritable => False restricts it to Command_Id itself, mirroring an
   --  option declared with Inheritable => False (FUNC-ENV-014, ADR-0032).
   --
   --  @param Root        The root command
   --  @param Command_Id  The declaring command
   --  @param Var         Environment_Variable entity from a typed factory
   --  @param Inheritable False to keep the entity off the descendants
   --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-014)
   procedure Add_Environment_Variable
     (Root        : Root_Command_Access;
      Command_Id  : Aclida.CLI.Command.Command_Id;
      Var         : Aclida.CLI.Arguments.Argument_Access;
      Inheritable : Boolean := True)
   with
     Pre  =>
       Root /= null
       and then Get_Env_Entity_Count (Root) < Max_Environment_Variables
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Environment_Variable: unknown Command_Id (use the root or an Id returned by"
                             & " Add_Subcommand)")
       and then (not Has_Conflicting_Environment_Variable (Root, Command_Id, Var, Inheritable)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Environment_Variable: another standalone entity reads this variable in an"
                             & " overlapping scope (give it another name, or declare the two on disjoint commands)"),
     Post => Get_Env_Entity_Count (Root) = Get_Env_Entity_Count (Root)'Old + 1;

   --  Returns the Nth registered standalone env entity (1-based, declaration order).
   --  Caller must ensure Index <= Get_Env_Entity_Count.
   --  @relation(FUNC-ENV-013)
   function Get_Env_Entity (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Arguments.Argument_Access
   with Pre => Index <= Get_Env_Entity_Count (Root);

   --  Declaring command of the Nth standalone entity (the root for the
   --  root-level Add_Environment_Variable).
   --  @relation(FUNC-ENV-014)
   function Get_Env_Entity_Owner (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Command.Command_Id
   with Pre => Index <= Get_Env_Entity_Count (Root);

   --  True when the Nth standalone entity reaches the descendants of its
   --  declaring command (Inheritable given to Add_Environment_Variable).
   --  @relation(FUNC-ENV-014)
   function Is_Env_Entity_Inheritable (Root : Root_Command_Access; Index : Positive) return Boolean
   with Pre => Index <= Get_Env_Entity_Count (Root);

   --  True when the Nth standalone entity is in scope on Command_Id: its
   --  declaring command is Command_Id, or an ancestor of Command_Id and the
   --  entity is inheritable.  False for a Command_Id that is not registered.
   --  @relation(FUNC-ENV-014)
   function Is_Env_Entity_In_Scope
     (Root : Root_Command_Access; Index : Positive; Command_Id : Aclida.CLI.Command.Command_Id) return Boolean
   with Pre => Index <= Get_Env_Entity_Count (Root);

   ---------------------------------------------------------------------------
   --  Custom Argument Iteration (for Help Builder)
   ---------------------------------------------------------------------------

   --  Return the number of custom args (options/flags) registered under
   --  the given command.  Counts only entries whose Command_Id matches.
   --  @relation(FUNC-HELP-001)
   function Get_Custom_Arg_Count
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Natural;

   --  Return the Nth custom arg for the given command (1-based, visible
   --  and hidden included).  Caller must ensure Index <= Get_Custom_Arg_Count.
   --  @relation(FUNC-HELP-001)
   function Get_Custom_Arg
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Index : Positive)
      return Aclida.CLI.Arguments.Argument_Access
   with Pre => Index <= Get_Custom_Arg_Count (Root, Command_Id);

   ---------------------------------------------------------------------------
   --  Conflict Resolution Strategy (FUNC-PARSE-005) @relation(FUNC-PARSE-005)
   ---------------------------------------------------------------------------

   --  Set the conflict resolution strategy for option name collisions.
   --  Run copies it into the execution context (Conflict_Strategy) and the
   --  Command IR dump records it; Context.Get_Option takes its strategy as
   --  a parameter.
   --  Default: Local_Priority (subcommand overrides parent).
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Root The root command
   --  @param Strategy The conflict resolution strategy
   procedure Set_Conflict_Strategy
     (Root : Root_Command_Access; Strategy : Aclida.CLI.Command.Options.Conflict_Strategy);

   --  Get the current conflict resolution strategy.
   --  @relation(FUNC-PARSE-005)
   --
   --  @param Root The root command
   --  @return The configured conflict strategy
   function Get_Conflict_Strategy (Root : Root_Command_Access) return Aclida.CLI.Command.Options.Conflict_Strategy;

   ---------------------------------------------------------------------------
   --  Default Occurrence Policy (FUNC-PARSE-025) @relation(FUNC-PARSE-025)
   ---------------------------------------------------------------------------

   --  Set the application-wide default occurrence policy.
   --
   --  The default applies to every option and flag declared without an
   --  explicit policy (Occurrences => Root_Default).  It is resolved lazily
   --  (Aclida.CLI.Occurrences.Effective) by parsing, help, completion and the
   --  IR dump, so the setter may be called before or after the options are
   --  registered.  Default: Single (a repeated option is a usage error).
   --
   --  @param Root   The root command
   --  @param Policy The default occurrence policy (Single, Repeatable or Last_Wins)
   --  @relation(FUNC-PARSE-025)
   procedure Set_Default_Occurrence_Policy
     (Root : Root_Command_Access; Policy : Aclida.CLI.Occurrences.Occurrence_Policy);

   --  Get the application-wide default occurrence policy (Single unless
   --  changed with Set_Default_Occurrence_Policy).
   --
   --  @param Root The root command
   --  @return The configured default occurrence policy
   --  @relation(FUNC-PARSE-025)
   function Get_Default_Occurrence_Policy (Root : Root_Command_Access) return Aclida.CLI.Occurrences.Occurrence_Policy;

   ---------------------------------------------------------------------------
   --  Inherited Options Display
   ---------------------------------------------------------------------------

   --  Enable or disable display of ancestor options in subcommand help.
   --  When enabled (default: True), subcommand help shows a separate
   --  "Inherited Options:" section listing options from parent/root commands.
   --  When disabled, only the subcommand's own options are shown.
   --
   --  @param Root The root command
   --  @param Enabled True to show inherited options, False to hide them
   --  @relation(FUNC-HELP-018)
   procedure Set_Show_Inherited_Options (Root : Root_Command_Access; Enabled : Boolean);

   --  Check whether inherited options are shown in subcommand help.
   --
   --  @param Root The root command
   --  @return True if inherited options are displayed in subcommand help
   --  @relation(FUNC-HELP-018)
   function Has_Show_Inherited_Options (Root : Root_Command_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Option Relationship Constraints (FUNC-VAL-003) @relation(FUNC-VAL-003)
   ---------------------------------------------------------------------------
   --
   --  CONSTRAINT SYSTEM OVERVIEW:
   --
   --  Every constraint is a Typed_Rule built from captured handles
   --  (ADR-0015) and registered with Add_Constraint:
   --
   --  1. **Relationship helpers** (Aclida.CLI.Validation.Typed_Relationships):
   --     Mutually_Exclusive, At_Least_One, Exactly_One, Co_Occurring,
   --     Requires, Implies, Conflicts.
   --  2. **Value-driven helpers** of the constrained-type generics:
   --     When_Value_Requires, When_Less_Than_Forbids, When_In_Range_*, ...
   --  3. **Generic rules** (Aclida.CLI.Validation.Typed_Rules.Rule): a
   --     condition tree and an effect tree.
   --
   --  Scope (FUNC-VAL-017, ADR-0034): a rule registered on a command is
   --  evaluated when the resolved command is that command or, when
   --  Inheritable (the default), one of its descendants.  A rule
   --  registered with the root-level Add_Constraint is global.
   --
   ---------------------------------------------------------------------------

   ---------------------------------------------------------------------------
   --  Typed Constraint API (Fully-Typed, Zero Strings)
   ---------------------------------------------------------------------------

   --  The number of constraint rules a root command accepts.
   Max_Constraints : constant := Aclida.CLI.Command.Serialization.Max_Dump_Constraints;

   --  The number of rules registered with Add_Constraint (read-only
   --  introspection for the IR emitter, ADR-0033 §9), at most Max_Constraints.
   --  @relation(FUNC-VAL-014)
   function Constraint_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Constraint_Count'Result <= Max_Constraints;

   --  Add a typed constraint rule to the root command: the rule is global
   --  (evaluated whatever command is resolved).  The declaration is not
   --  checked, so a rule may name arguments of any command; a rule that
   --  demands a presence (At_Least_One, Exactly_One, Always -> Must_Have)
   --  belongs on its command instead (the overload below).
   --
   --  **Example (flag relationships):**
   --    use Aclida.CLI.Validation.Typed_Relationships;
   --    Add_Constraint (Root, Mutually_Exclusive ([Verbose_Flag, Quiet_Flag]));
   --
   --  **Example (value-based):**
   --    Add_Constraint
   --      (Root, Age_Options.When_Less_Than_Forbids (Age_Option, 18, [Args.Argument_Access (Nightclub_Flag)]));
   --
   --  @param Root The root command
   --  @param Rule The typed constraint rule to add
   --  @relation(FUNC-VAL-003) @relation(FUNC-VAL-017)
   procedure Add_Constraint (Root : Root_Command_Access; Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule)
   with
     Pre  => Root /= null and then Constraint_Count (Root) < Max_Constraints,
     Post => Constraint_Count (Root) = Constraint_Count (Root)'Old + 1;

   --  True when Rule names an argument that the command Command_Id cannot
   --  see: neither an argument (option, flag or positional) registered on
   --  Command_Id, nor an inheritable option or flag of a strict ancestor,
   --  nor a standalone environment entity in scope on Command_Id.  The
   --  arguments of a rule are its Members and every handle of its
   --  described condition and effect trees.  False when Command_Id is not
   --  registered.
   --  @relation(FUNC-VAL-017)
   function Has_Unreachable_Member
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Rule       : Aclida.CLI.Validation.Typed_Rules.Typed_Rule) return Boolean;

   --  Add a typed constraint rule to the command Command_Id (the root or an
   --  Id returned by Add_Subcommand).  It is evaluated when the resolved
   --  command is Command_Id or, when Inheritable (default), one of its
   --  descendants; Inheritable => False restricts it to Command_Id itself
   --  (FUNC-VAL-017, ADR-0034).  Every argument the rule names must be
   --  registered before the call and visible from Command_Id
   --  (Has_Unreachable_Member).
   --
   --  **Example:**
   --    Add_Constraint (Root, Deploy_Id, At_Least_One ([Prod_Flag, Staging_Flag]));
   --
   --  @param Root        The root command
   --  @param Command_Id  The declaring command
   --  @param Rule        The typed constraint rule to add
   --  @param Inheritable False to keep the rule off the descendants
   --  @relation(FUNC-VAL-017)
   procedure Add_Constraint
     (Root        : Root_Command_Access;
      Command_Id  : Aclida.CLI.Command.Command_Id;
      Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Inheritable : Boolean := True)
   with
     Pre  =>
       Root /= null
       and then Constraint_Count (Root) < Max_Constraints
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Add_Constraint: unknown Command_Id (use the root or an Id returned by Add_Subcommand)")
       and then (not Has_Unreachable_Member (Root, Command_Id, Rule)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Constraint: the rule names an argument the command cannot see (register its"
                             & " arguments first, on this command or as inheritable options of an ancestor)"),
     Post => Constraint_Count (Root) = Constraint_Count (Root)'Old + 1;

   --  The Index-th rule registered with Add_Constraint, in registration
   --  order (its Origin, Members, and Describe_Condition / Describe_Effect
   --  trees describe it).
   --  @relation(FUNC-VAL-014)
   function Get_Constraint
     (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Validation.Typed_Rules.Typed_Rule
   with Pre => Index <= Constraint_Count (Root);

   --  Declaring command of the Index-th rule (the root for the root-level
   --  Add_Constraint).
   --  @relation(FUNC-VAL-017)
   function Get_Constraint_Owner (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Command.Command_Id
   with Pre => Index <= Constraint_Count (Root);

   --  True when the Index-th rule reaches the descendants of its declaring
   --  command (always True for the root-level Add_Constraint).
   --  @relation(FUNC-VAL-017)
   function Is_Constraint_Inheritable (Root : Root_Command_Access; Index : Positive) return Boolean
   with Pre => Index <= Constraint_Count (Root);

   --  True when the Index-th rule is in scope on Command_Id: its declaring
   --  command is Command_Id, or an ancestor of Command_Id and the rule is
   --  inheritable.  False for a Command_Id that is not registered.
   --  @relation(FUNC-VAL-017)
   function Is_Constraint_In_Scope
     (Root : Root_Command_Access; Index : Positive; Command_Id : Aclida.CLI.Command.Command_Id) return Boolean
   with Pre => Index <= Constraint_Count (Root);

   ---------------------------------------------------------------------------
   --  Subcommand Management
   ---------------------------------------------------------------------------

   --  Get number of subcommands of root
   function Subcommand_Count (Root : Root_Command_Access) return Natural;

   --  Get number of subcommands of a specific command
   function Subcommand_Count (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Natural;

   --  The number of handlers held by Root, at most Aclida.CLI.Execution.Max_Handlers.
   function Handler_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Handler_Count'Result <= Aclida.CLI.Execution.Max_Handlers;

   --  1 when the command Command_Id has a handler, 0 otherwise.
   function Handler_Count (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Natural
   with Pre => Root /= null, Post => Handler_Count'Result <= 1;

   --  Add a subcommand to the root command.
   --  The subcommand will automatically receive a help flag.
   --  The registry must hold fewer than Aclida.CLI.Command.Max_Commands - Remaining_Builtin_Reserve commands, and
   --  the root fewer than Aclida.CLI.Command.Max_Subcommands - Remaining_Builtin_Reserve subcommands: the
   --  places Run takes for its built-ins stay free.  The same capacity rule holds for every overload below, on
   --  the parent of the new command (the reserve applies to the direct children of the root only); the
   --  overloads with a handler also need a free handler slot beyond the reserve
   --  (Handler_Count < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve).
   procedure Add_Subcommand (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command)
   with
     Pre  =>
       Root /= null
       and then Command_Count (Root) < Aclida.CLI.Command.Max_Commands - Remaining_Builtin_Reserve (Root)
       and then Subcommand_Count (Root) < Aclida.CLI.Command.Max_Subcommands - Remaining_Builtin_Reserve (Root),
     Post =>
       --  Both counts grow by one (one relation: a use of 'Old after "and then" is not allowed).
       Boolean'Pos (Command_Count (Root) = Command_Count (Root)'Old + 1)
       + Boolean'Pos (Subcommand_Count (Root) = Subcommand_Count (Root)'Old + 1)
       = 2;

   --  Add a subcommand with an optional handler.
   --  This is the preferred way to add subcommands with handlers in one call.
   --
   --  A declared topic (Mode_Topic, REQ-TOPIC-002) must never receive a
   --  handler: passing a non-null Handler for a topic is a programming
   --  error, asserted by the precondition (REQ-TOPIC-003).  Passing null
   --  stays legal (equivalent to the no-handler overload).
   --
   --  @param Root The root command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root    : Root_Command_Access;
      Cmd     : in out Aclida.CLI.Command.Command;
      Handler : Aclida.CLI.Execution.Command_Handler)
   with
     Pre  =>
       Root /= null
       and then Command_Count (Root) < Aclida.CLI.Command.Max_Commands - Remaining_Builtin_Reserve (Root)
       and then Subcommand_Count (Root) < Aclida.CLI.Command.Max_Subcommands - Remaining_Builtin_Reserve (Root)
       and then (Handler = null or else not Aclida.CLI.Command.Is_Topic_Mode (Cmd))  --  @relation(REQ-TOPIC-003)
       and then (Handler = null
                 or else Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root)),
     Post =>
       Boolean'Pos (Command_Count (Root) = Command_Count (Root)'Old + 1)
       + Boolean'Pos (Subcommand_Count (Root) = Subcommand_Count (Root)'Old + 1)
       = 2;

   --  Add a subcommand and return its Command_Id for advanced use.
   --  Use this when you need to register hooks or middleware for the subcommand.
   --
   --  A declared topic (Mode_Topic, REQ-TOPIC-002) must never receive a
   --  handler: the precondition below asserts REQ-TOPIC-003.  Passing
   --  null stays legal.
   --
   --  @param Root The root command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Child_Id Output: The assigned Command_Id for this subcommand
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root     : Root_Command_Access;
      Cmd      : in out Aclida.CLI.Command.Command;
      Child_Id : out Aclida.CLI.Command.Command_Id;
      Handler  : Aclida.CLI.Execution.Command_Handler := null)
   with
     Pre  =>
       Root /= null
       and then Command_Count (Root) < Aclida.CLI.Command.Max_Commands - Remaining_Builtin_Reserve (Root)
       and then Subcommand_Count (Root) < Aclida.CLI.Command.Max_Subcommands - Remaining_Builtin_Reserve (Root)
       and then (Handler = null or else not Aclida.CLI.Command.Is_Topic_Mode (Cmd))  --  @relation(REQ-TOPIC-003)
       and then (Handler = null
                 or else Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root)),
     Post =>
       Boolean'Pos (Command_Count (Root) = Command_Count (Root)'Old + 1)
       + Boolean'Pos (Subcommand_Count (Root) = Subcommand_Count (Root)'Old + 1)
       = 2;

   ---------------------------------------------------------------------------
   --  Nested Subcommand Management
   ---------------------------------------------------------------------------

   --  Add a subcommand to a specific parent command (enables nesting).
   --  Use this to create multi-level command hierarchies like:
   --    app remote add    (add is a subcommand of remote)
   --    app stash push    (push is a subcommand of stash)
   --
   --  A declared topic (Mode_Topic, REQ-TOPIC-002) must never receive a
   --  handler: the precondition below asserts REQ-TOPIC-003.  Passing
   --  null stays legal.
   --
   --  @param Root The root command (provides registry and engine access)
   --  @param Parent_Id The parent command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Handler   : Aclida.CLI.Execution.Command_Handler := null)
   with
     Pre  =>
       Root /= null
       and then Is_Registered_Command (Root, Parent_Id)
       and then Command_Count (Root) < Aclida.CLI.Command.Max_Commands - Remaining_Builtin_Reserve (Root)
       and then Subcommand_Count (Root, Parent_Id)
                < Aclida.CLI.Command.Max_Subcommands
                  - (if Parent_Id = Get_Command_Id (Root) then Remaining_Builtin_Reserve (Root) else 0)
       and then (Handler = null or else not Aclida.CLI.Command.Is_Topic_Mode (Cmd))  --  @relation(REQ-TOPIC-003)
       and then (Handler = null
                 or else Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root)),
     Post =>
       Boolean'Pos (Command_Count (Root) = Command_Count (Root)'Old + 1)
       + Boolean'Pos (Subcommand_Count (Root, Parent_Id) = Subcommand_Count (Root, Parent_Id)'Old + 1)
       = 2;

   --  Add a subcommand to a specific parent and return its Command_Id.
   --  Use this when building deep hierarchies where you need the child's ID
   --  to add further nested subcommands.
   --
   --  Example:
   --    Add_Subcommand (App, Remote_Cmd, Remote_Id);  -- remote under root
   --    Add_Subcommand (App, Remote_Id, Add_Cmd);     -- add under remote
   --
   --  A declared topic (Mode_Topic, REQ-TOPIC-002) must never receive a
   --  handler: the precondition below asserts REQ-TOPIC-003.  Passing
   --  null stays legal.
   --
   --  @param Root The root command (provides registry and engine access)
   --  @param Parent_Id The parent command to add the subcommand to
   --  @param Cmd The subcommand to add (modified to set parent)
   --  @param Child_Id Output: The assigned Command_Id for this subcommand
   --  @param Handler Optional handler procedure for this subcommand
   procedure Add_Subcommand
     (Root      : Root_Command_Access;
      Parent_Id : Aclida.CLI.Command.Command_Id;
      Cmd       : in out Aclida.CLI.Command.Command;
      Child_Id  : out Aclida.CLI.Command.Command_Id;
      Handler   : Aclida.CLI.Execution.Command_Handler := null)
   with
     Pre  =>
       Root /= null
       and then Is_Registered_Command (Root, Parent_Id)
       and then Command_Count (Root) < Aclida.CLI.Command.Max_Commands - Remaining_Builtin_Reserve (Root)
       and then Subcommand_Count (Root, Parent_Id)
                < Aclida.CLI.Command.Max_Subcommands
                  - (if Parent_Id = Get_Command_Id (Root) then Remaining_Builtin_Reserve (Root) else 0)
       and then (Handler = null or else not Aclida.CLI.Command.Is_Topic_Mode (Cmd))  --  @relation(REQ-TOPIC-003)
       and then (Handler = null
                 or else Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root)),
     Post =>
       Boolean'Pos (Command_Count (Root) = Command_Count (Root)'Old + 1)
       + Boolean'Pos (Subcommand_Count (Root, Parent_Id) = Subcommand_Count (Root, Parent_Id)'Old + 1)
       = 2;

   --  Find a subcommand of root by name (returns No_Command if not found)
   function Find_Subcommand
     (Root : Root_Command_Access; Name : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Command.Command_Id_Extended;

   --  Find a subcommand of a specific parent command by name.
   --  This enables navigation in nested subcommand hierarchies.
   --
   --  @param Root The root command (provides registry access)
   --  @param Parent_Id The parent command to search within
   --  @param Name The subcommand name to find
   --  @return Command_Id of the subcommand, or No_Command if not found
   function Find_Subcommand
     (Root : Root_Command_Access; Parent_Id : Aclida.CLI.Command.Command_Id; Name : Aclida.UTF_8.UTF_8_String)
      return Aclida.CLI.Command.Command_Id_Extended;

   ---------------------------------------------------------------------------
   --  Handler Registration
   ---------------------------------------------------------------------------

   --  Attach a handler to the root command itself (it replaces the one already attached).  A first handler
   --  needs a free slot beyond the reserve:
   --  Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root).
   procedure Set_Handler (Root : Root_Command_Access; Handler : Aclida.CLI.Execution.Handler_Procedure)
   with
     Pre  =>
       Root /= null
       and then Handler /= null
       and then (Handler_Count (Root, Get_Command_Id (Root)) = 1
                 or else Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root)),
     Post =>
       Handler_Count (Root) = Handler_Count (Root)'Old + (1 - Handler_Count (Root, Get_Command_Id (Root))'Old)
       and then Handler_Count (Root, Get_Command_Id (Root)) = 1;

   --  Attach a handler to a subcommand by ID
   --
   --  A declared topic (Mode_Topic, REQ-TOPIC-002) must never receive a
   --  handler: the precondition below asserts REQ-TOPIC-003, covering the
   --  post-registration mutation path so no executable topic can exist
   --  through any public API.  A handler already attached to Command_Id is replaced; a first handler needs a
   --  free slot beyond the reserve
   --  (Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root)).
   procedure Set_Handler
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Handler    : Aclida.CLI.Execution.Handler_Procedure)
   with
     Pre  =>
       Root /= null
       and then Handler /= null
       and then (Handler_Count (Root, Command_Id) = 1
                 or else Handler_Count (Root) < Aclida.CLI.Execution.Max_Handlers - Remaining_Builtin_Reserve (Root))
       and then not Is_Topic_Command (Root, Command_Id),  --  @relation(REQ-TOPIC-003)
     Post =>
       Handler_Count (Root) = Handler_Count (Root)'Old + (1 - Handler_Count (Root, Command_Id)'Old)
       and then Handler_Count (Root, Command_Id) = 1;

   ---------------------------------------------------------------------------
   --  Command Category Management
   ---------------------------------------------------------------------------

   --  Set category for a command by ID.
   --  Commands referencing the same Category_Access (or one with the same
   --  Name) are grouped together in help output.  Pass null to leave the
   --  command uncategorised.  The Category_Description record carries both
   --  the section header text and an optional description.
   --
   --  @param Root The root command (provides registry access)
   --  @param Command_Id The command to set category for
   --  @param Category Pointer to a Category_Description constant, or null
   procedure Set_Category
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Category   : Aclida.CLI.Arguments.Category_Access);

   --  Get category for a command by ID.
   --  Returns null if command has no category set.
   --  @relation(FUNC-HELP-012)
   --
   --  @param Root The root command (provides registry access)
   --  @param Command_Id The command to get category for
   --  @return The category reference, or null if uncategorised
   function Get_Category
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id)
      return Aclida.CLI.Arguments.Category_Access;

   ---------------------------------------------------------------------------
   --  Environment Variable Prefix (FUNC-SHELL-002-B) @relation(FUNC-SHELL-002-B)
   ---------------------------------------------------------------------------

   --  Set the application-level environment variable prefix.
   --
   --  When non-empty, the framework automatically derives environment variable
   --  names for any option or argument that does not have an explicit name
   --  set via Set_Env_Name.  Derivation: upper-case the long name, replace
   --  '-' with '_', prepend Prefix & "_".
   --
   --  Example: Prefix "MYAPP", long name "database-url"
   --           => derived env name "MYAPP_DATABASE_URL".
   --
   --  Rules for Prefix (POSIX env-name validity):
   --    * Must consist of ASCII uppercase letters, digits, and '_'.
   --    * Must not start with a digit.
   --    * Empty string disables automatic name derivation.
   --
   --  Precondition: The prefix must be empty or satisfy POSIX env-name
   --  constraints.  Non-conforming prefixes are accepted but may produce
   --  unresolvable env variable names at runtime.
   --
   --  Runtime behaviour: the configured prefix is consulted during the run
   --  pipeline's option-bound environment binding phase (functions absent
   --  from argv resolve their derived env names through this prefix).
   --
   --  @param Root   The root command.
   --  @param Prefix The application prefix (e.g., "MYAPP"); empty to disable.
   --  @relation(FUNC-SHELL-002-B)
   --  @relation(REQ-ENVPREF-001)
   --  @relation(REQ-ENVPREF-002)
   procedure Set_Env_Prefix (Root : Root_Command_Access; Prefix : Aclida.UTF_8.UTF_8_String);

   --  Return the current application-level environment variable prefix.
   --
   --  Returns "" when no prefix has been set (automatic name
   --  derivation is disabled).
   --
   --  @param Root The root command.
   --  @return The prefix string, or "" if none.
   --  @relation(FUNC-SHELL-002-B)
   function Get_Env_Prefix (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   --  Set whether help output includes a generated environment-variable section.
   --  When enabled, root help renders an "Environment variables:" section
   --  after Options and before Commands for root-level env-backed options.
   --
   --  Example:
   --    Set_Env_Section_In_Help (Root, True);
   --
   --  @param Root The root command
   --  @param Enabled True to render the environment-variable section
   procedure Set_Env_Section_In_Help
     (Root : Root_Command_Access; Enabled : Boolean := True);  --  @relation(FUNC-HELP-010)

   --  Get whether help output includes the generated environment-variable
   --  section. @relation(FUNC-HELP-010)
   --  Returns False by default.
   --
   --  @param Root The root command
   --  @return True when the environment-variable section is enabled
   function Get_Env_Section_In_Help (Root : Root_Command_Access) return Boolean;

   --  Set whether help output includes option-linked env vars in the
   --  Environment Variables section.  Disabled by default — those names are
   --  already visible via the [env: NAME] annotation in the Options section.
   --
   --  @param Root    The root command
   --  @param Enabled True to repeat option-linked env vars in the env-var section
   procedure Set_Show_Option_Env_In_Env_Section
     (Root : Root_Command_Access; Enabled : Boolean := True);  --  @relation(FUNC-HELP-010)

   --  Get whether option-linked env vars are repeated in the Environment
   --  Variables section.  Returns False by default.  @relation(FUNC-HELP-010)
   --
   --  @param Root The root command
   function Get_Show_Option_Env_In_Env_Section (Root : Root_Command_Access) return Boolean;

   --  Set the display priority of the reserved option-bound category in the
   --  Environment variables section (llr_17_env.22).  The category is pinned
   --  first by default; a caller repositions it by setting a priority and
   --  clearing the pin (Set_Option_Env_Category_Pinned_First (False)), after
   --  which the normal (Display_Priority, Title) ordering applies, sharing
   --  the option-category priority map.
   --
   --  @param Root     The root command
   --  @param Priority Lower sorts earlier
   procedure Set_Option_Env_Category_Display_Priority (Root : Root_Command_Access; Priority : Integer);

   --  Return the reserved category's display priority (0 by default, while it
   --  is pinned first).
   --  @param Root The root command
   function Get_Option_Env_Category_Display_Priority (Root : Root_Command_Access) return Integer;

   --  Set whether the reserved option-bound category is pinned before the
   --  uncategorised group.  True by default (llr_17_env.22's "renders first
   --  by default"); setting False hands ordering back to
   --  Set_Option_Env_Category_Display_Priority.
   --
   --  @param Root   The root command
   --  @param Pinned True to pin the reserved category first
   procedure Set_Option_Env_Category_Pinned_First (Root : Root_Command_Access; Pinned : Boolean := True);

   --  Return whether the reserved category is pinned first.  True by default.
   --  @param Root The root command
   function Is_Option_Env_Category_Pinned_First (Root : Root_Command_Access) return Boolean;

   --  Hide the reserved option-bound category and its entries while leaving
   --  Set_Show_Option_Env_In_Env_Section on (the inline [env: NAME]
   --  annotation is unaffected).  Disabled by default.
   --
   --  @param Root   The root command
   --  @param Hidden True to omit the reserved category from the section
   procedure Set_Option_Env_Category_Hidden (Root : Root_Command_Access; Hidden : Boolean := True);

   --  Return whether the reserved category is hidden.  False by default.
   --  @param Root The root command
   function Is_Option_Env_Category_Hidden (Root : Root_Command_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Localization (FUNC-I18N-001..003) @relation(FUNC-I18N-001)
   --
   --  gettext-friendly translation seam (ADR-0027): when a callback is
   --  installed, every framework-rendered translatable message — help text
   --  and error messages alike — is produced by invoking the callback
   --  (through Aclida.CLI.I18n.Translate) and rendering its result
   --  verbatim.  With no callback the framework behaves exactly as before:
   --  identity mapping, byte-identical output (FUNC-I18N-003).  The
   --  callback never receives the locale — locale is metadata only
   --  (FUNC-I18N-002).
   ---------------------------------------------------------------------------

   --  Install the translation callback used for every framework-rendered
   --  translatable message (help text and error messages alike).  Passing
   --  null is equivalent to Clear_Translation_Function (identity).
   --
   --  The callback is invoked with a Translation_Request carrying the
   --  msgid (the canonical en-US source string, never an invented key —
   --  FUNC-I18N-001), an optional msgctxt disambiguator, the plural tuple
   --  (msgid, msgid_plural, n), and ordered parameters passed AS-IS in the
   --  documented per-msgid order (FUNC-I18N-004).  The framework renders
   --  the callback's result verbatim and never formats, interpolates, or
   --  expands placeholder tokens itself.
   --
   --  Takes effect at the next Run / Generate_Help pipeline entry, which
   --  activates the process-wide seam (Aclida.CLI.I18n.Activate).
   --
   --  **Accessibility:** the framework stores the access value; the
   --  callback must outlive the root command and be declared at library
   --  level (captured-handle discipline, ADR-0015).
   --
   --  @param Root       The root command
   --  @param Translator The translation callback, or null to clear
   --  @relation(FUNC-I18N-003) @relation(FUNC-I18N-001)
   procedure Set_Translation_Function (Root : Root_Command_Access; Translator : Aclida.CLI.I18n.Translation_Func);

   --  Clear the translation callback: the identity mapping is restored and
   --  output becomes byte-identical to the pre-feature behaviour
   --  (FUNC-I18N-003).
   --
   --  @param Root The root command
   --  @relation(FUNC-I18N-003)
   procedure Clear_Translation_Function (Root : Root_Command_Access);

   --  Return the installed translation callback (null = identity default).
   --
   --  @param Root The root command
   --  @return The callback, or null when none is installed
   --  @relation(FUNC-I18N-003)
   function Get_Translation_Function (Root : Root_Command_Access) return Aclida.CLI.I18n.Translation_Func;

   --  Explicit locale override (metadata only — FUNC-I18N-002).
   --
   --  An explicit override takes precedence over environment detection
   --  (LC_ALL > LC_MESSAGES > LANG, normalized to the primary language
   --  subtag).  An empty Locale restores environment-based detection: the
   --  override is cleared and the next Get_Locale re-detects lazily.  With
   --  the identity mapping in effect the resolved locale has no effect on
   --  framework behaviour beyond being readable, and it is never passed to
   --  the translation callback (FUNC-I18N-002).
   --
   --  @param Root   The root command
   --  @param Locale Locale to set (e.g. "fr"); empty to re-detect
   --  @relation(FUNC-I18N-002)
   procedure Set_Locale (Root : Root_Command_Access; Locale : Aclida.UTF_8.UTF_8_String);

   --  Effective locale: the explicit override when set, else the lazily
   --  detected + cached environment locale (LC_ALL > LC_MESSAGES > LANG,
   --  normalized; empty when none of the three variables is set).
   --
   --  @param Root The root command
   --  @return The effective locale, or "" when none is resolvable
   --  @relation(FUNC-I18N-002)
   function Get_Locale (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Version Metadata
   ---------------------------------------------------------------------------

   --  Set the application version string @relation(FUNC-CMD-010)
   procedure Set_Version (Root : Root_Command_Access; Version : Aclida.UTF_8.UTF_8_String);

   --  Get the application version string @relation(FUNC-CMD-010)
   function Get_Version (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Author Metadata
   ---------------------------------------------------------------------------

   --  The number of authors a root command holds at most (the capacity of the dump feed, one source).
   Max_Authors : constant := Aclida.CLI.Command.Serialization.Max_Authors;

   --  The number of authors held by Root, at most Max_Authors.
   function Author_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Author_Count'Result <= Max_Authors;

   --  Set the full list of authors (replaces any existing authors).
   --  The new list holds at most Max_Authors authors.
   procedure Set_Authors (Root : Root_Command_Access; Authors : Aclida.Containers.String_Vectors.Vector)
   with
     Pre  => Root /= null and then Natural (Aclida.Containers.String_Vectors.Length (Authors)) <= Max_Authors,
     Post => Author_Count (Root) = Natural (Aclida.Containers.String_Vectors.Length (Authors));

   --  Add a single author to the list.  The list must hold fewer than Max_Authors authors.
   procedure Add_Author (Root : Root_Command_Access; Author : Aclida.UTF_8.UTF_8_String)
   with
     Pre  => Root /= null and then Author_Count (Root) < Max_Authors,
     Post => Author_Count (Root) = Author_Count (Root)'Old + 1;

   --  Get all authors as an array
   function Get_Authors (Root : Root_Command_Access) return Aclida.Containers.String_Vectors.Vector;

   ---------------------------------------------------------------------------
   --  Extensible Metadata (Key-Value Store)
   ---------------------------------------------------------------------------

   --  The number of metadata keys a root command holds at most (its own bound: the dump feed is unbounded, and
   --  the run context keeps its own, smaller, Aclida.CLI.Context.Max_Metadata).
   --  The dump and the documentation tool take any number of pairs (A-U5e-21).
   Max_Metadata : constant := Aclida.CLI.Command.Serialization.Max_Dump_Metadata;

   --  The number of metadata keys held by Root, at most Max_Metadata.
   function Metadata_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Metadata_Count'Result <= Max_Metadata;

   --  Check if a metadata key exists (the key is compared case-sensitively)
   function Has_Metadata (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String) return Boolean;

   --  Set a custom metadata value by key.  An existing key is replaced; a new key needs a free slot:
   --  the call is accepted while Metadata_Count (Root) < Max_Metadata, or when the key exists.
   procedure Set_Metadata
     (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
   with
     Pre  => Root /= null and then (Has_Metadata (Root, Key) or else Metadata_Count (Root) < Max_Metadata),
     Post =>
       Metadata_Count (Root) = Metadata_Count (Root)'Old + Boolean'Pos (not Has_Metadata (Root, Key)'Old)
       and then Has_Metadata (Root, Key);

   --  Get a metadata value by key (returns an empty string if not found)
   function Get_Metadata (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Epilogue (Bottom-of-Help Text)
   ---------------------------------------------------------------------------

   --  Set the epilogue text displayed at the bottom of help output.
   --  The epilogue appears after all other sections (options, commands).
   --  Multi-line text is supported; line breaks are preserved as-is.
   --  Common uses: examples, documentation links, copyright, contact info.
   --
   --  Example:
   --    Set_Epilogue (Root,
   --      "Examples:" & LF &
   --       "  myapp install alire" & LF &
   --       "  myapp remove --force pkg" & LF & LF &
   --       "For more info: https://example.com/docs");
   --
   --  @param Root The root command
   --  @param Epilogue The epilogue text (empty string to disable)
   procedure Set_Epilogue
     (Root : Root_Command_Access; Epilogue : Aclida.UTF_8.UTF_8_String);  --  @relation(FUNC-HELP-010)

   --  Get the epilogue text for help output. @relation(FUNC-HELP-010)
   --  Returns empty string if no epilogue is set.
   --
   --  @param Root The root command
   --  @return The epilogue text, or empty string if not set
   function Get_Epilogue (Root : Root_Command_Access) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Exit Code Declarations @relation(REQ-EXIT-002) @relation(REQ-EXIT-004)
   ---------------------------------------------------------------------------

   --  Declare an exit code with a description on the ROOT command itself.
   --  Redeclaring an existing non-reserved Code replaces its description
   --  (last-write-wins).  The reserved framework-class set (2, 3, 4, 64,
   --  78) is rejected by the caller-proved precondition; use the
   --  Status-carrying overload for an application-chosen code
   --  (llr_7_exit_codes.16).  @relation(REQ-EXIT-002)
   --
   --  @param Root The root command
   --  @param Code The exit status value
   --  @param Description One-line documentation of the code's meaning
   --  A new code needs a free entry: the call is accepted while the root holds fewer than
   --  Aclida.CLI.Command.Max_Exit_Codes exit codes, or when Code is already declared on it.
   procedure Add_Exit_Code (Root : Root_Command_Access; Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Root /= null
       and then (Aclida.CLI.Command.Has_Exit_Code (Get_Command (Root, Get_Command_Id (Root)), Code)
                 or else Aclida.CLI.Command.Get_Exit_Code_Count (Get_Command (Root, Get_Command_Id (Root)))
                         < Aclida.CLI.Command.Max_Exit_Codes)
       and then not Aclida.Defaults.Is_Reserved_Exit_Code (Code),  --  @relation(REQ-EXIT-002)
     Post =>
       Aclida.CLI.Command.Get_Exit_Code_Count (Get_Command (Root, Get_Command_Id (Root)))
       = Aclida.CLI.Command.Get_Exit_Code_Count (Get_Command (Root, Get_Command_Id (Root)))'Old
         + Boolean'Pos (not Aclida.CLI.Command.Has_Exit_Code (Get_Command (Root, Get_Command_Id (Root)), Code)'Old)
       and then Aclida.CLI.Command.Has_Exit_Code (Get_Command (Root, Get_Command_Id (Root)), Code);

   --  Never-failing declaration form (llr_7_exit_codes.16): a reserved
   --  framework-class code changes nothing and reports Rejected_Reserved; a
   --  new code on a full table changes nothing and reports Rejected_Capacity;
   --  every other code is declared and reports Declared.
   procedure Add_Exit_Code
     (Root        : Root_Command_Access;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String;
      Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status);  --  @relation(REQ-EXIT-002)

   --  Declare an exit code with a description on a SUBCOMMAND (identified by
   --  its registry Command_Id, e.g. the Id returned by Add_Subcommand).
   --  Codes are per command: no inheritance from ancestors is applied
   --  anywhere in the help pipeline.  @relation(REQ-EXIT-002) @relation(REQ-EXIT-005)
   procedure Add_Exit_Code
     (Root        : Root_Command_Access;
      Id          : Aclida.CLI.Command.Command_Id;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Root /= null
       and then Is_Registered_Command (Root, Id)
       and then (Aclida.CLI.Command.Has_Exit_Code (Get_Command (Root, Id), Code)
                 or else Aclida.CLI.Command.Get_Exit_Code_Count (Get_Command (Root, Id))
                         < Aclida.CLI.Command.Max_Exit_Codes)
       and then not Aclida.Defaults.Is_Reserved_Exit_Code (Code),  --  @relation(REQ-EXIT-002)
     Post =>
       Aclida.CLI.Command.Get_Exit_Code_Count (Get_Command (Root, Id))
       = Aclida.CLI.Command.Get_Exit_Code_Count (Get_Command (Root, Id))'Old
         + Boolean'Pos (not Aclida.CLI.Command.Has_Exit_Code (Get_Command (Root, Id), Code)'Old)
       and then Aclida.CLI.Command.Has_Exit_Code (Get_Command (Root, Id), Code);

   --  Never-failing declaration form on a SUBCOMMAND (llr_7_exit_codes.16):
   --  same reports as the root overload (Declared, Rejected_Reserved,
   --  Rejected_Capacity).
   procedure Add_Exit_Code
     (Root        : Root_Command_Access;
      Id          : Aclida.CLI.Command.Command_Id;
      Code        : Exit_Code;
      Description : Aclida.UTF_8.UTF_8_String;
      Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status);  --  @relation(REQ-EXIT-002)

   --  True when installing Style on the ROOT command leaves its exit-code
   --  table within Max_Exit_Codes (Aclida.CLI.Command.Can_Set_Exit_Code_Style:
   --  the explicit entries kept plus the bundle codes no explicit entry
   --  declares).  @relation(REQ-EXIT-004)
   function Can_Set_Exit_Code_Style
     (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style) return Boolean;

   --  The same capacity rule on a SUBCOMMAND.  @relation(REQ-EXIT-004)
   function Can_Set_Exit_Code_Style
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style)
      return Boolean;

   --  Install a conventional exit-code bundle on the ROOT command
   --  (Style_Plain: conventional 0/1/2/3/4; Style_Sysexits: BSD sysexits
   --  64..78; Style_None: clear bundle entries).  The table that results
   --  must fit in Max_Exit_Codes: the caller-proved precondition is
   --  Can_Set_Exit_Code_Style.  @relation(REQ-EXIT-004)
   procedure Set_Exit_Code_Style (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style)
   with Pre => Can_Set_Exit_Code_Style (Root, Style);  --  @relation(REQ-EXIT-004)

   --  Install a conventional exit-code bundle on a SUBCOMMAND (same capacity
   --  precondition).  @relation(REQ-EXIT-004)
   procedure Set_Exit_Code_Style
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style)
   with Pre => Can_Set_Exit_Code_Style (Root, Id, Style);  --  @relation(REQ-EXIT-004)

   --  Get the conventional bundle flavour installed on the ROOT command
   --  (llr_7_exit_codes.16); Style_None until Set_Exit_Code_Style runs.
   function Get_Exit_Code_Style (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Style;

   --  Get the conventional bundle flavour installed on a SUBCOMMAND.
   function Get_Exit_Code_Style
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Aclida.CLI.Command.Exit_Code_Style;

   --  Get the declared exit codes of the ROOT command, ascending by Code.
   --  @relation(REQ-EXIT-002)
   function Get_Exit_Codes (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Entry_Array;

   --  Get the declared exit codes of a SUBCOMMAND, ascending by Code.
   --  @relation(REQ-EXIT-002)
   function Get_Exit_Codes
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Aclida.CLI.Command.Exit_Code_Entry_Array;

   ---------------------------------------------------------------------------
   --  Usage Examples  @relation(FUNC-HELP-003) @relation(FUNC-HELP-019)
   ---------------------------------------------------------------------------

   --  Number of usage examples declared on command Id.
   --  @param Root The root command
   --  @param Id   The command whose examples are counted
   --  @return The number of examples declared on Id, at most Max_Examples
   --  @relation(FUNC-HELP-019)
   function Example_Count (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Natural
   with Pre => Root /= null, Post => Example_Count'Result <= Aclida.CLI.Help.Max_Examples;

   --  Get the usage example at Position on command Id, in declaration order.
   --  @param Root     The root command
   --  @param Id       The command whose examples are read
   --  @param Position A position, 1 .. Example_Count (Root, Id)
   --  @return The stored example entry
   --  @relation(FUNC-HELP-019)
   function Example_At
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Position : Positive)
      return Aclida.CLI.Help.Example_Entry
   with Pre => Root /= null and then Position <= Example_Count (Root, Id);

   --  Declare a usage example on the ROOT command, e.g.
   --  Add_Example (App, Help.Make_Example ("Start the server", "myapp serve")).
   --  The command line is shown verbatim; the description is translatable
   --  application text.  @relation(FUNC-HELP-019)
   procedure Add_Example (Root : Root_Command_Access; Example : Aclida.CLI.Help.Example_Entry)
   with Pre => Root /= null and then Example_Count (Root, Get_Command_Id (Root)) < Aclida.CLI.Help.Max_Examples;

   --  Declare a usage example on command Id.  @relation(FUNC-HELP-019)
   procedure Add_Example
     (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Example : Aclida.CLI.Help.Example_Entry)
   with Pre => Root /= null and then Example_Count (Root, Id) < Aclida.CLI.Help.Max_Examples;

   ---------------------------------------------------------------------------
   --  Documentation Facts (FUNC-DOCF-001..004, ADR-0035)
   ---------------------------------------------------------------------------
   --
   --  Facts that document the application in the Command IR dump and the
   --  pages aclida-doc renders from it; the --help output does not show
   --  them.  Each is emitted only when declared.  Per-command facts belong
   --  to the page of their command only (no inheritance).

   --  The man-page section of the application's pages.
   subtype Man_Section is Positive range 1 .. 9;

   --  The section of a SEE ALSO reference; 0 = none ("name" alone).
   subtype See_Also_Section is Natural range 0 .. 9;

   --  The application license (base OpenCLI info.license): its name, and
   --  optionally its SPDX identifier and URL.  A second call replaces it.
   --  @relation(FUNC-DOCF-001)
   procedure Set_License
     (Root       : Root_Command_Access;
      Name       : Aclida.UTF_8.UTF_8_String;
      Identifier : Aclida.UTF_8.UTF_8_String := "";
      Url        : Aclida.UTF_8.UTF_8_String := "")
   with
     Pre =>
       (Name'Length > 0
        or else raise Ada.Assertions.Assertion_Error with "Set_License: the license name is empty (give its name)");

   --  The contact of the application (base OpenCLI info.contact): a name,
   --  a URL, an e-mail address, at least one of them.  A second call
   --  replaces it.  @relation(FUNC-DOCF-001)
   procedure Set_Contact
     (Root  : Root_Command_Access;
      Name  : Aclida.UTF_8.UTF_8_String := "";
      Url   : Aclida.UTF_8.UTF_8_String := "";
      Email : Aclida.UTF_8.UTF_8_String := "")
   with
     Pre =>
       (Name'Length > 0
        or else Url'Length > 0
        or else Email'Length > 0
        or else raise Ada.Assertions.Assertion_Error
                  with "Set_Contact: no contact fact (give a name, a URL or an e-mail address)");

   --  Defaults of the man-page header (.TH): the section, the root page
   --  title, the source and the manual.  An aclida-doc option overrides
   --  each one (ADR-0035).  @relation(FUNC-DOCF-002)
   procedure Set_Man_Section (Root : Root_Command_Access; Section : Man_Section);

   --  @relation(FUNC-DOCF-002)
   procedure Set_Man_Title (Root : Root_Command_Access; Title : Aclida.UTF_8.UTF_8_String)
   with Pre => (Title'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Set_Man_Title: empty title");

   --  @relation(FUNC-DOCF-002)
   procedure Set_Man_Source (Root : Root_Command_Access; Source : Aclida.UTF_8.UTF_8_String)
   with Pre => (Source'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Set_Man_Source: empty source");

   --  @relation(FUNC-DOCF-002)
   procedure Set_Man_Manual (Root : Root_Command_Access; Manual : Aclida.UTF_8.UTF_8_String)
   with Pre => (Manual'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Set_Man_Manual: empty manual");

   --  The number of documentation facts a root command accepts from the adders (SEE ALSO, FILES, STANDARDS,
   --  custom sections), one budget shared by the six kinds of fact.
   Max_Doc_Facts : constant := Aclida.CLI.Command.Serialization.Max_Dump_Doc_Facts;

   --  The number of documentation facts held by Root, all six kinds together.
   function Doc_Fact_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null;

   --  The number of facts of one kind held for command Command_Id: 0 or 1 for the single-valued kinds (bugs,
   --  history).
   function Doc_Fact_Count
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Kind       : Aclida.CLI.Command.Serialization.Doc_Fact_Kind) return Natural
   with Pre => Root /= null;

   --  A SEE ALSO reference of command Command_Id: a page name and its man
   --  section (0 = none).  Registration order.  @relation(FUNC-DOCF-003)
   procedure Add_See_Also
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Name       : Aclida.UTF_8.UTF_8_String;
      Section    : See_Also_Section := 0)
   with
     Pre  =>
       Root /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Add_See_Also: unknown Command_Id (use the root or an Id returned by Add_Subcommand)")
       and then (Name'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Add_See_Also: empty page name")
       and then Doc_Fact_Count (Root) < Max_Doc_Facts,
     Post => Doc_Fact_Count (Root) = Doc_Fact_Count (Root)'Old + 1;

   --  A file the command reads or writes (FILES): its path and an optional
   --  description.  Registration order.  @relation(FUNC-DOCF-003)
   procedure Add_File
     (Root        : Root_Command_Access;
      Command_Id  : Aclida.CLI.Command.Command_Id;
      Path        : Aclida.UTF_8.UTF_8_String;
      Description : Aclida.UTF_8.UTF_8_String := "")
   with
     Pre  =>
       Root /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Add_File: unknown Command_Id (use the root or an Id returned by Add_Subcommand)")
       and then (Path'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Add_File: empty path")
       and then Doc_Fact_Count (Root) < Max_Doc_Facts,
     Post => Doc_Fact_Count (Root) = Doc_Fact_Count (Root)'Old + 1;

   --  A standard the command conforms to (STANDARDS), one sentence.
   --  Registration order.  @relation(FUNC-DOCF-003)
   procedure Add_Standard
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Text : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Root /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Add_Standard: unknown Command_Id (use the root or an Id returned by Add_Subcommand)")
       and then (Text'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Add_Standard: empty text")
       and then Doc_Fact_Count (Root) < Max_Doc_Facts,
     Post => Doc_Fact_Count (Root) = Doc_Fact_Count (Root)'Old + 1;

   --  The BUGS text of the command (known defects, how to report one).  A
   --  second call replaces it.  @relation(FUNC-DOCF-003)
   procedure Set_Bugs
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Text : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Root /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Set_Bugs: unknown Command_Id (use the root or an Id returned by Add_Subcommand)")
       and then (Text'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Set_Bugs: empty text")
       and then (Doc_Fact_Count (Root, Command_Id, Aclida.CLI.Command.Serialization.Fact_Bugs) = 1
                 or else Doc_Fact_Count (Root) < Max_Doc_Facts),
     Post =>
       Doc_Fact_Count (Root)
       = Doc_Fact_Count (Root)'Old
         + (1 - Doc_Fact_Count (Root, Command_Id, Aclida.CLI.Command.Serialization.Fact_Bugs)'Old);

   --  The HISTORY text of the command.  A second call replaces it.
   --  @relation(FUNC-DOCF-003)
   procedure Set_History
     (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id; Text : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Root /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with "Set_History: unknown Command_Id (use the root or an Id returned by Add_Subcommand)")
       and then (Text'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Set_History: empty text")
       and then (Doc_Fact_Count (Root, Command_Id, Aclida.CLI.Command.Serialization.Fact_History) = 1
                 or else Doc_Fact_Count (Root) < Max_Doc_Facts),
     Post =>
       Doc_Fact_Count (Root)
       = Doc_Fact_Count (Root)'Old
         + (1 - Doc_Fact_Count (Root, Command_Id, Aclida.CLI.Command.Serialization.Fact_History)'Old);

   --  A section of the command's page with a title of its own and a text.
   --  Registration order.  @relation(FUNC-DOCF-003)
   procedure Add_Custom_Section
     (Root       : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Title      : Aclida.UTF_8.UTF_8_String;
      Content    : Aclida.UTF_8.UTF_8_String)
   with
     Pre  =>
       Root /= null
       and then (Is_Registered_Command (Root, Command_Id)
                 or else raise Ada.Assertions.Assertion_Error
                           with
                             "Add_Custom_Section: unknown Command_Id "
                             & "(use the root or an Id returned by Add_Subcommand)")
       and then (Title'Length > 0 or else raise Ada.Assertions.Assertion_Error with "Add_Custom_Section: empty title")
       and then (Content'Length > 0
                 or else raise Ada.Assertions.Assertion_Error with "Add_Custom_Section: empty content")
       and then Doc_Fact_Count (Root) < Max_Doc_Facts,
     Post => Doc_Fact_Count (Root) = Doc_Fact_Count (Root)'Old + 1;

   ---------------------------------------------------------------------------
   --  Main Entry Point
   ---------------------------------------------------------------------------

   --  Run the CLI application with command-line arguments.
   --
   --  Seals the shell backend registry on entry, so a later
   --  Register_Shell_Backend call fails (llr_20_shell.44).
   --
   --  This is the main entry point that handles everything:
   --    1. Reads arguments from Ada.Command_Line
   --    2. Checks for --version early exit before full parsing
   --    3. Adds help flags recursively to all subcommands
   --    4. Tokenizes and parses command-line input
   --    5. Resolves command path
   --    6. Dispatches to appropriate handler
   --    7. Handles exceptions with formatted error messages
   --
   --  @param Root_Cmd The root command for the application
   --  @return Exit code (0 for success, non-zero for errors)
   function Run (Root_Cmd : Root_Command_Access) return Exit_Code;  --  @relation(FUNC-CMD-011)

   --  Run the CLI application against an explicit argument vector.
   --
   --  Behaviourally identical to the parameterless Run, but the tokens to
   --  dispatch are taken from Argv instead of the process command line
   --  (Ada.Command_Line).  Argv carries ONLY user tokens: Argv (1) is the
   --  first user token; there is no program-name slot.  This overload is
   --  the dispatch seam used by tests (and future embedders) to drive the
   --  full Run pipeline — early exits, parsing, resolution, dispatch,
   --  REQ-TOPIC-004 topic bypass, REQ-TOPIC-009 diagnostic — with a
   --  synthetic argv, independent of the process's real argv.
   --
   --  Each element of Argv holds the native octets of one argument (any
   --  octets, no UTF-8 predicate), and goes through the same ingress code as
   --  an operating-system argument: the text value is the octets with each
   --  ill-formed subpart replaced by U+FFFD. Get_Raw_Value returns the raw
   --  value (rule: ADR-0045 section 4). An element longer
   --  than the ingress limit
   --  (Aclida.CLI.Ingress.Argv_Limit octets) rejects the run before parsing:
   --  the usage exit code, and "argument value exceeds the length limit" on
   --  the diagnostic channel.
   --
   --  @param Root_Cmd The root command for the application
   --  @param Argv User tokens to dispatch, as native octets (no program-name slot)
   --  @return Exit code (0 for success, non-zero for errors)
   --  @relation(FUNC-CMD-011) @relation(REQ-TOPIC-004) @relation(REQ-TOPIC-009)
   function Run (Root_Cmd : Root_Command_Access; Argv : Aclida.CLI.Native_Vectors.Vector) return Exit_Code;

   --  Run against an explicit argument vector, writing to injected sinks.
   --
   --  Identical to Run (Root_Cmd, Argv), except that everything the
   --  framework writes during this call (help, version, completion output,
   --  diagnostics, validation and internal errors) goes to Stdout and
   --  Stderr instead of the process streams. Open them with
   --  Aclida.Terminal.Capture to read each channel back with Captured.
   --  The injection lasts for this call only: the previous sinks are in
   --  effect again when it returns or propagates an exception. Output that
   --  application handlers write themselves is not redirected.
   --
   --  The sinks are aliased because the framework refers to them for the
   --  duration of the call.
   --
   --  @param Root_Cmd The root command for the application
   --  @param Argv User tokens to dispatch, as native octets (no program-name slot)
   --  @param Stdout Sink receiving the standard-output channel
   --  @param Stderr Sink receiving the standard-error channel
   --  @return Exit code (0 for success, non-zero for errors)
   --  @relation(FUNC-CMD-022)
   function Run
     (Root_Cmd : Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Stdout   : aliased in out Aclida.Terminal.Terminal;
      Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code;

   ---------------------------------------------------------------------------
   --  Command Path Utilities
   ---------------------------------------------------------------------------

   --  Get the full command path as a space-separated string.
   --  Useful for help text and error messages.
   --
   --  Example: For path [root, remote, add], returns "myapp remote add"
   --
   --  @param Root_Cmd The root command (provides registry for name lookup)
   --  @param Path The command path to convert
   --  @return Space-separated command names
   function Get_Path_String
     (Root_Cmd : Root_Command_Access; Path : Aclida.CLI.Command.Command_Path) return Aclida.UTF_8.UTF_8_String;

   --  Get the full command path from a context as a string.
   --  Convenience wrapper around Get_Path_String.
   --
   --  @param Root_Cmd The root command
   --  @param Context The execution context containing the path
   --  @return Space-separated command names
   function Get_Path_String
     (Root_Cmd : Root_Command_Access; Context : Aclida.CLI.Context.Execution_Context) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Help Generation  @relation(FUNC-HELP-001)
   ---------------------------------------------------------------------------

   --  Generate help text for the root command.
   --  Thin wrapper: calls Help.Builder.Build_Help_Document + Help.Renderer.Render.
   --  Width defaults to Aclida.Defaults.Resolved_Terminal_Width, which honours
   --  the Auto/Forced configuration in Aclida.Defaults.Terminal_Width.
   --  @relation(FUNC-HELP-001)
   function Generate_Help
     (Root_Cmd : Root_Command_Access; Width : Positive := Aclida.Defaults.Resolved_Terminal_Width)
      return Aclida.UTF_8.UTF_8_String;

   --  Generate help text for a specific command.
   --  @relation(FUNC-HELP-001)
   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return Aclida.UTF_8.UTF_8_String;

   --  Generate help text with full command path (for usage line).
   --  @relation(FUNC-HELP-001)
   function Generate_Help
     (Root_Cmd   : Root_Command_Access;
      Command_Id : Aclida.CLI.Command.Command_Id;
      Path       : Aclida.CLI.Command.Command_Path;
      Width      : Positive := Aclida.Defaults.Resolved_Terminal_Width) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Section-Level Customization API (FUNC-HELP-004)
   --  @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  Array type for specifying a section display order.
   type Section_Order_Array is array (Positive range <>) of Aclida.CLI.Help.Section_Kind;

   --  The number of section kinds a custom section order holds at most (Aclida.CLI.Help.Max_Sections).
   Max_Section_Order : constant := 16;

   --  Return True if a custom section order has been set via Set_Section_Order.
   --  @relation(FUNC-HELP-004)
   function Has_Section_Order (Root : Root_Command_Access) return Boolean;

   --  Return the custom section order as an array (only valid when Has_Section_Order).
   --  Length of the returned slice matches the number of elements passed to Set_Section_Order.
   --  @relation(FUNC-HELP-004)
   function Get_Section_Order_Array (Root : Root_Command_Access) return Section_Order_Array;

   --  Override the default section display order.
   --  The only precondition is that Order holds at most Max_Section_Order kinds.  The order is stored as given:
   --  the call does not check that its kinds are distinct, nor that every visible (non-hidden) section appears
   --  in it.
   --  @relation(FUNC-HELP-004)
   procedure Set_Section_Order (Root : Root_Command_Access; Order : Section_Order_Array)
   with
     Pre  => Root /= null and then Order'Length <= Max_Section_Order,
     Post => Has_Section_Order (Root) and then Get_Section_Order_Array (Root) = Order;

   --  Hide a section from help output.
   --  Section_Usage and (for the root command) Section_Header cannot be hidden.
   --  @relation(FUNC-HELP-004)
   procedure Hide_Section (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind);

   --  Re-show a previously hidden section.
   --  @relation(FUNC-HELP-004)
   procedure Show_Section (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind);

   --  Install a per-section renderer override.
   --  The override is called by Help.Renderer instead of the default layout
   --  when rendering Kind.  Pass null to clear (equivalent to
   --  Clear_Section_Renderer).
   --  The override pulls its section through the Aclida.CLI.Help query
   --  functions (handle + position), may reuse Help.Renderer.Render_Section,
   --  and returns an Aclida.Terminal.Terminal_Buffer (never ANSI in a
   --  plain String).  The handle is valid for the duration of the call only
   --  (ADR-0036).
   --  @relation(FUNC-HELP-004)
   procedure Set_Section_Renderer
     (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind; Renderer : Aclida.CLI.Help.Renderer_Func);

   --  Clear a per-section renderer override (restores default rendering).
   --  @relation(FUNC-HELP-004)
   procedure Clear_Section_Renderer (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind);

   --  Return the per-section renderer override (null = use default rendering).
   --  @relation(FUNC-HELP-004)
   function Get_Section_Renderer
     (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) return Aclida.CLI.Help.Renderer_Func;

   --  Return True if the given section kind is hidden.
   --  @relation(FUNC-HELP-004)
   function Is_Section_Hidden (Root : Root_Command_Access; Kind : Aclida.CLI.Help.Section_Kind) return Boolean;

   ---------------------------------------------------------------------------
   --  Category Display-Priority API (FUNC-HELP-009)
   --  @relation(FUNC-HELP-009)
   ---------------------------------------------------------------------------

   --  The number of category priorities a root command holds at most, for the command categories and for the
   --  option categories.
   Max_Command_Category_Priorities : constant := 1024;
   Max_Option_Category_Priorities  : constant := 1024;

   --  The number of command categories with a priority set on Root, all of them.
   function Command_Category_Priority_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Command_Category_Priority_Count'Result <= Max_Command_Category_Priorities;

   --  1 when a priority is set for Category (compared case-sensitively), 0 otherwise.
   function Command_Category_Priority_Count
     (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String) return Natural
   with Pre => Root /= null, Post => Command_Category_Priority_Count'Result <= 1;

   --  The same two counts for the option/flag categories.
   function Option_Category_Priority_Count (Root : Root_Command_Access) return Natural
   with Pre => Root /= null, Post => Option_Category_Priority_Count'Result <= Max_Option_Category_Priorities;

   function Option_Category_Priority_Count
     (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String) return Natural
   with Pre => Root /= null, Post => Option_Category_Priority_Count'Result <= 1;

   --  Set the display-priority hint for a command category group.
   --  Lower values sort earlier; the uncategorised group is always first.
   --  A category already set is replaced; a new one needs a free slot (Max_Command_Category_Priorities).
   --  @relation(FUNC-HELP-009)
   procedure Set_Command_Category_Display_Priority
     (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String; Priority : Integer)
   with
     Pre  =>
       Root /= null
       and then (Command_Category_Priority_Count (Root, Category) = 1
                 or else Command_Category_Priority_Count (Root) < Max_Command_Category_Priorities),
     Post =>
       Command_Category_Priority_Count (Root)
       = Command_Category_Priority_Count (Root)'Old + (1 - Command_Category_Priority_Count (Root, Category)'Old)
       and then Command_Category_Priority_Count (Root, Category) = 1;

   --  Set the display-priority hint for an option/flag category group.
   --  A category already set is replaced; a new one needs a free slot (Max_Option_Category_Priorities).
   --  @relation(FUNC-HELP-009)
   procedure Set_Option_Category_Display_Priority
     (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String; Priority : Integer)
   with
     Pre  =>
       Root /= null
       and then (Option_Category_Priority_Count (Root, Category) = 1
                 or else Option_Category_Priority_Count (Root) < Max_Option_Category_Priorities),
     Post =>
       Option_Category_Priority_Count (Root)
       = Option_Category_Priority_Count (Root)'Old + (1 - Option_Category_Priority_Count (Root, Category)'Old)
       and then Option_Category_Priority_Count (Root, Category) = 1;

   --  Return the display-priority for a command category (0 if not set).
   --  @relation(FUNC-HELP-009)
   function Get_Command_Category_Display_Priority
     (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String) return Integer;

   --  Return the display-priority for an option/flag category (0 if not set).
   --  @relation(FUNC-HELP-009)
   function Get_Option_Category_Display_Priority
     (Root : Root_Command_Access; Category : Aclida.UTF_8.UTF_8_String) return Integer;

   ---------------------------------------------------------------------------
   --  Options Formatter Configuration (Pass B — §4.7) @relation(FUNC-HELP-004)
   ---------------------------------------------------------------------------

   --  Field-identity enum for per-option field selection.
   type Option_Field is
     (Field_Short_Flag,         --  "-v"
      Field_Long_Flag,          --  "--verbose"
      Field_Value_Placeholder,  --  "<VALUE>"  (omitted for flags)
      Field_Description,        --  Right_Column raw text
      Field_Arity,              --  Annot_Arity rendered
      Field_Default,            --  Annot_Default_Value rendered
      Field_Allowed,            --  Annot_Allowed_Values rendered
      Field_Env,                --  Annot_Env rendered
      Field_Deprecated);        --  Annot_Deprecated rendered

   --  Field placement in the rendered entry.
   type Field_Placement is
     (Placement_Left,      --  same line, left column
      Placement_Right,     --  same line, right column
      Placement_New_Line); --  next line, indented to Left_Width

   --  One field specification: which field, where it goes, and its separator.
   --  The separator is text, kept as stored UTF-8 (ADR-0045): clients build a
   --  specification with Make_Option_Field_Spec and read it with Field_Of,
   --  Placement_Of and Separator_Of.
   type Option_Field_Spec is private;

   --  The field of Item.
   function Field_Of (Item : Option_Field_Spec) return Option_Field
   with Global => null;

   --  The placement of Item.
   function Placement_Of (Item : Option_Field_Spec) return Field_Placement
   with Global => null;

   --  The separator emitted before the field of Item, a copy of its octets.
   function Separator_Of (Item : Option_Field_Spec) return Aclida.UTF_8.UTF_8_String
   with Global => null;

   --  The specification of Field, Placement and Separator. Field_Of,
   --  Placement_Of and Separator_Of return them back.
   function Make_Option_Field_Spec
     (Field : Option_Field; Placement : Field_Placement; Separator : Aclida.UTF_8.UTF_8_String) return Option_Field_Spec
   with
     Global => null,
     Post   =>
       Field_Of (Make_Option_Field_Spec'Result) = Field
       and then Placement_Of (Make_Option_Field_Spec'Result) = Placement
       and then Separator_Of (Make_Option_Field_Spec'Result) = Separator;

   Max_Option_Field_Specs : constant := 16;

   type Option_Field_Spec_Array is array (1 .. Max_Option_Field_Specs) of Option_Field_Spec;

   --  Declarative configuration controlling per-option field order/placement.
   --  Length = 0 is treated as "use default" (passes validation).
   type Options_Format_Config is record
      Length : Natural := 0;
      Fields : Option_Field_Spec_Array;
   end record;

   --  Return the canonical default configuration (reproduces pre-redesign layout).
   --  @relation(FUNC-HELP-004)
   function Default_Options_Format_Config return Options_Format_Config;

   --  Structural equality on Options_Format_Config: two configs are equal iff
   --  they have the same Length and the same Fields(1 .. Length) prefix.
   --  Declared explicitly so dotted-prefix calls in client code (without an
   --  enclosing `use type` clause) resolve without ambiguity.
   --  @relation(FUNC-HELP-004)
   overriding
   function "=" (Left, Right : Options_Format_Config) return Boolean;
   pragma Warnings (Off, """=""");

   --  Validate a configuration record (§4.7.4 rules).
   --  @relation(FUNC-HELP-004)
   function Is_Valid_Options_Format_Config (Config : Options_Format_Config) return Boolean;

   --  Store the configuration on the root command.  A configuration that
   --  Is_Valid_Options_Format_Config refuses is not stored: the result is an
   --  error and the previous configuration is kept (llr_12_help.33).
   --
   --  @return Success, or an error naming the refused configuration.
   --  @relation(FUNC-HELP-004)
   function Set_Options_Format_Config
     (Root : Root_Command_Access; Config : Options_Format_Config) return Aclida.CLI.Types.Validation_Result;

   --  Return the active config; if none set, returns Default_Options_Format_Config.
   --  @relation(FUNC-HELP-004)
   function Get_Options_Format_Config (Root : Root_Command_Access) return Options_Format_Config;

   ---------------------------------------------------------------------------
   --  Help Layout, Help Palette and Suggestion Policy
   --  (llr_19_config.3 / .8 / .13)
   ---------------------------------------------------------------------------

   --  Store the per-root help layout.  The layout is copied into a help
   --  document when the document is built, so a document already built keeps
   --  its snapshot.
   --  @param Root   The root command
   --  @param Layout The layout to apply
   procedure Set_Help_Layout (Root : Root_Command_Access; Layout : Aclida.CLI.Help.Help_Layout)
   with Pre => Root /= null;

   --  Return the per-root help layout (Default_Help_Layout when unset).
   --  @param Root The root command
   --  @return The current help layout
   function Get_Help_Layout (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Layout
   with Pre => Root /= null;

   --  Store the per-root help palette.  The palette is copied into a help
   --  document when the document is built, so a document already built keeps
   --  its snapshot.
   --  @param Root   The root command
   --  @param Styles The palette to apply
   procedure Set_Help_Styles (Root : Root_Command_Access; Styles : Aclida.CLI.Help.Help_Styles)
   with Pre => Root /= null;

   --  Return the per-root help palette (assigned by New_Root_Command).
   --  @param Root The root command
   --  @return The current help palette
   function Get_Help_Styles (Root : Root_Command_Access) return Aclida.CLI.Help.Help_Styles
   with Pre => Root /= null;

   --  Store the per-root suggestion policy.  The root reads the policy each
   --  time it computes the suggestions of an unknown command or option.
   --  @param Root   The root command
   --  @param Policy The policy to apply
   procedure Set_Suggestion_Policy (Root : Root_Command_Access; Policy : Aclida.CLI.Suggestions.Suggestion_Policy)
   with Pre => Root /= null;

   --  Return the per-root suggestion policy (Default_Suggestion_Policy when unset).
   --  @param Root The root command
   --  @return The current suggestion policy
   function Get_Suggestion_Policy (Root : Root_Command_Access) return Aclida.CLI.Suggestions.Suggestion_Policy
   with Pre => Root /= null;

   ---------------------------------------------------------------------------
   --  Shell Completion (FUNC-SHELL-001) @relation(FUNC-SHELL-001)
   ---------------------------------------------------------------------------

   --  Disable the built-in completion subcommands.
   --  By default, root commands include a 'completion' subcommand (for
   --  generating shell scripts) and a hidden '__complete' subcommand (for
   --  runtime completion). Call this before Run to remove both.
   --
   --  @param Root The root command
   procedure Disable_Completion (Root : Root_Command_Access);

   --  Returns True if built-in completion subcommands are enabled
   --
   --  @param Root The root command
   --  @return True if completion is enabled
   function Has_Completion (Root : Root_Command_Access) return Boolean;

   ---------------------------------------------------------------------------
   --  Early Exit Detection (testable helper for Run)
   ---------------------------------------------------------------------------

   --  Result of scanning arguments for early-exit flags.
   type Early_Exit_Kind is (Show_Help, Show_Version, Continue);

   --  Scan an explicit argument array for --help/--version early-exit
   --  conditions. Returns Continue if no early exit is needed, or if the
   --  first argument is "__complete" (completion mode bypasses early exit).
   --  Scanning stops at the first "--" delimiter: help/version flags that
   --  follow it are operands, not early-exit requests.
   --  @relation(FUNC-PARSE-006)
   --
   --  This is extracted from Run for unit testability — Ada.Command_Line
   --  cannot be mocked in AUnit tests.
   --
   --  @param Arguments The argument array to scan (without program name)
   --  @param Help_Short Short character for help flag (e.g., 'h')
   --  @param Version_Short Short character for version flag (e.g., 'V')
   --  @return The early exit kind
   function Should_Early_Exit
     (Arguments     : Aclida.Containers.String_Vectors.Vector;
      Help_Short    : Aclida.CLI.Short_Names.Optional_Short_Name;
      Version_Short : Aclida.CLI.Short_Names.Optional_Short_Name) return Early_Exit_Kind;

private

   type Shortcut_Binding (Capacity : Aclida.Containers.String_Vectors.Capacity_Range) is record
      Arguments      : Aclida.Containers.String_Vectors.Vector (Capacity);
      Expanded       : Boolean := False;
      Original_Token : Aclida.UTF_8_Storage.Stored_String;
      Provider_Name  : Aclida.UTF_8_Storage.Stored_String;
      Outcome        : Aclida.CLI.Callback_Outcome.Outcome;
   end record;

   --  The injected-sink Run with the ingress length limit as a parameter (the public
   --  overloads pass Aclida.CLI.Ingress.Argv_Limit). Reached by the framework-internal
   --  Root_Command.Internal.Run_With_Limit, so a test drives the real rejection with a
   --  small limit.
   function Run_With_Limit
     (Root_Cmd : Root_Command_Access;
      Argv     : Aclida.CLI.Native_Vectors.Vector;
      Limit    : Natural;
      Stdout   : aliased in out Aclida.Terminal.Terminal;
      Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code;

   --  Full view of Option_Field_Spec: the separator is stored UTF-8 (ADR-0045).
   type Option_Field_Spec is record
      Field     : Option_Field := Option_Field'First;
      Placement : Field_Placement := Field_Placement'First;
      Separator : Aclida.UTF_8_Storage.Stored_String;
   end record;

   function Field_Of (Item : Option_Field_Spec) return Option_Field
   is (Item.Field);

   function Placement_Of (Item : Option_Field_Spec) return Field_Placement
   is (Item.Placement);

   function Separator_Of (Item : Option_Field_Spec) return Aclida.UTF_8.UTF_8_String
   is (Aclida.UTF_8_Storage.Value (Item.Separator));

   function Make_Option_Field_Spec
     (Field : Option_Field; Placement : Field_Placement; Separator : Aclida.UTF_8.UTF_8_String) return Option_Field_Spec
   is ((Field => Field, Placement => Placement, Separator => Aclida.UTF_8_Storage.To_Stored (Separator)));

   ---------------------------------------------------------------------------
   --  Typed Rule Vector
   ---------------------------------------------------------------------------

   --  Note: Using Ada.Containers.Indefinite_Vectors because Typed_Rule contains
   --  access types (Condition_Interface_Ref, Effect_Interface_Ref). SPARK formal
   --  containers (SPARK.Containers.Formal.Vectors) do not support indefinite types
   --  or access discriminants. The Typed_Rule evaluation logic itself can still be
   --  SPARK-proven separately in its own package.
   --  A registered rule with its declaring command and scope flag
   --  (FUNC-VAL-017, ADR-0034); the registration API stores only
   --  registered Owner values.
   type Constraint_Registration is record
      Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
      Owner       : Aclida.CLI.Command.Command_Id := Aclida.CLI.Command.Command_Id'First;
      Inheritable : Boolean := True;
   end record;

   package Typed_Rule_Vectors is new
     Ada.Containers.Indefinite_Vectors (Index_Type => Positive, Element_Type => Constraint_Registration);

   ---------------------------------------------------------------------------
   --  Metadata Map
   ---------------------------------------------------------------------------

   --  One key-value pair, looked up by the octets of the key (ADR-0045).
   type Metadata_Entry is record
      Key   : Aclida.UTF_8_Storage.Stored_String;
      Value : Aclida.UTF_8_Storage.Stored_String;
   end record;

   --  The entries, in key order: the first Metadata_Used of them are occupied.
   type Metadata_Table is array (1 .. Max_Metadata) of Metadata_Entry;

   subtype Metadata_Used_Count is Natural range 0 .. Max_Metadata;

   --  Category-priority storage (FUNC-HELP-009).
   --  Priority is a lookup attribute on the category, not an ordering of keys.
   type Category_Priority_Entry is record
      Category : Aclida.UTF_8_Storage.Stored_String;
      Priority : Integer := 0;
   end record;

   package Category_Priority_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Category_Priority_Entry);

   ---------------------------------------------------------------------------
   --  Section Customization State
   ---------------------------------------------------------------------------

   --  Bit-set of hidden sections.
   type Section_Kind_Set is array (Aclida.CLI.Help.Section_Kind) of Boolean with Pack;

   --  Per-section renderer overrides (null = use default).
   type Section_Renderer_Map is array (Aclida.CLI.Help.Section_Kind) of Aclida.CLI.Help.Renderer_Func;

   --  Optional ordered section list (stored as a fixed array + length).
   type Section_Order_Storage is array (1 .. Max_Section_Order) of Aclida.CLI.Help.Section_Kind;

   type Section_Order_Holder is record
      Order  : Section_Order_Storage := [others => Aclida.CLI.Help.Section_Custom];
      Length : Natural := 0;
      Set    : Boolean := False;
   end record;

   ---------------------------------------------------------------------------
   --  Custom Argument Storage
   ---------------------------------------------------------------------------

   --  Slots kept for the framework's own declarations: the captured
   --  arguments of the built-in help, completion (shell + --install) and
   --  __complete sub-commands added by Run (4), and of the shortcut add /
   --  remove sub-commands (2).  @relation(FUNC-PARSE-028)
   BUILTIN_DECLARATIONS : constant := 6;

   Max_Custom_Args : constant := MAX_DECLARATIONS + BUILTIN_DECLARATIONS;

   --  Entry pairing an argument with its owning command.
   --  Nullable because the fixed-size array is default-initialized; only
   --  entries 1..Count are valid non-null handles (fallback per ADR-0015).
   --  @relation(FUNC-PARSE-005)
   type Custom_Arg_Entry is record
      Arg        : Aclida.CLI.Arguments.Nullable_Argument_Access;
      Command_Id : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;
   end record;

   type Custom_Arg_Array is array (Positive range <>) of Custom_Arg_Entry;

   --  Run-scoped provider sensitivity, indexed like Custom_Args.Args (1-based).
   --  True when THIS run marked the argument sensitive from a provider's Found
   --  result (llr_20_shell.14).  @relation(FUNC-SHELL-003-E)
   type Provider_Sensitive_Array is array (1 .. Max_Custom_Args) of Boolean;

   type Custom_Args_Record is record
      Args  : Custom_Arg_Array (1 .. Max_Custom_Args);
      Count : Natural := 0;

      --  Entries registered by the application (Add_Argument / Add_Flag /
      --  Add_Option), bounded by MAX_DECLARATIONS.  @relation(FUNC-PARSE-028)
      User_Count : Natural := 0;
   end record;

   ---------------------------------------------------------------------------
   --  Standalone Env Entity Vector  @relation(FUNC-ENV-002)
   ---------------------------------------------------------------------------

   --  Wrapper record: the argument is an opaque handle (ADR-0042), so the record
   --  compares by predefined equality and defaults to No_Handle.
   --  Owner is the declaring command and Inheritable its scope flag
   --  (FUNC-ENV-014); the registration API stores only registered,
   --  non-zero Owner values (default 1 is the first registered command).
   type Env_Entity_Handle is record
      Ptr         : Aclida.CLI.Arguments.Handle.Handle := Aclida.CLI.Arguments.Handle.No_Handle;
      Owner       : Aclida.CLI.Command.Command_Id := Aclida.CLI.Command.Command_Id'First;
      Inheritable : Boolean := True;
   end record;

   package Env_Entity_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Env_Entity_Handle);

   ---------------------------------------------------------------------------
   --  Standalone Value Provider Vector  @relation(FUNC-SHELL-003-B)
   ---------------------------------------------------------------------------

   --  Wrapper record: the provider is an opaque handle (ADR-0042), so the record
   --  compares by predefined equality and defaults to No_Handle.  The
   --  registration API stores only non-null Value_Provider_Access values here.
   type Value_Provider_Handle is record
      Ptr : Aclida.CLI.Value_Providers.Handle.Handle := Aclida.CLI.Value_Providers.Handle.No_Handle;
   end record;

   package Value_Provider_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Value_Provider_Handle);

   ---------------------------------------------------------------------------
   --  Usage Example Vector  @relation(FUNC-HELP-019)
   ---------------------------------------------------------------------------

   --  One usage example and the command it documents.
   type Command_Example is record
      Command_Id : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;
      Example    : Aclida.CLI.Help.Example_Entry;
   end record;

   package Command_Example_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Command_Example);

   --  Standalone Shortcut Provider Vector  @relation(FUNC-SHELL-011)

   --  Wrapper record: the provider is an opaque handle (ADR-0042), so the record
   --  compares by predefined equality and defaults to No_Handle.  The
   --  registration API stores only non-null Shortcut_Provider_Access values here.
   type Shortcut_Provider_Handle is record
      Ptr : Aclida.CLI.Shortcuts.Handle.Handle := Aclida.CLI.Shortcuts.Handle.No_Handle;
   end record;

   package Shortcut_Provider_Vectors is new
     SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Shortcut_Provider_Handle);

   ---------------------------------------------------------------------------
   --  Built-in Surface (each built-in installed once per root)
   ---------------------------------------------------------------------------

   --  Position (1-based) of the framework's built-in help definition in a
   --  command's Option_Vector; 0 = not installed.  A private index, not a
   --  public Option_Def tag, so an application definition can never be
   --  mistaken for the framework's own (follow-up D review).
   type Builtin_Help_Indices is array (Aclida.CLI.Command.Command_Id) of Natural;

   --  Built-in sub-commands and the handles their handlers read.  Run
   --  installs each one at most once, so a second Run on the same root
   --  neither duplicates it nor sees another root's handles (KI-009).  The
   --  help/version sub-commands and the built-in flag spellings re-evaluate
   --  their condition on every Run (W5-Q1, follow-up D).
   type Builtin_Surface is record
      --  Per-built-in "installed once" flags (KI-009).  A registered
      --  built-in is never registered again and never removed.
      Help_Installed       : Boolean := False;
      Version_Installed    : Boolean := False;
      Completion_Installed : Boolean := False;
      Dump_Installed       : Boolean := False;

      --  Index of the built-in help definition in each command's Options
      --  (0 = not installed yet).
      Help_Def_Index : Builtin_Help_Indices := [others => 0];

      --  ID of the built-in version subcommand (No_Command until installed)
      Version_Id : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;

      --  ID of the hidden __dump-registry subcommand, excluded from its own
      --  dump (REQ-IRJSON-008)
      Dump_Id : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;

      --  IDs of the other framework-generated sub-commands (help,
      --  completion, __complete, shortcut), marked "x-aclida-builtin" in
      --  the dump (ADR-0033 §3); No_Command when not registered.
      Help_Id       : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;
      Completion_Id : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;
      Complete_Id   : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;
      Shortcut_Id   : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;

      --  Captured variadic command path for the built-in help subcommand.
      Help_Command_Path_Arg : Aclida.CLI.Arguments.Nullable_Argument_Access := null;

      --  Captured handle for the optional shell argument of the built-in completion subcommand.
      Completion_Shell_Arg : Aclida.CLI.Arguments.Nullable_Argument_Access := null;

      --  Captured handle for the --install flag of the built-in completion subcommand.
      Completion_Install_Flag : Aclida.CLI.Arguments.Nullable_Argument_Access := null;

      --  Captured variadic words for the built-in hidden __complete subcommand.
      Complete_Words_Arg : Aclida.CLI.Arguments.Nullable_Argument_Access := null;

      --  Built-in shortcut subcommand state (llr_20_shell.22), per root: the
      --  provider that "shortcut add" and "shortcut remove" target (last-wins
      --  on each Register_Builtin_Shortcut_Command call) and the two captured
      --  handles of the subcommand's arguments (set once, with its tree).
      Shortcut_Provider         : Aclida.CLI.Shortcuts.Nullable_Shortcut_Provider_Access := null;
      Shortcut_Add_Args_Arg     : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
      Shortcut_Remove_Token_Arg : Aclida.CLI.Arguments.Nullable_Argument_Access := null;
   end record;

   ---------------------------------------------------------------------------
   --  Root Command Type - Private Part
   ---------------------------------------------------------------------------

   --  The identity of the root life that issued the handle and the command's position in the registry
   --  (No_Command for a handle that designates nothing).
   type Command_Handle is record
      Identity : Aclida.CLI.Identities.Root_Identity := Aclida.CLI.Identities.NO_IDENTITY;
      Index    : Aclida.CLI.Command.Command_Id_Extended := Aclida.CLI.Command.No_Command;
   end record;

   type Root_Command is limited record
      --  True between Initialize (or New_Root_Command) and Destroy (Is_Live).
      Live : Boolean := False;

      --  The argument table of the root. Its identity is the root's identity (one identity per life); nothing
      --  is allocated in it before the declarations of the argument handles (KI-051 K4).
      Arena : Aclida.CLI.Argument_Arena.Arena;

      --  Command infrastructure
      Registry : Aclida.CLI.Command.Command_Registry;
      Engine   : Aclida.CLI.Execution.Execution_Engine;
      Root_Id  : Aclida.CLI.Command.Command_Id;

      --  Built-in flags (stored for later access)
      Help_Flag    : Aclida.CLI.Arguments.Flag_Access;
      Version_Flag : Aclida.CLI.Arguments.Flag_Access;

      --  Built-in sub-commands and their captured handles (KI-009)
      Builtins : Builtin_Surface;

      --  Custom flags and options
      Custom_Args : Custom_Args_Record;

      --  Run-scoped provider sensitivity, parallel to Custom_Args.Args (1-based).
      --  True when THIS run marked the argument sensitive from a provider's
      --  Found result (llr_20_shell.14): the effective sensitivity during a run
      --  is the declared flag OR this run-scoped half.  Reset_Run_State clears
      --  it so a later Run on the same root is not over-masked; an argument the
      --  application declared sensitive is never entered here.
      Provider_Sensitive : Provider_Sensitive_Array := [others => False];

      --  Standalone environment variable entities (declaration order preserved)
      --  @relation(FUNC-ENV-002) @relation(FUNC-ENV-013)
      Env_Entities : Env_Entity_Vectors.Vector;

      --  Registered value providers (registration order preserved) @relation(FUNC-SHELL-003-B)
      Value_Providers : Value_Provider_Vectors.Vector;

      --  Registered shell backends (registration order preserved; the four
      --  built-ins are pre-registered by New_Root_Command).  Aliased so the
      --  registry-aware selector and the detector can hold a non-owning
      --  handle to it (`Shell_Backends'Access`, ADR-0015). @relation(FUNC-SHELL-009)
      Shell_Backends : aliased Aclida.CLI.Completion.Shells.Registry.Shell_Backend_Registry;

      --  True once the first Run sealed the shell backend registry
      --  (llr_20_shell.44). @relation(FUNC-SHELL-009)
      Shell_Backends_Sealed : Boolean := False;

      --  Typed constraint rules with their scope, registration order (FUNC-VAL-017)
      Typed_Rules : Typed_Rule_Vectors.Vector;

      --  Metadata
      Version       : Aclida.UTF_8_Storage.Stored_String;
      Authors       : Aclida.Containers.String_Vectors.Vector (Max_Authors);
      Metadata_Map  : Metadata_Table;
      Metadata_Used : Metadata_Used_Count := 0;

      --  Application-level environment variable prefix (FUNC-SHELL-002-B).
      --  Empty = automatic env name derivation disabled. @relation(FUNC-SHELL-002-B)
      Env_Prefix : Aclida.UTF_8_Storage.Stored_String;

      --  Epilogue text displayed at bottom of help output
      Epilogue : Aclida.UTF_8_Storage.Stored_String;

      --  Documentation facts (ADR-0035), in the form the dump emits them:
      --  the application-wide ones and the per-command ones, registration
      --  order (unbounded).  @relation(FUNC-DOCF-001) @relation(FUNC-DOCF-003)
      Info_Docs : Aclida.CLI.Command.Serialization.Info_Doc_Facts;
      Doc_Facts : Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors.Vector;

      --  Generated Environment variables section toggle for help output
      Env_Section_In_Help : Boolean := False;

      --  Include option-linked env vars in the env-var help section
      Show_Option_Env_In_Env_Section : Boolean := False;

      --  Reserved option-bound env category presentation (llr_17_env.22,
      --  per root, ADR-0037): display priority, pin-first and hidden.
      Option_Env_Category_Priority : Integer := 0;
      Option_Env_Category_Pinned   : Boolean := True;
      Option_Env_Category_Hidden   : Boolean := False;

      --  Unknown parameter handling mode (root-level default) @relation(FUNC-PARSE-007)
      Unknown_Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode := Aclida.CLI.Parsing.Parser.Mode_Strict;

      --  Collector mode: warn on a collected surplus argument @relation(FUNC-DIAG-013)
      Collected_Warning : Boolean := True;

      --  Conflict resolution strategy (default: Local_Priority) @relation(FUNC-PARSE-005)
      Conflict : Aclida.CLI.Command.Options.Conflict_Strategy := Aclida.CLI.Command.Options.Local_Priority;

      --  Default occurrence policy for options/flags declared without an
      --  explicit policy (default: Single) @relation(FUNC-PARSE-025)
      Default_Occurrences : Aclida.CLI.Occurrences.Occurrence_Policy := Aclida.CLI.Occurrences.Single;

      --  Whether to display ancestor options in subcommand help (default: True)
      Show_Inherited_Options : Boolean := True;

      --  Usage examples of every command, in declaration order
      --  @relation(FUNC-HELP-019)
      Examples : Command_Example_Vectors.Vector;

      --  Category display priorities (FUNC-HELP-009) @relation(FUNC-HELP-009)
      Command_Category_Priorities : Category_Priority_Vectors.Vector;
      Option_Category_Priorities  : Category_Priority_Vectors.Vector;

      --  Section-level customization (FUNC-HELP-004) @relation(FUNC-HELP-004)
      Section_Order     : Section_Order_Holder;
      Hidden_Sections   : Section_Kind_Set := [others => False];
      Section_Renderers : Section_Renderer_Map := [others => null];

      --  Options formatter configuration (§4.7) @relation(FUNC-HELP-004)
      --  Length = 0 means "use default".
      Opt_Format_Config : Options_Format_Config;

      --  Per-root help layout, help palette and suggestion policy
      --  (llr_19_config.3 / .8 / .13).
      --  Help_Style_Palette is assigned by New_Root_Command to
      --  Default_Help_Styles, not a component default (llr_19_config.13
      --  wording, plan P12).
      Help_Layout_Setting : Aclida.CLI.Help.Help_Layout := Aclida.CLI.Help.Default_Help_Layout;
      Help_Style_Palette  : Aclida.CLI.Help.Help_Styles;
      Suggestion_Settings : Aclida.CLI.Suggestions.Suggestion_Policy :=
        Aclida.CLI.Suggestions.Default_Suggestion_Policy;

      --  Shell completion enabled (FUNC-SHELL-001) @relation(FUNC-SHELL-001)
      Completion_Enabled : Boolean := True;

      --  Registered shortcut providers (registration order preserved) @relation(FUNC-SHELL-011)
      Shortcut_Providers : Shortcut_Provider_Vectors.Vector;

      --  Shortcut expansion gate — false until Enable_Shortcuts is called @relation(FUNC-SHELL-011-A)
      Shortcuts_Enabled : Boolean := False;

      --  Localization seam (FUNC-I18N-001..003) @relation(FUNC-I18N-003)
      --  Host-installed translation callback for framework-rendered
      --  messages (help text and error messages alike); null = identity
      --  (byte-identical default output, FUNC-I18N-003).
      Translator : Aclida.CLI.I18n.Translation_Func := null;

      --  Explicit locale override; empty = environment detection
      --  (LC_ALL > LC_MESSAGES > LANG, normalized, lazily cached)
      --  @relation(FUNC-I18N-002)
      Locale_Override : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored ("");
   end record;
   --  The two stores of a root are separate (ADR-0044 § 8): the legacy store (Custom_Args, whose objects the
   --  application allocated) and the arena (whose objects the root owns). No contract states it in K3: GNATprove
   --  supports no Type_Invariant together with the Default_Initial_Condition of the root, and no public operation
   --  inserts into the arena yet. On the arena side it follows from Owns (a legacy root has NO_IDENTITY); KI-051 K4
   --  handles the legacy side, and K8 removes the legacy store.

   ---------------------------------------------------------------------------
   --  Internal Helpers
   ---------------------------------------------------------------------------

   --  Create the built-in help flag with proper settings
   function Create_Help_Flag return Aclida.CLI.Arguments.Flag_Access;

   --  Create the built-in version flag with proper settings
   function Create_Version_Flag return Aclida.CLI.Arguments.Flag_Access;

   --  Create the built-in version flag without short form (when -V is taken)
   function Create_Version_Flag_Long_Only return Aclida.CLI.Arguments.Flag_Access;

   --  Recursively add help flag to all subcommands in the command tree
   procedure Add_Builtin_Help_Arg_Recursive (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id);

   ---------------------------------------------------------------------------
   --  Built-in Handlers
   ---------------------------------------------------------------------------

   --  The room the built-in installers rely on: each of the three counters still holds the places Run has not
   --  taken yet (Count + Remaining_Builtin_Reserve <= Max).  See the body.
   function Has_Builtin_Room (Root : Root_Command_Access) return Boolean;

   --  Add built-in version subcommand to root
   procedure Add_Builtin_Version_Subcommand (Root : Root_Command_Access)
   with Pre => not Root.Builtins.Version_Installed and then Has_Builtin_Room (Root);

   --  Add built-in '__dump-registry' hidden subcommand to root.
   --  Registers a hidden dev surface that emits the complete Command IR as
   --  an OpenCLI + Aclida superset JSON document to standard output and
   --  exits 0, mirroring the '__complete' built-in pattern (hidden
   --  registration so existing hidden-exclusion paths keep it out of help
   --  and shell-completion output; early-bypass dispatch; document printed
   --  alone; exit code 0; the dump command excludes itself from the emitted
   --  document via Add_Excluded_Command).  Invocation is unconditional in
   --  Run (not gated by Completion_Enabled).  The dispatch handler is
   --  body-internal, like Handle_Complete.
   --  @relation(REQ-IRJSON-008)
   procedure Add_Builtin_Dump_Subcommand (Root : Root_Command_Access)
   with Pre => not Root.Builtins.Dump_Installed and then Has_Builtin_Room (Root);

end Aclida.CLI.Commands.Root_Command;
