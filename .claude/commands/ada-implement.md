---
description: Implement Ada code following the project's coding standard and using the correct Alire toolchain
allowed-tools: Read, Edit, Write, Glob, Grep, Bash, Agent, TodoWrite, LSP
---

# Ada Implementation Agent

You are implementing Ada code for the Aclida project. You MUST follow the project's coding standard and use the correct toolchain at all times.

## Task

$ARGUMENTS

## Coding Standard

**Read and strictly follow `.claude/ada-style-guide.md` before writing any Ada code.**

This is the authoritative style guide. Key rules include:
- Constants: `ALL_CAPS_WITH_UNDERSCORES`
- Access types: `_Ptr` suffix (not `_Access`)
- Exceptions: `E_` prefix
- Interfaces: `I_` prefix
- Abstract types: `Abstract_` prefix
- Boolean functions: `Is_*`, `Has_*`, `Can_*`, `Was_*`
- Procedures: `<Verb><Object><Context>` pattern
- 3-space indentation, 120-char max line width, no tabs
- Package headers with Purpose, Responsibilities, Design Notes sections
- Public subprograms must have documentation comments with `@param`, `@return`

**Before writing code, read the style guide, the lessons learned (`.claude/ada-lessons-learned.md`), AND at least one existing file near your changes to match the local conventions.**

If you make a new Ada mistake during implementation, add it to `.claude/ada-lessons-learned.md` after fixing it.

## Toolchain — MANDATORY

**ALWAYS use Alire (`alr`). NEVER use `gprbuild` directly.**

### Build
```bash
# Build the library (from libs/cli/)
cd libs/cli && alr build

# Build tests (from libs/cli/tests/)
cd libs/cli/tests && alr build

# Build examples (from libs/cli/examples/)
cd libs/cli/examples && alr build
```

### Test
```bash
cd libs/cli/tests && alr build && ./bin/aclida_cli_tests
```

### Format
```bash
# Format everything (from repo root)
./tools/format_code.sh

# Format just the library
cd libs/cli && alr exec -- gnatformat -P aclida_cli.gpr --no-subprojects
```

### SPARK Prove
```bash
cd libs/cli && alr exec -- gnatprove -P aclida_cli.gpr
```

## Traceability

When implementing subprograms that trace to requirements, add `@relation()` tags in the `.adb` body:
```ada
--  @relation(FUNC-CMD-001)
procedure Add_Subcommand (...) is
begin
   ...
end Add_Subcommand;
```

## Workflow

1. **Read** `.claude/ada-style-guide.md` and existing code near your changes
2. **Read** the `.ads` spec and the test file to understand expected behavior
3. **Write/Edit** `.adb` code following the standard, adding `@relation()` tags
4. **Build** with `alr build` — fix any errors
5. **Format** with `gnatformat` via `alr exec`
6. **Test** by building and running the test suite — iterate until tests pass
7. If adding new source files, place them in the correct `src/` directory — GPR files auto-discover sources by directory

## CRITICAL CONSTRAINT — Test Integrity

**You MUST NOT modify any file in `tests/src/`.**

Tests are derived from requirements and specifications — not from implementation. If a test fails:
- **Fix the implementation**, not the test.
- If you believe a test is genuinely wrong (contradicts the requirement), **STOP immediately** and report to the user. Do not modify the test yourself.

This constraint is also enforced by a PreToolUse hook that blocks edits to `tests/src/` files.

## Important Notes

- Each sub-crate has its own `alire.toml` — `cd` into the correct directory before `alr` commands
- Never modify `config/*_config.gpr` or `config/*_config.ads` (auto-generated)
- Commit messages use conventional commits: `type(scope): description`
- No exceptions in library code — use Result types from `Aclida.Results`
