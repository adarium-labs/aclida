# String_Type Return for User-Value Getters

* Status: superseded by [ADR-0045](0045-utf8-string-type.md) (human decision 2026-12-01, utf8-string-type D2)
* Deciders: Aclida Contributors
* Date: 2026-06-09; amended 2026-10-06 (removed getters, T3 follow-up closed, backend list); superseded 2026-12-01
* Superseded by: ADR-0045 (whole record: getters return `UTF_8_String`, plus the raw-octets getter)

## Context and Problem Statement

Aclida supports multiple string backends via the `anystrings` crate (ADR-0006): `standard`,
`wide_string`, `wide_wide_string`, `uxstring` and `vss`, plus a `custom` choice
(`String_Type_Choice` in `libs/cli/aclida_cli.gpr`). The selected backend is fixed at build time via
the `STRING_TYPE` variable. User-supplied values — argument values, option values, execution-context
values — flow through the parser and AST at `String_Type` resolution, but a set of 14 value-extraction
getters in `Aclida.CLI.Parsing.AST`, `Aclida.CLI.Context`, and `Aclida.CLI.Command.Options` was
returning `Standard.String`. On non-Latin-1 backends any codepoint outside U+0000–U+00FF was silently
replaced by `?` via the implicit `To_Latin_1` conversion inside those getters, making round-trip
fidelity impossible for applications using wide or Unicode-extended backends.

## Decision Drivers

* Callers that receive user-supplied values should not lose information silently.
* The framework must behave identically on all supported backends (`standard`, `wide_string`,
  `wide_wide_string`, `uxstring`, `vss`).
* ADR-0006 establishes `String_Type` as the public API surface for user-visible strings; the affected
  getters are part of that surface.
* Keeping the API single-entry (one getter per concept) is preferable to proliferating overloads.

## Considered Options

* **Keep `Standard.String` return** — document the truncation as a known limitation.
* **Dual overloads** — add `Get_X_As_String_Type` alongside the existing `Get_X : String` getter.
* **Migrate to `String_Type` exclusively** — change each getter's return type; update callers.

## Decision Outcome

Chosen option: "Migrate to `String_Type` exclusively", because it is the only option that eliminates
the silent data-loss bug, keeps the API surface minimal, and is consistent with ADR-0006.

Callers that must ultimately produce `Standard.String` output (e.g., `Ada.Text_IO.Put_Line`) call
`To_Latin_1` at the I/O boundary and annotate the site with `--  XXX(t3):` to mark it for T3
(OS-wrapper) follow-up work. That follow-up is closed for the library: `libs/*/src` holds no
`XXX(t3)` marker, and the CLI reads the process through the anystrings OS wrappers
(`String_Types.Command_Line`, `String_Types.Environment` in
`libs/cli/src/aclida-cli-commands-root_command.adb`). Nine markers remain in example handlers
(`libs/cli/examples/hook_points/`, `showcase_app/`, `telemetry_hook/`) at their own
`Ada.Text_IO` boundaries.

### Positive Consequences

* Round-trip fidelity on all backends: values returned equal values supplied, regardless of
  backend encoding.
* Uniform API: callers do not need to choose between two overloads for the same concept.
* Test suite validates both `standard` and `uxstring` backends (1246 tests passed on each at the
  time of this decision).

### Negative Consequences

* Callers at I/O boundaries must call `To_Latin_1` explicitly; the conversion is no longer implicit.
* Some test assertions required wrapping string literals in `To_String_Type`, increasing verbosity.

## Pros and Cons of the Options

### Keep `Standard.String` return

* Good, because no caller changes are required.
* Bad, because wide/Unicode values are silently truncated — contradicts ADR-0006's portability goal.

### Dual overloads

* Good, because existing callers continue to compile unmodified.
* Bad, because the `String` overload perpetuates the truncation bug for callers that do not notice
  the second variant exists.
* Bad, because API surface doubles for no conceptual gain.

### Migrate to `String_Type` exclusively

* Good, because the truncation path is eliminated at the source.
* Good, because the API remains minimal and consistent with the rest of the framework.
* Bad, because all call sites that compare or concatenate getter results with `Standard.String`
  literals must be updated.

## Affected Getters (14 total)

| Module | Getter |
|--------|--------|
| `Aclida.CLI.Parsing.AST` | `Get_Argument`, `Get_Option_Value`, `Get_Subcommand_Name` |
| `Aclida.CLI.Context` | `Get_Value` (Option_Result), `Get_Argument`¹, `Get_Raw_Argument`¹ |

¹ Since removed: EXECUTION-CONTEXT-NARROW deleted the by-name context accessors (ADR-0015;
`libs/cli/src/aclida-cli-context.ads`). Values are read through captured handles
(`Get_Value` on an `Argument_Access`, `libs/cli/src/aclida-cli-arguments.ads`), which return
`String_Type` as well.
| `Aclida.CLI.Command.Options` | `Get_Default_Value`, `Get_Description`, `Get_Long_Name`, `Get_Short_Name_As_String`, `Get_Environment_Variable`, `Get_Value` (on Option), `Get_Group`, `Get_Alias` |

## Links

* Informed by [ADR-0006](0006-generic-string-abstraction.md) — Generic String Abstraction
* T3 follow-up (closed): the OS-boundary wrappers (`Command_Line`, `Environment`, `Directories`)
  were to remove the remaining `XXX(t3)` markers once wide-backend OS adapters were in place;
  `libs/*/src` has none left (see Decision Outcome for the example handlers).
