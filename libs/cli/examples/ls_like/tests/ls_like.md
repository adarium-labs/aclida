# Feature: ls_like — an ls-like directory listing

End-to-end scenarios for `ls_like` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.
`| cat -e` marks each line end with `$`, which makes trailing spaces visible.

Not covered on purpose: `ls_like help` runs the built-in help command, so
a directory named `help` cannot be listed by that name alone (KI-026).

## Background:

- Given the new directory `scratch`
- And the directory `scratch/sub`
- And the file `scratch/b.txt` containing `b`
- And the file `scratch/a.txt` containing `a`
- And the file `scratch/.hidden` containing `h`
- And the new directory `scratch2`
- And the file `scratch2/x.txt` containing `x`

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

## Scenario: the version flag prints the application version

- When I run `./bin/ls_like --version`
- Then the output is `ls_like 1.0.0`
- And I get no error
