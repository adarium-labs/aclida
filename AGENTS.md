# PROJECT KNOWLEDGE BASE

**Generated:** 2026-04-16
**Commit:** 4697d9a
**Branch:** main

## OVERVIEW
Aclida — Modern CLI framework for Ada 2012+/SPARK. Mono-repo with multi-crate Alire workspace. Inspired by clap-rs, cobra, click.

## PROJECT STATUS
**Pre-release, in active development. Not open-sourced yet, no external users, no published versions.**
- Breaking API changes are FREE — no deprecation cycle, no compat shims, no `!` markers in commits, no `BREAKING CHANGE:` footers.
- Prefer the right design over preserving the previous shape. Delete dead code, rename freely, change field types, restructure packages.
- Commits stay in conventional-commit form for log hygiene (`feat:`, `fix:`, `refactor:`, `docs:`, etc.), but the SemVer signalling (`!` / `BREAKING CHANGE:`) is intentionally NOT used until first public release.
- ADRs still record significant design decisions for future contributors, even when the change is "obviously right" today.

## STRUCTURE
```
aclida/
├── libs/
│   ├── cli/              # Core CLI library (60 src files, 590+ tests)
│   │   ├── src/          # All .ads/.adb — flat, dash-encoded package names
│   │   ├── tests/        # AUnit test suites
│   │   └── examples/     # 11 example apps, each with own .gpr + alire.toml
│   └── common/           # Shared utilities (Results, Containers, Strings)
│       ├── src/
│       └── tests/
├── meta/aclida/          # Meta-package alire.toml (combines all libs)
├── docs/
│   ├── adr/              # 13 Architecture Decision Records (MADR)
│   ├── architecture/     # arc42 technical architecture
│   ├── requirements/     # StrictDoc formal requirements (77 total)
│   └── guide/            # User documentation (Diataxis)
├── existing/             # Reference CLI libs from other languages
│   ├── cobra/            # Go — github.com/spf13/cobra
│   ├── clap/             # Rust — github.com/clap-rs/clap
│   ├── click/            # Python — github.com/pallets/click
│   ├── picocli/          # Java — github.com/remkop/picocli
│   └── optparse-applicative/  # Haskell — github.com/pcapriotti/optparse-applicative
└── tools/                # Dev tooling
```

## WHERE TO LOOK
| Task | Location | Notes |
|------|----------|-------|
| Add CLI feature | `libs/cli/src/aclida-cli-*.ads` | Spec first, body second |
| Add shared utility | `libs/common/src/aclida-*.ads` | Used by all libs |
| Write tests | `libs/cli/tests/src/` | AUnit, 590+ existing |
| Add example app | `libs/cli/examples/` | Copy hello_world scaffold |
| Design decision | `docs/adr/` | MADR format, 13 existing |
| Requirement | `docs/requirements/` | StrictDoc format |
| Build config | `libs/cli/aclida_cli.gpr` | GPRbuild project file |
| Package manifest | `libs/cli/alire.toml` | Alire crate config |
| Reference impl | `existing/{cobra,clap,click,picocli}` | Compare patterns |
| Coding standards | `existing/CODING_STYLE.md` | Ada naming/doc rules |
| Roadmap state | `existing/frameworks-analysis/roadmap.json` | Canonical machine-readable roadmap |
| Roadmap tooling | `tools/roadmap.ts` | Canonical non-interactive interface for roadmap queries and updates |

## CONVENTIONS

### Ada-Specific
- **Ada 2022** mode (`-gnat2022` compiler switch)
- **Line width**: 120 chars (`-gnatyM120`)
- **File naming**: Flat src/, dash-encoded (`aclida-cli-parsing-lexer.adb`)
- **Package hierarchy**: `Aclida` → `Aclida.CLI` → `Aclida.CLI.Parsing.Lexer`
- **Naming**: See `existing/CODING_STYLE.md` — Pascal_Case, UPPER_CONSTANTS, `E_` exceptions, `Is_`/`Has_` predicates
- **Symbolic traceback**: Binder flag `-Es`
- **SPARK**: Gold target for core (ADR-0003), 77 lexer proofs verified

### Project
- **Error handling**: Result pattern (`Aclida.Results`), not exceptions
- **String abstraction**: Generic via ADR-0006, depends on `anystrings` crate
- **Type system**: Generic constrained types (ADR-0009) — integers, floats, enums, modular
- **Parsing**: Lexer→Parser→AST architecture (ADR-0007)
- **Arguments**: Polymorphic hierarchy — Abstract_Argument → Argument/Option/Flag (ADR-0011)
- **Dependencies**: anystrings, functional, gnatprove, sparklib, distance, vaton, radix_literals (front-end to vaton, see ADR-0021)

### Build
- **Build modes**: debug (default), release — `ACLIDA_BUILD_MODE` env var
- **Coverage**: `ACLIDA_COVERAGE=enabled` adds gcov flags
- Each example/test has own `.gpr` + `alire.toml`

### Backend portability (anystrings)
- `anystrings` is the only string type allowed in public APIs. Backend selected at build time via `STRING_TYPE`:
  `standard` | `wide_string` | `wide_wide_string` | `uxstring`. Code must compile **and** behave identically on all four.
- Default build uses `standard` (`String_Type = Unbounded_String`, `Character_Type = Character`) and **hides most portability bugs**.
  When touching string-handling code, validate at least once under a wide backend and once under `uxstring`.
- Local validation: add `[environment] STRING_TYPE.set = "<backend>"` to `libs/cli/alire.toml` (do **not** commit that block),
  then `cd libs/cli && rm -rf obj lib config && alr build`. Tests: same trick in `libs/cli/tests`, then `alr build && alr run`.
- The recurring traps and their fixes live in `.opencode/ada-lessons-learned.md` under **String Types**;
  the short checklist is in `.opencode/skills/ada-conventions/SKILL.md` under **Backend-Agnostic Code**.
  Read those before adding `Character_Type`/`String_Type` usages or overloaded `String`/`String_Type` subprograms.

### Workflow Tooling
- **Roadmap management**: use `tools/roadmap.ts` as the canonical interface for reading and updating `existing/frameworks-analysis/roadmap.json`
- Prefer the script over hand-editing the JSON when changing status, order, dependencies, or `doc_refs`
- Typical usage:
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts next`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts show HELP-PIPELINE-REDESIGN --pretty`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts update HELP-PIPELINE-REDESIGN --add-doc-ref "file:section:line"`
  - `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts deps`
- The script is designed for LLM-driven workflows: terse output, stable exit codes, and non-interactive mutations

## ANTI-PATTERNS (THIS PROJECT)
- Do NOT use exceptions for control flow — use `Aclida.Results`
- Do NOT add source subdirectories — flat `src/` with dash-encoded names
- Do NOT skip package header documentation (mandatory per CODING_STYLE.md)
- Do NOT use abbreviations in identifiers
- Do NOT add dependencies without ADR justification

## COMMANDS
```bash
# Build library
cd libs/cli && alr build

# Run tests
cd libs/cli/tests && alr build && alr run

# Build example
cd libs/cli/examples/hello_world && alr build && alr run

# SPARK proofs
cd libs/cli && alr gnatprove
```

## NOTES
- Phase 7.7 complete, Phase 8 (docs & polish) in progress
- 31/53 functional requirements implemented
- `existing/` contains shallow clones of reference libs — do NOT modify
- `meta/aclida/` is a virtual meta-package, not built directly
- Licensed: Apache-2.0 WITH LLVM-exception
- When roadmap work is involved, update roadmap entries through `tools/roadmap.ts` and validate with the script's `deps` command
