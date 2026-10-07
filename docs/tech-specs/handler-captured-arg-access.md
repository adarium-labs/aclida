# Technical Specification: Handler Captured Argument Access

**Requirements:** FUNC-HCAA-001, FUNC-HCAA-002, FUNC-HCAA-003, FUNC-HCAA-004, FUNC-HCAA-005
**Date:** 2026-05-18
**Status:** Implemented (roadmap HANDLER-CAPTURED-ARG-ACCESS done)
**ADR:** `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`

## 1. Overview

This specification defines the Phase 2 design package for the
handler-captured-argument-access feature. The feature standardizes how command
handlers access registered arguments, options, and flags: application code
captures registration-time handles and handlers read runtime state through typed
accessors on those captured handles.

This specification is intentionally phase-scoped. It documents and normalizes a
pattern that the codebase already supports today; it does not delete the legacy
execution-context lookup APIs, redesign validation callbacks, or migrate all
existing call sites. Those follow in downstream features once the captured-handle
direction is documented and approved.

## 2. Scope and Non-Goals

### 2.1 In Scope

Phase 2 establishes the technical design and architectural rationale for:

* capturing `Argument_Access` and `Flag_Access` values during registration;
* reading positional arguments and options through `Has_Value` / `Get_Value` on
  captured handles;
* reading flags through `Flags.Is_Set` on captured handles;
* treating captured-handle access as the preferred handler-facing pattern for
  new examples, tests, and follow-on specification work;
* documenting the transition boundary between the preferred pattern and the
  temporary legacy compatibility surface.

### 2.2 Non-Goals

This phase does **not**:

* delete any existing execution-context lookup accessor;
* redesign validation callbacks to accept captured handles;
* migrate the recorded 122 name/index lookup call sites;
* introduce constrained-string typed access over captured handles;
* add runtime deprecation machinery or enforcement beyond the documented
  architectural direction.

## 3. Current Architecture and Evidence

The design is based on already-recorded local evidence summarized in
`.ai/.dev-state.json`.

### 3.1 Registration-Time Handles Already Exist

The feature does not invent a new storage model. Existing factory functions
already return capturable access values:

* `aclida-cli-arguments.ads:364`
* `aclida-cli-arguments.ads:385`
* `aclida-cli-arguments.ads:410`

Those recorded locations correspond to `New_Argument`, `New_Option`, and
`New_Flag` returning access types that application code can retain.

### 3.2 Root Command Already Preserves Handle Identity

Recorded local evidence shows that root-command registration stores the user
handle directly and later parsing populates the same registered object:

* `root_command.adb:615-655` — registration stores the caller-visible access
  reference directly;
* `root_command.adb:1835,1848-1850` — parsing retrieves the registered argument
  and populates the same object during execution.

This is the architectural basis for FUNC-HCAA-004.

### 3.3 Existing Context Lookups Are Transitional Compatibility Surface

Recorded local evidence also shows that the current execution context still
contains lookup-oriented accessors:

* `context.ads:137-147`
* `context.adb:428-439`

These accessors remain present in Phase 2. They are treated as legacy
compatibility surface pending the downstream narrowing feature rather than as
the preferred long-term handler model.

### 3.4 Existing Proof of Viability

The codebase already contains a working captured-handle example:

* `advanced_parsing.adb:123-156` — captures handles during registration;
* `advanced_parsing_handlers.adb:158,172-174` — uses typed access on those
  handles in handler code.

This existing example is the proof that the pattern is viable today. Phase 5
will later convert one canonical user-facing example specifically for this
feature.

## 4. Affected Packages and Documentation Surface

| Package / Document | Phase 2 Change | Rationale |
|--------------------|----------------|-----------|
| `docs/requirements/02-functional/cli/handler-captured-arg-access.sdoc` | Existing approved input | Defines the approved requirement set for this feature. |
| `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md` | New ADR | Records the architectural direction and transition-state wording. |
| `docs/tech-specs/handler-captured-arg-access.md` | New tech spec | Defines the phase-scoped design and downstream boundaries. |
| `Aclida.CLI.Arguments` | No code change in Phase 2 | Existing factories already provide capturable handles and establish the design basis. |
| `Aclida.CLI.Commands.Root_Command` | No code change in Phase 2 | Existing registration and parsing logic already preserve handle identity; validation callback redesign is deferred. |
| `Aclida.CLI.Context` | No code change in Phase 2 | Existing lookup APIs remain as temporary compatibility surface until later narrowing/removal. |
| Example programs | No code change in Phase 2 | Existing `advanced_parsing` serves as proof of viability; canonical example conversion is deferred to Phase 5. |

Phase 2 is therefore documentation-led. It records the intended handler-access
direction before later phases update public specs, tests, examples, and any
necessary implementation details.

## 5. Captured-Handle Pattern Definition

### 5.1 Registration-Time Capture

Application code captures the handle returned or exposed by registration and
retains that value for later handler use. This applies uniformly to positional
arguments, value options, and flags.

The captured handle is the stable identity that bridges registration and
execution. Later handler logic should therefore be expressed in terms of the
registered object, not a name string or positional index that must be resolved
again at runtime.

### 5.2 Handler-Time Typed Access

For positional arguments and options, handler access is defined around typed
package accessors on the captured handle:

* `Has_Value`
* `Get_Value`

This specification intentionally uses only those accessor names because the
feature state marks them as authoritative for this slice of the design.

### 5.3 Handler-Time Flag Access

For flags, handler access is defined around:

* `Flags.Is_Set`

Flags follow the same architectural rule as value-bearing arguments: capture at
registration, observe through the captured handle at execution.

### 5.4 Registration-To-Execution Identity

The pattern relies on the same object being observed throughout the lifecycle:

1. registration creates or exposes the handle;
2. root-command registration stores that handle directly;
3. parsing populates the registered object;
4. the handler reads the populated state from the same captured handle.

This is why the feature can be documented now without introducing a new runtime
indirection layer.

## 6. Transition State and Downstream Boundaries

### 6.1 Legacy Compatibility Surface

Phase 2 does not claim that existing name-based or index-based execution-context
accessors are already gone. They remain present as temporary compatibility
surface for existing code until the dedicated narrowing feature performs the
deletion and migration work.

The practical rule in this phase is therefore:

* new handler-facing guidance uses captured handles;
* legacy execution-context lookups remain tolerated only as transitional
  compatibility;
* later phases remove the compatibility surface once the migration plan is ready.

### 6.2 VALIDATION-CALLBACK-ARG-REF

Validation callbacks are explicitly outside this phase. Recorded local state
identifies `root_command.adb:412,418,428` as the only non-mechanical redesign
site because callback signatures still rely on name-based lookup. That redesign
is deferred to `VALIDATION-CALLBACK-ARG-REF`.

### 6.3 EXECUTION-CONTEXT-NARROW

Removal of execution-context lookup accessors and migration of the recorded 122
call sites is deferred to `EXECUTION-CONTEXT-NARROW`. This includes
`Get_Argument*`, `Get_Option`, `Get_Flag`, and `Get_Argument_Ref` removal or
narrowing work.

### 6.4 CONSTRAINED-STRINGS

Typed constrained-string access over captured handles is intentionally deferred
to `CONSTRAINED-STRINGS`. This phase only standardizes the general captured-handle
pattern and the core accessor vocabulary.

## 7. Risks and Mitigations

| Risk | Impact | Mitigation |
|------|--------|------------|
| Phase 2 wording sounds like immediate API removal | Misstates current framework behavior and couples this feature to Phase 3 | Keep an explicit transition-state section in both ADR and tech spec. |
| Validation callbacks get pulled into this scope | Blurs the only non-mechanical redesign boundary | Name `VALIDATION-CALLBACK-ARG-REF` explicitly as deferred work. |
| Multiple accessor vocabularies emerge | Later specs/tests/examples diverge | Treat `Get_Value`, `Has_Value`, and `Flags.Is_Set` as the sole authoritative names for this feature slice. |
| Existing proof-of-viability is mistaken for the final canonical example | Documentation may skip the later example-conversion phase | State that `advanced_parsing` proves viability today, while Phase 5 still chooses one canonical user-facing example. |

## 8. Testing Strategy

Testing is future-facing in this phase. No new tests are added here, but later
phases should derive their cases directly from the approved requirements and the
transition boundary documented above.

| Requirement | Later Verification Focus |
|-------------|---------------------------|
| `FUNC-HCAA-001` | Registration code can capture and retain handler-visible handles. |
| `FUNC-HCAA-002` | Handlers can read positional arguments and options through `Has_Value` / `Get_Value` on captured handles. |
| `FUNC-HCAA-003` | Handlers can read flags through `Flags.Is_Set` on captured handles. |
| `FUNC-HCAA-004` | Registration, parsing, and dispatch observe the same registered object identity. |
| `FUNC-HCAA-005` | New handler-facing examples/tests follow captured-handle access rather than context lookup by name or index. |

The future phase sequence is:

1. public Ada-spec documentation updates to reflect the pattern;
2. AUnit tests that prove the pattern end-to-end;
3. one canonical example converted to the pattern;
4. any minor implementation adjustments required by the canonical example;
5. later narrowing/removal work in downstream features.

## 9. Links and Traceability

* Requirements: `FUNC-HCAA-001` through `FUNC-HCAA-005`
* ADR: `docs/adr/0015-ban-name-and-index-lookups-in-handlers.md`
* Downstream features: `VALIDATION-CALLBACK-ARG-REF`, `EXECUTION-CONTEXT-NARROW`, `CONSTRAINED-STRINGS`
* Authoritative local state: `.ai/.dev-state.json`
