# Improvement Backlog — follow-ups of KI-003

Items found while closing KI-003 (`OPTION-OCCURRENCE-POLICY`, ADR-0029,
2026-09-28). They continue the numbering of `docs/known-issues.md`.
Each entry states the problem, the evidence and the decided direction.

**Status of this document:** validated by the maintainer on 2026-09-28;
scheduled as sessions S1 to S5 below. Session S1 done on 2026-09-29
(requirements it added or amended stay Draft until the maintainer approves
them).

| ID     | Area                     | Summary                                                          | Session | Status                     |
|--------|--------------------------|------------------------------------------------------------------|---------|----------------------------|
| KI-005 | Diagnostics / wording    | Inconsistent message wording; no message style guide             | S4      | open                       |
| KI-006 | Diagnostics / rendering  | Errors do not show where the command line is wrong               | S4      | open                       |
| KI-007 | Diagnostics / context    | "Unknown command" where "Unexpected argument" is meant            | S4      | open                       |
| KI-008 | API / types              | Option and positional arity share one type (runtime-only check)   | S5      | open                       |
| KI-009 | Runtime / state          | Root command state is not reset at the start of a run            | S1      | fixed (fd4c904, af4c359)   |
| KI-010 | Tests                    | No output capture, no integration or end-to-end layer            | S2      | open                       |
| KI-011 | i18n / tooling           | No generated `.pot`; dynamic msgids escape extraction            | S3      | open                       |
| KI-012 | docgen / surface         | `aclida-doc` hard-codes constraints in option descriptions       | S5      | open                       |
| KI-013 | Fixtures / examples      | Fixture regeneration and example output hygiene                  | S1      | fixed (b6d195e)            |
| KI-014 | Types / conversion       | Integer and modular options reject radix literals (`0xCAFEBABE`) | S1      | fixed (c40dbf1)            |
| KI-015 | Parsing                  | No optional-value options; delimiters not declarable             | S5      | open                       |
| KI-016 | API / validation         | Conflicting same-named declarations detected only at run time    | S1      | fixed (544c5ed)            |
| KI-017 | Parsing / Last_Wins      | Overridden `Last_Wins` occurrences are still arity-validated      | S1      | fixed (248f297)            |
| KI-018 | Code hygiene / AoRTE     | `Get_Custom_Arg` returns `null` for a not-null subtype            | S1      | fixed (d433a61)            |
| KI-019 | Output / integration     | No structured (JSON) form of terminal messages                   | future  | open (not scheduled)       |

Session order: S1 → S2 → S3 → S4 → S5. S2 comes before S4 so the new
diagnostics are tested byte for byte; S3 comes before S4 so the rewritten
msgids are reviewed in the generated `.pot`.

Accepted as-is for now (no entry): StrictDoc not run locally (structural
checks only), GNATprove deferred to the SPARK phase, `markdownlint` not
installed.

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
  (`docs/guides/diagnostic-messages.md`) defines the structure: what failed,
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
