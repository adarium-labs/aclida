# CLI LIBRARY SOURCE

Core CLI framework — 60 Ada source files, flat directory.

## STRUCTURE
All files follow `aclida-cli-{module}[-{submodule}].{ads|adb}` naming.

### Module Map
| Module | Files | Purpose |
|--------|-------|---------|
| `arguments` | 1 pair | Polymorphic hierarchy: Abstract_Argument → Argument, Option, Flag |
| `arity` | 1 pair | Argument count validation |
| `command` | 2 pairs | Command definition + options |
| `commands` | 1 spec + root_command pair | Command registry, Root_Command entry point |
| `context` | 1 pair | Execution context for handlers |
| `errors` | 1 pair | Error types and formatting |
| `execution` | 1 pair | Command dispatch and handler invocation |
| `help` | 2 pairs | Help text generation + formatters |
| `parsing` | 4 pairs | Lexer → Tokens → Parser → AST pipeline |
| `suggestions` | 1 pair | Typo correction / "did you mean?" |
| `types` | 2 pairs + 5 constrained | Type system: base + constrained (integers, floats, enums, modular, fixed_point) |
| `validation` | 7 pairs | Validation framework: conditions, effects, constraints, rules, relationships |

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
