# Exit Codes Reference

An application documents the exit statuses of each command, and the framework
lists them in the `Exit status:` section of the help, in the `EXIT STATUS`
section of the man page and in the Command IR dump. A declaration is
documentation: the status a run returns comes from the handler
(`Set_Exit_Code`, `Request_Exit`) or from the framework (usage error,
internal error, hook rejection). The framework does not check that the two
match.

Specification: [exit-code declaration tech spec](../../tech-specs/exit-code-declaration.md)
(section 16 for the reserved codes); requirements
[`llr_7_exit_codes`](../../../requirements/llr/llr_7_exit_codes.yaml).

## Types

```ada
--  Aclida.Defaults (re-exported by Aclida.CLI.Commands.Root_Command)
subtype Exit_Code is String_Types.Command_Line.Exit_Status;
Exit_Success       : constant Exit_Code := String_Types.Command_Line.Success;   --  0
Exit_Failure       : constant Exit_Code := String_Types.Command_Line.Failure;   --  1
Exit_Usage_Error   : constant Exit_Code := 2;
Exit_Internal      : constant Exit_Code := 3;
Exit_Hook_Rejected : constant Exit_Code := 4;

function Is_Reserved_Exit_Code (Code : Exit_Code) return Boolean;   --  2, 3, 4, 64, 78

--  Aclida.CLI.Command
type Exit_Code_Style is (Style_None, Style_Plain, Style_Sysexits);
type Exit_Code_Declaration_Status is (Declared, Rejected_Reserved, Rejected_Capacity);
type Exit_Code_Entry is private;   --  the text is UTF-8, held in private storage (ADR-0045)
function Make_Exit_Code_Entry
  (Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String; From_Style : Boolean := False) return Exit_Code_Entry;
function Entry_Code (Item : Exit_Code_Entry) return Exit_Code;
function Entry_Description (Item : Exit_Code_Entry) return Aclida.UTF_8.UTF_8_String;
function Entry_From_Style (Item : Exit_Code_Entry) return Boolean;   --  installed by Set_Exit_Code_Style
type Exit_Code_Entry_Array is array (Natural range <>) of Exit_Code_Entry;
```

## Statuses the Framework Returns

| Status | Name | When |
|--------|------|------|
| `0` | `Exit_Success` | the handler completed without setting a status |
| `2` | `Exit_Usage_Error` | a parse or validation error (`64`, `EX_USAGE`, under `Style_Sysexits`) |
| `3` | `Exit_Internal` | an internal error, under every style |
| `4` | `Exit_Hook_Rejected` | a hook rejected the run (`78`, `EX_CONFIG`, under `Style_Sysexits`) |

Two further statuses come from the operating system, not from a declaration:
they describe how the run's output reached (or failed to reach) its
destination, so they are not listed in the help `Exit status:` section, the
man page's `EXIT STATUS` section or the Command IR dump, and
`Add_Exit_Code` is not involved.

| Status | Meaning | When |
|--------|---------|------|
| `1` | `Exit_Failure` | a write to stdout or stderr failed for an OS reason other than a closed pipe (a full disk on `app > out.json`, an I/O error, a closed descriptor). A diagnostic naming the stream and the OS error is printed first when stderr still works; a run that already failed keeps its own status |
| `141` | `128 + SIGPIPE` | the reader of stdout or stderr closed the pipe (`app` piped into `head -1`). That is normal Unix usage: the sink stops writing, nothing is printed about it, and the run ends quietly with the status a C tool killed by `SIGPIPE` would leave in `PIPESTATUS[0]`; a run that already failed keeps its own status |

The framework writes with the OS write primitive, so its own output is never
buffered; before each such write it flushes the application's `Ada.Text_IO`
buffers (all three flavours, both streams), so a handler's buffered line
cannot appear after a framework diagnostic.

The distinction comes from the `errno` of the failed write (`llr_39_nfr.8`,
`.9`), captured by the small C helper compiled with `aclida_terminal`
(`src/aclida_terminal_errno.c`) in the same call that performs the write:
`errno` is a macro over `__errno_location()` / `__error()`, so it is not
portably importable from Ada, and reading it after the Ada exception handler
runs would risk a stale value. When standard error is itself the failed
stream no diagnostic can be printed, and the exit status is the whole report.

A hook rejection ends the run (llr_3_hooks.14) when a hook returns
`Hook_Error` at `On_Initialize`, `On_Pre_Handler` or `On_Post_Handler`, or
returns `Hook_Short_Circuit` or `Hook_Error` at `On_Pre_Parse`,
`On_Post_Parse` or `On_Validation_Success`. The rejection status is distinct
from the usage-error status, and the run always prints a diagnostic first.
The style that applies is the one of the resolved command once the command
path is known, else the one of the root.

A rejection or a raise at `On_Post_Parse` does not hide a help or version
request (`--help`, `-V`, `help SUB`, `help TOPIC`): the output is written, the
diagnostics follow on standard error in the order they were recorded, and the
exit status is that of the first failure (`llr_7_exit_codes.19`).

## Reserved Codes

The codes the framework emits for its own reasons are **reserved** under every
style: `2`, `3`, `4`, `64` and `78`. An application cannot declare them.
`0`, `1` and `70` stay declarable.

## Declaring Codes

```ada
procedure Add_Exit_Code (Root : Root_Command_Access; Code : Exit_Code; Description : Aclida.UTF_8.UTF_8_String)
with Pre => not Aclida.Defaults.Is_Reserved_Exit_Code (Code);

procedure Add_Exit_Code
  (Root        : Root_Command_Access;
   Code        : Exit_Code;
   Description : Aclida.UTF_8.UTF_8_String;
   Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status);

procedure Add_Exit_Code
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Code : Exit_Code;
   Description : Aclida.UTF_8.UTF_8_String)
with Pre => not Aclida.Defaults.Is_Reserved_Exit_Code (Code);

procedure Add_Exit_Code
  (Root        : Root_Command_Access;
   Id          : Aclida.CLI.Command.Command_Id;
   Code        : Exit_Code;
   Description : Aclida.UTF_8.UTF_8_String;
   Status      : out Aclida.CLI.Command.Exit_Code_Declaration_Status);
```

- The form without `Status` carries a caller-proved precondition: declaring a
  reserved code is a programming error (an `Assertion_Error` at run time with
  assertions on, a proof obligation under SPARK).
- The form with `Status` never fails. A reserved code changes nothing and
  reports `Rejected_Reserved`. A new code on a full table
  (`Max_Exit_Codes` crate configuration variable, default 24) changes nothing
  and reports `Rejected_Capacity`. Any other code is stored and reports
  `Declared`. Use it for codes the application does not know at compile time.
- Redeclaring a code replaces its description.
- The `Id` forms declare on a sub-command. Codes are per command: a command
  does not inherit the codes of its ancestors.

## Conventional Bundles

```ada
function Can_Set_Exit_Code_Style
  (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style) return Boolean;
function Can_Set_Exit_Code_Style
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style)
   return Boolean;
procedure Set_Exit_Code_Style (Root : Root_Command_Access; Style : Aclida.CLI.Command.Exit_Code_Style)
with Pre => Can_Set_Exit_Code_Style (Root, Style);
procedure Set_Exit_Code_Style
  (Root : Root_Command_Access; Id : Aclida.CLI.Command.Command_Id; Style : Aclida.CLI.Command.Exit_Code_Style)
with Pre => Can_Set_Exit_Code_Style (Root, Id, Style);
function Get_Exit_Code_Style (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Style;
function Get_Exit_Codes (Root : Root_Command_Access) return Aclida.CLI.Command.Exit_Code_Entry_Array;
```

- `Style_Plain` installs `0`, `1`, `2`, `3` and `4` with their conventional
  descriptions.
- `Style_Sysexits` installs the BSD sysexits codes `64` .. `78`.
- `Style_None` (the initial state) removes the bundle entries; the help then
  lists only the explicitly declared codes.

`Set_Exit_Code_Style` carries a caller-proved precondition, `Can_Set_Exit_Code_Style`:
the table that results must fit in `Max_Exit_Codes` (crate configuration
variable, default 24, never below 15, the size of `Style_Sysexits`). The table
that results holds the explicit entries, which the style change keeps, plus the
codes of the bundle that no explicit entry declares; the entries of a bundle
installed before do not count, because the change drops them first. A command
with no explicit entry accepts every style. Guard a call whose table may be
nearly full with `if Can_Set_Exit_Code_Style (...) then`.

`Set_Exit_Code_Style` is the only writer of the reserved entries, and the
framework picks its own usage-error and hook-rejection statuses from the
installed style. `Get_Exit_Codes` returns the entries in ascending code
order; the `Id` overloads read a sub-command.

## Example

A complete program that declares codes, returns its own status and rejects a
run from a hook, with its checked output, is in
[How To: Declare Exit Codes](../how-to/declare-exit-codes.md).

## See Also

- [Command API](api-command.md)
- [Generate Man Pages](../how-to/man-pages.md): the `EXIT STATUS` section
- [Help API](api-help.md): `Section_Exit_Codes`
