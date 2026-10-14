# Technical Specification: Shell Completion Polish

**Requirements:** FUNC-SHELL-012 .. FUNC-SHELL-018 (`docs/requirements/02-functional/cli/shell.sdoc`)
**Roadmap ID:** SHELL-COMP-POLISH (tier T3)
**Date:** 2026-09-26
**Status:** Implemented (roadmap SHELL-COMP-POLISH done)

> Design document for Phase-3 `.ads` files. Identifiers are final-first;
> minor naming may still shift during Phase 3 reconciliation.

---

## 1. Overview

This slice polishes the **in-process Ada completion engine** (option C per
ADR-0026) across seven approved requirements. It does **not** build the
pivot-format/carapace-spec consumer; that direction is recorded as future work,
gated on DOC-PIVOT-OPENCLI converging (ADR-0026, `status=pending`). Four of the
seven requirements are pure quality/test seams that touch existing files
without adding new packages:

1. **FUNC-SHELL-012/013** — golden-output determinism for `Format_Output` +
   `Generate_Script` per backend; the Fish `value` TAB `description` contract is
   pinned. Additive test-only + a fixture-tree convention.
2. **FUNC-SHELL-014** — already-used (non-repeatable) long option/flag names are
   excluded from `Get_Option_Completions`.
3. **FUNC-SHELL-015** — inherited options surface for nested chains via
   `Is_Inheritable`, composed with the already-used filter.
4. **FUNC-SHELL-016** — XDG/path-correct install guidance + `--output-format`
   selector on the built-in `completion` subcommand.
5. **FUNC-SHELL-017/018** — testability seams: public-constructible
   `Completion_Context` and `Is_Empty` on `Completion_Result`.

Design reuses the existing engine shape (ADR-0014), the `Command_Registry`
walker, the `Is_Inheritable`/`Get_Arity` argument model, and the established
golden-feed discipline from MAN-PAGE-GEN / MARKDOWN-DOC-GEN.

---

## 2. Affected Packages

| Package/File | Change |
|---|---|
| `aclida-cli-completion.ads` | Add `Is_Empty` predicate on `Completion_Result` (FUNC-SHELL-018). |
| `aclida-cli-completion.ads` | Make `Completion_Result` empty-constructible only via existing `Empty_Result` (no break needed); `Is_Empty` reads `Item_Count = 0`. |
| `aclida-cli-completion-engine.ads` | Extend `Get_Option_Completions` with an already-used names vector (FUNC-SHELL-014); extend `Analyze_Context`/context to carry resolved ancestor option access and already-used long names (FUNC-SHELL-015/014). Move `Completion_Context` out of `private` or add a public constructor (FUNC-SHELL-017). |
| `aclida-cli-completion-engine.adb` | Implement already-used exclusion, ancestor walk with `Is_Inheritable`, context threading. |
| `aclida-cli-completion-shells-{bash,zsh,fish,powershell}_backend.adb` | `Generate_Install_Instructions` text (FUNC-SHELL-016 XDG paths). Only text changes. |
| `aclida-cli-completion-shells.adb` | Dispatch for `--output-format` parse; `Parse_Shell_Name` already handles `pwsh` alias. |
| `aclida-cli-commands-root_command.{ads,adb}` | Add `--output-format` option on the built-in `completion` subcommand; wire into `Handle_Completion` (FUNC-SHELL-016). |
| `libs/cli/tests/src/aclida_completion_tests.adb` (+ new files) | Golden tests (FUNC-SHELL-012/013), already-used (014), inherited (015), context construction (017), `Is_Empty` (018). |
| `libs/cli/tests/test-data/fixtures/completion/` (**NEW**) | Per-backend golden `.txt` fixtures. |
| `libs/cli/examples/completion_demo/` | Reference ASCII-only app for goldens (Category 1), if its output is representative; otherwise a dedicated `completion_golden_demo` example. |

---

## 3. Type Design

### 3.1 `Is_Empty` on `Completion_Result` (FUNC-SHELL-018)

`Completion_Result` is already a public record in `aclida-cli-completion.ads`
(`Items` vector + `Directive`). Add a public predicate:

```ada
--  Returns True when Result carries no candidate items, regardless of
--  any directives present.
--  @relation(FUNC-SHELL-018)
function Is_Empty (Result : Completion_Result) return Boolean
is (Item_Count (Result) = 0);
```

This is a pure query over existing state; no type change, no new storage, no
backend impact. It complements the existing `Item_Count` and `Empty_Result`.

### 3.2 `Completion_Context` — public-constructible (FUNC-SHELL-017)

Today `Completion_Context` lives in the `private` part of
`aclida-cli-completion-engine.ads` and is only produced by `Analyze_Context`.
FUNC-SHELL-017 needs tests to build it directly.

Two viable shapes; **recommend public record + default constructor** (matches
`Completion_Result` precedent, keeps SPARK-friendly aggregate construction):

```ada
type Completion_State is
  (Expecting_Subcommand, Expecting_Option_Value, Expecting_Positional, Expecting_Any);

type Completion_Context is record
   State          : Completion_State;
   Command_Id     : Aclida.CLI.Command.Command_Id;
   Current_Option : Aclida.CLI.Arguments.Nullable_Argument_Access;
   Position_Index : Natural;
end record;
```

For FUNC-SHELL-015, add two fields (both defaulted so existing aggregates
compile unchanged):

```ada
   --  Ancestors along the resolved chain, nearest first, offering inherited
   --  options (FUNC-SHELL-015).
   Ancestor_Chain : Aclida.CLI.Command.Command_Id_Array;
   Ancestor_Count : Natural := 0;

   --  Long names of options already matched on the command line for the
   --  resolved command and its ancestors (FUNC-SHELL-014/015).
   Already_Used   : ... -- see §4.2 for the chosen carrier
end record;
```

> The public-record approach is preferred over a constructor function because
> aggregates remain valid and `Analyze_Context` can continue returning a single
> value without an extra `out` parameter. The move from `private` to visible is
> the only structural change.

---

## 4. Interface Design

### 4.1 Repeatability accessor (basis for FUNC-SHELL-014)

The question "is this option/flag Repeatable?" maps onto the existing argument
model. `aclida-cli-arguments.ads` already exposes:

```ada
function Get_Arity (Argument_Instance : access Abstract_Argument) return Aclida.CLI.Arity.Arity;
function Is_Variadic (Argument_Instance : access Abstract_Argument) return Boolean;
```

`Arity` (in `aclida-cli-arity.ads`) discriminates `Zero_Or_More` and
`One_Or_More`, and `Maximum_Allowed` returns `Natural'Last` for those. A
Repeatable option is one whose `Arity` admits more than one occurrence — i.e.
`Maximum_Allowed (Get_Arity (Arg)) = Natural'Last` (the `*`/`+` arities). The
recommended derived predicate:

```ada
--  Returns True if the argument/option may appear more than once on the
--  command line (its arity is Zero_Or_More or One_Or_More).
function Is_Repeatable (Argument_Instance : access Abstract_Argument) return Boolean;
```

Add `Is_Repeatable` to `Aclida.CLI.Arguments` (alongside `Is_Variadic`) so the
engine has an intent-revealing accessor. `Is_Variadic` (`Maximum_Allowed > 1`)
is a near-but-not-exact proxy: it is true for e.g. `At_Most (2)`, which is
*variadic but not unboundedly Repeatable*. `Is_Repeatable` should be the
unbounded check (`= Natural'Last`), matching cobra's "Array/Slice repeats"
semantics for already-used exclusion.

### 4.2 `Get_Option_Completions` — already-used names (FUNC-SHELL-014)

Current signature (in `aclida-cli-completion-engine.ads`):

```ada
function Get_Option_Completions
  (Registry          : Cmd.Command_Registry;
   Target_Command_Id : Cmd.Command_Id;
   Prefix            : String_Type;
   Argument_Lookup   : Argument_Lookup_Access := null) return Completion_Result;
```

Add an "already-used long names" carrier. Three candidate shapes; **recommend
passing the words array + an already-consumed command-path length**, mirroring
`Analyze_Context`'s inputs, so the exclusion is derived (not caller-prepared):

```ada
function Get_Option_Completions
  (Registry          : Cmd.Command_Registry;
   Target_Command_Id : Cmd.Command_Id;
   Prefix            : String_Type;
   Already_Used      : Args.String_Type_Vectors.Vector := Args.String_Type_Vectors.Empty_Vector;
   Argument_Lookup   : Argument_Lookup_Access := null) return Completion_Result;
```

`Already_Used` is the set of long option/flag names (without the `--` prefix)
already matched on the command line **for the resolved command and its
ancestors** (§4.3). The engine, inside `Append_Command_Options`, before
appending `--<Long>`:

```ada
Already_Matched : constant Boolean := Contains_String (Already_Used, Long);
Repeatable      : constant Boolean :=
  (Argument_Lookup = null) or else Is_Repeatable (Args.Lookup_Option (Argument_Lookup, Long));
...
if Already_Matched and then not Repeatable then
   null;                      --  exclude: already supplied, not repeatable
elsif ... existing long/short append logic ...
```

> **Design choice**: derive exclusion from a caller-supplied `Already_Used`
> vector rather than re-scanning `Words` inside the generator. Rationale:
> `Analyze_Context` already walks `Words` (it must, for option-value state) and
> is the natural owner of "which long names were matched." Threading the
> collected names in avoids a second, divergent scan and keeps the generator
> pure (SPARK-friendlier). A caller passing the positional words array is an
> alternative that keeps the engine the sole scanner; rejected because it
> couples the generator to option-value tracking already done in
> `Analyze_Context`.

### 4.3 Inherited-option resolution (FUNC-SHELL-015)

`Get_Option_Completions` already walks ancestors via
`Cmd.Get_Parent_Command` in a `while` loop (engine `.adb` lines 309-312). That
existing ancestor walk is the mechanism to reuse. The gap is that
`Analyze_Context` does not populate an ancestor-based `Already_Used` set, and
`Get_Option_Completions` is not passed one.

Design:

1. **`Analyze_Context` collects `Already_Used` long names.** While scanning
   words it already identifies long/short options (`--x`, `-x`, `--x=v`). Extend
   it to record each matched long name (via `Find_Short_Option_Long_Name` for
   short forms, and the bare long for `--x` form) into an `Already_Used` vector,
   walking **the full chain** so that options seen on ancestor commands
   (e.g. `app cmd1 --flag cmd2 --<TAB>`) are retained for 014.
2. **`Get_Option_Completions` already offers ancestors.** The existing
   parent-walk already returns inherited options. FUNC-SHELL-015's fix is
   therefore mostly about *context threading*: pass `Already_Used` (collected
   across the chain) into the generator so inherited, already-used,
   non-repeatable options are excluded.
3. **`Is_Inheritable` gate.** The existing parent-walk appends *every* ancestor
   option. Requirement 015 says offer inherited options "using the Inheritable
   model." Add a gate in the ancestor walk: skip an ancestor option when
   `not Is_Inheritable (Arg)`. Concretely, `Append_Command_Options` for the
   target command keeps all its options; the ancestor loop skips options whose
   `Is_Inheritable` is False. Because the built-in `--help`/`--version` are
   appended unconditionally, and inherited global/persistent flags default to
   `Inheritable = True` (FUNC-PARSE-013), the default surface is preserved.

   The `Argument_Lookup` callback resolves a long name to a rich
   `Nullable_Argument_Access`; the generator uses it for both
   `Is_Repeatable` and `Is_Inheritable`. When `Argument_Lookup = null`, treat
   options as repeatable-and-inheritable (degrade to today's behaviour).

### 4.4 Install guidance + `--output-format` (FUNC-SHELL-016)

**Install text.** Each backend's `Generate_Install_Instructions` returns the
path text (bash backend `.adb` currently hardcodes `/etc/bash_completion.d/`
and `~/.bashrc`, lines 128-133 — the identified gap). New text per shell,
giving session + persistent forms:

* Bash:
  * session: `source <(app completion bash)`
  * persistent: `app completion bash > ${XDG_DATA_HOME:-~/.local/share}/bash-completion/completions/app`
* Zsh:
  * session: `source <(app completion zsh)`
  * persistent: `app completion zsh > ${fpath[1]}/_app`
* Fish:
  * session: `app completion fish | source`
  * persistent: `app completion fish > ${XDG_CONFIG_HOME:-~/.config}/fish/completions/app.fish`
* PowerShell:
  * session: `. (app completion powershell | Out-String | Invoke-Expression)`
  * persistent: `app completion powershell >> $PROFILE`

These are string-only changes in each backend `.adb`; all four scripts must be
ASCII, and generate no timestamps (verified in §6 — the fish/bash scripts have
none today). **Golden assumption to re-verify in Phase 4**: confirm the zsh,
bash, and powershell `Generate_Script` outputs likewise embed no build time /
absolute path (they interpolate `App_Name` only).

**`--output-format` selector.** The built-in `completion` subcommand is
registered in `aclida-cli-commands-root_command.adb` (`Add_Builtin_Completion`
around line 3372, handler `Handle_Completion` at 3460). The positional shell
arg is `Completion_Shell_Arg`. `Handle_Completion` reads
`Args.Get_Values (Completion_Shell_Arg)`, and (when non-empty) calls
`Parse_Shell_Name` then `Generate_Script`.

Wire `--output-format` as an additional option on the `completion` subcommand:

* Add a captured option handle `Completion_Output_Format_Arg` alongside
  `Completion_Shell_Arg` (registered via `Add_Option` on the completion
  command in `Add_Builtin_Completion`).
* `Handle_Completion` precedence: if `--output-format=<shell>` is present, use
  it as the authoritative shell (accept `bash|fish|zsh|pwsh` via
  `Parse_Shell_Name`, which already resolves the `pwsh` alias); otherwise fall
  back to the positional shell argument; if neither, show usage
  (`Generate_Usage`).
* Keep the positional form fully supported (FUNC-SHELL-004) — the selector is
  additive. Conflict (both supplied and disagreeing) resolves to the explicit
  selector, appended to the usage text for clarity.

This is a small, contained change in `root_command`; the public
`Aclida.CLI.Completion.Shells` dispatch is untouched (it already accepts
`Shell_Kind`).

### 4.5 Golden harness (FUNC-SHELL-012/013)

**Fixture-file approach (recommended) over inline expected strings.** Reasons:
goldens are large (full scripts + formatted payloads), regenerate explicitly,
diff like code, and follow the MAN-PAGE-GEN / MARKDOWN-DOC-GEN precedent of
checked-in byte-stable fixtures. Location:

```mermaid
flowchart TD
    Root["libs/cli/tests/test-data/fixtures/completion/"]
    Root --> Bash["bash/"]
    Bash --> BashScript["script.txt"]
    Bash --> BashFormatted["formatted.txt"]
    Root --> Zsh["zsh/ (same files)"]
    Root --> Fish["fish/"]
    Fish --> FishScript["script.txt"]
    Fish --> FishFormatted["formatted.txt: pins value TAB description (FUNC-SHELL-013)"]
    Root --> Pwsh["powershell/ (same files)"]
```

**Determinism discipline.** `Format_Output` and `Generate_Script` are pure
string functions over a fixed `Completion_Result` / `Shell_Kind` + `App_Name`.
They already contain no timestamps or environment reads; the fish and bash
bodies inspected confirm only `App_Name` interpolation. Goldens pin this and
guard future regressions. Two determinism assertions in addition to the byte
compare:

* **Two-run byte identity (FUNC-SHELL-012):** call `Generate_Script` /
  `Format_Output` twice on identical inputs, assert equal (guards any
  accidental `Ada.Calendar.Clock`/order/env leak).
* **No absolute-path / build-time leak:** assert the golden does not contain
  `/home`, `obj/`, or current-year string (cheap regression sentinel).

**Reference app.** Use the existing `completion_demo` example (read its output
in Phase 4) or a dedicated ASCII-only `completion_golden_demo`. It must be
**Category 1 (pure ASCII)** so goldens are byte-identical across the four
`STRING_TYPE` backends — no wide/uxstring content divergence. The goldens are
single and backend-independent (per MAN-PAGE-GEN REQ-MAN-004 precedent).

**Loading & comparing.** Tests read the fixture `.txt` files as UTF-8 bytes,
compare the byte-for-byte rendered output. Use the existing
`Ada.Directories`/`Ada.Text_IO` precedent in `aclida_completion_tests.adb`
(rather than a native tool). `Is_Empty` (§3.1) is the assertion seam for
empty-result goldens.

**Fish golden (FUNC-SHELL-013).** The `fish/formatted.txt` fixture pins:
candidate with description → `value` HT `description` LF; candidate without →
`value` LF (no trailing HT). This is the exact behavior already produced by
`fish_backend.adb` `Format_Output` (line 72: tab only appended when
description length > 0). The golden *verifies* rather than re-implements it.

---

## 5. SPARK Strategy

* `Completion_Context` record and `Is_Empty`/`Is_Repeatable` are pure queries —
  SPARK-annotatable (`with SPARK_Mode`). `Is_Empty` on `Completion_Result` is a
  `Length = 0` check; trivial to prove.
* `Get_Option_Completions` uses `Argument_Lookup` (an access type) and already
  carries `SPARK_Mode => Off` in the engine — the golden/output path is the
  same. Keep the generator out of the SPARK-provable core; keep the new pure
  predicates (`Is_Repeatable`, `Is_Empty`, context record) in the provable set.
* Reuse `Aclida.Results` — no new exceptions. All new subprograms return values
  or booleans; no error-path exceptions introduced.

---

## 6. Dependencies

No new external dependencies. Reuses:
* `Aclida.CLI.Arity` (`Maximum_Allowed`, `Zero_Or_More`/`One_Or_More`) via
  `Is_Repeatable`.
* `Aclida.CLI.Arguments` (`Get_Arity`, `Is_Inheritable`, `Is_Variadic`).
* `Aclida.CLI.Command` registry walker (`Get_Parent_Command`, `Get_Command`).
* Tests: AUnit + `String_Types`; fixture files loaded via
  `Ada.Directories`/`Ada.Text_IO`.

**Backend-agnostic golden discipline checklist** (the 4-backend traps that
matter here):
1. **Goldens are pure ASCII** (Category-1 reference app). No `Character_Type`
   handling *in the fixture content*; the scripts use only `App_Name` and
   fixed ASCII text.
2. **Do not use `Character_Type = Standard.Character` assumptions.** The HT/LF
   separators in `Format_Output` are already constructed backend-portably in
   fish (`Character_Type'Val (Character'Pos (ASCII.HT))`); do not regress that.
3. **Do not use `Standard.String` or `Ada.Strings.Unbounded`** for any new
   public API; every new subprogram parameter/return is `String_Type`
   (`String_Types`).
4. **Qualify bare literals** in overloaded calls (`String'("...")`) to avoid
   uxstring ambiguity.
5. **Validate under ≥ 2 backends** (one wide, one uxstring) before claiming
   green; goldens must pass identically on all four.

---

## 7. Error Handling

* `Is_Empty`, `Is_Repeatable`, context construction: pure queries — no errors,
  `Result`-pattern N/A.
* `Handle_Completion`/`--output-format`: unknown `--output-format` value →
  existing "Unknown shell" error path (stderr + exit 1), same as the positional
  form. No new exceptions.
* Golden tests: fixture-miss / byte-mismatch → AUnit `Assert` failure (test
  concern only, not library).

---

## 8. Risks and Open Questions

* **`Is_Repeatable` vs `Is_Variadic` semantics.** Rely on `Get_Arity` +
  `Maximum_Allowed = Natural'Last`. Confirm in Phase 3 that `At_Most (N)` /
  `Range` options (finite-but-multi) are treated as non-repeatable for
  exclusion; cobra's heuristic excludes them too (only Slice/Array bounded
  repeats). Add an explicit test.
* **`—` `Already_Used` carrier coupling.** Threading a vector from
  `Analyze_Context` into `Get_Option_Completions` couples the two. The
  alternative (engine re-scans `Words`) keeps generators independent but
  duplicates scanning. Resolve in Phase 3 with a signature review; default to
  the shared-vector approach.
* **Golden reference app.** `completion_demo` may be too small/opaque for a
  "representative" golden. Fallback: new `completion_golden_demo` example.
* **Zsh/powershell script determinism.** Must verify in Phase 4 that these two
  `Generate_Script` bodies are free of timestamps/env; if one leaks, fix the
  leak (not the golden).
* **`Is_Inheritable` gating could reduce a non-inheritable option's visibility.**
  Today every ancestor option is emitted. If a shipped app marks an ancestor
  option non-inheritable, completion stops suggesting it — correct per the
  Inheritable model (it is not valid on the child), but a visible behaviour
  change; document in the release notes.

---

## 9. Framework Survey

Feature-by-feature read of how the reference frameworks model these features:

### Already-used flag exclusion (FUNC-SHELL-014)
* **cobra** (`existing/frameworks/cobra/completions.go`, ~lines 444-471): the
  canonical pattern. `doCompleteFlags` skips a flag when
  `flag.Changed && !acceptsMultiple`, where `acceptsMultiple` is detected by
  `flag.Value.(SliceValue)` or the type string containing "Slice"/"Array"/
  "stringTo". This is exactly the "exclude unless Repeatable" rule; Aclida maps
  `Changed` → "long name in already-used set" and `acceptsMultiple` →
  `Is_Repeatable`/unbounded arity. Cobra also demonstrates the inheritance
  split: it walks `finalCmd.InheritedFlags()` then `NonInheritedFlags()`.
* **oclif zsh**: uses `"( -flag)"` exclusion groups vs `"*"` for multi-accept —
  a shell-side exclusion rather than an engine-side filter. Aclida's engine-side
  filter (before formatting) is cleaner and backend-agnostic (matches the
  runtime-callback model).

### Inherited-option resolution (FUNC-SHELL-015)
* **cobra**: `InheritedFlags()`/`NonInheritedFlags()` split is the model —
  inherited (persistent across subcommands) vs local flags, each walked for
  completion. Aclida already models this via `Is_Inheritable` (FUNC-PARSE-013)
  and a parent-walk in `Get_Option_Completions`; the gap is only context
  threading + gating. clap-engine "global propagation" is the same concept.
* **clap**: global-arg propagation into subcommands; equivalent to Aclida's
  `Inheritable = True` defaults.

### XDG install paths (FUNC-SHELL-016)
* **cobra**: quotes `source <(app completion bash)`, `${fpath[1]}/_app`,
  `~/.config/fish/completions/<name>.fish` — the exact XDG forms FUNC-SHELL-016
  pins. Aclida's bash guidance hardcoded `/etc/bash_completion.d/` (a real
  gap, now closed).
* **cliffy**: `~/.config/fish` for fish.
* **optparse-applicative**: per-shell flag precedent that `--output-format`
  follows; additive to the positional subcommand-per-shell convention (cobra,
  cliffy, oclif).

### Determinism / golden (FUNC-SHELL-012/013)
* Framework precedent is sparse (shell scripts are usually hand-appraised);
  Aclida's MAN-PAGE-GEN / MARKDOWN-DOC-GEN golden-feed discipline
  (byte-stable fixtures + explicit regen) is the stronger prior art to follow.
* Fish's `value\tdescription` contract is the canonical Fish completion
  callback format; pinned by golden rather than assumed (closes a conformance
  gap the Fish backend already produces correctly).

### Nothing in the survey contradicts the runtime-callback model
(ADR-0014). All four frameworks use static-or-callback; Aclida's callback
approach is the cobra/click best practice and is left unchanged.
