# Feature: hyperlink_fallback — OSC 8 hyperlinks and fallback policies

End-to-end scenarios for `hyperlink_fallback` (run by `tools/run_e2e.sh` in
the example directory). The program takes no argument; the OSC 8 escape
sequences are made visible with `cat -v`.

## Scenario: the demo runs without error

- When I run `./bin/hyperlink_fallback`
- Then I get no error
- And the output contains `=== Hyperlink (total form) ===`
- And the output contains `=== Try_Hyperlink (Result form) ===`

## Scenario: a detected terminal on a TTY gets an OSC 8 hyperlink

- When I run `sh -c "./bin/hyperlink_fallback | cat -v"`
- Then the output contains `Supported    Plain_Text: ^[]8;;https://ada-lang.io/^[\Ada Language Association^[]8;;^[\`
- And the output contains `Supported-NoTTY Plain_Text: Ada Language Association`
- And the output contains `LikelySupp   Plain_Text: Ada Language Association`

## Scenario: an unknown or unsupported terminal gets the fallback text

- When I run `./bin/hyperlink_fallback`
- Then the output contains `Unknown      Plain_Text: Ada Language Association`
- And the output contains `Unsupported  Text_Then_URL: Ada Language Association (https://ada-lang.io/)`

## Scenario: Try_Hyperlink returns Ok for a valid URL

- When I run `sh -c "./bin/hyperlink_fallback | cat -v"`
- Then the output contains `Valid URL + Supported -> Ok: ^[]8;;https://ada-lang.io/^[\Ada Language Association^[]8;;^[\`
- And the output contains `Valid URL + Unknown -> Ok (fallback): Ada Language Association (https://ada-lang.io/)`

## Scenario: Try_Hyperlink rejects a URL holding a control character

- When I run `./bin/hyperlink_fallback`
- Then the output contains `Control-char URL -> Err, Kind = URL_CONTAINS_CONTROL_CHAR, Index = 21`

## Scenario: the total form falls back and shows the control character escaped

- When I run `./bin/hyperlink_fallback`
- Then the output contains `Control-char URL via Hyperlink (total), Text_Then_URL: Ada Language Association (https://example.com/\x00bad)`

## Scenario: the output holds no raw NUL byte

- When I run `sh -c "./bin/hyperlink_fallback | od -c"`
- Then the output does not contain `\0`
