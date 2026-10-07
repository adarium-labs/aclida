# How To: Generate and Install Shell Completions

Aclida can generate TAB-completion scripts for **Bash**, **Zsh**, **Fish**, and
**PowerShell** from your command model at build time. The script the user
sources re-invokes your application on each TAB press (a runtime callback),
so completions always reflect the live command tree — including subcommand
chains, inherited options, value hints, and custom completion providers.

This guide covers generating a script, choosing the backend, and installing it
in the modern per-shell locations (XDG-aware for the Unix shells).

## Problem

You want users to get context-sensitive TAB completion — commands,
subcommands, options, flags, and positional-argument values — without asking
them to configure anything beyond sourcing one script. You also want the
installation to land in the conventional, persistent location for each shell,
ideally one that survives across users and machines (XDG paths).

## Solution

The built-in `completion` subcommand prints a ready-to-source script for a
chosen backend. With no backend selected it prints convenient installation
guidance with the per-shell paths.

### 1. Pick the backend

The backend is selected by a single positional argument:

```sh
myapp completion bash            # Bash
myapp completion zsh             # Zsh
myapp completion fish            # Fish
myapp completion powershell      # PowerShell (alias accepted: pwsh)
```

Invoking `myapp completion` with no argument prints the full install
guidance with the per-shell XDG paths instead of a script.
### 2. Install per shell

The guidance (and the examples below) place scripts in the modern XDG-aware
locations by default.

### Auto-install with `--install`

The one-command way: let Aclida write the script for you into the correct
XDG location, creating any missing directories as needed — you don't have to
look up the path or redirect output yourself.

```sh
myapp completion --install bash   # writes to the XDG data home, then reports
myapp completion --install zsh    #   the exact path + the follow-up action
myapp completion --install fish
```

Each run prints the written location and a reload hint (e.g. `source
~/.bashrc`, run `compinit`, or open a new shell). PowerShell is not
auto-installable portably — run `myapp completion powershell` to get the
`$PROFILE` append command instead.

**Bash** — session or persistent (XDG):

```sh
# current session only:
source <(myapp completion bash)

# persistent, XDG data home:
myapp completion bash > "${XDG_DATA_HOME:-$HOME/.local/share}/bash-completion/completions/myapp"
```

**Zsh** — install into a directory on `fpath` (typically `~/.zfunc`):

```sh
mkdir -p ~/.zfunc
myapp completion zsh > ~/.zfunc/_myapp
# ensure ~/.zfunc precedes other dirs and compinit is run, e.g. in ~/.zshrc:
#   fpath=(~/.zfunc "${fpath[@]}")
#   autoload -Uz compinit && compinit
```

**Fish** — drop the file into the Fish completions directory (XDG config):

```sh
myapp completion fish > "${XDG_CONFIG_HOME:-$HOME/.config}/fish/completions/myapp.fish"
# or source directly for the current session:
myapp completion fish | source
```

**PowerShell** — append to your profile (not XDG-governed):

```powershell
myapp completion powershell >> $PROFILE
```

### 3. Verify it works

Open a new shell (or re-source) and press TAB. For the runtime callback to be
invoked, the application binary must be on `PATH` under the same name you used
when generating the script.

```sh
myapp <TAB>        # subcommands + global options
myapp proj <TAB>   # nested subcommands
myapp proj build --<TAB>   # options, including inherited ones
```

## Repeatable vs. non-repeatable options

Once you have typed a non-repeatable option (e.g. `--verbose`), Aclida stops
suggesting it again. A **Repeatable** option (declared with an unbounded
arity, such as `--tag` in the demo) stays in the suggestions so you can supply
it multiple times. This keeps the completion list focused on what is actually
still useful.

## Inherited options in nested commands

When you complete an option inside a nested chain — `myapp cmd1 cmd2 --<TAB>`
— Aclida offers **both** the deepest command's own options **and** options
declared `Inheritable` on ancestor commands along the path. Declare an option
as non-inheritable with `Set_Inheritable (Arg, False)` if it should not
propagate into subcommand completions.

## XDG override

The Bash and Fish examples honor the standard XDG environment variables, so
the targets change automatically when a user overrides them:

```sh
export XDG_DATA_HOME=/custom/share      # bash-completion/... moves under here
export XDG_CONFIG_HOME=/custom/config   # fish/completions/... moves under here
```

Where a shell has no XDG analogue (PowerShell), the platform-native path
(`$PROFILE`) is used instead.

## Troubleshooting

* **Script sources but TAB does nothing.** Confirm the binary is on `PATH`
  under the same name used in the `completion <shell>` command; the generated
  script calls that name back.
* **Completions are stale after you change the app.** The script is a thin
  callback that always asks the *current* binary — you only need to re-run
  `completion <shell>` after a rename, not on every code change.
* **Fish shows a value but no description.** Fish renders the text after a tab
  as the description. Candidates emitted without a description appear bare —
  that is expected.
* **Zsh: `command not found: compdef`.** Ensure `compinit` is loaded (see
  step 2) before sourcing or using the script.

## See Also

- How To: Customize Help Output (planned) — the underlying help pipeline
- [Example: shell completion demo](../../../libs/cli/examples/completion_demo/) — repeatable and inherited options worked through
- [Requirements: Shell Integration](../../../requirements/llr/llr_20_shell.yaml) — `llr_20_shell` (legacy `shell.sdoc` is lineage only)
