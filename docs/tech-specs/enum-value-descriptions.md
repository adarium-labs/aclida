# Technical Specification: Enumeration Value Descriptions in Help

**Requirements:** FUNC-CE-002 (parent FUNC-VAL-001; refines FUNC-HELP-006)
**Date:** 2026-07-04
**Status:** Draft

> **Amendment 2026-10-09 (Track 2 A20).** The legacy help formatters
> (`Format_Argument` / `Format_Option_Or_Flag` in `Aclida.CLI.Help`) that this
> specification modifies were deleted by W2-RL.  The enumeration-description
> behaviour now lives in `Aclida.CLI.Help.Builder` (it emits
> `Annot_Allowed_Values_Detailed`) and `Aclida.CLI.Help.Renderer` / `Layout`
> (they render the aligned per-value block).  References to the legacy
> formatters below are historical.

## 1. Overview

FUNC-CE-002 adds a **third per-value metadata facet** to the
`Aclida.CLI.Types.Constrained.Enumerations` generic package, alongside the
existing per-value *representation* (`Set_Value_Representation` /
`Representation_Of`) and per-value *aliases* (`Add_Alias_For`, FUNC-CE-001).

The new facet attaches an optional human-readable **description** to each
enumeration value and surfaces those descriptions in generated `--help`
output next to their corresponding allowed values. Given

```ada
type Log_Level is (Debug, Info, Warning, Error);
package Log_Args is new Aclida.CLI.Types.Constrained.Enumerations (T => Log_Level);

Log_Args.Set_Value_Description (Debug,   "Verbose diagnostic tracing");
Log_Args.Set_Value_Description (Warning, "Recoverable problems only");
```

the help block for a `--log-level` option changes from the single-line
FUNC-HELP-006 form

```
  -l, --log-level <VALUE>   Logging verbosity level
                            Allowed: debug, info, warning, error
```

to the per-value list form

```
  -l, --log-level <VALUE>   Logging verbosity level
                            Allowed:
                              debug     Verbose diagnostic tracing
                              info
                              warning   Recoverable problems only
                              error
```

The facet is **display-only** (FUNC-CE-002, "Interaction and scope"): it MUST
NOT affect parsing, string-to-enum conversion, validation, alias resolution,
or representation resolution. It composes **independently** with the
representation and alias facets — configuring one never alters the others.

Two design problems must be solved decisively:

1. **Storage.** Where and how the descriptions live. This mirrors the
   `Value_Representation_Array` pattern exactly (§4).
2. **Help transport.** How per-value `(label, description)` pairs reach the
   generic help renderer, which is *deliberately ignorant* of the concrete
   enum type `T`. The renderer only ever sees `Aclida.CLI.Arguments.Argument_Access`
   and calls dispatching primitives. We add **one new optional dispatching
   primitive** that defaults to "empty" for every non-enum argument, so the
   renderer transparently falls back to the existing single-line form (§5).

This document is a design; it produces **no Ada code**. Phase 3
(`/spec-to-ads`) writes the `.ads` changes and Phase 6 (`/ada-implement`)
writes the bodies.

## 2. Affected Packages

| Package | Layer | Action | Description |
| `Aclida.CLI.Arguments` (`.ads`/`.adb`) | 2 – Argument model | **Modify** | New value-detail record + bounded/formal vector type; new dispatching primitive `Get_Allowed_Values_Detailed` on `Abstract_Argument` with an empty default; no override on base `Argument`/`Option`/`Flag`. |
| `Aclida.CLI.Types.Constrained.Enumerations` (`.ads`) | 3 – Constrained types | **Modify** | Add `Set_Value_Description` / `Clear_Value_Description` / `Description_Of`; add `Value_Description_Array` package-level state (body-private); override `Get_Allowed_Values_Detailed` on the three entity types. |
| `Aclida.CLI.Types.Constrained.Enumerations` (`.adb`) | 3 – Constrained types | **Modify** | `Value_Description_Array` state; bodies of the three new operations; extend `Reset_Representation_Configuration` handling; bodies of the three `Get_Allowed_Values_Detailed` overrides. |
| `Aclida.CLI.Help.Builder` + `Aclida.CLI.Help.Renderer` (`.adb`) | 4 – Help rendering | **Modify** | The Builder emits the structured `Annot_Allowed_Values_Detailed` annotation into the Help IR (no pre-formatted string); `Help.Renderer.Render_Detailed_Block` / `Help.Layout` render the aligned per-value list, else keep the single-line `Allowed: ...` path unchanged. The legacy `Format_Argument` / `Format_Option_Or_Flag` path named below was deleted by W2-RL (A20) and is historical only. |

No new Alire crate, no new external dependency (§8). The value-detail record
and its vector live in `Aclida.CLI.Arguments` — the same package that already
owns `String_Type_Vectors` and `Category_Description` — because it is the one
layer visible to *both* the enum generic (which populates the list) and the
help renderer (which consumes it), and it introduces no new dependency cycle.

## 3. Framework Survey (mandatory)

Per-value / per-choice help text is a well-trodden feature. The survey below
grounds the Aclida design in what the five reference frameworks in
`existing/frameworks/` actually do.

| Framework | Mechanism | Per-value description carrier | Help layout | Alignment |
| **clap** (Rust) | `PossibleValue::new(name).help("…")` on a builder; `Arg::value_parser(PossibleValuesParser)` | `PossibleValue { name, help: Option<StyledStr>, hide: bool }` (`clap_builder/src/builder/possible_value.rs:40`) | `Possible values:` header, then one `- name: description` line per value; hidden values suppressed (`output/help_template.rs:663-708`) | name column padded to the **longest visible name** (`longest - display_width(name)`), so descriptions align |
| **cobra** (Go) | `CompletionWithDesc(choice, description)` → `choice + "\t" + description` (`completions.go:141-143`) | a plain `string` with a TAB delimiter; description is optional (bare choice = no tab) | shell-completion only (zsh/fish show the text after the tab); **not** rendered in `--help` | delimiter-based; the shell aligns |
| **click** (Python) | `Choice([...], case_sensitive=…)`; `show_choices`; metavar built from the choice list (`types.py:233-311`) | choices are bare values; **no** per-value description slot — click shows `[a|b|c]` only | metavar `{a|b|c}` inline in the option line; no per-value text | none |
| **picocli** (Java) | `${COMPLETION-CANDIDATES}` variable expanded into the option `description`; or `completionCandidates` supplier | candidates are bare strings; description text is a single blob, not per-value | one line: `-l=<lang>  Enum values: java, groovy, kotlin` (`docs/index.adoc:7167`) | none (single line) |
| **optparse-applicative** (Haskell) | no built-in per-choice help; `completeWith`/`metavar` only | — | metavar only | — |

**Concrete findings.**

1. **Only clap has a first-class, help-rendered, per-value description with
   column alignment.** Its `PossibleValue::help` (an `Option<StyledStr>`) is
   the direct analogue of FUNC-CE-002's `Description_Of`. Aclida adopts
   clap's model wholesale: an *optional* description per value, absent by
   default, rendered as an aligned two-column list only when at least one
   description is present.
2. **clap's alignment rule is "pad every visible name to the longest visible
   name, then write `: <help>`".** Aclida uses the same rule (longest
   *label* width, where label = `Representation_Of (Value)`), so descriptions
   line up in a single column (§5.3).
3. **clap's fallback discipline matches FUNC-CE-002 exactly.** When no value
   has help text, clap renders the compact inline `[possible values: a, b,
   c]` form; the multi-line `Possible values:` block appears *only* when help
   text exists (`use_long_pv`). This is precisely the FUNC-CE-002
   "no-regression baseline": Aclida keeps its existing single-line `Allowed:
   a, b, c` unless a description is registered.
4. **cobra proves the "value + optional description" pair is the right
   shape,** but scopes it to shell completion via a TAB-delimited string.
   Aclida keeps the pair but (a) targets `--help`, not completion, and (b)
   uses a structured record rather than an in-band delimiter — delimiter
   packing is a portability trap across the four `STRING_TYPE` backends
   (embedded TAB/`\t` handling), which Aclida avoids by construction.
5. **click, picocli, and optparse-applicative have no per-value description
   slot at all** — they show a bare choice list. This confirms the facet is a
   genuine value-add and that a plain comma list (Aclida's current behaviour,
   FUNC-HELP-006) is the acceptable degenerate form the fallback must
   preserve.

**Net.** Aclida's design is clap's `PossibleValue::help` model — optional
per-value description, aligned two-column rendering, single-line fallback —
mapped onto Aclida's dispatching-primitive help architecture and its
`String_Type`/`Character_Type` backend-agnostic string layer.

## 4. Storage / Registration API

### 4.1 Package-level state — mirrors `Value_Representation_Array`

The representation facet stores its per-value state in a package-instantiation-
level array in the body:

```ada
--  (existing, body-private storage of the UTF_8_String representation, .adb)
type Value_Representation_Array is array (T) of <private stored UTF_8_String>;
Explicit_Representations : Value_Representation_Array := (others => <empty>);
```

The description facet follows the **identical** shape. Add to the **body**
(`aclida-cli-types-constrained-enumerations.adb`, private storage; never exposed):

```ada
type Value_Description_Array is array (T) of <private stored UTF_8_String>;
```

and to the body (`.adb`), next to `Explicit_Representations`:

```ada
Value_Descriptions : Value_Description_Array := (others => <empty>);
```

This state is:

- **Per-package-instantiation** — one array per generic instantiation, exactly
  like `Explicit_Representations` and `Alias_Map`. Two instantiations over the
  same Ada enum type have independent description tables.
- **Shared across all entity types** — `Enum_Argument`, `Enum_Option`, and
  `Enumeration_Environment_Variable` created from the same instantiation all
  read the same array (FUNC-CE-002, "Registration"). Descriptions are *not*
  stored on the entity record; the entity's `Get_Allowed_Values_Detailed`
  override (§5) reads the shared array.
- Indexed directly by `T` (`array (T) of <private stored UTF_8_String>`), so lookup is O(1) and
  every value has a slot; the empty string means "no description".

### 4.2 Public operations — parallel to the representation operations

Add to the **visible part** of `aclida-cli-types-constrained-enumerations.ads`,
in a new section immediately after the "Enumeration Value Alias Registration"
section (so the trio representation → alias → description reads top to bottom):

```ada
   ---------------------------------------------------------------------------
   --  Enumeration Value Description Registration  @relation(FUNC-CE-002)
   ---------------------------------------------------------------------------

   --  Associates a human-readable description with a single enumeration value
   --  for display in generated --help output.  A later call for the same
   --  Value replaces the previous description.  Description storage is per-
   --  package-instantiation and shared across all entity types created from
   --  this instantiation.  Display-only: has no effect on parsing, conversion,
   --  validation, alias resolution, or representation resolution.
   --  @relation(FUNC-CE-002)
   procedure Set_Value_Description (Value : T; Description : Aclida.UTF_8.UTF_8_String);

   --  Clears any description registered for a single enumeration value.
   --  @relation(FUNC-CE-002)
   procedure Clear_Value_Description (Value : T);

   --  Returns the registered description for an enumeration value, or
   --  the empty string when none is registered.
   --  @relation(FUNC-CE-002)
   function Description_Of (Value : T) return Aclida.UTF_8.UTF_8_String;
```

Body sketches (design only, not implementation):

```ada
procedure Set_Value_Description (Value : T; Description : Aclida.UTF_8.UTF_8_String) is
begin
   Value_Descriptions (Value) := Description;
end Set_Value_Description;

procedure Clear_Value_Description (Value : T) is
begin
   Value_Descriptions (Value) := <empty>;
end Clear_Value_Description;

function Description_Of (Value : T) return Aclida.UTF_8.UTF_8_String is
begin
   return Value_Descriptions (Value);
end Description_Of;
```

These are byte-for-byte parallel to `Set_Value_Representation` /
`Clear_Value_Representation` / `Representation_Of` (`.adb:706-731`).

**No precondition on `Description`.** Empty is legal and equivalent to
"cleared"; unlike `Add_Alias_For` (which requires `Length (Alias) > 0`),
`Set_Value_Description (V, "")` is a meaningful no-description state,
not an error.

### 4.3 Reset semantics — **descriptions get their own reset**

**Decision: descriptions do NOT reset with `Reset_Representation_Configuration`;
they reset via a new dedicated `Reset_Descriptions` procedure.**

Rationale:

- FUNC-CE-002 mandates the three facets "compose independently" and that
  "configuring one facet SHALL NOT alter the others." Folding descriptions
  into `Reset_Representation_Configuration` would make a *representation* reset
  silently wipe *descriptions* — a cross-facet coupling the requirement
  forbids.
- The alias facet (FUNC-CE-001) already sets the precedent: it has **no**
  hook in `Reset_Representation_Configuration` (that procedure at `.adb:716`
  touches only prefix/suffix/separator/`Explicit_Representations`, never
  `Alias_Map`). Descriptions follow aliases, not representations.
- Test isolation still needs a reset (the existing test suite relies on
  `Reset_Representation_Configuration` to get a clean slate between cases).
  We therefore provide a symmetric, independent reset.

Add to the visible part, in the same new section:

```ada
   --  Resets all per-value descriptions for this package instantiation.
   --  Independent of Reset_Representation_Configuration and of alias state.
   --  @relation(FUNC-CE-002)
   procedure Reset_Descriptions;
```

Body:

```ada
procedure Reset_Descriptions is
begin
   Value_Descriptions := (others => <empty>);
end Reset_Descriptions;
```

`Reset_Representation_Configuration` is left **unchanged**. (Open question §9.1
notes an alternative — a single umbrella `Reset_All_Configuration` — and why
we do not adopt it now.)

## 5. Help-Rendering Design

### 5.1 The transport problem and the chosen primitive

The help renderer holds only `Args.Argument_Access` and calls dispatching
primitives declared on `Abstract_Argument`.  In the current pipeline the
Builder consults `Get_Allowed_Values_Detailed` and carries the structured
`(label, description)` list into the Help IR; `Help.Renderer` then renders it.
The legacy formatters `Format_Argument` / `Format_Option_Or_Flag` in
`aclida-cli-help.adb` — the original consumers of this hook — were deleted by
W2-RL (A20); the paragraph below and the excerpt that follows are the
historical design baseline.  It already uses one such hook for
allowed values:

```ada
--  aclida-cli-arguments.ads:486
function Get_Allowed_Values_Description (Argument_Instance : Abstract_Argument) return String_Type;
```

which the enum body overrides to return `Valid_Values_Description` (a comma
list). The renderer cannot see `T`, so per-value descriptions must arrive
through a **new, structured, optional dispatching primitive** with a
non-abstract default that returns "empty" for every non-enum type.

**Decision: add `Get_Allowed_Values_Detailed` returning a
`Allowed_Value_Details` list.**

```ada
--  aclida-cli-arguments.ads, new declarations in the "Help Generation
--  Primitives (Dispatching)" section

--  One allowed value together with its optional help description, for the
--  detailed --help rendering of constrained enumeration entities.
type Allowed_Value_Detail is record
   --  User-facing label for the value (Representation_Of for enums).
   Label       : String_Type := Empty_String;
   --  Optional per-value help description; Empty_String means "no text".
   Description : String_Type := Empty_String;
end record;

package Allowed_Value_Detail_Vectors is new
  SPARK.Containers.Formal.Unbounded_Vectors
    (Index_Type => Positive, Element_Type => Allowed_Value_Detail);

subtype Allowed_Value_Details is Allowed_Value_Detail_Vectors.Vector;

--  Returns a structured (label, description) list for entities whose allowed
--  values carry per-value help text (constrained enumerations with at least
--  one registered description).  The BASE implementation returns an EMPTY
--  vector; every non-enum argument type inherits that empty default, so the
--  help renderer falls back to the single-line Get_Allowed_Values_Description
--  form.  Enum entity types override this to return one entry per allowed
--  value, in declaration order, using Representation_Of as the label.
--  @relation(FUNC-CE-002)
function Get_Allowed_Values_Detailed
  (Argument_Instance : Abstract_Argument) return Allowed_Value_Details;
```

Why this shape:

- **Structured record, not a delimited string.** A `(Label, Description)`
  record is backend-agnostic. Packing pairs into one `String_Type` with a
  separator (cobra's `\t` approach) reintroduces the `Character_Type`
  delimiter/`To_Lower`/ASCII-boundary traps called out in the AGENTS.md
  "Backend portability (anystrings)" note. The record sidesteps them entirely.
- **Empty = fallback.** A base default returning `Empty_Vector` means the
  renderer needs a single `Length (Details) > 0` test to choose between the
  new list form and the legacy single line. No non-enum type is touched.
- **`Unbounded_Vectors`**, consistent with the substrate already used by
  `Aclida.CLI.Arguments.String_Type_Vectors` and by the enum package's own
  `Value_Vectors`. (`SPARK.Containers.Formal.Vectors` — bounded — is also
  used elsewhere in help.ads; the unbounded variant is chosen here because the
  number of enum values is not known at the `Arguments` package level and the
  producer already depends on the unbounded formal containers.)
- **Label carried in the record, not recomputed by help.** The help package
  has no access to `Representation_Of`, so the enum override must supply the
  already-resolved label (FUNC-CE-002: "the label shown for each value SHALL
  be that value's user-facing representation as returned by
  `Representation_Of`").

**Base default body** (in `aclida-cli-arguments.adb`):

```ada
function Get_Allowed_Values_Detailed
  (Argument_Instance : Abstract_Argument) return Allowed_Value_Details
is
   pragma Unreferenced (Argument_Instance);
begin
   return Allowed_Value_Detail_Vectors.Empty_Vector;
end Get_Allowed_Values_Detailed;
```

Concrete base types (`Argument`, `Option`, `Flag`, `Environment_Variable`) do
**not** override it — they inherit the empty default, so integers, floats,
modular, fixed-point, strings, and boolean flags all fall through to the
single-line form with no code change (FUNC-CE-002, "No-regression baseline").

### 5.2 Enum entity overrides

Each of the three enum entity types overrides `Get_Allowed_Values_Detailed`.
Because the label and description tables are shared package state, all three
overrides delegate to a single private helper:

```ada
--  Private helper in the enum body; builds the detail list once.
function Build_Allowed_Value_Details return Args.Allowed_Value_Details is
   Details : Args.Allowed_Value_Details := Args.Allowed_Value_Detail_Vectors.Empty_Vector;
   Any     : Boolean := False;
begin
   for E in T'First .. T'Last loop
      if Length (Description_Of (E)) > 0 then
         Any := True;
      end if;
   end loop;

   if not Any then
      return Details;   --  no descriptions: renderer uses single-line form
   end if;

   for E in T'First .. T'Last loop
      Args.Allowed_Value_Detail_Vectors.Append
        (Details,
         (Label       => Representation_Of (E),
          Description => Description_Of (E)));
   end loop;
   return Details;
end Build_Allowed_Value_Details;
```

with the three overrides being trivial:

```ada
overriding
function Get_Allowed_Values_Detailed (Arg : Enum_Argument) return Args.Allowed_Value_Details is
   pragma Unreferenced (Arg);
begin
   return Build_Allowed_Value_Details;
end Get_Allowed_Values_Detailed;
--  (same body for Enum_Option and Enumeration_Environment_Variable)
```

Key properties:

- **Returns empty when no value has a description**, so even an enum entity
  falls back to the single-line `Get_Allowed_Values_Description` path
  (FUNC-CE-002 clause 2). The "at least one non-empty description" test lives
  here, in the producer, keeping the renderer's logic a simple emptiness
  check.
- **Label = `Representation_Of (E)`** (not `T'Image`, not the alias key),
  satisfying the requirement's label rule and composing with the
  representation/alias facets without touching them.
- **Declaration order** (`T'First .. T'Last`), matching the existing
  `Valid_Values_Description` ordering, so the single-line and multi-line forms
  list values in the same order.
- **Values without a description are still listed** with an empty
  `Description` field (FUNC-CE-002 clause 1: "Values without a description are
  still listed; their description column is simply empty").

The corresponding private declarations are added to
`aclida-cli-types-constrained-enumerations.ads` in each entity's private part,
next to the existing `Get_Allowed_Values_Description` override:

```ada
overriding
function Get_Allowed_Values_Detailed (Arg : Enum_Argument) return Args.Allowed_Value_Details;
--  … and identically for Enum_Option and Enumeration_Environment_Variable
```

(`Args` here is a rename of `Aclida.CLI.Arguments`, already withed by the
package.)

### 5.3 Renderer layout

> **Historical baseline (pre-W2-RL).**  The block below shows how the deleted
> `Format_Argument` (`aclida-cli-help.adb:603`) and `Format_Option_Or_Flag`
> (`:670`) rendered the detailed form.  The behaviour is implemented today by
> `Aclida.CLI.Help.Renderer.Render_Detailed_Block` (invoked for
> `Annot_Allowed_Values_Detailed` from `Render_Canonical_Entries`,
> `Render_Subcommand_Entries` and the other entry renderers) and by
> `Aclida.CLI.Help.Layout.Render_Definition_List`; the aligned-block logic and
> gutter rule are unchanged.

```ada
if Length (Allowed) > 0 then
   Result := Result & Spaces (Opt_Width)
           & Aclida.Style.Render (…, To_String_Type ("Allowed: ") & Allowed, Caps)
           & LF_S;
end if;
```

The new logic (design; a shared private helper `Render_Allowed_Block` is
recommended to avoid duplicating it in both formatters):

```
Details := Args.Get_Allowed_Values_Detailed (Arg.all);

if Length (Details) > 0 then
   --  Detailed per-value form (FUNC-CE-002 clause 1).
   1. Emit  Spaces (Opt_Width) & Render (Allowed_Annotation, "Allowed:") & LF
   2. Compute Label_Col := max over entries of Length (Label)
   3. For each entry (Label, Description):
        line := Spaces (Opt_Width + 2)                --  indent 2 under "Allowed:"
              & Render (Placeholder,  Label)
              & (if Length (Description) > 0
                 then Spaces (Label_Col - Length (Label) + 3)   --  gutter
                    & Render (Allowed_Annotation, Description)
                 else Empty_String)
              & LF
elsif Length (Allowed) > 0 then
   --  Existing single-line fallback, UNCHANGED (FUNC-CE-002 clause 2).
   Spaces (Opt_Width) & Render (Allowed_Annotation, "Allowed: " & Allowed) & LF
end if;
```

Rendered result (three-space gutter, labels padded to the longest label,
descriptions in the annotation style):

```
                            Allowed:
                              debug     Verbose diagnostic tracing
                              info
                              warning   Recoverable problems only
                              error
```

Layout decisions (all "implementation-defined" per the requirement, fixed here):

- **Header line `Allowed:`** on its own line (no trailing values), matching
  clap's `Possible values:` header; the compact `Allowed: a, b, c` is reserved
  for the fallback.
- **Per-value indent = `Opt_Width + 2`** — two columns deeper than the
  `Allowed:` header, using the same `Spaces` helper already in help.adb
  (`:44`). No new width constant; reuses `Aclida.Defaults.Config.Option_Width`.
  *Current state (Track 2 W5):* `Option_Width` was removed by config-v2
  (ADR-0037); the left column is sized from its content and capped by
  `Help_Layout.Left_Column_Cap_Percent`.
- **Label column width = longest label** among the entries (clap's rule,
  §3 finding 2), computed with `String_Types.Length` — backend-agnostic.
- **Gutter = 3 spaces** between the label column and the description, so a
  single-character-longer label never collides with its neighbour's text.
- **Empty descriptions render the label alone** (no trailing gutter/text).
- **Styling reuses existing styles** — `Help_Styles.Placeholder` for the
  label (already used for `<VALUE>`) and `Help_Styles.Allowed_Annotation` for
  the description text — so no new style entries are needed and colour/no-colour
  behaviour is inherited.

The `Allowed` single-line string (`Args.Get_Allowed_Values_Description
(Arg.all)`) is still computed and used for the `elsif` branch; nothing about
the legacy path changes.

## 6. SPARK Strategy

- **`Aclida.CLI.Arguments`** stays as-is categorization-wise (tagged types
  with SPARK limitations; no package-level `SPARK_Mode` pragma). The new
  `Allowed_Value_Detail` record, the `Allowed_Value_Detail_Vectors`
  instantiation, and the base `Get_Allowed_Values_Detailed` default are all
  ordinary declarations; the `Empty_Vector` default body is total and trivially
  provable. No new proof obligations of note.

- **`Aclida.CLI.Types.Constrained.Enumerations`** already "mixes" SPARK modes
  (the generic withs `Aclida.Errors`, formal containers, and uses tagged
  dispatch). The three new configuration operations
  (`Set_Value_Description` / `Clear_Value_Description` / `Description_Of` /
  `Reset_Descriptions`) are direct-index array reads/writes — the same shape
  as the already-accepted representation operations — and carry no new
  categorization burden. `Build_Allowed_Value_Details` iterates `T'First ..
  T'Last` with a bounded `Append`; if the formal-vector `Append`/`Length`
  round-trip raises a false alarm, a single localized
  `pragma Annotate (GNATprove, …)` is acceptable (mirrors the existing stance
  in the enum body). No proof required at spec time.

- **The help layer is split by SPARK mode.**  `Aclida.CLI.Help` (`.ads`) is
  `SPARK_Mode => On` and is **not** modified (the new primitive is declared on
  `Aclida.CLI.Arguments`, which help already withs).  The rendering code that
  consumes it lives in `Aclida.CLI.Help.Builder` (body `SPARK_Mode => Off`) and
  `Aclida.CLI.Help.Renderer` (body `SPARK_Mode => Off`, including
  `Render_Detailed_Block`), so it introduces no SPARK obligations.  The legacy
  `Format_Argument` / `Format_Option_Or_Flag` Off islands are historical.

- **Dispatch boundary.** `Get_Allowed_Values_Detailed` is a dispatching
  primitive; the framework proves only its own obligations (it calls the
  primitive, tests `Length (Details) > 0`, and indexes `1 .. Length` with the
  formal-vector `Element` precondition). Enum override bodies are the same
  kind of "generic-instantiation code outside the tight proof core" the
  package already contains.

## 7. Files to Touch (exhaustive)

| # | File | Change |
| 1 | `libs/cli/src/aclida-cli-arguments.ads` | Add `Allowed_Value_Detail` record, `Allowed_Value_Detail_Vectors` instantiation, `Allowed_Value_Details` subtype, and the `Get_Allowed_Values_Detailed` dispatching primitive (with empty-default doc). |
| 2 | `libs/cli/src/aclida-cli-arguments.adb` | Body of the base `Get_Allowed_Values_Detailed` returning `Empty_Vector`. |
| 3 | `libs/cli/src/aclida-cli-types-constrained-enumerations.ads` | Add `Value_Description_Array` (private part); add public `Set_Value_Description` / `Clear_Value_Description` / `Description_Of` / `Reset_Descriptions`; add the three `overriding Get_Allowed_Values_Detailed` declarations in the entities' private parts. |
| 4 | `libs/cli/src/aclida-cli-types-constrained-enumerations.adb` | Add `Value_Descriptions` state; bodies of the four new operations; `Build_Allowed_Value_Details` helper; three `Get_Allowed_Values_Detailed` override bodies. |
| 5 | `libs/cli/src/aclida-cli-help-builder.adb` + `libs/cli/src/aclida-cli-help-renderer.adb` | The Builder emits `Annot_Allowed_Values_Detailed` into the IR; the Renderer consults it and renders the aligned per-value list when non-empty, else keeps the single-line path (`Render_Detailed_Block`). The legacy `Format_Argument` / `Format_Option_Or_Flag` helpers this row originally named were deleted by W2-RL (A20). |
| 6 | `docs/requirements/02-functional/cli/constrained-enumerations.sdoc` | (Traceability only) mark FUNC-CE-002 In Progress / Implemented when Phase 6/7 land; no design change. |

Downstream artefacts produced by later phases (not "touched" by this design):
Phase 4 tests under `libs/cli/tests/src/`, a Phase 5 example update, and the
trace matrix. Build/verify via `alr build` in `libs/cli` and `alr run` in
`libs/cli/tests` — never `gprbuild`.

## 8. Dependencies

- **Zero new external / Alire dependencies.** The value-detail record and its
  vector reuse `SPARK.Containers.Formal.Unbounded_Vectors` (already withed by
  `Aclida.CLI.Arguments`) and `String_Types` (already withed everywhere).
- **No new inter-package `with`.** `Aclida.CLI.Help` already withs
  `Aclida.CLI.Arguments`; the enum generic already withs `Aclida.CLI.Arguments`
  and renames it. The new primitive is reachable through existing `with`s.
- **No dependency cycle.** The producer (`enumerations`) and consumer (`help`)
  both already depend on `arguments`; placing the record there keeps the arrow
  directions unchanged.

## 9. Risks and Open Questions

1. **Reset granularity.** §4.3 chooses a dedicated `Reset_Descriptions`
   distinct from `Reset_Representation_Configuration`, to honour the
   "facets compose independently" clause. *Alternative:* an umbrella
   `Reset_All_Configuration` that clears representation + aliases +
   descriptions for test convenience. *Recommendation:* keep the three resets
   independent (representation reset exists; alias reset is currently absent;
   add description reset). If the test suite wants a one-call clean slate,
   introduce `Reset_All_Configuration` as an *additive* convenience later,
   never by overloading the existing representation reset. Flag for Phase 3.

2. **`Get_Allowed_Values_Detailed` vs. folding into the existing primitive.**
   We add a *second* allowed-values primitive rather than changing
   `Get_Allowed_Values_Description`'s return type. This keeps the legacy
   single-line contract (and its many existing callers/tests) byte-stable and
   makes the fallback a pure emptiness check. *Risk:* two primitives that must
   stay in sync (same value order, same labels). *Mitigation:* both derive
   from `Representation_Of` over `T'First .. T'Last`; a Phase 4 test asserts
   the multi-line labels equal the split single-line list.

3. **Unbounded vector in the argument model.** Introducing
   `Allowed_Value_Detail_Vectors` into `Aclida.CLI.Arguments` adds a formal-
   container instantiation to a foundational package. *Risk:* marginal
   compile-time / elaboration surface. *Mitigation:* the package already
   instantiates `String_Type_Vectors`; the new one is the same substrate. If
   elaboration ordering bites, the vector type can move to a tiny leaf package
   `Aclida.CLI.Arguments.Allowed_Values` withed by both producer and consumer
   — noted so Phase 3 can pivot without redesign.

4. **Sensitive enum entities.** `Enumeration_Environment_Variable` can be
   `Sensitive`. Descriptions are static, developer-authored help text (never
   runtime values), so they are safe to display; but Phase 3 should confirm
   the renderer does not suppress the whole allowed block for sensitive
   entities today (it does not — sensitivity redacts *values*, not the
   allowed-value catalogue). No redaction path is added for descriptions.

5. **Terminal wrapping of long descriptions.** clap wraps per-value help to
   the terminal width and hangs the continuation under the description column
   (`help_template.rs:696-703`). This spec renders each `(label, description)`
   on one line without wrapping, matching the current single-line `Allowed:`
   behaviour (which also does not wrap). *Recommendation:* accept non-wrapping
   for v1; a follow-up may add wrapping consistently across the whole help
   renderer rather than only for this facet. Flagged, not scoped here.

6. **Requirement-signature fidelity.** FUNC-CE-002's illustrative signatures
   omit any reset operation; §4.3 adds `Reset_Descriptions`, which is
   consistent with the requirement's intent (parallel to representation, which
   *does* have a reset) but is an addition beyond the literal statement. This
   is within the "exact list layout is implementation-defined" latitude and
   the "parallel to the existing per-value representation operations" wording;
   noted for the Phase 1 requirement owner in case they want the reset
   enumerated explicitly.

## Addendum: Help IR Pipeline Path

*(Added during Phase 7 validation.)*

The original spec identified only the legacy formatter
`aclida-cli-help.adb` (`Format_Argument` / `Format_Option_Or_Flag`,
helper `Render_Allowed_Block`) as the rendering site to extend. During
validation it was found that the REAL `--help` output for normal
applications flows through the **help IR pipeline**, not the legacy
formatter:

```
Root.Generate_Help
  -> Help.Builder.Build_Help_Document   (constructs the typed IR)
  -> Help.Renderer.Render               (inline / canonical rendering)
       -> Help.Layout.Render_*          (width-aware definition-list rendering)
```

Because that path was never updated in Phase 6, options such as
`help_demo`'s `--log-level` still rendered the single-line
`Allowed: debug, info, warning, error` fallback even though per-value
descriptions were registered.

### IR change

A new annotation kind was added to `Aclida.CLI.Help.Annotation_Kind`:

- `Annot_Allowed_Values_Detailed` — carries the structured details in its
  own record variant `Details : Aclida.CLI.Arguments.Allowed_Value_Details`
  (a vector of `(Label, Description)` pairs), rather than smuggling a
  pre-formatted multi-line string through the existing `Text` component.
  This keeps the IR philosophy intact: each renderer aligns and styles the
  block itself.

`Annotations_Equal` (the user-defined `"="` for the formal
`Annotation_Vectors`) was extended to compare the two detail vectors
element-by-element (`Label` + `Description`) via a new `Details_Equal`
helper in `aclida-cli-help.adb`. The default discriminant stays
`Annot_Default_Value`, so default-initialisation and the formal-container
rules are unchanged.

### Producer

`Help.Builder.Build_Annotations` now calls
`Args.Get_Allowed_Values_Detailed (Arg.all)` first. When it returns a
non-empty vector it appends an `Annot_Allowed_Values_Detailed`
annotation; otherwise it falls back to the previous single-line
`Annot_Allowed_Values` behaviour. `Max_Annotations_Per_Entry` is still
respected.

### Consumers

- `Help.Renderer` (`Annotation_Text` returns `Empty_String` for the new
  kind so it is not folded into the inline annotation join; a dedicated
  `Render_Detailed_Block` / `Detailed_Allowed_Block` pair emits the aligned
  block on its own lines after each option/positional/env entry).
- `Help.Layout` (`Render_Annotation` handles the new kind via a new
  `Render_Allowed_Detailed` procedure using `Append_Annotation_Line`, one
  line per value at `Ann_Indent + 2`).

Both consumers reproduce the legacy `Render_Allowed_Block` layout: an
`Allowed:` header, then one line per value whose label (Placeholder style)
is padded to the longest label plus a three-space gutter, followed by the
description (Allowed_Annotation style). Descriptions are not re-wrapped,
consistent with §5 note 5.

A pipeline-level regression test
(`libs/cli/tests/src/aclida_enum_description_help_tests.{ads,adb}`)
renders help through `Root.Generate_Help` and asserts the descriptions and
labels appear for a described enum option, and that an enum option with no
descriptions still renders the single-line `Allowed:` fallback.
