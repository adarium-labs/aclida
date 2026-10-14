# Feature: hello_world — captured-handle greeting

End-to-end scenarios for `hello_world` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

## Scenario: greets the world by default

- When I run `./bin/hello_world`
- Then the output is `Hello, World.`
- And I get no error

## Scenario: greets the given name

- When I run `./bin/hello_world Alice`
- Then the output is `Hello, Alice.`

## Scenario: long and short options change the greeting

- When I run `./bin/hello_world Alice --greeting Hi --excited`
- Then the output is `Hi, Alice!`
- When I run `./bin/hello_world Alice -g Hi -e`
- Then the output is `Hi, Alice!`

## Scenario: --no-excited reads the flag value, not its presence

`--no-excited` sets the excited flag to false; the handler must read the value
(`Args.Get_Flag`), so the greeting keeps its period.

- When I run `./bin/hello_world Alice --no-excited`
- Then the output is `Hello, Alice.`
- And I get no error

## Scenario: the version flag prints the application version

- When I run `./bin/hello_world --version`
- Then the output is `hello_world 2.0.0`
- And I get no error

## Scenario: the help lists the argument and the options

- When I run `./bin/hello_world --help`
- Then I get no error
- And the output contains `Usage: hello_world [OPTIONS] [COMMAND] [name]`
- And the output contains `-g, --greeting <GREETING>`
- And the output contains `-e, --[no-]excited`

## Scenario: an unknown option is a usage error

The diagnostic quotes the option as typed, with its dashes, and points at
the token on the quoted command line.

- When I run `sh -c "./bin/hello_world --bogus; echo exit: $?"`
- Then the output is
```
error: unknown option '--bogus'
  |
  | hello_world --bogus
  |             ^^^^^^^
exit: 2
```

## Scenario: help and version are ordinary words on a leafless root (W5-Q1)

`hello_world` declares no sub-command of its own, so the framework does not
register the built-in `help` and `version` sub-commands: the words bind to the
optional `[name]` argument. After the argument, a second word is surplus.

- When I run `sh -c "./bin/hello_world help; echo exit: $?"`
- Then the output contains `Hello, help.`
- And the output does not contain `Usage:`
- And the output contains `exit: 0`
- When I run `sh -c "./bin/hello_world version; echo exit: $?"`
- Then the output contains `Hello, version.`
- And the output contains `exit: 0`
- When I run `sh -c "./bin/hello_world Alice help; echo exit: $?"`
- Then the output is
```
error: unexpected argument 'help'
  |
  | hello_world Alice help
  |                   ^^^^
exit: 2
```

## Scenario: colour is off when the output is not a terminal

- When I run `sh -c "./bin/hello_world --help | cat -v"`
- Then the output does not contain `^[[`

## Scenario: FORCE_COLOR forces colour without a terminal

- When I run `sh -c "FORCE_COLOR=1 ./bin/hello_world --help | cat -v"`
- Then the output contains `^[[1;94mhello_world^[[0m`

## Scenario: CLICOLOR_FORCE forces colour without a terminal

- When I run `sh -c "CLICOLOR_FORCE=1 ./bin/hello_world --help | cat -v"`
- Then the output contains `^[[1;94mhello_world^[[0m`

## Scenario: NO_COLOR keeps the output plain

- When I run `sh -c "NO_COLOR=1 ./bin/hello_world --help | cat -v"`
- Then the output does not contain `^[[`
