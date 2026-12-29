# How To: Generate and Install Shell Completions

Aclida generates TAB-completion scripts for **Bash**, **Zsh**, **Fish** and
**PowerShell**, and for any shell the application registers itself. The
script the user installs re-invokes your application on each TAB press (a
runtime callback through the hidden `__complete` sub-command), so completions
always reflect the live command tree: sub-command chains, inherited options,
value hints and custom completion providers.

This guide covers generating a script, installing it, and adding a shell of
your own.

## Problem

You want users to get context-sensitive TAB completion (commands,
sub-commands, options, flags and argument values) by installing one script,
in the conventional location of their shell.

## Solution

Every root command gets a built-in `completion` sub-command on its first
`Run` (call `Root.Disable_Completion (App)` before `Run` to remove it and
`__complete`).

### 1. Generate the script

The shell is the optional positional argument:

```sh
myapp completion bash            # Bash
myapp completion zsh             # Zsh
myapp completion fish            # Fish
myapp completion powershell      # PowerShell (alias accepted: pwsh)
```

Without it, `myapp completion` detects the current shell from the environment
(`SHELL` and the shell's own variables) and prints the script for it. When it
cannot find the shell, or the shell is not supported, it fails with exit
status 1 and a `help:` line that lists the registered shells:

```text
error: cannot find the current shell
  = help: write the name of the shell: 'myapp completion <bash|zsh|fish|powershell>'
```

An unknown shell name is a usage error (exit 2) that lists the allowed values
and suggests the nearest one. `myapp completion --help` lists the shells and
some usage examples.

### 2. Install it

#### Automatic: `--install`

`--install` writes the script for the selected (or detected) shell and creates
the missing directories, then prints the path and the reload step:

```sh
myapp completion --install bash
myapp completion --install zsh
myapp completion --install fish
myapp completion --install          # the detected shell
```

| Shell | Path written by `--install` |
|-------|-----------------------------|
| Bash | `${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/myapp` |
| Zsh | `$HOME/.zfunc/_myapp` (add `~/.zfunc` to `fpath`, then run `compinit`) |
| Fish | `${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/myapp.fish` |
| PowerShell | not supported: append the script to `$PROFILE` by hand |

A registered shell gives its own path (see below).

#### Manual

**Bash**, for the current session or persistently:

```sh
source <(myapp completion bash)
myapp completion bash > "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/myapp"
```

**Zsh**, in a directory on `fpath`:

```sh
mkdir -p ~/.zfunc
myapp completion zsh > ~/.zfunc/_myapp
# in ~/.zshrc, before compinit:
#   fpath=(~/.zfunc "${fpath[@]}")
#   autoload -Uz compinit && compinit
```

**Fish**:

```sh
myapp completion fish > "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/myapp.fish"
# or for the current session:
myapp completion fish | source
```

**PowerShell**:

```powershell
myapp completion powershell >> $PROFILE
```

### 3. Verify it works

![Live TAB completion in Bash](../../assets/completion.png)

On the showcase example, `showcase_app ins<TAB>` completes the command,
`showcase_app install ada --format <TAB><TAB>` lists the allowed values (`json`,
`text`, `yaml`), and `showcase_app tag svc-x --<TAB><TAB>` lists the options of
`tag` together with the inherited ones.

Open a new shell (or re-source) and press TAB. The binary must be on `PATH`
under the name used when the script was generated.

```sh
myapp <TAB>                # sub-commands and global options
myapp proj <TAB>           # nested sub-commands
myapp proj build --<TAB>   # options, including inherited ones
```

## Repeatable and Non-Repeatable Options

Once a non-repeatable option (for example `--verbose`) is on the command line,
it is no longer suggested. An option declared with
`Occurrences => Args.Repeatable` (such as `--tag` in
`libs/cli/examples/completion_demo`) stays in the suggestions.

## Inherited Options in Nested Commands

Inside a chain (`myapp cmd1 cmd2 --<TAB>`), the suggestions are the deepest
command's own options **and** the inheritable options of its ancestors. An
option is inheritable by default; pass `Inheritable => False` to its factory,
or call `Aclida.CLI.Arguments.Set_Inheritable (Arg, False)`, to keep it off
the sub-commands.

## Add a Shell of Your Own

The shells are backends registered on the root command (ADR-0038). The four
built-ins are registered by `New_Root_Command`, in the order Bash, Zsh, Fish,
PowerShell. To add one:

1. derive a backend type from `Aclida.CLI.Completion.Shells.Backend.Shell_Backend`
   and declare one library-level, `aliased` object of it (fragment below);
2. register it with `Root.Register_Shell_Backend (App, Access)` before `Run`
   and check the returned result;
3. run `myapp completion <name>` to see its script.

The signatures (`Register_Shell_Backend`, `Shell_Backend_Count`,
`Shell_Backend_At`) are in the
[Command API reference](../reference/api-command.md#hooks-value-providers-shortcuts-shell-backends).

- Registration returns a result, never raises. It fails when the name or an
  alias collides (case-insensitively) with a registered shell, and after the
  first `Run`. There is no removal or replacement.
- The root keeps only the access value: declare the backend object at library
  level, `aliased`.
- A registered shell is accepted by `completion <name>` and its aliases,
  listed in `completion --help`, in the detection error and in the allowed
  values of the Command IR dump (llr_20_shell.47), and handled by `--install`
  and by detection.

A backend derives from the abstract
`Aclida.CLI.Completion.Shells.Backend.Shell_Backend`. Fragment from
`libs/cli/examples/custom_shell/src/custom_shell_handler.ads` (one
declaration per line there; bodies in the `.adb`):

```ada
type Nu_Backend is new Backend.Shell_Backend with null record;

overriding function Name (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;
overriding function Display_Name (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;
overriding function Description (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;
overriding function Usage_Example
  (Self : Nu_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
overriding function Aliases (Self : Nu_Backend) return Shells.Shell_Name_Array;
overriding function Minimum_Version (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;
overriding function Generate_Script
  (Self : Nu_Backend; App_Name : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;
overriding function Format_Output
  (Self : Nu_Backend; Result : Completion.Completion_Result) return Aclida.UTF_8.UTF_8_String;
overriding function Version_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array;
overriding function Edition_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array;
overriding function Hint_Env_Vars (Self : Nu_Backend) return Shells.Shell_Name_Array;
overriding function Shell_Name_Suffixes (Self : Nu_Backend) return Shells.Shell_Name_Array;
overriding function Detection_Priority (Self : Nu_Backend) return Natural;
overriding function Is_Install_Supported (Self : Nu_Backend) return Boolean;
overriding function Resolve_Install_Path
  (Self            : Nu_Backend;
   App_Name        : Aclida.UTF_8.UTF_8_String;
   Home            : String;
   XDG_Data_Home   : String;
   XDG_Config_Home : String) return Backend.Resolved_Install_Path;
overriding function Reload_Hint (Self : Nu_Backend) return Aclida.UTF_8.UTF_8_String;

Nu        : aliased Nu_Backend;
Nu_Access : constant Backend.Shell_Backend_Access := Nu'Access;
```

and from `custom_shell.adb`:

```ada
Registration : constant Registry.Result_Type := Root.Register_Shell_Backend (App, Handler.Nu_Access);
...
if Registry.Registry_Results.Is_Failure (Registration) then
   --  name/alias collision or late registration
   ...
end if;
Exit_Status := Root.Run (App);
```

With it, `custom_shell completion nu` prints the backend's script,
`completion nushell` selects it by its alias, and the detection error lists it:

```text
error: cannot find the current shell
  = help: write the name of the shell: 'custom_shell completion <bash|zsh|fish|powershell|nu>'
```

## Troubleshooting

* **The script is sourced but TAB does nothing.** The binary must be on `PATH`
  under the name used in `completion <shell>`; the script calls that name
  back.
* **Completions are stale after a change.** The script asks the current binary
  each time; re-run `completion <shell>` only after a rename.
* **Fish shows a value but no description.** A candidate without a
  description is shown bare; that is expected.
* **Zsh: `command not found: compdef`.** Load `compinit` before the script.
* **`completion` without a shell fails.** Detection needs `SHELL` (or the
  shell's own variables); name the shell explicitly.

## See Also

- [Example: `completion_demo`](../../../libs/cli/examples/completion_demo/):
  value hints, completion providers, repeatable and inherited options
- [Example: `custom_shell`](../../../libs/cli/examples/custom_shell/): a
  registered Nushell-like backend
- [ADR-0038](../../adr/0038-application-registered-shell-backends.md),
  [shell-backends tech spec](../../tech-specs/shell-backends.md)
- [Requirements: Shell Integration](../../../requirements/llr/llr_20_shell.yaml):
  `llr_20_shell` (legacy `shell.sdoc` is lineage only)
- [Customize Help Output](customize-help.md)
