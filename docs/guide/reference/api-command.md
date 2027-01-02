# Command API Reference

This page lists the public surface an application uses to declare and run a
command tree. The parameter profiles are copied from the specifications;
contract aspects (`Pre`, `Post`) are shown only where they matter to the
caller, and are otherwise omitted. When this page and a `.ads` disagree, the
`.ads` is right.

| Package | File | Role |
|---------|------|------|
| `Aclida.CLI.Commands.Root_Command` | `libs/cli/src/aclida-cli-commands-root_command.ads` | The application entry point: declarations, metadata, help settings, `Run` |
| `Aclida.CLI.Command` | `libs/cli/src/aclida-cli-command.ads` | The `Command` record of a sub-command and its constructors |
| `Aclida.CLI.Context` | `libs/cli/src/aclida-cli-context.ads` | The `Execution_Context` passed to a handler |
| `Aclida.CLI.Execution` | `libs/cli/src/aclida-cli-execution.ads` | The handler access type |

Related pages: [Help API](api-help.md), [Exit codes](api-exit-codes.md),
[Internationalization](api-i18n.md).

Text parameters of the command, argument and context APIs are
`Aclida.UTF_8.UTF_8_String` (`with Aclida.UTF_8;`, ADR-0045), root-command metadata
setters included (`Set_Version`, `Add_Author`, `Set_Epilogue`, `Set_Metadata`,
`Set_Env_Prefix`, `Set_Locale`).

## Root Command

```ada
type Root_Command is limited private
with Default_Initial_Condition => not Is_Live (Root_Command) and then Is_Reclaimed (Root_Command);
type Root_Command_Access is access all Root_Command;

function New_Root_Command
  (Name        : Aclida.UTF_8.UTF_8_String;
   Description : Aclida.UTF_8.UTF_8_String := "";
   Handler     : Aclida.CLI.Execution.Command_Handler := null) return Root_Command_Access;
```

`Root_Command` is not tagged: call its operations qualified by the package,
`Root.Run (App, ...)`, not in prefixed notation (ADR-0044 § 1). It has no class-wide view and cannot be extended
with new components; deriving from `Root_Command` is outside the supported API.

`New_Root_Command` creates the root and registers the four built-in
completion shell backends (Bash, Zsh, Fish, PowerShell). The first `Run`
installs the rest of the built-in surface: the `--help` / `-h` and
`--version` / `-V` flags, the `help` and `version` sub-commands, the
`completion` and hidden `__complete` sub-commands (unless
`Disable_Completion` was called), and the hidden `__dump-registry`
sub-command. Almost every other operation takes a `Root_Command_Access`.

The built-in `--version` / `-V` is answered only before the first sub-command
word. Below the root, the two spellings bind to a user declaration visible at
that level (inheritance included); otherwise they are unknown options.

### Short option names

A short name is one Unicode code point, `Aclida.CLI.Short_Names.Short_Name`.
`Optional_Short_Name` adds the sentinel `No_Short` for an option with no short
name. The domain is the code points of General_Category `Lu`, `Ll`, `Lt`, `Lm`,
`Lo` or `Nd` in the Unicode Character Database 18.0.0: letters and decimal digits
of any script. So `-v`, `-7` and `-é` are short names; `-@`, `-=`, `-+`, `-#`,
`-!` and `-?` are not, and no declaration can use them.

When a visible declaration already uses `-h`, the built-in help has no short
spelling and stays `--help`. There is no `-?` fallback. The same holds for
`-V` and `--version`.

Two points differ from POSIX `getopt`:

- `-W` is not reserved. POSIX (XBD 12.2, Utility Syntax Guideline 3) reserves
  `-W` for implementation extensions; Aclida accepts it as an ordinary short name.
  An application that wants strictly POSIX option letters avoids `-W`.
- `-o=file` yields the value `file`. `getopt` yields `=file`: the `=` after a
  short name is the separator between the name and its value.

### Running

```ada
subtype Exit_Code is Ada.Command_Line.Exit_Status;

function Run (Root_Cmd : Root_Command_Access) return Exit_Code;
function Run (Root_Cmd : Root_Command_Access; Argv : Aclida.CLI.Native_Vectors.Vector) return Exit_Code;
function Run
  (Root_Cmd : Root_Command_Access;
   Argv     : Aclida.CLI.Native_Vectors.Vector;
   Stdout   : aliased in out Aclida.Terminal.Terminal;
   Stderr   : aliased in out Aclida.Terminal.Terminal) return Exit_Code;
```

- The first form reads `Ada.Command_Line`. The second takes the user tokens
  from `Argv` (no program-name slot). The third also redirects everything the
  framework writes during the call (help, version, completion output,
  diagnostics) to the two sinks; open them with `Aclida.Terminal.Capture`.
  Output that a handler writes itself is not redirected.
- `Argv` is an `Aclida.CLI.Native_Vectors.Vector`: each element holds the native
  octets of one argument, with no UTF-8 requirement, as the operating system
  hands them over. An explicit `Argv` goes through the same ingress as the
  process command line: the text value of an argument has each ill-formed
  sequence replaced by U+FFFD. `Get_Raw_Value` returns the octets the argument received for the value, by
  provenance: the octets of the argument that span the value's own text. So a non-ASCII prefix before the
  value (`--nàme=`), each field of a split value (`--opt=a,b`, empty fields included) and an argument that a
  shortcut passes through keep their received octets. `--name=` followed by `C3 28` gives `C3 28`, and so
  does `--nàme=` followed by `C3 28`. A literal token of a shortcut expansion, an implicit value, a default
  and a value supplied by a provider have no received octets: their raw value is the UTF-8 of their text.
  An element longer than the ingress limit rejects the run before parsing, with
  the usage exit code and the message `argument value exceeds the length limit`.
- `Run` returns the exit status; it does not call
  `Ada.Command_Line.Set_Exit_Status`. The application does:

  ```ada
  Status := Root.Run (App);
  Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
  ```

- `Run` seals the shell-backend registry: `Register_Shell_Backend` fails after
  it.

### Mode

```ada
function Set_Mode
  (Root : Root_Command_Access; Mode : Aclida.CLI.Command.Command_Mode) return Aclida.CLI.Types.Validation_Result;
procedure Set_Direct_Mode (Root : Root_Command_Access);
procedure Set_Hybrid_Mode (Root : Root_Command_Access);
```

`Set_Mode` returns an error for `Mode_Topic`: the root command cannot be a
topic, and its mode stays as it was. Check the result with
`Aclida.CLI.Types.Validation_Results.Is_Err`. `Set_Direct_Mode` and
`Set_Hybrid_Mode` cannot fail.

In direct mode every positional token is an argument value. In hybrid mode
a token is a sub-command when one matches, else an argument value. A root
command that takes positional arguments needs one of the two. The names of
the visible sub-commands still match in direct mode. The built-in `help` and
`version` sub-commands are registered only on a root that declares at least
one sub-command of its own (W5-Q1); a leafless root keeps those words for its
positionals. The built-in `completion` sub-command stays reachable whenever
completion is enabled.

### Arguments, Options and Flags

Factories return captured handles (ADR-0015):
`Aclida.CLI.Types.Constrained.<Family>.Create_Argument` / `Create_Option` /
`Create_Optional_Value_Option` return an `Argument_Access`, and
`Aclida.CLI.Arguments.New_Flag` returns a `Flag_Access`. The families are
`Strings`, `Integers`, `Floats`, `Enumerations`, `Modular`, `Fixed_Point`
and `Booleans` (`libs/cli/src/aclida-cli-types-constrained-*.ads`).

An optional-value option whose bare form binds nothing passes the family's
`No_Implicit_Values` as `Implicit_Values` (ADR-0043 D16). The bare occurrence
is then counted, satisfies `Required`, and is not checked against the arity;
the attached form (`--opt=value`) is still checked.

```ada
procedure Add_Argument (Root : Root_Command_Access; Arg : Aclida.CLI.Arguments.Argument_Access)
with Pre => Has_Declaration_Capacity (Root) and then not Has_Duplicate_Argument (Root, Arg);

procedure Add_Option (Root : Root_Command_Access; Opt : Aclida.CLI.Arguments.Argument_Access)
with Pre => Has_Declaration_Capacity (Root)
            and then not Has_Conflicting_Declaration (Root, Opt)
            and then Aclida.CLI.Arguments.Has_Consistent_Value_Surface (Opt);

procedure Add_Flag (Root : Root_Command_Access; Flag : Aclida.CLI.Arguments.Flag_Access)
with Pre => Flag /= null
            and then Has_Declaration_Capacity (Root)
            and then not Has_Conflicting_Declaration (Root, Aclida.CLI.Arguments.To_Argument_Access (Flag));
```

Each has an overload with a `Command_Id : Aclida.CLI.Command.Command_Id`
parameter after `Root` that registers the handle on a sub-command. Its
precondition also requires `Is_Registered_Command (Root, Command_Id)`: declare on
the ID `Add_Subcommand` returned (or the root's). The preconditions are shown
simplified (the `Add_Option` one raises an `Assertion_Error` that names the
broken value-surface rule).

- `MAX_DECLARATIONS : constant := 64` bounds the application declarations of
  one root, over the whole tree; `Has_Declaration_Capacity` tests it.
- `Has_Conflicting_Declaration` is True when an option or a flag shares a long
  or a short name with one already registered on the same command.
- `Has_Duplicate_Argument` is True when a positional of the same name is
  already registered on the same command.

Standalone environment variables (not bound to an option):

```ada
procedure Add_Environment_Variable
  (Root : Root_Command_Access; Var : Aclida.CLI.Arguments.Argument_Access; Inheritable : Boolean := True);
procedure Add_Environment_Variable
  (Root        : Root_Command_Access;
   Command_Id  : Aclida.CLI.Command.Command_Id;
   Var         : Aclida.CLI.Arguments.Argument_Access;
   Inheritable : Boolean := True);
```

`Var` comes from a `Create_Environment_Variable` factory; see
`libs/cli/examples/env_vars`.

### Sub-commands

A sub-command is an `Aclida.CLI.Command.Command` value built by a
constructor, then registered. Its fields are private: read them with the accessors
(`Get_Name`, `Is_Hidden`, `Subcommand_Count`, ...) and change them with the setters
(`Set_Hidden`, `Set_Category`, `Set_Unknown_Mode`, ...).

```ada
function Make_Command (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command;
function Make_Direct_Command
  (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command;
function Make_Hybrid_Command
  (Name : Aclida.UTF_8.UTF_8_String; Description : Aclida.UTF_8.UTF_8_String := "") return Command;
--  A help-only topic: never has a handler; dispatch prints Long_Description.
function Make_Topic
  (Name             : Aclida.UTF_8.UTF_8_String;
   Description      : Aclida.UTF_8.UTF_8_String := "";
   Long_Description : Aclida.UTF_8.UTF_8_String := "") return Command;
```

```ada
procedure Add_Subcommand (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command);
procedure Add_Subcommand
  (Root : Root_Command_Access; Cmd : in out Aclida.CLI.Command.Command;
   Handler : Aclida.CLI.Execution.Command_Handler);
procedure Add_Subcommand
  (Root     : Root_Command_Access;
   Cmd      : in out Aclida.CLI.Command.Command;
   Child_Id : out Aclida.CLI.Command.Command_Id;
   Handler  : Aclida.CLI.Execution.Command_Handler := null);
procedure Add_Subcommand
  (Root      : Root_Command_Access;
   Parent_Id : Aclida.CLI.Command.Command_Id;
   Cmd       : in out Aclida.CLI.Command.Command;
   Handler   : Aclida.CLI.Execution.Command_Handler := null);
procedure Add_Subcommand
  (Root      : Root_Command_Access;
   Parent_Id : Aclida.CLI.Command.Command_Id;
   Cmd       : in out Aclida.CLI.Command.Command;
   Child_Id  : out Aclida.CLI.Command.Command_Id;
   Handler   : Aclida.CLI.Execution.Command_Handler := null);
```

Every overload that takes a `Handler` has
`Pre => Handler = null or else not Aclida.CLI.Command.Is_Topic_Mode (Cmd)`.
Keep the `Child_Id` to register arguments, constraints, exit codes or nested
sub-commands on that command. Fragment from
`libs/cli/examples/subcommands_app/src/subcommands_app.adb`:

```ada
Get_Cmd : Cmd.Command := Cmd.Make_Command ("get", "Get a configuration value");
Get_Id  : Cmd.Command_Id;
...
Root.Add_Subcommand (App, Get_Cmd, Get_Id, Handlers.Handle_Get'Access);
Root.Add_Option (App, Get_Id, Handlers.Key_Arg);
```

Other operations on the tree:

```ada
procedure Set_Handler (Root : Root_Command_Access; Handler : Aclida.CLI.Execution.Handler_Procedure);
procedure Set_Handler
  (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id;
   Handler : Aclida.CLI.Execution.Handler_Procedure)
with Pre => not Is_Topic_Command (Root, Command_Id);

function Find_Subcommand
  (Root : Root_Command_Access; Name : Aclida.UTF_8.UTF_8_String) return Aclida.CLI.Command.Command_Id_Extended;
function Find_Subcommand
  (Root : Root_Command_Access; Parent_Id : Aclida.CLI.Command.Command_Id; Name : Aclida.UTF_8.UTF_8_String)
   return Aclida.CLI.Command.Command_Id_Extended;
function Subcommand_Count (Root : Root_Command_Access) return Natural;
function Subcommand_Count (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Natural;
function Get_Command_Id (Root : Root_Command_Access) return Aclida.CLI.Command.Command_Id;

function Has_Root (Root : Root_Command_Access) return Boolean;
function Command_Count (Root : Root_Command_Access) return Natural;
function Get_Command
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id) return Aclida.CLI.Command.Command
with Pre => Natural (Id) <= Command_Count (Root);
function Is_Topic_Command (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id) return Boolean;

procedure Set_Category
  (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id;
   Category : Aclida.CLI.Arguments.Category_Access);
```

`Find_Subcommand` returns `Aclida.CLI.Command.No_Command` (0) when no command
matches. On a `Command` record before registration: `Add_Alias`,
`Set_Hidden`, `Set_Deprecated`, `Set_Long_Description`, `Set_Category`.

### Constraints

```ada
procedure Add_Constraint (Root : Root_Command_Access; Rule : Aclida.CLI.Validation.Typed_Rules.Typed_Rule);
procedure Add_Constraint
  (Root        : Root_Command_Access;
   Command_Id  : Aclida.CLI.Command.Command_Id;
   Rule        : Aclida.CLI.Validation.Typed_Rules.Typed_Rule;
   Inheritable : Boolean := True);
```

The first form is global. The second is evaluated when the resolved command is
`Command_Id` or, when `Inheritable`, one of its descendants; its precondition
requires that every argument the rule names is registered and visible from
`Command_Id`. See [Validate User Input](../how-to/validate-input.md).

### Parsing Policies

```ada
procedure Set_Unknown_Parameter_Mode
  (Root : Root_Command_Access; Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode);
procedure Set_Unknown_Parameter_Mode
  (Root : Root_Command_Access; Command_Id : Aclida.CLI.Command.Command_Id;
   Mode : Aclida.CLI.Parsing.Parser.Unknown_Parameter_Mode);
procedure Set_Collected_Argument_Warning (Root : Root_Command_Access; Enabled : Boolean);
procedure Set_Conflict_Strategy (Root : Root_Command_Access; Strategy : Aclida.CLI.Command.Options.Conflict_Strategy);
procedure Set_Default_Occurrence_Policy
  (Root : Root_Command_Access; Policy : Aclida.CLI.Occurrences.Occurrence_Policy);
```

The default occurrence policy is `Single` (a repeated option is a usage
error); `Repeatable` and `Last_Wins` are the alternatives. An option declared
with `Occurrences => Root_Default` follows it.

### Application Metadata

```ada
procedure Set_Version (Root : Root_Command_Access; Version : Aclida.UTF_8.UTF_8_String);
procedure Set_Authors (Root : Root_Command_Access; Authors : Aclida.Containers.String_Vectors.Vector);
procedure Add_Author (Root : Root_Command_Access; Author : Aclida.UTF_8.UTF_8_String);
procedure Set_Long_Description (Root : Root_Command_Access; Long_Description : Aclida.UTF_8.UTF_8_String);
procedure Set_Epilogue (Root : Root_Command_Access; Epilogue : Aclida.UTF_8.UTF_8_String);
procedure Set_Metadata (Root : Root_Command_Access; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String);
procedure Set_Env_Prefix (Root : Root_Command_Access; Prefix : Aclida.UTF_8.UTF_8_String);
```

With a non-empty prefix, an option without an explicit environment name reads
`<PREFIX>_<LONG_NAME>` (upper case, `-` replaced by `_`).

Documentation facts, emitted in the Command IR dump and the `aclida-doc`
pages but not in `--help` (ADR-0035): `Set_License`, `Set_Contact`,
`Set_Man_Section`, `Set_Man_Title`, `Set_Man_Source`, `Set_Man_Manual`, and,
per command, `Add_See_Also`, `Add_File`, `Add_Standard`, `Set_Bugs`,
`Set_History`, `Add_Custom_Section`. See
[Generate Man Pages](../how-to/man-pages.md).

### Hooks, Value Providers, Shortcuts, Shell Backends

```ada
procedure Register_Global_Hook
  (Root : Root_Command_Access; Hook_Point : Aclida.CLI.Hooks.Hook_Point_Name;
   Hook : Aclida.CLI.Hooks.Hook_Procedure; Priority : Natural := 100);
procedure Register_Hook
  (Root : Root_Command_Access; Hook_Point : Aclida.CLI.Hooks.Hook_Point_Name;
   Hook : Aclida.CLI.Hooks.Hook_Procedure; Command_Id : Aclida.CLI.Command.Command_Id;
   Priority : Natural := 100);
procedure Register_Value_Provider
  (Root : Root_Command_Access; Provider : Aclida.CLI.Value_Providers.Value_Provider_Access);
procedure Enable_Shortcuts (Root : Root_Command_Access);
procedure Register_Shortcut_Provider
  (Root : Root_Command_Access; Provider : Aclida.CLI.Shortcuts.Shortcut_Provider_Access;
   Result : out Aclida.CLI.Shortcuts.Result_Type;
   Outcome : out Aclida.CLI.Callback_Outcome.Outcome);
function Register_Shell_Backend
  (Root : Root_Command_Access; Backend : Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access)
   return Aclida.CLI.Completion.Shells.Registry.Result_Type;
function Shell_Backend_Count (Root : Root_Command_Access) return Natural;
function Shell_Backend_At
  (Root : Root_Command_Access; Index : Positive) return Aclida.CLI.Completion.Shells.Backend.Shell_Backend_Access;
procedure Disable_Completion (Root : Root_Command_Access);
```

The framework keeps only the access values: hooks, providers and backends
must be declared at library level or allocated (ADR-0015). Examples:
`hook_points`, `value-provider-dotenv`, `command-shortcuts`, `custom_shell`.
The shell backends are described in
[Generate Shell Completions](../how-to/shell-completions.md).

### Help Settings

`Generate_Help`, section order, visibility, per-section renderers, category
display priorities, the help layout and the palette are described in the
[Help API](api-help.md). Usage examples (`Add_Example`, `Example_Count`,
`Example_At`) are there too. Exit-code declarations are in
[Exit codes](api-exit-codes.md); the translation seam in
[Internationalization](api-i18n.md).

## Handler

```ada
--  Aclida.CLI.Execution
type Handler_Procedure is access procedure (Context : in out Ctx.Execution_Context);
subtype Command_Handler is Handler_Procedure;
```

A handler reads argument values through its captured handles, never through
the context (ADR-0015).

## Execution Context

`Aclida.CLI.Context.Execution_Context` carries the command identity and the
execution state into the handler. It does not carry argument values.

Command identity:

```ada
function Get_Command_Id (Ctx : Execution_Context) return Cmd.Command_Id_Extended;
function Get_Command_Name (Ctx : Execution_Context) return Aclida.UTF_8.UTF_8_String;
function Get_Command_Path (Ctx : Execution_Context) return Cmd.Command_Path;
function Get_Path_Depth (Ctx : Execution_Context) return Natural;
```

`Root.Get_Path_String (Root_Cmd, Context)` returns the path as text
(`"myapp remote add"`).

Exit status and errors:

```ada
procedure Set_Exit_Code (Ctx : in out Execution_Context; Exit_Code : Integer);
procedure Request_Exit (Ctx : in out Execution_Context; Exit_Code : Integer := 0);
procedure Set_Error (Ctx : in out Execution_Context; Message : Aclida.UTF_8.UTF_8_String);
procedure Report (Ctx : in out Execution_Context; D : Aclida.CLI.Diagnostics.Diagnostic);
procedure Report_Error
  (Ctx : in out Execution_Context; Handle : Aclida.CLI.Arguments.Argument_Access; Message : Aclida.UTF_8.UTF_8_String);
```

`Report` renders an application diagnostic on standard error after the
handler returns; an error sets the exit status (the one on the diagnostic,
else the usage-error status of the root). `Report_Error` builds one with a
primary span on the token of `Handle`.

Unknown parameters (collector mode) and metadata:

```ada
function Unknown_Parameter_Count (Ctx : Execution_Context) return Natural;
function Get_Unknown_Parameter (Ctx : Execution_Context; Index : Positive) return AST.Unknown_Parameter;
function Metadata_Count (Ctx : Execution_Context) return Natural;  --  at most Max_Metadata
function Has_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Boolean;
function Get_Metadata (Ctx : Execution_Context; Key : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
procedure Set_Metadata
  (Ctx : in out Execution_Context; Key : Aclida.UTF_8.UTF_8_String; Value : Aclida.UTF_8.UTF_8_String)
with Pre => Has_Metadata (Ctx, Key) or else Metadata_Count (Ctx) < Max_Metadata;
```

Level-aware option lookup: `Get_Option (Ctx, Name, Strategy)`,
`Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option` and
`Get_Option_Chain` remain on the context for per-level option history, which
the captured handles do not expose yet. They take an option name; there is no
by-name accessor without a strategy or a level (FUNC-ECN-010). Under `Last_Wins`
they see the last occurrence only, as the handles already report it
([ADR-0043](../../adr/0043-option-occurrence-state-and-registry-queries.md)).

The result of these lookups is the private type `Option_Result`. Read it with:

```ada
function On_Command_Line (Result : Option_Result) return Boolean;  --  the command line supplied the option
function Has_Bound_Value (Result : Option_Result) return Boolean;   --  a value is bound (a bare occurrence with no implicit value has none)
function State (Result : Option_Result) return Aclida.CLI.Value_State.Value_State;
function Source (Result : Option_Result) return Aclida.CLI.Value_Source.Value_Source;  --  CLI for every result
function Get_Value (Result : Option_Result) return Aclida.UTF_8.UTF_8_String;  --  requires Has_Bound_Value
```

`Found` and `Has_Value` on the result are removed: use `On_Command_Line` to
test that the option was given, and `Has_Bound_Value` before `Get_Value`.

## See Also

- [Getting Started](../tutorials/01-getting-started.md)
- [`libs/cli/examples/README.md`](../../../libs/cli/examples/README.md): one
  example per area
- [ADR-0013](../../adr/0013-root-command-entry-point.md),
  [ADR-0015](../../adr/0015-ban-name-and-index-lookups-in-handlers.md)
- [Validation API](api-validation.md): typed factories, validators and rules
