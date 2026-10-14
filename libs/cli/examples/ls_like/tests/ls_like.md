# Feature: ls_like — an ls-like directory listing

End-to-end scenarios for `ls_like` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.
`| cat -e` marks each line end with `$`, which makes trailing spaces visible.

`ls_like` declares no sub-command of its own, so `help` and `version` are
ordinary directory operands, not built-in commands (W5-Q1); the scenario
below covers that.

## Background:

- Given the new directory `scratch`
- And the directory `scratch/sub`
- And the file `scratch/b.txt` containing `b`
- And the file `scratch/a.txt` containing `a`
- And the file `scratch/.hidden` containing `h`
- And the new directory `scratch2`
- And the file `scratch2/x.txt` containing `x`

## Scenario: help and version are ordinary operands (W5-Q1)

- When I run `sh -c "./bin/ls_like help; echo exit: $?"`
- Then the output contains `ls_like: cannot access 'help': not a readable directory`
- And the output contains `exit: 2`
- And the output does not contain `Usage:`
- When I run `sh -c "./bin/ls_like version; echo exit: $?"`
- Then the output contains `ls_like: cannot access 'version': not a readable directory`
- And the output contains `exit: 2`

## Scenario: a directory is listed on one line, sorted, without trailing space

- When I run `sh -c "./bin/ls_like scratch | cat -e"`
- Then the output is `a.txt b.txt sub$`

## Scenario: dot entries are listed only with -a

- When I run `sh -c "./bin/ls_like -a scratch | cat -e"`
- Then the output is `. .. .hidden a.txt b.txt sub$`
- When I run `./bin/ls_like --all scratch`
- Then the output is `. .. .hidden a.txt b.txt sub`
- When I run `./bin/ls_like --no-all scratch`
- Then the output is `a.txt b.txt sub`

## Scenario: -1 lists one entry per line

- When I run `./bin/ls_like -1 scratch`
- Then I get no error
- And the output is
```
a.txt
b.txt
sub
```

## Scenario: -a and -1 combine

- When I run `./bin/ls_like -a1 scratch`
- Then I get no error
- And the output is
```
.
..
.hidden
a.txt
b.txt
sub
```

## Scenario: several directories are listed under headers

- When I run `./bin/ls_like scratch scratch2`
- Then I get no error
- And the output is
```
scratch:
a.txt b.txt sub

scratch2:
x.txt
```

## Scenario: without an argument the current directory is listed

- When I run `./bin/ls_like`
- Then I get no error
- And the output contains `alire.toml`
- And the output contains `scratch`
- And the output does not contain `.gitignore`
- When I run `./bin/ls_like -a`
- Then the output contains `.gitignore`

## Scenario: an unreadable operand is reported and the others are still listed

- When I run `sh -c "./bin/ls_like nonexistent scratch; echo exit: $?"`
- Then the output contains `ls_like: cannot access 'nonexistent': not a readable directory`
- And the output contains `scratch:`
- And the output contains `a.txt b.txt sub`
- And the output contains `exit: 2`
- And the output does not contain `Internal error`

## Scenario: a regular file is not a readable directory

- When I run `sh -c "./bin/ls_like scratch/b.txt; echo exit: $?"`
- Then the output contains `ls_like: cannot access 'scratch/b.txt': not a readable directory`
- And the output contains `exit: 2`

## Scenario: an unknown option is a usage error

- When I run `sh -c "./bin/ls_like -l scratch; echo exit: $?"`
- Then the output is
```
error: unknown option '-l'
  |
  | ls_like -l scratch
  |         ^^
exit: 2
```
- When I run `sh -c "./bin/ls_like --al scratch; echo exit: $?"`
- Then the output contains `error: unknown option '--al'`
- And the output contains `= help: a similar option exists: '--all'`
- And the output contains `exit: 2`
- And the output does not contain `a.txt`

## Scenario: the help lists the argument and the options

- When I run `./bin/ls_like --help`
- Then I get no error
- And the output contains `Usage: ls_like [OPTIONS] [COMMAND] [directories…]`
- And the output contains `Directories to list (default: the current directory)`
- And the output contains `-a, --[no-]all`
- And the output contains `-1, --[no-]one-per-line  Force output to be one entry per line`
- And the output contains
```
  [directories…]  Directories to list (default: the current directory)
                  (optional, multiple values)
```
- And the output contains
```
  -a, --[no-]all           Include directory entries whose names begin with a
                           dot (`.`)
                           [default: false]
```

## Scenario: a bare --color takes its implicit value and leaves the operands alone

FUNC-PARSE-029 AC1, AC4 (ADR-0031). `--color` is an optional-value
enumeration (`always`, `auto`, `never`; implicit value `always`, default
`auto`): a bare `--color` never consumes the next word. The color mode is
visible: `always` colors the directory names like GNU ls (`ESC[01;34m`),
`cat -v` prints the escape character as `^[`.

- When I run `sh -c "./bin/ls_like --color scratch | cat -v"`
- Then I get no error
- And the output is `a.txt b.txt ^[[01;34msub^[[0m`
- When I run `./bin/ls_like --color`
- Then I get no error
- And the output contains `alire.toml`

## Scenario: without --color the default auto colors nothing in a pipe

The default `auto` colors only a terminal; bbt reads the output through a
pipe.

- When I run `sh -c "./bin/ls_like scratch | cat -v"`
- Then the output is `a.txt b.txt sub`

## Scenario: --color=WHEN attaches the value

FUNC-PARSE-029 AC2.

- When I run `sh -c "./bin/ls_like --color=never scratch | cat -v"`
- Then I get no error
- And the output is `a.txt b.txt sub`
- When I run `sh -c "./bin/ls_like --color=always scratch | cat -v"`
- Then I get no error
- And the output is `a.txt b.txt ^[[01;34msub^[[0m`
- When I run `sh -c "./bin/ls_like --color=auto scratch | cat -v"`
- Then I get no error
- And the output is `a.txt b.txt sub`

## Scenario: the word after a bare --color is a directory operand

FUNC-PARSE-029 AC4: no greedy capture, `never` is listed as a directory and
the bare `--color` means `always` (colored `sub`).

- When I run `sh -c "./bin/ls_like --color never scratch; echo exit: $?"`
- Then the output contains `ls_like: cannot access 'never': not a readable directory`
- And the output contains `scratch:`
- And the output contains `a.txt b.txt`
- And the output contains `exit: 2`
- And the output does not contain `is not one of the allowed values`
- When I run `sh -c "./bin/ls_like --color never scratch 2>/dev/null | cat -v"`
- Then the output is
```
scratch:
a.txt b.txt ^[[01;34msub^[[0m
```

## Scenario: an unknown or empty --color value is a usage error

FUNC-PARSE-029 AC6, FUNC-PARSE-030 (the empty value is bound, then
rejected by the enumeration conversion).

- When I run `sh -c "./bin/ls_like --color=bogus scratch; echo exit: $?"`
- Then the output contains `error: value 'bogus' is not one of the allowed values: 'always', 'auto', 'never'`
- And the output contains `exit: 2`
- And the output does not contain `a.txt`
- When I run `sh -c "./bin/ls_like --color= scratch; echo exit: $?"`
- Then the output contains `error: value '' is not one of the allowed values: 'always', 'auto', 'never'`
- And the output contains `exit: 2`
- And the output does not contain `a.txt`

## Scenario: after -- a --color word is an operand

FUNC-PARSE-029 AC12.

- When I run `sh -c "./bin/ls_like -- --color; echo exit: $?"`
- Then the output contains `ls_like: cannot access '--color': not a readable directory`
- And the output contains `exit: 2`

## Scenario: the help shows the optional value of --color

FUNC-HELP-021 AC1. The placeholder name comes from the long name (tech spec
4.8, Q4: `COLOR`, not `WHEN`); the implicit value is not printed. The
second run flattens the help (`tr -s`) so that a wrapped annotation still
matches.

- When I run `./bin/ls_like --help`
- Then I get no error
- And the output contains `--color[=<COLOR>]`
- And the output does not contain `--color <COLOR>`
- When I run `sh -c "./bin/ls_like --help | tr -s '[:space:]' ' '"`
- Then the output contains `[default: auto] Allowed: always, auto, never`

## Scenario: the version flag prints the application version

- When I run `./bin/ls_like --version`
- Then the output is `ls_like 1.0.0`
- And I get no error
