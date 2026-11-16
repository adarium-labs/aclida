# Option Value Surface: Option_Arity, Optional Values, Delimiters, Default Hints

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-10-01; amended 2026-10-02 (ergonomics)
* Supersedes: ADR-0029 (§1 optional values and minimum-0 arity, no declarable delimiter)
* Amends: ADR-0028 (point 5)
* Amended by: ADR-0043 (D16, § 2 of this ADR): an optional-value option may declare no implicit value

## Context and Problem Statement

ADR-0029 made an option's arity count the values of **one occurrence**,
with a minimum of at least 1. Four gaps remain on the option value surface
(`docs/improvement-backlog.md`):

1. **KI-008.** Options and positional arguments share `Aclida.CLI.Arity.Arity`.
   An option declared with `Arity.Optional` (minimum 0) compiles and only
   fails at elaboration, through the factory precondition (FUNC-PARSE-024).
   A migration that misses a call site is found at run time.
2. **KI-015, optional value.** `--color` / `--color=always` cannot be
   declared. ADR-0029 left it out of scope, because a minimum of 0 is
   illegal on an option.
3. **KI-015, delimiters.** FUNC-PARSE-015 promises delimiter-separated
   values, but nothing implements them for options:
   * the split helpers of `Aclida.CLI.Arity` (`Split_By_Char`,
     `Split_By_Delimiter`) and `Lexer.Split_Value` have no caller outside
     their tests;
   * `Set_List_Delimiter` (FUNC-PARSE-023) is display-only, so applications
     split by hand (`aclida-doc --no-section`, `Split_On_Comma`);
   * the pivot already carries `x-aclida-delimiter` /
     `x-aclida-delimiter-alternatives`, but no Aclida option produces them.
4. **KI-012.** Some defaults are computed at run time and cannot be stated
   as a value. One example is `aclida-doc --source`, whose default is
   `"<title> <version>"` read from the dump. Such options hard-code the
   default in their description, next to texts the help already prints
   (requirement, bounds, defaults).

A fifth point comes from the KI-036 decision of 2026-09-29: an explicit
empty value (`git_like_app commit -m ""`) is rejected as a missing value.
* The cause is `Tokenize_Args_Leveled` (`aclida-cli-parsing-lexer.adb`),
  which drops every empty argv element before `--`.
* `--name=` already reaches the binder as `""`, but `AST.Make_Option`
  records it with `Has_Value => False`.

How should the option value surface express these five points, so that the
command line, help, man, Markdown, the Command IR and completion all derive
from one declaration?

## Decision Drivers

* **Compile-time errors over elaboration errors.** A positional-only arity
  on an option should not compile (KI-008).
* **No greedy ambiguity.** For an optional value, it must never be unclear
  whether the next word is a value or an operand.
* **One declaration, every surface.** Help, man, Markdown, IR, completion
  and the environment derive from the declaration. Nothing is hand-written
  in a description.
* **Pivot alignment.** Reuse the existing `x-aclida-delimiter` /
  `-alternatives` keys and the standard OpenCLI fields before adding
  `x-aclida-*` keys (ADR-0023).
* **Minimal API.** No duplicated constructors and no new arity record.

## Reference Behaviour

Paths are relative to `existing/frameworks/`.

**clap 4.**

* *Arity type.*
  * A single `ValueRange` serves options and positionals
    (`clap/clap_builder/src/builder/range.rs:3-30`).
  * Whether an argument is positional is decided at run time, by the
    absence of a short or long name
    (`clap/clap_builder/src/builder/arg.rs:4359-4361`).
  * Nothing rejects `num_args(0)` on a `Set` option: `max_num_args` of
    `Set` is `0..`
    (`clap/clap_builder/src/builder/action.rs:375-387`,
    `clap/clap_builder/src/builder/debug_asserts.rs:691-698`).
* *Optional value.* Declared with `num_args(0..=1)`,
  `require_equals(true)` and `default_missing_value` (`arg.rs:1903-1935`).
  * With `require_equals`, a bare `--color` reacts at once with zero values,
    and the next word is not consumed
    (`clap/clap_builder/src/parser/parser.rs:1027-1046`;
    `clap/tests/builder/opts.rs:40-55`).
  * Without `require_equals`, the parser is greedy (`parser.rs:1067-1072`).
  * The missing-value default is substituted in `react`
    (`parser.rs:1157-1168`), and its source is still the command line
    (`clap/tests/builder/default_missing_vals.rs:30-53`).
  * `--color=` stores `""` (`default_missing_vals.rs:82-104`).
  * Help renders `--color[=<WHEN>]` (`arg.rs:4603-4628`,
    `clap/tests/builder/help.rs:232-233`).
* *Delimiters.* `value_delimiter` takes one `char` (`arg.rs:1682-1685`).
  * The split is plain, with no escaping (`parser.rs:1170-1189`).
  * `num_args` counts the tokens *before* splitting (`parser.rs:1153-1155`).
  * Environment values are split too (`parser.rs:1406-1430`).
  * Help does not show the delimiter (`clap/tests/builder/help.rs:2139-2163`).
  * Completion completes the part after the last delimiter
    (`clap/clap_complete/src/engine/complete.rs:337-338`, `:416-425`).
* *Default hint.* There is none. `[default: …]` is printed only from bound
  values (`clap/clap_builder/src/output/help_template.rs:787-809`). The
  workaround is `hide_default_value` plus free text (`arg.rs:2590-2600`).
* *Empty value.* `--config ""`, `--config=` and `-c=` all store `""`
  (`clap/tests/builder/empty_values.rs:7-28`). Rejecting `""` is the job of
  the value parser (`NonEmptyStringValueParser`).

**picocli.**

* *Arity type.*
  * One `Range` class serves options and positionals
    (`picocli/src/main/java/picocli/CommandLine.java:5701-5759`).
  * The check that rejected arity 0 on a non-boolean option is commented out
    (`CommandLine.java:10035-10038`, issue #511).
* *Optional value.* Declared with `arity = "0..1"` and `fallbackValue`
  (`CommandLine.java:4095-4115`).
  * It is **greedy**: the next word is consumed unless it is `--`, an option
    or a subcommand (`CommandLine.java:14286-14295`).
  * The documentation warns about this and recommends `--`
    (`picocli/docs/index.adoc:2601-2644`).
  * Help renders `--color[=<when>]` (`CommandLine.java:16959-16961`).
* *Delimiters.* `split` is a regex, so alternatives (`[,;]`) are possible
  (`CommandLine.java:3970-3982`).
  * It is allowed on multi-value fields only.
  * Quotes are respected (`CommandLine.java:9318-9365`).
  * Arity counts raw arguments unless `limitSplit` is set
    (`CommandLine.java:14708-14710`).
  * The synopsis shows `PARAM[,PARAM...]` (`CommandLine.java:16913-16951`).
* *Default hint.* There is none. The provider, `defaultValue` and the
  displayed string are one value (`CommandLine.java:9140-9172`).
* *Empty value.* `--owner=` and a standalone `""` are values
  (`picocli/src/test/java/picocli/CommandLineTest.java:1239-1244`,
  `:2575-2581`).

**Others.**

* pflag `NoOptDefVal` is attached-only, as in getopt: `--flag=arg` takes the
  value, and a bare `--flag` gets `NoOptDefVal`
  (`~/go/pkg/mod/github.com/spf13/pflag@v1.0.9/flag.go:1012-1021`).
* click `show_default="text"` is a display-only default
  (`click/src/click/core.py:2647-2651`, `:3064-3076`).
* commander.js `.default(value, description)` takes a separate display text
  (`commander.js/lib/option.js:47-50`).

## Considered Options

**Option arity.**

* **A1. Derived type `Option_Arity is new Arity` with a predicate; the three
  positional-only constructors are declared after the derivation, so they
  are not inherited** (KI-008 decision; abstract overrides until the
  ergonomics follow-up below).
* A2. A second record type `Option_Arity` with its own constructors. Every
  operation is duplicated.
* A3. Keep one type and the factory precondition. The error stays at run
  time.

**Optional value.**

* **B1. A dedicated factory `Create_Optional_Value_Option` with a mandatory
  `Implicit_Value` / `Implicit_Values`; only the attached form carries a
  value.**
* B2. A fourth `Create_Option` overload with `Implicit_Value`.
* B3. A Boolean `Value_Optional` with no implicit value; the handler asks
  whether a value was given.
* B4. Optional value with greedy capture of the next word (picocli).

**Delimiters.**

* **C1. `Delimiters`, a set of characters (`Delimiter_Set`, a string
  literal type): the first is canonical, the others are alternatives.**
* C2. One `Delimiter_Spec` character (clap); the pivot's alternatives go.
* C3. Like C1, but the environment value is split on the delimiters instead
  of `:`.

**Display-only default.**

* **D1. `Default_Hint` (`Hint_Text`, a string literal type) on the
  overloads without `Default`.**
* D2. Free text in the description (status quo, the clap / picocli
  workaround).

## Decision Outcome

Chosen: **A1, B1, C1 and D1**. An explicit empty value counts as a value
(KI-036).

### 1. `Option_Arity`

The type is declared in `Aclida.CLI.Arity`, after the constructors **and**
the queries, so that it inherits them. The three positional-only
constructors are declared **after** the derivation: an untagged derived type
only inherits the primitives declared before it, so `Option_Arity` has no
`Optional`, `Any_Count` or `At_Most`:

```ada
function Exactly (N : Positive) return Arity;   --  inherited
function One_Plus return Arity;                 --  inherited
...                                             --  queries, inherited

type Option_Arity is new Arity
  with Dynamic_Predicate => Minimum_Required (Arity (Option_Arity)) >= 1;

function Optional return Arity;                 --  positional-only
function Any_Count return Arity;                --  positional-only
function At_Most (N : Natural) return Arity;    --  positional-only
```

* **Every other primitive is inherited**, with no duplicated body:
  `Exactly`, `At_Least`, `In_Range`, `Required`, `One_Plus`,
  `Validate_Arity`, `Describe_Arity`, `Minimum_Required`, `Maximum_Allowed`,
  and the rest.
  * Because the type is declared in the same package, `Arity.Exactly (2)`
    resolves on the expected type. Callers keep writing what they write
    today.
  * Cost: a query applied directly to a constructor call, such as
    `Minimum_Required (Exactly (2))`, becomes ambiguous between the two
    types and needs a qualification (`Arity'(Exactly (2))`). This affects
    29 test sites; no library code does it.
* **Misuse.**
  * `Arity.Optional`, `Arity.Any_Count` and `Arity.At_Most (n)` passed where
    an `Option_Arity` is expected are compile errors. GNAT reports
    `expected type "Option_Arity"` / `found type "Arity"`, which names the
    actual mismatch (the earlier abstract overrides gave "found type
    Option_Arity", which read as a contradiction).
  * Hand-written aggregates and `In_Range (0, n)` are caught by the
    predicate, which GNATprove can discharge later.
* **Factories.** All option factories take
  `Arity_In : Option_Arity := Single_Value_Arity`, where
  `Single_Value_Arity : constant Option_Arity := Exactly (1)`.
  * Positional factories and environment entities keep `Arity.Arity`.
  * Storage stays `Arity.Arity` (`Argument_Arity`) through a view
    conversion, so `Set_Arity`, `Get_Arity` and everything downstream are
    unchanged.
  * The `Minimum_Required (Arity_In) >= 1` clause disappears from the 18
    `Create_Option` preconditions; the type carries it.
  * The legacy `Command.Options.Make_Multi_Option` takes an `Option_Arity`.
* **No default initialisation.** No object of type `Option_Arity` is ever
  default-initialised: the discriminant default of `Arity` is `Zero_Or_One`,
  which would fail the predicate.

### 2. Optional-value options

Each typed generic gets a new factory (strings, integers, floats,
fixed-point, modular, enumerations; Booleans have flags):

```ada
function Create_Optional_Value_Option
  (Long_Name      : String_Type;
   Short_Name     : Character_Type := NUL;
   Description    : String_Type := Empty_String;
   Arity_In       : Option_Arity := Single_Value_Arity;
   Delimiters     : Delimiter_Set := No_Delimiters;
   Implicit_Value : T;
   ...  --  Required, Occurrences, Inheritable, Env_Name, … as Create_Option
   Default_Hint   : Hint_Text := No_Hint   --  always the last parameter
   ) return Argument_Access;
```

There are four overloads:
* `Implicit_Value : T`, with no default or with `Default : T`;
* `Implicit_Values : Value_Vector`, with no default or with
  `Defaults : Value_Vector`.

* **Only the attached form carries a value.**
  * Long form: `--color=never` and `--color=` carry a value.
  * Short form: `-cnever` and `-c=never` carry a value. As in getopt, a
    short option with an optional value takes the rest of its cluster as
    the value.
  * A bare `--color` / `-c` is an occurrence **without** a value. The
    implicit value(s) are bound, with the command line as source (as in
    clap).
  * The next word is never consumed: in `--color never`, `never` is an
    operand.
* **Several values come only from delimiters.** The attached value is split
  on the declared `Delimiters`, and the values after splitting count toward
  `Arity_In`.
  * Precondition: `Maximum_Allowed (Arity_In) > 1` requires a non-empty
    `Delimiters`. Without one, an attached word cannot carry a second value.
  * A bare occurrence binds the implicit value(s), if any, so the occurrence
    carries no value when none is declared (ADR-0043 D16a); the `Option_Arity`
    minimum applies to the attached and the implicit values.
  * The implicit values must themselves satisfy `Arity_In` (precondition).
  * Several occurrences combine through `Occurrences => Repeatable`
    (ADR-0029); nothing new is needed.
* **Defaults.** `Default` / `Defaults` (option absent) and the implicit
  values (option bare) are independent. For example, `--color`,
  `--color=never` and an absent option give `Always`, `Never` and `Auto`.
* **Environment.** An environment value is a value and is never "bare". The
  implicit values apply to the command line only.
* **Help.** The placeholder is bracketed after an equals sign:
  `-c, --color[=<WHEN>]`.
  * Repeatable and variadic options keep the inside-bracket ellipsis of
    FUNC-HELP-013/014.
  * The implicit value is not printed (as in clap and picocli). The
    description says what the bare option means.
* **IR.** The value holder (`arguments[0]`) carries:
  * the standard OpenCLI `"required": false` (hard-coded `true` today);
  * `"x-aclida-implicit-value"`, present whenever an implicit value is declared, even `""` (ADR-0043 D16d), a string with the same convention as
    `x-aclida-default`.
  * Its `arity` stays per occurrence, with a minimum ≥ 1.
* **Completion.** A bare optional-value option is complete. Values are
  offered only after `--color=`.
* **Amended by ADR-0043 (D16).** An optional-value option may declare no implicit
  value (`Implicit_Values => No_Implicit_Values`). Its bare occurrence then binds
  nothing, satisfies `Required`, and is exempt from the arity check. The option
  stays optional: `--opt next` leaves `next` as an operand. Overloads C and D
  accept the empty list; A and B keep their single mandatory implicit value.

### 3. Declarable delimiters

`Create_Option` and `Create_Optional_Value_Option` take
`Delimiters : Delimiter_Set := No_Delimiters`. `Delimiter_Set` has a
`String_Literal` aspect, so `Delimiters => ",;"` needs no conversion;
runtime text goes through `Args.Delimiters (S)`.

* **Canonical and alternatives.** The **first** character is canonical: it
  is shown in help and emitted as `x-aclida-delimiter`. The others are
  accepted alternatives (`x-aclida-delimiter-alternatives`), as in the pivot
  showcase `--tag` (`,` plus `;` and `:`).
* **Precondition.** A non-empty `Delimiters` requires
  `Maximum_Allowed (Arity_In) > 1`. Splitting a single-value occurrence could
  only fail the arity; picocli rejects the same case.
* **Words per occurrence (`Word_Capture`).** A delimited option takes
  `Word_Capture : Word_Capture_Mode := One_Word`, with
  `type Word_Capture_Mode is (One_Word, Variadic)` declared in
  `Aclida.CLI.Arity`.
  * `One_Word` (default): an occurrence consumes **exactly one word**,
    either attached or separate. The delimiters replace greedy capture:
    `--no-section A,B C` gives `[A, B]`, and `C` is an operand (the
    non-greedy repeatable of ADR-0029 §1 is kept). The FUNC-PARSE-023 hint
    "use `--no-section A,B`" applies.
  * `Variadic` (opt-in): the occurrence captures words greedily, as an
    undelimited option with a maximum > 1 does, and each word is split.
    `--tag a,b c` gives `[a, b, c]`. The capture stops when the values
    after splitting reach the arity maximum.
  * Precondition: `Variadic` requires a non-empty `Delimiters`. Without
    delimiters, a maximum > 1 is already variadic (ADR-0029).
    `Create_Optional_Value_Option` has no `Word_Capture`: its value is
    always the single attached word.
  * IR: `"x-aclida-word-capture": "variadic"` on the value holder, emitted
    only for the non-default mode. Help placeholders are unchanged: values
    can be multiple in both modes, so both keep the inside-bracket ellipsis
    (FUNC-HELP-013/014), and the delimiter annotation names the separators.
* **Splitting.** Each value word of an occurrence (attached or separate) is
  split on every declared character.
  * There is no escaping or quoting (as in clap).
  * Empty fields are kept: `a,,b` gives `a`, `""`, `b`, consistent with
    KI-036.
  * The values after splitting count toward the per-occurrence arity
    (ADR-0029 §1, FUNC-PARSE-015). clap counts before splitting; Aclida
    keeps its earlier decision.
  * Splitting is wired into option binding through the existing
    `Aclida.CLI.Arity.Split_By_Char`. The unused `Lexer.Split_Value` is
    removed.
* **Environment.** The `:` multi-value decoding (FUNC-SHELL-002-H) runs
  first, since a delimited option always has a maximum > 1. Each element is
  then split on the delimiters like a command-line word. For example,
  `TAGS=a,b:c` gives the occurrences `[a, b]` and `[c]`, which under
  `Repeatable` are the values `[a, b, c]`.
* **`Set_List_Delimiter` is removed.** The FUNC-PARSE-023 surplus hint
  ("use `--x a,b`") is derived from the canonical declared delimiter.
  `aclida-doc --no-section` declares `Delimiters => ","` and drops
  `Split_On_Comma`.
* **Help, man and Markdown.** The placeholder is unchanged. A translatable
  annotation lists the accepted characters, worded as in the pivot
  workbench: `values separated by {0}`, where `{0}` holds the quoted
  characters (for example `',' or ';'`).
* **Completion.** In the word being completed, the part up to the last
  declared delimiter is kept as a prefix. Candidates are filtered on the
  remainder and emitted with the prefix, as in clap. `--tag a,b<TAB>` and
  `--tag=a,b<TAB>` behave alike.
* **Positional arguments** do not declare delimiters (out of scope). The
  pivot key stays legal on them.

### 4. `Default_Hint`

The overloads **without** `Default` / `Defaults` take
`Default_Hint : Hint_Text := No_Hint`, always as the last parameter.
`Hint_Text` has a `String_Literal` aspect (`Default_Hint => "<title>"`);
runtime text goes through `Args.Hint (S)`. These are `Create_Option`,
`Create_Optional_Value_Option`, and the no-default overloads of the
Booleans and environment entities where they exist.

* **Display text only.** No value is bound: the option stays absent for the
  handler, and its `Value_Source` is `Unset`.
* **Exclusive with `Default`.** The overloads that take a default do not
  take a hint, so the two are mutually exclusive at compile time.
* **Rendering.** It is rendered exactly like a default, for example
  `[default: <title> <version>]`, in help, man and Markdown. The text is the
  application's own and is not translated by the framework, like the
  description.
* **Precondition.** `Required => True` with a non-empty `Default_Hint` is
  rejected, the same rule as for `Default` (FUNC-PARSE-026).
* **IR.** `"x-aclida-default-hint"` is a string, emitted only when non-empty
  and never alongside `x-aclida-default`. The docgen JSON reader and the
  pivot renderers treat it like `x-aclida-default` for display.

### 5. Explicit empty values (KI-036)

* **An empty argv element is a token** wherever a value is expected.
  * `-m ""` and `--name ""` bind `""`, which counts as one value.
  * `--name=` and `-m=` keep doing so.
  * A `""` operand also counts as a positional value (as in clap and
    picocli).
* `AST.Make_Option` sets `Has_Value` from the presence of a value token, not
  from its length.
* **Conversion decides validity.** `""` is a valid string and a conversion
  error for an integer, as with clap's value parsers. Applications that want
  a non-empty string add a validator.
* **The environment is unchanged.** An empty variable still follows
  FUNC-SHELL-002-F (`Allow_Empty_Env`).

### Ergonomics (2026-10-02)

A follow-up after the first users of the surface:

* **Compile error.** The abstract overrides of `Optional`, `Any_Count` and
  `At_Most` are replaced by declaration order (§1). The error now says
  `found type "Arity"`.
* **Re-exports.** `Aclida.CLI.Arguments` re-exports the option arity
  constructors `Exactly`, `At_Least`, `In_Range` and `One_Plus` (returning
  `Option_Arity`), like `Variadic` and the occurrence policies:
  `Arity_In => Args.One_Plus` needs no `with Aclida.CLI.Arity`.
* **Literal types.** `Delimiter_Set` and `Hint_Text` (in
  `Aclida.CLI.Arguments`) are private records holding a `String_Type`, with a
  `String_Literal` aspect. Storage is unbounded and every operation is
  total, so the factories cannot raise on caller data. A distinct type for
  the hint also removes the Strings-only exception: with `T = String_Type`,
  a last `Default_Hint : String_Type` made the hint overload a homograph of
  the `Default` overload. `Default_Hint` is now the last parameter in every
  generic. The accessors are `Hint_String` and `Delimiter_String`, not
  `To_String_Type`: an overload on a literal-capable type would make every
  `To_String_Type ("...")` ambiguous.
* **Precondition messages.** Each factory precondition clause reads
  `(C or else raise Ada.Assertions.Assertion_Error with "<Factory>: <rule>
  (<fix>)")`, and so does the `Has_Consistent_Value_Surface` clause of
  `Root_Command.Add_Option`. GNATprove treats the raise as a failed
  precondition, so callers still have to prove `C`; at run time the message
  names the rule and the fix.

### Positive Consequences

* A positional-only arity on an option is a compile error. Migration is
  mechanical: no example passes an option arity, and about 28 test call
  sites do.
* `--color[=WHEN]` is expressible without picocli's greedy ambiguity.
* FUNC-PARSE-015 is wired. Delimiters, their help annotation, completion
  and the IR derive from one declaration, and `aclida-doc` loses its
  hand-written splitting.
* `aclida-doc` descriptions keep only the meaning of each option (KI-012);
  the framework renders the rest.

### Negative Consequences

* Breaking: `Set_List_Delimiter` is gone, and option factories change the
  type of their arity parameter. Acceptable, since the framework is
  unpublished.
* Each typed generic gets four more factory overloads.
* Counting values after splitting differs from clap, which counts words.
  This is documented and was already decided in ADR-0029.

## Pros and Cons of the Options

### A1. Derived `Option_Arity`

* Good, because the misuse is a compile error and nothing is duplicated.
* Bad, because some misuses (aggregates, `In_Range (0, n)`) are still caught
  only at run time, by the predicate (provable later).

### A2. Separate record type

* Bad, because every constructor and query is duplicated, and conversions
  appear wherever arities meet (help, IR, validation).

### B1. Dedicated factory, attached form only

* Good, because it is unambiguous (getopt, pflag, clap with
  `require_equals`), and the typed implicit value cannot be forgotten.
* Bad, because it adds four overloads per generic.

### B3. Boolean without implicit value

* Bad, because the handler must interpret an occurrence without a value,
  and that value is untyped.

### B4. Greedy optional value

* Bad, because `--color never` would depend on whether `never` is a valid
  value: the ambiguity picocli documents.

### C1. Character set

* Good, because it matches the pivot's `delimiter` and `alternatives`, with
  no regex dependency.

### C2. Single character

* Bad, because it drops the pivot's alternatives.

### C3. Environment split on the delimiters

* Good, because `:` no longer collides with a declared `:`.
* Bad, because the environment would decode differently depending on the
  declaration. ADR-0029 fixed `:` as the occurrence separator of every
  multi-value environment variable.

### D2. Default in the description

* Bad, because it is duplicated by hand, cannot be translated as structure,
  and is invisible to the IR (KI-012).

## Links

* Fixes KI-008, KI-012, KI-015 and the empty-value point of KI-036
  (`docs/improvement-backlog.md`).
* Builds on [ADR-0029](0029-option-occurrence-policy.md) (per-occurrence
  arity, split values counted) and supersedes its §1 on optional values,
  the minimum-0 arity precondition and the absence of a declarable
  delimiter (§1–3 here).
* Amends [ADR-0028](0028-docgen-dogfooding-cli-dependency.md) (point 5,
  "Accepted surface deltas").
* Pivot keys: [ADR-0023](0023-pivot-first-command-ir-export.md)
  (`x-aclida-*` namespace).
