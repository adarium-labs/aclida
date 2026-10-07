# DOCUMENTATION

Four documentation systems, each with distinct format and purpose.

## STRUCTURE
| Directory | Format | Purpose |
|-----------|--------|---------|
| `adr/` | MADR (Markdown) | 35 Architecture Decision Records — design rationale |
| `architecture/` | arc42 (Markdown) | Technical architecture documentation |
| `../requirements/` | EARS YAML | Formal requirements: CONOPS → HLR → LLR, plus backlog (rules in `requirements/README.md`) |
| `requirements/` | StrictDoc (`.sdoc`) | Lineage only — the legacy documents the EARS corpus migrated from (`requirements-migration-map.md`) |
| `guide/` | Diataxis (Markdown) | User-facing tutorials, how-tos, reference |
| `tech-specs/` | Markdown | Per-feature technical specifications |

## KEY ADRs
| ADR | Impact |
|-----|--------|
| ADR-0003 | SPARK verification ladder: AoRTE on `libs/cli`, Gold on designated core units (lexer first) |
| ADR-0005 | Mono-repo structure |
| ADR-0006 | Generic string abstraction (`anystrings` crate, back end chosen at build time) |
| ADR-0007 | Lexer+Parser architecture |
| ADR-0009 | Generic constrained type system |
| ADR-0011 | Polymorphic argument hierarchy |
| ADR-0015 | Captured handles only: no name or index lookups in handlers |

## CONVENTIONS
- New design decisions → ADR in `adr/` using MADR template
- Requirements are EARS statements cited by id (`llr_3_hooks.4`); legacy
  StrictDoc UIDs (`FUNC-CMD-001`, `NFR-PERF-001`) survive as `meta.legacy`
  lineage and resolve through `requirements-migration-map.md`
- Current state (roadmap, tests, proof, campaign tracks): `../STATUS.md`
