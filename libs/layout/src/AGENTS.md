# CLI STYLE LIBRARY SOURCE

Core CLI Style framework.

## STRUCTURE
All files follow `aclida-style-{module}[-{submodule}].{ads|adb}` naming.

### Module Map
| Module | Files | Purpose |
|--------|-------|---------|

## CONVENTIONS
- Spec (.ads) first, body (.adb) second — always
- Public subprograms require doc comments per CODING_STYLE.md
- Tagged types for polymorphism, generics for constrained types
- Result pattern for errors, never exceptions
- SPARK annotations where applicable (`with SPARK_Mode`)

## ANTI-PATTERNS
- Do NOT create subdirectories — flat src/ only
- Do NOT add new argument types without extending Abstract_Argument hierarchy
- Do NOT bypass validation framework with manual checks
