# Feature: env_mapping — environment variable backing for options

End-to-end scenarios for `env_mapping` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

Every command clears the four mapped variables first (`env -u ...`) so the
caller's environment cannot leak into the scenario.

## Scenario: the documented environment is read at runtime

- When I run `env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH APP_TOKEN=secret123 MYAPP_OUTPUT_DIR=/tmp/out MYAPP_LOG_LEVEL= MYAPP_SEARCH_PATH=/bin:/usr/bin:/usr/local/bin ./bin/env_mapping`
- Then I get no error
- And the output contains `=== Environment Variable Mapping Demo ===`
- And the output contains
```
--token  (env: APP_TOKEN, sensitive):
  value = secret123
```
- And the output contains
```
--output-dir  (env: MYAPP_OUTPUT_DIR, auto-derived):
  value = /tmp/out
```
- And the output contains
```
--search-path  (env: MYAPP_SEARCH_PATH, multi-value ':'):
  [1] /bin
  [2] /usr/bin
  [3] /usr/local/bin
```
- And the output contains `Done.`

## Scenario: an empty value is accepted for the allow-empty option

- When I run `sh -c "env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_SEARCH_PATH MYAPP_LOG_LEVEL= ./bin/env_mapping | grep -A1 -e '--log-level' | tail -n 1"`
- Then the output is

```
  value = ""
```

## Scenario: an empty value is treated as unset for the other options

- When I run `sh -c "env -u APP_TOKEN -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH MYAPP_OUTPUT_DIR= ./bin/env_mapping | grep -A1 -e '--output-dir' | tail -n 1"`
- Then the output is

```
  value = <not set>
```

## Scenario: options stay unset without environment

- When I run `env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH ./bin/env_mapping`
- Then I get no error
- And the output contains `value = <not set>`
- And the output contains `(no paths)`
- And the output contains `Done.`

## Scenario: command-line values override the environment

- When I run `env -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH APP_TOKEN=secret123 MYAPP_OUTPUT_DIR=/tmp/out ./bin/env_mapping --token=override --output-dir=/custom`
- Then I get no error
- And the output contains `value = override`
- And the output contains `value = /custom`
- And the output does not contain `secret123`
- And the output does not contain `/tmp/out`

## Scenario: repeated command-line values replace the multi-value variable

- When I run `env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_LOG_LEVEL MYAPP_SEARCH_PATH=/a:/b ./bin/env_mapping --search-path /x --search-path /y`
- Then I get no error
- And the output contains `[1] /x`
- And the output contains `[2] /y`
- And the output does not contain `/a`

## Scenario: the explicit name wins over prefix derivation

- When I run `env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH MYAPP_TOKEN=ignored ./bin/env_mapping`
- Then I get no error
- And the output does not contain `ignored`

## Scenario: an allowed log level is read from the environment

- When I run `env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_SEARCH_PATH MYAPP_LOG_LEVEL=warn ./bin/env_mapping`
- Then I get no error
- And the output contains `value = warn`

## Scenario: an invalid log level from the environment names the variable

The value does not come from the command line, so the diagnostic has no
span: a note names the environment variable (KI-028). The empty string is
one of the declared allowed values.

- When I run `sh -c "env -u APP_TOKEN -u MYAPP_OUTPUT_DIR -u MYAPP_SEARCH_PATH MYAPP_LOG_LEVEL=bogus ./bin/env_mapping; echo exit: $?"`
- Then the output is
```
error: value 'bogus' is not one of the allowed values: '', 'debug', 'info', 'warn', 'error'
  = note: the value comes from the environment variable 'MYAPP_LOG_LEVEL'
exit: 2
```

## Scenario: a rejected sensitive env value is not echoed (FUNC-SHELL-002-G)

The custom validator on the sensitive --token quotes the rejected value; the
framework's sensitive path replaces it with a generic rejection naming
APP_TOKEN.

- When I run `sh -c "env -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH APP_TOKEN=weak MYAPP_OUTPUT_DIR=/tmp/out ./bin/env_mapping; echo exit: $?"`
- Then the output contains `error: the value of 'APP_TOKEN' does not pass validation`
- And the output does not contain `weak`
- And the output contains `exit: 2`

## Scenario: an invalid log level on the command line is a usage error

- When I run `sh -c "env -u MYAPP_LOG_LEVEL ./bin/env_mapping --log-level bogus; echo exit: $?"`
- Then the output contains
```
error: value 'bogus' is not one of the allowed values: '', 'debug', 'info', 'warn', 'error'
  |
  | env_mapping --log-level bogus
  |             ----------- ^^^^^
exit: 2
```
- And the output does not contain `environment variable`

## Scenario: an unknown option is a usage error

The option keeps its dashes (KI-029).

- When I run `sh -c "./bin/env_mapping --bogus; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `| env_mapping --bogus`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/env_mapping --version`
- Then the output is `env_mapping 0.1.0-dev`

## Scenario: the help annotates each option with the variable it reads

- When I run `./bin/env_mapping --help`
- Then I get no error
- And the output contains `Usage: env_mapping [OPTIONS] [COMMAND]`
- And the output contains `-t, --token <TOKEN>`
- And the output contains `[env: APP_TOKEN, sensitive]`
- And the output contains `[env: MYAPP_OUTPUT_DIR]`
- And the output contains `(repeatable) [env: MYAPP_SEARCH_PATH]`
- And the output does not contain `Environment variables:`

## Scenario: the registry dump uses the same variable names

- When I run `./bin/env_mapping __dump-registry`
- Then I get no error
- And the output contains `"x-aclida-env-prefix": "MYAPP"`
- And the output contains `"x-aclida-env": "APP_TOKEN"`
- And the output contains `"x-aclida-env": "MYAPP_OUTPUT_DIR"`
- And the output contains `"x-aclida-env-allow-empty": true`

## Scenario: a token of four characters is too short even when it is eight bytes (KI-046 H)

"éééé" is 4 code points and 8 bytes on standard, 4 UTF-16 units elsewhere. The
token rule counts characters, so it is rejected on every back end.

- When I run `sh -c "env -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH APP_TOKEN=éééé MYAPP_OUTPUT_DIR=/tmp/out ./bin/env_mapping; echo exit: $?"`
- Then the output contains `error: the value of 'APP_TOKEN' does not pass validation`
- And the output does not contain `éééé`
- And the output contains `exit: 2`

## Scenario: a token of four astral characters is too short (KI-046 H)

"😀😀😀😀" is 4 code points, 16 bytes on standard, 8 UTF-16 units on wide_string.

- When I run `sh -c "env -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH APP_TOKEN=😀😀😀😀 MYAPP_OUTPUT_DIR=/tmp/out ./bin/env_mapping; echo exit: $?"`
- Then the output contains `error: the value of 'APP_TOKEN' does not pass validation`
- And the output contains `exit: 2`

## Scenario: a token of eight multibyte characters is accepted (KI-046 H)

- When I run `sh -c "env -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH APP_TOKEN=éééééééé MYAPP_OUTPUT_DIR=/tmp/out ./bin/env_mapping; echo exit: $?"`
- Then the output contains `exit: 0`
- And the output contains `value = éééééééé`

## Scenario: a non-Latin-1 value is presented as UTF-8 on every back end

The getters return UTF-8 octets and the handler prints them unchanged, so a
CJK path survives on all five back ends (U0, F1 of the closing-gate review).

- When I run `sh -c "env -u APP_TOKEN -u MYAPP_LOG_LEVEL -u MYAPP_SEARCH_PATH MYAPP_OUTPUT_DIR=/tmp/漢字 ./bin/env_mapping; echo exit: $?"`
- Then the output contains `value = /tmp/漢字`
- And the output contains `exit: 0`
