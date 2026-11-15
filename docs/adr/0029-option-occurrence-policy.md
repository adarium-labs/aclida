# Option Occurrence Policy: Arity per Occurrence, Single by Default

* Status: accepted, partially superseded
* Deciders: Project maintainers
* Date: 2026-09-28; amended 2026-09-29 (KI-017: `Last_Wins` arity check)
* Superseded by: ADR-0030 (§2 error-message wording), ADR-0031 (§1 optional values and minimum-0 arity, no declarable delimiter)
* Amends: ADR-0028 (point 5)
* Extended by: ADR-0043 (the occurrence state follows this policy: last under `Last_Wins`, first under `Repeatable`)

## Context and Problem Statement

`Arity` is the only knob an option has, and it conflates two independent
axes: how many values **one occurrence** takes, and how many **occurrences**
the command line may contain (KI-003, found while dogfooding the framework
in `aclida-doc`, ADR-0028). Three defects follow:

1. *Repeats are silently accepted.* An option declared with a single-value
   arity (`Arity.Optional`, `Arity.Exactly (1)`) accepts any number of
   occurrences: `--output-dir a --output-dir b` binds two values and the
   handler has to pick one. Arity is only validated for positional
   arguments: the Step 7.6 loop of `Root_Command.Run_With_Argv` is filtered
   on `Args.Is_Argument`.
2. *Repeatable implies greedy.* The only way to make an option repeatable is
   an arity whose maximum is > 1, which makes it variadic: the parser then
   consumes every following bare token (`Aclida.CLI.Parsing.Parser`, "For
   variadic options, consume additional consecutive Argument tokens").
   `--no-section EXAMPLES AUTHORS` swallows `AUTHORS`. "One value per
   occurrence, any number of occurrences" cannot be expressed.
3. Everything downstream (`Is_Repeatable` for completion, the environment
   multi-value decoding through `Is_Variadic`, help, the Command IR dump)
   derives from the conflated arity.

`aclida-doc` papers over this with a docgen-side `Last_Image` "last one
wins" helper and `Arity.Optional` on every single-valued option (ADR-0028,
point 5). The framework is not yet published, so a breaking correction of
the design is acceptable.

How should options (and flags) govern repeated occurrences, and what does
`Arity` mean for an option?

## Decision Drivers

* **Fail loudly on ambiguous input.** `--output-dir a --output-dir b` is far
  more often a mistake (a script concatenating arguments, a copy-paste) than
  a deliberate override; silently picking one value hides it.
* **Separable axes.** Values per occurrence and number of occurrences must
  be declarable independently, so "repeatable, one value each" is not
  greedy.
* **Prior art.** The two most rigorous reference frameworks (clap,
  picocli) already separate the axes and reject repeats by default; the
  lenient ones (cobra/pflag, click) apply last-wins.
* **One mechanism for options and flags.** Flag counting (`-vvv`) is the
  flag spelling of "repeatable".
* **Single resolution path.** Usage errors go through the i18n catalogue
  (ADR-0027) like the Step 7.5.1 "Unexpected argument" error.

## Reference Behaviour

Paths are relative to `existing/frameworks/`.

**clap 4.**

* `ArgAction::Set` (the default for valued args): "If the argument has
  previously been seen, it will result in a `ArgumentConflict` unless
  `Command::args_override_self(true)` is set"
  (`clap/clap_builder/src/builder/action.rs:38-41`). The check is
  `clap/clap_builder/src/parser/parser.rs:1200-1208`
  (`matcher.remove(arg.get_id()) && !(self.cmd.is_args_override_self() ||
  arg.overrides.contains(arg.get_id()))`); the message is "the argument
  '…' cannot be used multiple times"
  (`clap/clap_builder/src/error/format.rs:157`).
* `ArgAction::Append` accumulates one occurrence after the other; `num_args`
  is values *per occurrence*. A range such as `0..` is greedy until the next
  flag-like token — the documentation calls the result "wait...what?!"
  (`clap/clap_builder/src/builder/arg.rs:1176`) and recommends "to say
  `ArgAction::Append` is ok, but multiple values are not"
  (`arg.rs:1190`), i.e. exactly the non-greedy repeatable of this ADR.
* Last-wins is opt-in: `Arg::overrides_with(<self>)` or
  `Command::args_override_self` ("Replace prior occurrences of arguments
  rather than error", propagated to child subcommands,
  `clap/clap_builder/src/builder/command.rs:1230-1242`). On override, the
  prior `MatchedArg` is removed whole (`parser.rs:1200`), so the latest
  occurrence replaces *all* earlier values, whatever `num_args`.
* Environment: `add_env` runs after the command line and skips an argument
  the command line already supplied (`parser.rs:1410-1415`); env never
  triggers the override bookkeeping, which runs for `ValueSource::CommandLine`
  only (`parser.rs:1524-1527`).
* `global(true)`: each subcommand level has its own matcher, so giving the
  arg at two levels is not a self-conflict; the deepest value wins when the
  sources are equal (`clap/clap_builder/src/parser/arg_matcher.rs:64-72`).

**picocli.**

* `overwrittenOptionsAllowed` defaults to `false`: "a
  `OverwrittenOptionException` is thrown if this happens. When `true`, the
  last specified value is retained" (`picocli/src/main/java/picocli/CommandLine.java:601-603`);
  thrown at `CommandLine.java:14350-14352` ("… should be specified only once").
* `arity` is "parameters … _for each option occurrence_"
  (`picocli/docs/index.adoc:2424-2426`); collection/array fields accumulate
  across occurrences; a variable arity is greedy (`index.adoc:2485`).
* Defaults (and the `${ENV:-…}` interpolation that stands in for env) are
  applied with a throwaway "initialized" set (`CommandLine.java:13747`): a
  default is not an occurrence.
* `ScopeType.INHERIT`: the subcommand is parsed with a fresh
  `inheritedInitialized` set (`CommandLine.java:13937-13938`), so the option
  given at both levels does not raise `OverwrittenOptionException`.

## Considered Options

* **A. Keep the conflated arity, validate its total count for options.**
  Closes symptom 1 only; "repeatable, one value each" remains impossible.
* **B. Arity per occurrence + occurrence policy `Single | Repeatable |
  Last_Wins`, `Single` by default** (clap/picocli model).
* **C. Arity per occurrence + last-wins by default** (cobra/click model).

## Decision Outcome

Chosen option: **B**, because it is the only one that removes all three
symptoms, it matches the two strict reference frameworks, and the
single-occurrence default turns silent data loss into a diagnosable usage
error.

### 1. Arity means values per occurrence

* For an option, `Arity` counts the values **one occurrence** carries.
  The default of every option factory becomes `Arity.Exactly (1)`.
* The per-occurrence minimum of an option must be ≥ 1: an arity with a
  minimum of 0 on an option fails its factory precondition. Absence of the
  option (zero occurrences) is always valid and is not expressed by the
  arity. Options with an *optional value* (`--color` vs `--color=always`)
  are out of scope (future roadmap entry).

  > Superseded by ADR-0031 §1–2: the `Option_Arity` type (`libs/cli/src/aclida-cli-arity.ads`) makes a minimum-0 option arity a compile error instead of a precondition failure, and optional values are declared with `Create_Optional_Value_Option`.

* Only an arity with a maximum > 1 is variadic (greedy up to that maximum,
  stopped by the next option, `--`, `++` or end of input). This is what the
  parser's `Is_Variadic` keeps meaning.
* The per-occurrence arity is validated for options too: Step 7.6 of
  `Run_With_Argv` is no longer filtered on `Args.Is_Argument`. Positional
  arguments are unchanged (their arity still counts their total values).
* Delimiter-split values (FUNC-PARSE-015) count **after** splitting: a value
  `a,b,c` split on `,` is three values of its occurrence. No option can
  declare a delimiter at run time yet (the split helpers of
  `Aclida.CLI.Arity` are not wired into binding), so the rule applies when
  one can.

  > Superseded by ADR-0031 §3: options declare delimiters with `Delimiters : Delimiter_Set` (`libs/cli/src/aclida-cli-arguments.ads`), and splitting is wired into option binding.

* **Required options.** Since the arity minimum no longer says whether an
  option must appear, options get an explicit `Required : Boolean := False`
  factory parameter (clap `required(true)`, picocli `required = true`).
  `Is_Required`, the help `(required)` annotation and the IR `"required"`
  field follow it. It is checked at Step 7.6: the command line, the
  option's environment variable or a `Configuration_Provider` satisfy it;
  the declared default does not (clap: env is explicit, defaults are not).
  Flags have no `Required`.

### 2. Occurrence policy

```ada
type Occurrence_Declaration is (Root_Default, Single, Repeatable, Last_Wins);
subtype Occurrence_Policy is Occurrence_Declaration range Single .. Last_Wins;
```

Factories take an `Occurrence_Declaration`, where `Root_Default` means "no
explicit policy". `Occurrence_Policy` is the effective policy: the root
default, or a declaration resolved against it. Both are declared in
`Aclida.CLI.Occurrences` (`libs/cli/src/aclida-cli-occurrences.ads`).

* Settable per option and per flag through a factory parameter
  `Occurrences`; an argument declared without it takes the root default.
* **Root default.** `Single`, changeable with a `Root_Command` setter (the
  `args_override_self` / `overwrittenOptionsAllowed` equivalent) that
  applies to every option and flag without an explicit policy.
* **`Single`.** A second occurrence is a usage error, reported at a new
  Step 7.5.2 of `Run_With_Argv` (right after the Step 7.5.1 surplus check:
  `--help` still wins, validation, hooks and the handler do not run),
  exit code `Exit_Usage_Error`, through the i18n catalogue with a new
  msgid in `ctxt "error"`, emitted like "Error: Unexpected argument
  '{0}'.":

  ```text
  Error: Option '{0}' cannot be used more than once.
  ```

  `{0}` is the spelling of the *second* occurrence as typed (`--output-dir`
  or `-o`).

  > Superseded by ADR-0030 (terminal rendering): the msgid is `option {0} cannot be used more than once` (`libs/cli/src/aclida-cli-commands-root_command.adb`), rendered as a diagnostic (`error: option '--section' cannot be used more than once`) with spans on both occurrences.
* **`Repeatable`.** Each occurrence appends exactly its own values (no greedy
  capture beyond the per-occurrence arity); `Value_Count` is the total.
* **`Last_Wins`.** A later occurrence replaces **all** values of the earlier
  ones, whatever the arity (clap's self-override semantics); `Value_Count`
  is the value count of the last occurrence. *Amended 2026-09-29 (KI-017):*
  only the surviving occurrence is checked against the per-occurrence arity,
  as clap validates what remains after the override (`--x a --x b c` with
  arity exactly 2 binds `b c` without error). The values of a replaced
  occurrence are still converted and validated when bound, like clap's
  value parser that runs on every occurrence.

### 3. Occurrence counting rules

* **Inherited options.** An option given at the parent level and again
  after a subcommand (`app --x a sub --x b`) is **two occurrences of the
  same handle**: `Single` → usage error, `Repeatable` → `[a, b]`,
  `Last_Wins` → `b`. This departs from clap/picocli (one count per level)
  on purpose: Aclida registers one handle per declared option and the
  handler reads that handle; two values on it are the same ambiguity as a
  repeat on one level. `Conflict_Strategy` (FUNC-PARSE-005, ADR-0004) is
  unchanged: it arbitrates between *distinct* options sharing a name at
  several levels, not between occurrences of one option.
* **Binding by command level.** Each occurrence belongs to the command
  level where it appears (before the first subcommand word: the root;
  after `sub`: `sub`, …) and binds to the nearest declaration walking from
  that level up to the root. Two *distinct* same-named declarations at two
  levels are two handles with one occurrence each: no repeat error. (Until
  now every occurrence bound to the first registered handle, so a
  subcommand's own `--x` never received its value.) An occurrence with no
  declaration on that path — declared only on a deeper command, or declared
  on an ancestor with `Inheritable => False` — is an unknown option under
  FUNC-PARSE-007 (Strict: the existing unknown-option error; Permissive /
  Collector unchanged), so `Inheritable` now also governs parsing, not only
  help and completion.
* **Required options** of every command on the resolved path (root → leaf)
  are checked, as in clap and picocli.
* **Environment.** An environment variable is **not an occurrence**. Any
  command-line occurrence replaces the environment value entirely (the
  current `Value_Source = Unset` gate of the option-bound env binding, as in
  clap and picocli). The `:` multi-value decoding (FUNC-SHELL-002-H) applies
  when the policy is `Repeatable` or the arity maximum is > 1. Under
  `Single`/`Last_Wins` the decoded list (env or configuration provider) is
  checked as one occurrence; under `Repeatable` each element is one
  occurrence.
* **Flags.** Same default and root setting as options. A counting flag
  (`-vvv`, `Get_Flag_Count`) is declared `Occurrences => Repeatable`;
  `-vvv` is three occurrences. `--x` and `--no-x` are occurrences of the
  same flag: under `Single`, `--x --no-x` is a usage error; the POSIX
  alias-override idiom (`alias ls='ls --color'; ls --no-color`) is what
  `Last_Wins` is for (the last spelling decides the value).
  `Get_Flag_Count` counts the *effective positive* occurrences: under
  `Repeatable`, `--no-x` resets it to 0 (`-vv --no-verbose -v` → 1); under
  `Last_Wins` it is 1 or 0 depending on the last spelling.
* **Positional arguments** take no occurrence policy (out of scope).

### 4. Derived behaviour

* **Completion.** `Is_Repeatable` (the already-used filter, FUNC-SHELL-014)
  derives from the policy: an option is suggested again iff a further
  occurrence is legal (`Repeatable` or `Last_Wins`).
* **Help.** One placeholder form for every option whose values can be
  multiple, variadic or `Repeatable`: the inside-bracket ellipsis of
  FUNC-HELP-013/014 (`<PAGE…>`, ASCII `...` fallback). A `Repeatable`
  option or flag also gets a translatable "(repeatable)" note in its
  description column, which tells `--x a --x b` from `--x a b`; the IR
  carries both axes (`arity` per occurrence, `x-aclida-occurrences`).
  `Last_Wins` has no indicator. The option arity annotation combines
  presence and per-occurrence count: nothing for a non-required
  single-value option (no more "(optional)"), "(required)" /
  "(required, …values)" for a `Required` one, "(exactly {0} values)"-style
  texts for a non-required multi-value one (FUNC-HELP-005).
* **Command IR dump.** Each option/flag object carries
  `"x-aclida-occurrences": "repeatable" | "last-wins"`, emitted only for a
  non-`Single` effective policy (same emit-when-non-default convention as
  the other `x-aclida-*` facets), so the docgen renderers can document it.

### Positive Consequences

* Silent data loss on repeated options becomes an explicit, translatable
  usage error.
* "Repeatable, one value each" is expressible and no longer greedy
  (`--no-section EXAMPLES AUTHORS` leaves `AUTHORS` as an operand).
* `aclida-doc` drops its `Last_Image` helper and `Arity.Optional`
  workarounds (ADR-0028, point 5 amended).
* Completion, env decoding, help and the IR derive from one declared
  property instead of guessing from the arity.

### Negative Consequences

* Breaking: option factories default to `Exactly (1)`, an option arity with
  minimum 0 is rejected, and a repeated option or flag now fails unless it
  opts into `Repeatable`/`Last_Wins` (or the root default is changed).
  Counting flags must opt in (`showcase_app --debug`).
* The parse tree must record occurrence boundaries: a variadic occurrence
  currently becomes one `Node_Option` per value, indistinguishable from
  several occurrences.
* Inherited options behave more strictly than in clap/picocli.

## Pros and Cons of the Options

### A. Validate the conflated arity for options

* Good, because it is a small change (extend Step 7.6).
* Bad, because repeatable options stay greedy (symptom 2 remains).
* Bad, because completion and env keep guessing from the arity.

### B. Arity per occurrence + policy, `Single` by default

* Good, because it separates the axes like clap (`num_args` vs
  `ArgAction`) and picocli (`arity` vs collections).
* Good, because the default is safe and each relaxation is explicit, per
  option or at the root.
* Bad, because it breaks existing declarations (acceptable: unpublished).

### C. Arity per occurrence + `Last_Wins` by default

* Good, because it is lenient and matches cobra/pflag and click.
* Bad, because it keeps silent value loss as the default behaviour, the
  defect KI-003 reports.

## Links

* Fixes KI-003 (`docs/known-issues.md`), roadmap `OPTION-OCCURRENCE-POLICY`.
* Amends [ADR-0028](0028-docgen-dogfooding-cli-dependency.md) (point 5,
  "Accepted surface deltas").
* Partially superseded by
  [ADR-0030](0030-diagnostic-value-and-rendering.md) (§2 error-message
  wording) and [ADR-0031](0031-option-arity-surface.md) (§1 optional values
  and minimum-0 arity, no declarable delimiter).
* Relates to [ADR-0004](0004-local-priority-conflict-resolution.md)
  (conflict strategy, unchanged) and
  [ADR-0027](0027-i18n-framework-agnostic-translation-seam.md) (i18n seam).
