# Feature: doc_producer_demo — documentation producer and registry dump

End-to-end scenarios for `doc_producer_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

## Scenario: the root command points to the registry dump

- When I run `./bin/doc_producer_demo`
- Then I get no error
- And the output contains `doc_producer_demo is a documentation producer; nothing to execute.`
- And the output contains `Export the registry with: doc_producer_demo __dump-registry`

## Scenario: the registry dump is an aclida-2 JSON document

- When I run `sh -c "./bin/doc_producer_demo __dump-registry | head -n 1"`
- Then the output is `{`
- When I run `./bin/doc_producer_demo __dump-registry`
- Then I get no error
- And the output contains `"schema": "aclida-2"`
- And the output contains `"title": "doc_producer_demo"`
- And the output contains `"version": "0.1.0"`

## Scenario: a reader that closes the pipe is not an error

`head` closes the pipe as soon as it has its line. Whether the writer still
has data pending when that happens depends on the pipe buffer (64 KiB) and on
scheduling, so this scenario asserts the part that holds every time: the run
never reports an error and never dies with an unhandled exception. The quiet
stop itself (status 141) is proven deterministically in
`libs/cli/tests/src/aclida_lost_reader_tests.adb`, which writes into a pipe
whose read end is already closed.

- When I run `bash -c "./bin/doc_producer_demo __dump-registry | head -n 1 >/dev/null; echo pipestatus: ${PIPESTATUS[0]}"`
- Then the output does not contain `error`
- And the output does not contain `unhandled exception`

## Scenario: the registry dump mentions aclida-doc, not aclida-man

- When I run `./bin/doc_producer_demo __dump-registry`
- Then the output contains `"summary": "Documentation producer reference app (feeds aclida-doc)"`
- And the output does not contain `aclida-man`

## Scenario: the registry dump names the categories without a colon

- When I run `./bin/doc_producer_demo __dump-registry`
- Then the output contains `"name": "Output options",`
- And the output contains `"name": "Lifecycle commands",`
- And the output does not contain `options:"`
- And the output does not contain `commands:"`

## Scenario: the registry dump declares exit code 2 as a usage error

- When I run `./bin/doc_producer_demo __dump-registry`
- Then the output contains
```
        "code": 2,
        "description": "Usage error"
```
- And the output contains
```
            "code": 69,
            "description": "Document store unavailable (EX_UNAVAILABLE)"
```

## Scenario: the registry dump carries env bindings, deprecation and hidden entities

- When I run `./bin/doc_producer_demo __dump-registry`
- Then the output contains `"x-aclida-env-prefix": "DOCGEN"`
- And the output contains `"x-aclida-env": "DOCPROD_CONFIG"`
- And the output contains `"x-aclida-deprecation-message": "the cache layout is always current since 1.1; drop the flag"`
- And the output contains `"name": "--internal-census"`
- And the output contains `"name": "_introspect"`
- And the output contains `"hidden": true`

## Scenario: the registry dump carries the option value surface facets

REQ-IRJSON-018 AC1-AC3 (ADR-0031): an optional-value option (holder
`"required": false` with its implicit value), `--exclude` with the
delimiters `,;` and an option with a default hint. Only the members are
checked here; the full dump is the regenerated golden
`libs/docgen/test-data/dumps/doc_producer_demo.json`. The facets come from
`collect --exclude` (delimiters), `serve --open` (implicit value `system`)
and `serve --title` (hint `<app name> <version>`).

- When I run `./bin/doc_producer_demo __dump-registry`
- Then I get no error
- And the output contains `"name": "--exclude"`
- And the output contains `"x-aclida-delimiter": ","`
- And the output contains `"x-aclida-delimiter-alternatives": [`
- And the output contains `"required": false`
- And the output contains `"x-aclida-implicit-value": "system"`
- And the output contains `"x-aclida-default-hint": "<app name> <version>"`

## Scenario: the registry dump carries the documentation facets of the aclida-2 renderers

The constraint, the value provider, the standalone entries and the positional
facets that `aclida-doc` renders (REQ-MAN-012..015): the full dump is the
regenerated golden `libs/docgen/test-data/dumps/doc_producer_demo.json`.

- When I run `./bin/doc_producer_demo __dump-registry`
- Then I get no error
- And the output contains `"x-aclida-value-providers": [`
- And the output contains `"docprod.site-config"`
- And the output contains `"kind": "co-occurring"`
- And the output contains `"x-aclida-deprecation-message": "use --title"`
- And the output contains `"name": "DOCPROD_SYNC_TOKEN"`
- And the output contains `"allowEmpty": true`
- And the output contains `"*.bak"`

## Scenario: a multi-valued default shows every value in the help

FUNC-HELP-007: the default annotation lists all the declared defaults.

- When I run `./bin/doc_producer_demo collect --help`
- Then I get no error
- And the output contains `[default: *.tmp, *.bak]`

## Scenario: the help shows the doc-rich metadata

- When I run `./bin/doc_producer_demo --help`
- Then I get no error
- And the output contains `doc_producer_demo: Documentation producer reference app (feeds aclida-doc)`
- And the output contains `authors: Demo Maintainers, Demo Contributors`
- And the output contains `Usage: doc_producer_demo [OPTIONS] [COMMAND]`
- And the output contains `[env: DOCPROD_CONFIG]`
- And the output contains `[env: DOCGEN_TOKEN, sensitive]`
- And the output contains `pipeline  How this app feeds the doc renderers`
- And the output contains `2  Usage error`
- And the output contains `doc_producer_demo __dump-registry | aclida-doc --output-dir man/`
- And the output does not contain `aclida-man`

## Scenario: hidden entities stay out of the help

- When I run `./bin/doc_producer_demo --help`
- Then the output does not contain `_introspect`
- And the output does not contain `--internal-census`

## Scenario: the sub-commands run their stand-in handlers

- When I run `./bin/doc_producer_demo config get render.allow_tokens`
- Then I get no error
- And the output is `config get: stand-in handler (would print the configuration value).`
- When I run `./bin/doc_producer_demo config set k v`
- Then the output is `config set: stand-in handler (would store the configuration value).`
- When I run `./bin/doc_producer_demo serve --open`
- Then the output is `serve: stand-in handler (would run the demo document server).`
- When I run `./bin/doc_producer_demo collect ./out ./man --exclude *.tmp`
- Then the output is `collect: stand-in handler (would gather the given paths).`

## Scenario: serve needs --bind or --open, the other commands do not

`serve` declares `At_Least_One ([--bind, --open])` on itself (FUNC-VAL-017,
ADR-0034); the default of `--bind` does not count.

- When I run `sh -c "./bin/doc_producer_demo serve; echo exit: $?"`
- Then the output is
```
error: one of '--bind', '--open' is required
  |
  | doc_producer_demo serve
  |                        ^ add one of them here
  = help: add one of '--bind', '--open'
exit: 2
```
- When I run `./bin/doc_producer_demo serve --bind 0.0.0.0`
- Then I get no error
- When I run `sh -c "./bin/doc_producer_demo config get render.allow_tokens; echo exit: $?"`
- Then the output does not contain `is required`
- And the output contains `exit: 0`

## Scenario: collect requires at least one path

- When I run `sh -c "./bin/doc_producer_demo collect; echo exit: $?"`
- Then the output is
```
error: the argument '<paths>' is required
  |
  | doc_producer_demo collect
  |                          ^
exit: 2
```

## Scenario: sync stops on an unmet prerequisite

The staging directory `/var/tmp/docprod` and `DOCPROD_SYNC_TOKEN` are not
provided, so a prerequisite fails with exit code 1.

- When I run `sh -c "env -u DOCPROD_SYNC_TOKEN ./bin/doc_producer_demo sync; echo exit: $?"`
- Then the output contains `error: the document staging directory must exist before syncing`
- And the output does not contain `stand-in handler`
- And the output contains `exit: 1`

## Scenario: the pipeline topic prints its text

- When I run `./bin/doc_producer_demo pipeline`
- Then I get no error
- And the output contains `PIPELINE - how doc_producer_demo feeds the doc renderers`
- And the output contains `doc_producer_demo __dump-registry | aclida-doc --output-dir man/`
- And the output contains `backslashes such as \mnt\share and a Windows path C:\Users\demo`

## Scenario: sub-command help shows options and exit codes

- When I run `./bin/doc_producer_demo serve --help`
- Then I get no error
- And the output contains `Usage: doc_producer_demo serve [OPTIONS]`
- And the output contains `-b, --bind <BIND>`
- And the output contains `69  Document store unavailable (EX_UNAVAILABLE)`
- And the output contains `--open[=<OPEN>]`
- And the output contains `[default: <app name> <version>]`
- When I run `./bin/doc_producer_demo config --help`
- Then the output contains `-s, --store <STORE>`
- And the output contains `get  Print a configuration value`
- When I run `./bin/doc_producer_demo config get --help`
- Then the output contains
```
Inherited Options:
  -s, --store <STORE>          Configuration store used by get/set
```
- And the output does not contain `--version`

## Scenario: an unknown command is a usage error

- When I run `sh -c "./bin/doc_producer_demo bogus; echo exit: $?"`
- Then the output contains `error: unknown command 'bogus'`
- And the output contains `= help: to list the commands, run 'doc_producer_demo --help'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/doc_producer_demo --version`
- Then the output is `doc_producer_demo 0.1.0`
