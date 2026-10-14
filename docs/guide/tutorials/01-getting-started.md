# Tutorial: Getting Started

In this tutorial you build a small command-line program, `hello_cli`, with
Aclida. It takes a positional argument, a typed option and a flag, and it gets
`--help`, `--version` and error messages from the framework.

The program is the same pattern as the reference example
[`libs/cli/examples/hello_world`](../../../libs/cli/examples/hello_world/), and
it borrows from [`positional_args_demo`](../../../libs/cli/examples/positional_args_demo/),
[`options_demo`](../../../libs/cli/examples/options_demo/) and
[`flags_demo`](../../../libs/cli/examples/flags_demo/).

## What You'll Learn

- Add Aclida to an Alire crate
- Declare a root command
- Declare a positional argument, a typed option and a flag as captured handles
- Read the parsed values in a handler through those handles
- Run the command and return its exit status
- Read the generated `--help` and the error messages

## Prerequisites

- GNAT with Ada 2022 support (the project uses GNAT 16)
- Alire (`alr`)
- `bash`, `git` and HTTPS access to GitHub (Step 2 fetches six public
  repositories)
- A copy of the Aclida repository (Step 2)

## Step 1: Create a New Project

```bash
alr init --bin hello_cli
cd hello_cli
```

## Step 2: Get Aclida and Its Sibling Checkouts

The library crate is `aclida_cli` (`libs/cli/alire.toml`). It is **not
published** in the Alire index yet (version `0.1.0-dev`), so you use it from
a local copy of the repository.

The Aclida crates pin six pre-release dependencies by relative path
(`../../../<name>` in `libs/*/alire.toml`). Alire resolves these pins as
soon as you add `aclida_cli` to your crate, so the six checkouts must exist
**before** Step 3; otherwise `alr with` fails with
`Pin path is not a valid directory: <parent>/anystring`. They live next to
the Aclida copy, in the same parent directory:

```mermaid
flowchart TD
    Parent["parent directory"]
    Parent --> Aclida["aclida/: the Aclida repository"]
    Parent --> Anystring["anystring/"]
    Parent --> Functional["functional/"]
    Parent --> Radix["radix_literals/"]
    Parent --> Termicap["termicap/"]
    Parent --> Umwi["umwi/"]
    Parent --> Vss["vss_text/"]
```

Put the repository at `<parent>/aclida`, then let its script fetch the six
siblings at their published commits:

```bash
cd <parent>/aclida
bash tools/ci/checkout-siblings.sh
```

The script reads [`tools/ci/siblings.txt`](../../../tools/ci/siblings.txt)
(one `name|remote|commit` row per sibling), creates or fetches
`<parent>/<name>` for each row, checks out the pinned commit, and checks that
the commit belongs to a branch or tag of the remote. It prints
`ok     <name> @ <commit>` per sibling and exits with 0, or with 1 when a
commit cannot be fetched or verified. It is idempotent: run it again after
pulling a new `siblings.txt`. The pins at the time of writing:

| Sibling | Remote | Commit |
|---------|--------|--------|
| `anystring` | `https://github.com/adarium-labs/anystring.git` | `648d2cf` |
| `umwi` | `https://github.com/mosteo/umwi.git` | `9b9bd64` |
| `radix_literals` | `https://github.com/adarium-labs/radix_literals.git` | `026e1ba` |
| `termicap` | `https://github.com/adarium-labs/termicap.git` | `2883ec6` |
| `functional` | `https://github.com/abitofhelp/functional.git` | `9795914` |
| `vss_text` | `https://github.com/AdaCore/vss-text.git` | `7dd4c48` |

`SIBLINGS_DIR=<dir>` makes the script place the checkouts in `<dir>`
instead; it then also creates symbolic links `<parent>/<name>` to them,
replacing links of the same name.

## Step 3: Add the Aclida Dependency

Back in your crate, pin `aclida_cli` to the copy by path:

```bash
cd /path/to/hello_cli      # your crate from Step 1
alr with aclida_cli --use=<parent>/aclida/libs/cli
```

Alire adds the dependency and the pin to your `alire.toml` (with the path
written relative to your crate):

```toml
[[depends-on]]
aclida_cli = "~0.1.0-dev"

[[pins]]
aclida_cli = { path='<parent>/aclida/libs/cli' }
```

The Aclida specifications use Ada 2022 syntax, and the switches that
`alr init` generates do not select Ada 2022. Add `-gnat2022` to the compiler
switches in `hello_cli.gpr`:

```ada
   package Compiler is
      for Default_Switches ("Ada") use Hello_Cli_Config.Ada_Compiler_Switches & ("-gnat2022");
   end Compiler;
```

## Step 4: Declare the Arguments as Captured Handles

Aclida never looks an argument up by name or by index in a handler
([ADR-0015](../../adr/0015-ban-name-and-index-lookups-in-handlers.md)).
You create each argument once with a factory, keep the returned access value
(the *captured handle*), register it on the command, and read the parsed value
through the same handle.

The handles and the handler must be declared at library level: the root
command stores access values to them. Create `src/hello_cli_handles.ads`:

```ada
with Aclida.CLI.Arguments;
with Aclida.CLI.Context;
with Aclida.CLI.Types.Constrained.Integers;
with Aclida.CLI.Types.Constrained.Strings;
with String_Types; use String_Types;

package Hello_CLI_Handles is

   package Args renames Aclida.CLI.Arguments;

   --  One instance of a constrained-type generic per value type.
   type Repeat_Count is range 1 .. 5;
   package Strings is new Aclida.CLI.Types.Constrained.Strings;
   package Counts is new
     Aclida.CLI.Types.Constrained.Integers (T => Repeat_Count);

   --  Positional argument: [name], optional (0 or 1 value).
   Name_Arg : constant Args.Argument_Access :=
     Strings.Create_Argument
       (Name        => To_String_Type ("name"),
        Description => To_String_Type ("Name to greet"),
        Arity_In    => Args.Optional_Single_Arity);

   --  Typed option: --times / -t, an integer in 1 .. 5, default 1.
   Times_Opt : constant Args.Argument_Access :=
     Counts.Create_Option
       (Long_Name   => To_String_Type ("times"),
        Short_Name  => 't',
        Description => To_String_Type ("How many times to greet"),
        Default     => 1);

   --  Boolean flag: --shout / -s (also accepts --no-shout).
   Shout_Flag : constant Args.Flag_Access :=
     Args.New_Flag
       (Long_Name   => To_String_Type ("shout"),
        Short_Name  => 's',
        Description => To_String_Type ("Greet in upper case"));

   --  The handler of the root command.
   procedure Greet (Context : in out Aclida.CLI.Context.Execution_Context);

end Hello_CLI_Handles;
```

- `String_Type` is the string type of the `anystrings` crate (ADR-0006).
  Every public Aclida API takes it; `To_String_Type` converts a literal.
- `Aclida.CLI.Types.Constrained.Strings` and `...Integers` are generics.
  Their factories (`Create_Argument`, `Create_Option`) return an
  `Argument_Access`, and their accessors (`Has_Value`, `Get_Value`) return
  the typed value. The integer range of `Repeat_Count` is checked by the
  parser.
- `Aclida.CLI.Arguments.New_Flag` returns a `Flag_Access`. A flag is
  negatable by default (`--no-shout`); pass `No_Negation => True` to turn
  that off.

## Step 5: Write the Handler

The handler has the profile of `Aclida.CLI.Execution.Handler_Procedure`:
`procedure (Context : in out Execution_Context)`. It reads the values through
the handles, never through the context. Create `src/hello_cli_handles.adb`:

```ada
with Ada.Characters.Handling;
with Ada.Text_IO;

package body Hello_CLI_Handles is

   procedure Greet (Context : in out Aclida.CLI.Context.Execution_Context) is
      pragma Unreferenced (Context);

      --  Read every value through its captured handle (ADR-0015).
      Name  : constant String :=
        (if Strings.Has_Value (Name_Arg)
         then To_Latin_1 (Strings.Get_Value (Name_Arg))
         else "World");
      Times : constant Repeat_Count := Counts.Get_Value (Times_Opt);
      Text  : constant String := "Hello, " & Name & "!";
   begin
      for I in 1 .. Times loop
         if Args.Get_Flag (Shout_Flag) then
            Ada.Text_IO.Put_Line (Ada.Characters.Handling.To_Upper (Text));
         else
            Ada.Text_IO.Put_Line (Text);
         end if;
      end loop;
   end Greet;

end Hello_CLI_Handles;
```

`Counts.Get_Value` has the precondition `Has_Value`; the option declares a
default, so it always holds a value. `Args.Get_Flag` returns the value of the
flag (`False` after `--no-shout`), not only whether it was given.

## Step 6: Declare the Root Command and Run It

Replace `src/hello_cli.adb`:

```ada
with Ada.Command_Line;

with Aclida.CLI.Commands.Root_Command;
with Hello_CLI_Handles;
with String_Types; use String_Types;

procedure Hello_CLI is

   package Root renames Aclida.CLI.Commands.Root_Command;
   package Handles renames Hello_CLI_Handles;

   App : constant Root.Root_Command_Access :=
     Root.New_Root_Command
       (Name        => To_String_Type ("hello_cli"),
        Description => To_String_Type ("A friendly greeting application"),
        Handler     => Handles.Greet'Access);

   Status : Root.Exit_Code;

begin
   Root.Set_Version (App, To_String_Type ("0.1.0"));

   --  Positional tokens are argument values, not sub-command names.
   Root.Set_Direct_Mode (App);

   --  Register the captured handles: the parser writes into these objects.
   Root.Add_Argument (App, Handles.Name_Arg);
   Root.Add_Option (App, Handles.Times_Opt);
   Root.Add_Flag (App, Handles.Shout_Flag);

   Status := Root.Run (App);
   Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Exit_Status (Status));
end Hello_CLI;
```

- `New_Root_Command` creates the root command. The first `Run` installs the
  built-in `--help` / `-h` and `--version` / `-V` flags and the built-in
  `help`, `version` and `completion` sub-commands.
- `Set_Direct_Mode` makes a positional token an argument value. Without it,
  the root command reads the first positional token as a sub-command name.
- `Add_Argument`, `Add_Option` and `Add_Flag` register the handles. Their
  preconditions reject a second declaration of the same name.
- `Run` reads `Ada.Command_Line`, parses, validates, calls the handler and
  returns the exit status. It does not set the process status itself.

## Step 7: Build and Run

```bash
alr build
./bin/hello_cli
```

```text
Hello, World!
```

With an argument, the option and the flag:

```bash
./bin/hello_cli Alice --times 3
```

```text
Hello, Alice!
Hello, Alice!
Hello, Alice!
```

```bash
./bin/hello_cli Alice -s -t 2
```

```text
HELLO, ALICE!
HELLO, ALICE!
```

```bash
./bin/hello_cli --version
```

```text
hello_cli 0.1.0
```

## Step 8: Read the Generated Help

```bash
./bin/hello_cli --help
```

```text
hello_cli: A friendly greeting application
version: 0.1.0

Usage: hello_cli [OPTIONS] [COMMAND] [name]

Arguments:
  [name]  Name to greet  (optional)

Options:
  -t, --times <TIMES>  How many times to greet  [default: 1]  Allowed: [1 .. 5]
  -s, --[no-]shout     Greet in upper case  [default: false]
  -h, --help           Display this help message and exit
  -V, --version        Display version information and exit

Commands:
  help        Display help for a command
  version     Display version information
  completion  Generate shell completion scripts
```

The `Commands:` section lists the built-in sub-commands. Their names win over
the positional argument: `./bin/hello_cli version` prints the version, it does
not greet "version".

## Step 9: Exit Status and Error Messages

`Run` returns `0` when the handler completes. A usage error returns `2`
(`Root.Exit_Usage_Error`), and the framework writes the diagnostic on standard
error. The parser checks the range of `--times`:

```bash
./bin/hello_cli --times 9; echo "exit: $?"
```

```text
error: value '9' is not an integer in the range 1 .. 5
  |
  | hello_cli --times 9
  |           ------- ^
exit: 2
```

A misspelt option gets a suggestion:

```bash
./bin/hello_cli --tims 2; echo "exit: $?"
```

```text
error: unknown option '--tims'
  |
  | hello_cli --tims 2
  |           ^^^^^^
  = help: a similar option exists: '--times'
exit: 2
```

An option is accepted once by default (the occurrence policy `Single`), so a
repeated `--times` is a usage error, and so is an empty value (`--times=`):

```text
$ ./bin/hello_cli --times 2 --times 3; echo "exit: $?"
error: option '--times' cannot be used more than once
  |
  | hello_cli --times 2 --times 3
  |           -------   ^^^^^^^ second occurrence
  |           |
  |           first occurrence
  = help: remove one of them
exit: 2
$ ./bin/hello_cli --times=; echo "exit: $?"
error: value '' is not an integer in the range 1 .. 5
  |
  | hello_cli --times=
  |           -------^
exit: 2
```

A handler sets its own exit status with
`Aclida.CLI.Context.Set_Exit_Code (Context, Code)`. The exit codes the
application documents in its help are declared with `Root.Add_Exit_Code`;
see [Exit codes](../reference/api-exit-codes.md).

> Verified: this program was built against `libs/cli` with `alr build`
> (exit 0), and every output above was checked with `bbt --exact_match`. The
> setup of Steps 2 and 3 was also checked from a fresh copy whose siblings
> were fetched by `tools/ci/checkout-siblings.sh` (exit 0, then `alr build`
> exit 0).

## What's Next?

- [Command API Reference](../reference/api-command.md): the full root-command
  surface (sub-commands, metadata, help customization)
- [Validate User Input](../how-to/validate-input.md): relationships and
  validators
- [`libs/cli/examples/`](../../../libs/cli/examples/README.md): 26 example
  programs, from `hello_world` to `showcase_app`
- Adding Options (planned)
- Sub-commands (planned)
