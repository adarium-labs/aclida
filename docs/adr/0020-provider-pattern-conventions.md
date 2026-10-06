# Provider Pattern Conventions

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-07-03; amended 2026-10-06 (point 10 composition example)

## Context and Problem Statement

FUNC-SHELL-003 (ADR-0017) introduced `Aclida.CLI.Value_Providers.Value_Provider`
— an abstract limited tagged type through which downstream applications supply
argument values from any external backend (TOML, JSON, `.env`, SQL, secret
managers). FUNC-SHELL-011 now introduces
`Aclida.CLI.Shortcuts.Shortcut_Provider` — an abstract limited tagged type
through which downstream applications supply argv-level token expansions
(shortcuts). More provider-shaped interfaces are already foreseeable: a theme
provider (colour/style), an alternative completion source (beyond the built-in
shell completion), a per-user configuration override provider, etc.

Every one of these currently follows the same rough shape:

* `Aclida.CLI.<Domain>` package.
* Abstract limited tagged private type `<Domain>_Provider`.
* Primitives `Name` (diagnostic label) and `Lookup` (do-the-work, tristate or
  quadstate result carrying an `Aclida.Errors.String_Error` on failure).
* `Register_<Domain>_Provider` on `Root_Command`, with a `Root /= null`
  precondition and provider-instance accessibility documented.
* First-Found-Wins precedence across multiple registered providers; `Failed`
  aggregates errors and continues.
* Provider `Name` embedded in every diagnostic for source attribution.

This shape is now used twice, will be used again, and is the sort of pattern
that tends to drift silently: an author introducing a third provider is very
likely to invent a slightly different `Lookup` state set, a different
accessibility rule, a different error-currency choice, or a different
registration verb. Drift here is bad for users (mental model changes per
domain) and worse for maintainers (three subtly different implementations of
"the same idea").

The obvious "just make them share a base class" fix is tempting but wrong for
Aclida — see *Alternatives Rejected* below. What we need instead is a
**documented convention** that every future `X_Provider` cites and adheres to,
without introducing a shared type root.

How should Aclida encode "the provider pattern" so that new providers stay
consistent with `Value_Provider` and `Shortcut_Provider` without an inheritance
coupling that would be actively harmful?

## Decision Drivers

* Consistency across current and future provider interfaces is a UX and
  maintenance win.
* Ada's multi-interface inheritance already gives users composition; a shared
  base class would obstruct it. A user who legitimately needs both interfaces
  on the same tagged type would inherit *twice* through the same root — a
  diamond that Ada permits only via interfaces (`interface`), which forces
  every primitive to be an abstract `interface` primitive with no bodies.
  Providers routinely need shared private state (`Aclida.CLI.Shortcuts.
  Static_Shortcut_Provider`'s in-memory map; a future config provider's
  parsed-tree cache), and interface primitives cannot carry it. (The
  provider roots are therefore tagged types, not interfaces; composition
  across domains is by containment, see point 10.)
* Each provider domain has slightly different needs: `Value_Provider.Lookup`
  takes a `Command_Path` parameter (the declared scope of the argument being
  resolved); `Shortcut_Provider.Lookup` does not (shortcuts are root-scoped in
  v1); a future theme provider might have no `Lookup` at all, only a `List`.
  A shared root would either bloat the base type with parameters some domains
  ignore, or leak abstract methods some domains do not need — both smells.
* SPARK friendliness: fewer type-hierarchy generics and no generic
  `Provider_Registry (Key, Result)` parameter package keeps proof obligations
  concrete and readable.
* Discoverability: an ADR is grep-able, cite-able from every provider's
  package header, and enforces itself at code-review time. A shared class
  would enforce itself at compile time, at the cost of the drawbacks above.

## Considered Options

* **Shared abstract root** `Aclida.CLI.Provider` carrying `Name` (the only
  universally shared primitive), extended by every domain-specific provider.
* **Generic package `Provider_Registry (Key_Type, Result_Type, ...)`** that
  every provider domain instantiates.
* **Ad-hoc**: no convention, each provider designed in isolation.
* **Documented convention** (this ADR): no shared root, no generic; every
  `X_Provider` follows the same recipe by construction and cites this ADR.

## Decision Outcome

Chosen option: **"Documented convention" — no shared root, no generic.**

Every current and future provider follows the recipe below. New providers
citing this ADR in their package header make the convention self-enforcing
via code review.

### The Provider Convention

1. **Package placement.** The provider lives in `Aclida.CLI.<Domain>_Providers`
   when the package holds only the interface plus supporting value types
   (example: `Aclida.CLI.Value_Providers`). It lives in
   `Aclida.CLI.<Domain>` when the package additionally owns concrete
   implementations, non-provider value types, or shape of a built-in
   subcommand (example: `Aclida.CLI.Shortcuts`, which hosts
   `Static_Shortcut_Provider`, `File_Shortcut_Provider`, `Token_Vector`,
   `Entries`, and the `shortcut` built-in command shape).

2. **Type declaration.**

   ```ada
   type <Domain>_Provider is abstract tagged limited private;
   type Nullable_<Domain>_Provider_Access is access all <Domain>_Provider'Class;
   subtype <Domain>_Provider_Access is not null Nullable_<Domain>_Provider_Access;
   ```

   `limited` because providers routinely wrap non-copyable resources; the
   framework holds only non-owning references. The `Nullable` /  `not null`
   split gives storage code a default-initialisable slot for SPARK formal
   vectors and gives the public API a type-system-enforced non-null
   guarantee — no `Pre => Provider /= null` boilerplate.

3. **Universal primitives.**

   * `Name (Self) return String_Type` — a stable, human-readable
     identifier used in diagnostics. Every provider-related error message
     the framework emits SHALL embed this `Name` so the user can determine
     which provider originated a problem.
   * `Lookup (Self, ...) return Lookup_Result` — the do-the-work primitive.
     Parameters vary per domain (see point 4). The result is a **constrained
     discriminated private type** with:
       - `Found` — the provider produced a positive result; carries the
         domain-specific payload (values, tokens, style, …).
       - `Absent` — no result here; framework consults the next provider.
       - `Failed` — attempted, failed; carries an
         `Aclida.Errors.String_Error`. Aggregated by the framework, does
         **not** short-circuit the walk over remaining providers.
       - Additional states permitted where they make sense
         (`Value_Provider` adds `Skipped` for per-command self-filtering).
   * `List (Self) return <Domain>_Entries` — where enumeration is required
     (e.g. the framework needs the full inventory to display it, to detect
     collisions, or to iterate at start-up). Not every domain needs `List`;
     `Value_Provider` does not have one because arguments are looked up
     one at a time by name.

4. **Domain-specific `Lookup` parameters.** Vary as the domain requires:
   `Value_Provider.Lookup (Long_Name, Path)`; `Shortcut_Provider.Lookup
   (Token)`; hypothetical `Theme_Provider.Lookup (Style_Selector)`. Each
   domain chooses the smallest sufficient parameter set; there is no
   universal `Key` type.

5. **Registration on `Root_Command`.**

   ```ada
   procedure Register_<Domain>_Provider
     (Root     : Root_Command_Access;
      Provider : Aclida.CLI.<Domain>.<Domain>_Provider_Access)
     with Pre => Root /= null;
   ```

   Two-shape overload for parity with the in-out `Root_Command` form is
   permitted (see the two `Register_Value_Provider` overloads in
   `libs/cli/src/aclida-cli-commands-root_command.ads`). Additional
   `Result : out Aclida.Results.Result_Type` output permitted when
   registration can fail (e.g. `Register_Shortcut_Provider` fails on
   subcommand-name collisions).

   Non-null on `Provider` is guaranteed by the `_Access` subtype (point 2);
   no per-call precondition needed.

   Accessibility rule (documented in the doc-comment): provider instances
   MUST reside at library level or be heap-allocated; the canonical idiom is
   `Provider : constant <Domain>_Provider_Access := new My_<Domain>'(...);`.
   Passing `'Access` of a local (stack) object fails an accessibility check
   at run time.

6. **Storage.** Body-private
   `SPARK.Containers.Formal.Unbounded_Vectors` of a
   `<Domain>_Provider_Handle` wrapper record. The wrapper is required
   because access-to-classwide types lack a visible `"="` for the generic
   vector's matching (same rationale as `Env_Entity_Handle` in
   `libs/cli/src/aclida-cli-commands-root_command.ads`).

7. **First-Found-Wins precedence.** Providers are consulted in registration
   order. For a given query, the first provider returning `Found` wins;
   subsequent providers are not consulted for the same query. Providers
   returning `Absent` (or `Skipped`) fall through. Providers returning
   `Failed` add their error to the pipeline's aggregate
   `Aclida.CLI.Validation.Aggregate_Result` and the walk **continues** —
   no short-circuit (FUNC-SHELL-003-D precedent; FUNC-SHELL-011-C confirms
   the same rule for shortcuts).

8. **Error currency.** Provider `Failed` payloads carry
   `Aclida.Errors.String_Error` (which `Aclida.CLI.Validation.Add_Error`
   consumes directly). Registration-time and mutation-time failures use
   `Aclida.Results.Result_Type` (the framework's Result-pattern currency).
   No provider raises an exception across the package boundary — that is a
   documented contract on every `Lookup`/`List`/`Add`/`Remove`/callback
   primitive, and its violation is a provider-implementation bug, not a
   framework failure mode.

9. **Diagnostics attribution.** Every provider-related error message
   emitted by the framework SHALL include the offending provider's `Name`
   (embedded verbatim) so the user can pinpoint the origin without needing
   framework internals. This is the operational payoff of the `Name`
   primitive.

10. **Orthogonal providers, composed by containment.** Every provider root
    is an `abstract tagged limited private` type, not an `interface`
    (`Value_Provider` in `libs/cli/src/aclida-cli-value_providers.ads`,
    `Shortcut_Provider` in `libs/cli/src/aclida-cli-shortcuts.ads`), so a
    single Ada type cannot derive from two of them. A downstream author
    needing more than one provider concern over the same data writes one
    small provider type per domain, each referring to the shared state:

    ```ada
    --  State owned once (parsed file, cache, ...)
    type My_Config is limited record ... end record;

    type My_Value_Provider (Config : not null access My_Config) is
      new Aclida.CLI.Value_Providers.Value_Provider with null record;
    --  overrides Name and Lookup (Long_Name, Path), reading Config

    type My_Shortcut_Provider (Config : not null access My_Config) is
      new Aclida.CLI.Shortcuts.Shortcut_Provider with null record;
    --  overrides Name, Lookup (Token) and List, reading Config
    ```

    Each instance is registered with its own `Register_<Domain>_Provider`
    (point 5). Because there is no shared root, the two provider families
    stay independent and each primitive keeps its natural body.

    *Amended 2026-10-06:* the original text showed
    `type My_Provider is new Value_Provider and Shortcut_Provider with private;`,
    which is illegal Ada because neither parent is an interface.

### Positive Consequences

* Consistency across `Value_Provider`, `Shortcut_Provider`, and any future
  provider — enforced by code review citing this ADR, not by an
  inheritance edge.
* Zero inheritance coupling. A user who legitimately needs both
  `Value_Provider` and `Shortcut_Provider` on the same tagged type gets
  clean multi-interface composition, not a diamond forced through a base
  class.
* Domain-appropriate `Lookup` signatures. `Value_Provider.Lookup` carries a
  `Command_Path`; `Shortcut_Provider.Lookup` does not; a future
  `Theme_Provider` might have no `Lookup` at all. Each domain uses the
  smallest sufficient signature.
* Each provider package remains independently compilable and testable — no
  common package churn when any single provider evolves.
* SPARK-friendly: no generic `Provider_Registry (Key, Result)` package
  proliferates proof-of-generic-instantiation obligations. Concrete storage
  vectors keep VCs local and readable.
* Discoverability: a new contributor introducing a fifth provider grep-s
  for `ADR-0020` in the codebase, reads one document, and knows every
  invariant.

### Negative Consequences

* No compile-time enforcement of the convention. A future author *could*
  break the pattern without the compiler complaining. Mitigated by:
  (a) the pattern is short — five bullet points — and (b) code review
  invokes the ADR by name.
* Two providers duplicating the shape do carry duplicated code
  (constructors, accessors on `Lookup_Result`). Estimated at ~30 LoC per
  provider. Judged an acceptable cost given the alternatives' drawbacks.
* No unified "walk all providers" abstraction. The framework must walk
  each provider vector explicitly. Not a real cost — the walks are
  three-line loops, and forcing them through a generic would obscure more
  than it saved.

### Applicability Checklist for New Providers

Before opening a PR that introduces `<Domain>_Provider`:

- [ ] Package name follows point 1 (`Aclida.CLI.<Domain>_Providers` if
      interface-only; `Aclida.CLI.<Domain>` if the package holds concrete
      types or a built-in command shape).
- [ ] Type is `abstract tagged limited private`.
- [ ] `Nullable_<Domain>_Provider_Access` and non-null
      `<Domain>_Provider_Access` subtype declared per point 2.
- [ ] `Name` primitive present, returns `String_Type`.
- [ ] `Lookup` returns a **constrained discriminated private** `Lookup_Result`
      with at least `Found` / `Absent` / `Failed` states, extra states
      permitted; no discriminant default (constrained variant, SPARK-safe).
- [ ] `Make_Found` / `Make_Absent` / `Make_Failed` constructors; `Failed`
      payload is `Aclida.Errors.String_Error`.
- [ ] `List` primitive present iff the framework needs enumeration.
- [ ] `Register_<Domain>_Provider` primitive on `Root_Command`, `Root /=
      null` precondition, provider accessibility documented in the doc
      comment.
- [ ] Storage is a body-private `SPARK.Containers.Formal.Unbounded_Vectors`
      of a `<Domain>_Provider_Handle` wrapper (or equivalent), *not* a
      direct classwide access vector.
- [ ] First-Found-Wins walk documented; `Failed` continues, does not
      short-circuit.
- [ ] `Name` embedded in every framework-emitted diagnostic that references
      the provider.
- [ ] Package header cites `ADR-0020`.

## Alternatives Rejected

* **Shared abstract root `Aclida.CLI.Provider` carrying `Name`.** *Reason
  for rejection:* the *only* primitive that would be universal is `Name`
  (which returns `String_Type`). Every domain-specific primitive (`Lookup`,
  `List`, `Add`, `Remove`) varies per domain. A base type with a single
  primitive gives no meaningful reuse but does introduce inheritance
  coupling that blocks the natural multi-interface-inheritance composition
  a user might want ("my provider is *both* a value source and a shortcut
  source"). Zero payoff, real cost.

* **Generic package `Provider_Registry (Key_Type, Result_Type)`** that every
  provider domain instantiates. *Reason for rejection:* premature
  abstraction. The three walks the framework performs (registration
  collision, expansion loop, `List` aggregation) are three-line loops each.
  Wrapping them in a generic layer would add proof-of-generic
  instantiation obligations for SPARK, complicate readability
  (every callsite would have to name the instance), and force a common
  `Key_Type` when in reality `Value_Provider` keys on
  `(String_Type, Command_Path)` while `Shortcut_Provider` keys on
  `String_Type`. The genericity would fit only after **squinting**, and the
  moment a fourth provider arrives with a different key shape the generic
  would need parameters added to it.

* **Ad-hoc / no convention.** *Reason for rejection:* observed drift is the
  known failure mode of any pattern that lives only in maintainers' heads.
  Encoding the convention as an ADR (this document) gives every code
  reviewer a shared canon to point at without changing the
  compile-time-enforced coupling story.

## References

* FUNC-SHELL-003 and children (lineage: `docs/requirements/02-functional/cli/shell.sdoc`;
  live: `requirements/llr/llr_20_shell.yaml`) — `Value_Provider` requirements.
* FUNC-SHELL-011 and children FUNC-SHELL-011-A..-G
  (lineage: `docs/requirements/02-functional/cli/shell.sdoc`; live:
  `requirements/llr/llr_20_shell.yaml`) — `Shortcut_Provider`
  requirements; explicitly references this ADR in its COMMENT block.
* Tech-spec: `docs/tech-specs/pluggable-value-providers.md`
* Tech-spec: `docs/tech-specs/command-shortcuts.md`
* ADR-0006 — Generic String Abstraction (`interface, not implementation`)
* ADR-0010 — Functional Result Types (`Aclida.Errors.String_Error` currency)
* ADR-0011 — Polymorphic Argument Type Hierarchy (limited tagged private
  discipline precedent)
* ADR-0015 — Ban Name and Index Lookups in Handlers (captured-handle
  accessibility pattern precedent for `_Access` types)
* ADR-0017 — Pluggable Value Providers Instead of Bundled Config Parsers
  (first application of the pattern this ADR codifies)
