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

The quoted spelling is not checked: the message drops the dashes (KI-029).

- When I run `sh -c "./bin/hello_world --bogus; echo exit: $?"`
- Then the output contains `Error: Unknown option`
- And the output contains `exit: 2`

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
