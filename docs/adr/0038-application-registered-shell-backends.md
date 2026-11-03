# Application-Registered Completion Shell Backends behind an Abstract Interface and a Per-Root Registry

* Status: accepted (human design gate 2026-10-12, A59)
* Deciders: Project maintainers (Track 2 design gate for the `shell-backends` episode, decision A39)
* Date: 2026-10-12
* Extends: ADR-0014 (Shell Completion Architecture)
* Follows: ADR-0020 (Provider Pattern Conventions)
* Constrained by: ADR-0037 (per-root configuration, no process-global registry), ADR-0015
  (captured handles), ADR-0006 (`String_Type`)

## Context and Problem Statement

`llr_20_shell.32` / FUNC-SHELL-009 requires an extensible shell backend architecture: a shell
backend interface defines the contract for script generation, each backend generates and formats
its shell-specific script and output, new shells can be registered at application setup time, and
the `completion` subcommand dynamically lists all registered shells. The current implementation
is closed: `Shell_Kind is (Bash, Zsh, Fish, Powershell)` and every catalog fact, generation
function, formatting function, detection probe and install path is a `case` over that
enumeration. No application can add Elvish, Nushell or a custom shell environment.

How should shell backends become an application-facing extension point while the four built-ins
stay byte-identical, state stays per root (ADR-0037), handlers keep using captured handles
(ADR-0015), and shell selection keeps rejecting unknown shells with the same diagnostic?

## Decision Drivers

* **Open contract.** One interface that the built-ins and third-party backends both implement;
  matching clap's `Generator` trait, which is validated by the separate `clap_complete_nushell`
  crate (survey in `docs/tech-specs/shell-backends.md` §2).
* **Per root, no globals.** Registration attaches to a `Root_Command`; no process-global mutable
  registry (ADR-0037). click's module-level `_available_shells` is the counter-example.
* **Captured handles.** Registration returns/stores a non-owning access handle, as
  `Value_Provider` and `Shortcut_Provider` already do (ADR-0015, ADR-0020).
* **Byte-identical built-ins.** Scripts, formatted output, install paths, listings and detection
  results for the four built-ins must not change (goldens, e2e, `.pot`).
* **AoRTE.** No exception as control flow: registration failures are
  `Aclida.Results.Result_Type`, lookup of an unknown name returns null and yields the existing
  diagnostic.
* **IR fidelity.** The `completion` positional's `acceptedValues` in the command IR must keep
  reflecting the registered shells (`llr_21_command_ir_json_dump`).
* **No proof-boundary move.** Script generation stays Non-SPARK; the registry reuses the existing
  SPARK formal-vector-of-handle pattern.
* **Pre-release.** Breaking changes are free; the existing `Shell_Kind` dispatch helpers and their
  tests may be reshaped.

## Considered Options

* **Option A — abstract tagged `Shell_Backend` + per-root registry (chosen).** Built-ins become
  instances; the registry lives on `Root_Command`; the selector is registry-aware.
* **Option B — keep the public `Shell_Kind` enum, add a registered-backend handle.** Two public
  selection representations and two dispatch paths.
* **Option C — a record of access-to-subprogram callbacks.** No tagged type; a record of function
  pointers per backend.

## Decision Outcome

Chosen option: **Option A**. It is the only option that gives the LLR a single uniform contract
(the built-ins are instances too), keeps third-party shells first-class, and stores extensibility
per root without globals, while reusing the project's established provider pattern.

The design (full detail in `docs/tech-specs/shell-backends.md` §3–§4):

* New `Aclida.CLI.Completion.Shells.Backend`: abstract tagged limited `Shell_Backend` with
  dispatching primitives — identity (`Name`, `Display_Name`, `Description`, `Aliases`,
  `Usage_Example`), version gate (`Minimum_Version`, `Is_Version_Supported`), generation
  (`Generate_Script`, `Format_Output`, `Generate_Install_Instructions`), detection descriptors
  (`Version_Env_Vars`, `Edition_Env_Vars`, `Hint_Env_Vars`, `Shell_Name_Suffixes`,
  `Detection_Priority`), and installation (`Is_Install_Supported`, `Resolve_Install_Path`,
  `Reload_Hint`, `Unsupported_Message`). `Install_Status` / `Resolved_Install_Path` move here.
* New `Aclida.CLI.Completion.Shells.Registry`: `Shell_Backend_Registry` holding non-owning
  handles in registration order; `Register(..., Result)` fails fast on a name/alias collision;
  `Find(Name)` selects a backend; `Length`/`Element` support listing. The registry also provides
  the **registry-aware selector argument** used for `completion <shell>`.
* New `Aclida.CLI.Completion.Shells.Builtins`: the four built-in instances, delegating to the
  unchanged catalog and the four `…Shells.*_Backend` children, so output is byte-identical.
* `Root_Command` gains `Register_Shell_Backend`, `Shell_Backend_Count`, `Shell_Backend_At`
  and a private per-root registry field; there is no removal or replacement operation
  (`llr_20_shell.40`, A63). Root creation pre-registers the four built-ins in the fixed order
  Bash, Zsh, Fish, Powershell, before any application backend (`llr_20_shell.39`).
* `Shells` keeps `Shell_Kind` and the `Kind_*` catalog as built-in facts (no longer the extension
  mechanism). `Shells.Detect` and `Completion.Install` become registry/backend driven.

### Positive Consequences

* A third party adds a shell by implementing one tagged type and calling
  `Register_Shell_Backend`; no framework change, no global state.
* The four built-ins exercise the same interface, so the interface is tested by the default
  configuration and cannot rot.
* The `completion` positional's allowed values, the help listing and the IR `acceptedValues`
  derive from the registry and stay populated, including for registered shells.
* Detection becomes a per-backend descriptor, removing the fixed `Probe_Priority` constant and the
  package-level catalog coupling.
* The registry reuses the exact `Value_Provider` handle/vector pattern; SPARK status and container
  discipline are unchanged.

### Negative Consequences

* `completion <shell>` can no longer be a fixed `Constrained.Enumerations (Shell_Kind)` argument;
  the selector becomes a registry-aware argument entity (more code than an enum instance).
* Adds public API to `Root_Command` (three subprograms, `Register_Shell_Backend` in a procedure
  and a function form) and two new units (`Backend`, `Registry`);
  `Shells.Arguments`' `Shell_Enums` instantiation leaves the selection path.
* Name/alias collision policy, custom-backend detection priority and custom `--install` paths
  become policy questions the human gate must settle (`docs/tech-specs/shell-backends.md` §12).
* Existing tests that read the selector as a `Shell_Kind` value migrate to the registry.
* `llr_20_shell.32`'s `meta.status` is currently `implemented` with no honest test; it must be
  corrected during the episode.

## Pros and Cons of the Options

### Option A — abstract interface + per-root registry (chosen)

* Good, because the built-ins and third-party shells share one contract; the LLR is satisfied
  literally.
* Good, because clap's `Generator` + `clap_complete_nushell` validates the shape at scale.
* Good, because storage is per root and holds non-owning handles (ADR-0037, ADR-0015).
* Good, because listing, detection and the IR all share one source of truth.
* Bad, because the shell selector needs a new registry-aware argument entity.
* Bad, because built-in instances are an extra indirection layer over the existing children
  (mitigated: they delegate and change no bytes).

### Option B — keep the public enum, add a handle path

* Good, because it is the smallest migration; built-ins keep their typed selector.
* Bad, because there are two representations of "a shell" and two dispatch/listing/detection
  paths to keep consistent.
* Bad, because the "backend interface" would not cover the built-ins, weakening the LLR.
* Bad, because byte-identity of merged listings becomes harder to reason about.

### Option C — record of access-to-subprogram callbacks

* Good, because it avoids a tagged type and is a compact public surface.
* Bad, because it is not extensible: a new primitive changes the public record.
* Bad, because there is no `'Class` dispatch and no per-backend tag/state.
* Bad, because it contradicts ADR-0020's provider conventions for no benefit.

## Post-checkpoint refinements (post-implementation, A85)

The A59 design gate approved the indicative interface in
`docs/tech-specs/shell-backends.md` §4.1. Two API aspects were refined while
proving and wiring the implementation; they are recorded here because the ADR is
the durable decision record (feature review F3/F4).

* **`Nullable_Shell_Backend_Access` is `access constant Shell_Backend'Class`**
  (the approved sketch said `access all`). A mutable access component fails the
  SPARK formal container's `Copy_Element` ownership rule: the registry stores
  handles in `SPARK.Containers.Formal.Unbounded_Vectors`, and a `Copy_Element`
  over an access-to-variable element is not ownership-safe, so `Register` could
  not be proved with `access all`. An access-to-constant handle is the correct
  non-owning view for this contract in any case — every backend primitive is a
  function and the registry is specified as non-owning. Consequence for
  applications: a registered backend is read through the registry and can never
  be mutated through a registry handle; registration is unaffected, so the
  example's `Nu'Access` (access to a library-level mutable object) still
  converts to the access-to-constant handle and works.

* **`Registry.Element` carries `Pre'Class => Index <= Length (Registry)`** (the
  approved sketch used a plain `Pre`). `Element` is a dispatching primitive of
  the tagged registry type, and SPARK forbids a non-class-wide `Pre` aspect on a
  dispatching primitive; the class-wide form is required. The observable
  contract is unchanged, and callers still satisfy the same predicate.

* **Amendment (release-prep batch, 2026-10-14, W5-Q4).** The Decision Outcome
  first listed a `Remove_Shell_Backend` operation and said `Run` pre-registers
  the built-ins. Neither matches the decision taken at the LLR gate: A63 (design
  Q1) settled on no removal or replacement operation (`llr_20_shell.40`), and
  the built-ins are registered when the root is created, so the listing and the
  detection order start with them (`llr_20_shell.39`). The outcome text above is
  corrected; the API is unchanged.

## Known proof limitations

Resolved by the human decision of 2026-11-03 (developer-data contracts for
shell completion, `llr_20_shell.32`, `.51`, `.52`, `.53`). The backend and registry
units are proved free of run-time errors; five postcondition checks in the
`Aclida.Results` and formal-container instantiations remain, per the last row
of the table (they belong to other packets). The points below record how each
earlier limitation was discharged.

| Earlier limitation | Resolution |
|---|---|
| `Generate_Install_Instructions` and the collision message: anystrings `&` preconditions | The developer-provided data is bounded by documented class-wide contracts: names, aliases and display names by `Max_Name_Length` (256), usage examples and the application name by `Max_Text_Length` (4096). The collision message lower-cases the name character by character, because a whole-string `To_Lower` carries no length contract. |
| `Element`: handle null-exclusion | A ghost predicate `Is_Valid` (every stored handle is non-null) is a precondition of the registry operations and a postcondition of `Register`. A `Type_Invariant` was not usable: SPARK rejects it on a tagged type and on a private type designated by an access type, so the registry is now an untagged private type. |
| `Register`: `Result` discriminant check; container `Append` precondition | `Register` requires `Result` not constrained, and fails with a "registry is full" result at `Max_Registered_Backends` (64), which discharges the `Append` precondition. |
| Termination of dispatching calls (`Matches_Name`, `Is_Version_Supported`, `Generate_Install_Instructions`, `Find`) | An implicit `Always_Terminates` obligation on a function that dispatches cannot be discharged for an unknown overriding, and an explicit aspect would bind every overriding backend, Non-SPARK ones included. Tested on GNATprove 15.1: `Always_Terminates` on an abstract function is rejected with `incorrect placement of aspect "Always_Terminates"`, and a function calling a procedure that has the aspect is still flagged. These four operations are therefore procedures with an output parameter: a procedure without the aspect carries no termination obligation. |
| Feasibility of the abstract identity and descriptor functions | GNATprove cannot establish the feasibility of a postcondition on an abstract function, nor of an unconstrained array result. `Name`, `Display_Name`, `Usage_Example` and the four descriptor arrays are concrete with an empty default that a backend overrides. |
| `Register` growth contract | `Register` requires `Length (Registry) <= Max_Registered_Backends` and ensures the length grows by one on success and is unchanged on failure. The result is built as a record aggregate: the renamed `Success`/`Failure` constructors do not expose their discriminant to the proof of that postcondition. |
| Empty name or alias | `Register` rejects an empty canonical name or alias (`llr_20_shell.53`): the identity primitives now default to the empty value, which would otherwise match the empty selector value. |
| `Registry_Results.Get_Error` / `Get_Value`; container equivalence lemmas | Unchanged: they belong to `Aclida.Results` and to the formal-container instantiation, outside this decision. |

Global, termination and class-wide contracts declared on the interface bind
only overriders that are themselves in `SPARK_Mode => On`; a custom Non-SPARK
backend must honour them by convention (the bounds are also checked at run
time when assertions are enabled).

## Links

* Design: `docs/tech-specs/shell-backends.md` (survey, contracts, open questions)
* Extends: ADR-0014 (Shell Completion Architecture)
* Follows: ADR-0020 (Provider Pattern Conventions)
* Constrained by: ADR-0037 (no global registry), ADR-0015 (captured handles), ADR-0006
  (`String_Type`)
* Related: `llr_20_shell.32` (FUNC-SHELL-009), `llr_20_shell.34` (FUNC-SHELL-016),
  `llr_21_command_ir_json_dump`
* Updates: `docs/architecture/06-shell-completion.md`,
  `docs/architecture/03-building-blocks.md`
