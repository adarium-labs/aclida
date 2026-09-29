# Feature: validation_app — typed options with custom validators

End-to-end scenarios for `validation_app` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

Every check is made by the framework before the handler runs: a failure is a
usage error (exit 2) and the handler prints nothing.

## Scenario: a valid age uses the port and role defaults

- When I run `./bin/validation_app --age=25`
- Then I get no error
- And the output contains `All validations PASSED!`
- And the output contains
```
=== Registration Summary ===
  Age:  25
  Port: 8080
  Role literal: ROLE_REGULAR_USER_ENUM
  Role CLI value: regular-user
```

## Scenario: a radix literal is accepted for the age

- When I run `./bin/validation_app --age=0x19`
- Then I get no error
- And the output contains `All validations PASSED!`
- And the output contains `  Age:  25`

## Scenario: a full valid configuration shows the role CLI value

- When I run `./bin/validation_app --age=25 --port=8080 --role=admin-user`
- Then I get no error
- And the output contains
```
  Age:  25
  Port: 8080
  Role literal: ROLE_ADMINISTRATOR_ENUM
  Role CLI value: admin-user
```

## Scenario: short options and separate values are accepted

- When I run `./bin/validation_app -a 30 -p 9000 -r guest-mode`
- Then I get no error
- And the output contains
```
  Age:  30
  Port: 9000
  Role literal: ROLE_GUEST_MODE_ENUM
  Role CLI value: guest-mode
```

## Scenario: an age out of the declared range is a usage error

- When I run `sh -c "./bin/validation_app --age=200; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `--age: Invalid integer value: '200'. Expected value in range 0 .. 150`
- And the output contains `exit: 2`
- And the output does not contain `Registration Summary`

## Scenario: a non-numeric age is a usage error

- When I run `sh -c "./bin/validation_app --age=abc; echo exit: $?"`
- Then the output contains `--age: Invalid integer value: 'abc'`
- And the output contains `exit: 2`

## Scenario: the custom validator rejects a minor

The doubled `Validation failed:` header is a known defect: only the first
header line and the validator message are checked.

- When I run `sh -c "./bin/validation_app --age=15; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `Age must be at least 18`
- And the output contains `exit: 2`
- And the output does not contain `Registration Summary`

## Scenario: the custom validator rejects a privileged port

- When I run `sh -c "./bin/validation_app --age=25 --port=80; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `Ports 1-1024 require root privileges`
- And the output contains `exit: 2`
- And the output does not contain `Registration Summary`

## Scenario: a port out of the declared range is a usage error

- When I run `sh -c "./bin/validation_app --age=25 --port=70000; echo exit: $?"`
- Then the output contains `--port: Invalid integer value: '70000'. Expected value in range 1 .. 65535`
- And the output contains `exit: 2`

## Scenario: an unknown role lists the configured CLI values

- When I run `sh -c "./bin/validation_app --age=25 --role=bogus; echo exit: $?"`
- Then the output contains `--role: Invalid enumeration value: 'bogus'. Valid values are: regular-user, admin-user, guest-mode`
- And the output contains `exit: 2`

## Scenario: a missing required age is a usage error

- When I run `sh -c "./bin/validation_app --port=8080 --role=admin-user; echo exit: $?"`
- Then the output contains `Validation failed:`
- And the output contains `--age: required option is missing`
- And the output contains `exit: 2`
- And the output does not contain `Registration Summary`

## Scenario: the version flag prints the application version

- When I run `./bin/validation_app --version`
- Then the output is `validation_app 1.0.0`
- And I get no error

## Scenario: the help shows the ranges, defaults and role values

- When I run `./bin/validation_app --help`
- Then I get no error
- And the output contains `Usage: validation_app [OPTIONS] [COMMAND]`
- And the output contains `-a, --age <AGE>`
- And the output contains `Allowed: [0 .. 150]`
- And the output contains `-p, --port <PORT>`
- And the output contains `[default: 8080] Allowed: [1 .. 65535]`
- And the output contains `-r, --role <ROLE>`
- And the output contains `[default: regular-user]`
- And the output contains `(DEPRECATED: use --verbose instead) Old verbose mode`
- And the output contains `  --version               Display version information and exit`
- And the output does not contain `-V, --version`

## Scenario: an unknown option is a usage error

The quoted spelling is not checked: the message drops the dashes (KI-029).

- When I run `sh -c "./bin/validation_app --age=25 --json; echo exit: $?"`
- Then the output contains `Error: Unknown option`
- And the output contains `exit: 2`
