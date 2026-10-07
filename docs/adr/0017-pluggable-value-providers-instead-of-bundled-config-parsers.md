# Pluggable Value Providers Instead of Bundled Config Parsers

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-06-08

## Context and Problem Statement

The roadmap item `CONFIG-FILES-TOML` (requirement FUNC-SHELL-003, originally
"Configuration Files") proposed that the framework read default values from
configuration files in JSON, YAML, and TOML. Implementing that literally means
the framework must bundle — and forever maintain — one or more format parsers.

Aclida targets SPARK Gold verification. Ada has no mature, SPARK-compatible
TOML/YAML/JSON ecosystem, so bundling a parser would mean either writing and
formally verifying one (a large, open-ended cost) or taking a heavy external
dependency that almost certainly cannot pass SPARK Gold — undermining the
project's headline guarantee and inflating the dependency surface. It would
also commit the project to a perpetual "why no INI/HCL/…?" format-coverage
debate.

How should the framework let applications source argument values from
configuration files (and other backends) without bundling a format parser?

## Decision Drivers

* SPARK Gold target: every bundled dependency must be SPARK-compatible or it
  weakens the core guarantee.
* Minimal dependency surface (NFR-DEP): no new external libraries.
* The value-source precedence chain already reserves a slot for this feature
  (FUNC-SHELL-002-C, position 3 "Configuration provider").
* Users have heterogeneous needs: TOML, JSON, `.env`, SQL, secret managers,
  remote configuration services — no single bundled format satisfies all.
* Project precedent: ADR-0006 (anystrings) already chose "interface, not
  implementation" for an analogous cross-cutting concern.

## Considered Options

* Bundle a TOML (and/or JSON/YAML) parser in the framework.
* Expose an abstract `Value_Provider` interface; users supply the loader.
* Do nothing (leave the precedence slot permanently reserved/unused).

## Decision Outcome

Chosen option: **"Expose an abstract `Value_Provider` interface."**

Aclida provides a `Value_Provider` interface so users supply argument values
from any source; the framework deliberately does **not** bundle a config-file
parser. The framework owns precedence resolution and value binding; format
parsing is entirely a user concern.

Concretely (FUNC-SHELL-003-A..-F):

* `Aclida.CLI.Value_Providers.Value_Provider` is an abstract tagged limited
  type with two dispatching primitives: `Lookup` (resolve one argument by long
  name within its declared command path) and `Name` (a diagnostic label used in
  error messages, e.g. *"error for field 'port' provided by the TOML provider"*).
* `Lookup` returns a four-state `Lookup_Result` — Found / Absent / Skipped /
  Failed — carrying values plus a `Sensitive` flag (Found) or an
  `Aclida.Errors.String_Error` (Failed). Implementations never raise across the
  package boundary.
* Providers are registered on the `Root_Command` and consulted in registration
  order; the first `Found` wins, with no cross-provider merging.
* Providers fill the `Configuration_Provider` slot (position 3) of the
  precedence chain `CLI > Environment > Configuration_Provider > Default`.
* A `Failed` result is aggregated (never fatal) and the next provider is still
  consulted; sensitive values are redacted from all framework-emitted output.

A reference example, `value-provider-dotenv`, demonstrates the pattern with a
hand-rolled `.env` reader and no external dependency.

### Positive Consequences

* Zero new external dependencies; the SPARK Gold story is preserved.
* Users choose any backend and any third-party library to parse it.
* No perpetual format-coverage debate — the framework never owns a format.
* Consistent with ADR-0006's "interface, not implementation" philosophy.
* The reserved precedence slot is filled without changing the precedence
  contract (FUNC-SHELL-002-C is unchanged in shape).

### Negative Consequences

* Less "batteries-included": a newcomer must write a small provider (≈30 lines)
  to read even a simple TOML/`.env` file. Mitigated by the reference example.
* The framework cannot offer format-aware conveniences (e.g. generating a
  sample config file) — out of scope and acceptable.
* Provider authors must observe an accessibility rule (provider instances must
  be library-level or heap-allocated); documented on `Register_Value_Provider`.

## Prior Art

* **Cobra/Viper (Go):** Cobra delegates configuration entirely to Viper rather
  than parsing formats in the command core.
* **picocli (Java):** exposes `IDefaultValueProvider` as an abstract hook rather
  than shipping a format reader.
* **clap (Rust):** routinely paired with `config-rs`; the parser does not bundle
  config-file formats.

All three separate value sourcing from format parsing — the same split adopted
here.

## References

* FUNC-SHELL-003 and children FUNC-SHELL-003-A..-F
  (lineage: `docs/requirements/02-functional/cli/shell.sdoc`; live:
  `requirements/llr/llr_20_shell.yaml`)
* FUNC-SHELL-002-C (value-source precedence; reserved slot)
* Tech-spec: `docs/tech-specs/pluggable-value-providers.md`
* ADR-0006 (Generic String Abstraction — "interface, not implementation")
* ADR-0010 (Functional Result Types — the `Aclida.Errors.String_Error` currency)
* Reference example: `libs/cli/examples/value-provider-dotenv/`
