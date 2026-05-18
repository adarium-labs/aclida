# Ban Name and Index Lookups in Handlers

* Status: proposed
* Deciders: Project maintainers
* Date: 2026-05-18

## Context and Problem Statement

Current command handlers often retrieve argument and flag values from the execution context using string-based name lookups (e.g., `Ctx.Get_Argument ("name")`) or positional indices. This pattern is fragile because name mismatches or index shifts are only detectable at runtime, leading to potential "argument not found" errors in handler logic that should be correct by construction.

Aclida already has the architectural basis for a safer alternative: registration returns capturable handles, the root command stores those handles directly, and execution observes the same registered objects. The remaining question is how to document the framework-wide direction without falsely implying that the legacy execution-context accessors have already been removed in this phase.

How can we ensure that handlers access only valid, registered arguments and flags with minimal runtime overhead and maximal type safety?

## Decision Drivers

* **Safety**: Argument access in handlers should be "correct by construction" and compiler-provable where possible.
* **Ergonomics**: Accessing values should be straightforward without repeating string names.
* **Performance**: Avoid hash lookups or linear searches during command execution.
* **Consistency**: Flags and positional arguments should follow the same access pattern.
* **Phased migration**: The decision must set direction now without coupling Phase 2 to the later accessor-removal and migration work.
* **Related requirements**: FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-004, FUNC-HCAA-005.

## Considered Options

* **String-based lookup**: Continue using `Ctx.Get_Argument (Name)` or `Ctx.Get_Flag (Name)`.
* **Index-based lookup**: Use numeric indices (e.g., `Ctx.Get_Argument (1)`).
* **Captured handles with phased transition (Chosen)**: Capture `Argument_Access` or `Flag_Access` during registration and use these handles for typed access in handlers while retaining legacy context lookups as a temporary compatibility surface.

## Decision Outcome

Chosen option: **Captured handles with phased transition**, because it defines the future-facing handler access model around handles that are established at registration time while preserving a truthful account of the current codebase state.

For new handler-facing guidance, examples, and follow-on design work, argument, option, and flag access is defined in terms of captured handles and typed accessors. The existing execution-context lookup surface remains a temporary legacy compatibility layer until the downstream narrowing work removes it.

### Scope and Limitations

* **Transition State**: Legacy execution-context lookup accessors still exist in Phase 2. They are retained only as compatibility surface pending later removal and migration.
* **Deferred Deletions**: This ADR establishes policy and direction only. Deletion of legacy `Context` lookup APIs (including name-based and index-based accessors) is deferred to `EXECUTION-CONTEXT-NARROW`.
* **Validation Callbacks**: Redesign of validation callbacks to use this pattern is deferred to `VALIDATION-CALLBACK-ARG-REF`.
* **Flags**: This policy applies to flags as well. New handler-facing usage must prefer captured `Flag_Access` with `Flags.Is_Set`, while `Ctx.Get_Flag (Name)` remains legacy compatibility until later removal.
* **Constrained Strings**: Typed constrained-string access over captured handles is deferred to `CONSTRAINED-STRINGS`.

## Pros and Cons of the Chosen Option

### Positive Consequences

* **Type Safety**: Handlers use handles that are linked to specific registration calls, reducing the risk of typos.
* **Performance**: Access via handle is typically a direct pointer/reference dereference rather than a map lookup.
* **Refactoring Friendly**: Renaming an argument's string name does not break the handler logic since the handle remains unchanged.
* **SPARK Friendly**: Handle-based access is easier to reason about formally than string-based lookup.
* **Honest transition**: The decision sets architectural direction now without falsely claiming that all existing lookup APIs have already been removed.

### Negative Consequences

* **State Management**: Application code must manage the lifecycle of these handles (typically as library-level or record-level variables).
* **Migration Effort**: Existing handlers must be updated to capture and use handles.
* **Temporary dual surface**: Documentation and later implementation phases must tolerate both the preferred pattern and the legacy compatibility API until narrowing work lands.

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

## Links

* Related to: FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-004, FUNC-HCAA-005
* Depends on: ADR-0003 (SPARK Gold Target), ADR-0011 (Polymorphic Argument Hierarchy)
* Complemented by: VALIDATION-CALLBACK-ARG-REF, EXECUTION-CONTEXT-NARROW, CONSTRAINED-STRINGS
* Implemented by: `docs/tech-specs/handler-captured-arg-access.md`
