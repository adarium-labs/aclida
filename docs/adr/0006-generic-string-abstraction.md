# Generic String Abstraction for User-Chosen String Types

* Status: superseded by [ADR-0045](0045-utf8-string-type.md) (human decision 2026-12-01, utf8-string-type D1)
* Deciders: Project maintainers
* Date: 2025-12-24; amended 2026-10-06 (outcome rewritten around anystrings); superseded 2026-12-01
* Superseded by: ADR-0045 (whole record: one UTF-8 representation replaces the build-time anystrings backend)

## Context and Problem Statement

Aclida needs to handle string data throughout the CLI parsing process. Ada has multiple string representations: Standard.String (Latin-1), Ada.Strings.Unbounded, UTF-8 encoded strings, VSS (Virtual String Subsystem), and UXStrings. How should we design the string handling to be both flexible and SPARK-compatible?

## Decision Drivers

* SPARK compatibility requires predictable, provable string operations
* Users may have different string requirements (UTF-8, Unicode, domain-specific)
* Standard.String is limited to Latin-1 but is simple and SPARK-compatible
* Future support for VSS/UXStrings should not require framework redesign
* Related requirements: FUNC-VAL-001 (type-based validation), FUNC-VAL-006 (value validation)

## Considered Options

* Hardcode Standard.String throughout
* Use Ada.Strings.Unbounded everywhere
* Generic signature package (Generic_Strings pattern)
* Abstract tagged type hierarchy
* String interface crate with a build-time backend (`anystrings`)

## Decision Outcome

Chosen option: program against a string **interface, not an implementation**,
provided by the `anystrings` crate, with the backend chosen at build time.

Every Aclida unit that handles strings `with`s the anystrings package
`String_Types` and uses its `String_Type` and `Character_Type` (for example
`libs/common/src/aclida-containers-string_vectors.ads`). The backend behind
`String_Types` is selected by the `STRING_TYPE` scenario variable
(`libs/cli/aclida_cli.gpr`, `String_Type_Choice`):

| `STRING_TYPE` | `String_Type` |
|---|---|
| `standard` (default) | `Ada.Strings.Unbounded.Unbounded_String`, `Character_Type` = `Character` |
| `wide_string` | `Unbounded_Wide_String` |
| `wide_wide_string` | `Unbounded_Wide_Wide_String` |
| `uxstring` | `UXStrings.UXString` |
| `vss` | `VSS.Strings.Virtual_String` |
| `custom` | user-supplied sources (`STRING_PATH`) |

The default is therefore `Unbounded_String`, not a UTF-8 `Standard.String`.
`String_Type` is the only string type allowed in public APIs, and code must
build and behave identically on every backend (AGENTS.md § Backend
portability).

An earlier version of this ADR chose a generic signature package
(`Generic_Strings`), instantiated by the user with a preferred string type.
That design was not built. A build-time backend gives the same choice of
string type without threading a generic formal string type through every
unit of every crate: units name `String_Types.String_Type` directly, and no
Aclida package is generic over the string type. The cost is that the choice
is made once per build, not per instantiation.

### Positive Consequences

* Users can build on VSS, UXStrings, the wide backends, or a custom string
  package
* Aclida code depends on one interface (`String_Types`), not on a concrete
  string representation
* No generic instantiation for users: the backend is a build switch
* Clear abstraction boundary for string operations
* New backends can be added in `anystrings` without changing Aclida code

### Negative Consequences

* One backend per build: two backends cannot coexist in one program
* The default `standard` backend hides most portability bugs; string-handling
  changes must be checked on a wide backend and on `uxstring` too
* String conversion may be needed at boundaries (for example the UTF-8 byte
  view `As_UTF_8` used by `libs/common/src/aclida-conversion.adb`)
* Build artefacts are partitioned per backend (`lib/<STRING_TYPE>`,
  `bin/<STRING_TYPE>/` for tests)

## Pros and Cons of the Options

### Hardcode Standard.String

* Good, because simple and SPARK-compatible
* Good, because no generic instantiation needed
* Bad, because limited to Latin-1 (no UTF-8 support)
* Bad, because cannot support Unicode-aware applications

### Use Ada.Strings.Unbounded

* Good, because flexible length handling
* Good, because familiar to Ada developers
* Bad, because not SPARK-compatible
* Bad, because heap allocation overhead

### Generic Signature Package (earlier choice, not built)

* Good, because maximum flexibility
* Good, because SPARK-compatible when instantiated with Standard.String
* Good, because users choose appropriate string type
* Bad, because requires generic instantiation

### Abstract Tagged Type Hierarchy

* Good, because object-oriented extensibility
* Bad, because dispatching is less SPARK-friendly
* Bad, because runtime overhead
* Bad, because more complex implementation

### String Interface Crate with Build-Time Backend (chosen)

* Good, because Aclida code names one interface (`String_Types`) on every backend
* Good, because no generic formal string type is threaded through every unit
* Good, because users choose the backend without instantiating anything
* Bad, because the backend is fixed per build
* Bad, because portability bugs only show on the non-default backends

## Implementation Notes

* The crate is `anystrings` (`libs/cli/alire.toml`, `libs/common/alire.toml`),
  consumed through a filesystem pin until it is published.
* Its package `String_Types` defines `String_Type`, `Character_Type`,
  `Empty_String`, the basic operations (length, element access, slicing,
  comparison) and the conversions, including the UTF-8 byte view.
* The backend is chosen with the `STRING_TYPE` environment variable at build
  time (default `standard`), declared in each crate's project file
  (`libs/cli/aclida_cli.gpr`, `libs/style/aclida_style.gpr`, …). The wide
  backends also read `ANYSTRING_WIDE_ENV_ENCODING` (default `utf_8`).
* Local validation on another backend: AGENTS.md § Backend portability.

## Links

* Related to: FUNC-VAL-001, FUNC-VAL-006, FUNC-PARSE-002
* Related: ADR-0018 (user-value getters return `String_Type`)
