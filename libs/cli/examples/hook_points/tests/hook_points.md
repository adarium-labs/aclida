# Feature: hook_points — named hook points around a deploy command

End-to-end scenarios for `hook_points` (binary `hook_points_example`, the
`deploy` command, run by `tools/run_e2e.sh` in the example directory).
bbt 0.3.0 merges standard error into the output.

Not covered: the On_Pre_Parse / On_Post_Parse / On_Command_Not_Found hooks,
because the example registers no hook at these points (unit tests cover
them, KI-025). On_Parse_Error and On_Finalize after a parse error are
covered below.

## Scenario: a deployment runs the hooks around the handler in order

- When I run `./bin/hook_points_example production`
- Then I get no error
- And the output contains
```
[On_Initialize] Loading configuration...
[On_Initialize] Configuration loaded successfully.
[On_Validation_Success] Command validated: deploy
[On_Pre_Handler] Authentication check...
[On_Pre_Handler] Authentication verified.
[On_Pre_Handler] Hook_Context authenticated=true read by the dry-run hook
[On_Pre_Handler] Proceeding with real deployment...
[Handler:deploy] Executing deployment...
[Handler:deploy] Deploying to: production
[Handler:deploy] Deployment complete.
[On_Post_Handler] Post-deployment reporting...
[On_Post_Handler] Deploy result: success
[On_Finalize] Cleaning up resources...
```
- And the output contains `[On_Finalize] Total deployments this session: 1`
- And the output contains `[On_Finalize] Last environment: production`
- And the output contains `[On_Finalize] Shutdown complete.`

## Scenario: staging without --dry-run deploys

- When I run `./bin/hook_points_example staging`
- Then I get no error
- And the output contains `[Handler:deploy] Deploying to: staging`
- And the output contains `[Handler:deploy] Deployment complete.`
- And the output contains `[On_Finalize] Last environment: staging`
- And the output does not contain `Dry run`

## Scenario: --dry-run short-circuits the deployment

- When I run `./bin/hook_points_example staging --dry-run`
- Then I get no error
- And the output contains `[On_Pre_Handler] Authentication verified.`
- And the output contains `[On_Pre_Handler] --dry-run flag set; skipping actual deployment.`
- And the output contains `[On_Pre_Handler] Would deploy to: staging`
- And the output contains `[Handler:deploy] Dry run: nothing deployed.`
- And the output contains `[On_Finalize] Shutdown complete.`
- And the output does not contain `Executing deployment`
- And the output does not contain `Deployment complete.`
- And the output does not contain `Deploy result:`

## Scenario: the short -d flag is a dry run too

- When I run `./bin/hook_points_example -d dev`
- Then I get no error
- And the output contains `[On_Pre_Handler] Would deploy to: dev`
- And the output contains `[Handler:deploy] Dry run: nothing deployed.`
- And the output does not contain `Executing deployment`

## Scenario: the dry-run hook reads the Hook_Context entry the auth hook wrote

Hook_Context is shared by every hook at one named point (FUNC-HOOK-004): the
authentication hook writes `authenticated`, the next On_Pre_Handler hook reads
it.

- When I run `./bin/hook_points_example production --dry-run`
- Then I get no error
- And the output contains `[On_Pre_Handler] Authentication verified.`
- And the output contains `[On_Pre_Handler] Hook_Context authenticated=true read by the dry-run hook`
- And the output contains `[On_Pre_Handler] --dry-run flag set; skipping actual deployment.`

## Scenario: --no-dry-run reads the flag value

`--no-dry-run` sets the dry-run flag to false; the hook must read the value, so
the real deployment path runs.

- When I run `./bin/hook_points_example staging --no-dry-run`
- Then I get no error
- And the output contains `[On_Pre_Handler] Proceeding with real deployment...`
- And the output contains `[Handler:deploy] Executing deployment...`
- And the output does not contain `Dry run`

## Scenario: a failed authentication makes the dry-run hook return Hook_Error

A Hook_Error at the Lifecycle On_Pre_Handler point aborts the run before the
handler, with a diagnostic and the hook-rejection exit code (4).

- When I run `sh -c "./bin/hook_points_example intranet; echo exit: $?"`
- Then the output contains `[On_Pre_Handler] Authentication failed for environment: intranet.`
- And the output contains `[On_Pre_Handler] Hook_Context authenticated=false read by the dry-run hook`
- And the output contains `error: authentication rejected for environment 'intranet'`
- And the output contains `exit: 4`
- And the output does not contain `[Handler:deploy]`

## Scenario: the verbose flag is accepted

- When I run `./bin/hook_points_example --verbose production`
- Then I get no error
- And the output contains `[Handler:deploy] Deployment complete.`

## Scenario: a missing environment is a usage error

- When I run `sh -c "./bin/hook_points_example; echo exit: $?"`
- Then the output contains `[On_Initialize] Loading configuration...`
- And the output contains `error: the argument '<env>' is required`
- And the output contains `exit: 2`
- And the output does not contain `[Handler:deploy]`

## Scenario: a second environment is a usage error

- When I run `sh -c "./bin/hook_points_example production staging; echo exit: $?"`
- Then the output contains
```
error: unexpected argument 'staging'
  |
  | deploy production staging
  |                   ^^^^^^^
```
- And the output contains `exit: 2`
- And the output does not contain `[Handler:deploy]`

## Scenario: an unknown option is a usage error

- When I run `sh -c "./bin/hook_points_example --bogus production; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 2`
- And the output does not contain `[Handler:deploy]`

## Scenario: On_Parse_Error and On_Finalize run on a parse error (KI-025)

The parse error stops the pipeline before validation and the handler. The
On_Parse_Error hook runs before the diagnostic, and On_Finalize still runs
after it.

- When I run `sh -c "./bin/hook_points_example --bogus; echo exit: $?"`
- Then the output is
```
[On_Initialize] Loading configuration...
[On_Initialize] Configuration loaded successfully.
[On_Parse_Error] The command line was rejected
error: unknown option '--bogus'
  |
  | deploy --bogus
  |        ^^^^^^^
[On_Finalize] Cleaning up resources...
[On_Finalize] Shutdown complete.
exit: 2
```

## Scenario: the help lists the argument, the options and the commands

- When I run `./bin/hook_points_example --help`
- Then I get no error
- And the output contains `Usage: deploy [OPTIONS] [COMMAND] <env>`
- And the output contains `<env>  Target environment (production, staging, dev)  (required)`
- And the output contains `-d, --[no-]dry-run`
- And the output contains `-v, --[no-]verbose`
- And the output contains `rollback    Roll back a deployment`
- And the output contains `status      Check deployment status`

## Scenario: the version flag prints the application version

- When I run `./bin/hook_points_example --version`
- Then I get no error
- And the output contains `deploy 1.0.0`
