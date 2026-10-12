# Feature: relationships_demo — inter-argument relationship validation

End-to-end scenarios for `relationships_demo` (run by `tools/run_e2e.sh` in
the example directory). bbt 0.3.0 merges standard error into the output.

Every run needs `--ssl` or `--debug` (VCAR `Always` rule), and `--from-file` or
`--from-stdin`. Each "try these" hint printed by the handler satisfies all the
other rules, so it reports exactly its announced error.

Every violated rule prints a diagnostic: an `error:` line, the quoted command
line with the markers, then `help:` / `note:` lines. A rule whose condition
reads a value states it first (`when '--age' < '18', ...`).

## Scenario: a valid run prints the configuration and the hints

- When I run `./bin/relationships_demo --verbose --from-file --debug`
- Then I get no error
- And the output contains `=== Relationships Demo - Validated Configuration ===`
- And the output contains `  Mode: VERBOSE (detailed output)`
- And the output contains `  Source: FILE`
- And the output contains `All relationship constraints validated successfully!`
- And the output contains `Try these commands to see validation errors:`
- And the output contains `    --verbose --quiet --from-file --ssl --cert --key`
- And the output contains `    --encrypt --from-file --debug`
- And the output contains `    --json --xml --from-file --debug`
- And the output contains `    --compress --from-file --debug`
- And the output contains `    --login-method=basic --from-file --debug`
- And the output contains `    --mode=restricted --admin --from-file --debug`
- And the output contains `    --age=15 --nightclub --from-file --debug`
- And the output contains `    --ssl --from-file`
- And the output contains `    --debug --quiet --from-file`

## Scenario: the minimal valid run uses the defaults

- When I run `./bin/relationships_demo --from-file --debug`
- Then I get no error
- And the output contains `  Mode: NORMAL (default)`
- And the output contains `  Login Method: NONE`
- And the output contains `  No authentication configured`
- And the output contains `All relationship constraints validated successfully!`

## Scenario: --no-json reads the flag value

`--no-json` sets the json flag to false; the handler must read the value, so
the default text format is reported.

- When I run `./bin/relationships_demo --from-file --debug --no-json`
- Then I get no error
- And the output contains `  Format: default (text)`
- And the output does not contain `  Format: JSON`

## Scenario: every satisfied rule with its options is accepted

- When I run `./bin/relationships_demo --from-stdin --ssl --cert --key --json --encrypt --sign --compress --output-file --login-method=basic --username --password --age=20 --nightclub`
- Then I get no error
- And the output contains `  Source: STDIN (reading from standard input)`
- And the output contains `  Format: JSON`
- And the output contains `  Encryption: ENABLED`
- And the output contains `  Signing: ENABLED`
- And the output contains `  Compression: ENABLED`
- And the output contains `  Login Method: BASIC`
- And the output contains `  Username: provided`
- And the output contains `  Nightclub access: ENABLED`

## Scenario: hint — verbose and quiet are mutually exclusive

- When I run `sh -c "./bin/relationships_demo --verbose --quiet --from-file --ssl --cert --key; echo exit: $?"`
- Then the output contains `error: options '--verbose', '--quiet' cannot be used together`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — an input source is required

- When I run `sh -c "./bin/relationships_demo --debug; echo exit: $?"`
- Then the output contains `error: one of '--from-file', '--from-stdin' is required`
- And the output contains `  = help: add one of '--from-file', '--from-stdin'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — encrypt and sign occur together

- When I run `sh -c "./bin/relationships_demo --encrypt --from-file --debug; echo exit: $?"`
- Then the output contains `error: '--encrypt' requires '--sign'`
- And the output contains `  = help: add '--sign'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — json conflicts with xml

- When I run `sh -c "./bin/relationships_demo --json --xml --from-file --debug; echo exit: $?"`
- Then the output contains `error: options '--json', '--xml' cannot be used together`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — compress requires an output file

- When I run `sh -c "./bin/relationships_demo --compress --from-file --debug; echo exit: $?"`
- Then the output contains `error: '--compress' requires '--output-file'`
- And the output contains `  = help: add '--output-file'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — basic login requires the credentials

- When I run `sh -c "./bin/relationships_demo --login-method=basic --from-file --debug; echo exit: $?"`
- Then the output contains `error: when '--login-method' = 'basic', '--username', '--password' are required`
- And the output contains `  = help: add '--username', '--password'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — the restricted mode forbids admin

- When I run `sh -c "./bin/relationships_demo --mode=restricted --admin --from-file --debug; echo exit: $?"`
- Then the output contains `error: when '--mode' = 'restricted', '--admin' cannot be used`
- And the output contains `  = help: remove '--admin'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — under 18 the nightclub is forbidden

- When I run `sh -c "./bin/relationships_demo --age=15 --nightclub --from-file --debug; echo exit: $?"`
- Then the output contains
```
error: when '--age' < '18', '--nightclub' cannot be used
  |
  | relationships_demo --age=15 --nightclub --from-file --debug
  |                          -- ^^^^^^^^^^^
  = help: remove '--nightclub'
```
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — ssl or debug is always required

- When I run `sh -c "./bin/relationships_demo --from-file; echo exit: $?"`
- Then the output contains `error: one of '--ssl', '--debug' is required`
- And the output contains `  = help: add one of '--ssl', '--debug'`
- And the output contains `exit: 2`

## Scenario: hint — ssl requires a certificate and a key

- When I run `sh -c "./bin/relationships_demo --ssl --from-file; echo exit: $?"`
- Then the output contains `error: '--ssl' requires '--cert', '--key'`
- And the output contains `  = help: add '--cert', '--key'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: hint — debug forbids quiet

- When I run `sh -c "./bin/relationships_demo --debug --quiet --from-file; echo exit: $?"`
- Then the output contains `error: '--quiet' cannot be used with '--debug'`
- And the output contains `  = help: remove '--quiet'`
- And the output does not contain `error: one of '--ssl', '--debug' is required`
- And the output contains `exit: 2`

## Scenario: a mutual exclusion marks the later option and labels the other one

- When I run `sh -c "./bin/relationships_demo --xml --json --from-file --debug; echo exit: $?"`
- Then the output contains
```
error: options '--json', '--xml' cannot be used together
  |
  | relationships_demo --xml --json --from-file --debug
  |                    ----- ^^^^^^
  |                    |
  |                    cannot be used with this
```
- And the output contains `exit: 2`

## Scenario: an age under 18 without the nightclub flag is accepted with a note

- When I run `./bin/relationships_demo --age=15 --from-file --debug`
- Then I get no error
- And the output contains `  Note: Age < 18, nightclub would be forbidden if requested`

## Scenario: the help lists the flags and the typed options

- When I run `./bin/relationships_demo --help`
- Then I get no error
- And the output contains `Usage: relationships_demo [OPTIONS] [COMMAND]`
- And the output contains `-v, --[no-]verbose`
- And the output contains `-T, --[no-]ssl`
- And the output contains `-C, --[no-]cert                   Use a TLS cert (required with --ssl)`
- And the output contains `-K, --[no-]key                    Use a TLS key (required with --ssl)`
- And the output does not contain `Path to`
- And the output contains `-d, --[no-]debug`
- And the output contains `-l, --login-method <LOGIN_METHOD>`
- And the output contains `-a, --age <AGE>`
- And the output contains `[default: 0] Allowed: [0 .. 150]`
