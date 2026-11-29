# Ban Name and Index Lookups in Handlers

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-05-18; amended 2026-10-06 (narrowing landed, level-aware exception); amended 2026-11-29 (ADR-0044)
* Extended by: ADR-0043 (occurrence state and value source on the captured handles)
* Amended by: ADR-0044 (§ Decision Outcome: representation of a captured handle)

## Context and Problem Statement

When this ADR was written, command handlers often retrieved argument and flag values from the execution context using string-based name lookups (e.g., `Ctx.Get_Argument ("name")`) or positional indices. That pattern is fragile because name mismatches or index shifts are only detectable at runtime, leading to potential "argument not found" errors in handler logic that should be correct by construction.

Aclida already has the architectural basis for a safer alternative: registration returns capturable handles, the root command stores those handles directly, and execution observes the same registered objects. The decision was taken in phases: set the direction first, then migrate the call sites and delete the legacy execution-context accessors. The deletion has landed (EXECUTION-CONTEXT-NARROW, `docs/tech-specs/execution-context-narrow.md`): `Aclida.CLI.Context` has no name- or index-based argument or flag accessor, and its package header states that values live on the captured handles (`libs/cli/src/aclida-cli-context.ads`).

How can we ensure that handlers access only valid, registered arguments and flags with minimal runtime overhead and maximal type safety?

## Decision Drivers

* **Safety**: Argument access in handlers should be "correct by construction" and compiler-provable where possible.
* **Ergonomics**: Accessing values should be straightforward without repeating string names.
* **Performance**: Avoid hash lookups or linear searches during command execution.
* **Consistency**: Flags and positional arguments should follow the same access pattern.
* **Phased migration**: The decision set the direction first, without coupling it to the later accessor-removal and migration work (since done by EXECUTION-CONTEXT-NARROW).
* **Related requirements**: FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-004, FUNC-HCAA-005.

## Considered Options

* **String-based lookup**: Continue using `Ctx.Get_Argument (Name)` or `Ctx.Get_Flag (Name)`.
* **Index-based lookup**: Use numeric indices (e.g., `Ctx.Get_Argument (1)`).
* **Captured handles with phased transition (Chosen)**: Capture `Argument_Access` or `Flag_Access` during registration and use these handles for typed access in handlers while retaining legacy context lookups as a temporary compatibility surface.

## Decision Outcome

Chosen option: **Captured handles with phased transition**, because it defines the future-facing handler access model around handles that are established at registration time while preserving a truthful account of the current codebase state.

Argument, option, and flag access in handlers is defined in terms of captured handles and typed accessors. The execution-context lookup surface was a transitional compatibility layer; EXECUTION-CONTEXT-NARROW deleted it. No new public accessor may identify a registered argument, option, or flag by name or by integer index (FUNC-ECN-010; package header of `libs/cli/src/aclida-cli-context.ads`).

### Scope and Limitations

* **Transition (done)**: The phased transition is complete. The legacy name- and index-based `Context` accessors (`Get_Argument`, `Get_Flag`, …) were deleted by EXECUTION-CONTEXT-NARROW (`docs/tech-specs/execution-context-narrow.md`, FUNC-ECN-001..011).
* **Validation Callbacks (done)**: Validation callbacks were redesigned around the captured handles by `VALIDATION-CALLBACK-ARG-REF` (`docs/tech-specs/validation-callback-arg-ref.md`), a predecessor of the narrowing.
* **Flags**: This policy applies to flags as well: handlers call `Is_Set` on a captured `Flag_Access` (`libs/cli/src/aclida-cli-arguments.ads`).
* **Constrained Strings (done)**: Typed constrained-string access over captured handles is provided by `Aclida.CLI.Types.Constrained.Strings` (`CONSTRAINED-STRINGS`, `docs/tech-specs/constrained-strings.md`).
* **Sanctioned by-name exception**: The level-aware FUNC-PARSE-005 accessors of ADR-0004 — `Get_Option` (with a `Conflict_Strategy`), `Get_Local_Option`, `Get_Parent_Option`, `Get_Root_Option` and `Get_Option_Chain` in `libs/cli/src/aclida-cli-context.ads` — still take an option name. They need the per-level option history that the captured-handle pattern does not yet expose, so the context keeps an `Options` vector for them alone. This is the one by-name surface this ADR allows; the future LEVEL-AWARE-CAPTURED-OPTIONS feature will move them to captured handles and remove the `Options` vector.

## Pros and Cons of the Chosen Option

### Positive Consequences

* **Type Safety**: Handlers use handles that are linked to specific registration calls, reducing the risk of typos.
* **Performance**: Access via handle is typically a direct pointer/reference dereference rather than a map lookup.
* **Refactoring Friendly**: Renaming an argument's string name does not break the handler logic since the handle remains unchanged.
* **SPARK Friendly**: Handle-based access is easier to reason about formally than string-based lookup.
* **Honest transition**: The decision set the architectural direction before the lookup APIs were removed, and the removal followed as separate work.

### Negative Consequences

* **State Management**: Application code must manage the lifecycle of these handles (typically as library-level or record-level variables).
* **Migration Effort**: Existing handlers had to be updated to capture and use handles (done by EXECUTION-CONTEXT-NARROW).
* **Temporary dual surface**: Until the narrowing landed, documentation and code carried both the preferred pattern and the legacy compatibility API. Only the level-aware exception above remains.

## Pros and Cons of the Options

### String-based lookup

Continue using `Ctx.Get_Argument (Name)` or `Ctx.Get_Flag (Name)` as the primary handler access model.

* Good, because it matches a large amount of existing code.
* Good, because it does not require captured-handle variables at registration sites.
* Bad, because correctness depends on runtime string resolution.
* Bad, because it keeps handler logic coupled to names and positions instead of registered objects.

### Index-based lookup

Use positional indices such as `Ctx.Get_Argument (1)` in handlers.

* Good, because it avoids repeating string names.
* Bad, because indices are brittle under argument reordering.
* Bad, because it provides even less semantic clarity than name-based lookup.
* Bad, because it still does not tie handler code to a specific registered object.

### Captured handles with phased transition

Use captured `Argument_Access` / `Flag_Access` for new handler-facing guidance while retaining legacy context accessors temporarily.

* Good, because it aligns handler access with registration-time object identity.
* Good, because it provides a credible migration path instead of requiring immediate deletions.
* Good, because it covers flags and value-bearing arguments under one architectural rule.
* Bad, because the framework temporarily carries both the preferred pattern and the legacy surface.
* Bad, because callback redesign and call-site migration still need separate downstream work.

## Amended 2026-11-29 (ADR-0044): representation of a captured handle

The intent of this ADR is unchanged: a handler reads its values only through handles captured at declaration, never
by name or index at run time. What changes is the representation (KI-051, human decision D of 2026-11-28):

* A captured handle is an **opaque value**, `(root identity, slot index)`, not an access value into the root:
  `Flag_Handle`, `Command_Handle`, and per typed instance `Option_Handle` / `Argument_Handle`
  ([ADR-0044](0044-root-ownership-argument-arena-opaque-handles.md) § 4). It cannot dangle; `Owns` (public, not ghost)
  is the precondition of every read and can be tested by non-SPARK callers.
* The handler receives the values as a separate read-only view, `Values : Arena`, and its captured handles as an
  environment record **bound with the handler** by `Bind` (ADR-0044 § 6): `Get_Flag (Values, Env.Verbose)` instead
  of `Verbose.Get_Flag`. `Bind` proves that the captured handles are owned by the root.
* The negative consequence "application code must manage the lifecycle of these handles (library-level or
  record-level variables)" no longer holds for the handles: they are plain values copied into the environment.
  The handler itself stays at library level (ADR-0044 § 7).
* Until K8 (`workflow/ki-051-root-ownership/PLAN.md`) the `Argument_Access` / `Flag_Access` form described above
  stays on legacy roots, which keep a separate store.

## Links

* Related to: FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-004, FUNC-HCAA-005
* Depends on: ADR-0003 (SPARK Gold Target), ADR-0011 (Polymorphic Argument Hierarchy)
* Related to: ADR-0004 (Local-priority conflict resolution) — its level-aware accessors are the sanctioned by-name exception
* Complemented by: VALIDATION-CALLBACK-ARG-REF, EXECUTION-CONTEXT-NARROW, CONSTRAINED-STRINGS; future LEVEL-AWARE-CAPTURED-OPTIONS
* Implemented by: `docs/tech-specs/handler-captured-arg-access.md`, `docs/tech-specs/validation-callback-arg-ref.md`, `docs/tech-specs/execution-context-narrow.md`
