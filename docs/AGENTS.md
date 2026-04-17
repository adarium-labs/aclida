# DOCUMENTATION

Four documentation systems, each with distinct format and purpose.

## STRUCTURE
| Directory | Format | Purpose |
|-----------|--------|---------|
| `adr/` | MADR (Markdown) | 13 Architecture Decision Records — design rationale |
| `architecture/` | arc42 (Markdown) | Technical architecture documentation |
| `requirements/` | StrictDoc | 77 formal requirements (VIS, FUNC, NFR) |
| `guide/` | Diataxis (Markdown) | User-facing tutorials, how-tos, reference |

## KEY ADRs
| ADR | Impact |
|-----|--------|
| ADR-0003 | SPARK Gold target for core |
| ADR-0005 | Mono-repo structure |
| ADR-0006 | Generic string abstraction |
| ADR-0007 | Lexer+Parser architecture |
| ADR-0009 | Generic constrained type system |
| ADR-0011 | Polymorphic argument hierarchy |

## CONVENTIONS
- New design decisions → ADR in `adr/` using MADR template
- Requirements use UID format: `FUNC-CMD-001`, `NFR-PERF-001`
- 31/53 functional requirements implemented (Phase 7.7)
