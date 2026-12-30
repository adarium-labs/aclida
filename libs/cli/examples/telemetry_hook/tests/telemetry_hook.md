# Feature: telemetry_hook — hooks reading command data

End-to-end scenarios for `telemetry_hook_example` (run by `tools/run_e2e.sh`
in the example directory). bbt 0.3.0 merges standard error into the output.

The three telemetry hooks (On_Validation_Success, On_Post_Handler,
On_Finalize) print one `[TELEMETRY]` line each around the handler output.

## Scenario: deploy with --verbose reports the command data to the hooks

- When I run `./bin/telemetry_hook_example deploy production --verbose`
- Then I get no error
- And the output contains
```
[TELEMETRY] command.validation_success | cmd=deploy status=validation_ok
Deploying to environment...
```
- And the output contains `[TELEMETRY] command.executed | cmd=deploy phase=PHASE_HANDLER error=FALSE env=production dry_run=FALSE verbose=TRUE result=success`
- And the output contains `[TELEMETRY] command.finalised | exit_code=0 has_error=FALSE`

## Scenario: deploy with --dry-run reports the dry-run flag

- When I run `./bin/telemetry_hook_example deploy staging --dry-run`
- Then I get no error
- And the output contains `Deploying to environment...`
- And the output contains `cmd=deploy phase=PHASE_HANDLER error=FALSE env=staging dry_run=TRUE verbose=FALSE result=success`

## Scenario: --no-dry-run reports dry_run=FALSE

The negated spelling sets the dry-run flag to false; the hook reads the value
(`Args.Get_Flag`), so the payload says FALSE.

- When I run `./bin/telemetry_hook_example deploy prod --no-dry-run`
- Then I get no error
- And the output contains `cmd=deploy phase=PHASE_HANDLER error=FALSE env=prod dry_run=FALSE verbose=FALSE result=success`

## Scenario: short flags are read by the hooks as well

- When I run `./bin/telemetry_hook_example deploy prod -d -v`
- Then I get no error
- And the output contains `env=prod dry_run=TRUE verbose=TRUE result=success`

## Scenario: a non-ASCII environment name is reported as UTF-8

The `<env>` value reaches the payload as its UTF-8 octets (`é` is C3 A9); the
deploy hook writes them unchanged, so the line is the same on every back end.

- When I run `./bin/telemetry_hook_example deploy préprod --verbose`
- Then I get no error
- And the output contains `[TELEMETRY] command.executed | cmd=deploy phase=PHASE_HANDLER error=FALSE env=préprod dry_run=FALSE verbose=TRUE result=success`

## Scenario: the status command reports its own name

- When I run `./bin/telemetry_hook_example status`
- Then I get no error
- And the output contains
```
[TELEMETRY] command.validation_success | cmd=status status=validation_ok
Status: all systems operational
[TELEMETRY] command.executed | cmd=status phase=PHASE_HANDLER error=FALSE
```
- And the output does not contain `env=`

## Scenario: the root command runs the status handler

- When I run `./bin/telemetry_hook_example`
- Then I get no error
- And the output contains `cmd=telemetry_demo status=validation_ok`
- And the output contains `Status: all systems operational`

## Scenario: the version flag prints the application version

- When I run `./bin/telemetry_hook_example --version`
- Then the output contains `telemetry_demo 1.0.0`
- And the output contains `[TELEMETRY] command.finalised | exit_code=0 has_error=FALSE`
- And I get no error

## Scenario: the help lists the subcommands

- When I run `./bin/telemetry_hook_example --help`
- Then I get no error
- And the output contains `Usage: telemetry_demo [OPTIONS] [COMMAND]`
- And the output contains `deploy`
- And the output contains `Deploy to an environment`
- And the output contains `Check system status`

## Scenario: the deploy help lists the argument and the flags

- When I run `./bin/telemetry_hook_example deploy --help`
- Then I get no error
- And the output contains `Usage: telemetry_demo deploy [OPTIONS] <env>`
- And the output contains `-d, --[no-]dry-run`
- And the output contains `-v, --[no-]verbose`

## Scenario: deploy without an environment is a usage error

- When I run `sh -c "./bin/telemetry_hook_example deploy; echo exit: $?"`
- Then the output contains
```
error: the argument '<env>' is required
  |
  | telemetry_demo deploy
  |                      ^
```
- And the output contains `exit: 2`
- And the output does not contain `Deploying to environment`

## Scenario: an extra positional argument is a usage error

- When I run `sh -c "./bin/telemetry_hook_example deploy a b; echo exit: $?"`
- Then the output contains `error: unexpected argument 'b'`
- And the output contains `  |                         ^`
- And the output contains `exit: 2`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/telemetry_hook_example bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `exit: 2`

## Scenario: an unknown command still runs the finalize hook

The example registers no On_Command_Not_Found / On_Parse_Error hook: only the
On_Finalize trace follows the diagnostic, with the exit code and the error of
the run, and no handler hook runs.

- When I run `sh -c "./bin/telemetry_hook_example bogus; echo exit: $?"`
- Then the output contains
```
error: unknown command 'bogus'
  |
  | telemetry_demo bogus
  |                ^^^^^
  = help: to list the commands, run 'telemetry_demo --help'
```
- And the output contains `[TELEMETRY] command.finalised | exit_code=2 has_error=TRUE error_msg="unknown command 'bogus'"`
- And the output does not contain `command.validation_success`
- And the output does not contain `command.executed`
- And the output contains `exit: 2`

## Scenario: an unknown option is a usage error

- When I run `sh -c "./bin/telemetry_hook_example status --bogus; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 2`
