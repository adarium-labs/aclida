# Technical Specification: Validation Callbacks Take Argument_Access

**Requirements:** FUNC-VCAR-001, FUNC-VCAR-002, FUNC-VCAR-003, FUNC-VCAR-004, FUNC-VCAR-005, FUNC-VCAR-006, FUNC-VCAR-007
**Date:** 2026-05-18
**Status:** Implemented (roadmap VALIDATION-CALLBACK-ARG-REF done)
**ADR:** `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`
**Predecessor:** `docs/tech-specs/handler-captured-arg-access.md` (HANDLER-CAPTURED-ARG-ACCESS, FUNC-HCAA-001..005)
**Successor (blocked by this):** EXECUTION-CONTEXT-NARROW

## 1. Overview

This specification defines the redesigned callback contract for the Aclida
validation framework. It extends the captured-handle pattern established by
HANDLER-CAPTURED-ARG-ACCESS (the predecessor feature) inward — from user-facing
command handlers into framework-internal validation evaluation.

ADR-0015 bans name- and index-based argument lookup framework-wide. The
predecessor feature standardized handler-facing access via `Argument_Access` /
`Flag_Access` handles plus typed accessors (`Has_Value` / `Get_Value` /
`Flags.Is_Set`). The two validation callbacks — `Argument_Present_Function`
and `Argument_Value_Function` — defined identically in both
`Condition_Interface` and `Effect_Interface`, are the last library-internal
sites still performing by-name argument resolution against the execution
context.

This feature:

* removes both by-name callback access types from the public API
  (FUNC-VCAR-007 — hard cut, not deprecation);
* introduces by-handle callback access types parameterized over
  `Argument_Access` and, where flag-specific semantics warrant, `Flag_Access`
  (FUNC-VCAR-001, FUNC-VCAR-002);
* constrains typed rules and typed relationships to store captured handles
  for runtime identity, not names (FUNC-VCAR-003);
* rewires the three library-internal call sites in
  `aclida-cli-commands-root_command.adb` so they resolve presence and value
  through the captured handle, not through `Ctx.Get_Option (Name)` /
  `Ctx.Get_Flag (Name)` (FUNC-VCAR-004);
* preserves observable validation semantics (FUNC-VCAR-006).

Deletion of `Execution_Context`'s by-name accessors (`Get_Option`, `Get_Flag`,
`Get_Argument*`) is **out of scope** and remains deferred to
EXECUTION-CONTEXT-NARROW. After VCAR lands, those accessors will have no
remaining library-internal consumers, which is the precondition the downstream
feature needs.

## 2. Framework Survey

Material drawn from `existing/frameworks/INTER_ARGUMENT_VALIDATION_SURVEY_2026-05-18.md`
and direct inspection under `existing/frameworks/`.

| Framework | Cross-argument identification in validation | Implication for Aclida |
|-----------|---------------------------------------------|------------------------|
| **clap (Rust)** | By **string name** (`.requires("input")`, `.conflicts_with("...")`). Internal map `Id → Arg` resolves at validation time. Cite: `existing/frameworks/clap/examples/tutorial_builder/04_03_relations.rs:36`. | Not adopted. clap's `Id` indirection still requires a runtime lookup; it is the model ADR-0015 explicitly rejects. |
| **cobra (Go)** | By **string name**, variadic (`MarkFlagsRequiredTogether("a","b",...)`); internally `c.Flags().Lookup(v)`. Cite: `existing/frameworks/cobra/flag_groups.go`. | Not adopted. Same by-name lookup pattern as clap. |
| **picocli (Java)** | By **field-membership** in `@ArgGroup`-annotated classes. No names cross the validation boundary; reflection walks group structure. Cite: `existing/frameworks/picocli/picocli-examples/.../arggroup/CompositeGroupDemo.java:13-22`. | Conceptually closest to the captured-handle pattern: identity is the registration-time object, not a string. Ada lacks reflection, so we make the handle explicit instead. |
| **Click (Python)** | Through `ctx.params[name]` inside callbacks — **string keys** in a dict. Cite: `existing/frameworks/click/src/click/core.py`. | Not adopted. Equivalent to the current Aclida by-name callback signature; this is precisely what VCAR removes. |
| **optparse-applicative (Haskell)** | **No names at all**: the `Parser` applicative composes typed sub-parsers and yields a typed record. Identity is type-level. Cite: `existing/frameworks/optparse-applicative/tests/Examples/Hello.hs`. | Strongest precedent for handle-based identity. Ada cannot match Haskell's type-level construction directly, but capturing `Argument_Access` / `Flag_Access` at registration is the structural analogue and is exactly what the predecessor feature established. |

**Synthesis.** Two camps exist: by-name (clap, cobra, click — fragile, the
pattern ADR-0015 bans) and by-identity (picocli's group membership,
optparse-applicative's typed composition — both immune to renames and index
shifts). Aclida chooses the by-identity camp and expresses identity as a
captured access value, matching the predecessor feature and Ada's idioms.

## 3. Current State

### 3.1 Callback type definitions (to be removed under FUNC-VCAR-007)

Both interfaces define the same two access-function types verbatim:

* `libs/cli/src/aclida-cli-validation-condition_interface.ads:41`
  ```ada
  type Argument_Present_Function is access function
     (Argument_Name : String_Type) return Boolean;
  ```
* `libs/cli/src/aclida-cli-validation-condition_interface.ads:47`
  ```ada
  type Argument_Value_Function is access function
     (Argument_Name : String_Type) return String;
  ```
* `libs/cli/src/aclida-cli-validation-effect_interface.ads:47`
  — same `Argument_Present_Function` profile.
* `libs/cli/src/aclida-cli-validation-effect_interface.ads:53`
  — same `Argument_Value_Function` profile.

These types are referenced as `Is_Present` / `Get_Value` formals on every
`Evaluate` primitive of `Condition_Interface` and `Effect_Interface` and on
all their concrete overridings (`Present_Condition`, `Absent_Condition`,
`And/Or/Not/Always/Never_Condition`, `Must_Have_Effect`, `Must_Have_One_Effect`,
`Must_Not_Have_Effect`, `Fail_Effect`, `And/Or_Effect`) plus
`Aclida.CLI.Validation.Typed_Rules.Evaluate`.

### 3.2 Library-internal callback implementations (to be rewritten)

`libs/cli/src/aclida-cli-commands-root_command.adb`:

* **L406–L419** — `Rel_Is_Option_Present (Name : String_Type) return Boolean`:
  uses module-level `Current_Validation_Context : access Ctx.Execution_Context`,
  then calls `Ctx.Get_Option (... , Name)` and `Ctx.Get_Flag (... , Name)`.
* **L422–L433** — `Rel_Get_Option_Value (Name : String_Type) return String`:
  same `Current_Validation_Context` global + `Ctx.Get_Option (... , Name)` /
  `Ctx.Get_Value (Opt_Result)`.
* **L2130–L2146** — dispatch site:
  ```ada
  Current_Validation_Context := Context'Unchecked_Access;
  for TR of Root_Cmd.Typed_Rules loop
     declare
        Typed_Result : constant Val.Validation_Result :=
          Aclida.CLI.Validation.Typed_Rules.Evaluate
            (TR, Rel_Is_Option_Present'Access, Rel_Get_Option_Value'Access);
     begin
        ...
     end;
  end loop;
  Current_Validation_Context := null;
  ```

The module-level `Current_Validation_Context` global, the `'Unchecked_Access`,
and the entire register-then-call-by-name dance exist solely to bridge the
gap between by-name callbacks and the execution context. With handle-based
callbacks the bridge is unnecessary; the captured handle already carries
sufficient state.

### 3.3 Rule storage today (to be tightened under FUNC-VCAR-003)

* `Present_Condition`, `Absent_Condition`
  (`aclida-cli-validation-concrete_conditions.ads:131,148`) store
  `Option_Name : String_Type`, populated from
  `Aclida.CLI.Arguments.Get_Name (Option_Instance)` at construction
  (`aclida-cli-validation-concrete_conditions.adb:219,224`).
* `Must_Have_Effect`, `Must_Have_One_Effect`, `Must_Not_Have_Effect`
  (`aclida-cli-validation-concrete_effects.ads:155,173,191`) store
  `Arguments : String_Type_Array (1 .. Max_Effect_Arguments)`, populated from
  `Args.Get_Name (Required_Arguments (I))` at construction
  (`aclida-cli-validation-concrete_effects.adb:292..317`).

In both cases the registered access value is **already captured** by the
constructor — it is merely projected to a name string and the access is
discarded. Storing the access instead is a strict simplification.

## 4. Target Design

### 4.1 Replacement callback access types

In `Aclida.CLI.Validation.Condition_Interface`:

```ada
--  Checks whether a registered argument was provided by the user.
--  @param Argument_Ref Captured handle obtained at registration time.
--                       Must not be null.
type Argument_Present_Function is access function
   (Argument_Ref : not null Argument_Access) return Boolean;

--  Retrieves the parsed value of a registered argument as a String_Type.
--  Returns Empty_String when the argument was not provided.
--  @param Argument_Ref Captured handle obtained at registration time.
type Argument_Value_Function is access function
   (Argument_Ref : not null Argument_Access) return String_Type;
```

Note two profile changes beyond the parameter type:

1. **`not null` access parameter.** Callers always have a registered handle in
   hand at construction time; passing null is a programming error and should be
   detected at the call site rather than inside the callback.
2. **Return type of `Argument_Value_Function` changes from `String` to
   `String_Type`.** This honors the `String_Type` mandate from the Ada style
   guide; the current `String` return is a legacy carry-over from before the
   anystrings migration and is converted via `To_Latin_1` round-trips at the
   call site today. Library code should hand back the framework's canonical
   string type. (This is a small follow-on cleanup permitted by FUNC-VCAR-006:
   observable semantics are preserved; only the in-memory string representation
   on the callback boundary changes.)

`Aclida.CLI.Validation.Effect_Interface` mirrors the same two declarations
(FUNC-VCAR-001 requires uniform application to both interfaces). The
`String_Type_Array`-based `Get_Referenced_Arguments` primitive remains
unchanged — per FUNC-VCAR-003 COMMENT, display-name labelling is not the
identity-resolution concern this feature governs.

### 4.2 Optional flag-specific presence callback (FUNC-VCAR-002)

FUNC-VCAR-002 COMMENT permits a single polymorphic handle "if it covers both
cases with full type safety". `Argument_Access` already widens `Flag_Access`
via `Argument_Access (Flag_Instance)` (cf. `aclida-cli-arguments.ads:630`,
where `Get_Long_Name (Flag_Access)` is expressed as
`Get_Long_Name (Argument_Access (Flag_Instance))`). Because:

* `Aclida.CLI.Arguments.Is_Flag (Argument_Instance : Argument_Access) return Boolean`
  exists and discriminates the case;
* `Aclida.CLI.Arguments.Is_Set (access Abstract_Argument) return Boolean` is a
  primitive of the abstract root and is overridden by both `Argument` and
  `Flag`;

a single `Argument_Access`-typed callback is **sufficient for type safety
without unchecked conversion** — the dispatching `Is_Set` already yields the
flag-vs-option-correct presence answer.

**Decision.** Adopt the single-callback design. FUNC-VCAR-002 is satisfied via
existing dispatching, no `Flag_Present_Function` type is introduced. The
rationale (no unchecked coercion, full dynamic dispatch on `Is_Set`) is
recorded explicitly so the design intent is visible at review.

### 4.3 Library-internal callback implementations (FUNC-VCAR-004)

The two closures in `root_command.adb` become handle-driven and the
module-level `Current_Validation_Context` global plus its `'Unchecked_Access`
disappear:

```ada
--  New body sketch (final form determined in Phase 3):
function Rel_Is_Argument_Present
   (Argument_Ref : not null Args.Argument_Access) return Boolean
is
begin
   return Args.Is_Set (Argument_Ref);
end Rel_Is_Argument_Present;

function Rel_Get_Argument_Value
   (Argument_Ref : not null Args.Argument_Access) return String_Type
is
begin
   if Args.Is_Set (Argument_Ref) then
      return Args.Get_Value (Argument_Ref);
   else
      return Empty_String;
   end if;
end Rel_Get_Argument_Value;
```

Both closures are now stateless pure functions: they depend on nothing but
their `Argument_Ref` argument. The parsing step is what populates the
registered object (already documented in the predecessor tech-spec, §3.2);
validation observes that same object through its captured handle.

`Current_Validation_Context` is deleted. The `Typed_Rules.Evaluate` call site
no longer needs to set or clear it, and the `'Unchecked_Access` (and its
seven-line justification comment at L2122–L2129) goes with it.

### 4.4 Rule and relationship storage (FUNC-VCAR-003)

The discriminating identity fields move from name to handle:

* `Present_Condition` and `Absent_Condition` replace their `Option_Name :
  String_Type` field with `Target : not null Argument_Access`. Their
  `Evaluate` body becomes `Is_Present (Self.Target)` (and `not Is_Present
  (Self.Target)` respectively). `To_String` and `Get_Primary_Option_Name`
  derive a display string via `Aclida.CLI.Arguments.Get_Long_Name (Self.Target)`
  — display, not identity (consistent with FUNC-VCAR-003 COMMENT).
* `Must_Have_Effect`, `Must_Have_One_Effect`, `Must_Not_Have_Effect` replace
  their `Arguments : String_Type_Array` runtime-identity field with
  `Arguments : Argument_Access_Array (1 .. Max_Effect_Arguments)` (the type
  already exists in `Concrete_Effects.ads:45`). `Evaluate` iterates and calls
  `Is_Present (Self.Arguments (I))`. `Get_Referenced_Arguments` MAY continue
  to return a `String_Type_Array` derived from `Get_Long_Name (Self.Arguments
  (I))` — this is the explicitly permitted "display label" case in
  FUNC-VCAR-003 COMMENT.
* `Fail_Effect`, `Always_Condition`, `Never_Condition`, `And_*`, `Or_*`,
  `Not_*` are unaffected: they reference no specific argument.
* `Typed_Relationships` constructors (`Mutually_Exclusive`, `At_Least_One`,
  `Exactly_One`, `Co_Occurring`, `Requires`, `Conflicts`) already take
  `Argument_Access` / `Argument_Access_Array`; only the downstream
  `Concrete_Effects` / `Concrete_Conditions` storage changes — the public
  signatures of `Typed_Relationships` stay byte-identical, which keeps
  application code unaffected.

`Typed_Rule` itself (`aclida-cli-validation-typed_rules.ads:80`) is unchanged:
it holds `Condition_Interface_Ref` and `Effect_Interface_Ref`, both of which
internally now carry handles instead of names.

### 4.5 No new by-name validation API (FUNC-VCAR-005)

Forward constraint, mechanically satisfied by the design above: every new
public symbol added by this feature takes `Argument_Access` (or returns
`String_Type` as a display projection), and no new public symbol accepts a
`String_Type` parameter for the purpose of identifying a registered argument.
Validators that operate on the *content* of an argument's value
(`Not_Empty`, `Max_Length`, `Matches_Pattern`, …) are unaffected — they
validate string values, not argument identity.

### 4.6 Removal of the by-name callback access types (FUNC-VCAR-007)

The current `Argument_Present_Function` and `Argument_Value_Function` types
that take `String_Type` are **deleted in this phase** — no deprecated aliases,
no transitional renames. Justification, beyond the requirement statement
itself: these types are framework-internal wiring registered only by the
root command implementation, application code has no documented means of
providing its own implementations, and the predecessor feature's reasoning
about "application-facing extension points" does not apply.

No legitimate external use was discovered during this design. Grep across
`libs/cli/` shows references only inside the validation packages themselves
and at the three call sites enumerated in §3.2; the AUnit test suite uses
these types only transitively via `Typed_Rules.Evaluate`. The
"raise as open question before promotion" clause in FUNC-VCAR-007 COMMENT
therefore does not trigger.

## 5. Package & Type Hierarchy

No new packages. All changes occur in the seven listed in-scope files plus
the one body file:

| File | Change |
|------|--------|
| `aclida-cli-validation-condition_interface.ads` | Both callback access types re-typed to take `Argument_Access`. `Argument_Access` is brought in by adding a `with Aclida.CLI.Arguments;`. |
| `aclida-cli-validation-effect_interface.ads` | Same callback re-typing, same `with`. |
| `aclida-cli-validation-concrete_conditions.ads` | `Present_Condition.Option_Name` → `Present_Condition.Target : Argument_Access`. Same for `Absent_Condition`. |
| `aclida-cli-validation-concrete_effects.ads` | `Must_Have*_Effect.Arguments : String_Type_Array` → `Argument_Access_Array`. |
| `aclida-cli-validation-typed_rules.ads` | `Evaluate` formals re-typed (cascade of §4.1). |
| `aclida-cli-validation-typed_relationships.ads` | Public signatures unchanged; only an internal commentary refresh if needed. |
| `aclida-cli-validation.ads` | No change. |
| `aclida-cli-validation.adb` | No change (the file deals with string-value validators, not argument identity). |
| `aclida-cli-commands-root_command.adb` | Rewrite the two closures, delete `Current_Validation_Context` global, drop `'Unchecked_Access`, simplify the dispatch site at L2120–L2146. |

`Aclida.CLI.Validation.Condition_Interface` and
`Aclida.CLI.Validation.Effect_Interface` already sit one level below
`Aclida.CLI.Validation`, which already depends on
`Aclida.CLI.Arguments` (via `Concrete_Conditions` / `Concrete_Effects`); no
new circular-dependency risk is introduced.

## 6. SPARK Strategy

The current validation packages are explicitly `SPARK Status: N/A` in their
headers (see `aclida-cli-validation-condition_interface.ads:27`,
`aclida-cli-validation-effect_interface.ads:29`,
`aclida-cli-validation-concrete_conditions.ads:30`,
`aclida-cli-validation-concrete_effects.ads:27`,
`aclida-cli-validation-typed_rules.ads:45`). The parent
`Aclida.CLI.Validation` package spec is `SPARK_Mode On`, but the abstract
interface hierarchy and the access-function callbacks are precisely the
constructs that opt out.

**Posture for this feature.** SPARK_Mode is **not** broadened by this change.
Switching access-function callbacks from name-based to handle-based does not
change their SPARK character; both forms remain outside the SPARK subset
because tagged-class-wide access values flow across the interface.

**Contracts strengthened in non-SPARK Ada.** The change does add hard
compiler-checked preconditions:

* `not null` on every access-parameter formal of the new callback types
  (FUNC-VCAR-001 — captured handles cannot be null at construction time);
* `not null` on the discriminant-style fields in `Present_Condition`,
  `Absent_Condition`, and the `Argument_Access_Array` entries in the
  three `Must_*` effects (a Default_Initial_Condition aspect or constructor
  precondition is sufficient).

These are runtime checks (`Constraint_Error` on violation), which the
Result-pattern mandate normally forbids in library code. They are acceptable
here because they guard programmer-supplied access values at construction
time and do not propagate from user-supplied input — i.e., violation
indicates an internal library bug, not user error.

A future EXECUTION-CONTEXT-NARROW step may make some of these helpers
`SPARK_Mode On`; that's out of scope here.

## 7. Migration / Call-Site Changes

The complete migration footprint within the in-scope files:

### 7.1 `aclida-cli-commands-root_command.adb`

* **L403** — delete the global
  `Current_Validation_Context : access Ctx.Execution_Context := null;`.
* **L406–L419** — replace `Rel_Is_Option_Present` body with the handle-driven
  form in §4.3.
* **L422–L433** — replace `Rel_Get_Option_Value` body (and rename to
  `Rel_Get_Argument_Value` for cohesion with the new parameter type and
  return type `String_Type`).
* **L2120–L2146** — simplify to:
  ```ada
  if not Typed_Rule_Vectors.Is_Empty (Root_Cmd.Typed_Rules) then
     for TR of Root_Cmd.Typed_Rules loop
        declare
           Typed_Result : constant Val.Validation_Result :=
             Aclida.CLI.Validation.Typed_Rules.Evaluate
               (TR,
                Rel_Is_Argument_Present'Access,
                Rel_Get_Argument_Value'Access);
        begin
           if Val.Single_Results.Is_Failure (Typed_Result) then
              Val.Add_Result (Validation_Errors, Typed_Result);
           end if;
        end;
     end loop;
  end if;
  ```
  No global mutation, no `'Unchecked_Access`, no clear-on-exit.

### 7.2 `aclida-cli-validation-concrete_conditions.adb`

* `Present` / `Absent` constructors: replace
  `Option_Name => Aclida.CLI.Arguments.Get_Name (Option_Instance)` with
  `Target => Option_Instance`.
* `Evaluate` / `To_String` / `Get_Primary_Option_Name` bodies: read through
  `Self.Target` (and `Get_Long_Name (Self.Target)` for display).

### 7.3 `aclida-cli-validation-concrete_effects.adb`

* `Must_Have` / `Must_Have_One` / `Must_Not_Have` constructors: store
  `Required_Arguments (I)` directly (drop the `Args.Get_Name` projection at
  L297, L307, L317).
* `Evaluate` bodies: `Is_Present (Self.Arguments (I))` instead of
  `Is_Present (Self.Arguments (I))` where the latter passed a `String_Type`.
* `To_String` / `Get_Referenced_Arguments`: derive display strings via
  `Args.Get_Long_Name (Self.Arguments (I))`.

### 7.4 Any other discovered sites

A whole-tree grep for `Argument_Present_Function` / `Argument_Value_Function`
returns no hits outside the in-scope files and `root_command.adb`. There are
no AUnit suites that register their own callback implementations against
these types (they use `Typed_Rules.Evaluate`, which routes through the
framework's own closures). No application code or example reaches these
types — they are not re-exported from `Aclida.CLI`. The migration footprint
is therefore exactly the in-scope set.

## 8. Dependencies

None beyond the existing crate set. Specifically:

* `anystrings` — already a dependency (`String_Type` is mandatory anyway);
* `functional` — already used by `Aclida.Results`;
* `Aclida.CLI.Arguments` — already imported transitively by the validation
  packages via `Concrete_Conditions` / `Concrete_Effects`; the new
  `with Aclida.CLI.Arguments;` clauses in
  `Condition_Interface.ads` and `Effect_Interface.ads` do not introduce a
  new crate dependency.

No new test framework support, no new build flags, no SPARK toolchain
change. Confirmed: this is a contained refactor.

## 9. Risks & Open Questions

| Risk / question | Impact | Mitigation / position |
|------|--------|-----------------------|
| External (out-of-tree) code might have implemented its own `Argument_Present_Function` against the old `String_Type` profile. | API break with no deprecation phase (FUNC-VCAR-007). | The local grep shows no such use and FUNC-VCAR-007 COMMENT classifies these as internal wiring. No mitigation beyond CHANGELOG note. Open question for the human gate: confirm this acceptance. |
| Changing `Argument_Value_Function`'s return type from `String` to `String_Type` is a profile change broader than the parameter-type swap mandated by FUNC-VCAR-001. | Bundles a String_Type-mandate cleanup into a callback-redesign feature. | The current `String` return is a latent violation of the project String_Type mandate; the redesign is the right moment to fix it. Open question for the human gate: confirm bundling, or split into a follow-on. |
| Adding `not null` to access parameters can raise `Constraint_Error` at runtime in pathological caller paths. | Mild conflict with the no-exceptions-in-library-code policy. | The check guards an internal invariant (constructors only see non-null handles by construction). Acceptable per §6. Open question for the human gate: confirm. |
| Single-callback `Argument_Access` design vs. an explicit `Flag_Present_Function` type (FUNC-VCAR-002 alternative). | Choice between minimalism and maximal type discrimination. | We adopt the single callback per §4.2; the dispatching `Is_Set` already gives the correct flag-vs-option semantics without unchecked conversion. Open question for the human gate if reviewers prefer the two-type variant. |
| Display-name preservation (`Get_Referenced_Arguments` and `To_String` outputs) under FUNC-VCAR-006. | Possible wording drift in error messages. | We derive display strings from `Get_Long_Name (Self.Target)` / `Get_Long_Name (Self.Arguments (I))` at the same point a name string was previously read. Wording is preserved verbatim where the source of the string was `Get_Name` (which `Get_Long_Name` semantically matches). |
| `Current_Validation_Context` deletion removes a closure-capture mechanism. | Any future validation rule that legitimately needs broader context (not the argument set) would have to re-introduce parameter threading. | No such use exists today. If one appears in EXECUTION-CONTEXT-NARROW, parameter threading (not a global) will be the right answer. |

## 10. Links and Traceability

* Requirements: FUNC-VCAR-001..FUNC-VCAR-007
  (`docs/requirements/02-functional/cli/validation-callback-arg-ref.sdoc`)
* ADR: `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`
* Predecessor: `docs/tech-specs/handler-captured-arg-access.md`
  (FUNC-HCAA-001..005)
* Downstream feature (unblocked by this): EXECUTION-CONTEXT-NARROW
* Framework survey input: `existing/frameworks/INTER_ARGUMENT_VALIDATION_SURVEY_2026-05-18.md`
* In-scope files: see §5 table.
