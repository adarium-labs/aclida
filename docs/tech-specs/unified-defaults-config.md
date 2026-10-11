# Technical Specification: Unified Defaults Configuration Surface

**Supersedes:** `docs/tech-specs/project-config-constants.md`  
**Requirements:** FUNC-CONF-001 through FUNC-CONF-052  
**Date:** 2026-05-28  
**Status:** Approved — 2026-05-28

> **Amendment 2026-10-11 (config-v2, Track 2 A29, ADR-0037 — accepted 2026-10-11, A1–A6):** the
> runtime `Config` record, `String_Default_Func`, the `*_Default` string
> functions and `Defaults_Category` are withdrawn. The authoritative design is
> `docs/tech-specs/config-v2.md`. It supersedes §2 (runtime-customization rows),
> §4.2, §4.4 (strings, thresholds, completion), §5.1–5.2 and §7 below. §5.3
> (Alire capacity bounds) and the exit codes remain valid. The rest of this
> document is kept as the historical record of the 2026-05 consolidation.

---

## 1. Problem Statement

The current defaults surface consists of **eight separate packages** (`Aclida.Defaults.Help`, `.Errors`, `.Completion`, `.Parsing`, `.Commands`, `.Hooks`, `.Prerequisites`, plus the parent `.Defaults`) scattered across as many files. This design:

- Forces consumers to `with` multiple child packages for a single conceptual concern.
- Uses expression functions for `String_Type` values, which cannot be overridden at runtime.
- Has no single mutable configuration point — users cannot customize defaults without recompiling.
- Exposes redundant runtime-override records (`Help_Defaults`, `Error_Defaults`, etc.) that are never actually used by the framework internally.

This tech spec proposes a **unified, single-package design** with a central `Config` variable, function-pointer-based string defaults, and a categorization enum.

---

## 2. Design Goals

| Goal | How Achieved |
|------|-------------|
| **Single package** | One `aclida-defaults.ads` replaces all 8 existing files |
| **Runtime customization** | `String_Type` defaults use `not null access function` pointers |
| **Centralized config** | One `Config` variable of a record type holds all values |
| **No magic values** | All framework code reads from `Aclida.Defaults.Config` |
| **Backward compatibility** | Old child package names become compatibility stubs (deprecated) |
| **Categorization** | A single enum `Defaults_Category` names all domains |

---

## 3. Package Structure

### 3.1 Files to Delete (8)

| File | Current Package |
|------|-----------------|
| `libs/cli/src/aclida-defaults-help.ads` | `Aclida.Defaults.Help` |
| `libs/cli/src/aclida-defaults-errors.ads` | `Aclida.Defaults.Errors` |
| `libs/cli/src/aclida-defaults-completion.ads` | `Aclida.Defaults.Completion` |
| `libs/cli/src/aclida-defaults-parsing.ads` | `Aclida.Defaults.Parsing` |
| `libs/cli/src/aclida-defaults-commands.ads` | `Aclida.Defaults.Commands` |
| `libs/cli/src/aclida-defaults-hooks.ads` | `Aclida.Defaults.Hooks` |
| `libs/cli/src/aclida-defaults-prerequisites.ads` | `Aclida.Defaults.Prerequisites` |
| `libs/cli/src/aclida-defaults.ads` | `Aclida.Defaults` (parent, to be replaced) |

### 3.2 New File (1)

| File | Package | Purpose |
|------|---------|---------|
| `libs/cli/src/aclida-defaults.ads` | `Aclida.Defaults` | **Unified** configuration surface — constants, functions, access type, record, and `Config` variable |

### 3.3 Backward-Compatibility Stubs (temporary)

During migration, each deleted child package name is restored as a **thin re-export stub** that renames the new unified declarations. These stubs are marked as deprecated and will be removed in a future release.

```ada
--  aclida-defaults-help.ads (temporary stub)
package Aclida.Defaults.Help renames Aclida.Defaults;
--  TODO: Remove after downstream migration complete
```

---

## 4. Type and Constant Design

### 4.1 Categorization Enum

```ada
type Defaults_Category is
  (Help_Category,
   Errors_Category,
   Completion_Category,
   Parsing_Category,
   Commands_Category,
   Hooks_Category,
   Prerequisites_Category);
```

**Purpose:** Provides a single enumeration for introspection, documentation generation, and future category-level operations (e.g., `Reset_Category`, `Is_Category_Overridden`).

### 4.2 String Default Function Pointer

```ada
type String_Default_Func is not null access function return String_Type;
```

**Rationale:** Expression functions (`function F return String_Type is (...)`) cannot be replaced at runtime. A function pointer allows users to substitute their own string generators without recompiling the framework.

**Usage:**
```ada
--  Framework usage (reads current configured value)
Current_Title : String_Type := Aclida.Defaults.Config.Title_Options.all;

--  User override (at application startup)
Aclida.Defaults.Config.Title_Options := My_Custom_Title_Options'Access;
```

### 4.3 Constant Naming Convention

| Element | Naming | Example |
|---------|--------|---------|
| Numeric constant | `Default_<Name>` | `Default_Terminal_Width` |
| String function | `<Name>_Default` | `Title_Options_Default` |
| Record field | `<Name>` | `Terminal_Width`, `Title_Options` |

This convention makes it immediately clear whether you are referencing the **immutable default** (`Default_Foo`) or the **current configured value** (`Config.Foo`).

### 4.4 Constants Inventory

The unified package consolidates all constants from the 8 existing packages. **Capacity bounds** (e.g., `Max_Tokens`, `Max_Options`) are **excluded** from the `Config` record — they are compile-time constants that cannot be changed at runtime and are better handled via Alire crate configuration (see Section 5.3). The `Config` record contains only runtime-overridable values.

The complete inventory follows the domain grouping of the original design.

#### Help Layout
- `Default_Terminal_Width : Positive := 80`
- `Default_Indent : Natural := 2`
- `Default_Option_Width : Natural := 24`
- `Default_Definition_List_Gap : Natural := 2`
- `Default_Width_Cap_Percent : Natural := 40`

#### Help Capacity
- `Default_Max_Sections : Positive := 16`
- `Default_Max_Annotations_Per_Entry : Positive := 8`
- `Default_Max_Entries_Per_Section : Positive := 32`
- `Default_Max_Groups_Per_Section : Positive := 8`
- `Default_Max_Examples : Positive := 16`

#### Help Strings (expression functions)
- `Title_Options_Default`, `Title_Arguments_Default`, `Title_Commands_Default`
- `Title_Environment_Default`, `Title_Examples_Default`, `Title_See_Also_Default`
- `Title_Inherited_Options_Default`
- `Tag_Options_Default`, `Tag_Command_Default`, `Prefix_Usage_Default`
- `Annotation_Default_Prefix_Default`, `Annotation_Default_Suffix_Default`
- `Annotation_Allowed_Prefix_Default`
- `Annotation_Env_Prefix_Default`, `Annotation_Env_Suffix_Default`
- `Annotation_Env_Sensitive_Default`, `Annotation_Env_Allow_Empty_Default`
- `Annotation_Deprecated_Prefix_Default`, `Annotation_Deprecated_Suffix_Default`
- `Annotation_Deprecated_Bare_Default`

#### Error Thresholds
- `Default_Max_Levenshtein_Distance : Natural := 3`
- `Default_Max_Suggestions : Natural := 3`
- `Default_Max_Error_Length : Natural := 2048`
- `Default_Max_Substitutions : Natural := 8`
- `Default_Max_String_Length : Positive := 256`

#### Error Capacity
- `Default_Max_Chain_Validators : Positive := 16`
- `Default_Max_Collected_Errors : Positive := 32`
- `Default_Max_Metadata : Positive := 16`
- `Default_Max_Options_Context : Positive := 64`
- `Default_Max_Hooks : Positive := 16`
- `Default_Max_Middleware : Positive := 16`
- `Default_Max_Handlers : Positive := 256`

#### Error Strings (expression functions)
- `Msg_Unknown_Command_Default`
- `Msg_Unknown_Option_Default`
- `Msg_Missing_Required_Default`
- `Msg_Invalid_Value_Default`
- `Msg_Relationship_Violation_Default`

#### Completion
- `Default_Max_Completion_Items : Natural := 256`

#### Parsing
- `Default_Max_Tokens : Positive := 1000`
- `Default_Max_Option_Defs : Positive := 100`
- `Default_Max_Options : Positive := 100`

#### Commands Capacity
- `Default_Max_Commands : Positive := 256`
- `Default_Max_Aliases : Positive := 8`
- `Default_Max_Subcommands : Positive := 64`
- `Default_Max_Path_Depth : Positive := 16`
- `Default_Max_Option_Aliases : Positive := 4`
- `Default_Max_Stored_Values : Positive := 64`
- `Default_Max_Extended_Options : Positive := 64`

#### Commands Strings (expression functions)
- `Builtin_Help_Long_Default`
- `Builtin_Help_Description_Default`
- `Builtin_Version_Long_Default`
- `Builtin_Version_Description_Default`

#### Exit Codes
- `Exit_Success : constant Exit_Code := Ada.Command_Line.Success`
- `Exit_Failure : constant Exit_Code := Ada.Command_Line.Failure`
- `Exit_Usage_Error : constant Exit_Code := 2`
- `Exit_Internal : constant Exit_Code := 3`

#### Hooks
- `Default_Max_Hooks_Per_Point : Positive := 16`
- `Default_Max_Total_Hooks : Positive := 128`
- `Default_Max_Hook_Context_Entries : Positive := 16`

#### Prerequisites
- `Default_Max_Prerequisites_Per_Command : Positive := 16`

---

## 5. The `Config` Variable

### 5.1 Record Type

```ada
type Defaults_Configuration is record
   --  Help layout
   Terminal_Width           : Positive;
   Indent                   : Natural;
   Option_Width             : Natural;
   Definition_List_Gap      : Natural;
   Width_Cap_Percent        : Natural;

   --  Help strings (function pointers)
   Title_Options            : String_Default_Func;
   Title_Arguments          : String_Default_Func;
   Title_Commands           : String_Default_Func;
   Title_Environment        : String_Default_Func;
   Title_Examples           : String_Default_Func;
   Title_See_Also           : String_Default_Func;
   Title_Inherited_Options  : String_Default_Func;
   Tag_Options              : String_Default_Func;
   Tag_Command              : String_Default_Func;
   Prefix_Usage             : String_Default_Func;
   Annotation_Default_Prefix     : String_Default_Func;
   Annotation_Default_Suffix     : String_Default_Func;
   Annotation_Allowed_Prefix     : String_Default_Func;
   Annotation_Env_Prefix         : String_Default_Func;
   Annotation_Env_Suffix         : String_Default_Func;
   Annotation_Env_Sensitive      : String_Default_Func;
   Annotation_Env_Allow_Empty    : String_Default_Func;
   Annotation_Deprecated_Prefix  : String_Default_Func;
   Annotation_Deprecated_Suffix  : String_Default_Func;
   Annotation_Deprecated_Bare    : String_Default_Func;

   --  Error thresholds
   Max_Levenshtein_Distance : Natural;
   Max_Suggestions          : Natural;
   Max_Error_Length         : Natural;
   Max_Substitutions        : Natural;
   Max_String_Length        : Positive;

   --  Error strings (function pointers)
   Msg_Unknown_Command       : String_Default_Func;
   Msg_Unknown_Option        : String_Default_Func;
   Msg_Missing_Required      : String_Default_Func;
   Msg_Invalid_Value         : String_Default_Func;
   Msg_Relationship_Violation : String_Default_Func;

   --  Completion threshold
   Max_Completion_Items     : Natural;

   --  Commands strings (function pointers)
   Builtin_Help_Long        : String_Default_Func;
   Builtin_Help_Description : String_Default_Func;
   Builtin_Version_Long     : String_Default_Func;
   Builtin_Version_Description : String_Default_Func;
end record;
```

### 5.2 Variable Declaration

```ada
Config : Defaults_Configuration :=
  (Terminal_Width           => Default_Terminal_Width,
   Indent                   => Default_Indent,
   Option_Width             => Default_Option_Width,
   Definition_List_Gap      => Default_Definition_List_Gap,
   Width_Cap_Percent        => Default_Width_Cap_Percent,
   Title_Options            => Title_Options_Default'Access,
   Title_Arguments          => Title_Arguments_Default'Access,
   Title_Commands           => Title_Commands_Default'Access,
   Title_Environment        => Title_Environment_Default'Access,
   Title_Examples           => Title_Examples_Default'Access,
   Title_See_Also           => Title_See_Also_Default'Access,
   Title_Inherited_Options  => Title_Inherited_Options_Default'Access,
   Tag_Options              => Tag_Options_Default'Access,
   Tag_Command              => Tag_Command_Default'Access,
   Prefix_Usage             => Prefix_Usage_Default'Access,
   Annotation_Default_Prefix    => Annotation_Default_Prefix_Default'Access,
   Annotation_Default_Suffix    => Annotation_Default_Suffix_Default'Access,
   Annotation_Allowed_Prefix    => Annotation_Allowed_Prefix_Default'Access,
   Annotation_Env_Prefix        => Annotation_Env_Prefix_Default'Access,
   Annotation_Env_Suffix        => Annotation_Env_Suffix_Default'Access,
   Annotation_Env_Sensitive     => Annotation_Env_Sensitive_Default'Access,
   Annotation_Env_Allow_Empty   => Annotation_Env_Allow_Empty_Default'Access,
   Annotation_Deprecated_Prefix => Annotation_Deprecated_Prefix_Default'Access,
   Annotation_Deprecated_Suffix => Annotation_Deprecated_Suffix_Default'Access,
   Annotation_Deprecated_Bare   => Annotation_Deprecated_Bare_Default'Access,
   Max_Levenshtein_Distance => Default_Max_Levenshtein_Distance,
   Max_Suggestions          => Default_Max_Suggestions,
   Max_Error_Length         => Default_Max_Error_Length,
   Max_Substitutions        => Default_Max_Substitutions,
   Max_String_Length        => Default_Max_String_Length,
   Msg_Unknown_Command       => Msg_Unknown_Command_Default'Access,
   Msg_Unknown_Option        => Msg_Unknown_Option_Default'Access,
   Msg_Missing_Required      => Msg_Missing_Required_Default'Access,
   Msg_Invalid_Value         => Msg_Invalid_Value_Default'Access,
   Msg_Relationship_Violation => Msg_Relationship_Violation_Default'Access,
   Max_Completion_Items     => Default_Max_Completion_Items,
   Builtin_Help_Long        => Builtin_Help_Long_Default'Access,
   Builtin_Help_Description => Builtin_Help_Description_Default'Access,
   Builtin_Version_Long     => Builtin_Version_Long_Default'Access,
   Builtin_Version_Description => Builtin_Version_Description_Default'Access);
```

### 5.3 Alire Crate Configuration for Capacity Bounds

Capacity bounds (e.g., `Max_Tokens`, `Max_Options`, `Max_Commands`) are **compile-time constants** that determine array sizes and container capacities. They cannot be changed at runtime because doing so would not resize already-compiled arrays. Instead, they are defined via **Alire crate configuration** in `libs/cli/alire.toml`:

```toml
[configuration.variables]
Max_Tokens = {type = "Integer", first = 1, last = 10000, default = 1000}
Max_Option_Defs = {type = "Integer", first = 1, last = 1000, default = 100}
Max_Options = {type = "Integer", first = 1, last = 1000, default = 100}
Max_Commands = {type = "Integer", first = 1, last = 1000, default = 256}
Max_Aliases = {type = "Integer", first = 1, last = 64, default = 8}
Max_Subcommands = {type = "Integer", first = 1, last = 512, default = 64}
Max_Path_Depth = {type = "Integer", first = 1, last = 128, default = 16}
Max_Option_Aliases = {type = "Integer", first = 1, last = 16, default = 4}
Max_Stored_Values = {type = "Integer", first = 1, last = 512, default = 64}
Max_Extended_Options = {type = "Integer", first = 1, last = 512, default = 64}
Max_Sections = {type = "Integer", first = 1, last = 128, default = 16}
Max_Annotations_Per_Entry = {type = "Integer", first = 1, last = 32, default = 8}
Max_Entries_Per_Section = {type = "Integer", first = 1, last = 256, default = 32}
Max_Groups_Per_Section = {type = "Integer", first = 1, last = 64, default = 8}
Max_Examples = {type = "Integer", first = 1, last = 64, default = 16}
Max_Chain_Validators = {type = "Integer", first = 1, last = 64, default = 16}
Max_Collected_Errors = {type = "Integer", first = 1, last = 128, default = 32}
Max_Metadata = {type = "Integer", first = 1, last = 64, default = 16}
Max_Options_Context = {type = "Integer", first = 1, last = 256, default = 64}
Max_Hooks = {type = "Integer", first = 1, last = 64, default = 16}
Max_Middleware = {type = "Integer", first = 1, last = 64, default = 16}
Max_Handlers = {type = "Integer", first = 1, last = 1024, default = 256}
Max_Hooks_Per_Point = {type = "Integer", first = 1, last = 64, default = 16}
Max_Total_Hooks = {type = "Integer", first = 1, last = 512, default = 128}
Max_Hook_Context_Entries = {type = "Integer", first = 1, last = 64, default = 16}
Max_Prerequisites_Per_Command = {type = "Integer", first = 1, last = 64, default = 16}
```

Alire generates an Ada package `Aclida_Cli_Config` (from the crate name `aclida_cli`) containing these constants. Framework code references them as:

```ada
with Aclida_Cli_Config;
Max_Tokens : constant := Aclida_Cli_Config.Max_Tokens;
```

**Benefits:**
- Application developers can override bounds via their own `alire.toml` without modifying framework source.
- Bounds are truly compile-time constants, enabling optimal array sizing and SPARK proof performance.
- Separates *runtime behavior customization* (`Config`) from *compile-time capacity planning* (Alire config).

---

## 6. Consumer Migration

### 6.1 Migration Pattern

All existing consumers switch from child-package references to `Config` references.

| Before | After |
|--------|-------|
| `Aclida.Defaults.Help.Default_Terminal_Width` | `Aclida.Defaults.Config.Terminal_Width` |
| `Aclida.Defaults.Help.Title_Options` | `Aclida.Defaults.Config.Title_Options.all` |
| `Aclida.Defaults.Errors.Default_Max_Suggestions` | `Aclida.Defaults.Config.Max_Suggestions` |
| `Aclida.Defaults.Errors.Msg_Unknown_Command` | `Aclida.Defaults.Config.Msg_Unknown_Command.all` |
| `Aclida.Defaults.Parsing.Default_Max_Tokens` | `Aclida_Cli_Config.Max_Tokens` *(Alire config)* |
| `Aclida.Defaults.Commands.Exit_Success` | `Aclida.Defaults.Exit_Success` *(constant, unchanged)* |

### 6.2 Files Requiring Updates

#### Source Files (~21 files)

| File | Current `with` statements | Changes |
|------|--------------------------|---------|
| `aclida-cli-help.ads` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-help.adb` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-help-builder.ads` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-help-formatters.ads` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-help-formatters.adb` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-help-renderer.adb` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-help-layout.adb` | `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-errors.ads` | `Aclida.Defaults.Errors` | `Aclida.Defaults` |
| `aclida-cli-suggestions.ads` | `Aclida.Defaults.Errors` | `Aclida.Defaults` |
| `aclida-cli-completion.ads` | `Aclida.Defaults.Completion` | `Aclida.Defaults` |
| `aclida-cli-parsing-tokens.ads` | `Aclida.Defaults.Parsing` | `Aclida.Defaults` |
| `aclida-cli-parsing-lexer.ads` | `Aclida.Defaults.Parsing` | `Aclida.Defaults` |
| `aclida-cli-parsing-parser.ads` | `Aclida.Defaults.Parsing` | `Aclida.Defaults` |
| `aclida-cli-command.ads` | `Aclida.Defaults.Commands` | `Aclida.Defaults` |
| `aclida-cli-commands-root_command.ads` | `Aclida.Defaults.Commands`, `Aclida.Defaults.Help` | `Aclida.Defaults` |
| `aclida-cli-hooks.ads` | `Aclida.Defaults.Hooks` | `Aclida.Defaults` |
| `aclida-cli-validation.ads` | `Aclida.Defaults.Errors` | `Aclida.Defaults` |
| `aclida-cli-context.ads` | `Aclida.Defaults.Errors` | `Aclida.Defaults` |
| `aclida-cli-prerequisites.ads` | `Aclida.Defaults.Prerequisites` | `Aclida.Defaults` |
| `aclida-cli-arity.ads` | *(implicit)* | `Aclida.Defaults` |
| `aclida-cli-execution.ads` | *(implicit)* | `Aclida.Defaults` |

#### Test Files (~12 files)

| File | Domain |
|------|--------|
| `aclida_defaults_help_tests.ads/adb` | Help |
| `aclida_defaults_errors_tests.ads/adb` | Errors |
| `aclida_defaults_parsing_tests.ads/adb` | Parsing |
| `aclida_defaults_commands_tests.ads/adb` | Commands |
| `aclida_defaults_completion_tests.ads/adb` | Completion |

These test suites verify that constants match expected values and that `Config` is correctly initialized. They will be updated to test the unified package.

#### Example Files

| File | Changes |
|------|---------|
| `defaults_demo/src/defaults_demo.adb` | Update all `with` and references |
| `defaults_demo/defaults_demo.gpr` | Update description comment |

---

## 7. SPARK Strategy

### 7.1 The Access-Type Problem

`not null access function return String_Type` is an **access-to-subprogram type**, which is **excluded from SPARK** (RM 3.10). This creates tension because many existing consumers are `SPARK_Mode => On`.

### 7.2 Resolution: Hybrid Package

The unified `Aclida.Defaults` package uses a **hybrid SPARK strategy**:

```ada
package Aclida.Defaults is

   pragma Preelaborate;

   --  ============================================================
   --  SPARK-Compatible Section (constants and expression functions)
   --  ============================================================

   type Defaults_Category is (...);  -- SPARK-compatible

   Default_Terminal_Width : constant Positive := 80;  -- SPARK-compatible

   function Title_Options_Default return String_Type
     is (To_String_Type ("Options:"));  -- SPARK-compatible (pure)

   --  ... all other constants and expression functions ...

   --  ============================================================
   --  Non-SPARK Section (access type and mutable Config)
   --  ============================================================

   type String_Default_Func is not null access function return String_Type
     with SPARK_Mode => Off;

   type Defaults_Configuration is record ... end record
     with SPARK_Mode => Off;

   Config : Defaults_Configuration := ...
     with SPARK_Mode => Off;

end Aclida.Defaults;
```

### 7.3 Impact on Consumers

| Consumer Type | Action |
|--------------|--------|
| **SPARK packages needing compile-time bounds** | Use `Aclida_Cli_Config.Max_Tokens` etc. — Alire-generated constants are fully SPARK-compatible |
| **SPARK packages needing runtime values** | Cannot reference `Config` from SPARK code. These packages must either (a) become non-SPARK for the relevant section, or (b) read `Config` in a non-SPARK wrapper |
| **Non-SPARK packages** | Use `Config` exclusively for runtime values |

**Pragmatic approach:** Compile-time array bounds (e.g., `Max_Tokens`) now live in the Alire-generated `Aclida_Cli_Config` package and are referenced directly by SPARK code. Runtime values (terminal width, option width, string templates) are consumed in non-SPARK help rendering and error formatting code, which safely references `Config`.

### 7.4 Future Work

If full SPARK coverage of runtime configuration is required, a future iteration can:
- Introduce a SPARK-compatible indirection mechanism (e.g., a discriminated record or generic parameter)
- Or split `Config` into a separate non-SPARK child package

For this iteration, the hybrid approach satisfies the user's design intent while minimizing SPARK disruption.

---

## 8. Dependencies

| Dependency | Usage |
|-----------|-------|
| `anystrings` (`String_Types`) | `String_Type`, `To_String_Type` |
| `Ada.Command_Line` | `Exit_Status` for exit code constants |

No new external dependencies.

---

## 9. Backward Compatibility

### 9.1 Short-Term: Compatibility Stubs

For one release cycle, thin stub packages will forward-reference the unified declarations:

```ada
--  aclida-defaults-help.ads (temporary)
with Aclida.Defaults;
package Aclida.Defaults.Help is
   Default_Terminal_Width : Positive renames Aclida.Defaults.Default_Terminal_Width;
   --  ... etc for all exported names ...
   pragma Obsolescent ("Use Aclida.Defaults.Config directly");
end Aclida.Defaults.Help;
```

This allows downstream code to compile without immediate changes, while emitting deprecation warnings.

### 9.2 Long-Term: Full Migration

After the transition period, stub packages are removed. All consumers must reference `Aclida.Defaults` directly.

---

## 10. Risks and Mitigations

| Risk | Mitigation |
|------|-----------|
| **SPARK breakage** if consumers reference `Config` from SPARK code | Audit all SPARK consumers before migration; only migrate non-SPARK usages to `Config` |
| **Config record is very large** (~60 fields) | Group fields logically with comments; consider future sub-record extraction if it grows beyond 80 fields |
| **Capacity bounds in Config are misleading** (runtime changes don't resize compile-time arrays) | Document clearly: capacity bounds in `Config` are for documentation/introspection; compile-time bounds use constants |
| **Function pointer call overhead** for every string default | `.all` on `not null access function` is a single indirection; negligible for CLI help/error text generation |
| **Migration churn across 30+ files** | Migrate domain-by-domain in separate commits; use compatibility stubs to avoid a flag-day |
| **'Access of expression function may not be portable** | Expression functions are library-level entities; 'Access is valid in Ada 2012+ |

---

## 11. Open Questions

1. **Should the `Defaults_Category` enum be used for anything beyond documentation?** Possible future uses: category-level introspection, JSON export, or selective reset operations.

2. **Resolved Decisions:**
   - **Capacity bounds** → Alire crate configuration (compile-time constants, not in `Config`).
   - **No `Reset_To_Defaults` procedure** → Users can reassign individual `Config` fields directly; no procedural API needed.
   - **SPARK hybrid approach** → Approved. Constants remain SPARK-compatible; `Config` variable is `SPARK_Mode => Off`.

---

## 12. Implementation Plan (Post-Validation)

Once this tech spec is approved, implementation proceeds in the following order:

### Phase A: Alire Crate Configuration
1. Add `[configuration.variables]` section to `libs/cli/alire.toml` with all capacity bounds.
2. Run `cd libs/cli && alr build` to generate `Aclida_Cli_Config` package.
3. Verify the generated `config/` directory contains the expected constants.

### Phase B: Unified Package (1 file)
1. Write the new `aclida-defaults.ads` with runtime constants, expression functions, `String_Default_Func`, `Defaults_Configuration`, and `Config`.
2. Ensure `pragma Preelaborate` and correct `SPARK_Mode` annotations.
3. Verify compilation: `cd libs/cli && alr build`.

### Phase C: Consumer Migration (~21 source files)
1. Update all `with Aclida.Defaults.X` → `with Aclida.Defaults`.
2. Update runtime references from `Aclida.Defaults.X.Default_Y` → `Aclida.Defaults.Config.Y`.
3. Update capacity bound references from `Aclida.Defaults.X.Default_Max_*` → `Aclida_Cli_Config.Max_*`.
4. Update string references from `Aclida.Defaults.X.String_Func` → `Aclida.Defaults.Config.String_Func.all`.
5. Verify compilation after each domain group.

### Phase D: Test Updates (~12 test files)
1. Update test suites to reference unified package and Alire config.
2. Add tests for `Config` initialization and function pointer behavior.
3. Run full test suite: `cd libs/cli/tests && alr build && alr run`.

### Phase E: Example Update (1 file)
1. Update `defaults_demo` to demonstrate `Config` mutation.

### Phase F: Cleanup
1. Delete old defaults files (after verifying no remaining references).
2. Remove compatibility stubs (or keep for deprecation cycle).

### Phase G: Validation
1. Run `/validate` command (build, format, test, traceability).
2. Update requirements to reflect unified design.

---

## 13. Framework Survey (Comparison)

The original framework survey from `project-config-constants.md` remains relevant. No reference framework provides a **unified, mutable configuration record with function-pointer string defaults**; this design is unique to Aclida and represents an evolution beyond the static constant surfaces of Picocli and Clap.

| Framework | Model | Mutable? | String Customization |
|-----------|-------|----------|---------------------|
| **Aclida (proposed)** | Single record + function pointers | Yes (variable) | Function-pointer override |
| **Aclida (current)** | Domain-split constant packages | No (constants only) | Expression functions (fixed) |
| **Clap** | Builder methods / derive attrs | No | Macro/generics at compile time |
| **Click** | Context object | Partial | Subclass Context |
| **Cobra** | Global template vars | Per-command | Per-command override |
| **Picocli** | Static Help class | No | Per-command spec |
| **optparse-applicative** | Explicit `ParserPrefs` | Per-parse | Functional composition |

The proposed design gives Aclida users the most runtime flexibility of any surveyed framework while preserving the type safety and explicitness of Ada.
