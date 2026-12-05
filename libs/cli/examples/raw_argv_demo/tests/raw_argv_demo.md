# Feature: raw_argv_demo — raw argv octets and text of a string argument

End-to-end scenarios for `raw_argv_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

The shell builds the file name from octets (`printf`), so the bytes reach the
program's argv unchanged. Each value is printed as hex octets: `raw` is
`Get_Raw_Value` (the raw value, rule: ADR-0045 section 4), `text` is `Get_Value` (UTF-8; each
ill-formed subpart replaced by U+FFFD, `EF BF BD`).

## Scenario: a Latin-1 file name reaches the handler byte-exact

The name is `caf`, then the octet E9 (Latin-1 `é`, not valid UTF-8), then
`.txt`. The raw value keeps E9; the text replaces it with U+FFFD.

- When I run `sh -c "./bin/raw_argv_demo $(printf 'caf\\351.txt'); echo exit: $?"`
- Then the output is
```
raw : 63 61 66 E9 2E 74 78 74
text: 63 61 66 EF BF BD 2E 74 78 74
exit: 0
```

## Scenario: a well-formed UTF-8 file name has the same raw and text octets

- When I run `sh -c "./bin/raw_argv_demo café.txt; echo exit: $?"`
- Then the output is
```
raw : 63 61 66 C3 A9 2E 74 78 74
text: 63 61 66 C3 A9 2E 74 78 74
exit: 0
```

## Scenario: a file name from the environment keeps the variable's raw octets

The variable `RAW_ARGV_DEMO_PATH` holds the same octets as the first scenario
(`caf`, E9, `.txt`) and no argv value is given: the raw value is the variable's
octets, and the text replaces E9 with U+FFFD.

- When I run `sh -c "RAW_ARGV_DEMO_PATH=$(printf 'caf\\351.txt') ./bin/raw_argv_demo; echo exit: $?"`
- Then the output is
```
raw : 63 61 66 E9 2E 74 78 74
text: 63 61 66 EF BF BD 2E 74 78 74
exit: 0
```
