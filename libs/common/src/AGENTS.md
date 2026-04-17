# COMMON LIBRARY SOURCE

Shared utilities used by all Aclida libraries — 16 files.

## MODULES
| Package | Purpose |
|---------|---------|
| `Aclida` | Root namespace (spec only) |
| `Aclida.Results` | Result type for error handling (Success/Failure) — project-wide pattern |
| `Aclida.Errors` | Error type definitions |
| `Aclida.Containers` | Container types namespace |
| `Aclida.Containers.String_Vectors` | String vector operations |
| `Aclida.Containers.Integer_Vectors` | Integer vector instantiation |
| `Aclida.Conversion` | Type conversion utilities |
| `Aclida.Strings` / `String_Types` / `Standard_Strings` / `Standard_String_Operations` | String abstraction layer (ADR-0006), depends on `anystrings` crate |

## CONVENTIONS
- All types here are used by `libs/cli/` — changes propagate
- String abstraction is generic — do NOT hardcode Standard.String
- Result pattern: always `Aclida.Results`, never exceptions
