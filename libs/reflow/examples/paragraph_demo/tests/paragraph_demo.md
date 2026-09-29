# Feature: paragraph_demo — Aclida.Reflow public API showcase

End-to-end scenarios for `paragraph_demo` (run by `tools/run_e2e.sh` in the
example directory). The program takes no argument and prints seven sections.

## Scenario: the demo runs without error

- When I run `./bin/paragraph_demo`
- Then I get no error
- And the output contains `-- 1. Wrap basic (Width=40) --`
- And the output contains `-- 7. ANSI preservation (Wrap, Width=30, Preserve_Ansi=True) --`

## Scenario: section 1 wraps a sentence at width 40

- When I run `./bin/paragraph_demo`
- Then the output contains
```
Output:
The quick brown fox jumps over the lazy
dog and keeps on running.
```

## Scenario: section 2 applies the initial and subsequent indents

- When I run `./bin/paragraph_demo`
- Then the output contains
```
* Ada is a structured, statically typed,
  imperative, and object-oriented high-level
  programming language, extended from Pascal and
  other languages.
```

## Scenario: section 3 lets a long word overflow its line

- When I run `./bin/paragraph_demo`
- Then the output contains `-- 3. Wrap — long word with Long_Word_Policy=Overflow (Width=20) --`
- And the output contains
```
Output (long word overflows its line):
Word:
Pneumonoultramicroscopicsilicovolcanoconiosis
is long.
```

## Scenario: section 4 shows the input with visible LF markers

- When I run `./bin/paragraph_demo`
- Then the output contains
```
Input (shown with visible LF markers):
First paragraph with some text that needs to be wrapped nicely.\n
\n
Second paragraph follows after one blank line and also has more words that must be reflowed.\n
\n
\n
Third paragraph comes after two blank lines so the double gap must be preserved in the output.
```

## Scenario: section 4 fills the paragraphs and keeps the blank-line runs

- When I run `./bin/paragraph_demo`
- Then the output contains
```
Output:
First paragraph with some text that needs to be
wrapped nicely.

Second paragraph follows after one blank line and
also has more words that must be reflowed.


Third paragraph comes after two blank lines so the
double gap must be preserved in the output.
```

## Scenario: section 5 indents then dedents back to the original

- When I run `./bin/paragraph_demo`
- Then the output contains
```
After Indent (prefix="    "):
    Line one
    Line two
    Line three
```
- And the output contains
```
After Dedent (round-trip — should equal Original):
Line one
Line two
Line three
```

## Scenario: section 6 truncates with the default and a custom ellipsis

- When I run `./bin/paragraph_demo`
- Then the output contains `Truncate (Default_Ellipsis U+2026): This sentence is fa…`
- And the output contains `Truncate (custom "...")         : This sentence is ...`
- And the output contains `Short input (fits, no truncation): Short text`

## Scenario: section 7 replays the active style at each wrap point

- When I run `sh -c "./bin/paragraph_demo | cat -v"`
- Then the output contains
```
Hello world this is ^[[31mred styled
^[[31mword and more text here^[[0m
```
