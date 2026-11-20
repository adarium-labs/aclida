# Feature: translator_failure — a translation callback that raises

End-to-end scenarios for `translator_failure` (run by `tools/run_e2e.sh` in the
example directory). The callback raises while the environment variable
`TRANSLATOR_FAULT` is set (ADR-0042, record-and-contain): the run keeps its
default texts, writes one `callback-error` record, and exits with the code the
numbered failures decide (T3-11, study section 3.7). bbt 0.3.0 merges standard
error into the output.

## Scenario: a parse error with a failing translator keeps the usage code

- When I run `sh -c "env TRANSLATOR_FAULT=1 ./bin/translator_failure --bogus; echo exit: $?"`
- Then the output is
```
error: unknown option '--bogus'
  |
  | translator_failure --bogus
  |                    ^^^^^^^
error: CONSTRAINT_ERROR: fault injected
exit: 2
```

## Scenario: an in-run help request with a failing translator exits 3

- When I run `sh -c "env TRANSLATOR_FAULT=1 ./bin/translator_failure --help; echo exit: $?"`
- Then the output contains `Usage: translator_failure [OPTIONS] [COMMAND]`
- And the output contains `error: CONSTRAINT_ERROR: fault injected`
- And the output contains `exit: 3`

## Scenario: without the fault a parse error is unchanged

- When I run `sh -c "./bin/translator_failure --bogus; echo exit: $?"`
- Then the output contains `error: unknown option '--bogus'`
- And the output contains `exit: 2`
- And the output does not contain `fault injected`

## Scenario: a run that never consults the translator is unaffected by the fault

- When I run `sh -c "env TRANSLATOR_FAULT=1 ./bin/translator_failure; echo exit: $?"`
- Then the output is `exit: 0`
