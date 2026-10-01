# Feature: command_shortcuts — argv shortcut expansion

End-to-end scenarios for `command_shortcuts` (the `myapp` demo, run by
`tools/run_e2e.sh` in the example directory). bbt 0.3.0 merges standard error
into the output; the rewrite trace is printed on standard error, the
application output on standard output.

## Scenario: radd expands to remote add

- When I run `./bin/command_shortcuts radd origin url`
- Then I get no error
- And the output contains `Original argv (3): radd origin url`
- And the output contains `Rewritten argv (4): remote add origin url`
- And the output contains `Expansion applied: 'radd' -> 2 tokens via provider myapp.static`
- And the output contains `Added remote 'origin' -> url`

## Scenario: only the application output goes to standard output

- When I run `sh -c "./bin/command_shortcuts radd origin url 2>/dev/null"`
- Then the output is `Added remote 'origin' -> url`

## Scenario: st expands to status

- When I run `./bin/command_shortcuts st`
- Then I get no error
- And the output contains `Rewritten argv (1): status`
- And the output contains `Expansion applied: 'st' -> 1 tokens via provider myapp.static`
- And the output contains `On branch main, nothing to commit`

## Scenario: the expanded commands also work without a shortcut

- When I run `./bin/command_shortcuts status`
- Then I get no error
- And the output contains `No expansion applied.`
- And the output contains `On branch main, nothing to commit`
- When I run `./bin/command_shortcuts remote add origin url`
- Then the output contains `Added remote 'origin' -> url`

## Scenario: shortcut list enumerates the registered shortcuts

- When I run `sh -c "./bin/command_shortcuts shortcut list 2>/dev/null"`
- Then I get no error
- And the output contains `radd  remote add`
- And the output contains `st  status`

## Scenario: shortcut add and remove report their result

- When I run `sh -c "./bin/command_shortcuts shortcut add co checkout; echo exit: $?"`
- Then the output contains `Shortcut 'co' registered.`
- And the output contains `exit: 0`
- When I run `sh -c "./bin/command_shortcuts shortcut remove st; echo exit: $?"`
- Then the output contains `Shortcut 'st' removed.`
- And the output contains `exit: 0`

## Scenario: removing an unknown shortcut fails

- When I run `sh -c "./bin/command_shortcuts shortcut remove nope; echo exit: $?"`
- Then the output contains
```
error: cannot remove the shortcut 'nope'
  = note: the shortcut token is not registered
exit: 1
```

## Scenario: an expanded command still validates its arguments

The diagnostic quotes the rewritten command line, with the insertion point of
the missing argument after `origin`.

- When I run `sh -c "./bin/command_shortcuts radd origin; echo exit: $?"`
- Then the output contains `Rewritten argv (3): remote add origin`
- And the output contains
```
error: the argument '<url>' is required
  |
  | myapp remote add origin
  |                        ^
exit: 2
```

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/command_shortcuts bogus; echo exit: $?"`
- Then the output contains `No expansion applied.`
- And the output contains `error: unknown command 'bogus'`
- And the output contains `= help: to list the commands, run 'myapp --help'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `sh -c "./bin/command_shortcuts --version 2>/dev/null"`
- Then the output is `myapp 0.1.0`

## Scenario: the help lists the remote, status and shortcut commands

- When I run `./bin/command_shortcuts --help`
- Then I get no error
- And the output contains `Usage: myapp [OPTIONS] [COMMAND]`
- And the output contains `remote      Manage set of tracked repositories`
- And the output contains `status      Show the working tree status`
- And the output contains `shortcut    Manage argv token expansion shortcuts`

## Scenario: the shortcut command help lists add, remove and list

- When I run `./bin/command_shortcuts shortcut --help`
- Then I get no error
- And the output contains `Usage: myapp shortcut [OPTIONS] [COMMAND]`
- And the output contains `add     Register or replace a shortcut mapping`
- And the output contains `remove  Delete a shortcut mapping`
- And the output contains `list    List all registered shortcut mappings`
