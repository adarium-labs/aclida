# Architecture Decision Records

This directory contains Architecture Decision Records (ADRs) for the Aclida CLI Framework.

## What is an ADR?

An Architecture Decision Record captures an important architectural decision made along with its context
and consequences.

## Format

We use the [MADR](https://adr.github.io/madr/) (Markdown Any Decision Records) format.

## Naming Convention

ADRs are numbered sequentially:
- `0001-record-architecture-decisions.md`
- `0002-use-applicative-pattern.md`
- etc.

## Status

Each ADR has a status (the `* Status:` header line holds exactly one of these values):
- **proposed**: Under discussion
- **accepted**: Decision has been made
- **accepted, partially superseded**: Decision holds, except for the points a later ADR replaced (listed in its `* Superseded by:` line and annotated in place)
- **deprecated**: Decision is no longer recommended, with no replacement
- **superseded**: Replaced by another ADR (the file stays as a tombstone)

## Links between ADRs

Relations are declared in the header, right after `* Date:`, with only these terms:
`* Supersedes:`, `* Superseded by:`, `* Amends:`, `* Amended by:`, `* Extends:`, `* Extended by:`.
Each target names the point or section concerned, e.g. `* Amended by: ADR-0034 (§9)`.
Every link is reciprocal: if ADR A says `Amends: B`, ADR B says `Amended by: A`.
An ADR amended in place records the date in its `* Date:` line (`2026-09-28; amended 2026-09-29 (…)`).

## Index

| ID | Title | Status |
|----|-------|--------|
| [0001](0001-record-architecture-decisions.md) | Record Architecture Decisions | accepted |
| [0002](0002-use-applicative-pattern.md) | Use Applicative Pattern for Parser Composition | superseded |
| [0003](0003-spark-gold-target.md) | Target SPARK Gold Level for Core | accepted |
| [0004](0004-local-priority-conflict-resolution.md) | Local Priority for Conflict Resolution | accepted |
| [0005](0005-mono-repo-structure.md) | Mono-repo Structure with Separate Libraries | accepted |
| [0006](0006-generic-string-abstraction.md) | Generic String Abstraction for User-Chosen String Types | superseded |
| [0007](0007-lexer-parser-architecture.md) | Separate Lexer and Parser Architecture | accepted |
| [0008](0008-vaton-integration.md) | Vaton Library Integration for Numeric Conversion | accepted |
| [0009](0009-generic-type-system.md) | Generic Type System for Constrained Value Types | accepted |
| [0010](0010-functional-result-types.md) | Functional Library for Result Types | accepted |
| [0011](0011-polymorphic-argument-hierarchy.md) | Polymorphic Argument Type Hierarchy | accepted |
| [0012](0012-posix-short-option-compliance.md) | POSIX Short Option Syntax Compliance | accepted |
| [0013](0013-root-command-entry-point.md) | Root Command Entry Point Pattern | accepted |
| [0014](0014-shell-completion-architecture.md) | Shell Completion Architecture | accepted |
| [0015](0015-ban-name-and-index-lookups-in-handlers.md) | Ban Name and Index Lookups in Handlers | accepted |
| [0016](0016-discriminated-terminal-width-configuration.md) | Discriminated Terminal Width Configuration with Auto-Detection | accepted |
| [0017](0017-pluggable-value-providers-instead-of-bundled-config-parsers.md) | Pluggable Value Providers Instead of Bundled Config Parsers | accepted |
| [0018](0018-string-type-for-user-value-getters.md) | String_Type Return for User-Value Getters | superseded |
| [0019](0019-terminal-output-abstraction.md) | Terminal Output Abstraction with Deferred-Style Buffer | accepted |
| [0020](0020-provider-pattern-conventions.md) | Provider Pattern Conventions | accepted |
| [0021](0021-radix-literals-front-end.md) | Radix_Literals as Multi-Radix Front-End to Vaton | accepted |
| [0022](0022-explicit-topic-declaration-vs-handler-inference.md) | Explicit Topic Declaration vs. Inference from a Missing Handler | accepted |
| [0023](0023-pivot-first-command-ir-export.md) | Pivot-First Command IR Export: Single Lossless JSON Artifact, x-aclida-* Namespace | accepted, partially superseded |
| [0024](0024-renderers-as-external-schema-only-tools.md) | Man-Page and Markdown Renderers as External Schema-Only Tools | accepted, partially superseded |
| [0025](0025-multi-format-doc-tool-crate.md) | Multi-Format External Documentation Tool Crate (One Crate, Format Selector) | accepted, partially superseded |
| [0026](0026-completion-polish-pivot-direction.md) | Completion Engine Polish with Deferred Pivot-Format Consumer | accepted |
| [0027](0027-i18n-framework-agnostic-translation-seam.md) | Framework-Agnostic Translation Seam for User-Visible Messages | accepted |
| [0028](0028-docgen-dogfooding-cli-dependency.md) | Docgen Dogfooding: `aclida-doc` Authored with the Aclida CLI Library | accepted |
| [0029](0029-option-occurrence-policy.md) | Option Occurrence Policy: Arity per Occurrence, Single by Default | accepted, partially superseded |
| [0030](0030-diagnostic-value-and-rendering.md) | Diagnostic Value Separate from Rendering, Spans on the Command Line | accepted |
| [0031](0031-option-arity-surface.md) | Option Value Surface: Option_Arity, Optional Values, Delimiters, Default Hints | accepted |
| [0032](0032-command-scoped-environment-variables.md) | Command-Scoped Standalone Environment Variables | accepted |
| [0033](0033-ir-dialect-alignment-aclida-2.md) | Command IR Dialect Alignment on OpenCLI 0.1: the `aclida-2` Schema | accepted |
| [0034](0034-command-scoped-constraints.md) | Command-Scoped Constraints | accepted |
| [0035](0035-documentation-facts-in-the-ir.md) | Documentation Facts in the Command IR | accepted |
| [0036](0036-help-extension-pull-facade.md) | Help Extension Contract as a Pull Facade over the Owning Document Handle | accepted |
| [0037](0037-retire-global-defaults-config.md) | Retire the Global `Aclida.Defaults.Config` and `Help_Styles`: Texts through the i18n Seam, Tunables and Palettes per Root | accepted |
| [0038](0038-application-registered-shell-backends.md) | Application-Registered Completion Shell Backends behind an Abstract Interface and a Per-Root Registry | proposed |
| [0039](0039-in-house-damerau-levenshtein.md) | In-house Bounded Damerau-Levenshtein Distance for Typo Suggestions | accepted |
| [0040](0040-carrier-boundary-for-spark-legality.md) | Carrier Boundary: SPARK Units Store Handler Indices, a SPARK_Mode Off Package Owns the Access Values | superseded |
| [0041](0041-value-conversion-failure-as-result.md) | Value Conversion Reports Failure as a Result, Not an Exception (X3) | accepted |
| [0042](0042-callback-carriers-documented-off-boundary.md) | Callback Carriers: Opaque Handles, a Documented SPARK_Mode Off Dispatch Boundary, E-pull as the Terminal Layer | accepted |
| [0043](0043-option-occurrence-state-and-registry-queries.md) | Option Occurrence State, Value Source and the No-Copy Registry Queries | accepted |
| [0044](0044-root-ownership-argument-arena-opaque-handles.md) | Root Ownership, Argument Arena and Opaque Handles | accepted |
| [0045](0045-utf8-string-type.md) | One UTF-8 String Type at the Public API: `UTF_8_String`, Private Owned Storage, Text and Raw Argument Values | accepted |
| [0046](0046-assertion-policy-for-common-sources.md) | Assertion Policy for the Common Sources: No `-gnata` on a Project Whose Binary Ships `common/src` | accepted |
| [0047](0047-library-visibility-policy.md) | Library Visibility Policy: Ada Private Children, GPR `Library_Interface` and a Separate Ledger of the Promised API | proposed |
