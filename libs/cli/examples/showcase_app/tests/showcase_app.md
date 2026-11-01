# Feature: showcase_app — exhaustive framework demonstration

End-to-end scenarios for `showcase_app` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output, and the
program prints an "i18n demo" block on standard error before every run: the
checks use `output contains`, never `output is`.

Not checked here: the On_Pre_Parse hook (it prints nothing: no flag has a
value before parsing); inherited options in sub-command help (KI-022). The
`install --port` values below 1024 are rejected by the port validator, not
by the Forbids rule on the `--use-cache` default (KI-032).

## Scenario: without a command the root handler prints a hint

- When I run `./bin/showcase_app`
- Then I get no error
- And the output contains `showcase_app — pick a subcommand. Try --help.`

## Scenario: the i18n demo block goes to standard error only

- When I run `sh -c "./bin/showcase_app --version 2>&1 >/dev/null"`
- Then the output contains `--- i18n demo: French stub seam (FUNC-I18N-003/004) ---`
- And the output contains `simple               : Installe un paquet depuis le registre`
- And the output contains `parameterized        : une commande proche existe : 'install'`
- And the output contains `untranslated msgid   : Remove one or more installed packages`
- When I run `sh -c "./bin/showcase_app --version 2>/dev/null"`
- Then the output is `showcase_app 0.1.0`

## Scenario: install with the defaults

- When I run `./bin/showcase_app install ada`
- Then I get no error
- And the output contains `install: package         = ada`
- And the output contains `install: host            = registry.local`
- And the output contains `install: port            = 8443`
- And the output contains `install: format          = TEXT`
- And the output contains `install: token supplied  = no`

## Scenario: the epilogue example succeeds

- When I run `sh -c "./bin/showcase_app install ada --port 8443 --host repo.example.com --format json --token s3cr3t; echo exit: $?"`
- Then the output contains `install: host            = repo.example.com`
- And the output contains `install: format          = JSON`
- And the output contains `install: token supplied  = yes (redacted)`
- And the output does not contain `s3cr3t`
- And the output contains `exit: 0`

## Scenario: the json format requires a token

- When I run `sh -c "./bin/showcase_app install ada --format json; echo exit: $?"`
- Then the output contains `error: when '--format' = 'json', '--token' is required`
- And the output contains `  = help: add '--token'`
- And the output contains `exit: 2`
- And the output does not contain `install: package`

## Scenario: repeatable options append and count

- When I run `./bin/showcase_app install ada --tag stable -g lts -ddd`
- Then I get no error
- And the output contains `install: tag             = stable`
- And the output contains `install: tag             = lts`
- And the output contains `install: debug verbosity = 3`
- When I run `./bin/showcase_app install ada -d -d`
- Then the output contains `install: debug verbosity = 2`

## Scenario: the last format wins and the yml alias selects YAML

- When I run `./bin/showcase_app install ada --format json --format yaml`
- Then I get no error
- And the output contains `install: format          = YAML`
- When I run `./bin/showcase_app install ada --format=yaml --format=text`
- Then the output contains `install: format          = TEXT`
- When I run `./bin/showcase_app install ada --format yml`
- Then the output contains `install: format          = YAML`

## Scenario: a single-occurrence option given twice is a usage error

- When I run `sh -c "./bin/showcase_app install ada --port 1 --port 2; echo exit: $?"`
- Then the output contains
```
error: option '--port' cannot be used more than once
  |
  | showcase_app install ada --port 1 --port 2
  |                          ------   ^^^^^^ second occurrence
  |                          |
  |                          first occurrence
  = help: remove one of them
```
- And the output contains `exit: 2`

## Scenario: typed option values are range-checked

- When I run `sh -c "./bin/showcase_app install ada --port 70000; echo exit: $?"`
- Then the output contains `error: value '70000' is not an integer in the range 1 .. 65535`
- And the output contains `  |                          ------ ^^^^^`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/showcase_app install ada --format xml; echo exit: $?"`
- Then the output contains `  | showcase_app install ada --format xml`
- And the output contains `  |                          -------- ^^^`
- And the output contains `exit: 2`

## Scenario: install requires its package argument

- When I run `sh -c "./bin/showcase_app install; echo exit: $?"`
- Then the output contains `error: the argument '<package>' is required`
- And the output contains `exit: 2`

## Scenario: option values come from SHOWCASE_* environment variables

- When I run `env SHOWCASE_HOST=repo.example.com ./bin/showcase_app install ada`
- Then I get no error
- And the output contains `install: host            = repo.example.com`
- When I run `env SHOWCASE_PORT=9000 SHOWCASE_FORMAT=yaml ./bin/showcase_app install ada`
- Then the output contains `install: port            = 9000`
- And the output contains `install: format          = YAML`

## Scenario: the command line overrides the environment

- When I run `env SHOWCASE_HOST=envhost ./bin/showcase_app install ada --host cli.example.com`
- Then I get no error
- And the output contains `install: host            = cli.example.com`
- And the output does not contain `envhost`

## Scenario: the On_Initialize hook runs before parsing, whatever the flags

The hook runs before `--verbose` is parsed, so its trace does not depend on
it.

- When I run `./bin/showcase_app install ada`
- Then I get no error
- And the output contains `[hook on_initialize] audit-log resources loaded`
- And the output does not contain `[hook on_pre_handler]`
- When I run `./bin/showcase_app --verbose install ada`
- Then the output contains `[hook on_initialize] audit-log resources loaded`

## Scenario: verbose mode runs the handler hooks

- When I run `./bin/showcase_app --verbose install ada`
- Then I get no error
- And the output contains `install: verbose mode enabled`
- And the output contains `[hook on_validation_success] resolved value set logged`
- And the output contains `[hook on_pre_handler] resolved command: install`
- And the output contains `[hook on_post_handler/install] audit log entry written`
- And the output contains `[hook on_finalize] audit log flushed`

## Scenario: --no-verbose reads the flag value

`--no-verbose` sets the verbose flag to false; the handler and its hooks must
read the value, so no verbose trace appears.

- When I run `./bin/showcase_app --no-verbose install ada`
- Then I get no error
- And the output contains `install: package         = ada`
- And the output does not contain `install: verbose mode enabled`
- And the output does not contain `[hook on_pre_handler]`

## Scenario: verbose and quiet are mutually exclusive

- When I run `sh -c "./bin/showcase_app --verbose --quiet install ada; echo exit: $?"`
- Then the output contains `error: options '--verbose', '--quiet' cannot be used together`
- And the output contains `  |              cannot be used with this`
- And the output contains `exit: 2`

## Scenario: the install On_Post_Parse hook folds the tag values in verbose mode

- When I run `./bin/showcase_app --verbose install ada --tag a,b`
- Then I get no error
- And the output contains `[hook on_post_parse/install] delimiter-separated tag values folded`
- And the output contains `[hook on_validation_success] resolved value set logged`
- And the output contains `install: tag             = a,b`
- When I run `./bin/showcase_app install ada --tag a,b`
- Then the output does not contain `[hook on_post_parse/install]`

## Scenario: a float value out of range is marked on the value

- When I run `sh -c "./bin/showcase_app install ada --timeout 0.05; echo exit: $?"`
- Then the output contains `  | showcase_app install ada --timeout 0.05`
- And the output contains `  |                          --------- ^^^^`
- And the output does not contain `install: package`
- And the output contains `exit: 2`

## Scenario: a float option beyond the range is a normal diagnostic

`--timeout` is a floating-point option (0.1 .. 3600). A value far above the
range and one far below it are range errors, not run-time errors.

- When I run `sh -c "./bin/showcase_app install ada --timeout 8e39; echo exit: $?"`
- Then the output contains `error: value '8e39' is not in the range 0.1 .. 3600`
- And the output contains `exit: 2`
- And the output does not contain `Constraint_Error`
- When I run `sh -c "./bin/showcase_app install ada --timeout 1e-999; echo exit: $?"`
- Then the output contains `error: value '1e-999' is not in the range 0.1 .. 3600`
- And the output contains `exit: 2`

## Scenario: tag with a checksum, a ratio and a format

- When I run `./bin/showcase_app tag svc-backend --ratio 0.75 --checksum 0xCAFEBABE`
- Then I get no error
- And the output contains `tag: name     = svc-backend`
- And the output contains `tag: checksum = 16#CAFEBABE#`
- And the output contains `tag: ratio    = 0.750`
- And the output contains `tag: format   = TEXT`
- When I run `./bin/showcase_app tag svc-backend --ratio 0.75 --checksum 0xDEADBEEF json`
- Then the output contains `tag: checksum = 16#DEADBEEF#`
- And the output contains `tag: format   = JSON`

## Scenario: the upper bound of the ratio range is accepted

- When I run `sh -c "./bin/showcase_app tag svc-x --ratio 1.0 --checksum 0x1 json; echo exit: $?"`
- Then the output contains `tag: ratio    = 1.000`
- And the output contains `exit: 0`

## Scenario: tag rejects a missing checksum, a bad ratio and a bad name

- When I run `sh -c "./bin/showcase_app tag svc-backend; echo exit: $?"`
- Then the output contains `error: the option '--checksum' is required`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/showcase_app tag svc-x --ratio 1.5 --checksum 0x1; echo exit: $?"`
- Then the output contains `error: value '1.5' is not a number in the range 0 .. 1`
- And the output contains `  |                        ------- ^^^`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/showcase_app tag svc-x --checksum zz; echo exit: $?"`
- Then the output contains `error: value 'zz' is not an integer in the range 0 .. 4294967295`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/showcase_app tag bad --checksum 0x1; echo exit: $?"`
- Then the output contains `error: the value does not start with 'svc-'`
- And the output contains `  |                  ^^^`
- And the output contains `exit: 2`

## Scenario: a ratio beyond the exact range is a normal diagnostic

- When I run `sh -c "./bin/showcase_app tag svc-x --ratio 8e39 --checksum 0x1; echo exit: $?"`
- Then the output contains `error: value '8e39' is not a number in the range 0 .. 1`
- And the output contains `exit: 2`

## Scenario: remove several packages

- When I run `./bin/showcase_app remove pkg1 pkg2 pkg3 --force`
- Then I get no error
- And the output contains `package(s)  force=yes  dry-run=no`
- And the output contains `  - pkg1`
- And the output contains `  - pkg3`
- When I run `./bin/showcase_app remove pkg1 --dry-run`
- Then the output contains `force=no  dry-run=yes`

## Scenario: remove rejects force with dry-run and an empty list

- When I run `sh -c "./bin/showcase_app remove pkg1 --force --dry-run; echo exit: $?"`
- Then the output contains `error: options '--force', '--dry-run' cannot be used together`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/showcase_app remove; echo exit: $?"`
- Then the output contains `error: the argument '<packages>' is required`
- And the output contains `exit: 2`

## Scenario: remove needs exactly one mode, and the other commands are not affected

`remove` declares `Exactly_One ([--force, --dry-run])` on itself, not
inheritable (FUNC-VAL-017, ADR-0034): it is evaluated on `remove` only.

- When I run `sh -c "./bin/showcase_app remove pkg1; echo exit: $?"`
- Then the output contains `error: one of '--force', '--dry-run' is required`
- And the output contains `exit: 2`
- And the output does not contain `package(s)`
- When I run `sh -c "./bin/showcase_app install ada; echo exit: $?"`
- Then the output does not contain `--dry-run`
- And the output contains `exit: 0`
- When I run `sh -c "./bin/showcase_app config get database.url; echo exit: $?"`
- Then the output does not contain `is required`
- And the output contains `exit: 0`
- When I run `sh -c "./bin/showcase_app stats src; echo exit: $?"`
- Then the output contains `exit: 0`

## Scenario: nested config get and set

- When I run `./bin/showcase_app config get database.url`
- Then I get no error
- And the output contains `config get database.url`
- When I run `./bin/showcase_app config set database.url postgres://db.example/aclida`
- Then the output contains `config set database.url = postgres://db.example/aclida`

## Scenario: a command-scoped environment variable reaches the config commands only

- When I run `env SHOWCASE_CONFIG_PROFILE=staging SHOWCASE_CONFIG_HOME=/etc/showcase ./bin/showcase_app config get database.url`
- Then I get no error
- And the output contains `profile: staging`
- And the output contains `config home: <out of scope>`
- When I run `./bin/showcase_app config get database.url`
- Then the output contains `profile: default`
- When I run `./bin/showcase_app config --help`
- Then the output contains `SHOWCASE_CONFIG_PROFILE`
- And the output contains `SHOWCASE_CONFIG_HOME`
- And the output contains `SHOWCASE_MIRROR_URL`
- When I run `./bin/showcase_app config get --help`
- Then the output contains `SHOWCASE_CONFIG_PROFILE`
- And the output does not contain `SHOWCASE_CONFIG_HOME`
- When I run `./bin/showcase_app install --help`
- Then the output does not contain `SHOWCASE_CONFIG_PROFILE`

## Scenario: shortcuts expand to the nested config commands

- When I run `./bin/showcase_app cg database.url`
- Then I get no error
- And the output contains `config get database.url`
- When I run `./bin/showcase_app set-host repo.local`
- Then the output contains `config set host = repo.local`
- When I run `./bin/showcase_app shortcut list`
- Then the output contains `cg  config get`
- And the output contains `set-host  config set host`

## Scenario: stats inspects every path and needs at least one

- When I run `./bin/showcase_app stats src bin`
- Then I get no error
- And the output contains `path(s) inspected`
- And the output contains `  src`
- And the output contains `  bin`
- When I run `sh -c "./bin/showcase_app stats; echo exit: $?"`
- Then the output contains `error: the argument '<paths>' is required`
- And the output contains `exit: 2`

## Scenario: help topics print their long description

- When I run `./bin/showcase_app concepts`
- Then I get no error
- And the output contains `CONCEPTS - the showcase domain model`
- And the output contains `See also: the recipes topic for step-by-step walkthroughs.`
- And the output does not contain `Usage:`
- When I run `./bin/showcase_app help recipes`
- Then I get no error
- And the output contains `RECIPES - step-by-step task walkthroughs`
- And the output contains `  2. Inspect shortcuts with: showcase_app shortcut list`

## Scenario: the root help shows categories, topics, environment and exit codes

- When I run `./bin/showcase_app --help`
- Then I get no error
- And the output contains `Usage: showcase_app [OPTIONS] [COMMAND]`
- And the output contains `Diagnostic commands`
- And the output contains `Lifecycle commands`
- And the output does not contain `Lifecycle commands:`
- And the output contains `Topics:`
- And the output contains `  concepts  Background reading on the domain model`
- And the output contains `Environment variables:`
- And the output contains `Exit status:`
- And the output contains `  0  Success`
- And the output contains `  2  Usage error`
- And the output does not contain `EX_USAGE`
- And the output does not contain `  64  `
- And the output does not contain `Internal diagnostics`
- And the output contains `  showcase_app install ada --port 8443 --host repo.example.com --format json`
- And the output contains `  --token s3cr3t`
- When I run `./bin/showcase_app help`
- Then the output contains `Topics:`

## Scenario: the install help shows its options and exit codes

- When I run `./bin/showcase_app install --help`
- Then I get no error
- And the output contains `Usage: showcase_app install [OPTIONS] <package>`
- And the output contains `-p, --port <PORT>`
- And the output contains `-T, --token <TOKEN>`
- And the output contains `text   Human-readable plain text`
- And the output contains `69  Registry unavailable (EX_UNAVAILABLE)`

## Scenario: the registry dump is JSON on standard output with the declared exit codes

- When I run `sh -c "./bin/showcase_app __dump-registry 2>/dev/null; echo exit: $?"`
- Then the output contains `  "schema": "aclida-2",`
- And the output contains `"description": "Usage error"`
- And the output does not contain `"code": 64`
- And the output does not contain `EX_USAGE`
- And the output does not contain `i18n demo`
- And the output contains `exit: 0`

## Scenario: the registry dump carries the constraint kinds that aclida-doc documents

REQ-MAN-012: the relationship constraints and the generic rule reported as a
warning with an id and a message (the hidden `--internal` is named by one of them).
REQ-IRJSON-021: each sits on the node of its declaring command, `recursive`
when inheritable.

- When I run `sh -c "./bin/showcase_app __dump-registry 2>/dev/null"`
- Then the output contains `"kind": "exactly-one"`
- And the output contains `"recursive": true`
- And the output contains `"kind": "requires"`
- And the output contains `"kind": "implies"`
- And the output contains `"kind": "conflicts"`
- And the output contains `"kind": "rule"`
- And the output contains `"id": "legacy-cache"`
- And the output contains `"severity": "warning"`
- And the output contains `"x-aclida-environments": [`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/showcase_app bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `  = help: to list the commands, run 'showcase_app --help'`
- And the output contains `exit: 2`

## Scenario: the parse-error hooks run before the diagnostic (KI-025)

On_Command_Not_Found and On_Parse_Error print a trace on every run: no flag is
bound when they run.

- When I run `sh -c "./bin/showcase_app bogus; echo exit: $?"`
- Then the output contains `[hook on_command_not_found] nearest-command suggestion surface`
- And the output contains `exit: 2`
- When I run `sh -c "./bin/showcase_app install ada --bogus; echo exit: $?"`
- Then the output contains `[hook on_parse_error] parse error observed`
- And the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 2`
