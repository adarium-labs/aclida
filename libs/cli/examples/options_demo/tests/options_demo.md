# Feature: options_demo — typed options with validation

End-to-end scenarios for `options_demo` (run by `tools/run_e2e.sh` in the
example directory). bbt 0.3.0 merges standard error into the output.

## Scenario: the defaults are used when no option is given

- When I run `./bin/options_demo`
- Then I get no error
- And the output contains `=== Options Demo Output ===`
- And the output contains `Value: 8080`
- And the output contains `CLI value: plain-text`
- And the output contains `CLI value: fast_mode`
- And the output contains `Output: Plain text format selected via trimmed prefix/suffix`
- And the output contains `(no include patterns specified)`

## Scenario: port, trimmed enum name and underscore profile together

- When I run `./bin/options_demo --port=3000 --format=pretty-json --profile=safe_mode`
- Then I get no error
- And the output contains `Value: 3000`
- And the output contains `Ada literal: FORMAT_PRETTY_JSON_ENUM`
- And the output contains `CLI value: pretty-json`
- And the output contains `Ada literal: PROFILE_SAFE_MODE_ENUM`
- And the output contains `Output: Pretty JSON format selected`

## Scenario: an explicit per-value representation selects the XML format

- When I run `./bin/options_demo --format=xml-doc`
- Then I get no error
- And the output contains `Ada literal: FORMAT_XML_ENUM`
- And the output contains `CLI value: xml-doc`
- And the output contains `Output: XML document format selected via explicit representation`

## Scenario: several options in one run

- When I run `./bin/options_demo --port=9000 --format=xml-doc --profile=safe_mode`
- Then I get no error
- And the output contains `Value: 9000`
- And the output contains `CLI value: xml-doc`
- And the output contains `CLI value: safe_mode`

## Scenario: short options are equivalent to the long ones

- When I run `./bin/options_demo -p 42 -f json -r fast_mode -i a`
- Then I get no error
- And the output contains `Value: 42`
- And the output contains `Ada literal: FORMAT_JSON_ENUM`
- And the output contains `Output: JSON format selected`
- And the output contains `Count: 1`

## Scenario: the repeatable include option keeps every occurrence in order

- When I run `./bin/options_demo --include=*.txt --include=*.md`
- Then I get no error
- And the output contains `Count: 2`
- And the output contains `[1]  *.txt`
- And the output contains `[2]  *.md`

## Scenario: the include option splits its value on commas

FUNC-PARSE-015 (ADR-0031): `--include` declares the delimiter `,`, the
arity 1 or more, the default `One_Word` capture and `Repeatable`. Every
field is one value; the occurrences append in order.

- When I run `./bin/options_demo --include=*.txt,*.md -i c`
- Then I get no error
- And the output contains
```
Include (-i, --include):
  Count: 3
```
- And the output contains `[1]  *.txt`
- And the output contains `[2]  *.md`
- And the output contains `[3]  c`
- When I run `./bin/options_demo --include a,b`
- Then I get no error
- And the output contains
```
Include (-i, --include):
  Count: 2
```
- And the output contains `[1]  a`
- And the output contains `[2]  b`

## Scenario: a second word after the include option suggests the list form

FUNC-PARSE-023 AC16 / AC18 (amended), tech spec 4.7.4: `One_Word` takes one
word per occurrence; the help line joins the words with the canonical
delimiter and no `= note:` line is printed for a delimited option.

- When I run `sh -c "./bin/options_demo --include a b; echo exit: $?"`
- Then the output contains
```
error: unexpected argument 'b'
  |
  | options_demo --include a b
  |              ---------   ^
  = help: repeat the option or use a list: '--include a,b'
```
- And the output does not contain `= note:`
- And the output contains `exit: 2`
- And the output does not contain `=== Options Demo Output ===`

## Scenario: the variadic tag option captures the following words

FUNC-PARSE-015 (`Word_Capture => Variadic`, delimiters `,;`), FUNC-PARSE-023
AC19: the words after `--tag` are tag values, not surplus positionals; the
next option ends the capture. Every field is one value, in order.

- When I run `./bin/options_demo --tag a,b c`
- Then I get no error
- And the output does not contain `unexpected argument`
- And the output contains
```
Tag (--tag):
  Count: 3
  Values:
    [1]  a
    [2]  b
    [3]  c
```
- When I run `sh -c "./bin/options_demo --tag 'a;b' c,d --include x; echo exit: $?"`
- Then the output contains `exit: 0`
- And the output does not contain `unexpected argument`
- And the output contains
```
Include (-i, --include):
  Count: 1
  Values:
    [1]  x
```
- And the output contains
```
Tag (--tag):
  Count: 4
  Values:
    [1]  a
    [2]  b
    [3]  c
    [4]  d
```

## Scenario: without the tag option no tag is bound

- When I run `./bin/options_demo`
- Then I get no error
- And the output contains
```
Tag (--tag):
  Count: 0
  (no tags specified)
```

## Scenario: a non-numeric workers value is a validation error

`--workers` is an integer option declared with
`Default_Hint => "number of CPUs"` (FUNC-HELP-020): the hint binds no value,
the conversion still applies.

- When I run `sh -c "./bin/options_demo --workers abc; echo exit: $?"`
- Then the output contains `error: value 'abc' is not an integer`
- And the output contains `exit: 2`
- When I run `./bin/options_demo --workers 4`
- Then I get no error
- And the output contains `Threads: 4`

## Scenario: an absent workers option binds no value despite its hint

FUNC-HELP-020 AC2: the default hint is display-only.

- When I run `./bin/options_demo`
- Then I get no error
- And the output contains `Threads: no value (the help hint is: number of CPUs)`

## Scenario: a radix literal is accepted for the port

- When I run `./bin/options_demo --port=0x1F90`
- Then I get no error
- And the output contains `Value: 8080`
- When I run `./bin/options_demo --port 0x10`
- Then the output contains `Value: 16`

## Scenario: an out-of-range port is a validation error

The primary marker is on the value, the secondary one on the option.

- When I run `sh -c "./bin/options_demo --port=99999; echo exit: $?"`
- Then the output is
```
error: value '99999' is not an integer in the range 0 .. 65535
  |
  | options_demo --port=99999
  |              ------ ^^^^^
exit: 2
```
- When I run `sh -c "./bin/options_demo -p 99999; echo exit: $?"`
- Then the output contains
```
  | options_demo -p 99999
  |              -- ^^^^^
```

## Scenario: a non-numeric port is a validation error

- When I run `sh -c "./bin/options_demo --port=abc; echo exit: $?"`
- Then the output contains `error: value 'abc' is not an integer in the range 0 .. 65535`
- And the output contains `exit: 2`

## Scenario: an unknown format value lists the valid values

- When I run `sh -c "./bin/options_demo --format=yaml; echo exit: $?"`
- Then the output contains `error: value 'yaml' is not one of the allowed values: 'plain-text', 'json', 'xml-doc', 'pretty-json'`
- And the output contains `exit: 2`

## Scenario: a single-occurrence option given twice is a usage error

- When I run `sh -c "./bin/options_demo --port=1 --port=2; echo exit: $?"`
- Then the output is
```
error: option '--port' cannot be used more than once
  |
  | options_demo --port=1 --port=2
  |              ------   ^^^^^^ second occurrence
  |              |
  |              first occurrence
  = help: remove one of them
exit: 2
```

## Scenario: an option without its value is a usage error

- When I run `sh -c "./bin/options_demo --port; echo exit: $?"`
- Then the output contains `error: option '--port' requires a value`
- And the output contains `= help: write a value after '--port'`
- And the output contains `exit: 2`

## Scenario: the version flag prints the application version

- When I run `./bin/options_demo --version`
- Then the output is `options_demo 1.0.0`
- And I get no error

## Scenario: the help lists the typed options and their defaults

- When I run `./bin/options_demo --help`
- Then I get no error
- And the output contains `Usage: options_demo [OPTIONS] [COMMAND]`
- And the output contains `-p, --port <PORT>`
- And the output contains `[default: 8080] Allowed: [0 .. 65535]`
- And the output contains `-f, --format <FORMAT>`
- And the output contains `-r, --profile <PROFILE>`
- And the output contains `[default: fast_mode] Allowed: fast_mode, safe_mode`
- And the output contains `-i, --include`

## Scenario: the help shows the delimiters and the default hint

FUNC-HELP-021 AC3 (delimiter annotation, placeholder unchanged),
FUNC-HELP-020 AC1 (`[default: <hint>]`). The second run flattens the help
(`tr -s`) so that a wrapped annotation still matches.

- When I run `./bin/options_demo --help`
- Then I get no error
- And the output contains `-i, --include <INCLUDE…>`
- And the output contains `--tag <TAG…>`
- And the output contains `--workers <WORKERS>`
- When I run `sh -c "./bin/options_demo --help | tr -s '[:space:]' ' '"`
- Then the output contains `(values separated by ',')`
- And the output contains `(values separated by ',' or ';')`
- And the output contains `[default: number of CPUs]`

## Scenario: delimited fields past the context capacity are a usage error

llr_8_parse.53: every field of a delimited value is mirrored into the execution
context, which holds `Max_Extended_Options` (64) entries. One field past it
ends the run with the usage-error status and a diagnostic naming the limit,
never a run-time error.

- When I run `sh -c "./bin/options_demo --include=$(seq -s, 1 65) -i c; echo exit: $?"`
- Then the output contains `error: too many options and values at`
- And the output contains `(limit 64)`
- And the output contains `exit: 2`
- And the output does not contain `Assertion`
- And the output does not contain `=== Options Demo Output ===`

## Scenario: repeated options past the context capacity are a usage error

- When I run `sh -c "./bin/options_demo $(yes -- '-i x' | head -n 70 | tr '\n' ' ') c; echo exit: $?"`
- Then the output contains `error: too many options and values at`
- And the output contains `(limit 64)`
- And the output contains `exit: 2`
- And the output does not contain `Assertion`

## Scenario: exactly the context capacity is accepted

- When I run `sh -c "./bin/options_demo --include=$(seq -s, 1 63) -i c; echo exit: $?"`
- Then the output contains `exit: 0`
- And the output does not contain `too many options and values`

## Scenario: an invalid UTF-8 byte in a repeatable value is not an error (KI-046 A1, Q11)

- When I run `sh -c "./bin/options_demo --include=$(printf 'a\\200b'); echo exit: $?"`
- Then the output contains `Count: 1`
- And the output contains `exit: 0`

## Scenario: an invalid UTF-8 byte in an argv value is shown as U+FFFD (KI-046 A1, Q11)

- When I run `sh -c "./bin/options_demo --port=1$(printf '\\200')2; echo exit: $?"`
- Then the output contains `error: value '1�2' is not an integer`
- And the output contains `exit: 2`


## Scenario: an invalid UTF-8 positional argument is a usage error naming U+FFFD (KI-046 A2, Q11)

- When I run `sh -c "./bin/options_demo $(printf '\\377'); echo exit: $?"`
- Then the output contains `error: unexpected argument '�'`
- And the output contains `exit: 2`

## Scenario: a leading byte order mark in a value is kept (KI-046 A4, Q4)

- When I run `sh -c "./bin/options_demo --port=$(printf '\\357\\273\\277')12; echo exit: $?"`
- Then the output contains `error: value '﻿12' is not an integer`
- And the output contains `exit: 2`
