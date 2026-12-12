# Technical Specification: Typed Standalone Environment Variables

**Requirements:** FUNC-ENV-001 .. FUNC-ENV-013, FUNC-CE-001
**Roadmap ID:** TYPED-ENV-VARS (tier T3)
**Date:** 2026-05-29
**Status:** Implemented (roadmap TYPED-ENV-VARS done)

> This is a DESIGN document. It informs the Phase-3 `.ads` files but is not itself
> Ada source. Identifiers are illustrative; final names are fixed in Phase 3.
> Where a concrete existing signature could not be re-read from source during
> drafting (see Risk R-7), the design is grounded in the requirement text's
> "Existing infrastructure reused" inventory and must be reconciled against the
> actual `.ads`/`.adb` when writing Phase 3.

---

## 1. Overview

A standalone environment variable is a value that an application reads *only* from
the process environment (or a declared default) — it never has a command-line
token. Today Aclida supports the *option-bound* env fallback (FUNC-SHELL-002): an
`Option`/`Argument`/`Flag` that ALSO consults an env var and renders an inline
`[env: NAME]` annotation. This feature adds the orthogonal *standalone* case as a
first-class member of the polymorphic argument hierarchy (ADR-0011):

```mermaid
classDiagram
    class Abstract_Argument {
        <<abstract>>
    }
    class Argument
    class Option
    class Flag
    class Environment_Variable
    note for Abstract_Argument "Aclida.CLI.Arguments, existing root"
    note for Environment_Variable "NEW: sibling, no CLI token"
    Abstract_Argument <|-- Argument
    Abstract_Argument <|-- Option
    Abstract_Argument <|-- Flag
    Abstract_Argument <|-- Environment_Variable
```

As implemented, `Option` derives from `Argument` (`type Option is new
Argument`), as in ADR-0011.

Design pillars, all reusing existing infrastructure rather than adding parallel
paths:

* **Type identity, not a marker.** `Environment_Variable is new Abstract_Argument
  with private`. The binding phase and help builder dispatch on the type via
  standard Ada tagged dispatch; there is no boolean "is-env" flag to inspect
  (FUNC-ENV-002, FUNC-ENV-010).
* **Metadata reuse.** All env-relevant state is already on `Abstract_Argument`
  (confirmed in `aclida-cli-arguments.ads`): `Set_Env_Name`/`Get_Env_Name`/
  `Is_Env_Explicit`, `Set_Sensitive`/`Is_Sensitive`, `Set_Allow_Empty_Env`/
  `Has_Allow_Empty_Env`, `Set_Group_ID`/`Get_Group_ID`, `Set_Category`/
  `Get_Category`, `Set_Hidden`/`Is_Hidden`, `Set_Arity`/`Get_Arity`,
  `Set_Value_Source`/`Get_Value_Source`, `Set_Description`/`Get_Description`.
  `Environment_Variable` adds **no new fields** to the root.
* **Conversion reuse.** Per-family concrete types live in the existing
  `Aclida.CLI.Types.Constrained.*` generics and route through the same
  `Add_Value_From_String` / `Parse_Results` pipeline used for CLI binding
  (ADR-0009, FUNC-ENV-006). No second conversion path.
* **Parse-time resolution.** Resolution happens during the parser binding phase
  (FUNC-ENV-013) so values and `Value_Source` are ready before handler
  invocation, accessible through the captured-handle pattern (ADR-0015,
  FUNC-HCAA-001..005).
* **General enum aliases.** FUNC-CE-001 adds `Add_Alias_For` to the constrained
  Enumerations generic — a general type-system capability whose first consumer is
  Boolean env parsing (FUNC-ENV-007), but available to any enum arg/option.

---

## 2. Affected Packages

| Package | File(s) | Change |
|---|---|---|
| `Aclida.CLI.Arguments` | `.ads`/`.adb` | Add `Environment_Variable is new Abstract_Argument with private` + its tag-only concrete framing. No new root fields. |
| `Aclida.CLI.Types.Constrained.Integers` | `.ads`/`.adb` | Add `Integer_Environment_Variable is new ...Environment_Variable with private` + `Create_Environment_Variable` factory (+ typed default overload). Reuse existing string→typed conversion helper. |
| `...Constrained.Floats` | `.ads`/`.adb` | `Float_Environment_Variable` + factory. |
| `...Constrained.Fixed_Point` | `.ads`/`.adb` | `Fixed_Point_Environment_Variable` + factory. |
| `...Constrained.Modular` | `.ads`/`.adb` | `Modular_Environment_Variable` + factory. |
| `...Constrained.Strings` | `.ads`/`.adb` | `String_Environment_Variable` + factory. |
| `...Constrained.Enumerations` | `.ads`/`.adb` | `Enumeration_Environment_Variable` + factory; **plus** `Add_Alias_For` + alias storage + lookup integration (FUNC-CE-001). |
| `...Constrained.Booleans` (NEW child, or Boolean helpers in Enumerations) | `.ads`/`.adb` | Boolean env convenience over `Enumerations (Boolean)`: value-mode + presence-mode factories, default alias groups (numeric/yes-no/on-off), `Presence_Means`. |
| `Aclida.CLI.Commands.Root_Command` | `.ads`/`.adb` | Add `Add_Environment_Variable` (+ optional per-command overload); internal env-entity vector; feed entities to help builder + binding driver; opt-in API to also list option-bound env vars in the section. |
| `Aclida.CLI.Help` + `Help.Builder` + `Help.Renderer` | mostly `.adb` | Populate `Section_Environment_Variables` from standalone entities by type dispatch; category grouping via `Section_Group`; per-entry annotations; sensitive masking; hidden filtering; default placement before `Section_Epilogue`. |
| Parser binding phase (`Aclida.CLI.Parsing.Parser` and/or `Root_Command.Run`) | `.adb` | Invoke standalone-env binding for each registered `Environment_Variable` after CLI token binding, before validation. |
| `Aclida.CLI.Environment` | — | **Reused unchanged**: `Read`, `Env_Reading`, `Env_Source`, `Decode_Multi_Value`. (SPARK_Mode Off — process env access.) |
| `Aclida.CLI.Arity` | — | **Reused unchanged**: `Required_Single_Arity`, `Optional_Single_Arity`, `One_Or_More`, `At_Least`, `In_Range`, `Zero_Or_More`, `Validate_Arity`, `Delimiter_Spec`. |
| `Aclida.CLI.Value_Source` | — | **Reused unchanged**: `Environment`, `Default`, `Unset`. |
| `Aclida.CLI.Validation.Typed_Rules` | — | **Reused unchanged**; env entities participate as ordinary `Argument_Access` operands. |

No new Alire crate dependencies (see §6).

---

## 3. Type Design

### 3.1 The `Environment_Variable` root extension

In `Aclida.CLI.Arguments`, sibling to `Argument`/`Option`/`Flag`:

```ada
type Environment_Variable is new Abstract_Argument with private;
```

`Environment_Variable` exists to carry a distinct tag. It overrides the
hierarchy's dispatching predicates so the rest of the framework needs no special
casing:

* `Is_Required` / `Is_Variadic` / `Get_Arity` — inherited (arity-driven, §3.4).
* It has **no** CLI short/long name; `Get_Name` returns the env var name
  (stored via `Set_Env_Name`). It is never matched against CLI tokens because the
  parser's token-matching loop only considers `Argument`/`Option`/`Flag` tags.

No new instance fields are introduced on the root: all env metadata already
exists on `Abstract_Argument` (§1).

### 3.2 Per-family concrete types

Each constrained generic gains one concrete env type derived from
`Environment_Variable`, alongside the existing CLI-oriented concrete type:

```ada
--  in Aclida.CLI.Types.Constrained.Integers (Constrained_Type is range <>)
type Integer_Environment_Variable is
   new Aclida.CLI.Arguments.Environment_Variable with private;
--  analogously: Float_/Fixed_Point_/Modular_/Enumeration_/String_Environment_Variable
```

These derive from `Environment_Variable` (declared in `Aclida.CLI.Arguments`),
which the constrained packages already `with`. No dependency cycle: `Arguments`
does not depend on the constrained packages.

**Shared typed payload.** Within each generic there are now two concrete entity
shapes that need the same typed value + the same string→typed conversion:
the existing CLI concrete type and the new env concrete type. The conversion
logic (the body of `Add_Value_From_String`, range/validator application,
multi-value collection) MUST be factored into a non-dispatching helper that both
overridings call, so the env case is byte-for-byte identical to the CLI case
(FUNC-ENV-006). This is the single most important implementation invariant of the
feature. (See Risk R-1.)

### 3.3 Boolean as an Enumerations instantiation

Boolean env vars are an instantiation `Enumerations (Boolean)` (FUNC-ENV-002,
FUNC-ENV-007), NOT a bespoke literal table. Canonical images `"true"`/`"false"`
match case-insensitively via the existing enum image path; the default alias
groups are registered through `Add_Alias_For` (§3.5):

* numeric `1`/`0`, yes-no `yes`/`no`, on-off `on`/`off` — each group toggleable.
* single-char `t`/`f`, `y`/`n` are **never** registered by default.

A dedicated convenience package (proposed `Aclida.CLI.Types.Constrained.Booleans`,
Risk R-3) wraps `Enumerations (Standard.Boolean)` and exposes the two modes
(§4.3).

### 3.4 Arity-driven semantics (FUNC-ENV-005)

Required/optional/multi-value is expressed purely through `Aclida.CLI.Arity`,
reusing the constants already in `Aclida.CLI.Arguments`:

| Intent | Arity | Default allowed? | `Is_Set` when absent |
|---|---|---|---|
| Mandatory single | `Required_Single_Arity` (`Exactly (1)`) | No (Risk R-9) | error Result |
| Optional single | `Optional_Single_Arity` (`Zero_Or_One`) | Yes | `False` (no default) / `True` (default applied) |
| Multi (mandatory) | `One_Or_More` / `At_Least (N)` / `In_Range (Min,Max)` | per arity | error if below min |
| Multi (optional) | `Zero_Or_More` | Yes | `False` |

Arity enforcement uses the same `Validate` / `Validate_Arity` dispatch as CLI
arguments; `Is_Required`/`Is_Variadic` are derived from the arity, not a separate
flag.

### 3.5 Enumeration aliases (FUNC-CE-001)

Added to the Enumerations generic. Storage: a per-instance association from a
case-folded alias string to an `Enum_Type` value, held on the concrete record
(shared by the option-derived and env-derived concrete types). A SPARK formal
ordered map keyed by a normalised (case-folded) UTF-8 string is the natural fit.

```ada
procedure Add_Alias_For
  (Entity : Aclida.CLI.Arguments.Argument_Access;   --  captured handle
   Value  : Enum_Type;
   Alias  : Aclida.UTF_8.UTF_8_String);
--  Pre  (registration-time): Alias not already bound to a different value
--                            in this instance (Risk R-5).
```

Resolution is folded into the existing conversion step (so validators/ranges see
the resolved typed value, never the raw alias):

1. Try canonical Ada image, case-insensitive (existing behaviour).
2. On miss, try the registered alias map, case-insensitive.
3. Hit → success `Result` with the `Enum_Type`; miss → error `Result`.

Lookup order between (1) and (2) is implementation-defined but must be
deterministic per instance (FUNC-CE-001).

---

## 4. Interface Design

### 4.1 Factories (per family) — FUNC-ENV-002

Every constrained family exposes a uniformly named factory returning the
class-wide handle, mirroring the existing `Create_Argument`/`Create_Option`
pattern:

```ada
function Create_Environment_Variable
  (Name            : Aclida.UTF_8.UTF_8_String;         --  -> Set_Env_Name, Is_Env_Explicit => True
   Description     : Aclida.UTF_8.UTF_8_String := "";
   Arity_In        : Aclida.CLI.Arity.Arity := Optional_Single_Arity;
   Group_ID        : Aclida.UTF_8.UTF_8_String := "";
   Category        : Aclida.CLI.Arguments.Category_Access := null;
   Hidden          : Boolean := False;
   Sensitive       : Boolean := False;
   Allow_Empty_Env : Boolean := False)
   return Aclida.CLI.Arguments.Argument_Access;

--  typed-default overload (optional entities only):
function Create_Environment_Variable
  (Name : Aclida.UTF_8.UTF_8_String; Default : Constrained_Type; ... )
   return Aclida.CLI.Arguments.Argument_Access;
```

The body allocates the family's env concrete type, applies the setters above,
and returns the handle. `Name` is stored via `Set_Env_Name` (which sets
`Is_Env_Explicit => True`, so the `Set_Env_Prefix` derivation never applies to
standalone entities). For multi-value families the `Delimiter_Spec` is carried on
the arity (`Aclida.CLI.Arity`) just as for CLI variadics.

### 4.2 Registration — FUNC-ENV-002

`Aclida.CLI.Commands.Root_Command` does **not** currently expose `Add_Environment_Variable`
(confirmed against `aclida-cli-commands-root_command.ads`). It is added,
distinct from `Add_Argument`/`Add_Option`:

```ada
procedure Add_Environment_Variable
  (Root : Root_Command_Access; Var : Aclida.CLI.Arguments.Argument_Access);

--  optional per-command overload (Risk R-2), mirroring Add_Option:
procedure Add_Environment_Variable
  (Root       : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Var        : Aclida.CLI.Arguments.Argument_Access);
```

Internally the root stores env entities in their own vector (declaration order
preserved, FUNC-ENV-013). Keeping them in a dedicated vector — rather than the
existing custom-arg vector behind `Get_Custom_Arg` — keeps CLI token matching
untouched and lets the binding driver and help builder iterate env entities
without filtering by tag. (A precondition may assert `Var.all in
Environment_Variable'Class`.)

### 4.3 Boolean modes — FUNC-ENV-007

Two mutually exclusive modes, made mutually exclusive *by construction* via two
constructors (Risk R-3 covers the naming choice):

```ada
--  Value-parsing mode (default): canonical true/false + toggleable alias groups
function Create_Environment_Variable
  (Name              : Aclida.UTF_8.UTF_8_String;
   Description       : Aclida.UTF_8.UTF_8_String := "";
   Arity_In          : Aclida.CLI.Arity.Arity := Optional_Single_Arity;
   Enable_Numeric    : Boolean := True;     --  1/0
   Enable_Yes_No     : Boolean := True;     --  yes/no
   Enable_On_Off     : Boolean := True;     --  on/off
   ... common metadata ...)
   return Aclida.CLI.Arguments.Argument_Access;

--  Presence-based mode (opt-in): existence, not content, drives the value
function Create_Presence_Environment_Variable
  (Name                : Aclida.UTF_8.UTF_8_String;
   Presence_Means : Boolean;            --  no default: caller must choose
   Description         : Aclida.UTF_8.UTF_8_String := "";
   Allow_Empty_Env     : Boolean := False;
   ... common metadata ...)
   return Aclida.CLI.Arguments.Argument_Access;
```

`Presence_Means` is the exact, mandated parameter name. `True` =
FORCE_COLOR-style (present/non-empty ⇒ `"true"`, unset ⇒ `"false"`); `False` =
NO_COLOR-style (present/non-empty ⇒ `"false"`, unset ⇒ `"true"`). With
`Allow_Empty_Env => True`, an `Empty` reading counts as "present". In both modes
the binding phase ultimately routes a canonical `"true"`/`"false"` string through
`Add_Value_From_String` — there is no pipeline bypass (§4.4 step 3).

### 4.4 Binding-phase resolution flow — FUNC-ENV-013

For each registered `Environment_Variable` entity, in declaration order, the
binding driver performs:

1. `R := Aclida.CLI.Environment.Read (Get_Env_Name (Entity))` →
   `Env_Reading` discriminated by `Env_Source` ∈ {`Unset`, `Empty`, `Present`}.
2. Apply Unset/Empty/Present semantics (FUNC-ENV-004): `Empty` is folded to
   `Unset` unless `Has_Allow_Empty_Env (Entity)`.
3. Produce the raw string to convert:
   * **Value-parsing mode** (all non-Boolean families + Boolean value-mode):
     `Present` (or `Empty` when allowed) ⇒ use the raw value; `Unset` with a
     declared default ⇒ use the default string; `Unset` without default ⇒
     skip to step 5 (records `Unset`) or error if mandatory.
   * **Boolean presence mode**: synthesize `"true"`/`"false"` from
     `Presence_Means` × `Env_Source` × `Has_Allow_Empty_Env` (§4.3). A
     synthesized value is ALWAYS produced (so presence-mode mandatory entities
     never fail purely from absence).
   * **Variadic** (FUNC-ENV-009): call `Environment.Decode_Multi_Value (Raw,
     Delimiter)` to split into a `String_Type_Vectors.Vector`, then run step 4
     per element, in order.
4. `Add_Value_From_String (Entity.all, Raw_Or_Synth)` — the ADR-0009 conversion +
   range/validator pipeline (FUNC-ENV-006). For variadics, accumulate; on the
   first failing element return an error `Result` naming the variable and the
   element (no partial vector).
5. `Set_Value_Source (Entity.all, ...)`: `Environment` (incl. presence
   synthesis), `Default`, or `Unset`.
6. `Validate` (arity + mandatory/optional, FUNC-ENV-005) →
   `Validate_Arity` for variadics.
7. Propagate any error `Result` (FUNC-ENV-003); abort the pipeline before
   validation/handler.

Ordering: env binding runs **after** CLI token binding and **before** the
validation phase and handler dispatch (FUNC-ENV-013 leaves the relative order a
tech-spec decision; this is the chosen order). Because `Aclida.CLI.Environment`
is SPARK_Mode Off, the driver loop is itself SPARK_Mode Off (§5, Risk R-7).

By handler invocation each entity exposes, through its captured handle:
`Is_Set`, `Has_Value`/`Get_Value` (typed, from the family generic), and
`Get_Value_Source`.

### 4.5 Help section — FUNC-ENV-010

The help IR already provides `Section_Environment_Variables` (a `Section_Kind`
value), `Section_Group` (`Title`/`Description`/`Display_Priority`/`Entries`),
`Definition_Entry`, and the `Annotation_Kind` values `Annot_Default_Value`,
`Annot_Arity`, `Annot_Allowed_Values`, `Annot_Env` (confirmed in
`aclida-cli-help.ads`). `Help.Builder` is extended to:

* Gate on `Get_Env_Section_In_Help (Root)` (existing toggle).
* **Default content = standalone entities only**, selected by dispatching on the
  `Environment_Variable` tag (no marker inspection). Option-bound (FUNC-SHELL-002)
  vars keep their inline `Annot_Env` `[env: NAME]` annotation and do NOT appear
  here by default — resolving the previous "env-name → option summary" purpose of
  this section into "standalone entities" (behavioural note, Risk R-10).
* Build the section as a `Content_Group_List`: one `Section_Group` per
  `Get_Category`, ordered by `Set_Option_Category_Display_Priority` with the
  uncategorised group first (existing group-ordering policy); category text via
  `Set_Option_Category_Description` (*current state, Track 2 W5:* that setter
  does not exist; the text is the `Description` of the
  `Category_Description` the entity references). The section's free-form
  `Description` field
  carries the optional "additional info" line.
* Per entry (`Definition_Entry`): left column `NAME <PLACEHOLDER>` —
  `<NAME>` for `Required_Single_Arity`, `[TYPE]` otherwise; right column =
  description; `Annot_Default_Value` when a default exists; `Annot_Arity`
  `[Required]` for mandatory; `Annot_Allowed_Values` (`Allowed: <range>` for
  numerics, `Allowed values: a,b,c` for enums/Boolean); a special-note line
  (e.g. "Empty values treated as true") for presence-mode + `Allow_Empty_Env`.
* `Is_Hidden` entities omitted; `Is_Sensitive` entities render name/description/
  placeholder/required-status only, with NO value/default/secret-revealing
  annotation (a `[sensitive]` note may be appended, Risk R-6).
* **Default placement**: immediately before `Section_Epilogue`; reorderable via
  `Set_Section_Order`.
* **Opt-in**: a root-level switch additionally renders option-bound env vars in a
  reserved category within this section (front by default, repositionable/hideable
  via the existing category display-priority/hide mechanisms); the inline
  `Annot_Env` annotations are unchanged and intentionally coexist.

### 4.6 Constraints — FUNC-ENV-012

No new constraint machinery. `Set_Group_ID` puts an env entity into a constraint
group; `Add_Constraint (Root, Rule : Typed_Rule)` accepts rules whose operands are
the env entities' `Argument_Access` handles. `Typed_Rules.Evaluate` already
operates on captured handles via its `Is_Present`/`Get_Value` callbacks
(FUNC-VCAR-001), and the constraint system "does not distinguish entity origin",
so env-vs-env and env-vs-CLI constraints work unchanged. Value-based helpers
(`When_Value_Requires`, `When_Less_Than_Forbids`, …) apply because the env
concrete types carry the same typed value as CLI options. Constraints evaluate at
the existing validation phase, after binding, before the handler.

---

## 5. SPARK Strategy

Baseline: ADR-0003 targets SPARK Gold for the core. This feature follows the
posture already established by the units it touches; it deliberately does NOT
push new proof obligations into SPARK_Mode Off territory beyond what process-env
access inherently requires.

**SPARK_Mode On (kept On):**

* `Aclida.CLI.Arguments` spec — `Environment_Variable` is declared with the same
  posture as `Abstract_Argument` ("Compatible; tagged types have SPARK
  limitations"). Adding a tagged derivation introduces no new Off requirement at
  the spec level.
* `Aclida.CLI.Help` IR and `Help.Builder`'s pure IR construction stay On (the
  package is `with SPARK_Mode`); iteration over entities through `Argument_Access`
  uses the same already-accepted pattern as the existing builder (`Get_Custom_Arg`
  returns `Argument_Access`).
* `Aclida.CLI.Arity` arithmetic (`Validate_Arity`, range checks) stays On.
* Enumeration **alias lookup** (pure, case-folded string comparison over a SPARK
  formal map) stays On. Alias *registration* through an `Argument_Access` handle
  dereferences an access value and is the one alias operation that drops to Off
  (or is isolated in an Off island).

**SPARK_Mode Off (justified):**

* `Aclida.CLI.Environment` — already Off; reads `Ada.Environment_Variables`
  (external interaction). Unchanged.
* **Standalone-env binding driver** — because it calls `Environment.Read`, the
  loop is Off (or wraps the `Read` calls in an Off island). It also dispatches
  through `Argument_Access` and invokes `Add_Value_From_String` on a class-wide
  value, matching the existing FUNC-SHELL-002 binding posture.
* **Factory bodies** (`Create_Environment_Variable`, the Boolean constructors) —
  allocate via `new` (return `Argument_Access`); allocators are Off, exactly as
  the existing `Create_Argument`/`Create_Option` bodies.
* **Typed_Rules / constraint evaluation** — `Aclida.CLI.Validation.Typed_Rules`
  is "SPARK Status: N/A" (access-typed `Condition`/`Effect` refs). Env
  participation inherits that; no change.

**Net:** the feature adds no SPARK_Mode Off unit that wasn't already Off for the
same reason in the CLI-binding path. The conversion core remains the single
shared helper (§3.2), so whatever proof level the constrained generics already
achieve for CLI binding is inherited unchanged for env binding. Per-unit SPARK
annotations and any `pragma Annotate` justifications are finalised in Phase 3 and
should reuse the wording already present in the touched packages.

---

## 6. Dependencies

* **No new Alire crate dependencies.** Everything is built from existing units:
  `anystrings` (`String_Type`), `sparklib` (SPARK formal containers used for the
  alias map and the env-entity vector), `Aclida.Results`, `Aclida.CLI.Arity`,
  `Aclida.CLI.Value_Source`, `Aclida.CLI.Environment`,
  `Aclida.CLI.Types.Constrained.*`, `Aclida.CLI.Help(.Builder/.Renderer)`,
  `Aclida.CLI.Commands.Root_Command`, `Aclida.CLI.Validation.Typed_Rules`.
* **Internal build-order / `with` additions:** the constrained generics already
  `with Aclida.CLI.Arguments`, so deriving from `Environment_Variable` adds no new
  clause. `Root_Command` already `with`s `Arguments`, `Help`, `Typed_Rules`. The
  proposed `Constrained.Booleans` child `with`s `Constrained.Enumerations`.
* **Prerequisite ordering:** FUNC-CE-001 (`Add_Alias_For`) must land before the
  Boolean value-mode work (FUNC-ENV-007), since Boolean parsing is defined in
  terms of it.
* No dependency cycles introduced (`Arguments` remains a leaf relative to the
  constrained packages).

---

## 7. Error Handling

All failures use the `Aclida.Results` Result pattern; the binding phase raises no
exceptions (FUNC-ENV-003). Specifically:

* A malformed `Present` value is never silently dropped and never replaced by a
  default or zero value — it yields an error `Result` (FUNC-ENV-003).
* Error messages name the variable, the offending raw value, and the reason
  (FUNC-ENV-008), e.g. `Environment variable SERVER_PORT="abc" could not be
  parsed as a valid integer.` Boolean misses enumerate accepted tokens. Mandatory
  absence: `Environment variable DATABASE_URL is not set (required).`
* **Sensitive** entities (`Is_Sensitive`): the raw value is omitted from every
  message/diagnostic/log (FUNC-ENV-011) — e.g. `APP_TOKEN: value is set but
  failed validation.` The framework does not cache or log the raw string beyond
  the conversion step.
* Variadic decoding reports the first failing element and the source variable;
  no truncated/partial vector is returned (FUNC-ENV-009).
* Errors surface at the same pipeline point as CLI parse errors, giving
  consistent ordering and formatting (FUNC-ENV-003/008).

The message-construction site must consult `Is_Sensitive` *before* interpolating
any value — this is a security property, audited independently (FUNC-ENV-011).

---

## 8. Risks and Open Questions

| # | Item | Decision / Status |
|---|---|---|
| R-1 | **Shared payload across two concrete types** per constrained generic (CLI vs env). Risk of conversion divergence if duplicated. | **OPEN (implementation)**: Factor conversion into one non-dispatching helper called by both overridings of `Add_Value_From_String`. Reviewer: "do the best approach." Confirm exact existing concrete-type structure in `…-integers.adb` at Phase 3. |
| R-2 | **`Add_Environment_Variable` scope**: root-only vs per-command overload. | **DECIDED: root-only.** No per-command overload. |
| R-3 | **Boolean constructor shape & package placement**: one factory with a mode discriminant vs two factories; dedicated `Constrained.Booleans` vs folding into `Enumerations`. | **DECIDED: two factories** (`Create_Environment_Variable` value-mode, `Create_Presence_Environment_Variable` presence-mode) in a dedicated `Constrained.Booleans` child package. |
| R-4 | **Registration name** (`Add_Environment_Variable`). | **DECIDED: `Add_Environment_Variable`** (full name per coding style; `Add_Env_Var` eliminated). |
| R-5 | **`Add_Alias_For` operand type & conflict handling**. | **DECIDED: `Argument_Access` operand + registration-time precondition** for alias conflicts. |
| R-6 | **Sensitive annotation**: no `Annot_Sensitive` kind exists. | **DECIDED: extend `Annotation_Kind`** with a new `Annot_Sensitive` value in `Aclida.CLI.Help`. |
| R-7 | **Binding-driver placement & SPARK boundary + env access via anystrings**. | **DECIDED: confirmed.** Env access routes through `Aclida.CLI.Environment.Read` which delegates to `String_Types` (anystrings `Environment_Value`/`Environment_Exists`, renamed to `Get_Env`/`Env_Exists` in `Standard_Strings`). Driver placed next to FUNC-SHELL-002 binding in SPARK_Mode Off region. Verify binding location at Phase 3. |
| R-8 | **`Section_Environment_Variables` semantics change**: standalone-only default replaces old "env-name → option summary." | **SIGNED OFF: no impact** (framework not yet released). Opt-in for option-bound vars retained. |
| R-9 | **Mandatory entity must not declare a default** (FUNC-ENV-005). | **DECIDED: precondition violation** at registration time. |
| R-10 | **Empty + numeric/enum** (`Allow_Empty_Env => True`): `""` reaches conversion and fails. | **CONFIRMED: intelligible error message required.** Documentation note only. |
| R-11 | **Arity names/location (orchestrator-verified against source)**: `Required_Single_Arity`/`Optional_Single_Arity` are constants in `Aclida.CLI.Arguments`, NOT `Aclida.CLI.Arity`. `Aclida.CLI.Arity` exposes Arity-returning constructors `Required`/`Optional`/`One_Plus`/`Any_Count` + `Exactly`/`At_Least`/`At_Most`/`In_Range`; `One_Or_More`/`Zero_Or_More` are `Arity_Kind` literals, not constructors. | Phase 3 MUST use the correct package-qualified names (§2 table and §3.4 cite the wrong home/names). Naming reconciliation only; design unaffected. |
| R-12 | **Enumerations already has a representation facility (orchestrator-verified)**: the generic provides `Configure_Representation`/`Set_Value_Representation`/`Representation_Of` (prefix/suffix/separator + explicit per-value rep); existing string→enum matching uses the configured representation, not raw `T'Image`. | Phase 3 FUNC-CE-001 (§3.5) MUST define precedence among configured representation, canonical image, and `Add_Alias_For` aliases, and integrate alias lookup with `Representation_Of` — not just `T'Image`. |

None of the approved requirements appear technically infeasible; the open items
above are API-shape and placement decisions left explicitly to the tech-spec, plus
the FUNC-ENV-010 behavioural-change flag (R-8) that warrants reviewer
acknowledgement.

---

## 9. Framework Survey

How the five reference frameworks expose typed environment-variable reads, and how
Aclida's standalone design relates.

### clap (Rust)
Env is an *attribute of an arg*: `Arg::new("port").env("PORT").value_parser(...)`
or derive `#[arg(env = "PORT")]` (behind the `env` cargo feature). Typing comes
from `value_parser`/`FromStr`; CLI value wins over env (precedence ladder). There
is **no standalone env-only entity** — every env read is bound to an arg that also
has a CLI form. Booleans use `ArgAction::SetTrue`/`value_parser(BoolishValueParser)`
which accepts a clap-defined truthy set. → This is Aclida's **FUNC-SHELL-002**
model, not FUNC-ENV.

### click (Python)
`@click.option("--x", envvar="X", type=INT)` plus `auto_envvar_prefix`. Typing via
`type=` (`INT`, `Choice`, `BOOL`, …); `multiple=True` reads a list. click's `BOOL`
ParamType is a strong precedent for FUNC-ENV-007: it accepts (case-insensitively)
`1/0`, `true/false`, `yes/no`, `on/off`, `t/f` — Aclida deliberately *excludes*
single-char `t/f`,`y/n` by default (FUNC-ENV-007). Like clap, env is attached to a
parameter that also has a CLI form; no first-class standalone entity. click's
`Choice` is the analogue of Aclida's constrained Enumerations, and its
case-insensitive matching motivates FUNC-CE-001 aliases.

### cobra (Go) + viper
Cobra alone has no env support; the idiomatic pairing is **viper**:
`viper.SetEnvPrefix`, `viper.AutomaticEnv`, `viper.BindEnv("port")`, then typed
getters `GetInt`/`GetBool`/`GetString`/`GetStringSlice`. Crucially, `BindEnv` +
`GetInt` is a **standalone typed env read** decoupled from any flag — the closest
behavioural analogue to FUNC-ENV. Differences: viper is an untyped string/`any`
store with typed *getters* (conversion at read time, via `cast.ToBool` =
`strconv.ParseBool`), whereas Aclida resolves and validates once at bind time
through the same constrained-type pipeline as CLI args and surfaces a typed handle.
Viper also has no built-in help section for its env bindings.

### picocli (Java)
Env is a *variable interpolation source for default values*:
`@Option(names="-p", defaultValue="${env:PORT:-8080}")`. Typing is the field's Java
type; there is no standalone env entity and no dedicated env help section — the env
read is a fallback baked into the default. Closest to picocli's `${env:...}` is
Aclida's `Value_Source.Default` path, but Aclida models the variable as an entity
rather than a string template.

### optparse-applicative (Haskell)
The core library has **no env support**. The ecosystem solution is the separate
**`envparse`** library: a dedicated applicative parser (`Env.parse`) built from
typed env readers, e.g. `var auto "PORT" (help "…")`, `var (str <=< nonempty)
"DB_URL" …`, with defaults via `def`/`helpDef`. This is the purest precedent for
FUNC-ENV: env parsing is a **first-class, standalone, typed activity** separate
from CLI option parsing — philosophically the same stance as Aclida, but realised
as a *separate parser type* rather than as a sibling in one polymorphic argument
hierarchy.

### Synthesis — where Aclida sits
* **Option-bound fallback** (clap, click, picocli): env is an attribute/default of
  a CLI parameter → Aclida's existing FUNC-SHELL-002.
* **Standalone typed read** (viper, envparse): env reads exist independently of CLI
  flags → Aclida's FUNC-ENV.
* **Aclida's distinctive choice**: it unifies both under ONE polymorphic hierarchy
  — `Environment_Variable` is a tagged sibling of `Argument`/`Option`/`Flag`,
  reusing the *same* arity model, constrained-type conversion pipeline, validation/
  constraint system, captured-handle access, and help IR. None of the surveyed
  frameworks make standalone env a first-class type peer of options; they either
  attach env to an arg (clap/click/picocli) or route it through a separate
  store/parser (viper/envparse). Aclida buys type-level dispatch (no marker
  inspection), identical CLI-vs-env conversion semantics (FUNC-ENV-006), and a
  formally-verifiable conversion core (ADR-0003) — at the cost of one extra concrete
  type per constrained family (Risk R-1).
* **Boolean parsing**: clap/click/viper all ship a truthy-token set; Aclida
  generalises this as enum aliases (FUNC-CE-001) so the same mechanism serves
  `--log-level warn` and `FORCE_COLOR=on`, and adds the presence-vs-value
  distinction (FORCE_COLOR / NO_COLOR) that none of the surveyed libraries model
  explicitly.

---

## 10. Requirements Traceability

| UID | Title (short) | Design element(s) |
|---|---|---|
| FUNC-ENV-001 | Standalone typed env access (umbrella) | §1, §3.1, §4 (whole), satisfied via the sub-requirements below |
| FUNC-ENV-002 | `Environment_Variable` type + factories | §3.1, §3.2, §4.1, §4.2 |
| FUNC-ENV-003 | Result-pattern errors at bind time | §4.4 (step 7), §7 |
| FUNC-ENV-004 | Unset/Empty/Present + default fallback | §4.4 (steps 1–2), §3.4 |
| FUNC-ENV-005 | Arity-driven required/optional/multi | §3.4, §4.4 (step 6) |
| FUNC-ENV-006 | Conversion/validation pipeline reuse | §3.2, §4.4 (step 4), §5 (shared helper) |
| FUNC-ENV-007 | Boolean value + presence modes | §3.3, §4.3, §4.4 (step 3) |
| FUNC-ENV-008 | Error messages name the variable | §7 |
| FUNC-ENV-009 | Multi-value via variadic arity + delimiter | §3.4, §4.1, §4.4 (steps 3–4) |
| FUNC-ENV-010 | Dedicated help section | §4.5, R-8 |
| FUNC-ENV-011 | Sensitive masking | §4.5 (sensitive), §7 |
| FUNC-ENV-012 | Group_ID + Typed_Rules constraints | §4.6 |
| FUNC-ENV-013 | Parse-time resolution + handler availability | §4.4 (whole), §3.4 |
| FUNC-CE-001 | Enum alias registration + resolution | §3.5, §4.3 (Boolean consumer) |

