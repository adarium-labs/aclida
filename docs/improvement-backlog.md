# Improvement Backlog — follow-ups of KI-003

Items found while closing KI-003 (`OPTION-OCCURRENCE-POLICY`, ADR-0029,
2026-09-28). They continue the numbering of `docs/known-issues.md`.
Each entry states the problem, the evidence and the decided direction.

**Status of this document:** validated by the maintainer on 2026-09-28;
scheduled as sessions S1 to S5 below. Sessions S1, S1b, S2 and S2b done
on 2026-09-29, S2c on 2026-09-30, S3 and S4 on 2026-10-01, S5 on
2026-10-02 (requirements they added or amended stay Draft until the
maintainer approves them).

| ID     | Area                     | Summary                                                          | Session | Status                     |
|--------|--------------------------|------------------------------------------------------------------|---------|----------------------------|
| KI-005 | Diagnostics / wording    | Inconsistent message wording; no message style guide             | S4      | fixed (6ecab13, bf46123, 5d14828) |
| KI-006 | Diagnostics / rendering  | Errors do not show where the command line is wrong               | S4      | fixed (1fa3d00, 7a76a0d, 709394d) |
| KI-007 | Diagnostics / context    | "Unknown command" where "Unexpected argument" is meant            | S4      | fixed (7a76a0d)            |
| KI-008 | API / types              | Option and positional arity share one type (runtime-only check)   | S5      | fixed (4f86563)            |
| KI-009 | Runtime / state          | Root command state is not reset at the start of a run            | S1      | fixed (fd4c904, af4c359)   |
| KI-010 | Tests                    | No output capture, no integration or end-to-end layer            | S2      | fixed (1ff89cf, e212530, ff0ef1b) |
| KI-011 | i18n / tooling           | No generated `.pot`; dynamic msgids escape extraction            | S3      | fixed (745faf8) |
| KI-012 | docgen / surface         | `aclida-doc` hard-codes constraints in option descriptions       | S5      | fixed (4f86563, 5d5b4d3)   |
| KI-013 | Fixtures / examples      | Fixture regeneration and example output hygiene                  | S1      | fixed (b6d195e)            |
| KI-014 | Types / conversion       | Integer and modular options reject radix literals (`0xCAFEBABE`) | S1      | fixed (c40dbf1)            |
| KI-015 | Parsing                  | No optional-value options; delimiters not declarable             | S5      | fixed (4f86563)            |
| KI-016 | API / validation         | Conflicting same-named declarations detected only at run time    | S1      | fixed (544c5ed)            |
| KI-017 | Parsing / Last_Wins      | Overridden `Last_Wins` occurrences are still arity-validated      | S1      | fixed (248f297)            |
| KI-018 | Code hygiene / AoRTE     | `Get_Custom_Arg` returns `null` for a not-null subtype            | S1      | fixed (d433a61)            |
| KI-019 | Output / integration     | No structured (JSON) form of terminal messages                   | future  | open (not scheduled)       |
| KI-020 | Help / rendering         | Wrapping, column width and annotation defects in help output     | S2b     | fixed (2267bb7)            |
| KI-021 | Help / encoding          | Double-encoded ellipsis in an optional variadic positional       | S1b     | fixed (7c93fbd; anystring 57dc941) |
| KI-022 | Help / inheritance       | Inherited options missing from sub-command help                  | S2b     | fixed (45c18f2)            |
| KI-023 | Validation               | Spurious arity error after a positional conversion error         | S4      | fixed (709394d)            |
| KI-024 | API / validation         | Declaration checks ignore built-ins and duplicate positionals    | S1b, S4 | fixed (95e6285, 4ff6289)   |
| KI-025 | Hooks                    | Four hook points never dispatched; no On_Finalize on parse error | S4      | fixed (fe2f617, 92c59a8)   |
| KI-026 | Parsing / direct mode    | Direct mode swallows sub-command words                           | S4      | fixed (4ff6289)            |
| KI-027 | Completion               | Missing leaf options, re-offered single options, allowed values  | S2b     | fixed (651111d)            |
| KI-028 | Environment              | Standalone env defaults not applied; env errors unattributed     | S1b, S4 | fixed (ea4ede9, 709394d)   |
| KI-029 | Diagnostics / details    | Small message defects found by the examples audit                | S4      | fixed (7a76a0d, bf46123, 16eaa87, 92c59a8) |
| KI-030 | Code hygiene / AoRTE     | Uninitialised null-excluding component in `Concrete_Effects`     | S1b     | fixed (fecdca4)            |
| KI-031 | Examples                 | Example code defects found by the S1 audit                       | S2      | fixed (c1b2a1f)            |
| KI-032 | Validation / rules       | Relationship conditions count declared defaults as present       | S4      | fixed (709394d)            |
| KI-033 | Exit codes               | BSD exit-code style declares 64 (EX_USAGE); usage errors exit 2  | S4      | fixed (7a76a0d)            |
| KI-034 | Deprecation              | Deprecated commands and options print no notice at run time      | S4      | fixed (fe2f617)            |
| KI-035 | docgen / aclida-doc      | `--output-dir` creates one level only; dump category names       | S2c, S4 | fixed (958ccd0, 7a76a0d)   |
| KI-036 | Examples                 | Example defects found while writing the S2 scenarios             | S2c, S5 | fixed (647eceb, c489986, 4f86563) |
| KI-037 | Runtime / vss            | `__dump-registry` overflows the stack under the vss backend      | S2      | fixed (48b5ef1)            |
| KI-038 | docgen / inheritance     | Man and Markdown list non-inheritable ancestor options           | S2c     | fixed (31a510d)            |

Session order: S1 → S1b → S2 → S2b → S2c → S3 → S4 → S5. S2 comes before
S4 so the new diagnostics are tested byte for byte; S3 comes before S4 so
the rewritten msgids are reviewed in the generated `.pot`.

Placement of the S2 findings (KI-032 to KI-036, maintainer decision
2026-09-29):

* S2c (short, between S2b and S3): clean-up of the examples and of
  aclida-doc — KI-036 (all but the empty-value point) and KI-035 points 1–2
  (`--output-dir` creates the whole tree; no colon in category names).
  KI-038 (found in S2b) joined it on 2026-09-29: same dump / docgen
  surface and golden regeneration, no msgid involved.
* S4: KI-032 (a declared default does not make an option present), KI-033
  (under the BSD style, usage errors exit 64), KI-034 (deprecation notice
  on standard error), KI-035 point 3 (suggestion algorithm, with KI-029).
* S5: the empty explicit value of KI-036 (`-m ""` counts as a value), with
  the option-value parsing of KI-015.

Placement of the audit findings (KI-020 to KI-031, maintainer decision
2026-09-29):

* S1b (short, before S2): correctness bugs in code S1 touched, testable
  with the current unit tests — KI-030, KI-021, KI-024, and KI-028 point 1
  (standalone environment defaults).
* S2: KI-031 — each example is fixed while its bbt scenario is written, so
  the scenarios never pin wrong behaviour.
* S2b (between S2 and S3): help and completion output — KI-020, KI-022,
  KI-027. After S2 so the output is checked byte for byte through the
  Capture sinks; before S3 so the reworded help msgids enter the `.pot`
  once.
* S4: KI-023, KI-025, KI-026, KI-028 points 2–3, KI-029 — they belong to
  the error flow and the token classification S4 rewrites (KI-026 changes
  the same resolution code as KI-007; `On_Parse_Error` and
  `On_Command_Not_Found` sit on the new diagnostic path). KI-024 for the
  built-in `--help` / `--version` joined them during S1b (it needs the
  per-level classification).

Accepted as-is for now (no entry): StrictDoc not run locally (structural
checks only), GNATprove deferred to the SPARK phase, `markdownlint` not
installed.

**Missing CI step (2026-10-03, see KI-039 in known-issues.md):** no CI job
runs GNATprove, so SPARK legality regressions went unnoticed (impure
functions in `Aclida.Terminal`'s SPARK spec, termicap's volatile reads, about
600 legality errors in `libs/cli`). Add a step that runs
`alr exec -- gnatprove --mode=check_all` (then the default mode) per Aclida
crate with `--no-subprojects` (the full closure includes third-party
`vss_text`, which does not pass), and fails on errors; keep unproved checks
as a reported metric until the SPARK phase. Not added yet.

---

## KI-005 — Message wording and style guide

**Evidence.** Two framework diagnostics printed by the same run
(`libs/docgen` options tests):

```text
Error: Option 'output-dir' requires a value          # name without dashes, no period
Error: Option '--section' cannot be used more than once.
```

Spelling of option names, final punctuation, capitalisation and the
`Error:` / `Validation failed:` prefixes vary between call sites. No written
rule exists to check a new message against.

**Decisions.**

* An in-repo *diagnostic message style guide*
  (`docs/contributing/diagnostic-messages.md`) defines the structure: what failed,
  where, how to fix; option names quoted as typed (`'--section'`); fixed
  terms (option, argument, command, value); one idea per sentence.
* Format: rustc/clap style. `error: option '--section' cannot be used more
  than once`: lowercase severity and message, no final period, then
  `help:` / `note:` lines (Q-005-2).
* Sentence wording follows the SimpleEnglish skill in **Plain** mode
  (ASD-STE100 rules without the controlled dictionary; MIT,
  `github.com/AminBlg/SimpleEnglish`) (Q-005-1).
* The SimpleEnglish linter runs on the generated `.pot` (KI-011) as a
  **warning**, not a blocking check (Q-005-3).
* Every framework msgid is rewritten to the guide (pre-1.0: acceptable).

**Resolution (2026-10-01, `6ecab13`, `bf46123`, `5d14828`) — fixed;
requirement FUNC-DIAG-010 (Draft).**

* Guide `docs/contributing/diagnostic-messages.md`: structure (message, spans,
  `help:`, `note:`), rustc format, names as typed with their dashes, fixed
  terms, SimpleEnglish Plain wording, pattern table, translation contexts
  (`error`, `warning`, `help`, `note`, `label`).
* `tools/ste_lint/` vendors `ste_lint.py` (SimpleEnglish @ 32ea2d3, MIT);
  `tools/lint_messages.sh` lints each msgid of the `.pot` as one procedural
  sentence and always exits 0. 0 warnings at the close of S4.
* Every framework msgid is rewritten (conversion, arity, validators,
  relationships, typed rules, prerequisites, shortcuts, completion, parser,
  built-in commands, internal errors); `Arguments.Get_Display_Name` gives
  the option name with its dashes. `.pot` regenerated.
* Application texts (`With_Message`, validator messages, `aclida-doc`'s own
  checks) stay as the application writes them.

## KI-006 — Diagnostic rendering: show where the command line is wrong

**Wish (maintainer).** Re-display the invocation, highlight the faulty
token in red + bold when the terminal supports it (ASCII marker otherwise),
then the explanation.

**Decisions.**

* rustc/miette layout (Q-006-1), with secondary spans (Q-006-2):

  ```text
  error: option '--section' cannot be used more than once
    |
    | aclida-doc --output-dir out --section 3 --section 5
    |                             ---------   ^^^^^^^^^ second occurrence
    |                             |
    |                             first occurrence
    = help: remove one of them
  ```

* A diagnostic value (severity, message, primary span over the argv tokens,
  secondary spans with labels, `help` / `note` lines) is built by the parser
  and the validator and rendered by one renderer through `Aclida.Terminal`
  (`Style` + `Termicap`; `NO_COLOR` honoured; red + bold primary, dimmed
  secondary; `^` / `-` ASCII markers always present so the output reads
  without color; Capture sinks never colored).
* Did-you-mean suggestions (`Aclida.CLI.Suggestions`) and fix hints move
  into the diagnostic as `help:` lines (Q-006-3).
* Public API: handlers and validators can raise a diagnostic that points at
  a captured argument handle (ADR-0015); the framework maps the handle to its
  token(s) (Q-006-4).
* The diagnostic value stores every displayed piece as data, separate from
  its rendering (2026-09-29), so a structured renderer (KI-019) can be added
  later without touching the producers: severity, a stable diagnostic code,
  msgid + context + parameters (untranslated) and the translated text, the
  argv tokens, each span (token index, character range, primary or
  secondary, label), the `help` / `note` lines, the command path and the
  exit code. The terminal renderer is one consumer of this value.
* Constraint errors use the same rendering (2026-09-29): mutual exclusion,
  requires, conflicts and typed conditional rules (e.g. `--vip` requires
  `--age` >= 18) get one span per option involved (primary on the faulty
  option, labelled secondary spans on the others) and, for a condition on a
  value, a span on that value (`--age 17`); the rule's own message
  (`With_Message`) is kept.
* Long command lines (2026-09-29): show a slice of the command line centred
  on the primary span, fitted to the detected terminal width
  (`Aclida.Defaults.Resolved_Terminal_Width`, ADR-0016), with `…` at the
  cuts; a default width for Capture sinks.
* To settle in the design: argv re-quoting (tokens with spaces or quotes),
  slicing when spans are far apart, errors without a token (required option
  missing: point after the command path), aggregated validation errors (one
  block each), i18n of the labels, stderr only, exit codes unchanged. A new
  ADR records the design.

**Resolution (2026-10-01, `1fa3d00`, `4ff6289`, `7a76a0d`, `709394d`,
`fe2f617`, `16eaa87`, `92c59a8`) — fixed; ADR-0030 (accepted),
FUNC-DIAG-001 to 012 (Draft).**

* *Value.* `Aclida.CLI.Diagnostics`: severity, kebab-case code (not
  displayed), message as `Translated_Text` (msgid, msgctxt, untranslated
  parameters, text), argv, spans (token, character range, primary or
  secondary, insertion point, label), `help` / `note` lines, command path,
  exit code. The terminal renderer is one consumer; KI-019 stays open.
* *Renderer.* `Aclida.CLI.Diagnostics.Rendering`: minimal POSIX re-quoting
  of the argv, `^` / `-` markers always present, red + bold primary and
  dimmed secondary through `Aclida.Terminal` (`NO_COLOR` honoured, Capture
  sinks plain), inline label for the rightmost span, the others hang; long
  lines elided with `…` around the spans, then a window centred on the
  primary span fitted to `Resolved_Terminal_Width` (80 for Capture sinks),
  secondaries outside the window as notes. Several diagnostics: one block
  each, sorted by position.
* *Producers.* The lexer and parser record a `Source_Loc` per token
  (`4ff6289`); parse, conversion, arity, validation, relationship and
  typed-rule errors, environment and provider values, built-in commands
  and internal errors all build diagnostics. Did-you-mean suggestions are
  `help:` lines (options, commands, values).
* *Constraints.* One span per argument involved (`Explain` on the
  conditions, `Collect_Involved` on the effects): primary on the faulty option, labelled
  secondaries, the value for a condition on a value, a labelled insertion
  point for a missing option, `With_Message` kept, a note with the
  condition when the message is the framework's.
* *Application API.* `Context.Report (D)` and `Report_Error (Handle,
  Message)` point an error at a captured handle (ADR-0015); `Set_Error`
  stays as a span-less diagnostic.
* Tests: suites `Aclida_Diagnostics_Rendering_Tests`,
  `Aclida_Parse_Diagnostics_Tests`, `Aclida_Constraint_Diagnostics_Tests`,
  `Aclida_Application_Diagnostics_Tests` (byte-exact, with and without
  color); every bbt scenario updated (`8c999a2`).

## KI-007 — Context-aware "unexpected" diagnostics

**Evidence.** `aclida-doc --output-dir out --no-section EXAMPLES AUTHORS`
reports `Error: Unknown command 'AUTHORS'.` FUNC-PARSE-023 reports a surplus
positional before `--` on a command with subcommands as an unknown command.
That suits a mistyped subcommand, not a token that plainly follows a
single-value option, nor a command whose only subcommands are the built-ins
(`help`, `version`, `completion`).

**Decisions.**

* The message depends on the context: after an option that has consumed its
  values → "unexpected argument 'X'" with a note that the option takes one
  value per occurrence (secondary span on the option, KI-006); only built-in
  subcommands → "unexpected argument"; close match of a real subcommand →
  "unknown command" with its did-you-mean. FUNC-PARSE-023 is amended.
* `--no-section` (and `--see-also`) keep one value per occurrence plus the
  comma list (`--no-section EXAMPLES,AUTHORS`); the greedy form stays
  rejected (Q-007-1).

**Resolution (2026-10-01, `7a76a0d`) — fixed; FUNC-PARSE-023 amended
(Draft, AC13–AC15).**

* A surplus token after an option that consumed its values reads
  `unexpected argument 'AUTHORS'`, with a note on the occurrence rule and
  the help `repeat the option or use a list: '--no-section
  EXAMPLES,AUTHORS'` (the list form when the option declares a delimiter,
  `Arguments.Set_List_Delimiter`; aclida-doc declares `,` for
  `--no-section` / `--see-also`).
* A command with only built-in sub-commands reports `unexpected argument`;
  a close match of a real sub-command keeps `unknown command` with its
  `help:` suggestion, else `help: to list the commands, run '<app> --help'`.
* Maintainer decision: in Collector mode, surplus positionals are
  collected as unknown parameters (no error); Strict mode reports them.
* bbt: `aclida_doc.md` (`--no-section EXAMPLES AUTHORS`).

## KI-008 — Distinct arity type for options

**Evidence.** An option declared with `Arity.Optional` (minimum 0) compiles
and fails only at elaboration through the factory precondition
(FUNC-PARSE-024). A migration that misses one site is found at run time.

**Decision (2026-09-29).** A derived type, not a new record nor a second
discriminant (Ada cannot make a component subtype depend on a discriminant
value; nested variants would need renamed components and the check would
stay a run-time `Constraint_Error`):

```ada
type Option_Arity is new Arity
  with Dynamic_Predicate => Minimum_Required (Arity (Option_Arity)) >= 1;
overriding function Optional  return Option_Arity is abstract;
overriding function Any_Count return Option_Arity is abstract;
overriding function At_Most (N : Natural) return Option_Arity is abstract;
```

* Every operation is inherited (constructors, `Validate_Arity`,
  `Describe_Arity`, `Minimum_Required`…): no duplication; bodies work on
  `Arity` through view conversion.
* Calling `Optional` / `Any_Count` / `At_Most` where an `Option_Arity` is
  expected is a compile error (prototype checked with GNAT 16.1; the message
  reads "expected type Option_Arity / found type Option_Arity").
* Hand-written aggregates and `In_Range (0, n)` are caught by the predicate
  (run time, provable by GNATprove later).
* Option factories take `Option_Arity`; positional factories keep
  `Arity.Arity`. The optional-value options of KI-015 use a dedicated
  declaration, not a minimum of 0 in `Option_Arity`.

**Resolution (2026-10-02, `4f86563`, ADR-0031 §1).**
* **The type.** `Aclida.CLI.Arity.Option_Arity` is declared after the
  constructors **and** the queries, so it inherits everything:
  * `Minimum_Required` / `Maximum_Allowed` became expression functions, so
    the predicate is provable;
  * `Optional`, `Any_Count` and `At_Most` are overridden abstract.
* **Factories.** The 18 `Create_Option` overloads and `Make_Multi_Option`
  take `Option_Arity`; `Single_Value_Arity` is an `Option_Arity`. The
  `Minimum_Required (Arity_In) >= 1` preconditions are gone.
* **Cost.** A query applied straight to a constructor call is ambiguous
  between the two types and needs `Arity'(…)`. This affected about 40 test lines
  in `aclida_arity_tests` and `aclida_i18n_tests`; no library code was
  affected.
* **Toolchain note.** The prototype was checked with the Alire toolchain,
  GNAT 15.1.2. A default-initialised `Option_Arity` object escapes the
  predicate (discriminant default `Zero_Or_One`), so the library declares
  none.

**Ergonomics follow-up (2026-10-02, `f434ef8`, maintainer request;
ADR-0031 "Ergonomics").** Found while writing the S5 examples, and still
AoRTE.
* **Clearer compile error.** `Optional`, `Any_Count` and `At_Most` are now
  declared after `Option_Arity`, which no longer inherits them, instead of
  being overridden as abstract. On an option, GNAT now reports `found type
  "Arity"` instead of `found type "Option_Arity"`.
* **Precondition messages.** Factory preconditions read
  `C or else raise Assertion_Error with "<factory>: <rule> (<fix>)"`.
  GNATprove still reads them as preconditions the caller must prove. A unit
  test pins one message.
* **Fewer imports.** `Args.One_Plus`, `Exactly`, `At_Least` and `In_Range`
  are re-exported, so `with Aclida.CLI.Arity` is no longer needed.
* **Literal types.** `Delimiter_Set` and `Hint_Text` are private types with
  `String_Literal`, holding an unbounded `String_Type`.
  * `Delimiters => ",;"` and `Default_Hint => "…"` need no conversion.
  * `Default_Hint` is the last parameter of every overload. The Strings
    homograph is gone because its type now differs from `T`.
* **Guide.** `docs/guide/how-to/validate-input.md`, section "Declaration
  Checks on Option Values".

## KI-009 — Reset the root command state at the start of a run

**Evidence.** `Value_Source` and the bound values of the registered handles
are never reset by `Run_With_Argv`. A second `Run` on the same root sees the
first run's state: a `Required` option supplied in run 1 and missing in run
2 passes (code review of `b135fea`, Step 7.6(c)).

**Decision.** An application runs one root once, but the reset is cheap:
clear values, `Value_Source`, flag counts and values, and the per-run context
at the start of `Run_With_Argv`. Test: two runs on one root.

**Resolution (2026-09-29, `fd4c904`, `af4c359`) — fixed.**

* *Per-run reset.* A new Step 0.3 of `Run_With_Argv` (`Reset_Run_State`)
  calls the dispatching `Reset` and sets `Value_Source` to `Unset` on every
  `Custom_Args` entry (options, flags, positionals, built-in captured
  arguments included) and on every standalone environment entity. The parse
  tree, the occurrence counters and the `Execution_Context` were already
  local to each run, so nothing else carries over.
* *Built-ins installed once* (discovered by the two-run test: a second Run
  added `help`, `version`, `completion`, `__complete` and `__dump-registry`
  again, 5 → 10 sub-commands). Steps 0–0.2 now run on the first Run of a
  root only (`Builtins.Installed`). Their IDs and captured handles moved from
  package globals into the root record (`Builtin_Surface`), read by the
  built-in handlers through `Running_Builtins`, so one root never reads
  another root's handles.
* *Declared defaults kept* (`af4c359`, found while regenerating the docgen
  fixtures: `SHOWCASE_MIRROR_URL` lost its `x-aclida-default`). The `Reset`
  of the six typed environment-variable kinds also cleared
  `Default_Values`; it now clears the bound values only.
* *Tests.* Suite `Aclida_Run_Reset_Tests` (8 tests): a `Required` option
  supplied in run 1 and missing in run 2 is reported; option, environment,
  standalone-entity and positional values, `Value_Source`, flag counts are
  cleared; built-ins are installed once; a declared default survives.

## KI-010 — Test layers: output capture, integration, end-to-end

**Evidence.** `Root_Command` writes through package-level sinks
(`Stderr_Sink : Term.Terminal := Term.Open (Term.Stderr)`,
`aclida-cli-commands-root_command.adb:122`), so tests cannot read what a run
prints. The KI-003 suites check exit codes, handler spies and a translation
spy; the exact text (`--output: required option is missing`, the
`Validation failed:` header) is not verified. `completion --install` is not
run (it writes the user's shell configuration). Only `showcase_app` was
smoke-run.

**Decisions.**

1. *Unit*: the existing AUnit suites.
2. *In-process integration*: `Root_Command` accepts injected output sinks
   (`Aclida.Terminal` `Capture` kind, ADR-0019); tests assert exact stdout,
   stderr and exit code; helpers for environment variables and a temporary
   `HOME` / XDG root so `completion --install` writes into a scratch
   directory. The partially tested KI-003 criteria are completed here.
3. *Black-box end-to-end*: **bbt** (`github.com/LionelDraghi/bbt`, Alire
   crate `bbt` 0.3.0, Ada, Apache-2.0; clone in `existing/bbt`): Markdown
   Given/When/Then scenarios over the real binaries (examples,
   `aclida-doc`), which double as documentation (Q-010-2).
   * bbt 0.3.0 limits: stderr is merged into the output
     (`Err_To_Out => True`, `src/bbt-tests-actions.adb:173`); only error /
     no error is checked, not an exact exit code; no environment variables;
     no stdin; no expectation update mode. "Error output contains" is only a
     proposed feature (`docs/proposed_features/error_output_contains.md`).
   * Plan: contribute the missing features upstream (separate error output,
     exact exit code, environment variables); until they land, exact stderr
     and exit codes are covered by layer 2.
   * Color: forced through the environment (e.g. `CLICOLOR_FORCE` /
     `FORCE_COLOR`, added to Termicap if missing); no PTY (Q-010-3).
   * The Ada runner option (Q-010-1) is satisfied by bbt.

**Resolution (2026-09-29, `1ff89cf` feature, `e212530` tests, `ff0ef1b` scenarios;
`727c063` and `e99e5bf` found by the new layers) — fixed.**

* *In-process integration.* `Run (Root, Argv, Stdout, Stderr : aliased in
  out Aclida.Terminal.Terminal)` (FUNC-CMD-022, Draft). Maintainer decision:
  an overload scoped to one run (not a setter, not an output record). The
  package sinks became defaults behind two active pointers; the overload
  points them at its actuals and restores the previous ones on return or
  exception, so a run nested in a handler keeps its caller's sinks. The
  parameters are `aliased` because `Terminal` is an untagged limited record.
* *Test support* `Aclida_Integration_Support`: `Run_Captured` (two Capture
  sinks, `Color => Never`, returns code, stdout and stderr), environment
  helpers that record and restore (`Set_Env`, `Clear_Env`, `Restore_Env`,
  `Use_No_Color`), scratch directories and `Use_Scratch_Home` (HOME set,
  XDG cleared). Suite `Aclida_Captured_Run_Tests` (11 tests): the exact
  `Validation failed:` / `--output: required option is missing` lines
  (FUNC-PARSE-026 AC4–6 and 11, `-o:` for a short-only option; the lines
  are not indented), help on stdout only, unknown option on stderr, the
  injection lasts one run, `completion --install bash|zsh|fish` into a
  scratch HOME / XDG_CONFIG_HOME with the file byte-identical to
  `completion <shell>`, and `completion --install` without a shell giving
  the FUNC-SHELL-016 error, not an unknown option (FUNC-PARSE-027 AC14).
* *Found by the layers, fixed.* (1) The stream sinks of `Aclida.Terminal`
  wrote line feeds inside an `Emit` through `Put`; Text_IO does not see
  them and terminated the "unfinished" last line again at exit, so every
  multi-line output (help, completion scripts, `__dump-registry`) ended
  with a spurious blank line and no Capture sink could equal the process
  output. Embedded line feeds now go through `New_Line` (`727c063`); the
  docgen dumps lost their trailing blank line. (2) `completion --install`
  wrote the script with Text_IO (extra final line feed, and `-gnatW8`
  re-encoding of non-ASCII bytes, the KI-021 class): raw bytes through
  Stream_IO now (`e99e5bf`).
* *End-to-end.* bbt 0.3.0 installs and runs on macOS arm64
  (`alr install bbt=0.3.0`, `~/.alire/bin/bbt`). Maintainer decisions:
  scenarios next to the program they drive —
  `libs/<lib>/examples/<example>/tests/*.md` (the 25 CLI examples,
  `paragraph_demo`, `hyperlink_fallback`) and
  `libs/docgen/tests/e2e/aclida_doc.md` — 28 files, 384 scenarios; runner
  `tools/run_e2e.sh [--all-backends] [--no-build] [FILTER…]` (builds,
  runs bbt with `--exec_dir`, wipes and rebuilds between backends);
  `/validate` gains step 5b (default backend). Exact exit codes, pipes and
  environment variables go through `sh -c "…; echo exit: $?"` / `env`
  until the bbt features below land; layer 2 covers exact stderr and codes.
* *Colour.* Forced through the environment without a PTY: Termicap already
  honours `FORCE_COLOR` / `CLICOLOR_FORCE` (no change); `hello_world.md`
  checks both, `NO_COLOR`, and no colour when the output is not a terminal.
* The scenarios pin correct behaviour only: the known defects (KI-020 to
  KI-029, KI-032 to KI-036) are asserted in neither direction.
* *Upstream bbt.* Local branch `feat/stderr-exit-code-env` in `existing/bbt`
  (`4f04983`, not pushed): `Then the error output is | contains | does not
  contain …` / `there is no error output` (standard error captured apart
  when a scenario checks it), `Then the exit code is `n``, `Given the
  environment variable `X` is `v` | is not set` (restored after the
  scenario); it also fixes `Then I get [no] error`, which read an
  uninitialized exit code. 191 feature scenarios pass on macOS.
* *Validation.* CLI suite 1684/1684 on the five backends; all 28 scenario
  directories pass on every backend they run on (`paragraph_demo` is pinned
  to `wide_string` by its manifest and runs there only); docgen 235/235,
  `check_no_coupling` pass; `aclida_terminal` 27/27. The vss run found
  KI-037 (fixed, `48b5ef1`).
* *Limitation, left for the ADR-0019 migration.* Help colours are chosen by
  the help builder from Termicap (stdout capabilities), not by the sink: a
  captured help carries ANSI when the environment forces colour. The
  integration tests set `NO_COLOR`.

## KI-011 — Generated `.pot` for framework messages

**Evidence.** No `.pot` and no msgid inventory test in `libs/cli`. The
msgid tables of `docs/tech-specs/i18n.md` §4.6 are the only list, and
`docs/tech-specs/` is git-ignored (the 7 msgids of KI-003 were added there
locally only). Call-site survey (2026-09-28): 200 calls to
`Aclida.CLI.I18n.Call_Sites` (`Tr` 102, `Tr_Template` 95,
`Tr_Template_ST` 3):

* 67 `Tr` calls pass a literal; 35 pass application text (descriptions,
  category names, epilogue: the application's catalogue, not the
  framework's) or configurable titles (`Aclida.Defaults.Config.*`).
* 3 `Tr_Template_ST` calls build the msgid from a configurable prefix
  (`aclida-cli-help-renderer.adb:212, 242, 294`).
* `Tr_Template` through local `Routed (Msgid, …)` wrappers
  (`aclida-cli-arity.adb:131, 300`, `aclida-cli-prerequisites.adb:136`).
* Msgids assembled at run time from plural and verb pieces
  (`aclida-cli-validation-concrete_effects.adb:75-76, 223-224`:
  `"Required option" & Plural & " {0} " & Verb & " missing"`): an i18n
  anti-pattern (translators never see the full sentence; no plural forms).
* The `Validation failed:` header is not routed through the seam.

**Decisions.**

1. Every framework msgid becomes static: new `Tr_Plural` call site
   (ngettext: msgid, msgid_plural, count, context) for the plural cases
   (Q-011-2); `Routed` wrappers take the literal at the call site; the
   `Validation failed:` header is routed; the configurable-prefix and
   application-text calls are classified (framework catalogue vs application
   catalogue) and documented.
2. Extractor: an Ada tool on **Libadalang only** (Q-011-1), in
   `tools/i18n_extract/` (own Alire crate), after the pattern of
   `existing/gnat-foundry-intersection/engine/ada_tracer`:
   `Libadalang.Helpers.App` for `-P` / `-X` / `-U`; `Traverse` on
   `Call_Expr`; `P_Referenced_Decl` + `P_Fully_Qualified_Name` to recognise
   the `Call_Sites` subprograms through the `I18n_Calls` renames; actuals by
   name or position (`P_Zip_With_Params`); unwrap `To_String_Type`,
   `String'(…)` and `&`; guard properties against `Property_Error`. It fails
   on a non-static framework msgid. Libadalang 26.0.0 is in the Alire index
   (macOS arm64 availability unverified, status "?"); if it does not build,
   stop and consult the maintainer (no fallback).
3. `libs/cli/po/aclida_cli.pot` is committed (`msgctxt`, `msgid`,
   `msgid_plural`, `#:` file:line); a script regenerates it and the
   validation fails on drift (Q-011-3). The `i18n.md` tables point to it.

**Resolution (2026-09-30, `745faf8`) — fixed.** Requirement
FUNC-I18N-006 (Draft). Branch `feat/i18n-pot`.

* *Static framework msgids.* Every framework msgid is now written at the
  seam call site: the plural/verb assemblies of
  `aclida-cli-validation-concrete_effects.adb` use the new
  `Aclida.CLI.I18n.Call_Sites.Tr_Plural` (full ngettext tuple: `msgid`,
  `msgid_plural`, `N`, `msgctxt`, ordered params) with the two static
  templates `"Required option {0} is missing"` /
  `"Required options {0} are missing"` and `"Forbidden option {0} is not
  allowed"` / `"Forbidden options {0} are not allowed"`; the identity
  `Default` preserves the historical count-driven composition byte-for-byte
  (FUNC-I18N-003/004). The `Routed` local wrappers of
  `aclida-cli-arity.adb` / `aclida-cli-prerequisites.adb` are inlined so the
  literal msgid sits directly at `Tr_Template`; the `Validation failed:`
  header is routed through `Tr` (`aclida-cli-commands-root_command.adb`).
  Application text (IR-carried descriptions, category names, epilogue) and
  the configurable-prefix `Tr_Template_ST` calls stay classified as the
  application catalogue (§4.4) — not framework msgids.
* *Extractor.* `tools/i18n_extract/` is an Alire crate built on Libadalang
  26.0.0 only (Libadalang.Helpers.App for `-P`/`-X`/`-U`). It recognizes the
  four `Call_Sites` consultations through `P_Referenced_Decl` +
  `P_Fully_Qualified_Name` (including the `I18n_Calls` renames), reads
  actuals by name or position, certifies msgids static by unwrapping
  `To_String_Type`, `String'(…)`, parenthesizations and `&` chains, and
  fails (non-zero exit) on a non-static framework msgid. Its own package
  body is skipped. Libadalang builds on macOS arm64 — no fallback needed.
* *Committed skeleton + drift check.* `libs/cli/po/aclida_cli.pot` holds 150
  framework entries (`msgctxt`, `msgid`, `msgid_plural`, `#:` file:line,
  sorted deterministically) plus the 43 application-catalogue call sites as
  a trailing comment. `tools/i18n_extract/scripts/regen_pot.sh` regenerates
  it; `--check` re-emits into a scratch file and fails (`diff -u` on stderr)
  when it differs from the committed catalogue. `docs/tech-specs/i18n.md`
  §1 points at both (local, git-ignored).
* *Validation.* CLI suite green on all five anystrings backends (1707 tests
  each); `showcase_app` French-stub seam demo and the full bbt scenario run
  green; docgen suite green (241 tests) and `check_no_coupling.sh` PASSES;
  docgen builds under `STRING_TYPE=wide_wide_string` and is rebuilt in
  standard; `.pot` drift check green; trace matrix regenerated; sources
  formatted (`tools/format_code.sh`, 120 cols).

## KI-012 — `aclida-doc`: constraints hard-coded in option descriptions

**Evidence** (`libs/docgen/src/aclida_docgen-command.adb`):

| Option         | Description text                                         | Comes from (decided)                   |
|----------------|----------------------------------------------------------|----------------------------------------|
| `--output-dir` | "(REQUIRED) directory for generated pages …"             | `Required => True`                     |
| `--format`     | "output format: man \| markdown (default: man)"          | enumeration allowed values + `Default` |
| `--section`    | "man section N, 1..9 (default: 1)"                       | constrained range + `Default`          |
| `--separator`  | "… default ""-"" (shared by both formats)"               | `Default` (already declared)           |
| `--source`     | "override .TH source (default: "`<title> <version>`")"  | new framework default hint             |
| `--manual`     | "override .TH manual (default: "`<title>`")"            | new framework default hint             |
| `--no-section` | "(comma-separated list allowed)"                         | stays (value syntax)                   |

**Decisions.**

* `--output-dir` becomes `Required => True`; the manual
  `missing required --output-dir` check in `Aclida_Docgen.Options.Parse`
  goes away and the diagnostic becomes the framework's (ADR-0028 point 5
  amended).
* New framework **default hint** (Q-012-1): a display-only default text
  (e.g. `Default_Hint => "<title> <version>"`) rendered like
  `[default: …]` in help, man, Markdown and the Command IR, with no bound
  value. Needs a requirement, IR key and renderer support.
* Descriptions keep only the meaning of the option.

**Resolution (2026-10-02, `4f86563` framework, `5d5b4d3` aclida-doc;
ADR-0031 §4, ADR-0028 point 5 amended; FUNC-HELP-020, REQ-MAN-011,
REQ-IRJSON-018).**
* **The hint.** `Default_Hint` is available on the no-default overloads of
  `Create_Option`, `Create_Optional_Value_Option` and the environment
  entities.
  * It binds no value: the source stays `Unset`.
  * It is rendered `[default: …]` in help and man, and `(default: …)` in
    Markdown, which escapes it.
  * It is emitted as `x-aclida-default-hint` on options, flags and
    environment entries, never alongside `x-aclida-default`.
* **aclida-doc.**
  * Descriptions are purged.
  * `--section` declares `Default => 1`.
  * `--source` and `--manual` declare the hints `<title> <version>` and
    `<title>`.
  * `--no-section` is delimited (see KI-015), and `Split_On_Comma` and
    `Man_Only_Used` are gone.
  * `--output-dir` was already `Required` (S4). The stale header comment
    of `Aclida_Docgen.Options` is fixed.
* **Goldens.** The `doc_producer_demo` dump and goldens were regenerated:
  `serve --title` shows a hint, `serve --open` is an optional value, and
  `collect --exclude` is delimited. The `showcase_app` and `hello_world`
  goldens are byte-identical.

## KI-013 — Fixture regeneration and example output hygiene

* `libs/docgen/scripts/regen_fixtures.sh` writes an invalid
  `showcase_app.json`: the showcase's i18n demo (commit `c388592`) prints to
  stdout before `__dump-registry` runs. The KI-003 dump was produced by hand.
* The showcase dump holds a mojibake em dash (`â\u0080\u0094`, rendered
  "â"): a UTF-8 literal read as Latin-1 on the producer side.
* `libs/docgen/README.md`: the man excerpt (`--verbose` example) uses an
  older annotation spelling.
* The example READMEs were not audited for the KI-003 behaviour change; only
  `showcase_app` was smoke-run.
* Traceability: the docgen renderer bodies carry no `@relation` tags
  (FUNC-MKDN-008 shows no implementation in the matrix).

**Decisions.** Showcase demos write to **stderr**, so stdout stays clean for
every machine-readable subcommand; `regen_fixtures.sh` checks that each dump
is a JSON document and fails otherwise, with no silent clean-up (Q-013-1).
Fix the literal at its source and regenerate; refresh the README excerpt;
audit and smoke-run the examples (the bbt scenarios of KI-010 then keep them
honest); add the missing `@relation` tags.

**Resolution (2026-09-29, `b6d195e`) — fixed.**

* *Clean standard output.* `showcase_app` writes its i18n demo and its hook
  traces (`[hook …]`) to standard error; `__dump-registry` now prints one
  JSON document alone. `regen_fixtures.sh` checks each dump with `jq` (else
  `python3`) and fails, keeping the file, when it is not exactly one JSON
  document.
* *Em dash, two sources.* (1) The IR emitter (`To_Json_String`,
  REQ-IRJSON-009) walked `String_Type` elements, which are UTF-8 *bytes* on
  the `standard` backend, and escaped each byte (`u00e2 u0080 u0094`); it
  now walks code points (`To_Wide_Wide_String`), so `—` is one `u2014`
  escape on every backend. (2) The non-ASCII literals of `showcase_app`,
  `hello_world` and the `ansi_and_width` style example went through
  `To_String_Type`, which reads the bytes as Latin-1 on the wide backends;
  they are decoded with `From_UTF_8` (ASCII fallback). Two serialization
  tests that built `é`/`É` from a lone Latin-1 byte now decode UTF-8, and a
  new assertion pins `a—b` → `a` `u2014` `b` on the five backends.
* *Fixtures.* Dumps and goldens regenerated with `--force`; the reviewed diff
  changes only the em dash (2 dumps, 4 goldens). Under
  `STRING_TYPE=wide_wide_string`, `aclida-doc` output is byte-identical to
  the goldens (`e2 80 94`). The `libs/docgen/README.md` man excerpt is
  copied from the current golden (`-v, --[no-]verbose`, `[env: …]`).
* *Examples audit.* Every example (28 CLI, 1 reflow, 5 style) was built and
  every documented invocation run. Stale documentation fixed in READMEs,
  `alire.toml` headers and source comments (binary names, invocations that
  no longer parse, removed name-lookup APIs, phase notes, occurrence-policy
  errors, the reflow examples README copied from style). `showcase_app tag`
  prints the checksum as `16#CAFEBABE#` (it printed `0x` then the decimal
  value). Behavioural defects found by the audit are not fixed here; they
  are listed for triage (see the session report).
* *Traceability.* `@relation` tags added to the docgen bodies for 14
  requirements (FUNC-MAN-005/016/020/024/025, FUNC-MKDN-004/005/008/009/011/
  012/013/015/019); FUNC-MAN-022 and FUNC-MAN-027 are deferred and have no
  body.
* *Environment note.* The docgen and common test suites failed to compile
  ("Registration not declared"): Alire resolved a hand-patched AUnit build
  (`aunit_26.0.0…/5016b330…`, `Registration` moved to a child package). It
  was moved aside and rebuilt stock; no source change.

## KI-014 — Radix literals for integer and modular options

**Evidence.** `showcase_app tag svc-backend --checksum 0xCAFEBABE` (from the
example's `alire.toml` header) fails with `Invalid modular value`.
`Aclida.Conversion` already offers the Radix_Literals front end (ADR-0021).

**Decision.** All constrained integer kinds, modular and signed, accept
radix literals (`0x` / `0o` / `0b` and Ada `16#…#`) through Radix_Literals,
**by default**, with no declaration; help keeps showing decimal ranges
(Q-014-1). Same rule for environment and configuration-provider values.

**Resolution (2026-09-29, `c40dbf1`) — fixed, requirement FUNC-VAL-016
(Draft).**

* *Conversion.* `Aclida.Conversion` gains two generics,
  `Signed_Conversion` (`range <>`) and `Modular_Conversion` (`mod <>`),
  exception-free (`Aclida.Results`). A shared helper trims leading and
  trailing spaces (the `T'Value` tolerance, maintainer decision), parses with
  `Radix_Literals.Parse` and folds every Vaton integer kind, `Big_Integer`
  included, into a big integer; the range check is exact
  (`Big_Integers.In_Range` against `T'First .. T'Last`), so a `mod 2**64`
  type accepts `0xFFFF_FFFF_FFFF_FFFF` and a negative literal never wraps.
  Real numerals (`1e3`, `8.0`) are rejected.
* *CLI.* The constrained Integers and Modular bodies route their three
  parse sites (option, positional, environment variable) through the
  generics; environment and provider values reach the same path. Help and
  the IR keep `T'Image` (decimal). Diagnostics are unchanged.
* *Acceptance.* `showcase_app tag svc-backend --checksum 0xCAFEBABE` binds
  3 405 691 582; `aclida-doc --section 0x3` renders `.3` pages, also under
  `wide_wide_string`.
* *Tests.* libs/common `Generic_Integer_Test_Case` (78/78); libs/cli
  `Aclida_Radix_Literal_Tests` (FUNC-VAL-016 AC1–AC10).

## KI-015 — Optional-value options and declarable delimiters

**Decisions.**

* Optional-value options (`--color` / `--color=always`): a per-occurrence
  minimum of 0 becomes legal through a dedicated declaration (designed with
  KI-008); only the attached form (`--opt=value`) carries a value, as in
  getopt.
* Delimiters declarable on an option (FUNC-PARSE-015 wired into binding),
  aligned with the pivot's `x-aclida-delimiter` / `-alternatives`; the
  per-occurrence arity counts the values after splitting (ADR-0029).

Both need a design pass (new ADR or ADR-0029 amendment).

**Resolution (2026-10-02, `4f86563`; ADR-0031 §2–§3, FUNC-PARSE-015 /
023 / 024 / 029, FUNC-SHELL-002-H / 003-F / 020, FUNC-HELP-021,
REQ-IRJSON-018).**

* **Optional values.** Each typed generic gets four overloads of
  `Create_Optional_Value_Option`, with a mandatory `Implicit_Value` /
  `Implicit_Values` (default or hint).
  * Only the attached form carries a value: `--color=never`, `-cnever`,
    `-c=never`.
  * A bare occurrence binds the implicit values, with the command line as
    source. The next word is never consumed.
  * Multiple values come from delimiters only.
  * Help shows `--color[=<COLOR>]`.
  * The IR holder carries `"required": false` and `x-aclida-implicit-value`.
  * Completion offers values after `--color=` only.
* **Delimiters.** `Delimiters : String_Type` is a character set: the first
  character is canonical, the others are alternatives.
  * It requires an arity maximum greater than 1.
  * Splitting works on code points, keeps empty fields, and counts the
    values after the split.
  * `Word_Capture : Word_Capture_Mode := One_Word` takes one word per
    occurrence, so `--x a,b c` leaves `c` as an operand. `Variadic`
    (opt-in) captures words greedily and splits each one (maintainer
    decision, 2026-10-01).
  * Environment values: `:` decoding runs first, then each element is
    split; configuration providers follow the same rule (FUNC-SHELL-003-F).
  * `Set_List_Delimiter` and `Lexer.Split_Value` are removed. The
    FUNC-PARSE-023 hint uses the canonical delimiter and drops the false
    "takes one value" note.
  * Annotation `(values separated by ',' or ';')`: new msgids
    `values separated by {0}`, `{0} or {1}` and `{0}, {1}`, in ctxt
    `annotation`. They were first worded "may be separated", which the STE
    lint rejected (banned modal).
  * IR keys `x-aclida-delimiter`, `-alternatives` and `-word-capture`.
  * Completion completes after the last delimiter. bash's
    `COMP_WORDBREAKS` contains `:`, so a `:` delimiter completes poorly
    under bash; this is documented.
* **Short form.** `-o=value` now strips the `=` for every value-taking
  short option, as clap does. Before, the value read `=value`.
* **Examples.**
  * `ls_like --color[=WHEN]` colours directory names.
  * `options_demo` shows `--include` (one word), `--tag` (variadic, `,;`)
    and `--workers` (hint).
  * `completion_demo` uses `--tag ,;` and `--color`.
  * `doc_producer_demo` uses `--exclude ,;`, `--open` and `--title`.
* **Pivot.** `existing/spec-cli` was updated in one commit: schema-delta,
  showcase, workbench validation, renderers, completions and goldens; 90
  features covered.

## KI-016 — Conflicting declarations detected at run time only

**Evidence.** Two same-named declarations of different shape (a flag in
the root, a valued option in a subcommand) make `Run` print
`Internal error: conflicting declarations of option '…'` and exit with
`Exit_Internal` (tech spec of KI-003, Step 4). The developer learns it only
when the command runs.

**Decision.** Detect the conflict at registration (`Add_Option` /
`Add_Flag` / `Add_Subcommand`), without exceptions (AoRTE): a precondition
on the registration call, or a registration status the root reports before
parsing; keep the run-time check as a guard.

**Resolution (2026-09-29, `544c5ed`) — fixed, requirement FUNC-PARSE-028
(Draft), FUNC-PARSE-027 amended.**

* *Precondition* (maintainer decision, not a registration status). Public
  predicates `Has_Conflicting_Declaration (Root, Arg)` (same long or short
  name as a registered option or flag, with another token shape: flag vs
  value-taking option, or another per-occurrence arity maximum; False for a
  positional) and `Has_Declaration_Capacity (Root)`. `Add_Option` and
  `Add_Flag` (both overloads) require capacity and no conflict (`Add_Flag`
  also `Flag /= null`); `Add_Argument` requires capacity.
* *Capacity* (maintainer decision to treat it here). A registration past the
  64-entry table was dropped silently. `MAX_DECLARATIONS = 64` application
  declarations; the table keeps `BUILTIN_DECLARATIONS = 6` more slots for the
  framework's captured arguments, so the built-ins always fit
  (`Max_Registry_Args` of the IR dump follows: 70).
* *Guard.* The run-time spelling check stays (builds without assertion
  checks); it shares `Spellings_Conflict` with the predicate.
* *Tests.* Suite `Aclida_Declaration_Checks_Tests` (AC1–AC4) replaces the
  run-time AC8 test of `Aclida_Option_Level_Binding_Tests`.
* *Limit.* The built-in `--help`/`--version` flags are not registry entries:
  a user option named `--version` on a sub-command is not rejected (found by
  the examples audit, `package_manager_app install --version`).

## KI-017 — `Last_Wins`: validate only the surviving occurrence

**Evidence.** Under `Last_Wins`, an earlier occurrence that is fully
replaced still has its per-occurrence arity validated (tech spec, Step
7.6): `--x a --x b c` with arity `Exactly (2)` fails on the first
occurrence even though only `b c` is kept. clap validates what remains.

**Decision.** Validate only the surviving occurrence; amend FUNC-PARSE-025
(and ADR-0029).

**Resolution (2026-09-29, `248f297`) — fixed; FUNC-PARSE-024 and
FUNC-PARSE-025 amended (Draft, AC20–AC22), ADR-0029 amended.**

* Step 7.6(b) checks the per-occurrence arity of a `Last_Wins` option on its
  last occurrence only: `--pair a --pair b c` (exactly 2) binds `b, c`;
  `--pair a b --pair c` still fails (expected 2, got 1).
* Maintainer decision: only the arity check is limited. Values of a replaced
  occurrence are still converted and validated when bound, like clap's value
  parser (`--count x --count 3` is still a usage error).
* Tests: `Test_Last_Wins_Validates_Surviving_Occurrence` (AC20–AC22); the
  former "overridden occurrence is validated" case is removed.

## KI-018 — `Get_Custom_Arg` returns `null` for a not-null subtype

**Evidence.** GNAT warns "null value not allowed here / Constraint_Error
will be raised at run time" at `aclida-cli-commands-root_command.adb:1951`
(present since 2026-08-14). The precondition
(`Index <= Get_Custom_Arg_Count`) makes the line unreachable, but the
fall-through is a `return null` of `Argument_Access` (not null).

**Decision.** No exception (the project targets absence of run-time errors,
AoRTE): restructure so that no fall-through returns an invalid value, e.g.
find the matching registry index with a search whose precondition and loop
invariant make the result provable, and whose unreachable fallback still
returns a valid in-range entry; or return a nullable access with a
postcondition. The chosen shape must remove the warning and be provable by
GNATprove later.

**Resolution (2026-09-29, `d433a61`) — fixed.**

* Maintainer decision: search with a postcondition, signature and
  precondition unchanged. A body-local `Custom_Arg_Slot (Root, Command_Id,
  Index) return Positive` (Pre = that of `Get_Custom_Arg`; Post: the slot is
  in `1 .. Count` and belongs to `Command_Id`) walks the registry with a loop
  invariant; its unreachable fall-through returns the last matching slot
  instead of `null`. `Get_Custom_Arg` returns the entry at that slot.
* The GNAT warning "null value not allowed here / Constraint_Error will be
  raised at run time" is gone. Left for the SPARK phase: the non-nullity of
  entries `1 .. Count` of the (nullable) table, which a registry invariant
  must state for the implicit check to be proved.

## KI-019 — Structured output of terminal messages (future)

**Wish (maintainer, 2026-09-29).** Let a program or an AI agent read what
the CLI prints without parsing text: a mode that emits every terminal
message (errors, warnings, and eventually help, version and handler
output) as JSON, or another structured format.

**Direction (not scheduled; do not implement yet).**

* Switch: a built-in option (e.g. `--output-json`) and/or a normalised
  environment variable in the spirit of `NO_COLOR` / `FORCE_COLOR`
  (e.g. `OUTPUT_STRUCTURED=json`); name, precedence and format list to be
  decided in a dedicated ADR.
* Prerequisite, done in S4: the diagnostic value of KI-006 keeps every
  displayed piece as data, so a JSON renderer is a second consumer of the
  same value. Other message kinds follow the same rule when they are
  reworked.
* To decide later: the JSON schema (versioned, aligned with the Command IR
  JSON of ADR-0023 and its `x-aclida-*` conventions), one JSON document per
  message versus one per run (JSON Lines), the stream used (stderr for
  diagnostics), and how application output from handlers is wrapped.

---

## Findings of the S1 examples audit (KI-020 to KI-031)

Found on 2026-09-29 while running every example and its README (KI-013).
Not yet triaged: no decision and no session yet (except KI-029). Commands
are relative to the example directory and use the prebuilt `bin/` binary.

## KI-020 — Help rendering defects

* Wrapped description lines restart at column 0 instead of the description
  column (`ls_like --help`: `dot (`.`)`; `relationships_demo --help`:
  `--ssl)`; `help_demo` scenario at width 40; seen in most examples). The
  `Allowed:` list, header and epilogue lines are not wrapped at all.
* The column width counts bytes, not display columns: after `<TAG…>`,
  `<INCLUDE…>`, `<SEARCH_PATH…>` (UTF-8 `…` is 3 bytes) the description
  starts 2 columns to the left (`options_demo`, `showcase_app install`,
  `env_mapping`, `doc_producer_demo collect`).
* Annotation text: `Allowed: [allowed values: 'quick', …]` repeats the
  label (`completion_demo`); `Allowed: [length 3.. 32; …]` has a stray space
  (`constrained_strings_demo`).
* Man renderer: the built-in help flag is shown as `-h, --[no-]help`, and
  flags still carry `(optional)` (`test-data/goldens/man/showcase_app/
  showcase_app.1`).
* Found while writing the S2 scenarios: `showcase_app --debug` (a counter)
  shows `[default: false]`; `aclida-doc --help` rows after `<SEE_ALSO…>` /
  `<NO_SECTION…>` are misaligned (byte width, as above);
  `validation_app --help` lists `-V, --version` although `-V` belongs to
  `--old-verbose` (the version flag became long-only).

**Resolution (2026-09-29, `2267bb7`) — fixed.** Requirements FUNC-HELP-016,
FUNC-HELP-017, REQ-IRJSON-015 (new) and REQ-MAN-009 (amended), all Draft.

* *Wrapping* (maintainer decision: continuation at the description
  column). New `Layout.Hanging_Wrap`; one `Append_Row` in the renderer
  replaces the three copies of the row code (options, positionals,
  sub-commands / environment), so descriptions and annotations (the
  `Allowed:` list included) wrap at the description column. Header, long
  description and epilogue go through the new `Layout.Wrap_Lines`: a line
  that fits is kept verbatim (indentation preserved), a longer one wraps
  under its own indentation. The `showcase_app` epilogue example line (86
  columns) now wraps at 80; its scenario checks both lines.
* *Display width.* Every layout width uses `Aclida.Style.Visible_Width`
  (umwi, ANSI ignored) instead of `Length` / the v1 `Display_Width`: the
  `<TAG…>`, `<INCLUDE…>`, `<SEE_ALSO…>`, `[directories…]` rows align.
* *Annotations* (maintainer decision): `Allowed: ['quick', 'slow',
  'debug']`, `[length 3 .. 32]`, `[non-empty; length >= 2]` — no doubled
  label, no stray blank (`Natural'Image`). The validation message is
  unchanged.
* *Counters* (maintainer decision): a Repeatable flag shows no default in
  the help, and the Command IR omits its `x-aclida-default`.
* *Built-in rows*: `Builtin_Help_Short_Name` / `Builtin_Version_Short_Name`
  apply the run-time, tree-wide conflict rule: `-?, --help`, long-only
  `--version` (`validation_app`).
* *Man*: registry-only flags (the built-in `--help`) carry
  `x-aclida-no-negation`, so no `--[no-]help`; flags carry no `optional`
  token. Dumps and goldens regenerated with `--force` (52 files, diff
  reviewed: only these three changes).
* Tests: `Aclida_Help_Layout_Tests` (9, byte-exact), docgen renderer tests
  (AC-3 amended, AC-7 added); bbt: `ls_like`, `completion_demo`,
  `validation_app`, `showcase_app`.

## KI-021 — Double-encoded ellipsis in help

`ls_like --help` prints `[directoriesâ…]` in Usage and Arguments: the bytes
are `c3 a2 c2 80 c2 a6`, the UTF-8 `…` (`e2 80 a6`) encoded a second time as
Latin-1. It concerns an optional variadic positional of a direct-mode root.
`positional_args_demo archive --help` (`<sources…>`) and `options_demo`
(`<INCLUDE…>`) print the right bytes from the same build. The ellipsis
itself is decoded correctly (`Variadic_Ellipsis`,
`aclida-cli-help-builder.adb:51`); the second encoding happens later on
that path. A clean rebuild does not change it.

**Resolution (2026-09-29, `7c93fbd`; anystring `57dc941`) — fixed.**

* *Root cause* (not the help path): GNAT's narrow `Ada.Text_IO.Put` encodes
  every character at or above 16#80# with the wide-character method of the
  main program. Alire's default switches add `-gnatW8`, so the UTF-8 bytes
  the anystrings `String_Types.Text_IO` bridges write were encoded a second
  time, on every backend (the wide bridges encode UTF-8 themselves since
  KI-004). `ls_like` gets `-gnatW8` from its Alire config;
  `positional_args_demo` redefines its switches without it, hence the
  difference. Probe: the same bytes printed `e2 80 a6` without `-gnatW8`
  and `c3 a2 c2 80 c2 a6` with it. `Get_Line` is not affected (it returns
  the raw bytes). The anystrings test runner is bound with `-Wb`, which hid
  it.
* *Fix, in anystrings* (maintainer decision): new `Anystrings_Byte_Output`
  writes non-ASCII bytes through `Ada.Text_IO.Text_Streams` (never
  encoded); pure 7-bit text still goes through `Ada.Text_IO.Put`. The five
  bridges use it for `Put` / `Put_Line`. Regression test: `Put_Line` into
  files opened with `WCEM=8` and `WCEM=b` writes the same bytes (red before
  the fix; 95/95 on the five backends). Local commit, not pushed.
* *Aclida.* Picks the fix up through its path pin; suite
  `Aclida_Help_Encoding_Tests` (ellipsis in `Generate_Help` for a
  direct-mode root, with a sub-command, and a sub-command positional; bytes
  kept when written into a `WCEM=8` file). `ls_like --help` now prints
  `e2 80 a6`; `aclida-doc` output unchanged (goldens byte-identical, also
  under `wide_wide_string`).
* *Impact.* Every Aclida program built with Alire's default switches
  printed non-ASCII text double-encoded; now fixed for all of them.

## KI-022 — Inherited options missing from sub-command help

`Show_Inherited_Options` defaults to True and options are `Inheritable` by
default, yet no inherited-options section appears: `advanced_parsing build
--help` (no `-v/--verbose`), `completion_demo project build --help` (no
`--project-dir`), `doc_producer_demo config get --help` (no `--store`).

**Resolution (2026-09-29, `45c18f2`) — fixed.** Requirement FUNC-HELP-018
(new, Draft).

* *Cause.* The builder never built `Section_Inherited_Options` (it fell
  into `when others => Invisible_Section`); `Has_Show_Inherited_Options`
  had no caller.
* *Fix* (maintainer decision: a separate section). New
  `Build_Inherited_Options_Section`: the non-hidden `Inheritable` options
  and flags of the ancestors, nearest first, registration order; a name
  the command or a nearer ancestor declares is left out (the parse binding
  of FUNC-PARSE-027); positionals, non-inheritable options and built-ins
  are never listed. The section follows `Options:` in the default order,
  and both sections share one left-column width
  (`Shared_Options_Left_Width`). Hidden for the root, when empty, and with
  `Set_Show_Inherited_Options (False)`.
* Tests: `Aclida_Inherited_Help_Tests` (4, byte-exact); bbt:
  `advanced_parsing build --help`, `completion_demo project build --help`,
  `doc_producer_demo config get --help`.

## KI-023 — Spurious arity error after a conversion error

A positional whose value fails conversion is also reported as having too
many values:

```text
$ positional_args_demo convert a b csv 17
Validation failed:
  workers: Invalid integer value: '17'. Expected value in range 1 .. 16
  workers: accepts at most 1 value, got 2
```

Same with `advanced_parsing build invalid` (`target: accepts at most 1
value, got 2`). Related: `advanced_parsing build docker archive` exits 0 and
silently ignores the extra positional `archive`.

**Resolution (2026-10-01, `709394d`, `7a76a0d`) — fixed; FUNC-PARSE-023
amended (Draft).**

* A conversion error marks the argument (`Run_Conversion_Failed`): no arity
  error follows it. `convert a b csv 17` reports one diagnostic, on `17`,
  labelled `for the argument '<workers>'`.
* A surplus positional is no longer dropped: Strict mode reports
  `unexpected argument`; Collector mode (`advanced_parsing`) collects it as
  an unknown parameter, by maintainer decision, so `build docker archive`
  still exits 0 there. Follow-up (2026-10-01, `b3ffbd6`, FUNC-DIAG-013): a
  warning names the collected argument; `Set_Collected_Argument_Warning`
  turns it off for the application or for one command.
* bbt: `positional_args_demo`, `advanced_parsing`.

## KI-024 — Declaration checks ignore built-ins and duplicate positionals

KI-016 checks the entries of the registry only; the built-in `--help` /
`--version` flags are not registry entries.

* `package_manager_app install aunit --version=2.0` → `Error: Unexpected
  argument '2.0'.` (exit 2); `install aunit --version 2.0` prints the
  application version. The sub-command's own `--version` option is shadowed
  by the built-in flag and is not rejected at registration.
* `git_like_app` registers two positionals named `name` on one command
  without any error.
* Not a defect: a user flag `-V` makes the built-in version flag long-only
  (conflict resolution by design, `validation_app`).

**Resolution, partial (2026-09-29, `95e6285`) — duplicate positionals;
built-ins moved to S4.**

* Both `Add_Argument` overloads require `not Has_Duplicate_Argument (Root,
  [Command_Id,] Arg)` (new public predicate): a second positional of the
  same name on one command fails the precondition; the same name on two
  commands is accepted. FUNC-PARSE-028 amended (AC5, Draft). Test
  `Test_AC5_Duplicate_Positional_Rejected`.
* *Built-ins, deferred to S4 with KI-026* (maintainer decision). "`--version`
  root-only" (clap) does not fit the flat parse: one option table serves the
  whole tree before the sub-command is resolved, so a sub-command's
  value-taking `--version` and the built-in flag cannot have two token shapes
  (`pkg --version install` would read `install` as a value). It needs the
  per-level classification that S4 reworks for KI-007 / KI-026.
* `git_like_app` registers its positionals through `Add_Option`, which this
  check does not cover; the example was fixed with KI-031 in S2 (the
  positionals now go on their own sub-commands with `Add_Argument`).

**Resolution, built-ins (2026-10-01, `4ff6289`) — fixed; FUNC-PARSE-027
(AC15–AC16) and FUNC-PARSE-028 amended (Draft).**

* *Classification by level* (maintainer decision). The lexer and parser
  read each token with the options visible at its command level
  (`Tokenize_Args_Leveled`, `Classify_Levels`): the nearest definition
  wins, an off-level one only gives the token shape. A sub-command's own
  value-taking `--version` shadows the built-in flag below that level:
  `package_manager_app install gnatcoll --version=2.0` (and `--version
  2.0`) runs with 2.0; `pkg --version` still prints the version.
* `Has_Conflicting_Declaration` gains a per-command overload: a conflict is
  a same spelling with another shape on the same command only.
* An option typed before its command gets `help: write '--x' after the
  command 'y'` (or a note naming the command it belongs to).
* bbt: `package_manager_app` (KI-024 scenario).

## KI-025 — Hook points never dispatched

`Root_Command` / `Execution` never invoke `On_Pre_Parse`, `On_Post_Parse`,
`On_Parse_Error` or `On_Command_Not_Found` (checked in the sources:
only `On_Initialize`, `On_Validation_Success/Failure`, `On_Pre/Post_Handler`
and `On_Finalize` are called). `showcase_app` registers all four; its
`--tag a,b` folding hook never runs. `On_Finalize` is documented as
"guaranteed, fires even on error paths" but does not run after a parse
error (`hook_points_example`). The S2 scenarios also show it skipped after
`--help` / `--version` (`hook_points_example`) and after a validation error
or an unknown command (`telemetry_hook_example deploy`, `bogus`,
`status --bogus`), against FUNC-HOOK-006.

**Resolution (2026-10-01, `fe2f617`, `92c59a8`) — fixed; FUNC-HOOK-006
amended (Draft).**

* On_Pre_Parse runs after On_Initialize, On_Post_Parse after the defaults
  are applied, On_Parse_Error on a parse error and On_Command_Not_Found on
  an unknown command (both before the diagnostic).
* `Run_With_Argv` wraps the run and fires On_Finalize on every path after
  a successful On_Initialize (success, handler error, parse and validation
  errors, unknown command, help and version exits), except the documented
  topic dispatch (ADR-0022). The finalize context carries the exit code
  and the last error of the run (`92c59a8`: it saw exit 0 and no error).
* Examples: `hook_points` registers an On_Parse_Error hook; the showcase
  parse-error traces no longer depend on `--verbose` (no flag is bound when
  they run; `--tag a,b` folding is a trace only).
* Tests: `Test_Hooks_Dispatched` (counts and the finalize outcome); bbt:
  `hook_points`, `telemetry_hook`, `showcase_app`.

## KI-026 — Direct mode swallows sub-command words

On a direct-mode root with sub-commands, the first positional captures the
sub-command word:

* `hello_world help` prints `Hello, help.` (the listed `help` command is
  unreachable), while `hello_world version` runs the built-in.
* `hook_points_example rollback production` → `Error: Unexpected argument
  'production'.`; `rollback` alone deploys to an environment named
  `rollback`.
* `ls_like help` lists a directory named `help` (internal error, see
  KI-031).

Needs a design decision: forbid sub-commands on a direct-mode root, or
resolve sub-command words before binding positionals.

**Resolution (2026-10-01, `4ff6289`) — fixed; FUNC-CMD-006 amended
(Draft).**

* Maintainer decision: sub-command words are resolved before the
  positionals of a direct-mode root are bound. `hello_world help` prints
  the root help; `hook_points_example rollback production` and `status`
  run their commands; `ls_like help` prints the help.
* A word that comes after a positional is a value, not a command:
  `hello_world Alice help` reports `unexpected argument 'help'`.
* bbt: `hello_world`, `hook_points`, `ls_like`.

**Amended (2026-10-14, W5-Q1).** The built-in `help` and `version`
sub-commands now exist only on a root that declares at least one sub-command
of its own, following the clap/cobra consensus: on a leafless root
`hello_world help` greets `help` and `ls_like help` reports
`cannot access 'help'`. A root that declares sub-commands
(`hook_points_example rollback production`) keeps the resolution above; a
completion-enabled root keeps the `completion` command reachable, and
`--help`/`--version` are unchanged. See llr_1_cmd.6 and llr_12_help.30.

## KI-027 — Completion defects

* `completion_demo __complete -- project --project-dir /x build ''` offers
  `--project-dir --help -h`: the leaf's `--tag` is missing and the
  non-repeatable `--project-dir` is offered again (FUNC-SHELL-014).
* `__complete -- project build --tag ''` returns nothing although
  `Allow_Values` (quick, slow, debug) is declared; `generate --format ''`
  does return its values.
* `completion --help` prints literal `<app>` placeholders, an unaligned
  Examples block and two `Usage:` lines.
* Found while writing the S2 scenarios: `__complete -- completion ''`
  offers no shell name (bash, zsh, fish, powershell); a partial allowed
  value (`__complete -- project build --tag q`) returns nothing.

**Resolution (2026-09-29, `651111d`) — fixed.** Requirements FUNC-SHELL-019,
FUNC-HELP-019 and REQ-IRJSON-016 (new, Draft).

* *Context.* `Resolve_Partial_Command` skipped option words but not their
  values, so `/x` stopped the resolution before `build` (and its `out
  Consumed` was left unset on early returns). The engine now reads option
  words with the options of the whole chain (`Find_Chain_Option`,
  `Classify_Option_Word`, inherited ones included): the value of a
  value-taking option, long or short, is skipped, and `Consumed` counts
  the words up to the last sub-command name.
* *Already-used options.* The FUNC-SHELL-014 exclusion was applied only
  when the cursor word started with `-`; it now applies to every option
  list and to short-form uses (`-m fast`). Two legacy tests of
  `aclida_completion_tests` that expected a used Single option to be
  offered again for an empty cursor word now assert the rule.
* *Values.* New dispatching `Arguments.Get_Completion_Values` (constrained
  strings: the `Allow_Values` list; enumerations: every value), used when
  an option value or a positional has neither provider nor hint; new
  `Positional_Lookup` callback, so `completion ''` offers the shell names
  (and `--install`, `--help`).
* *`completion --help`* (maintainer decision: the dedicated examples API
  with the program's name, in the help, the IR, the man page and the
  Markdown page). `Root_Command.Add_Example` / `Get_Examples` record
  `Help.Example_Entry` values per command and the help renders an
  `Examples:` section (FUNC-HELP-003 was never wired to this pipeline).
  The built-in `help` and `completion` commands declare their examples
  with the program's name; their long descriptions keep the prose only.
  The Command IR carries `"examples": [{command, description}]`
  (`Add_Dump_Example`); aclida-doc reads them (object or plain string)
  and renders a man `EXAMPLES` section (FUNC-MAN-017) and a Markdown
  `Examples` table. Dumps and goldens regenerated (`--force`, diff
  reviewed: `<app>` blocks replaced by the new sections).
* Tests: `Aclida_Completion_Runtime_Tests` (4, byte-exact `__complete`
  output), `Aclida_Help_Examples_Tests` (5), docgen reader / man /
  Markdown tests; bbt: `completion_demo` (4 new scenarios).

## KI-028 — Environment defects

* Standalone environment entities never get their declared default applied
  as a source: `Apply_Defaults` walks `Custom_Args` only, so their
  `Value_Source` stays `Unset` (seen while writing the KI-009 regression
  test).
* An invalid value read from the environment is not attributed to the
  variable: `MYAPP_LOG_LEVEL=bogus env_mapping` → `--log-level: Value 'bogus'
  is not in allowed values…` (the README says the variable is named).
* `env_vars` with `FORCE_COLOR` unset or empty reports `source=ENVIRONMENT
  value=FALSE` instead of `UNSET` / `DEFAULT`.

**Resolution, partial (2026-09-29, `ea4ede9`) — point 1; points 2–3 in
S4.**

* `Apply_Defaults` now applies the declared default of the standalone
  environment entities too (it walked `Custom_Args` only): an unset
  variable with a default records `Value_Source.Default` and reads as set,
  as FUNC-ENV-004 (Approved) already required. The KI-009 regression test
  checks it across two runs.
* Points 2 (errors not naming the variable) and 3 (`FORCE_COLOR` source)
  belong to the diagnostic rework of S4.

**Resolution, points 2–3 (2026-10-01, `709394d`) — fixed; FUNC-ENV-004
and FUNC-ENV-008 amended (Draft).**

* Point 2: a value read from the environment that fails conversion or
  validation is a span-less diagnostic with `note: the value comes from
  the environment variable 'MYAPP_LOG_LEVEL'` (a sensitive value is never
  shown: `the value of the environment variable '…' is not valid`). A
  configuration-provider value names its provider the same way.
* Point 3: in presence mode an unset or empty variable leaves the flag
  unset (`source=UNSET`); any non-empty value sets it from the
  environment.
* Tests: `Test_Env_Value_Error`; bbt: `env_mapping`, `env_vars`.

## KI-029 — Diagnostic details (for S4, with KI-005 / KI-007)

* The unknown-option message drops the dashes (`Error: Unknown option
  'json'.`, `Option 'format' requires a value`) while the repeat message
  keeps them (`Option '--port' …`).
* `flags_demo --verbose --no-verbose` → `Error: Option '--no-verbose' cannot
  be used more than once.`: correct by FUNC-PARSE-025 (same flag), but the
  wording reads as if `--no-verbose` were repeated.
* Duplicate suggestions: `git_like_app remote add origin --url x` → `Did
  you mean one of: --all, --all, --help?`.
* Found while writing the S2 scenarios:
  * relationship-rule messages call positionals options: `Required option
    --email is missing [when (option --username is present) and …]`
    (`constrained_strings_demo`);
  * a custom-validator failure repeats the header: `Validation failed:` /
    `--age: Validation failed: Age must be at least 18 …`
    (`validation_app --age=15`);
  * mutually-exclusive and conflicting options print a generic
    `Constraint violation [when …]` (`relationships_demo`);
  * a float range error shows escaped quotes, `Value out of range:
    \'0.05\'` (`showcase_app install ada --timeout 0.05`);
  * `Option 'host' requires a value` drops the dashes too
    (`value_provider_dotenv --host`);
  * `aclida-doc --format pdf` suggests `man`.

**Resolution (2026-10-01, `7a76a0d`, `bf46123`, `16eaa87`, `92c59a8`) —
fixed.**

* Option names keep their dashes everywhere (`Get_Display_Name`); a
  positional is named `'<email>'`, as an argument.
* `--verbose --no-verbose`: `option '--no-verbose' cannot be used more
  than once`, spans on both occurrences and `note: '--verbose' and
  '--no-verbose' set the same option`.
* Suggestions: no duplicates, sorted by distance then name, at most
  `max(1, length / 3)` edits away; value suggestions are `help:` lines.
* Validator text alone, no `Validation failed:` header; relationship
  rules read `options '--json', '--yaml' cannot be used together`,
  `'--encrypt' requires '--sign'`, `one of '--ssl', '--debug' is
  required`; values unescaped; float ranges in decimal form
  (`0.1 .. 3600`).
* bbt: every example scenario (`8c999a2`).

## KI-030 — Uninitialised null-excluding component (AoRTE)

GNAT warns at `aclida-cli-validation-concrete_effects.adb:383, 393, 403`:
"null-excluding component "Arguments" of object "Effect" must be
initialized / Constraint_Error will be raised at run time" (`Must_Have` and
its siblings declare `Effect : Must_Have_Effect;` without initialising the
component). Same class as KI-018: restructure so that no object with a
not-null component is default-initialised.

**Resolution (2026-09-29, `fecdca4`) — fixed.**

* The three effect types (private) are discriminated by their argument
  count (`Arguments : Argument_Access_Array (1 .. Count)`) and each factory
  builds its effect in one aggregate, so no object with a not-null component
  is default-initialised; the three GNAT warnings are gone.
* Side effect: the fixed 16-slot array is gone, so an effect of 17 or more
  arguments no longer fails with an index error. Test
  `Test_Effects_Of_Any_Size` (0 and 17 arguments, a sliced array).

## KI-031 — Example code defects

Documentation was fixed in KI-013; these need code changes in the examples
(printed text included):

* `git_like_app`: the `remote add` / `remote remove` positionals are
  registered on `remote` (`src/git_like_app.adb:220-223`), so `remote add
  origin <url>` fails and `remote` alone reports three missing values;
  `remote list` prints each remote twice.
* `flags_demo --no-verbose` prints `Verbose mode: ENABLED`: the handler
  reads `Is_Set` (presence) instead of the flag value.
* `ls_like nonexist` → `Internal error: An unexpected error occurred`
  (exit 3, unhandled `Name_Error`).
* `validation_app` re-parses `--age` / `--port` with `'Value`
  (`src/validation_app_handler.adb:54, 74`), so radix literals accepted by
  the framework are refused; missing `--age` exits 1, not 2.
* `showcase_app`: declares exit code `64 Usage error (EX_USAGE)` while usage
  errors exit 2 (`showcase_app.adb:370-384`); its epilogue example omits the
  `--token` that `--format json` requires; `--ratio 1.0` is out of range
  (GNAT drops the `1.0` bound of `delta 1.0/128.0 range 0.0 .. 1.0`) though
  the comments promise it.
* `command-shortcuts` never calls `Root.Run`: only the rewrite trace is
  printed and the `shortcut` sub-commands are unreachable.
* `constrained_strings_demo` builds relationship rules but never registers
  them.
* `relationships_demo`: the printed "Try these commands" hints omit
  `--debug`, required by its `Always` rule, so every hint fails.
* `hook_points_example staging --dry-run` prints "skipping actual
  deployment" and then deploys.
* `advanced_parsing run` prints `http://localhost: 3000` (stray space from
  `'Image`).
* `completion_demo project build` mentions a `--verbose` option that does
  not exist; `doc_producer_demo` strings still say `aclida-man` (goldens
  depend on them).
* `help_demo` scenario 4 box borders have different widths (74 vs 79).
* `paragraph_demo` announces "visible LF markers" and prints none.
* `hyperlink_fallback` writes an invalid URL with its raw NUL byte to
  standard output.

**Resolution (2026-09-29, `c1b2a1f`) — fixed.** Each example was fixed while
its bbt scenario was written (the scenarios, `ff0ef1b`, check the fixes):

* `git_like_app`: the `remote add` / `remote remove` positionals are
  registered with `Add_Argument` on their own sub-commands; `remote list`
  prints each remote once (fetch / push URLs with `-v`).
* `flags_demo` (and `ls_like`): handlers read the flag value (`Get_Flag`),
  not its presence.
* `ls_like`: an operand that cannot be listed is reported on standard error
  (`ls_like: cannot access '…'`), the others are still listed, exit 2; no
  trailing space.
* `validation_app`: `--age` is `Required`; the handler reads the typed
  values (radix literals work), every check is the framework's (exit 2).
* `showcase_app` and `doc_producer_demo`: the declared usage-error code is 2
  (`Usage error`), not 64 — the framework's `Exit_Usage_Error`; the
  showcase epilogue example has `--token`; `Completion_Ratio` has
  `Size => 16` so GNAT keeps the bound `1.0` (RM 3.5.9(13)).
* `command-shortcuts`: `remote add <name> <url>` and `status` commands, the
  rewrite trace on standard error, then `Run` (`shortcut list` works).
* `constrained_strings_demo`: the three rules relate options of one command
  (`register --format=json` and a 3–5 character username require
  `--email`; `tag svc-tmp-*` forbids `--output`) and are registered with
  `Add_Constraint`; `--output` has no default any more (KI-032).
* `relationships_demo`: every hint (handler, README, header) satisfies the
  other rules and shows exactly its error; hints for the VCAR rules added.
* `hook_points_example`: the handler honours the dry-run metadata
  (`Hook_Short_Circuit` skips hooks, not the handler).
* `advanced_parsing` (and `validation_app`): integer images without the
  leading blank.
* `completion_demo`: texts name the real options (`--tag`, `--project-dir`;
  `--clean` and `--verbose` did not exist).
* `doc_producer_demo`: `aclida-doc`, not `aclida-man`; fixtures regenerated
  (`scripts/regen_fixtures.sh --force`, groff gate clean).
* `help_demo`: the scenario-4 box is `Width` columns wide with the text
  wrapped inside.
* `paragraph_demo`: section 4 shows `\n` markers.
* `hyperlink_fallback`: control characters shown as `\xNN`; ASCII arrows
  (the UTF-8 `→` in a `String` literal was re-encoded under `-gnatW8`).

## KI-032 — Relationship conditions count declared defaults as present

Found while writing the S2 scenarios. A `Forbids` / `Requires` condition
treats an option that only has its declared default as present:
`constrained_strings_demo tag svc-tmp-x` failed `Forbidden option --output
is not allowed` while `--output` was not given (it had a default; the
default was removed in KI-031), and `showcase_app install ada --port 80`
is rejected without `--use-cache` (its default is true). Clap and picocli
count explicit occurrences (and environment values) only.

**Decision (maintainer, 2026-09-29) — S4.** A value from the command
line, the environment or a configuration provider makes an option present;
its declared default does not.

**Resolution (2026-10-01, `709394d`) — fixed; FUNC-VAL-003 amended
(Draft, AC1).** `Rel_Is_Argument_Present` counts the sources CLI,
Environment and Configuration_Provider only. Test
`Test_Default_Not_Present`; bbt: `constrained_strings_demo`,
`showcase_app` (`install ada --port 80` is now rejected by the port
validator only).

## KI-033 — BSD exit-code style declares 64 for usage errors

`Set_Exit_Code_Style` with the BSD style installs `64 Usage error
(EX_USAGE)` (`aclida-cli-command.adb:310`), while usage errors exit with
`Exit_Usage_Error` = 2. The declared table (help EXIT STATUS, man pages,
dump) documents a code the program never returns. Options: map usage
errors to 64 under that style, or declare 2. The examples declared 64 too
(fixed in KI-031).

**Decision (maintainer, 2026-09-29) — S4.** Under the BSD style, usage
errors exit with 64 (EX_USAGE), so the declared table is true.

**Resolution (2026-10-01, `7a76a0d`) — fixed; REQ-EXIT-004 amended
(Draft), FUNC-DIAG-011.** A usage diagnostic takes its exit code from the
style: 64 when the style declares a 64 entry, else `Exit_Usage_Error` (2).
Test `Test_BSD_Usage_Code`.

## KI-034 — No deprecation notice at run time

Deprecated commands and options are marked in the help only: `git_like_app
checkout` / `co`, `validation_app --old-verbose`, `showcase_app -u /
--use-cache` run without any notice on standard error, and `checkout
--help` does not mention the deprecation either.

**Decision (maintainer, 2026-09-29) — S4.** Using a deprecated command or
option prints a notice on standard error (framework msgid, as clap and
picocli do); the command still runs.

**Resolution (2026-10-01, `fe2f617`) — fixed; FUNC-DIAG-012 (Draft).**
`warning: command 'co' is deprecated` / `warning: option '--old-verbose'
is deprecated`, a secondary span on the word as typed and the
declaration's deprecation message as a note; the command runs and the
exit code is unchanged. Test `Test_Deprecated_Option`; bbt:
`git_like_app` (`co`, `checkout`), `validation_app` (`--old-verbose`).
Follow-up (2026-10-01, `9e8adfe`): the help of a deprecated command starts
with `(DEPRECATED: <message>)` (`checkout --help`, `co --help`).

## KI-035 — aclida-doc and dump details

* `--output-dir` is documented "(created if missing)" but only one missing
  level is created (`Ada.Directories.Create_Directory`,
  `aclida_docgen-writer.adb:147`): `--output-dir e2e-out/nested/man` fails
  with exit 3.
* The dump keeps the heading colon in category names (`"name": "Output
  options:"` in `x-aclida-categories`, doc_producer_demo).
* `--format pdf` suggests `man` (see also KI-029, suggestions).

**Decision (maintainer, 2026-09-29).** S2c: `--output-dir` creates the whole
directory tree; category names carry no trailing colon. S4: adjust the
suggestion algorithm (no suggestion that far from the input), with KI-029.

**Resolution (2026-09-30, `958ccd0`) — points 1–2 fixed; point 3 stays
for S4.** `Ensure_Directory` calls `Ada.Directories.Create_Path` (bbt
scenario on `e2e-out/nested/man`). The colon came from the declarations:
`doc_producer_demo`, `showcase_app` and `package_manager_app` named their
categories `"Output options:"` and so on, while the other examples
(`env_vars`, `help_demo`) use a bare name. The three are declared without
the colon; the dump, the man `.SS` lines and the Markdown bold labels no
longer end with `:`, and the help sub-headings of these examples read like
the others. Dumps and goldens regenerated; the diff is the colon only.

**Resolution, point 3 (2026-10-01, `7a76a0d`) — fixed; FUNC-DIAG-008
(Draft).** A suggestion is at most `max(1, length / 3)` edits away (and
never more than `Max_Distance`); the prefix bonus only changes the order.
`aclida-doc --format pdf` gives no suggestion. Test
`Test_Suggestion_Limits`; bbt: `aclida_doc.md`.

## KI-036 — Example defects found while writing the S2 scenarios

Not in the KI-031 list; the scenarios do not pin them.

* `package_manager_app`: `search json --json` prints text before the JSON
  and a trailing comma (invalid JSON); `install --dev` is ignored;
  `list --installed` equals `list`; `Found  1 package(s).`.
* `subcommands_app get nope.key` prints `Error: Key … not found` and exits 0.
* `showcase_app`: the `On_Initialize` output is gated on `--verbose`, not
  yet parsed when the hook runs.
* `relationships_demo`: `--cert` / `--key` are flags described as paths.
* `'Image` leading blanks: `telemetry_hook` `exit_code= 0`, `hook_points`
  `deployments this session:  1`, `help_demo` `priority:  0`.
* `help_demo`: no blank line after the scenario-4 box.
* `git_like_app commit -m ""` is rejected as a missing value (framework:
  an explicit empty value counts as none).

**Decision (maintainer, 2026-09-29).** S2c: clean-up of the example points
above. S5, with KI-015: an explicit empty value (`-m ""`, `--name=`) counts
as a value.

**Resolution (2026-09-30, `647eceb`, `c489986`) — fixed but the empty
value (S5).** `package_manager_app`: `search --json` prints the JSON
document alone and puts the separator before each element (no trailing
comma, empty result valid); `install --dev` reports "as a dev dependency";
the package table knows which packages are installed, so `list
--installed` (text and JSON) lists those only; counts without the
`'Image` blank. `subcommands_app get` of an unknown key exits 1.
`showcase_app`: the `On_Initialize` trace is unconditional (the hook runs
before parsing). `relationships_demo`: `--cert` / `--key` read "Use a TLS
cert / key (required with --ssl)". `'Image` blanks trimmed in
`telemetry_hook`, `hook_points`, `help_demo`, and in the examples whose S2
scenarios had pinned the blank (`defaults_demo`, `env_mapping`,
`options_demo`, `positional_args_demo`, `relationships_demo`,
`showcase_app`); `env_mapping` prints an empty value as `""`. `help_demo`:
blank line after the scenario-4 box.

Why the S2 scenarios had pinned blanks: bbt's default "human match"
ignores runs of blanks, casing and blank lines, so `Value:  8080` matched
`Value: 8080`. `tools/run_e2e.sh` now runs bbt with `--exact_match
--ignore_blank_lines` (`c489986`); every scenario passes under it. Blank
lines stay ignored because bbt 0.3.0, under exact match, fails a
multi-line `output contains` whose block holds a blank line (`output is`
handles them); the help_demo blank line is checked through a `grep` window
piped into `sed 's/^/|/'`. Candidate for the upstream bbt report.

**Resolution of the empty value (2026-10-02, `4f86563`; ADR-0031 §5,
FUNC-PARSE-030).**
* **What changed.**
  * The lexer turns an empty argv element into an `Argument` token. It used
    to drop it before `--`.
  * `AST.Make_Option` sets `Has_Value` from the presence of a value token.
* **What counts as one value.** `-m ""`, `--name ""`, `--name=`, `-m=` and
  a `""` operand each count as one value.
* **Validity.** Conversion decides validity: `""` is a valid string and a
  conversion error for an integer.
* **Environment.** Unchanged (FUNC-SHELL-002-F).
* **Example.** `git_like_app commit -m ""` now reaches the handler, which
  prints "Aborting commit due to empty commit message." The scenario pins
  this.

Fixed in S2 while reviewing the scenarios (`aa41763`): `prerequisites` reads
the session file from `ACLIDA_SESSION_FILE` (default
`/tmp/aclida_session.txt`), so its scenario runs login / publish / logout in
the example directory; `value_provider_dotenv` redacts `--db-pass`
(sensitive) instead of printing it.

## KI-037 — `__dump-registry` overflows the stack under vss

Found by the S2 end-to-end run on the vss backend: `doc_producer_demo`,
`env_mapping` and `showcase_app __dump-registry` printed `Internal error`
(exit 3), `raised STORAGE_ERROR : stack overflow` in `Process_Early_Exit`.
Already on `main` before S2. `-fstack-usage` under vss:
`Handle_Dump_Registry` 13.3 MB, `Serialize_To_JSON` 6.7 MB — a
`Command_Registry` is about 6.7 MB under vss, and `Dump_Input` held a copy
of it (the result of `Make_Dump_Input` plus the variable, then the copy
into `Walk_Input`), above the 8 MB main stack of macOS.

**Resolution (2026-09-29, `48b5ef1`) — fixed.** `Dump_Input.Registry` is an
`Ada.Containers.Indefinite_Holders.Holder` (the snapshot lives on the heap;
copies are heap copies, freed automatically); the emitter reads it through
`Constant_Reference`. Frames under vss: `Handle_Dump_Registry` 57 KB,
`Serialize_To_JSON` 70 KB. Dump output unchanged (goldens identical); the
vss scenarios of the three examples pass. Still large under vss, not
reached by a failure yet: `New_Root_Command` and `Set_Handler` (6.7 MB
frames, a registry copy each), help generation (3.9 MB) — same remedy
when needed.

**Follow-up (2026-10-02, S5, `bd82776`).** ADR-0031 adds `Delimiters` and
`Optional_Value` to the parser `Option_Def`, which a registry holds 256 × 100
times. Under vss this grew the registry to about 8.9 MB, and every example
overflowed at startup under vss.

* `New_Root_Command` built a registry temporary (`Result.Registry :=
  Create_Registry`). It now clears the registry in place: 78 KB.
* The precondition of `Set_Handler` copied the registry through
  `Get_Registry`. It now calls the new `Is_Topic_Command`, which reads
  `Root.Registry`: 48 B.

Still large under vss and not failing: help generation and the markdown and
terminal formatters (about 3.9 MB), and `Indefinite_Holders` `Read` /
`Put_Image` (about 8.9 MB, never called). Moving the parser delimiters out
of `Option_Def` would recover about 2.2 MB per registry.

**Current state (2026-10-15).** The help path does overflow now:
`Build_Help_Document_With_Capabilities` carries a 9.1 MB frame under vss
(`Root.Get_Registry` returns the registry by value). The scripts raise the
stack limit as a workaround; the real fix and the `-fstack-usage` evidence
are tracked in [known-issues.md](known-issues.md) § KI-037.

## KI-038 — docgen lists non-inheritable ancestor options

Found in S2b while fixing KI-022. The man page (FUNC-MAN-026) and the
Markdown page (FUNC-MKDN-015) derive the inherited options of a
sub-command from the dump tree: every non-hidden option of every ancestor,
de-duplicated against the command's own names
(`Collect_Ancestor_Options`, in both renderers). The dump carries no
`Inheritable` fact, so an option declared `Inheritable => False` on an
ancestor (not accepted by the parser at the sub-command, FUNC-PARSE-027)
is still listed as inherited, while the help (FUNC-HELP-018) leaves it
out.

**Decision (maintainer, 2026-09-29): session S2c.** Direction: the dump
emits `x-aclida-inheritable: false` on an option or flag object declared
non-inheritable (emit-when-non-default, like the other `x-aclida-*`
facets; new REQ-IRJSON requirement), the reader keeps it, and both
`Collect_Ancestor_Options` skip such options (FUNC-MAN-026 and
FUNC-MKDN-015 amended to the FUNC-HELP-018 selection). Goldens regenerated
with the other S2c changes.

**Resolution (2026-09-30, `31a510d`) — fixed.** New REQ-IRJSON-017
(Draft): `"x-aclida-inheritable": false` on a non-inheritable option or
flag object, emitted only then, never on registry-only definitions or
positionals. The serializer emits it, the reader keeps it
(`Option_Node.Inheritable`), and both `Collect_Ancestor_Options` skip such
options (the ENVIRONMENT sets built from them follow). FUNC-MAN-026 and
FUNC-MKDN-015 amended (back to Draft). Tests: the CLI dump
(`Aclida_Inherited_Help_Tests`), the reader, the man and Markdown
renderers. Regenerated dumps: the facet appears on the built-in
`completion --install` flag; no man or Markdown golden changed, since no
example declares a non-inheritable option on a command that has
sub-commands.
