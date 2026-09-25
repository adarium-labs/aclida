<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->
# `hello_world help`

## Usage

```
hello_world help [COMMAND]...
```

## Description

Display help information for any command.
Usage: \<app\> help \[COMMAND...\]

Examples:
  \<app\> help          Show root help
  \<app\> help remote   Show help for 'remote' command
  \<app\> help remote add   Show help for 'remote add' command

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

## See also

- [`hello_world`](hello_world.md)
- [`hello_world version`](hello_world-version.md)
- [`hello_world completion`](hello_world-completion.md)
