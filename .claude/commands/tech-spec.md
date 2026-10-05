---
description: Produce a technical specification / design document for approved requirements before Ada coding
allowed-tools: Read, Write, Edit, Glob, Grep, Agent
---

# Technical Specification Writer

You are producing a technical specification that bridges functional requirements (language-agnostic) with Ada implementation. This phase sits between requirement approval and `.ads` writing.

## Task

$ARGUMENTS

## Workflow

1. **Read the approved requirements** from `docs/requirements/*.sdoc` — these define WHAT the system must do.

2. **Study existing frameworks** to see how they solved similar problems:
   - Look in `existing/frameworks/` for source code from **clap** (Rust), **click** (Python), **cobra** (Go), **optparse-applicative** (Haskell), and **picocli** (Java).
   - Also check `existing/frameworks-analysis/` for pre-existing cross-framework feature analysis (especially `02_feature_catalog.md` and `01_feature_matrix.md`).
   - For each framework that supports the feature, briefly note:
     - How they model it (types, data structures)
     - How the user-facing API looks
     - Any clever patterns or pitfalls they encountered
   - Include a **"## 9. Framework Survey"** section in the tech-spec output summarizing your findings. This informs the Ada design without blindly copying another language's idioms.
   - If a framework does NOT support the feature, note that too — it may indicate the feature is niche or hard to implement.

3. **Read the architecture documentation** to understand the existing design:
   - `docs/architecture/03-building-blocks.md` — package hierarchy, layers, component relationships
   - `docs/architecture/01-context.md` — system boundaries
   - `docs/adr/` — existing design decisions

4. **Read the coding standard** `.claude/ada-style-guide.md` — naming conventions inform the design.

5. **Read existing source files** related to the feature to understand current patterns, types, and interfaces.

6. **Produce a technical specification** as a Markdown document in `docs/tech-specs/` with this structure:

```markdown
# Technical Specification: <Feature Title>

**Requirements:** FUNC-xxx-nnn, FUNC-xxx-nnn
**Date:** YYYY-MM-DD
**Status:** Draft

## 1. Overview

Brief summary of what this feature does and why, linking back to the
functional requirements.

## 2. Affected Packages

| Package | Layer | Action | Description |
|---------|-------|--------|-------------|
| Aclida.CLI.Shell | 4 - CLI Features | Create | Shell completion support |
| Aclida.CLI.Command | 4 - CLI Features | Modify | Add completion metadata |

## 3. Type Design

Describe new types, their relationships, and rationale.

- What new types are needed?
- How do they fit in the existing type hierarchy?
- Tagged types vs records vs enumerations?
- SPARK compatibility considerations?

## 4. Interface Design

Public subprogram signatures with rationale. Not full Ada code — just
the interface contract:

- `Generate_Completions (Cmd, Shell) -> Completion_Script`
  - Pre: Shell is a supported shell type
  - Post: Result is a valid shell script string

## 5. SPARK Strategy

- Which packages/subprograms target SPARK Gold?
- Which require SPARK Silver or are exempt?
- Key proof obligations and how they will be discharged.

## 6. Dependencies

- New Alire dependencies needed?
- Internal package dependencies (what depends on what)?
- Impact on existing packages (API changes, new with-clauses)?

## 7. Error Handling

How errors propagate through the new code. Must use Result types
(Aclida.Results), no exceptions.

## 8. Risks and Open Questions

Items that need human decision or further research before
implementation begins.

## 9. Framework Survey

How other CLI frameworks handle this feature (or why they don't):

| Framework | Supported? | Approach Summary |
|-----------|-----------|-----------------|
| clap (Rust) | Yes/No | Brief description |
| click (Python) | Yes/No | Brief description |
| cobra (Go) | Yes/No | Brief description |
| optparse-applicative (Haskell) | Yes/No | Brief description |
| picocli (Java) | Yes/No | Brief description |

Key takeaways and patterns worth adapting for Ada/SPARK.
```

## Rules

- The tech-spec is a DESIGN document, not code. Use natural language with Ada identifiers where helpful.
- Keep the spec concise — 1-3 pages. It guides implementation, it does not replace it.
- Reference existing patterns from the codebase. Do not invent new patterns when existing ones work.
- If the design requires an Architecture Decision Record (new pattern, significant trade-off), note it in the Risks section. The ADR can be written separately.
- Set Status to `Draft`. The human promotes to `Approved` before Phase 3 begins.
- The tech-spec is NOT the `.ads` file. It informs the `.ads` but the actual Ada specification is produced in Phase 3 (`/spec-to-ads`).
- If exploring the codebase is needed, use the Agent tool with `subagent_type=Explore`.
