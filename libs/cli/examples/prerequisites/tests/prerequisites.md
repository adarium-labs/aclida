# Feature: prerequisites — login-gated command execution

End-to-end scenarios for `prerequisites_example` (run by `tools/run_e2e.sh` in
the example directory). bbt 0.3.0 merges standard error into the output.

Every run points the session file at `e2e-session.txt` in the example
directory (`ACLIDA_SESSION_FILE`), so the scenarios never depend on, nor
touch, the default `/tmp/aclida_session.txt`.

## Scenario: publish without a session fails its prerequisite

The custom failure message (application text) is the message of the error,
with no span, and the handler never runs.

- Given there is no file `e2e-session.txt`
- When I run `sh -c "ACLIDA_SESSION_FILE=e2e-session.txt ./bin/prerequisites_example publish; echo exit: $?"`
- Then the output is
```
error: you must log in first
exit: 1
```
- And the output does not contain `Publishing artifact...`

## Scenario: login, publish, then logout

- Given there is no file `e2e-session.txt`
- When I run `env ACLIDA_SESSION_FILE=e2e-session.txt ./bin/prerequisites_example login`
- Then I get no error
- And the output is `Created session at e2e-session.txt`
- And there is a file `e2e-session.txt`
- When I run `env ACLIDA_SESSION_FILE=e2e-session.txt ./bin/prerequisites_example publish`
- Then I get no error
- And the output is `Publishing artifact...`
- When I run `env ACLIDA_SESSION_FILE=e2e-session.txt ./bin/prerequisites_example logout`
- Then I get no error
- And the output is `Removed session`
- And there is no file `e2e-session.txt`

## Scenario: without a command the root help lists the three commands

- When I run `./bin/prerequisites_example`
- Then I get no error
- And the output contains `Usage: prerequisites_example [OPTIONS] [COMMAND]`
- And the output contains `login       Create a session so you can publish`
- And the output contains `publish     Publish an artifact (requires login first)`
- And the output contains `logout      Remove your session`

## Scenario: the help flag shows the same command list

- When I run `./bin/prerequisites_example --help`
- Then I get no error
- And the output contains `prerequisites_example: Demonstrate login-gated command execution`
- And the output contains `publish     Publish an artifact (requires login first)`

## Scenario: the help of a gated command does not evaluate its prerequisite

- Given there is no file `e2e-session.txt`
- When I run `env ACLIDA_SESSION_FILE=e2e-session.txt ./bin/prerequisites_example publish --help`
- Then I get no error
- And the output contains `Usage: prerequisites_example publish [OPTIONS]`
- And the output does not contain `you must log in first`

## Scenario: the version flag prints the application version

- When I run `./bin/prerequisites_example --version`
- Then the output is `prerequisites_example 1.0.0`
- And I get no error

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/prerequisites_example bogus; echo exit: $?"`
- Then the output is
```
error: unknown command 'bogus'
  |
  | prerequisites_example bogus
  |                       ^^^^^
  = help: to list the commands, run 'prerequisites_example --help'
exit: 2
```
- When I run `sh -c "./bin/prerequisites_example pubish; echo exit: $?"`
- Then the output contains `error: unknown command 'pubish'`
- And the output contains `= help: a similar command exists: 'publish'`
- And the output contains `exit: 2`
