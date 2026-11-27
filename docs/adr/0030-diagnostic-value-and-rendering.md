# Diagnostic Value Separate from Rendering, Spans on the Command Line

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-09-30; amended 2026-10-01 (highlights, names and values, condition-first constraint text); amended 2026-10-08 (parsing error channel, W1-RD); amended 2026-10-08 (validation blocking failure, Track 2 A8)
* Supersedes: ADR-0029 (§2 error-message wording)
* Amends: ADR-0007 (per-level argv classification, token spans), ADR-0012 (per-level tokenization mode), ADR-0028 (point 5)
* Extends: ADR-0027 (`Tr_Text`, severity and label msgctxt)

## Context and Problem Statement

Every parse, validation and constraint error of `Root_Command.Run` is a flat
`String_Type` written to standard error at the place where it is detected
(`Run_With_Argv`, `aclida-cli-commands-root_command.adb`). Three problems
follow (KI-005, KI-006, KI-007, KI-029):

1. The user cannot see *where* the command line is wrong. No token keeps its
   argv position: `Tokens.Token` is `(Kind, Value)`, one argv element can
   become several tokens (`--opt=value`, `-vp1234`), and the constraint rules
   return text only, not the arguments that failed.
2. The wording and the frame vary between call sites (`Error:` inline in some
   msgids, `Validation failed:` headers, dashes dropped from option names,
   suggestions appended as free text). `Aclida.CLI.Errors`, which modelled an
   error record, is no longer on the `Run` path.
3. A structured output (KI-019: JSON for programs and agents) is impossible:
   the facts are lost as soon as the text is built.

A second, related defect is the flat option table: one lexer table serves the
whole command tree before the sub-command is known, so a sub-command cannot
declare `--version` with a value (KI-024) and a direct-mode root swallows its
sub-command words as positionals (KI-026).

How must the framework represent a diagnostic, render it on a terminal, and
classify the command line so that each diagnostic can point at its tokens?

## Decision Drivers

* **Data first.** Every piece that the terminal shows must exist as data, so
  that a JSON renderer (KI-019) is a second consumer, with no change to the
  producers (maintainer decision, 2026-09-29).
* **Readable without color.** Markers `^` / `-` are always drawn; color only
  adds emphasis. `NO_COLOR` and non-TTY sinks disable it (ADR-0019).
* **Backend portability.** Text stays `String_Type` end to end; the renderer
  builds an `Aclida.Terminal.Terminal_Buffer` (ADR-0019) and measures with
  `Display_Width`.
* **Translation seam.** Messages, labels and severity words go through
  `Aclida.CLI.I18n.Call_Sites`; the untranslated msgid, context and
  parameters are kept beside the text (ADR-0027, FUNC-I18N-006).
* **Captured handles.** An application points a diagnostic at an argument
  handle, never at a name or an index (ADR-0015).
* **One style.** The wording follows `docs/contributing/diagnostic-messages.md`.

## Considered Options

* **Option A — Diagnostic value + terminal renderer** (chosen): a record that
  holds severity, code, message, spans, help / note lines, argv, command path
  and exit code; a pure renderer turns it into a `Terminal_Buffer`.
* **Option B — Keyed context map (clap).** `clap_builder/src/error/mod.rs:60-
  86` stores an `ErrorKind` and a `FlatMap<ContextKind, ContextValue>`
  (`error/context.rs`); `RichFormatter::format_error`
  (`error/format.rs:65-129`) rebuilds the text per kind
  (`write_dynamic_context`, `format.rs:139+`).
* **Option C — Styled text at the source.** Keep building text where the
  error is found, with styled spans inline (today's approach, plus color).

## Decision Outcome

Chosen option: **Option A**, because it is the only one that keeps both the
facts and the rendered pieces as data. Option B keeps facts but not the
rendered pieces: the text of each kind is decided in the formatter, so a
JSON consumer would re-implement the English. Option C loses the facts.

### The diagnostic value (`Aclida.CLI.Diagnostics`)

| Field | Content |
|---|---|
| `Severity` | `Error` or `Warning` |
| `Code` | Stable kebab-case identifier (`unknown-option`, `repeated-option`, `constraint-requires`, …). Stored, not shown on the terminal (clap format) |
| `Message` | A `Translated_Text`: msgid, msgctxt, untranslated parameters, and the translated text |
| `Spans` | Vector of `(Kind : Primary \| Secondary, Token : Natural, First, Last : Natural, Insertion : Boolean, Label : Translated_Text)`. `Token` is the argv index (0 = program name); `First .. Last` is a character range inside that token (0 .. 0 = the whole token); `Insertion` marks a point after the token |
| `Helps`, `Notes` | Vectors of `Translated_Text` |
| `Argv` | The command line as seen by the parser (after shortcut expansion), program name first |
| `Command_Path` | Names of the resolved commands, root first |
| `Exit_Code` | The code that `Run` returns for this diagnostic |

`Translated_Text` is built by a new call-site function
(`Call_Sites.Tr_Text`, recognised by `tools/i18n_extract`), so the msgid
literal stays at the call and the `.pot` stays static.

A run keeps its diagnostics in order. Parsing stops at its first error.
Validation collects every error unless a blocking failure stops it: rules are
evaluated in declaration order, warnings and errors are collected, and the
first blocking failure — a rule whose severity is `Fatal`, or a rule the
framework cannot evaluate soundly because a referenced argument present on the
command line has no usable value (a conversion failure) — ends evaluation. The
failures collected before it plus the blocking failure are rendered together.
A warning never blocks: it is reported and the handler still runs. The renderer
sorts the collected errors by argv position and prints one full block for each,
with a blank line between two blocks and no summary line. A conversion error
hides the arity error of the same argument (KI-023).

*Amendment 2026-10-08 (Track 2 A8).* The human ruled that byte-for-byte
first-error short-circuiting is wrong (it hides later independent failures),
but that a failure which makes going further meaningless must stop the run.
`Severity_Level` gains `Fatal` (order `Warning < Error < Fatal`, `Error` the
default) with the `As_Fatal` builder; the framework additionally classifies a
failed rule as blocking when it references an argument whose value failed
conversion. This supersedes the "validation collects every error" reading of
`llr_9_val.17` and the parent `hlr_3_cli_validation.6`.

### Terminal rendering (rustc / miette layout)

```text
error: option '--section' cannot be used more than once
  |
  | aclida-doc --output-dir out --section 3 --section 5
  |                             ---------   ^^^^^^^^^ second occurrence
  |                             |
  |                             first occurrence
  = help: remove one of them
```

* Styles: severity word red + bold (`warning` yellow + bold), message bold,
  primary markers and label red + bold, secondary markers and labels dimmed,
  `help` / `note` words bold. Capture sinks are never colored unless opened
  with `Always` (ADR-0019).
* **Highlights** (amended 2026-10-01, clap `Styles::styled`,
  `clap_builder/src/builder/styling.rs:52-67`, `error/format.rs`). Inside the
  message and the `help:` / `note:` lines, the rejected value is yellow, the
  allowed and suggested values green, a quoted option or argument name bold;
  the quotes stay plain. The value carries the highlights of the producer
  (`Add_Highlight`: name, invalid, valid), which a structured renderer can
  use too; the terminal renderer also marks the text of the primary spans as
  rejected and the quoted names that start with `-` or `<`. Of the other
  frameworks studied, picocli and cliffy color the whole error line red,
  oclif only its gutter; click, cobra, commander and optparse-applicative do
  not color it, and none styles the pieces inside the message.
* **Names and values** (amended 2026-10-01). An option is named as typed;
  a short form is followed by its long name (`'-n' ('--number')`). Every
  value is quoted, list items and rule conditions included, as click and
  cliffy do (clap, commander, picocli and oclif leave lists unquoted).
* **Outside a run.** `Rendering.Emit_On_Stderr` renders one diagnostic on
  the process standard error at the resolved width, for the own checks of
  an application (aclida-doc, ADR-0028 point 5 amended).
* The rightmost label is drawn inline. The other labels hang below their
  spans, with vertical bars, from right to left (rustc).
* **Re-quoting.** Each token is shown in minimal POSIX quoting: plain when
  it holds only safe characters, else between single quotes (`'a b'`), with
  `'` written as `'\''`, and `''` for an empty token. Control characters are
  shown as `\xNN`. The spans cover the quoted form, so the line can be copied
  into a shell.
* **Width.** The line is fitted to the width of the terminal
  (`Aclida.Defaults.Resolved_Terminal_Width`, ADR-0016), or to
  `Termicap.Dimensions.DEFAULT_COLUMNS` for a Capture sink. When the line is
  too wide, the renderer first keeps the program name, the tokens of the
  spans and one token of context on each side, and replaces each gap with
  `…`. If that is still too wide, it shows a window centred on the primary
  span, with `…` at each cut, and every secondary span outside the window
  becomes a `note:` line (label and quoted token).
* **Errors without a token.** A missing required option points after the
  command path (insertion span, label `add '--age <n>' here`); a missing
  argument points after the last token. A value from the environment, a
  configuration provider or a default has no span: a `note:` names the
  source (KI-028 point 2).
* **Constraints.** One span per option involved. Mutual exclusion and
  conflicts: primary on the last occurrence, secondary spans labelled on the
  others. `Requires`: primary on the option that requires, an insertion span
  and a `help:` for the missing one. Condition on a value (`--vip` requires
  `--age >= 18`): primary on the value (`17`), secondary on `--vip`. A
  `With_Message` text replaces the message line; the spans and their generic
  labels stay. A condition that holds because an option is absent is stated by that absence (`when '--age' is absent,
  '--nightclub' cannot be used`), with no span on the absent option; with a `With_Message` text that does not name the
  absence, a `note:` states it. Conditions and effects report the arguments they involve
  through a new primitive `Explain` on conditions, whose default body reports what `Collect_Involved` reports for a true
  outcome and nothing for a false one, and which the library conditions override to report the witnesses of both
  outcomes; `Collect_Involved` remains on effects with a null default, so application-defined conditions keep compiling. Amended 2026-10-01: when the condition reads a
  value, the options are not incompatible as such; the built message states
  the condition first (`when '--age' < '18', '-n' ('--nightclub') cannot be
  used`), from `Concrete_Conditions.Rule_Text` (a presence test that the
  value test implies is left out), and the span of the condition value is
  secondary.
* **Suggestions.** Did-you-mean moves to `help:` lines
  (`help: a similar option exists: '--output'`). Candidates are the names
  visible on the resolved command path, without duplicates, and a candidate
  is kept only when its distance is at most a third of the input length
  (minimum 1). clap keeps a candidate when its Jaro similarity is over 0.7
  (`parser/features/suggestions.rs:8-37`) (KI-029, KI-035 point 3).
* **Translation.** The words `error`, `warning`, `help`, `note` go through
  `Tr` (msgctxt `severity`), span labels through msgctxt `label`; the
  default is the identity. The JSON renderer will use the untranslated codes
  and msgids.

### Exit codes

Usage errors return `Exit_Usage_Error` (2), or 64 (`EX_USAGE`) when the root
uses the BSD exit-code style, so the declared table is true (KI-033).
Warnings (deprecation, KI-034) do not change the exit code.

### Application API

```ada
D : Diagnostics.Diagnostic := Diagnostics.Error (Code => "bad-port", Message => Msg);
Diagnostics.Point_At (D, Port_Handle, Label => Lbl);   --  captured handle (ADR-0015)
Diagnostics.Add_Help (D, Help_Text);
Ctx.Report (D);                                         --  handler context
Ctx.Report_Error (Port_Handle, Msg);                    --  shortcut
```

The framework maps the handle to its token (the option word and its value,
or the positional). A handler diagnostic exits with the usage-error code by
default; `Set_Exit_Code` overrides it. A custom validator keeps its text
result: the framework already points at the validated handle. A validator
that needs `help:` lines or extra spans is left for later; a handler can
report such a diagnostic today. A `Set_Error` message, a failed
prerequisite or hook, and a missing handler are span-less diagnostics.

### Classification per command level

The lexer and the parser read each argv element with the options visible at
the command level of that element: the options of the command, the inherited
options of its ancestors, and the built-ins of that level. The command path
is found from left to right: the first positional word (before `--`) of a
level that names a visible sub-command of that level (built-ins included)
starts the next level. This holds in direct mode too (KI-026): `hello_world
help` runs the `help` command, and `hello_world -- help` passes the word.

* Tokens carry their argv index and character range, so every AST node knows
  its token.
* The same spelling can mean two things at two levels:
  `package_manager_app install --version=2.0` sets the option of `install`;
  `package_manager_app --version` prints the version (KI-024). A shape
  conflict is an error only between declarations visible at the same level
  (FUNC-PARSE-027 AC8, amended).
* The early `--help` / `--version` exit reads only the root-level elements.

This amends ADR-0007 (the lexer classifies argv per command level and its
tokens carry spans) and ADR-0012 (a third, per-level tokenization,
`Tokenize_Args_Leveled` in `libs/cli/src/aclida-cli-parsing-lexer.ads`).

### Amendment (Track 2 W1-RD, 2026-10-08)

The parsing error channel of the lexer and the parser is a **discriminated
result carrying one `Parse_Diagnostic`**, built only on failure:
`Tokenize_Result (Status)` exposes `Error` in its `Status_Error` variant and
`Parse_Result (Status)` exposes `Error` in its `Parse_Error` variant; the
diagnostic is a record of kind, message, faulty token, its argv location and
the token index, and the kind enumeration holds only literals with a
producer.  Callers reach the diagnostic through `Error_Of` (with a
`Pre => Is_Error`), never by reading a field of the wrong variant.  This is
the shape the Track 3 X3 check-then-add design extends: a conversion failure
becomes a value returned before the add, not an exception caught at the
source boundary, so the same «built only on failure, read only on failure»
contract spreads to value conversion.  The declaration-free short-option
pipeline also adopts one cluster rule with the declaration-aware pipeline
(every valid short-option character is a short option; `=` separates an
attached value), and the internal lexer/parser state types leave the public
API.

### Positive Consequences

* KI-019 needs a renderer only: the value already holds every displayed
  piece, both translated and untranslated.
* The error text of the framework has one frame and one wording; the `.pot`
  holds complete messages.
* Constraint errors and handler errors point at the tokens, like parse
  errors.
* Sub-commands can reuse built-in spellings, and a direct-mode root can have
  sub-commands.

### Negative Consequences

* Every framework msgid changes (pre-1.0, accepted in KI-005), and every
  scenario and test that reads an error changes with it.
* The command line is lexed and parsed once per command level (a few
  levels, a few dozen elements: negligible).
* Two new primitives on public interfaces (`Explain` on conditions, and
  `Collect_Involved` on effects, null by default), `Involvement_List` made
  private with the read accessors `Length` and `Element` (no fixed capacity:
  `MAX_INVOLVED` and the `Items` and `Count` fields are removed; `Add` keeps its
  de-duplication), the witness evaluator is a private child package
  (`Aclida.CLI.Rule_Witnesses`), and a new public package.
* The width of a stderr diagnostic follows the stdout detection of
  `Resolved_Terminal_Width` (ADR-0016): a piped stdout with a TTY stderr uses
  the fallback width.

## Pros and Cons of the Options

### Option A — Diagnostic value + terminal renderer

* Good, because every displayed piece is data (driver 1), both translated
  and untranslated.
* Good, because the renderer is pure: tests compare bytes from a Capture
  sink, with and without color.
* Bad, because every producer must say where its tokens are.

### Option B — Keyed context map (clap)

* Good, because it is proven: clap attaches `InvalidArg`, `PriorArg`,
  `SuggestedArg`, `Usage` context to one error kind and formats it late
  (`error/mod.rs:717-770`, `unknown_argument`).
* Good, because an application creates an error with `Command::error(kind,
  message)` (`clap_builder/src/builder/command.rs:642`).
* Bad, because clap has no spans and reports only the first error.
* Bad, because the English text lives in the formatter, per kind: a second
  renderer repeats it.

### Option C — Styled text at the source

* Good, because it is the smallest change.
* Bad, because it does not meet driver 1, and the spans need the same token
  positions anyway.

## Links

* Decisions: KI-005, KI-006, KI-007, KI-019 (future consumer), KI-023,
  KI-024, KI-026, KI-029, KI-033, KI-034, KI-035 (`docs/improvement-backlog.md`)
* Style guide: `docs/contributing/diagnostic-messages.md`
* Amends [ADR-0007](0007-lexer-parser-architecture.md) (per-level argv
  classification, token spans), [ADR-0012](0012-posix-short-option-compliance.md)
  (per-level tokenization mode) and
  [ADR-0028](0028-docgen-dogfooding-cli-dependency.md) (point 5)
* Supersedes [ADR-0029](0029-option-occurrence-policy.md) §2 (error-message
  wording)
* Extends [ADR-0027](0027-i18n-framework-agnostic-translation-seam.md)
  (`Tr_Text`, severity and label msgctxt)
* [ADR-0015](0015-ban-name-and-index-lookups-in-handlers.md) — captured handles
* [ADR-0016](0016-discriminated-terminal-width-configuration.md) — terminal width
* [ADR-0019](0019-terminal-output-abstraction.md) — `Aclida.Terminal`
* [ADR-0027](0027-i18n-framework-agnostic-translation-seam.md) — translation seam
* [ADR-0029](0029-option-occurrence-policy.md) — occurrences (repeat errors)
* clap: `clap_builder/src/error/{mod,format,context,kind}.rs`,
  `clap_builder/src/parser/features/suggestions.rs`
