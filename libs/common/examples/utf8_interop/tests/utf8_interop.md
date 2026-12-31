# Feature: utf8_interop — UTF-8 conversions at the text boundary

End-to-end scenarios for `utf8_interop` (run by `tools/run_e2e.sh` in the
example directory). Each program of docs/guide/how-to/convert-text-at-the-boundary.md
prints its results; each scenario asserts the output of its program (bbt compares
it exactly, ignoring blank lines), so the expected text is the checked result,
not a sample.

## Scenario: Unbounded_String holding UTF-8 converts to UTF_8_String and back

- When I run `./bin/unbounded_round_trip`
- Then I get no error
- And the output is
```
text: café €
octets: 9
equal: TRUE
```

## Scenario: a Latin-1 String encodes to UTF-8 and decodes back

- When I run `./bin/latin1_round_trip`
- Then I get no error
- And the output is
```
text: café
octets: 5
equal: TRUE
cannot decode: U+20AC has no Latin-1 octet
```

## Scenario: a Wide_Wide_String with U+1F600 encodes to UTF-8 and decodes back

- When I run `./bin/wide_wide_round_trip`
- Then I get no error
- And the output is
```
text: a😀é
code points: 3
octets: 7
equal: TRUE
```

## Scenario: Is_Well_Formed accepts UTF-8 and Validate reports the offset of an ill-formed input

- When I run `./bin/validate_octets`
- Then I get no error
- And the output is
```
accepted: café
rejected: TRUNCATED_SEQUENCE at offset 4
```

## Scenario: a VSS Virtual_String with U+1F600 converts to UTF-8 and back into a fresh Virtual_String

- When I run `./bin/vss_round_trip`
- Then I get no error
- And the output is
```
text: café 😀 €
octets: 14
equal: TRUE
```

## Scenario: a UXStrings UXString with U+1F600 converts to UTF-8 and back into a fresh UXString

- When I run `./bin/uxstrings_round_trip`
- Then I get no error
- And the output is
```
text: café 😀 €
octets: 14
equal: TRUE
```

## Scenario: the guide page keeps each program equal to its source

The page carries one labelled ```ada block per file of src/, and
tools/check_readme_example.sh fails when a file and its block differ.

The checker's success line goes to standard output and is dropped here; its
diff of a mismatch goes to standard error, which stays in the output.

- When I run `sh -c "CHECK_README_FILE=../../../../docs/guide/how-to/convert-text-at-the-boundary.md CHECK_README_SRC=src ../../../../tools/check_readme_example.sh >/dev/null; echo exit: $?"`
- Then the output is
```
exit: 0
```

## Scenario: each output block of the guide page equals the output asserted above

The page labels each displayed output with its program ("```text <program>
output"). tools/check_guide_outputs.sh fails when a displayed block differs from
the output asserted for that program in this file, or when a program has no
block or no assertion. Its success line goes to standard output and is dropped
here; a mismatch's diff goes to standard error, which stays in the output.

- When I run `sh -c "CHECK_GUIDE_PAGE=../../../../docs/guide/how-to/convert-text-at-the-boundary.md CHECK_GUIDE_SCENARIO=tests/utf8_interop.md ../../../../tools/check_guide_outputs.sh >/dev/null; echo exit: $?"`
- Then the output is
```
exit: 0
```
