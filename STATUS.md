# Project Status

> Last updated: 2026-10-06

## Track 0 Complete — Foundry verification spine merged (ec434a0)

Track 0 of `docs/plans/2026-10-05-pre-release-verification.md` is merged to
main and pushed. The verification spine now matches GNAT Foundry:
Intersection (vendored engines, Apache-2.0 OR CC-BY-4.0, NOTICE.md):

- **CONOPS** (`requirements/conops.md`, 23 traced leaves) — signed by Q.
  DAUPRAT, with waivers 7.3/7.4/8.1 signed
- **Requirements**: 478 legacy StrictDoc REQs migrated to EARS
  (`requirements/hlr|llr|backlog/`), lineage 400 one-to-one + 71 split, 0
  lost; status audit: 680 implemented, 33 in backlog, 2 undetermined
  (FUNC-MKDN-020, NFR-COMPAT-002 → Track 1). Frozen `.sdoc` baseline kept
  for the lineage check; map: `docs/requirements-migration-map.md`
- **Workflow**: foundry task/oracle model in `engine/workflow/` (12 tasks,
  thin agents for claude/codex/opencode), `/dev` rewritten on the same
  specs, run state in `workflow/<feature>/`
- **Oracles** (gmake): `validate-reqs`, `trace-check`,
  `check-workflow`, `all-coverage` (6 crates, stmt+MC/DC via gnatcov:
  85.5% stmt / 55.9% MC/DC, 4,029 violations → Track 2),
  `prove-report` (`common`: 396/440 checks proved, 44 unproved → Track 3),
  `report` (Sphinx/MyST HTML, green end-to-end)
- **CI**: requirements job enabled; trace-check and coverage jobs staged,
  disabled pending sibling-checkout cloning on the runner

Next: Tracks 1 (docs/ADR cleanup), 2 (multi-agent review campaign), 3
(SPARK prep) per the plan.

---

## Current Phase: Phase 7.7 Complete - Ready for Phase 8

Phase 7.7 (POSIX Compliance & Type Safety) is complete. The framework now has comprehensive CLI parsing capabilities with POSIX compliance, type-safe handlers, and organized help output.

## Overview

| Area | Status | Progress | Notes |
|------|--------|----------|-------|
| CLI Library | **Implemented** | 95% | Core features complete, 590+ tests |
| Documentation | In Progress | 70% | Technical docs updated, user docs pending |
| Requirements | Implemented | 85% | 53 functional requirements, 31 implemented |
| Architecture | Complete | 100% | arc42 sections current |
| ADRs | Complete | 100% | 13 ADRs documented |
| SPARK Verification | Partial | 60% | 77 lexer proofs, more targeted for Phase 8 |
| Prompts Library | Not Started | 0% | Future |
| Console Library | Not Started | 0% | Future |
| Progress Library | Not Started | 0% | Future |

## Test & Coverage Status

| Metric | Value |
|--------|-------|
| Total Tests | 590+ |
| Tests Passing | 100% |
| Code Coverage | ~80% |
| SPARK Proofs (Lexer) | 77 verified |

## Implemented Features

### Phase 7.5 - API Refactoring (Complete)
- [x] Polymorphic argument hierarchy (Abstract_Argument, Argument, Option, Flag)
- [x] Root_Command with Run() entry point
- [x] Command handlers with Execution_Context
- [x] Variadic separator (++)
- [x] Enhanced help generation (arity, allowed values, defaults)
- [x] Type-safe handler values

### Phase 7.6 - Critical Fixes (Complete)
- [x] Space-separated option values (--port 3000)
- [x] Short flag resolution (-d → debug)
- [x] Nested subcommand support (remote add)

### Phase 7.7 - POSIX Compliance & Type Safety (Complete)
- [x] POSIX short option syntax (-p1234, -vp1234)
- [x] POSIX character set for short options
- [x] Type-safe handler value access (auto-conversion)
- [x] Validation before handler invocation
- [x] Long_Description for commands
- [x] Built-in help and version subcommands
- [x] Deferred help/version flag conflict resolution
- [x] Allowed values and deprecation display in help
- [x] Command categories for organized help
- [x] Option categories for organized help
- [x] Epilogue field for help output

### Earlier Phases (Complete)
- [x] Foundation layer (Results, Containers, String operations)
- [x] Lexer/Parser architecture (ADR-0007)
- [x] Type system with constrained types (ADR-0009)
- [x] Validation framework with chains
- [x] Command structure and subcommand hierarchy
- [x] Help generation system
- [x] Error formatting with typo suggestions
- [x] Unit and integration test suites

## Phase Breakdown

### Phases 1-7.7: Complete

All foundation, parsing, type system, CLI features, and POSIX compliance work is complete.

### Phase 8: Documentation & Polish (Next)

| Task | Status | Notes |
|------|--------|-------|
| Task 8.1: Synchronize technical docs | **Current Task** | This task |
| Task 8.2: User documentation | Not Started | Tutorials, guides |
| Task 8.3: API documentation | Not Started | Package-level docs |
| Task 8.4: Example applications | Partial | Several examples exist |
| Task 8.5: Performance optimization | Not Started | - |

### Future Phases

| Phase | Description | Status |
|-------|-------------|--------|
| Phase 9 | Shell completion generation | Planned |
| Phase 10 | Environment variable mapping | Planned |
| Phase 11 | Configuration file support | Planned |
| Phase 12 | Interactive prompts library | Planned |

## Requirements Status

Summary from StrictDoc requirements:

| Category | Total | Draft | Implemented |
|----------|-------|-------|-------------|
| Vision (VIS) | 6 | 0 | 6 |
| Functional (FUNC) | 53 | 22 | 31 |
| Non-Functional (NFR) | 18 | 12 | 6 |
| **Total** | **77** | **34** | **43** |

### Functional Requirements by Area

| Area | Implemented | Total | Coverage |
|------|-------------|-------|----------|
| Command Structure (FUNC-CMD-*) | 12 | 16 | 75% |
| Argument Parsing (FUNC-PARSE-*) | 12 | 22 | 55% |
| Validation (FUNC-VAL-*) | 7 | 9 | 78% |
| Help Generation (FUNC-HELP-*) | 8 | 11 | 73% |

## Architecture Decision Records

ADRs documented in `/docs/adr/`:

| ADR | Title | Status |
|-----|-------|--------|
| ADR-0001 | Record Architecture Decisions | Accepted |
| ADR-0002 | Applicative Pattern for Parser Composition | Accepted |
| ADR-0003 | SPARK Gold Target for Core | Accepted |
| ADR-0004 | Local Priority for Conflict Resolution | Accepted |
| ADR-0005 | Mono-repo Structure | Accepted |
| ADR-0006 | Generic String Abstraction | Accepted |
| ADR-0007 | Lexer+Parser Architecture | Accepted |
| ADR-0008 | Vaton Library Integration | Accepted |
| ADR-0009 | Generic Type System Approach | Accepted |
| ADR-0010 | Functional Library for Result Types | Accepted |
| ADR-0011 | Polymorphic Argument Type Hierarchy | Accepted |
| ADR-0012 | POSIX Short Option Syntax Compliance | Accepted |
| ADR-0013 | Root Command Entry Point Pattern | Accepted |

## Package Structure

```
libs/
├── common/           # Shared utilities (Results, Containers, Strings)
│   ├── src/
│   └── tests/        # Common library tests
│
└── cli/              # Core CLI library
    ├── src/          # Implementation
    │   └── aclida-cli-*.ads/adb
    ├── tests/        # CLI library tests (590+ tests)
    └── examples/     # Example applications
        ├── flags_demo/
        ├── options_demo/
        ├── validation_app/
        ├── git_like_app/
        ├── package_manager_app/
        └── subcommands_app/
```

## Blockers & Risks

| Risk | Impact | Mitigation | Status |
|------|--------|------------|--------|
| SPARK compatibility | Medium | Core packages verified | Addressed |
| External dependencies | Low | Vaton, distance lib integrated | Done |
| User adoption | High | Quality docs needed | In Progress |
| API stability | Medium | Comprehensive test suite | Mitigated |

## How to Contribute

1. Review requirements in `/docs/requirements/`
2. Comment on ADRs in `/docs/adr/`
3. Review architecture in `/docs/architecture/`
4. Run tests: `alr build && ./bin/aclida_cli_tests`
5. Suggest improvements via GitHub Issues

## Milestones

| Milestone | Description | Status |
|-----------|-------------|--------|
| Foundation Layer | Strings, Results, Containers | **Complete** |
| Core Parsing | Lexer, Parser, Type System | **Complete** |
| MVP Features | Commands, Options, Help, Validation | **Complete** |
| POSIX Compliance | Guideline 5, short option syntax | **Complete** |
| Type-Safe Handlers | Execution_Context, typed access | **Complete** |
| Technical Documentation | Requirements, ADRs, arc42 | **In Progress** |
| User Documentation | Tutorials, guides, examples | Not Started |
| SPARK Verification | Gold/Silver proofs complete | Partial |
| Stable Release | v1.0.0 with full documentation | Not Started |

---

*This file is manually updated. For detailed requirements status, see the StrictDoc output in `/docs/requirements/`.*
