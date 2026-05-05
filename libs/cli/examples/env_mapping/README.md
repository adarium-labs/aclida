# env_mapping — Environment Variable Mapping Example

Demonstrates **FUNC-SHELL-002**: automatic environment variable backing for
CLI options in the Aclida CLI framework.

## Sub-requirements covered

| Sub-requirement | Description | Source location |
|-----------------|-------------|-----------------|
| FUNC-SHELL-002-A | Explicit env var name via `Set_Env_Name` | `env_mapping.adb` line ~107 |
| FUNC-SHELL-002-B | Auto-derived name via `Set_Env_Prefix` | `env_mapping.adb` line ~79 |
| FUNC-SHELL-002-C | Precedence CLI > ENV > Default (`Value_Source`) | `aclida-cli-value_source.ads` |
| FUNC-SHELL-002-F | Empty-string acceptance via `Set_Allow_Empty_Env` | `env_mapping.adb` line ~120 |
| FUNC-SHELL-002-G | Sensitive value redaction via `Set_Sensitive` | `env_mapping.adb` line ~109 |
| FUNC-SHELL-002-H | Multi-value colon-delimited env via `Decode_Multi_Value` | `env_mapping_handler.adb` |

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

## Run (requires Phase 6 bodies)

> **Note**: The example compiles cleanly in Phase 5.  Full runtime env-lookup
> requires Phase 6 implementation bodies in `libs/cli/src/`.  Until then the
> handler will produce stub/default output.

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

# Show help (epilogue lists env vars)
./bin/env_mapping --help
```

## Expected output (Phase 6+)

```
=== Environment Variable Mapping Demo ===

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

## API friction notes (for Phase 6)

1. `Get_Option_Or` takes `String_Type` for both `Name` and `Default` — callers
   must wrap every literal with `To_String_Type(...)`.  A convenience overload
   accepting plain `String` would reduce boilerplate.

2. The `Decode_Multi_Value` function lives on `Aclida.CLI.Environment`, which
   is a leaf package.  The framework is expected to call it internally before
   the handler runs; the example exercises the result via `Get_Option_Values`
   without needing to call `Decode_Multi_Value` directly.  This is clean — no
   friction.

3. `Set_Sensitive` does not prevent the *example* from printing the value (the
   example deliberately shows it for demo purposes).  Redaction only applies
   to framework-generated error messages and logs.  This asymmetry is
   intentional and well-documented in the `.ads`.
