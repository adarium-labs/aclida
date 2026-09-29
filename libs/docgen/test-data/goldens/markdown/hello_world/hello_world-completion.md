<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `hello_world completion`

## Usage

```
hello_world completion [SHELL]
```

## Description

Generate shell completion scripts for Bash, Zsh, Fish, or PowerShell. When SHELL is omitted, the current shell is auto-detected from the environment.

## Options

| Option | Description |
| --- | --- |
| `--install` | Auto-install the completion script to the per-shell XDG path (default: false) |
| `--help, -h` | Display this help message and exit |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--name NAME` | Name to greet (default: World) |
| `--greeting, -g GREETING` | Greeting word to use (default: Hello) |
| `--excited, -e` | Add exclamation mark to the greeting (default: false) |

## Arguments

| Argument | Description |
| --- | --- |
| `shell` | Shell to generate completions for (auto-detected when omitted) |

## Examples

| Example | Description |
| --- | --- |
| `hello_world completion` | Emit the script for the current shell |
| `hello_world completion bash` | Output the Bash completion script |
| `hello_world completion zsh` | Output the Zsh completion script |
| `hello_world completion --install` | Install the script for the current shell |
| `eval "$(hello_world completion bash)"` | Enable completions in the current Bash session |

## See also

- [`hello_world`](hello_world.md)
- [`hello_world help`](hello_world-help.md)
- [`hello_world version`](hello_world-version.md)
