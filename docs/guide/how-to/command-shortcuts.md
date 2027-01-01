# How To: Add Command Shortcuts

A shortcut turns the first word of the command line into several words, before
any parsing. `showcase_app cg database.url` is run as
`showcase_app config get database.url`. Users get short forms of the commands
they type all day, and the application keeps one command tree.

Shortcuts are not command aliases. An alias gives one command another *name*; a
shortcut rewrites the argument vector (`argv`) and can add options and values
(`set-host` expands to `config set host`).

## Problem

You want `app co`, `app st` or `app set-host` to expand to a longer command,
with diagnostics that stay readable, without adding commands to the tree.

## Solution

### 1. Declare a provider at library level

A provider answers "is this word a shortcut?". Aclida ships a
`Static_Shortcut_Provider` (in memory) and a `File_Shortcut_Provider` (backed by a
file; you supply the load and save callbacks, the framework bundles no file
format). Declare the object `aliased` at library level (ADR-0015: the root keeps
only an access value):

```ada
Provider : aliased Aclida.CLI.Shortcuts.Static_Shortcut_Provider :=
  Aclida.CLI.Shortcuts.Make ("myapp.static");

Provider_Ref : constant Aclida.CLI.Shortcuts.Shortcut_Provider_Access := Provider'Access;
```

### 2. Opt in, seed, register

```ada
Root.Enable_Shortcuts (App);

declare
   package Shr renames Aclida.CLI.Shortcuts;
   Cg    : Shr.Token_Vector := Shr.Empty_Tokens;
   Add_R : Shr.Result_Type := Shr.Make_Success;
begin
   Shr.Append (Cg, "config");
   Shr.Append (Cg, "get");
   Shr.Add (Provider, "cg", Cg, Add_R);
end;

Root.Register_Shortcut_Provider (App, Provider_Ref, Reg_Result, Reg_Outcome);

--  Optional: the `shortcut add | remove | list` sub-commands for your users
Root.Register_Builtin_Shortcut_Command (App, Provider_Ref);
```

A complete program is in `libs/cli/examples/command-shortcuts`; the showcase
(`libs/cli/examples/showcase_app`) registers `cg` (`config get`) and `set-host`
(`config set host`).

![Shortcuts](../../assets/shortcuts.png)

## What you get

- **Expansion before parsing.** The rewrite is the first step of `Run`. The
  lexer, the parser, validation and the handlers see the expanded command line
  and know nothing about shortcuts. When shortcuts are off, nothing is scanned.
- **Diagnostics keep the context.** An error is drawn on the *expanded* command
  line, and a note names the shortcut and its provider:

  ```text
  error: unknown option '--bogus'
    |
    | showcase_app config get database.url --bogus
    |                                      ^^^^^^^
    = note: the command line comes from the shortcut 'cg' provided by showcase_app.static
  ```

- **Single pass, no cycles.** A word in an expansion that is itself a shortcut
  is not expanded again, so there is no cycle to detect.
- **Trailing words pass through** unchanged, in order.
- **Several providers.** The first provider that knows the word wins; a provider
  that fails is reported and the next one is tried.
- **Failed saves roll back.** With a `File_Shortcut_Provider`, a failing `Save`
  undoes the in-memory change and the error reaches the caller.
- **Built-in management.** `app shortcut list` prints the mappings,
  `app shortcut add <word> [--] <expansion…>` registers or replaces one,
  `app shortcut remove <word>` deletes it.

## Limits to know

- Each token of an expansion must be at most `Aclida.UTF_8.Substitution.MAX_INPUT_LENGTH`
  octets (715,827,882). `Shr.Append` states this as a precondition, a contract the
  code that builds a token vector must satisfy (and can prove); `Append` does not
  check it at run time. Literal tokens, as in the examples above, satisfy it trivially.
- Only the first word after the program name is a candidate. In
  `showcase_app --verbose cg database.url` the word `cg` is not expanded and the
  usual "unknown command" diagnostic is shown.
- The static provider lives in memory: `shortcut add` changes the running
  process only. Use a `File_Shortcut_Provider` to keep the mappings.
- A shortcut expands to a whole command line, not to one value: a word that
  looks like an option after `shortcut add <word>` is read as an option of
  `shortcut add`, not as part of the expansion. To keep such words, put `--`
  after the word, then the expansion:

  ```sh
  app shortcut add ci -- commit --amend -x
  ```

  The shortcut then expands `app ci` to `app commit --amend -x`. The `--` is
  not stored. Without it, `app shortcut add ci commit --amend` fails with an
  unknown option.

## See also

- [Generate and Install Shell Completions](shell-completions.md).
- Design: `docs/tech-specs/command-shortcuts.md`.
