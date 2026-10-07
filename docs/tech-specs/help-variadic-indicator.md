# Technical Specification: Variadic Positional Argument Ellipsis Indicator

**Roadmap ID:** HELP-VARIADIC-INDICATOR
**Requirements:** FUNC-HELP-013, FUNC-HELP-014
**Date:** 2026-05-20
**Status:** Implemented (roadmap HELP-VARIADIC-INDICATOR done)

## 1. Overview

Variadic positional arguments must be visually distinguished from single-value
positionals in help output. The framework already supports variadic positionals
in the parser and renders an ellipsis suffix, but the *form* of that suffix is
not aligned with the requirements:

| Aspect | Current (today) | Required (FUNC-HELP-013/014) |
|---|---|---|
| Token shape | `<name>...` / `[name]...` (suffix outside brackets) | `<name…>` / `[name…]` (suffix inside brackets, self-contained) |
| Character | ASCII `...` always | Unicode U+2026 (`…`) when supported; ASCII `...` fallback |
| Locations | Usage line and Arguments-table left column | Same (no change in scope) |

This tech spec describes the minimal, well-scoped change to
`Aclida.CLI.Help.Builder` that brings help output into compliance with
FUNC-HELP-013 and FUNC-HELP-014, plus a single shared ellipsis constant that
follows the precedent already established in `Aclida.Reflow.Default_Ellipsis`.

**Architectural goal:** keep the variadic indicator a *single source of truth*
inside the help-builder module. Both the usage-line construction (around
`aclida-cli-help-builder.adb:564`) and the Arguments-table left column
(around `aclida-cli-help-builder.adb:405`) already call
`Build_Positional_Placeholder`; modifying that one helper updates both call
sites atomically.

## 2. Affected Packages

### Modified (in place)

| Unit | Disposition |
|---|---|
| `Aclida.CLI.Help.Builder` (`aclida-cli-help-builder.{ads,adb}`) | `Build_Positional_Placeholder` is rewritten to emit the ellipsis **inside** the bracket token and to use the new shared `Variadic_Ellipsis` constant. A new private constant `Variadic_Ellipsis : constant String_Type` is added at package-body scope. No new public API is exposed. |

### Unchanged

| Unit | Why |
|---|---|
| `Aclida.CLI.Arguments` | `Is_Variadic` predicate already exists and is correct. |
| `Aclida.CLI.Help.Renderer` | Renders the left column verbatim; no change needed. |
| `Aclida.CLI.Commands.Root_Command` | Usage-line and Arguments-table construction go through the builder; no direct change. |
| `Aclida.Reflow` | We do **not** add a runtime dependency on `aclida_reflow` from `aclida_cli` for a single 3-codepoint constant (see §6 below). |

### Tests Updated

| Suite | Changes |
|---|---|
| `aclida_help_pipeline_tests.adb` (lines 899–953 and any other variadic-related assertions) | Replace ASCII expectations of the form `"<sources>..."` with the new token shape. Use UTF-8-safe comparisons; see §4.5 and §7. |

## 3. Type Design

No new types. Two new private values inside `aclida-cli-help-builder.adb`:

```text
Variadic_Ellipsis : constant String_Type :=
  Get_Value_Or (Decode_UTF_8 (<UTF-8 bytes E2 80 A6>), To_String_Type ("..."));
```

* `Decode_UTF_8` returns a `Result_Type` (per `String_Types`); `Get_Value_Or`
  falls back to the ASCII string `"..."` when the active anystrings backend
  cannot represent U+2026. This mirrors `Aclida.Reflow.Default_Ellipsis`
  verbatim (`libs/reflow/src/aclida-reflow.ads:284-287`).
* The constant is **package-body local** and `constant`, so it incurs no
  elaboration cost beyond the existing `Empty_String` pattern already used in
  the help-builder body.
* Rationale for duplicating rather than `with`-ing `Aclida.Reflow`:
  `aclida_cli` does not currently depend on `aclida_reflow`; adding that
  dependency for one 3-byte literal would invert the planned crate-layering
  (terminal companion crates depend on `aclida_cli`, not the reverse — see
  README "Packages" table and `existing/frameworks-analysis/00_ARCHITECTURE_NOTE.md`).
  The pattern itself is trivially small and self-contained.

## 4. Interface Design

### 4.1 `Build_Positional_Placeholder` — new behaviour

Function signature is unchanged:

```text
function Build_Positional_Placeholder
  (Arg : Args.Argument_Access) return String_Type;
```

New behaviour (replaces the current body at `aclida-cli-help-builder.adb:146-156`):

| `Is_Required` | `Is_Variadic` | Output |
|---|---|---|
| True  | False | `<name>` |
| False | False | `[name]` |
| True  | True  | `<name…>` (or `<name...>` fallback) |
| False | True  | `[name…]` (or `[name...]` fallback) |

Construction logic (descriptive):

1. Compute `Name : String := To_Latin_1 (Args.Get_Name (Arg));`
2. Choose opening/closing bracket pair `(Open, Close)` based on
   `Is_Required`: `("<", ">")` if required, `("[", "]")` if optional.
3. Compute `Suffix : String_Type := (if Is_Variadic (Arg) then
   Variadic_Ellipsis else Empty_String);`
4. Return `To_String_Type (Open) & To_String_Type (Name) & Suffix &
   To_String_Type (Close)`.

The ellipsis sits **between** the name and the closing bracket, producing a
self-contained token. Concatenation uses the `String_Types."&"` operator, so
no raw `String` concatenation crosses the UTF-8/Latin-1 boundary — only the
fixed bracket characters (which are ASCII) and the `Name` (which is the
argument name, already Latin-1 by project convention) are converted via
`To_String_Type`.

### 4.2 Call-site impact

`Build_Positional_Placeholder` is called at two locations today:

* Arguments-table left column: `aclida-cli-help-builder.adb:405`
* Usage-line construction: `aclida-cli-help-builder.adb:564`

Both call sites consume the returned `String_Type` directly. The usage-line
site converts to `String` via `To_Latin_1` for the local `Buf` accumulator.
That conversion **may lose information** when the active backend selected the
U+2026 path: under a UTF-8-capable backend, `To_Latin_1` will either escape
the byte sequence or raise a backend-specific error.

**Decision:** the usage-line accumulator must be migrated to concatenate
`String_Type` values directly, not `String`. This is a localised change
inside the `Section_Usage` branch around lines 540-577. Rationale:

* `String_Type` is the project-mandated string carrier (per `ada-conventions`
  skill and `.opencode/ada-style-guide.md`).
* The existing `Buf` accumulator is an implementation detail of one branch;
  converting it does not affect any public API.
* Without this change, FUNC-HELP-013's Unicode requirement is unimplementable
  on a UTF-8 backend.

Concretely: replace `Buf : String (1 .. N)` + `P : Natural` with a
`String_Type` accumulator (use `Empty_String` + `&` or an
`Aclida.Containers.String_Vectors`-style scratch buffer — pick whichever
matches the surrounding builder style; both are already in use elsewhere in
the same body). The final `Content` payload is already `String_Type`, so the
boundary moves outward by one local variable.

### 4.3 Public API stability

No public `.ads` change. `Build_Positional_Placeholder` is body-local;
`Generate_Help` continues to return `String_Type` of the same shape (only the
characters within the variadic placeholder change).

## 5. SPARK Strategy

`Aclida.CLI.Help.Builder` is currently outside the SPARK Gold core (ADR-0003
designates the lexer and parsing core as SPARK; the help pipeline runs in full
Ada). This tech spec does not change SPARK status:

* The new private constant is a pure elaboration-time value built from two
  pure `String_Types` calls; no runtime state.
* `Build_Positional_Placeholder` remains a referentially transparent
  function over `(Is_Required, Is_Variadic, Get_Name)`.
* No new pre/post-conditions are introduced; no new exceptions can leak.

If `Aclida.CLI.Help.Builder` is promoted to SPARK in a future phase, the
constant initialiser may need to move from elaboration to a function call
(SPARK restricts complex elaboration expressions); this is a known forward
path, not blocking.

## 6. Dependencies

No new crate dependencies. The change relies only on already-available
operations in the `anystrings` library that `aclida_cli` already depends on:

* `String_Types.Decode_UTF_8 : String -> Result_Type (String_Type)`
* `String_Types.Get_Value_Or : (Result_Type, String_Type) -> String_Type`
* `String_Types.To_String_Type : String -> String_Type`
* `String_Types."&"`

All four are used today inside `libs/reflow/src/aclida-reflow.ads:284-287`;
their availability in the same anystrings backend selected by `aclida_cli`
is therefore established by precedent.

## 7. Error Handling

No new error paths. The Result-pattern is preserved:

* `Decode_UTF_8` may return a failure variant on a backend that cannot encode
  U+2026 (e.g. a Latin-1-only backend). `Get_Value_Or` collapses that to the
  ASCII fallback `"..."`; the caller sees only a successful `String_Type`.
* `Build_Positional_Placeholder` therefore cannot fail; it has no `Result`
  wrapper today and will not gain one.
* No exceptions are raised by the new logic; the function remains
  exception-free in the library-code sense (`ada-conventions` skill rule
  "no exceptions in library code").

## 8. Risks and Open Questions

### Risk R1 — Backend cannot select Unicode path

The fallback to `"..."` is correct in principle, but in practice the
project's current anystrings backend may always succeed in encoding U+2026
(both major backends — UXString and Unbounded_Wide_Wide_String — support the
full BMP). That means the fallback branch may never execute under default
build configurations and would not be exercised by CI. Mitigation:

* Tests SHOULD assert on the **observable bytes** of the variadic token via
  `To_Latin_1` *only* when the backend is known Latin-1; otherwise compare
  using `String_Types` equality against the same `Get_Value_Or` expression.
* Add at least one test that constructs the expected `String_Type` using the
  same `Decode_UTF_8 / Get_Value_Or` recipe and compares via `=` rather than
  via `To_Latin_1`. This makes the assertion correct on every backend.

### Risk R2 — `To_Latin_1` lossy conversion in tests

Existing tests at `aclida_help_pipeline_tests.adb:892`, `:903`, etc. use
`To_Latin_1` on the whole `Generate_Help` output and then `Index` / `Contains`
on raw `String`. Under a UTF-8 backend, `To_Latin_1` of a string containing
U+2026 will either:

* substitute the three bytes `0xE2 0x80 0xA6` (most likely on Unbounded
  backends) — pattern-matching `"<sources" & Character'Val(16#E2#) & ...`
  works; OR
* substitute `?` for non-Latin-1 code points (some backends) — assertion
  fails.

**Decision for Phase 4 test changes:** the variadic-token assertions move
from raw-`String` `Contains` to a `String_Type` comparison built from
`Build_Expected_Token (Name, Variadic => True, Required => True)`, where
`Build_Expected_Token` is a test helper that reproduces the same
`Get_Value_Or (Decode_UTF_8 …, To_String_Type ("..."))` recipe. The
non-variadic assertions (e.g. `"<input>"`, `"[workers]"`) remain on
`To_Latin_1` because they contain only ASCII.

### Risk R3 — Hidden internal use of `Build_Positional_Placeholder`

Verified: the only two call sites are the Arguments-table builder and the
usage-line builder (`aclida-cli-help-builder.adb:405` and `:564`). No other
module re-implements positional placeholder formatting. Confirmed via
`grep -rn Build_Positional_Placeholder libs/cli/src/` returning a single
file.

### Open Question OQ1 — Backend ellipsis support detection

There is no public API today to ask the anystrings backend *whether* it
supports a given UTF-8 sequence other than calling `Decode_UTF_8` itself.
That is acceptable: `Get_Value_Or` is the right mechanism, and the fallback
correctness is independent of detection. No action required in Phase 3, but
documented here for completeness.

### Open Question OQ2 — Other variadic indicator surfaces

FUNC-HELP-013 and FUNC-HELP-014 explicitly limit the change to the usage
line and the Arguments-table left column. Two other places mention
arity but are **out of scope** for this feature:

* The arity annotation column (`(1 or more values)`, FUNC-HELP-005) is
  already correct and untouched.
* Markdown/ROFF exporters (FUNC-HELP-002) are deferred to Help Pipeline
  Part 2; once they are wired, they will consume the same `Help_Document`
  IR and inherit the new token form for free.

## 9. Framework Survey

How other CLI frameworks render the variadic positional indicator. This
informs the Aclida design but does not dictate it.

### clap (Rust)

* **Token form:** `<files>...` — ellipsis is appended **outside** the angle
  brackets, ASCII three-dots only.
* **Source:** `existing/frameworks/clap/clap_builder/src/output/usage.rs`
  and `help_template.rs`. The token is assembled in `write_arg` /
  `write_pos_arg`; multiple-value semantics are detected via
  `Arg::num_args` / `Arg::is_takes_multiple_values_set`.
* **Notes:** clap never uses Unicode U+2026; consistently ASCII. Optional
  positionals are wrapped in `[...]`: `[files]...`.

### cobra (Go)

* **Token form:** `[files...]` — ellipsis is **inside** the brackets,
  ASCII only. Cobra has no concept of "variadic" per se; it renders the
  Args field's metavar literally, and convention is to write `files...` in
  the metavar string.
* **Source:** `existing/frameworks/cobra/command.go` (use-line assembly).
* **Notes:** the closest precedent to the FUNC-HELP-013/014 token shape
  (`<name…>`): both put the ellipsis inside the bracket envelope, making
  the token a single visually-grouped unit.

### click (Python)

* **Token form:** `[FILES]...` — ellipsis outside the brackets, ASCII only,
  metavar uppercased by convention.
* **Source:** `existing/frameworks/click/src/click/core.py`,
  `formatting.py`. Variadic is `nargs=-1`; the formatter appends `...`
  after the bracketed metavar.
* **Notes:** Click escapes metavars but does not Unicode-ellipsize.

### picocli (Java)

* **Token form:** `<file>...` — ellipsis appended after the angle-bracketed
  parameter, ASCII only. Picocli encodes arity in the parameter label via
  `paramLabel` plus an `Help.Visibility` annotation; the ellipsis is added
  by the synopsis renderer when `arity().max() > 1`.
* **Source:** `existing/frameworks/picocli/src/main/java/picocli/CommandLine.java`
  (Help inner class, synopsis section).

### optparse-applicative (Haskell)

* **Token form:** `FILES...` (uppercased metavar) — ellipsis outside.
  Variadic positionals are expressed via the `many` / `some` applicative
  combinators; the help formatter (`Options.Applicative.Help.Pretty`)
  renders the metavar followed by `...`.
* **Source:** `existing/frameworks/optparse-applicative/src/Options/Applicative/Help/`.

### Synthesis for Aclida

* **All five surveyed frameworks use ASCII `...`.** None uses U+2026.
  Aclida's FUNC-HELP-013 explicitly *prefers* Unicode with ASCII fallback;
  this is an Aclida-specific UX choice motivated by visual density (one
  glyph vs three) and is consistent with Aclida's text-reflow library
  (`Aclida.Reflow.Default_Ellipsis`).
* **clap, click, picocli, optparse-applicative place the ellipsis outside
  the bracket envelope.** Cobra places it inside. The Aclida requirement
  (FUNC-HELP-013 comment) deliberately chooses the **inside-the-bracket**
  form (`<name…>` / `[name…]`) to keep the usage token self-contained —
  i.e. a single whitespace-delimited token in the usage line — which
  simplifies downstream consumers (man-page emitters, shell-completion
  hint generators, copy-paste) and aligns with the angle-bracket
  positional style already used by FUNC-HELP-001.
* **None of the surveyed frameworks gates the ellipsis representation on
  output capability (TTY vs file, Unicode vs ASCII).** Aclida's
  `Get_Value_Or` fallback is therefore an *encoding* fallback at the
  String_Type level, not an output-channel fallback; this is simpler to
  implement, simpler to test, and adequate for the requirement.
* No framework's implementation maps 1:1 onto Aclida's pipeline. The
  builder's `Build_Positional_Placeholder` helper is the right
  single-source-of-truth point; we do not need a separate
  metavar-decoration phase.

## 10. Traceability

Phase 3 (`.ads`/`.adb`) and Phase 4 (tests) shall apply the following
`@relation` annotations:

* On the new private constant `Variadic_Ellipsis` (or the helper function
  that produces it, if a function is preferred for SPARK compatibility):
  `--  @relation(FUNC-HELP-013)` and `--  @relation(FUNC-HELP-014)`.
* On the modified `Build_Positional_Placeholder`:
  `--  @relation(FUNC-HELP-013)` and `--  @relation(FUNC-HELP-014)`.
* On every new or modified test procedure that asserts the variadic token
  shape in the usage line: `--  @relation(FUNC-HELP-013)`.
* On every new or modified test procedure that asserts the variadic token
  shape in the Arguments-table left column:
  `--  @relation(FUNC-HELP-014)`.
* Existing `--  @relation(FUNC-HELP-001)` annotations on the legacy
  positional-render tests are preserved when those tests are amended to
  the new token shape (a single procedure may carry both annotations when
  it asserts ordering *and* the variadic suffix).

## 11. Phase Handoff

* **Phase 3 (`.ads`/spec):** no change to `aclida-cli-help-builder.ads`.
  All work is in the body.
* **Phase 4 (tests):** add a test helper in
  `libs/cli/tests/src/` (e.g. `aclida_help_test_support` or extend the
  existing pipeline test file's local helpers) that produces the expected
  variadic token using the same `Get_Value_Or (Decode_UTF_8 …, …)` recipe,
  then rewrite assertions in `aclida_help_pipeline_tests.adb` lines
  ~899–953 (and any other touching the variadic indicator) to compare
  `String_Type` values, not Latin-1 `String` substrings. Add at least one
  new test that exercises both required-variadic (`<name…>`) and
  optional-variadic (`[name…]`) tokens — the current fixture only covers
  required-variadic.
* **Phase 6 (implementation):** rewrite the body of
  `Build_Positional_Placeholder` per §4.1, add `Variadic_Ellipsis` per §3,
  migrate the usage-line accumulator per §4.2. No other source file
  changes.
* **Phase 7 (validation):** run `alr build` and `alr run` in
  `libs/cli/tests/`; expect the previously-asserting tests to now pass
  against the new token shape. Run formatting via `./tools/format_code.sh`.
