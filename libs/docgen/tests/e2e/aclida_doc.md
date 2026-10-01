# Feature: aclida-doc — man and Markdown pages from the Command IR JSON dump

End-to-end scenarios for the `aclida-doc` tool (run by `tools/run_e2e.sh`
with `libs/docgen` as the working directory). bbt 0.3.0 merges standard
error into the output.

Pages are written into the scratch directory `e2e-out`, recreated empty by
each scenario and removed by its last step. The goldens under
`test-data/goldens/` are rendered with `--date 2026-09-24`
(`scripts/regen_fixtures.sh`), so every golden comparison pins that date.

Exit codes (README): 0 pages written, 1 usage error, 2 invalid dump,
3 write failure.

## Scenario: the help lists the shared and the man-only options

- When I run `./bin/aclida-doc --help`
- Then I get no error
- And the output contains `Usage: aclida-doc [OPTIONS]`
- And the output contains `--output-dir <OUTPUT_DIR>`
- And the output contains `--input <INPUT>`
- And the output contains `--format <FORMAT>`
- And the output contains `Allowed: man, markdown`
- And the output contains `--section <SECTION>`
- And the output contains `--date <DATE>`

## Scenario: the option constraints are declared, the descriptions carry only the meaning

REQ-MAN-011 AC1, FUNC-HELP-020 AC1, FUNC-HELP-021 AC3 (ADR-0031, KI-012).
The constraints are rendered by the framework annotations; the
descriptions no longer repeat them. The help is flattened (`tr -s`) so
that a wrapped description or annotation still matches.

- When I run `sh -c "./bin/aclida-doc --help | tr -s '[:space:]' ' '"`
- Then I get no error
- And the output contains `directory for generated pages (created if missing)`
- And the output contains `output format`
- And the output contains `man section`
- And the output contains `filename/reference separator (shared by both formats)`
- And the output contains `override the .TH source`
- And the output contains `override the .TH manual`
- And the output contains `suppress an optional man section`
- And the output contains `(required)`
- And the output contains `[default: man]`
- And the output contains `[default: 1]`
- And the output contains `Allowed: [1 .. 9]`
- And the output contains `[default: -]`
- And the output contains `[default: <title> <version>]`
- And the output contains `[default: <title>]`
- And the output contains `(values separated by ',')`
- And the output does not contain `(REQUIRED)`
- And the output does not contain `(default:`
- And the output does not contain `1..9`
- And the output does not contain `man | markdown`
- And the output does not contain `comma-separated`

## Scenario: the version flag prints the tool version

- When I run `./bin/aclida-doc --version`
- Then the output is `aclida-doc 0.1.0-dev`
- And I get no error

## Scenario: man pages rendered from a dump file equal the goldens

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --input test-data/dumps/showcase_app.json --output-dir e2e-out --date 2026-09-24`
- Then I get no error
- And file `e2e-out/showcase_app.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app.1`
- And file `e2e-out/showcase_app-install.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-install.1`
- And file `e2e-out/showcase_app-remove.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-remove.1`
- And file `e2e-out/showcase_app-config.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-config.1`
- And file `e2e-out/showcase_app-config-get.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-config-get.1`
- And file `e2e-out/showcase_app-tag.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-tag.1`
- And file `e2e-out/showcase_app-stats.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-stats.1`
- And file `e2e-out/showcase_app-shortcut-add.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-shortcut-add.1`
- And file `e2e-out/showcase_app-concepts.1` is equal to file `test-data/goldens/man/showcase_app/showcase_app-concepts.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: the explicit man format gives the same pages

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --format man --input test-data/dumps/doc_producer_demo.json --output-dir e2e-out --date 2026-09-24`
- Then I get no error
- And file `e2e-out/doc_producer_demo.1` is equal to file `test-data/goldens/man/doc_producer_demo/doc_producer_demo.1`
- And file `e2e-out/doc_producer_demo-pipeline.1` is equal to file `test-data/goldens/man/doc_producer_demo/doc_producer_demo-pipeline.1`
- And file `e2e-out/doc_producer_demo-config-set.1` is equal to file `test-data/goldens/man/doc_producer_demo/doc_producer_demo-config-set.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: Markdown pages rendered from a dump file equal the goldens

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --format markdown --input test-data/dumps/showcase_app.json --output-dir e2e-out --date 2026-09-24`
- Then I get no error
- And file `e2e-out/showcase_app.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app.md`
- And file `e2e-out/showcase_app-install.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-install.md`
- And file `e2e-out/showcase_app-remove.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-remove.md`
- And file `e2e-out/showcase_app-config.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-config.md`
- And file `e2e-out/showcase_app-config-get.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-config-get.md`
- And file `e2e-out/showcase_app-tag.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-tag.md`
- And file `e2e-out/showcase_app-stats.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-stats.md`
- And file `e2e-out/showcase_app-shortcut-add.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-shortcut-add.md`
- And file `e2e-out/showcase_app-concepts.md` is equal to file `test-data/goldens/markdown/showcase_app/showcase_app-concepts.md`
- And there is no file `e2e-out/index.md`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: the dump is read from standard input when --input is absent

- Given the new directory `e2e-out`
- When I run `sh -c "cat test-data/dumps/hello_world.json | ./bin/aclida-doc --output-dir e2e-out --date 2026-09-24"`
- Then I get no error
- And file `e2e-out/hello_world.1` is equal to file `test-data/goldens/man/hello_world/hello_world.1`
- And file `e2e-out/hello_world-help.1` is equal to file `test-data/goldens/man/hello_world/hello_world-help.1`
- And file `e2e-out/hello_world-version.1` is equal to file `test-data/goldens/man/hello_world/hello_world-version.1`
- And file `e2e-out/hello_world-completion.1` is equal to file `test-data/goldens/man/hello_world/hello_world-completion.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: Markdown pages can be rendered from standard input

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --format markdown --output-dir e2e-out < test-data/dumps/hello_world.json"`
- Then I get no error
- And file `e2e-out/hello_world.md` is equal to file `test-data/goldens/markdown/hello_world/hello_world.md`
- And file `e2e-out/hello_world-help.md` is equal to file `test-data/goldens/markdown/hello_world/hello_world-help.md`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: the output directory is created when missing

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --input test-data/dumps/hello_world.json --output-dir e2e-out/man --date 2026-09-24`
- Then I get no error
- And there is a file `e2e-out/man/hello_world.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: every missing level of the output directory is created

- When I run `./bin/aclida-doc --input test-data/dumps/hello_world.json --output-dir e2e-out/nested/man --date 2026-09-24`
- Then I get no error
- And there is a file `e2e-out/nested/man/hello_world.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: --section changes the page extension and the .TH section

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --section 7 --input test-data/dumps/hello_world.json --output-dir e2e-out --date 2026-09-24`
- Then I get no error
- And there is a file `e2e-out/hello_world-help.7`
- And there is no file `e2e-out/hello_world.1`
- And file `e2e-out/hello_world.7` contains `.TH HELLO_WORLD 7 "2026-09-24" "hello_world 2.0.0" "hello_world"`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: --separator changes the page file names

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --format markdown --separator _ --input test-data/dumps/hello_world.json --output-dir e2e-out`
- Then I get no error
- And there is a file `e2e-out/hello_world_help.md`
- And there is a file `e2e-out/hello_world_version.md`
- And there is no file `e2e-out/hello_world-help.md`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: SOURCE_DATE_EPOCH sets the reproducibility date

- Given the new directory `e2e-out`
- When I run `env SOURCE_DATE_EPOCH=1790208000 ./bin/aclida-doc --input test-data/dumps/hello_world.json --output-dir e2e-out`
- Then I get no error
- And file `e2e-out/hello_world.1` is equal to file `test-data/goldens/man/hello_world/hello_world.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a missing --output-dir is a usage error

- When I run `sh -c "./bin/aclida-doc --input test-data/dumps/hello_world.json; echo exit: $?"`
- Then the output contains `error: the option '--output-dir' is required`
- And the output contains `exit: 1`

## Scenario: an unknown --format value is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --format pdf --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains
```
error: value 'pdf' is not one of the allowed values: 'man', 'markdown'
  |
  | aclida-doc --format pdf --input …
  |            -------- ^^^
```
- And the output contains `exit: 1`
- And there is no file `e2e-out/hello_world.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a second word after the delimited --no-section is an unexpected argument

FUNC-PARSE-023 AC16, REQ-MAN-011 AC2. Changed by design (ADR-0031, tech
spec 4.7.4): `--no-section` now declares the delimiter `,` with `One_Word`,
so the `= note: option '--no-section' takes one value per occurrence` line
is no longer printed (its maximum counts fields, not words); the help line
comes from the declaration.

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --no-section EXAMPLES AUTHORS --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains
```
error: unexpected argument 'AUTHORS'
  |
  | aclida-doc --no-section EXAMPLES AUTHORS --input …
  |            ------------          ^^^^^^^
  = help: repeat the option or use a list: '--no-section EXAMPLES,AUTHORS'
```
- And the output does not contain `= note:`
- And the output contains `exit: 1`
- And there is no file `e2e-out/hello_world.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a --no-section list and repeated --no-section suppress the same sections

REQ-MAN-011 AC2, FUNC-PARSE-015: the framework splits `EXAMPLES,AUTHORS`
into two values. `hello_world.1` has an AUTHORS section and
`hello_world-help.1` an EXAMPLES section in the goldens.

- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --no-section EXAMPLES,AUTHORS --input test-data/dumps/hello_world.json --output-dir e2e-out --date 2026-09-24`
- Then I get no error
- And there is a file `e2e-out/hello_world.1`
- And file `e2e-out/hello_world.1` does not contain `.SH AUTHORS`
- And file `e2e-out/hello_world-help.1` does not contain `.SH EXAMPLES`
- And file `e2e-out/hello_world-help.1` contains `.SH OPTIONS`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`
- Given the new directory `e2e-out`
- When I run `./bin/aclida-doc --no-section EXAMPLES --no-section AUTHORS --input test-data/dumps/hello_world.json --output-dir e2e-out --date 2026-09-24`
- Then I get no error
- And file `e2e-out/hello_world.1` does not contain `.SH AUTHORS`
- And file `e2e-out/hello_world-help.1` does not contain `.SH EXAMPLES`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: the own dump of aclida-doc carries the default hints and the delimiter

REQ-MAN-011 AC4, REQ-IRJSON-018 AC2/AC3: `--source` and `--manual` carry
`x-aclida-default-hint` (and no `x-aclida-default`), the `--no-section`
holder carries `x-aclida-delimiter` (one character, no alternatives, no
word-capture member for `One_Word`).

- When I run `./bin/aclida-doc __dump-registry`
- Then I get no error
- And the output contains `"x-aclida-default-hint": "<title> <version>"`
- And the output contains `"x-aclida-default-hint": "<title>"`
- And the output contains `"x-aclida-delimiter": ","`
- And the output contains `"description": "suppress an optional man section",`
- And the output does not contain `x-aclida-delimiter-alternatives`
- And the output does not contain `x-aclida-word-capture`
- And the output does not contain `comma-separated`

## Scenario: a man-only flag under --format markdown is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --format markdown --section 3 --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: when '--format' = 'markdown', '--section' cannot be used`
- And the output contains `exit: 1`
- And there is no file `e2e-out/hello_world.md`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a --section out of 1..9 is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --section 10 --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: value '10' is not an integer in the range 1 .. 9`
- And the output contains `  |            --------- ^^`
- And the output contains `exit: 1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a malformed --date is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --date 2026-13-45 --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: the date must have the form YYYY-MM-DD`
- And the output contains `------ ^^^^^^^^^^`
- And the output contains `exit: 1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a forbidden --separator is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --separator / --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: the separator must have 1 to 4 printable characters`
- And the output contains `exit: 1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: an invalid SOURCE_DATE_EPOCH is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "SOURCE_DATE_EPOCH=abc ./bin/aclida-doc --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: the value of the environment variable 'SOURCE_DATE_EPOCH' is not a number`
- And the output contains `exit: 1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a repeated option is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --format man --format man --input test-data/dumps/hello_world.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: option '--format' cannot be used more than once`
- And the output contains `  |            --------     ^^^^^^^^ second occurrence`
- And the output contains `  = help: remove one of them`
- And the output contains `exit: 1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: an unknown option is a usage error

- When I run `sh -c "./bin/aclida-doc --bogus --input test-data/dumps/hello_world.json; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 1`

## Scenario: an unreadable input file is a usage error

- Given the new directory `e2e-out`
- When I run `sh -c "./bin/aclida-doc --input e2e-no-such-dump.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: cannot open the dump file`
- And the output contains `= note: the path is 'e2e-no-such-dump.json'`
- And the output contains `exit: 1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a malformed JSON dump is an invalid-dump error

- Given the new directory `e2e-out`
- Given the new file `e2e-malformed.json` containing `{"opencli": "0.1", `
- When I run `sh -c "./bin/aclida-doc --input e2e-malformed.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: expected a JSON string value`
- And the output contains `= note: the error is at '$' in the dump`
- And the output contains `exit: 2`
- And there is no file `e2e-out/hello_world.1`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: a JSON document that is not an object is an invalid-dump error

- Given the new directory `e2e-out`
- When I run `sh -c "echo '[1, 2]' | ./bin/aclida-doc --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: the dump document must be a JSON object (aclida-1 envelope)`
- And the output contains `exit: 2`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: an envelope with foreign members is an invalid-dump error

- Given the new directory `e2e-out`
- Given the new file `e2e-envelope.json` containing `{"foo": 1}`
- When I run `sh -c "./bin/aclida-doc --input e2e-envelope.json --output-dir e2e-out; echo exit: $?"`
- Then the output contains `error: envelope must carry exactly the opencli, schema, info and command members`
- And the output contains `exit: 2`
- When I run `rm -rf e2e-out`
- Then there is no dir `e2e-out`

## Scenario: an output directory that cannot be created is a write failure

- Given the new file `e2e-blocker` containing `not a directory`
- When I run `sh -c "./bin/aclida-doc --input test-data/dumps/hello_world.json --output-dir e2e-blocker/man; echo exit: $?"`
- Then the output contains `error: cannot create the output directory`
- And the output contains `= note: the path is 'e2e-blocker/man'`
- And the output contains `exit: 3`
