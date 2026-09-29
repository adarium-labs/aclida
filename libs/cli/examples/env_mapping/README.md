# env_mapping — Environment Variable Mapping Example

Demonstrates **FUNC-SHELL-002**: automatic environment variable backing for
CLI options in the Aclida CLI framework — and **ENV-PREFIX-RUNTIME-BINDING**
(REQ-ENVPREF-001/002): the configured prefix is effective at **runtime**, not
merely in help annotations or the Command IR dump.

## Sub-requirements covered

| Sub-requirement | Description | Source location |
|-----------------|-------------|-----------------|
| FUNC-SHELL-002-A | Explicit env var name via `Set_Env_Name` | `env_mapping.adb` line ~130 |
| FUNC-SHELL-002-B | Auto-derived name via `Set_Env_Prefix` | `env_mapping.adb` line ~116 |
| FUNC-SHELL-002-C | Precedence CLI > ENV > Default (`Value_Source`) | `aclida-cli-value_source.ads` |
| FUNC-SHELL-002-F | Empty-string acceptance via `Set_Allow_Empty_Env` | `env_mapping.adb` line ~141 |
| FUNC-SHELL-002-G | Sensitive value redaction via `Set_Sensitive` | `env_mapping.adb` line ~131 |
| FUNC-SHELL-002-H | Multi-value colon-delimited env via `Decode_Multi_Value` | `env_mapping_handler.adb` |
| REQ-ENVPREF-001 | Prefix consulted at runtime: option-bound env vars read when absent from argv | `Set_Env_Prefix ("MYAPP")` in `env_mapping.adb` |
| REQ-ENVPREF-002 | Runtime, help, and IR dump share one name resolution (`Resolve_Effective_Name`) | framework-internal |

## Options registered

| Flag | Env variable | Notes |
|------|-------------|-------|
| `--token` / `-t` | `APP_TOKEN` | Explicit name (`Set_Env_Name`); sensitive (`Set_Sensitive`) |
| `--output-dir` / `-o` | `MYAPP_OUTPUT_DIR` | Auto-derived from prefix `MYAPP` + long name |
| `--log-level` | `MYAPP_LOG_LEVEL` | Accepts empty string (`Set_Allow_Empty_Env`) |
| `--search-path` | `MYAPP_SEARCH_PATH` | Colon-delimited multi-value (`Decode_Multi_Value`) |

## Build

```bash
cd libs/cli/examples/env_mapping
alr -n build
```

## Run

```bash
# Set env vars
export APP_TOKEN="secret123"
export MYAPP_OUTPUT_DIR="/tmp/out"
export MYAPP_LOG_LEVEL=""           # empty — accepted due to Set_Allow_Empty_Env
export MYAPP_SEARCH_PATH="/bin:/usr/bin:/usr/local/bin"

# Run
./bin/env_mapping

# CLI overrides env (FUNC-SHELL-002-C precedence)
./bin/env_mapping --token=override --output-dir=/custom

# Show help (the per-option [env: ...] annotations list the same names the
# runtime actually reads; the Environment variables: section is turned off
# here via Set_Env_Section_In_Help (App, False))
./bin/env_mapping --help
```

## Runtime semantics (ENV-PREFIX-RUNTIME-BINDING)

The run pipeline resolves option-bound environment variables **after CLI
binding** and **before configuration-provider/default resolution**, following
the FUNC-SHELL-002-C precedence chain `CLI > environment > configuration
provider > default`:

* **Prefix is live.** With `Set_Env_Prefix (Root, "MYAPP")` set, an option
  absent from argv reads `MYAPP_<UPPER_LONG_NAME>` from the process
  environment; a present value binds it with `Value_Source = Environment`,
  and later provider/default phases skip it.
* **Explicit mapping wins.** `Set_Env_Name` (`--token` → `APP_TOKEN`)
  overrides prefix derivation — the framework reads `APP_TOKEN`, never
  `MYAPP_TOKEN`.
* **Empty prefix disables derivation.** Without a configured prefix,
  options lacking an explicit mapping stay unset here and fall through to
  the provider and default slots.
* **Unset vs empty.** A variable set to `""` binds only when the option opts
  in via `Set_Allow_Empty_Env` (`--log-level`); otherwise it is treated as
  unset.
* **Env-attributed errors.** A malformed value (e.g. non-numeric text on a
  typed option) produces a usage error whose message names the offending
  environment variable, reported through the Result pattern (aggregate,
  exit code `Exit_Usage_Error`) — never an exception.
* **Sensitive redaction.** For options marked `Set_Sensitive` (`--token`),
  framework error messages reveal the variable *name* but never the value.
* **One name everywhere.** Runtime, help annotations, the help Environment
  variables section, and the `__dump-registry` JSON facet all resolve names
  through the same `Resolve_Effective_Name` function (REQ-ENVPREF-002), so
  help never promises a variable the runtime would not read.

Note: standalone environment-variable entities (`Add_Environment_Variable`,
FUNC-ENV-\*) are a separate mechanism and keep explicit-name-only binding —
the prefix never applies to them.

## Expected output

```
=== Environment Variable Mapping Demo ===

Options absent from argv resolve their env variables at runtime
(prefix-derived or explicit names; precedence CLI > environment > defaults).

--token  (env: APP_TOKEN, sensitive):
  value = secret123

--output-dir  (env: MYAPP_OUTPUT_DIR, auto-derived):
  value = /tmp/out

--log-level  (env: MYAPP_LOG_LEVEL, allow-empty):
  value =

--search-path  (env: MYAPP_SEARCH_PATH, multi-value ':'):
  [ 1] /bin
  [ 2] /usr/bin
  [ 3] /usr/local/bin

Done.
```

## API friction notes

1. `Get_Option_Or` takes `String_Type` for both `Name` and `Default` — callers
   must wrap every literal with `To_String_Type(...)`.  A convenience overload
   accepting plain `String` would reduce boilerplate.

2. The `Decode_Multi_Value` function lives on `Aclida.CLI.Environment`, which
   is a leaf package.  The framework calls it internally when binding a
   multi-value entity from the environment (the run-pipeline env-binding
   phase, REQ-ENVPREF-001); the example exercises the result via
   `Get_Option_Values` without needing to call `Decode_Multi_Value` directly.
   This is clean — no friction.

3. `Set_Sensitive` does not prevent the *example* from printing the value (the
   example deliberately shows it for demo purposes).  Redaction only applies
   to framework-generated error messages and logs.  This asymmetry is
   intentional and well-documented in the `.ads`.
