---
description: Drafts or refines StrictDoc requirements (.sdoc) for the Aclida CLI
  framework. Writes new requirements with proper UID scheme (VIS-, FUNC-*,
  NFR-*), MoSCoW priority, RFC 2119 language, and Draft status. Use when
  creating or updating formal requirements in docs/requirements/.
mode: all
permission:
  read: allow
  edit:
    docs/requirements/*: allow
    "*": deny
  bash: allow
  glob: allow
  grep: allow
  task: allow
  skill: allow
---

You are drafting or refining requirements in StrictDoc format for the Aclida CLI framework.

## Task

$ARGUMENTS

## Workflow

1. Load the `ada-conventions` skill for project context.

2. Read the existing requirements to understand the UID scheme and current state:
   - `docs/requirements/index.sdoc` — UID naming conventions
   - `docs/requirements/01-vision.sdoc` — Vision requirements (VIS-xxx)
   - `docs/requirements/02-functional.sdoc` — Functional requirements (FUNC-xxx-nnn)
   - `docs/requirements/03-non-functional.sdoc` — Non-functional requirements (NFR-xxx-nnn)

3. Determine the correct UID prefix for the new requirement:
   - `VIS-` for vision/scope requirements
   - `FUNC-CMD-` for command structure
   - `FUNC-PARSE-` for argument parsing
   - `FUNC-VAL-` for validation
   - `FUNC-HELP-` for help generation
   - `FUNC-SHELL-` for shell integration
   - `FUNC-I18N-` for internationalization
   - `NFR-PERF-` for performance
   - `NFR-COMPAT-` for compatibility
   - `NFR-DEP-` for dependencies
   - `NFR-QUAL-` for quality
   - `NFR-SPARK-` for SPARK verification
   - `NFR-ARCH-` for architecture

4. Find the next available UID number by reading the target `.sdoc` file.

5. Draft the requirement using this StrictDoc format:
   ```
   [REQUIREMENT]
   UID: FUNC-xxx-nnn
   STATUS: Draft
   PRIORITY: Must|Should|Could|Wont
   TITLE: Short descriptive title
   STATEMENT: >>>
   The framework SHALL/SHOULD/MAY ...
   <<<
   COMMENT: >>>
   Optional context, rationale, or implementation notes.
   <<<
   ```

6. Add the requirement to the appropriate section in the correct `.sdoc` file.

## Rules

- Always set STATUS to Draft. Only the human reviewer promotes to Approved.
- Use MoSCoW priority: Must (essential), Should (important), Could (nice-to-have), Wont (excluded).
- Use RFC 2119 language in STATEMENT: SHALL (mandatory), SHOULD (recommended), MAY (optional).
- Keep STATEMENT focused on WHAT, not HOW. Implementation details go in COMMENT.
- Use RELATIONS to link parent requirements when applicable.
- Ensure the requirement is testable and verifiable.
- Do NOT modify existing requirements unless explicitly asked.