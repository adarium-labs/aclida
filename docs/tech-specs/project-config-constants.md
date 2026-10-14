# Technical Specification: Project-Wide Configuration & Constants

**Requirements:** FUNC-CONF-001 through FUNC-CONF-052 (superseded by `unified-defaults-config.md`)
**Date:** 2026-05-21
**Status:** Implemented (roadmap PROJECT-CONFIG-CONSTANTS done)

> **Current state (Track 2 W5, 2026-10-14).** Historical. This design was
> superseded by `unified-defaults-config.md`, itself superseded in part by
> `config-v2.md` (ADR-0037). `Help_Defaults`, `Default_Help_Config` and
> `Option_Width` no longer exist: the help layout is the per-root
> `Aclida.CLI.Help.Help_Layout` (`Root.Set_Help_Layout`).

## 1. Overview

This feature introduces a centralized, domain-split configuration surface under `Aclida.Defaults` that exposes every framework-level default value, layout dimension, formatting constant, and capacity bound.  It replaces the scattered magic numbers and inline string literals that currently live across `Help`, `Errors`, `Completion`, `Parsing`, `Command`, and `Execution` packages with named, overridable constants.

The design follows the existing package hierarchy (flat `src/`, dash-encoded filenames) and preserves full backward compatibility: existing constants in their original locations become renames or retain their declarations while the new `Defaults.*` packages become the canonical source of truth.

## 2. Affected Packages

### New Packages

| File | Package | Purpose |
|------|---------|---------|
| `aclida-defaults.ads` | `Aclida.Defaults` | Parent aggregate — re-exports all child constants for a single `with` point |
| `aclida-defaults-help.ads` | `Aclida.Defaults.Help` | Help-layout dimensions, section titles, annotation templates, IR capacity bounds |
| `aclida-defaults-errors.ads` | `Aclida.Defaults.Errors` | Error-message templates, suggestion thresholds, validation/execution capacity re-exports |
| `aclida-defaults-completion.ads` | `Aclida.Defaults.Completion` | Completion item limits |
| `aclida-defaults-parsing.ads` | `Aclida.Defaults.Parsing` | Lexer/parser capacity bounds |
| `aclida-defaults-commands.ads` | `Aclida.Defaults.Commands` | Command-tree limits, built-in flag strings, exit-code constants |

### Existing Packages (reference-only, no edits in this phase)

The following packages contain hard-coded values that **will** be migrated to the new defaults surface during implementation:

- `Aclida.CLI.Help` — `Default_Terminal_Width`, `Default_Indent`, `Default_Option_Width`, `Max_Sections`, `Max_Annotations_Per_Entry`, `Max_Entries_Per_Section`, `Max_Groups_Per_Section`, `Max_Examples`
- `Aclida.CLI.Help.Builder` — inline strings `"Options:"`, `"Arguments:"`, `"Commands:"`, `"Usage: "`, built-in help/version names and descriptions
- `Aclida.CLI.Help.Renderer` — inline annotation literals `[default: …]`, `Allowed: `, `(DEPRECATED)`, gap/indent literals
- `Aclida.CLI.Help.Layout` — hard-coded `Gap := 2`
- `Aclida.CLI.Errors` — `Max_Display_Suggestions`, `Max_Error_Length`, `Max_Substitutions`
- `Aclida.CLI.Suggestions` — `Max_Distance`, `Max_Suggestions`, `Max_String_Length`
- `Aclida.CLI.Completion` — `Max_Completion_Items`
- `Aclida.CLI.Parsing.Tokens` — `Max_Tokens`
- `Aclida.CLI.Parsing.Lexer` — `Max_Option_Defs`
- `Aclida.CLI.Parsing.Parser` — `Max_Options`
- `Aclida.CLI.Command` — `Max_Commands`, `Max_Aliases`, `Max_Subcommands`, `Max_Path_Depth`
- `Aclida.CLI.Command.Options` — `Max_Extended_Options`, `Max_Stored_Values`
- `Aclida.CLI.Commands.Root_Command` — `Exit_Usage_Error`, `Exit_Internal`, `Default_Metadata_Capacity`, `Default_Category_Map_Capacity`, `Max_Section_Order`, `Max_Custom_Args`, `Max_Option_Field_Specs`
- `Aclida.CLI.Context` — `Max_Metadata`, `Max_Options`
- `Aclida.CLI.Validation` — `Max_Chain_Validators`, `Max_Collected_Errors`
- `Aclida.CLI.Execution` — `Max_Hooks`, `Max_Middleware`, `Max_Handlers`
- `Aclida.CLI.Types` — `Max_Validators`, `Default_Value_Capacity`
- `Aclida.CLI.Parsing.AST` — `MAX_UNKNOWN_PARAMETERS`
- `Aclida.CLI.Arity` — `Max_Values`, `Default_Delimiter`
- `Aclida.CLI.Validation.Concrete_Effects` — `Max_Effect_Arguments`

## 3. Type Design

### 3.1 Constant Declarations

Each child package declares its values as package-level constants.  Numeric constants use the smallest appropriate type (`Positive`, `Natural`, or a subtype of `Ada.Command_Line.Exit_Status` for exit codes).  String constants use `String_Type` (never `String` or `Unbounded_String` per ADR-0006).

Example pattern (from existing `Aclida.CLI.Help`):

```ada
Default_Terminal_Width : constant := 80;
```

This pattern is retained; the new packages simply consolidate the values.

### 3.2 Runtime Override Records (FUNC-CONF-003)

Each domain package optionally exposes a `Defaults` record and a `Default_Config` constant for runtime override.  The record fields correspond one-to-one with the package-level constants.  This is an additive feature — existing entry-point signatures that accept individual default parameters (e.g., `Width : Positive := Default_Terminal_Width`) are retained; new overloaded variants accept the consolidated record.

```ada
--  In Aclida.Defaults.Help

type Help_Defaults is record
   Terminal_Width        : Positive;
   Indent              : Natural;
   Option_Width        : Natural;
   Definition_List_Gap : Natural;
   Width_Cap_Percent   : Natural;
end record;

Default_Help_Config : constant Help_Defaults :=
  (Terminal_Width        => Default_Terminal_Width,
   Indent              => Default_Indent,
   Option_Width        => Default_Option_Width,
   Definition_List_Gap => Default_Definition_List_Gap,
   Width_Cap_Percent   => Default_Width_Cap_Percent);
```

The record is a plain Ada record — no access types, no discriminants, no tagged types.  This keeps it SPARK-compatible and avoids heap allocation.

## 4. Interface Design

### 4.1 `Aclida.Defaults` (Parent)

The parent package does not declare its own constants; it renames or re-exports selected constants from each child so that application code can write:

```ada
with Aclida.Defaults;
```

and access `Defaults.Default_Terminal_Width`, `Defaults.Exit_Success`, etc.  The parent uses `renames` for numeric constants and functions for `String_Type` constants (because `String_Type` may be a private type and direct renaming of a constant may not be visible).

### 4.2 `Aclida.Defaults.Help`

**Layout dimensions:**
- `Default_Terminal_Width : Positive := 80`
- `Default_Indent : Natural := 2`
- `Default_Option_Width : Natural := 24`
- `Default_Definition_List_Gap : Natural := 2`
- `Default_Width_Cap_Percent : Natural := 40`

**Section titles (`String_Type`):**
- `Title_Options`, `Title_Arguments`, `Title_Commands`, `Title_Environment`, `Title_Examples`, `Title_See_Also`, `Title_Inherited_Options`

**Usage-line tags (`String_Type`):**
- `Tag_Options`, `Tag_Command`, `Prefix_Usage`

**Annotation templates (`String_Type`):**
- `Annotation_Default_Prefix`, `Annotation_Default_Suffix`, `Annotation_Allowed_Prefix`, `Annotation_Env_Prefix`, `Annotation_Env_Suffix`, `Annotation_Env_Sensitive`, `Annotation_Env_Allow_Empty`, `Annotation_Deprecated_Prefix`, `Annotation_Deprecated_Suffix`, `Annotation_Deprecated_Bare`

**IR capacity bounds:**
- `Default_Max_Sections`, `Default_Max_Annotations_Per_Entry`, `Default_Max_Entries_Per_Section`, `Default_Max_Groups_Per_Section`, `Default_Max_Examples`

**Override record:** `Help_Defaults` / `Default_Help_Config`

### 4.3 `Aclida.Defaults.Errors`

**Message templates (`String_Type`):**
- `Msg_Unknown_Command`, `Msg_Unknown_Option`, `Msg_Missing_Required`, `Msg_Invalid_Value`, `Msg_Relationship_Violation`

**Suggestion thresholds:**
- `Default_Max_Levenshtein_Distance : Natural := 3`
- `Default_Max_Suggestions : Natural := 3`
- `Default_Max_Error_Length : Natural := 2048`
- `Default_Max_Substitutions : Natural := 8`
- `Default_Max_String_Length : Natural := 256`

**Re-exported capacity constants (canonical declarations remain in original packages):**
- `Default_Max_Chain_Validators`, `Default_Max_Collected_Errors`, `Default_Max_Metadata`, `Default_Max_Options_Context`, `Default_Max_Hooks`, `Default_Max_Middleware`, `Default_Max_Handlers`

**Override record:** `Error_Defaults` / `Default_Error_Config`

### 4.4 `Aclida.Defaults.Completion`

- `Default_Max_Completion_Items : Natural := 256`

### 4.5 `Aclida.Defaults.Parsing`

- `Default_Max_Tokens : Positive := 1000`
- `Default_Max_Option_Defs : Positive := 100`
- `Default_Max_Options : Positive := 100`

### 4.6 `Aclida.Defaults.Commands`

**Hierarchy limits:**
- `Default_Max_Commands`, `Default_Max_Aliases`, `Default_Max_Subcommands`, `Default_Max_Path_Depth`, `Default_Max_Option_Aliases`, `Default_Max_Stored_Values`, `Default_Max_Extended_Options`

**Built-in flag strings (`String_Type`):**
- `Builtin_Help_Long`, `Builtin_Help_Description`, `Builtin_Version_Long`, `Builtin_Version_Description`

**Exit codes:**
- `Exit_Success`, `Exit_Failure`, `Exit_Usage_Error`, `Exit_Internal`

These are renames of the existing constants in `Aclida.CLI.Commands.Root_Command` (FUNC-CONF-052).

## 5. SPARK Strategy

All `Defaults.*` packages are pure constant-definition packages:

- `SPARK_Mode => On` at the package level.
- No access types, no side effects, no I/O.
- `String_Type` constants are initialized with `To_String_Type` calls inside the package body (if `To_String_Type` is not SPARK-compatible, the aspect is set on the private part or body only, leaving the spec with pure constant declarations).
- Runtime override records are plain records with scalar and `String_Type` fields — fully SPARK-compatible.
- The parent package re-exports via `renames` or expression functions; both are SPARK-safe.

Because these packages sit at the Foundation/UX boundary, they do not introduce any new SPARK proof obligations beyond the existing container capacity proofs.

## 6. Dependencies

- `anystrings` — `String_Type`, `To_String_Type`, `Empty_String`
- No new external dependencies.
- The child packages depend only on `String_Types` (and `Ada.Command_Line` for `Defaults.Commands` exit codes).
- The parent package depends on all children.
- **Critical:** Children must **not** `with` the parent to avoid a package cycle.

## 7. Error Handling

Constant declarations have no failure mode.  Runtime override records are value types passed explicitly; there is no mutable global state and therefore no race condition or initialization-order hazard.

Backward compatibility is preserved by:
1. Keeping existing constant declarations in their original packages during a transition period.
2. Making the originals `renames` of the new `Defaults.*` constants where possible.
3. Retaining old subprogram signatures; new overloads that accept the `Defaults` record are additive.

## 8. Risks and Open Questions

| Risk | Mitigation |
|------|------------|
| **Package cycle** if existing packages `with` new `Defaults` children and children `with` existing packages | Children only `with String_Types`; existing packages will eventually `with` the relevant `Defaults` child, but children must never `with` the parent or any existing CLI package. |
| **String_Type initialization in spec** | `To_String_Type` may not be SPARK-visible.  If so, declare `String_Type` constants in the private part or initialize them in the body, exposing only the constant name in the public spec. |
| **Record size bloat** | Override records contain only scalars and `String_Type`.  `String_Type` is already used throughout the framework; no new bloat is introduced. |
| **Migration churn** | 45+ files reference scattered constants.  The implementation plan should migrate one domain at a time (Help → Errors → Completion → Parsing → Commands) to keep PRs reviewable. |
| **Re-export ambiguity** | `Defaults.Commands.Exit_Success` vs `Root_Command.Exit_Success`.  Document that the `Defaults` version is the preferred public API; `Root_Command` retains its declarations for backward compatibility only. |

**Resolved Decisions:**
1. **Package placement:** `Aclida.Defaults` is a direct child of `Aclida` (not nested under `Aclida.CLI`).  The parent spec lives in `libs/common/src/aclida-defaults.ads` so that both `Aclida` and `Aclida.CLI` remain pure and untouched.  CLI-specific children (`Defaults.Help`, `Defaults.Errors`, etc.) live in `libs/cli/src/` as `aclida-defaults-*.ads`.
2. **Parent re-export scope:** The parent re-exports *all* numeric constants and a curated set of `String_Type` constants; full granularity is available via `with` of the specific child.

## 9. Framework Survey

### Clap (Rust)
Clap does **not** have a centralized defaults package.  Default values are set via builder methods (`Arg::default_value`, `Command::about`) or derive attributes.  Global behavior is controlled through `AppSettings` (bitflags) and `Command` configuration.  Terminal width is detected at runtime via the `termwidth` crate and passed into the help renderer.  The lack of a single defaults surface means customization requires touching every argument definition or using wrapper macros.

### Click (Python)
Click stores defaults in the `Context` object (`terminal_width`, `default_map`, `show_default`) and in formatter parameters.  There is no single module of constants; defaults are scattered across `core.py` function signatures and global variables in `formatting.py`.  This makes framework-wide customization difficult — users must subclass `Context` or pass parameters through the decorator chain.

### Cobra (Go)
Cobra uses package-level `var` declarations for templates (`defaultHelpTemplate`, `defaultUsageTemplate`, `defaultVersionTemplate`) and private functions (`defaultHelpFunc`, `defaultUsageFunc`).  Constants like `ExitSuccess` (0) and `ExitError` (1) are not explicitly named; commands call `os.Exit(1)` directly.  The template strings are global and overridable per-command, but there is no structured config record.  This is closer to our approach for string templates, but lacks the numeric constant consolidation.

### Picocli (Java)
Picocli centralizes help defaults in the `Help` class: `Help.defaultColorScheme()`, `Help.DEFAULT_COMMAND_NAME`, and static section-heading strings.  `CommandSpec` holds per-command overrides.  This is the most centralized model among the surveyed frameworks — it inspired our decision to group all help-related defaults under `Defaults.Help`.  However, Picocli mixes defaults with active state inside `CommandLine` objects; Aclida separates pure constants (`Defaults`) from runtime state (`Context`, `Root_Command`).

### optparse-applicative (Haskell)
This framework takes a purely functional approach: there is **no** global mutable state or defaults package.  Preferences (columns, multi-suffix, etc.) are passed explicitly via a `ParserPrefs` record.  This aligns closely with our FUNC-CONF-003 runtime-override design — the `Defaults` record is essentially Aclida's `ParserPrefs`, but it is initialized from named constants rather than hard-coded in the record definition.  The explicit-passing style avoids hidden configuration, matching Aclida's immutability principle (NFR-ARCH-002).

### Summary
None of the reference frameworks provide a single, domain-split defaults surface exactly like the one required by FUNC-CONF-001.  Picocli's `Help` class and optparse-applicative's `ParserPrefs` come closest, but neither separates *constants* from *runtime configuration* as cleanly as the proposed `Aclida.Defaults.*` hierarchy.  The domain split is an Aclida-specific design that leverages Ada's strong package system to give users precise control over what they import.
