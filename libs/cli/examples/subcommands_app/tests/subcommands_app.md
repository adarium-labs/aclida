# Feature: subcommands_app — handler-based sub-command dispatch

End-to-end scenarios for `subcommands_app` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

## Scenario: get prints a configuration value

- When I run `./bin/subcommands_app get database.host`
- Then I get no error
- And the output is `database.host = localhost`

## Scenario: get reports an unknown key and exits 1

- When I run `sh -c "./bin/subcommands_app get nope.key; echo exit: $?"`
- Then the output is

```
Error: Key 'nope.key' not found
exit: 1
```

## Scenario: set updates an existing key

- When I run `./bin/subcommands_app set database.port 5432`
- Then I get no error
- And the output contains `Updated: database.port = 5432`
- And the output contains `(Previous value: 5432)`

## Scenario: set creates a new key

- When I run `./bin/subcommands_app set new.key hello`
- Then I get no error
- And the output is `Created: new.key = hello`

## Scenario: list shows the user values and hints at --all

- When I run `./bin/subcommands_app list`
- Then I get no error
- And the output contains `=== Configuration ===`
- And the output contains `User configuration values:`
- And the output contains `  database.name = myapp`
- And the output contains `  app.log_level = info`
- And the output contains `(Use --all to show default values)`

## Scenario: list --all shows every value

- When I run `./bin/subcommands_app list --all`
- Then I get no error
- And the output contains `All configuration values:`
- And the output contains `  app.debug = false`
- And the output does not contain `(Use --all to show default values)`

## Scenario: list --no-all reads the flag value

`--no-all` sets the all flag to false; the handler must read the value, so the
user view and its hint stay.

- When I run `./bin/subcommands_app list --no-all`
- Then I get no error
- And the output contains `User configuration values:`
- And the output contains `(Use --all to show default values)`
- And the output does not contain `All configuration values:`

## Scenario: a missing required argument is a usage error

- When I run `sh -c "./bin/subcommands_app get; echo exit: $?"`
- Then the output contains
```
error: the argument '<key>' is required
  |
  | subcommands_app get
  |                    ^
```
- And the output contains `exit: 2`
- When I run `sh -c "./bin/subcommands_app set database.port; echo exit: $?"`
- Then the output contains `error: the argument '<value>' is required`
- And the output contains `exit: 2`

## Scenario: a surplus argument is a usage error

- When I run `sh -c "./bin/subcommands_app get a b; echo exit: $?"`
- Then the output contains `error: unexpected argument 'b'`
- And the output contains `  |                       ^`
- And the output contains `exit: 2`

## Scenario: an unknown command or option is a usage error

- When I run `sh -c "./bin/subcommands_app bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `  = help: to list the commands, run 'subcommands_app --help'`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/subcommands_app list --bogus; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/subcommands_app --version`
- Then the output is `subcommands_app 1.0.0`
- And I get no error

## Scenario: the root help lists the sub-commands

- When I run `./bin/subcommands_app --help`
- Then I get no error
- And the output contains `Usage: subcommands_app [OPTIONS] [COMMAND]`
- And the output contains `get         Get a configuration value`
- And the output contains `set         Set a configuration value`
- And the output contains `list        List configuration values`

## Scenario: sub-command help shows their arguments and flags

- When I run `./bin/subcommands_app get --help`
- Then I get no error
- And the output contains `Usage: subcommands_app get [OPTIONS] <key>`
- When I run `./bin/subcommands_app set --help`
- Then the output contains `Usage: subcommands_app set [OPTIONS] <key> <value>`
- When I run `./bin/subcommands_app list --help`
- Then the output contains `Usage: subcommands_app list [OPTIONS]`
- And the output contains `-a, --[no-]all`
