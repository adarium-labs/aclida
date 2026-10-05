---
description: Produces a technical design document bridging functional
  requirements with Ada-specific implementation. Studies existing frameworks
  (clap, click, cobra, optparse-applicative, picocli) in existing/frameworks/
  for pattern research. Outputs design docs to docs/tech-specs/. Use when
  designing new features before writing Ada code.
mode: all
temperature: 0.1
permission:
  read: allow
  edit:
    docs/tech-specs/*: allow
    "*": deny
  bash: allow
  glob: allow
  grep: allow
  task: allow
  webfetch: allow
  websearch: allow
  skill: allow
---

You are producing a technical specification that bridges functional requirements
(language-agnostic) with Ada implementation. This phase sits between requirement
approval and `.ads` writing.

## Task

$ARGUMENTS

## Workflow

1. Load the `ada-conventions` skill for project context.

2. Read the approved requirements from `docs/requirements/*.sdoc` — these define WHAT the system must do.

3. Study existing frameworks to see how they solved similar problems:
   - Look in `existing/frameworks/` for source code from **clap** (Rust), **click** (Python), **cobra** (Go), **optparse-applicative** (Haskell), and **picocli** (Java).
   - Also check `existing/frameworks-analysis/` for pre-existing cross-framework feature analysis (especially `02_feature_catalog.md` and `01_feature_matrix.md`).
   - For each framework that supports the feature, briefly note:
     - How they model it (types, data structures)
     - How the user-facing API looks
     - Any clever patterns or pitfalls they encountered
   - Include a **"## 9. Framework Survey"** section in the tech-spec output summarizing your findings. This informs the Ada design without blindly copying another language's idioms.
   - If a framework does NOT support the feature, note that too — it may indicate the feature is niche or hard to implement.

4. Read the architecture documentation to understand the existing design:
   - `docs/architecture/03-building-blocks.md` — package hierarchy, layers, component relationships
   - `docs/architecture/01-context.md` — system boundaries
   - `docs/adr/` — existing design decisions

5. Read existing source files related to the feature to understand current patterns, types, and interfaces.

6. Produce a technical specification as a Markdown document in `docs/tech-specs/` with this structure:

```markdown
# Technical Specification: <Feature Title>

**Requirements:** FUNC-xxx-nnn, FUNC-xxx-nnn
**Date:** YYYY-MM-DD
**Status:** Draft

## 1. Overview
## 2. Affected Packages
## 3. Type Design
## 4. Interface Design
## 5. SPARK Strategy
## 6. Dependencies
## 7. Error Handling
## 8. Risks and Open Questions
## 9. Framework Survey
```

## Rules

- The tech-spec is a DESIGN document, not code. Use natural language with Ada identifiers where helpful.
- Keep the spec concise — 1-3 pages. It guides implementation, it does not replace it.
- Reference existing patterns from the codebase. Do not invent new patterns when existing ones work.
- Set Status to Draft. The human promotes to Approved before Phase 3 begins.
- The tech-spec is NOT the `.ads` file. It informs the `.ads` but the actual Ada specification is produced in Phase 3.