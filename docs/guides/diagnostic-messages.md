# Diagnostic message style guide

This guide is the rule set for every message that the framework writes to
standard error: errors, warnings, deprecation notices, and the `help:` /
`note:` lines and span labels that go with them. Use it when you add or
change a framework msgid (`Call_Sites.Tr`, `Tr_Template`, `Tr_Plural`).
Application text (`With_Message`, custom validator messages) belongs to the
application, but the same rules make it read like the framework.

Decisions: KI-005 (wording), KI-006 (rendering), KI-007 (context),
KI-029 (details). The renderer is described in ADR-0030.

## 1. Structure

A diagnostic answers three questions, in this order:

| Part | Question | Where |
|---|---|---|
| Message | What failed? | The `error:` line |
| Spans | Where on the command line? | The quoted command line with `^` / `-` markers |
| `help:` | How do I fix it? | One line per fix |
| `note:` | What must I know to understand it? | One line per fact |

```text
error: option '--section' cannot be used more than once
  |
  | aclida-doc --output-dir out --section 3 --section 5
  |                             ---------   ^^^^^^^^^ second occurrence
  |                             |
  |                             first occurrence
  = help: remove one of them
```

Rules:

1. The message states the failure. It does not give the fix. The fix goes
   in a `help:` line.
2. One idea per line. If a message needs "and" to join two facts, move the
   second fact to a `note:` line.
3. A `help:` line is an instruction (imperative mood). A `note:` line is a
   fact (simple present or simple past).
4. Do not repeat in a label what the message already says. The label names
   the role of the token: `first occurrence`, `required by this option`,
   `this value is less than 18`.
5. A did-you-mean suggestion is a `help:` line:
   `help: a similar option exists: '--output'`.

## 2. Format

The format follows rustc and clap.

1. The severity word is lowercase and ends with a colon: `error:`,
   `warning:`. The framework adds it. Never put it in a msgid.
2. The message starts in lowercase, unless the first word is an
   identifier that the user typed (`'--Output' ...` stays as typed).
3. No final period on the message, on a `help:` / `note:` line, or on a
   label. A line that holds two sentences is two lines.
4. No `Error:` / `Validation failed:` prefix, no `Use --help for more
   info.` suffix inside a msgid. The renderer owns the frame.
5. Maximum 20 words per line, placeholders counted as one word.

## 3. Names and values

Quote every name and every value with ASCII single quotes (`'`).

| Item | Form | Example |
|---|---|---|
| Option, when a token exists | As the user typed it; a short form is followed by the long name | `'--no-verbose'`, `'-n' ('--number')`, `'--out'` |
| Option, when no token exists | Primary long form, with the dashes | `'--output-dir'` |
| Positional argument | Value name in angle brackets, as in the usage line | `'<file>'` |
| Command | The command word | `'install'` |
| Value | As typed, without escapes | `'0.05'`, `'bogus'` |
| Environment variable | Its name | `'MYAPP_LOG_LEVEL'` |
| Set of names | Comma-separated, each one quoted | `'--json', '--yaml'` |
| List of allowed values | Comma-separated, each one quoted; aliases after a slash | `'man', 'markdown'`, `'yaml'/'yml'` |
| Value in a rule condition | Quoted | `'--format' = 'markdown'`, `'--age' < '18'` |
| Range | The bounds, not quoted | `1 .. 16`, `0.1 .. 3600` |

Rules:

1. Never drop the dashes of an option name (KI-029). The name of the
   argument in the registry (`output-dir`) is not what the user reads.
2. When the user typed a short form or a negated form, quote that form:
   `'--no-verbose'`, not `'--verbose'`. A short form is followed by the
   long name in parentheses, so the reader finds the option in the help:
   `option '-n' ('--number') cannot be used more than once`. A msgid that
   names an option takes the formatted name as its parameter (`option {0}
   ...`, without quotes around `{0}`). When the rule is about the option as
   a whole, add a `note:` that names the relation:
   `note: '--no-verbose' and '--verbose' set the same option`.
3. Do not escape quotes in a value (`\'0.05\'` is a defect, KI-029). If a
   value holds a character that the terminal cannot show, the renderer
   escapes it, not the msgid.
4. A list of suggestions has no duplicates and is sorted by distance, then
   by name.
5. Every value is quoted, also in a list and in a condition. click and
   cliffy do the same; it keeps an empty value (`''`) or a value with
   spaces readable without color. The bounds of a range are a range, not
   values, and stay unquoted.

### Sensitive values

A value is sensitive when its argument is declared with `Sensitive => True`
or when the value provider that supplied it reports it sensitive. A
sensitive value never appears in a diagnostic:

1. In the quoted command line, the value token is shown as `***`. The spans
   and their labels stay where they are, so the reader still sees which
   token failed:

   ```text
   error: the value of '--token' does not pass validation
     |
     | deploy --staging --token ***
     |                  ------- ^^^
   ```

2. A message that would carry the value, or an application message that
   could repeat it (a validator message), is replaced by a generic message
   that names the source only. The framework uses
   `the value of '{0}' is not valid` (a positional or an option),
   `the value of the environment variable '{0}' is not valid`, and
   `the value of '{0}' does not pass validation` (a validator on an option,
   an environment variable or a value provider).
3. Do not put a value in a `note:` or `help:` line of a sensitive source.

The redaction is conservative: after a parse error in a command tree that
declares any sensitive argument, every token after the failing one is
redacted. The limits are listed under KI-041 in
[Known Issues](../known-issues.md).

### Styles

With color, the renderer styles the quoted pieces of the message and of
the `help:` / `note:` lines as clap does
(`clap_builder/src/builder/styling.rs`): the rejected value yellow, the
allowed and suggested values green, an option or argument name bold. The
quotes stay plain, so the text is the same without color. A producer marks
the values with `Diagnostics.Add_Highlight`; the renderer marks the text of
the primary spans as rejected and the quoted names that start with `-` or
`<` by itself.

## 4. Fixed terms

Use one word for one meaning, in every message.

| Term | Meaning | Do not use |
|---|---|---|
| option | A named item that starts with `-` or `--`, with or without a value | flag, switch, parameter, param |
| argument | A positional item, identified by its place on the command line | positional, operand, param, arg |
| command | The program or one of its sub-commands | subcommand, verb, action |
| value | The text given to an option or an argument | parameter, input, data |
| environment variable | A variable of the process environment | env var, env |
| default | The value declared by the program, used when no source gives one | fallback |
| occurrence | One use of an option on the command line | instance, usage |

A command-line token that the parser could not classify is an
"argument" in the message (`unexpected argument 'AUTHORS'`), because the
user reads it as a word of the command line.

## 5. Wording (SimpleEnglish, Plain mode)

The wording follows the Plain mode of the SimpleEnglish skill: the
ASD-STE100 rules without the controlled dictionary
(`github.com/AminBlg/SimpleEnglish`, MIT).

1. Use simple tenses and the active voice. No present perfect
   (`has been set` becomes `is set` or `was set`).
2. Modals: `can`, `must`, `cannot`. Never `should`, `would`, `may`,
   `might`, `could`.
3. No contractions (`cannot`, not `can't`). No semicolons. No em-dashes.
4. Condition before command in a `help:` line:
   `help: to use '--age' as a value, write '-- --age'`.
5. State the fact. No `please`, `oops`, `sorry`, `simply`, `invalid input`
   without a reason.
6. Say what the program expected and what it got, with the numbers:
   `expected 1 value, got 2`.
7. Name the source of a value that does not come from the command line:
   `environment variable 'MYAPP_LOG_LEVEL' has the value 'bogus'`.
8. Keep noun chains to three words at most. Use a preposition
   (`the value of '--port'`, not `the '--port' option value`).
9. No Latin abbreviations (`e.g.`, `i.e.`, `etc.`).

## 6. Patterns

| Situation | Message | Lines |
|---|---|---|
| Unknown option | `unknown option '--jsn'` | `help: a similar option exists: '--json'` |
| Missing value | `option '--output-dir' requires a value` | insertion point after the option, `help: write a value after '--output-dir'` |
| Repeated option | `option '--section' cannot be used more than once` | spans on both occurrences, `help: remove one of them` |
| Surplus token after a single-value option | `unexpected argument 'AUTHORS'` | `note: option '--no-section' takes one value per occurrence`, `help: repeat the option or use a list: '--no-section EXAMPLES,AUTHORS'` (the list form when the option declares a list delimiter) |
| Unknown command | `unknown command 'instal'` | `help: a similar command exists: 'install'` |
| Conversion | `value '17' is not in the range 1 .. 16` | span on the value, label `for the argument '<workers>'` |
| Required option | `the option '--age' is required` | span after the command path |
| Mutual exclusion | `options '--json', '--yaml' cannot be used together` | primary on the later option, secondary on the other |
| Conditional rule | the rule's `With_Message` text, else the condition first: `when '--age' < '18', '--nightclub' cannot be used`, `when '--login-method' = 'basic', '--username' is required` | primary on the forbidden option or the insertion point, secondary on the value of the condition |
| Environment | the conversion message, `value 'bogus' is not one of the allowed values: debug, info, warn` | no span, `note: the value comes from the environment variable 'MYAPP_LOG_LEVEL'` |
| Deprecation (warning) | `option '--old-verbose' is deprecated` | secondary span, the deprecation message of the declaration as a note |
| Collected argument (warning, Collector mode) | `unexpected argument 'archive'` | primary span on the token, `note: the command collects it as an unknown parameter`; `Set_Collected_Argument_Warning` turns it off |

The exact msgids of the framework are in `libs/cli/po/aclida_cli.pot`.
This table shows the shape, not the final text.

## 7. Translation

1. A msgid is one complete message, with `{0}`, `{1}` placeholders for
   the parameters. Never build a sentence from fragments: a translator
   must be able to move a placeholder.
2. When the count changes the grammar, use `Tr_Plural` with the two
   English forms.
3. Contexts (`msgctxt`): `error` for the message of an error, `warning`
   for the message of a warning, `help` and `note` for those lines,
   `label` for span labels.
4. The parameters are passed untranslated (option names, values, numbers).
   The diagnostic value keeps them apart from the translated text, so a
   structured output can show both (ADR-0030).

## 8. Checks

`tools/lint_messages.sh` runs the SimpleEnglish linter (`ste_lint.py`,
vendored in `tools/ste_lint/`) on the msgids of `libs/cli/po/aclida_cli.pot`.
The check is a warning: it prints the hits and exits with 0. The linter is
a regex pass. It does not detect the passive voice, so a review still reads
every new msgid against sections 1 to 5.

Checklist for a new msgid:

1. The first word is lowercase, and there is no final period.
2. Every name and value is quoted, and every option has its dashes.
3. The terms come from the table in section 4.
4. The fix is in a `help:` line, not in the message.
5. `tools/i18n_extract/scripts/regen_pot.sh` was run, and the `.pot` diff
   shows the change.
