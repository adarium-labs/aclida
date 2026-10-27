# ACLIDA LAYOUT LIBRARY SOURCE

Layout composition primitives for the terminal stack (`libs/layout`).

## STRUCTURE
- Flat `src/` only; file names follow `aclida-layout[-{module}].{ads|adb}`.
- The crate is a skeleton today: `Aclida.Layout` is the only unit until the
  TERMINAL-LAYOUT feature lands. Add the public specs first, bodies second.

## CONVENTIONS
- Public subprograms carry doc comments per CODING_STYLE.md.
- Use `String_Type` from `anystrings`; never plain `String` in public APIs.
- Return `Aclida.Results` values instead of raising for expected failures.
- Mark SPARK units with `with SPARK_Mode`; the crate builds with `-gnatwe`.

## ANTI-PATTERNS
- Do NOT create subdirectories.
- Do NOT add a dependency without an ADR.
- Do NOT copy the style or reflow module maps here: layout has its own design
  decision (TERMINAL-LAYOUT), not theirs.
