# value-provider-dotenv

A copy-pasteable reference showing how a downstream application plugs its own
configuration backend into Aclida by implementing the pluggable
**`Value_Provider`** interface (FUNC-SHELL-003).

The framework ships **no** config-file format parser and gains **no** external
dependency. This example proves the point: the entire `.env` backend is a
~30-line hand-rolled parser in `src/dotenv_provider.adb`.

## What it demonstrates

- **Extending `Value_Provider`** — override the two dispatching primitives
  `Name` and `Lookup` (FUNC-SHELL-003-A).
- **The four-state `Lookup_Result`**, built with the `Make_*` constructors:
  - `Make_Found` — key present (with a `Value_Vector`).
  - `Make_Absent` — key missing; resolution continues with the next provider.
  - `Make_Skipped` — self-filtering: this provider serves only the **root
    scope** (`Length (Path) = 0`) and declines subcommand-declared arguments.
  - `Make_Failed` — a malformed `.env` line reported as an
    `Aclida.Errors.String_Error` instead of raising (FUNC-SHELL-003-D).
- **Long-name → KEY mapping** — `--db-pass` → `DB_PASS` (upper-case, `-`→`_`),
  mirroring the environment-variable convention.
- **Sensitive values** — `DB_PASS` is flagged `Sensitive => True` on the Found
  result so the framework redacts it (FUNC-SHELL-003-E).
- **Registration & precedence** — `Register_Value_Provider` installs the
  provider in the `Configuration_Provider` slot (position 3):

  ```
  CLI  >  Environment  >  Configuration_Provider  >  Default
  ```

  so a command-line `--host db.local` overrides the `.env` `HOST` entry
  (FUNC-SHELL-003-B, FUNC-SHELL-003-C).
- **Source introspection** — after `Run`, each option's resolved origin is read
  back with `Get_Value_Source`.

## Run it

```bash
alr build
./bin/value_provider_dotenv                  # host/port/db-pass from .env
./bin/value_provider_dotenv --host db.local  # CLI overrides the provider
./bin/value_provider_dotenv --help
```

With no CLI arguments the output is (exit 0):

```
== Resolved values ==
host    = localhost (source: CONFIGURATION_PROVIDER)
port    = 8080 (source: CONFIGURATION_PROVIDER)
db-pass = hunter2 (source: CONFIGURATION_PROVIDER)
```

(CLI-supplied values override the provider: `--host db.local` prints
`host    = db.local (source: CLI)`.)

## Structure

The option handles and the provider live at **library level** in
`src/dotenv_app.ads` — required by the captured-handle pattern (ADR-0015), as
the framework stores them. The handler reads each value and its
`Get_Value_Source` directly through those handles.

## SECURITY

This demo **prints the resolved `db-pass`** so the example is observable. Real
applications **must not** print sensitive values: honour `Is_Sensitive` (on the
argument) / the `Sensitive` flag on the Found result and redact the value in all
output, logs, and error messages. The illustrative `Redact => False` in
`src/dotenv_app.adb` would be `Redact => True` in production.

## References

- ADR-0017: Pluggable Value Providers Instead of Bundled Config Parsers —
  `docs/adr/0017-pluggable-value-providers.md`
- Requirement: FUNC-SHELL-003 (pluggable value providers) and its
  sub-requirements FUNC-SHELL-003-A..F.
