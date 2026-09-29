<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `hello_world help`

## Usage

```
hello_world help [COMMAND]...
```

## Description

Display help information for any command.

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
| `command` | Command path to show help for (variadic) |

## Examples

| Example | Description |
| --- | --- |
| `hello_world help` | Show the help of the program |
| `hello_world help COMMAND` | Show the help of a command |
| `hello_world help COMMAND SUBCOMMAND` | Show the help of a nested command |

## See also

- [`hello_world`](hello_world.md)
- [`hello_world version`](hello_world-version.md)
- [`hello_world completion`](hello_world-completion.md)
