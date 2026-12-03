# COMMON LIBRARY SOURCE

Shared utilities used by all Aclida libraries — 16 files.

## MODULES
| Package | Purpose |
|---------|---------|
| `Aclida` | Root namespace (spec only) |
| `Aclida.Results` | Result type for error handling (Success/Failure) — project-wide pattern |
| `Aclida.Errors` | Error type definitions |
| `Aclida.Containers` | Container types namespace |
| `Aclida.Containers.String_Vectors` | Bounded vector of UTF-8 text (`UTF_8_String` in and out, stored as `Stored_String`) |
| `Aclida.Conversion` | Type conversion utilities on `UTF_8_String` (no anystrings dependency since U2) |

## CONVENTIONS
- All types here are used by `libs/cli/` — changes propagate
- String abstraction is generic — do NOT hardcode Standard.String
- Result pattern: always `Aclida.Results`, never exceptions
