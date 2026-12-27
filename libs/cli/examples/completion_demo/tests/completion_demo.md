# Feature: completion_demo — completion metadata and script generation

End-to-end scenarios for `completion_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

The `__complete` protocol prints the directive on the first line, then one
candidate per line.

## Scenario: the root command prints its overview

- When I run `./bin/completion_demo`
- Then I get no error
- And the output contains `project build  Nested leaf that inherits --project-dir from 'project'`
- And the output contains `completion_demo completion bash`

## Scenario: generate reports the parsed options

- When I run `./bin/completion_demo generate --output ./demo.sh --format json`
- Then I get no error
- And the output contains `Output option (--output, Value_Hint => File_Path): ./demo.sh`
- And the output contains `Format option (--format, Completion_Provider): json`
- And there is no file `demo.sh`

## Scenario: generate uses its defaults

- When I run `./bin/completion_demo generate`
- Then I get no error
- And the output contains `Output option (--output, Value_Hint => File_Path): stdout`
- And the output contains `Format option (--format, Completion_Provider): text`

## Scenario: generate rejects a format outside the allowed values

- When I run `sh -c "./bin/completion_demo generate --format xml; echo exit: $?"`
- Then the output contains
```
error: value 'xml' is not one of the allowed values: 'json', 'yaml', 'text'
  |
  | completion_demo generate --format xml
  |                          -------- ^^^
exit: 2
```

## Scenario: inspect reports the configuration directory

- When I run `./bin/completion_demo inspect --config-dir /tmp/cfg`
- Then I get no error
- And the output contains `Config directory (--config-dir, Value_Hint => Dir_Path): /tmp/cfg`
- When I run `./bin/completion_demo inspect`
- Then the output contains `Config directory (--config-dir, Value_Hint => Dir_Path): <unset>`

## Scenario: project and project build mention only their real options

- When I run `./bin/completion_demo project`
- Then I get no error
- And the output contains `=== Completion Nested-Chain Demo (FUNC-SHELL-015) ===`
- And the output contains `-> --project-dir (inherited from 'project')`
- And the output contains `-> --tag        (local to 'build')`
- When I run `./bin/completion_demo project --project-dir /tmp build --tag quick --tag slow`
- Then I get no error
- And the output contains `'project build' offers the repeatable --tag option and inherits`
- And the output contains `an already-used non-repeatable option (--project-dir) is dropped from TAB.`

## Scenario: project build rejects a tag outside the allowed values

- When I run `sh -c "./bin/completion_demo project build --tag nope; echo exit: $?"`
- Then the output contains `error: value 'nope' is not one of the allowed values: 'quick', 'slow', 'debug'`
- And the output contains `| completion_demo project build --tag nope`
- And the output contains `exit: 2`

## Scenario: completion bash prints a bash completion script

- When I run `./bin/completion_demo completion bash`
- Then I get no error
- And the output contains `# Bash completion for completion_demo`
- And the output contains `completion_demo __complete --`
- And the output contains `complete -F _completion_demo_completions completion_demo`

## Scenario: completion prints zsh, fish and powershell scripts

- When I run `./bin/completion_demo completion zsh`
- Then I get no error
- And the output contains `#compdef completion_demo`
- When I run `./bin/completion_demo completion fish`
- Then the output contains `# Fish completion for completion_demo`
- When I run `./bin/completion_demo completion powershell`
- Then the output contains `Register-ArgumentCompleter -CommandName 'completion_demo'`

## Scenario: the shell is auto-detected from SHELL

- When I run `env SHELL=/bin/bash ./bin/completion_demo completion`
- Then I get no error
- And the output contains `# Bash completion for completion_demo`

## Scenario: an undetermined or unsupported shell exits with 1

- When I run `sh -c "env -u SHELL ./bin/completion_demo completion; echo exit: $?"`
- Then the output contains `error: cannot find the current shell`
- And the output contains `= help: write the name of the shell: 'completion_demo completion <bash|zsh|fish|powershell>'`
- And the output contains `exit: 1`
- When I run `sh -c "SHELL=/bin/tcsh ./bin/completion_demo completion; echo exit: $?"`
- Then the output contains `error: the current shell 'tcsh' is not supported`
- And the output contains `= note: supported shells: bash >= 4.4, zsh >= 5.0, fish >= 3.0, powershell >= 5.1`
- And the output contains `exit: 1`

## Scenario: an unknown shell selector is a usage error

The value is listed in the message; the suggestion is a `help:` line.

- When I run `sh -c "./bin/completion_demo completion csh; echo exit: $?"`
- Then the output contains `error: value 'csh' is not one of the allowed values: 'bash', 'zsh', 'fish', 'powershell'/'pwsh'`
- And the output contains `| completion_demo completion csh`
- And the output contains `^^^ for the argument '<shell>'`
- And the output contains `= help: a similar value exists: 'zsh'`
- And the output contains `exit: 2`

## Scenario: completion --install writes the script under the given HOME

HOME is redirected to a scratch directory inside the example, removed afterwards.

- When I run `sh -c "env HOME=./tmp-home XDG_DATA_HOME= XDG_CONFIG_HOME= ./bin/completion_demo completion --install fish; echo exit: $?; test -f tmp-home/.config/fish/completions/completion_demo.fish && echo installed; rm -rf tmp-home"`
- Then the output contains `Installed completion_demo completions for fish:`
- And the output contains `exit: 0`
- And the output contains `installed`
- And there is no directory `tmp-home`

## Scenario: __complete offers the top-level commands

- When I run `sh -c "./bin/completion_demo __complete -- ''"`
- Then I get no error
- And the output contains `generate`
- And the output contains `inspect`
- And the output contains `project`
- When I run `./bin/completion_demo __complete -- g`
- Then the output is
```
0
generate
```

## Scenario: __complete offers the allowed format values in order

- When I run `sh -c "./bin/completion_demo __complete -- generate --format ''"`
- Then I get no error
- And the output is
```
4
json
yaml
text
```
- When I run `./bin/completion_demo __complete -- generate --format j`
- Then the output is
```
4
json
```

## Scenario: __complete delegates paths to the shell through the directive

- When I run `sh -c "./bin/completion_demo __complete -- generate --output ''"`
- Then the output is `8`
- When I run `sh -c "./bin/completion_demo __complete -- inspect --config-dir ''"`
- Then the output is `16`

## Scenario: __complete writes the zsh and fish directive without a leading space

The directive is the first line. A one-digit directive (0) and a two-digit
one (16) are both bare integers, as the Bash backend already prints them.

- When I run `sh -c "env ACLIDA_COMPLETE_SHELL=zsh ./bin/completion_demo __complete -- inspect --config-dir '' | head -n 1"`
- Then the output is `16`
- When I run `sh -c "env ACLIDA_COMPLETE_SHELL=zsh ./bin/completion_demo __complete -- g | head -n 1"`
- Then the output is `0`
- When I run `sh -c "env ACLIDA_COMPLETE_SHELL=fish ./bin/completion_demo __complete -- inspect --config-dir '' | head -n 1"`
- Then the output is `16`

## Scenario: __complete offers the generate options

- When I run `./bin/completion_demo __complete -- generate -`
- Then the output contains `--output`
- And the output contains `--format`
- And the output contains `-f`

## Scenario: __complete offers inherited and repeatable options in the nested chain

- When I run `./bin/completion_demo __complete -- project build --`
- Then the output contains `--tag`
- And the output contains `--project-dir`
- When I run `./bin/completion_demo __complete -- project build --tag quick --`
- Then the output contains `--tag`

## Scenario: __complete reaches the leaf after a parent option value

- When I run `sh -c "./bin/completion_demo __complete -- project --project-dir /x build ''"`
- Then I get no error
- And the output is
```
0
--tag
-t
--color
--help
-h
```

## Scenario: __complete offers the declared allowed values

- When I run `sh -c "./bin/completion_demo __complete -- project build --tag ''"`
- Then the output is
```
6
quick
slow
debug
```
- When I run `./bin/completion_demo __complete -- project build --tag q`
- Then the output is
```
6
quick
```

## Scenario: __complete keeps the delimited prefix of a tag value

FUNC-SHELL-020 AC1, AC5 (ADR-0031). `project build --tag` declares the
delimiters `,;` and the allowed values `quick`, `slow`, `debug`: the part up
to the last delimiter is kept and the rest is filtered. The directive line
is not pinned here (only the candidates).

- When I run `./bin/completion_demo __complete -- project build --tag quick,s`
- Then I get no error
- And the output contains `quick,slow`
- And the output does not contain `quick,quick`
- And the output does not contain `quick,debug`
- When I run `sh -c "./bin/completion_demo __complete -- project build --tag 'slow;'"`
- Then the output contains `slow;quick`
- And the output contains `slow;slow`
- And the output contains `slow;debug`

## Scenario: __complete completes an attached tag value

FUNC-SHELL-020 AC2. Whole word (`--tag=quick,d`, zsh/fish/PowerShell shape)
keeps the `--tag=` part; the bash shape (`--tag`, `=`, `quick,d`) gets the
value only (tech spec 4.10, step 5).

- When I run `./bin/completion_demo __complete -- project build --tag=quick,d`
- Then I get no error
- And the output contains `--tag=quick,debug`
- When I run `./bin/completion_demo __complete -- project build --tag = quick,d`
- Then the output contains `quick,debug`
- And the output does not contain `--tag=quick,debug`

## Scenario: __complete never offers the values of a bare optional-value option

FUNC-SHELL-020 AC3. `project build --color` is an optional-value
enumeration (`always`, `never`, `auto`): a bare `--color` is a complete
occurrence, the next word completes as if it took no value.

- When I run `sh -c "./bin/completion_demo __complete -- project build --color ''"`
- Then I get no error
- And the output contains `--tag`
- And the output does not contain `always`
- And the output does not contain `never`
- And the output does not contain `auto`

## Scenario: __complete offers the optional values after --color=

FUNC-SHELL-020 AC4 (whole-word shape, then the bash `=` shape).

- When I run `./bin/completion_demo __complete -- project build --color=`
- Then I get no error
- And the output contains `--color=always`
- And the output contains `--color=never`
- And the output contains `--color=auto`
- When I run `./bin/completion_demo __complete -- project build --color=n`
- Then the output contains `--color=never`
- And the output does not contain `always`
- And the output does not contain `auto`
- When I run `sh -c "./bin/completion_demo __complete -- project build --color = n"`
- Then the output contains `never`
- And the output does not contain `--color=never`
- And the output does not contain `always`

## Scenario: a tag list is split and every field is checked

FUNC-PARSE-015: each field is converted on its own; the error points at
the bad field.

- When I run `sh -c "./bin/completion_demo project build --tag quick,nope; echo exit: $?"`
- Then the output contains `error: value 'nope' is not one of the allowed values: 'quick', 'slow', 'debug'`
- And the output contains `exit: 2`
- When I run `./bin/completion_demo project build --tag quick,slow`
- Then I get no error

## Scenario: __complete offers the shell names of the completion command

- When I run `sh -c "./bin/completion_demo __complete -- completion ''"`
- Then the output contains `bash`
- And the output contains `zsh`
- And the output contains `fish`
- And the output contains `powershell`
- And the output contains `--install`

## Scenario: the completion help shows its examples with the program name

- When I run `./bin/completion_demo completion --help`
- Then I get no error
- And the output contains `Examples:`
- And the output contains `  completion_demo completion bash   Output the Bash completion script`
- And the output does not contain `<app>`

## Scenario: __complete drops an already-used non-repeatable option

- When I run `./bin/completion_demo __complete -- generate --format json --`
- Then the output contains `--output`
- And the output does not contain `--format`

## Scenario: the version flag prints the application version

- When I run `./bin/completion_demo --version`
- Then the output is `completion_demo 1.0.0`

## Scenario: the help lists the commands and generate lists its options

- When I run `./bin/completion_demo --help`
- Then I get no error
- And the output contains `Usage: completion_demo [OPTIONS] [COMMAND]`
- And the output contains `generate    Show completion-aware output options`
- And the output contains `project     Namespace for the nested completion chain`
- And the output contains `completion  Generate shell completion scripts`
- When I run `./bin/completion_demo generate --help`
- Then the output contains `Usage: completion_demo generate [OPTIONS]`
- And the output contains `-o, --output <OUTPUT>`
- And the output contains `-f, --format <FORMAT>`
- When I run `./bin/completion_demo project build --help`
- Then the output contains `Usage: completion_demo project build [OPTIONS]`
- And the output contains
```
  -t, --tag <TAG…>             Repeatable tag (suggested again even after use)
                               (1 or more values) (repeatable) (values separated
                               by ',' or ';') Allowed: ['quick', 'slow',
                               'debug']
  --color[=<COLOR>]            Colorize the build log (a bare --color means
                               always)
```
- And the output does not contain `allowed values:`
- And the output contains
```
Inherited Options:
  --project-dir <PROJECT_DIR>  Root project directory (inherited by nested
                               subcommands)
```
