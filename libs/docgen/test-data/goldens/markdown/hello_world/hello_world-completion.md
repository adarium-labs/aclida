<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `hello_world completion`

## Usage

```
hello_world completion [SHELL]
```

## Description

Generate shell completion scripts for Bash, Zsh, Fish, or PowerShell.
Usage: \<app\> completion \[SHELL\]

Examples:
  \<app\> completion              Show usage for all shells
  \<app\> completion bash          Output Bash completion script
  \<app\> completion zsh           Output Zsh completion script
  eval "$(\<app\> completion bash)"  Enable completions

## Options

| Option | Description |
| --- | --- |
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
| `shell` | Shell to generate completions for |

## See also

- [`hello_world`](hello_world.md)
- [`hello_world help`](hello_world-help.md)
- [`hello_world version`](hello_world-version.md)
