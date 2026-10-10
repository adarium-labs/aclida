# Technical Specification: Help Pipeline Redesign (Part 1)

**Roadmap ID:** HELP-PIPELINE-REDESIGN
**Requirements:** FUNC-HELP-001 (preserved), FUNC-HELP-002 (IR foundation only — Part 2 exporters out of scope), FUNC-HELP-004 (statement rewritten — see §11), FUNC-HELP-005, FUNC-HELP-006, FUNC-HELP-007, FUNC-HELP-008, FUNC-HELP-009, FUNC-HELP-010, FUNC-HELP-012, FUNC-SHELL-002-E
**Date:** 2026-05-05
**Status:** Implemented (roadmap HELP-PIPELINE-REDESIGN done)

> **Amendment 2026-10-09 (Track 2, A20 / A22).** The pre-release cleanup
deleted the legacy help surface this spec kept as a frozen Part 1 leftover:
`Aclida.CLI.Help.Formatters`, the `Help_Format` / `Help_Template` /
`Help_Config` / `Help_Text` types, the registry-based `Generate_Help`
overloads, and the `Format_Argument` / `Format_Option_Or_Flag` / `Format_Flag`
helpers.  Their by-value 12-31 MB temporaries overflowed an 8 MiB caller stack
(W2-RL).  W2-RL2 then made the document an **opaque owning handle**
(`Help_Document` is `limited private`, owns a heap IR, released by
`Help.Free`), so no caller can put the IR on its stack.  The man(7) / Markdown
exporters live in `aclida-doc` (ADR-0024/0025).  Wherever this document still
speaks of `Help.Formatters` as retained, treat it as a historical Part 1
decision, not the current tree; the affected passages carry inline notes.

> **Amendment 2026-10-10 (Track 2, A23 — help extension contract v2,
proposed).** The section-level customisation API of §4.4 is superseded in
part by [`help-extension-contract-v2.md`](help-extension-contract-v2.md)
([ADR-0036](../adr/0036-help-extension-pull-facade.md), status proposed,
human gate pending): `Section_Renderer_Func` / `Renderer_Func` no longer
receives a `Help_Section` by value but the `Help_Document` handle plus a
`Section_Index`, pulls the section through query functions of
`Aclida.CLI.Help` (`Kind_Of`, `Title_Of`, `Text_Of`, `Group_Count`,
`Entry_At`, …) and returns an `Aclida.Terminal.Terminal_Buffer`;
`Help_Section`, `Section_Content`, `Section_Group`, `Group_List` and
`Definition_List` (§3.3–§3.5) become private; the list-taking primitives of
§4.1 (`Measure_Definition_Width`, `Render_Definition_List`) move to a
private child `Aclida.CLI.Help.List_Layout`. The type sketches of §3 remain
accurate as the *internal* IR. `Set_Section_Order` / `Hide_Section` /
`Show_Section` and the §4.7 options-format configuration are unchanged.

## 1. Overview

> *Historical baseline (2026-05-05): the two-implementation state this
> specification replaced.  The legacy units named below (`Help.Formatters`,
> `Help_Text`, `Generate_Help_Internal`) no longer exist — see the
> Amendment note at the top of this document.*

Aclida currently has **two disconnected help implementations**:

1. `Aclida.CLI.Help` — a section-based model with `Section_Kind`, `Help_Template`, `Extract_Sections`, `Generate_Help`, plus a `Help.Formatters` child for terminal/man/markdown rendering. Architecturally sound but **not used** by the runtime `--help` path.
2. `Aclida.CLI.Commands.Root_Command.Generate_Help_Internal` — a ~770-line monolithic body in `aclida-cli-commands-root_command.adb` (lines 1100–1872) that uses `Ada.Strings.Unbounded` concatenation, hardcodes column widths (24 for options, 18 for commands), inlines category grouping, env annotations, inheritance, deprecation, and built-in flag handling, and is tightly coupled to `Root_Command` internals.

This specification redesigns the help system into a **single authoritative pipeline**:

```
Command IR (existing)  →  Builder  →  Help IR  →  Renderer  →  Plain text
                                          ↑
                                          └── Section customization (order, hide, override)
                                          └── Layout primitives (measure, wrap, pad, render def-list)
```

**Fixed architectural decisions** (from `existing/frameworks-analysis/prompt-part1-runtime-help.md` §"Architecture decisions"; not for re-litigation):

1. One authoritative runtime help pipeline.
2. Two-IR model: `Command IR → Help IR → renderer`.
3. Two-pass layout for definition lists (measure, then render). **No more hardcoded `24`/`18` column widths.**
4. Section-level customization is the customization surface — **no raw template strings**.
5. Width is a parameter (default 80). Terminal-width detection is out of scope.
6. Layout primitives live in a dedicated SPARK-friendly module.

**Out of scope (Part 2, deferred):**

- Terminal capability / color policy
- Auto terminal-width probing
- Man-page exporter rewiring
- Markdown exporter rewiring
- Command-IR JSON dumping
- Shell completion changes
- **Styling and colour for individual option fields** (e.g. ANSI bold on option names, dim on `[default: …]`). The §4.7 formatter configuration controls field *order* and *placement* only; visual styling is a Part 2 concern.

## 2. Affected Packages

### Replaced (rewritten in place)

| Unit | Disposition |
|---|---|
| `Aclida.CLI.Help` (`aclida-cli-help.{ads,adb}`) | Rewritten. The IR types live here (or in a new child `Aclida.CLI.Help.Model`). `Section_Kind` is replaced by an enriched enum. `Help_Template`, `Help_Config`, `Default_Template`, `Minimal_Template` are removed (superseded by the section-customization API on `Root_Command`). `Format_Argument`, `Format_Option_Or_Flag`, `Format_Flag`, `Get_Arity_Description` are extracted into the builder/layout helpers. `Extract_Sections` / `Extract_Section` are removed. `Generate_Help` overloads return a plain `String_Type` produced by the new pipeline (the intermediate `Help_Text` record was dropped). |
| `Aclida.CLI.Commands.Root_Command` (`aclida-cli-commands-root_command.{ads,adb}`) | `Generate_Help_Internal` is **deleted entirely**. `Generate_Help` overloads become thin wrappers that call the builder + renderer. `Handle_Help` (built-in `help` subcommand) routes through the same pipeline. New section-customization procedures are added to the public spec. The private `Root_Command` record gains fields for the customization state. |

### Added (new units)

| Unit | Purpose |
|---|---|
| `Aclida.CLI.Help.Layout` (`aclida-cli-help-layout.{ads,adb}`) | SPARK-mode layout primitives: `Measure_Definition_Width`, `Render_Definition_List`, `Word_Wrap`, `Pad_Right`. No allocation, predictable bounds. |
| `Aclida.CLI.Help.Builder` (`aclida-cli-help-builder.{ads,adb}`) | Pure transformation `Command IR → Help_Document`. Replaces all the inline assembly currently in `Generate_Help_Internal`. |
| `Aclida.CLI.Help.Renderer` (`aclida-cli-help-renderer.{ads,adb}`) | Default plain-text visitor over `Help_Document`. Width-parameterised. Delegates layout to `Help.Layout`. |

### Kept (unchanged in Part 1, downstream of IR)

| Unit | Why |
|---|---|
| ~~`Aclida.CLI.Help.Formatters` (`aclida-cli-help-formatters.{ads,adb}`)~~ | **Deleted (Track 2 A20).** Part 1 kept it as a frozen separate code path; the pre-release cleanup removed it because its by-value 12-31 MB IR temporaries overflowed an 8 MiB caller stack. The man(7) / Markdown exporters live in `aclida-doc` (ADR-0024/0025); terminal help is `Help.Renderer`. |
| `Aclida.CLI.Command`, `…Command.Options`, `…Arguments`, `…Environment`, `…Arity` | Read-only Command IR sources; the builder consumes them. |

### Tests

| Unit | Disposition |
|---|---|
| `aclida_help_tests.adb` | Slice 7 — update expectations only where two-pass layout improves alignment; semantic content (sections present, deprecation rendered, env annotation present, etc.) must match. |
| `aclida_root_command_tests.adb` | Slice 7 — same policy; in particular built-in `--help` / `help` subcommand outputs may change column widths but not section content. |

Naming follows `libs/cli/src/AGENTS.md`: flat directory, `aclida-cli-{module}[-{submodule}].{ads|adb}`.

## 3. Type Design

All types use `String_Type` from `String_Types` (anystrings) per ADR-0006 — never raw `String` for data, never `Ada.Strings.Unbounded` for IR storage. All vectors use `SPARK.Containers.Formal.Vectors`.

### 3.1 Section kind enum (in `Aclida.CLI.Help`)

Replaces the existing `Section_Kind`. The new enum maps directly to the 10 documented section types from `prompt-part1-runtime-help.md` §A:

```
type Section_Kind is
  (Section_Header,                --  app + version + authors (root only)
   Section_Usage,                 --  "Usage: path [OPTIONS] [COMMAND] <arg> [opt-arg] <variadic>..."
   Section_Description,           --  short or long description (long preferred)
   Section_Positional_Arguments,  --  table of positional args
   Section_Options,               --  table of own options/flags (with categories)
   Section_Inherited_Options,     --  table of inheritable options from ancestors
   Section_Subcommands,           --  table of subcommands grouped by category
   Section_Environment_Variables, --  env-name → option summary
   Section_Examples,              --  optional examples block (emitted only when present)
   Section_See_Also,              --  optional cross-reference block (emitted only when present)
   Section_Epilogue,              --  free-form text at bottom (root only)
   Section_Custom);               --  user-injected
```

**Note on cleanup:** `Section_Name` and `Section_Synopsis` from the legacy enum are removed (they were never produced by the runtime path and the Part 1 brief defines no replacement). `Section_Examples` and `Section_See_Also` are **retained** as optional sections — the builder emits them only when the command has examples or see-also entries to render, and the renderer skips them otherwise. Mandatory sections are limited to `Section_Header` (root only) and `Section_Usage`; every other kind, including `Section_Examples` and `Section_See_Also`, may be hidden via `Hide_Section` and is omitted from the document when empty.

### 3.2 Annotation enum and list

Annotations are the optional metadata that decorate definition entries (default values, deprecation, arity, env, allowed values). Modelling them as discriminated records (instead of pre-formatted strings) lets renderers reorder, suppress, or restyle them without re-parsing text.

```
type Annotation_Kind is
  (Annot_Default_Value,    --  [default: 8080]
   Annot_Arity,            --  (required, 1 or more values)
   Annot_Allowed_Values,   --  Allowed: foo|bar|baz
   Annot_Env,              --  [env: VAR, sensitive, empty value accepted]
   Annot_Deprecated);      --  (DEPRECATED: use --new-flag)

type Annotation (Kind : Annotation_Kind := Annot_Default_Value) is record
   case Kind is
      when Annot_Default_Value | Annot_Arity | Annot_Allowed_Values | Annot_Deprecated =>
         Text : String_Type;
      when Annot_Env =>
         Env_Name      : String_Type;
         Is_Sensitive  : Boolean;
         Allow_Empty   : Boolean;
   end case;
end record;

Max_Annotations_Per_Entry : constant := 8;

package Annotation_Vectors is new
  SPARK.Containers.Formal.Vectors (Positive, Annotation, "=" => …);

subtype Annotation_List is Annotation_Vectors.Vector;
```

### 3.3 Definition entry

```
type Definition_Entry is record
   Left_Column   : String_Type;        --  e.g. "-v, --[no-]verbose <VALUE>"
   Right_Column  : String_Type;        --  description (raw, unwrapped)
   Annotations   : Annotation_List;
   Is_Deprecated : Boolean;
   Is_Hidden     : Boolean;            --  filtered out by builder; carried for completeness
end record;

Max_Entries_Per_Section : constant := 32;     --  matches Aclida.CLI.Help capacity (libs/cli/src/aclida-cli-help.ads)

package Definition_Vectors is new
  SPARK.Containers.Formal.Vectors (Positive, Definition_Entry, "=" => …);

subtype Definition_List is Definition_Vectors.Vector;
```

### 3.4 Section content (free-text vs definition-list)

A section carries one of two content shapes. Use a discriminated record so the renderer dispatches on shape, not on `Section_Kind` heuristics.

```
type Section_Content_Kind is (Content_Free_Text, Content_Definition_List, Content_Group_List);

--  Group_List: definition lists grouped under a sub-header (used for category
--  grouping inside Options / Subcommands sections — FUNC-HELP-009).

type Section_Group is record
   Title            : String_Type;          --  e.g. "Package Commands:" or "" for uncategorized
   Description      : String_Type;          --  category description, FUNC-HELP-012
   Display_Priority : Integer := 0;         --  group-ordering hint, FUNC-HELP-009 (lower = earlier; default 0)
   Entries          : Definition_List;
end record;

--  Group ordering policy (FUNC-HELP-009): the builder sorts groups by the
--  composite key (Display_Priority ascending, Title ascending). Explicit
--  hints win; ties break alphabetically by category title; the uncategorised
--  group (Title = "") is placed first regardless of priority. There is no
--  separate Set_Group_Order procedure — the hint is set at category-
--  declaration time on Root_Command via the category-description API
--  (see §4.5).

Max_Groups_Per_Section : constant := 8;       --  matches Aclida.CLI.Help capacity

package Group_Vectors is new
  SPARK.Containers.Formal.Vectors (Positive, Section_Group, "=" => …);

subtype Group_List is Group_Vectors.Vector;

type Section_Content (Kind : Section_Content_Kind := Content_Free_Text) is record
   case Kind is
      when Content_Free_Text =>
         Text : String_Type;           --  preserved as-is; renderer wraps if Wrap_On_Render
         Wrap_On_Render : Boolean;     --  False = epilogue-style preservation
      when Content_Definition_List =>
         Entries : Definition_List;
      when Content_Group_List =>
         Groups  : Group_List;
   end case;
end record;
```

### 3.5 Help section

```
type Help_Section is record
   Kind        : Section_Kind;
   Title       : String_Type;          --  "" → renderer chooses the implicit title
   Description : String_Type;          --  optional pre-list explanatory text
   Visible     : Boolean;              --  Hide_Section flips this to False
   Content     : Section_Content;
end record;
```

### 3.6 Help document (root of the IR)

```
Max_Sections : constant := 16;

package Section_Vectors is new
  SPARK.Containers.Formal.Vectors (Positive, Help_Section, "=" => …);

subtype Section_Vector is Section_Vectors.Vector;

type Help_Document is record
   Sections : Section_Vector (Max_Sections);   --  ordered
   Width    : Positive;                        --  target rendering width
   App_Name : String_Type;                     --  carried for renderer convenience
end record;
```

> **Updated by W2-RL2 (Track 2 A22).** The record above is now the private
IR (`Help_Document_IR`, reachable only from `Aclida.CLI.Help`'s private part,
its child bodies and the internal test seam). The application-visible
`Help_Document` is a **small limited owning handle** over that heap IR;
`Help.Builder.Build_Help_Document` allocates it, `Help.Free` releases it.

The IR is **fully self-contained**: once a `Help_Document` is built, neither the renderer nor a section-renderer override needs to touch `Root_Command`, `Command_Registry`, or `Argument_Access`.

## 4. Interface Design

### 4.1 `Aclida.CLI.Help.Layout` — primitives

```
package Aclida.CLI.Help.Layout
  with SPARK_Mode is

   --  Maximum left-column width as a fraction of total Width, to bound
   --  pathological cases. Returns the smaller of the natural maximum and
   --  Width * 40 / 100.
   function Measure_Definition_Width
     (Entries : Definition_List;
      Width   : Positive)
      return Natural
   with Post => Measure_Definition_Width'Result <= Width;

   --  Two-pass renderer. Left column padded to Left_Width (or wraps to next
   --  line indented by Left_Width if it overflows). Right column word-wrapped
   --  to remaining space. Deprecation renders first in the right column,
   --  before the description, then remaining annotations render after it.
   function Render_Definition_List
     (Entries     : Definition_List;
      Left_Width  : Natural;
      Total_Width : Positive;
      Indent      : Natural := 2)
      return String_Type;

   --  Word-wrap with configurable indent, preserving explicit LF.
   function Word_Wrap
     (Text   : String_Type;
      Width  : Positive;
      Indent : Natural := 0)
      return String_Type;

   --  Right-pad to Width with spaces. Pre: Text length <= Width.
   function Pad_Right
     (Text  : String_Type;
      Width : Positive)
      return String_Type
   with Pre  => Length (Text) <= Width,
        Post => Length (Pad_Right'Result) = Width;

end Aclida.CLI.Help.Layout;
```

All four functions are pure, allocation-free where the host string library permits, and `SPARK_Mode => On`. They are the SPARK verification candidates called out in §4 of the brief.

### 4.2 `Aclida.CLI.Help.Builder` — Command IR → Help IR

```
procedure Build_Help_Document
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Aclida.CLI.Command.Command_Id;
   Path       : Aclida.CLI.Command.Command_Path;
   Use_Path   : Boolean;
   Width      : Positive := Default_Terminal_Width;
   Document   : in out Help_Document);
```

> **Updated by W2-RL2 (Track 2 A22).** The builder no longer returns a
`Help_Document` by value (it was 12-31 MB); it fills a caller-provided owning
handle, allocating the heap IR.  `Help.Free` releases the IR exactly once.

The builder enforces every behaviour currently in `Generate_Help_Internal`:

- **Header (root only)**: assembled from `Get_Version` + `Get_Authors`. Skipped when both empty.
- **Usage**: derived from `Path` (when `Use_Path` and `Path_Length > 0`) or command name; always appends `[OPTIONS]`; appends `[COMMAND]` when subcommands exist; for Direct/Hybrid mode commands appends explicit positional placeholders in registration order (for example `<input> <output> <format> [workers]`), adding `...` to variadic positional arguments.
- **Description**: prefers `Get_Long_Description`, falls back to `Get_Description`.
- **Positional Arguments**: emitted only for Direct/Hybrid mode commands. Uses the existing custom-arg storage plus `Args.Is_Argument` filtering, so positional registration continues through `Add_Option`; left column is the usage placeholder (`<name>`, `[name]`, `<name>...`, `[name]...`); right column = description; annotations carry arity, default, allowed values, env, deprecation.
- **Options**: own custom args (non-inherited) plus built-in help/version flags with conflict-resolved short names. Positional arguments are excluded from this section. In the default help order, `Positional_Arguments` precedes `Options`. Categories handled via `Content_Group_List` (sorted alphabetically; uncategorised group first with implicit title `Options:`). FUNC-HELP-009 + FUNC-HELP-012 — group descriptions carried in `Section_Group.Description`.
- **Inherited Options**: only when `Has_Show_Inherited_Options (Root) = True`; walks ancestors and keeps inheritable args; same grouping rules.
- **Subcommands**: from `Has_Subcommands` + iteration; `Is_Hidden` filtered; categories grouped (uncategorised under `Commands:`); deprecation annotation for deprecated commands.
- **Environment Variables**: emitted only when `Get_Env_Section_In_Help (Root) = True`; rows are `(env-name, option-name, modifiers)` derived via `Env.Resolve_Effective_Name` + `Env_Prefix`.
- **Epilogue (root only)**: `Get_Epilogue (Root)`; `Wrap_On_Render = False` (preserve formatting).

#### 4.2.1 Annotation emission for Options / Inherited_Options entries (Pass A — regression fix)

For every option/flag emitted into a `Section_Options` or `Section_Inherited_Options` `Definition_Entry`, the builder **must** populate the `Annotations` vector by calling the existing `Aclida.CLI.Arguments` accessors and appending one annotation per non-empty source. This is the regression fix mandated by Pass A: the current orchestrator (`Populate_Options_Section` in `aclida-cli-commands-root_command.adb`, lines 1107–1324) builds entries with **only** `Left_Column` / `Right_Column` / `Is_Hidden` / `Is_Deprecated` set and leaves `Annotations` empty, which collapses the rendered output to a bare two-column table — losing `(optional)`, `[default: …]`, `Allowed: …`, `[env: …]`, and `(DEPRECATED: …)` per-option metadata.

| Source accessor (on `Argument_Access`) | Emitted annotation | Render text (default formatter) | Driving requirement |
|---|---|---|---|
| `Args.Get_Arity (A)` ≠ default *or* `Args.Is_Required (A)` | `Annot_Arity` with `Text` = `"(required)"`, `"(optional)"`, `"(required, 1 or more values)"`, etc. | `(required)` / `(optional)` / `(required, N values)` | FUNC-HELP-005 |
| `Args.Has_Default_Value (A)` and `not Args.Is_Flag (A)` | `Annot_Default_Value` with `Text` = `Args.Get_Default_Value (A)` | `[default: <value>]` | FUNC-HELP-007 |
| `Args.Has_Allowed_Values (A)` | `Annot_Allowed_Values` with `Text` = comma- or `[N .. M]`-formatted accessor output | `Allowed: a\|b\|c` or `Allowed: [0 .. 65535]` | FUNC-HELP-006 |
| `Env.Has_Effective_Name (A, Root)` | `Annot_Env` with `Env_Name`, `Is_Sensitive`, `Allow_Empty` | `[env: VAR]`, `[env: VAR, sensitive]`, `[env: VAR, empty value accepted]`, `[env: VAR, sensitive, empty value accepted]` | FUNC-SHELL-002-E |
| `Args.Is_Deprecated (A)` | `Annot_Deprecated` with `Text` = `Args.Get_Deprecation_Message (A)` (or empty) | `(DEPRECATED: <message>)` or `(DEPRECATED)` | FUNC-HELP-008 |

The append order in the vector **must** be exactly the row order above so the default renderer (§4.3) can separate the deprecation annotation from the remaining annotations, render the deprecation text first at the beginning of the right column before the description, and then render the remaining annotation sequence `(arity)  [default: …]  Allowed: …  [env: …)` after the description.

Pass A also requires two non-annotation builder fixes:

1. **Usage prefix.** `Build_Section (Section_Usage, …)` currently computes `Prefix : constant String := "Usage: " & Path_Str` (`aclida-cli-help-builder.adb:136`). When `Path_Length (Path) = 0` (root with `Use_Path = False`) `Path_Str` is empty and the rendered line collapses to `"Usage:  [OPTIONS]"`. The builder **must** prepend `Root.Get_Name (Root_Cmd)` whenever `Path_Str'Length = 0`, producing `"Usage: <program> [OPTIONS]"`. Non-root and `Use_Path = True` paths are unchanged.
2. **Authors block.** `Build_Section (Section_Header, …)` currently emits a multi-line indented list (`aclida-cli-help-builder.adb:93–123`):
   ```
   <name> <version>
   Authors:
     A
     B
   ```
   The builder **must** instead emit a single line `Authors: A, B, C` joining authors with `", "`. Empty author list → no Authors line at all.

These three changes (annotation population + Usage prefix + single-line Authors) restore the pre-redesign `options_demo --help` output verbatim.

#### 4.2.2 Orchestrator simplification

Once §4.2.1 is implemented, the post-hoc `Populate_Options_Section` procedure in `aclida-cli-commands-root_command.adb` (declared at line 1107, body at 1109–1324, callers at lines 1348, 1363, 1379) becomes a structural accident: the builder already produces a fully-populated `Section_Options`. The orchestrator MUST be **deleted** in Pass A and the three `Generate_Help` overloads MUST become unconditional `Builder → Renderer` wrappers per §4.6, eliminating the "builder emits placeholder, orchestrator patches" anti-pattern that caused this regression. The empty-`Group_List` placeholder (`Empty_Groups` helper at `aclida-cli-help-builder.adb:30–40`, used at line 201) is replaced by a fully-populated `Group_List` built from `Custom_Args` directly inside `Build_Section (Section_Options, …)`.

The builder is the **only** place that touches `Argument_Access`, `Command_Registry`, or `Root_Command` private state. Once it returns, the rest of the pipeline operates on the `Help_Document` value alone.

### 4.3 `Aclida.CLI.Help.Renderer` — IR → text

```
function Render
  (Doc        : Help_Document;
   Root       : Root_Command_Access := null)  --  for section-renderer overrides; null = no overrides
   return String_Type;
```

Section dispatch table (renderer behaviour per `Section_Kind`):

| Kind | Title (if section.Title="") | Content layout |
|---|---|---|
| `Header` | none | free-text, no wrap |
| `Usage` | none | free-text, wrap at `Width` |
| `Description` | none | free-text, wrapped |
| `Positional_Arguments` | `Arguments:` | def-list via `Render_Definition_List` |
| `Options` | `Options:` | group-list; per-group title + description + def-list (rules below) |
| `Inherited_Options` | `Inherited Options:` | group-list (same rules as Options) |
| `Subcommands` | `Commands:` | group-list |
| `Environment_Variables` | `Environment:` | def-list |
| `Epilogue` | none | free-text, **no wrap** |
| `Custom` | `section.Title` | as supplied |

Hidden sections are skipped. Deprecated entries keep their deprecation annotation in the IR, but default rendering places the deprecation text at the beginning of the right column immediately before the description.

#### 4.3.1 Group rendering rules (Pass A — regression fix)

For `Content_Group_List` content, the renderer **must** emit each group in the following exact sequence (this corrects the current `aclida-cli-help-renderer.adb:82–119` behaviour, which omits the blank-line separators and produces a wall of text when groups carry descriptions):

1. If `Group.Title` is non-empty: emit `"  " & Group.Title & LF` (2-space indent under the section heading).
2. If `Group.Description` is non-empty: emit `Word_Wrap (Group.Description, Width, Indent => 2) & LF`.
3. If both step 1 and step 2 emitted text: emit a single blank line (`LF`).
4. If `Group.Entries` is non-empty: emit `Render_Definition_List (Group.Entries, LW, Width, Indent => 2)` where `LW = Measure_Definition_Width (Group.Entries, Width)`. The left-column padding `LW` is computed **per group**, not per section, so heterogeneous categories do not force unrelated entries into the same column.
5. If this is not the last group in the section: emit a single blank line (`LF`) before the next group.

The **uncategorised** group (`Group.Title = ""`) skips step 1 and step 3; its entries appear directly under the section heading at the standard 2-space indent. The builder ensures the uncategorised group is the first group in the vector (§3.4), so the inter-group blank line from step 5 separates it from the following categorised group.

Definition-entry annotations (populated by §4.2.1) are joined by **two spaces**. For default help output, deprecated text remains in the **right column** but is rendered at the beginning of that column before the description; the remaining annotations then follow the description in canonical order `(arity)  [default: …]  Allowed: …  [env: …]`. When the joined annotation run does not fit on the same wrapped line as the description, `Render_Definition_List` continues onto a fresh line indented to `Left_Width` (matching the pre-redesign behaviour).

The default formatter described above is the implementation of §4.7's `Default_Options_Format_Config`. When `Get_Options_Format_Config (Root)` returns a user-supplied configuration, the renderer dispatches to a custom assembly path that consumes the configuration; see §4.7.

### 4.4 Section-level customisation API (on `Root_Command`)

Per fixed decision §4: customisation is at section granularity, never as raw whole-help templates.

```
type Section_Order_Array is array (Positive range <>) of Section_Kind;

procedure Set_Section_Order
  (Root  : Root_Command_Access;
   Order : Section_Order_Array)
with Pre => No_Duplicates (Order)
            and then Covers_Active_Sections (Root, Order);

procedure Hide_Section
  (Root : Root_Command_Access;
   Kind : Section_Kind)
with Pre => Kind /= Section_Usage
            and then (Kind /= Section_Header or else not Is_Root (Root));

procedure Show_Section
  (Root : Root_Command_Access;
   Kind : Section_Kind);

type Section_Renderer_Func is access function
  (Section : Help_Section;
   Width   : Positive)
   return String_Type;

procedure Set_Section_Renderer
  (Root     : Root_Command_Access;
   Kind     : Section_Kind;
   Renderer : Section_Renderer_Func);

procedure Clear_Section_Renderer
  (Root : Root_Command_Access;
   Kind : Section_Kind);
```

The `Root_Command` private state grows by:

```
Section_Order_Override   : Section_Order_Holder;       --  Optional
Hidden_Sections          : Section_Kind_Set;           --  packed array of Boolean
Section_Renderers        : Section_Renderer_Map;       --  Section_Kind → access
```

`Section_Kind_Set` is a `array (Section_Kind) of Boolean`. `Section_Renderer_Map` is a small fixed-size array indexed by `Section_Kind` of `Section_Renderer_Func` (null = use default). No dynamic allocation.

**Validation rules (`Set_Section_Order` precondition).** The order array MUST:

1. contain no duplicate `Section_Kind` values (`No_Duplicates (Order)`);
2. contain every `Section_Kind` value that is currently active for the command — i.e. every kind that is not currently hidden via `Hide_Section` (`Covers_Active_Sections (Root, Order)`).

Hidden sections are exempt from rule (2): hiding a section both removes it from rendering and removes it from the required-coverage set. Mandatory sections (`Section_Usage` always, and `Section_Header` for the root command) **cannot be hidden** — `Hide_Section` carries a precondition rejecting those kinds. Together these contracts make it impossible to construct a `Help_Document` whose section ordering is ambiguous or omits a mandatory section. They strengthen the Silver-level proofs in §9.

### 4.5 Category-level group-ordering hint

To support FUNC-HELP-009 ordering with overrides (per §3.4), `Root_Command` exposes an optional `Display_Priority` value alongside the existing category-description API:

```
procedure Set_Command_Category_Display_Priority
  (Root     : Root_Command_Access;
   Category : String_Type;
   Priority : Integer);

procedure Set_Option_Category_Display_Priority
  (Root     : Root_Command_Access;
   Category : String_Type;
   Priority : Integer);

function Get_Command_Category_Display_Priority
  (Root : Root_Command_Access; Category : String_Type) return Integer;
--  Returns 0 when the category has no explicit priority.

function Get_Option_Category_Display_Priority
  (Root : Root_Command_Access; Category : String_Type) return Integer;
```

Implementation note: the existing `Category_Description_Maps` map values are extended (or paralleled by a sibling map) to carry `(Description, Display_Priority)`. No new container types beyond what is already in the package. The builder reads these accessors when populating `Section_Group.Display_Priority` and sorts as defined in §3.4.

### 4.6 `Generate_Help` overloads after rewrite

```
Default_Terminal_Width : constant := 80;

function Generate_Help
  (Root_Cmd : Root_Command_Access;
   Width    : Positive := Default_Terminal_Width)
   return String_Type;

function Generate_Help
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Cmd.Command_Id;
   Width      : Positive := Default_Terminal_Width)
   return String_Type;

function Generate_Help
  (Root_Cmd   : Root_Command_Access;
   Command_Id : Cmd.Command_Id;
   Path       : Cmd.Command_Path;
   Width      : Positive := Default_Terminal_Width)
   return String_Type;
```

Each overload is a **thin** wrapper:

```
return Help.Renderer.Render
         (Doc  => Help.Builder.Build_Help_Document
                    (Root_Cmd, Command_Id, Path, Use_Path, Width => Width),
          Root => Root_Cmd);
```

`Generate_Help_Internal` is removed. `Handle_Help` (built-in `help` subcommand handler) calls the same path. The `Width` parameter is **public** on every overload (default `Default_Terminal_Width = 80`) — adding the parameter as a defaulted optional minimises churn for existing callers while unlocking deterministic test output. **Automatic terminal-width detection** (probing `isatty`, reading `COLUMNS`, querying `TIOCGWINSZ`, etc.) is **out of scope for Part 1** — see §4 "Out of scope" and §11 "Follow-ups".

### 4.7 Options formatter configuration (Pass B — configurable per-option fields)

Pass B introduces a **typed, declarative configuration** for the order and placement of fields *inside* a single Options / Inherited_Options entry. It does **not** introduce per-entry callbacks (rejected per user choice), it does **not** introduce template strings (rejected per fixed decision §1·4), and it does **not** override the per-section renderer machinery from §4.4 — `Set_Section_Renderer (Section_Options, …)` remains the escape hatch for users who need to throw the whole layout away.

The default value reproduces the pre-redesign output verbatim (driven by §4.2.1 + §4.3.1); users override individual fields' placement to obtain alternative layouts such as the git-style group mockup cited in §17.

#### 4.7.1 Field-identity enum

```
type Option_Field is
  (Field_Short_Flag,        --  "-v"
   Field_Long_Flag,         --  "--verbose"
   Field_Value_Placeholder, --  "<VALUE>"  (omitted for flags)
   Field_Description,       --  Right_Column raw text
   Field_Arity,             --  Annot_Arity rendered
   Field_Default,           --  Annot_Default_Value rendered
   Field_Allowed,           --  Annot_Allowed_Values rendered
   Field_Env,               --  Annot_Env rendered
   Field_Deprecated);       --  Annot_Deprecated rendered
```

`Field_Short_Flag` / `Field_Long_Flag` / `Field_Value_Placeholder` together compose what §3.3 calls the `Left_Column`; the remaining fields source from `Right_Column` and the `Annotations` vector.

#### 4.7.2 Field placement enum

```
type Field_Placement is
  (Placement_Left,          --  same line, left column
   Placement_Right,         --  same line, right column
   Placement_New_Line);     --  next line, indented to Left_Width

type Option_Field_Spec is record
   Field      : Option_Field;
   Placement  : Field_Placement;
   Separator  : String_Type;     --  emitted before the field; default = single space
end record;
```

`Placement_Left` is only meaningful for `Field_Short_Flag`, `Field_Long_Flag`, `Field_Value_Placeholder`. The other six fields accept `Placement_Right` or `Placement_New_Line` only; the `Set_Options_Format_Config` precondition (§4.7.4) enforces this.

#### 4.7.3 Configuration record and accessors

```
Max_Option_Field_Specs : constant := 16;

type Option_Field_Spec_Array is array (1 .. Max_Option_Field_Specs) of Option_Field_Spec;

type Options_Format_Config is record
   Length : Natural := 0;                --  number of valid Fields
   Fields : Option_Field_Spec_Array;
end record;

function Default_Options_Format_Config return Options_Format_Config;
--  Reproduces the default runtime layout: short, long (with placeholder for non-flags) on
--  the left; deprecated text first in the right column, then description, then arity + default
--  + allowed + env. Deprecation stays in the right column; it does not move into the left column.

procedure Set_Options_Format_Config
  (Root   : Root_Command_Access;
   Config : Options_Format_Config)
with Pre  => Is_Valid_Options_Format_Config (Config),
     Post => Get_Options_Format_Config (Root) = Config;

function Get_Options_Format_Config
  (Root : Root_Command_Access) return Options_Format_Config;
--  Returns the active config; if none has been set, returns
--  Default_Options_Format_Config.

function Is_Valid_Options_Format_Config
  (Config : Options_Format_Config) return Boolean;
--  Validation predicate (see §4.7.4).
```

`Options_Format_Config` is stored in the `Root_Command` private state alongside the other section-customisation fields (§4.4). One configuration applies to both `Section_Options` and `Section_Inherited_Options`.

#### 4.7.4 Validation rules (`Is_Valid_Options_Format_Config`)

A configuration is valid iff **all** of the following hold:

1. **Length bound.** `Config.Length` ∈ `0 .. Max_Option_Field_Specs`. (Length = 0 is treated as "use default".)
2. **At least one identifier on the left.** At least one entry with `Placement = Placement_Left` whose `Field` is `Field_Short_Flag` or `Field_Long_Flag`. (Without this an option has no visible name.)
3. **`Field_Description` placement.** At most one entry with `Field = Field_Description`. Its placement, if present, must be `Placement_Right` or `Placement_New_Line`.
4. **No duplicate fields.** Each `Option_Field` value appears in `Config.Fields (1 .. Length)` at most once.
5. **Left-column field whitelist.** Only `Field_Short_Flag`, `Field_Long_Flag`, `Field_Value_Placeholder` may use `Placement_Left`. Annotation fields and `Field_Description` must not.

Rules (1)–(5) are expressible as quantified expressions over `Config.Fields (1 .. Config.Length)` and form the body of the public `Is_Valid_Options_Format_Config` predicate function. `Set_Options_Format_Config`'s `Pre` references this predicate so the contract surfaces in SPARK proofs and in runtime assertions when `pragma Assertion_Policy (Pre => Check)` is active.

#### 4.7.5 Renderer integration

The default Options renderer (§4.3.1) is conceptually equivalent to invoking the formatter loop with `Default_Options_Format_Config`. The implementation may keep the §4.3.1 fast path for the default case; what matters for §4.7 is that **any** `Set_Options_Format_Config` call produces output consistent with iterating `Config.Fields (1 .. Length)` and emitting each field's text at its declared placement, separated by `Spec.Separator`. Per-field word-wrap, left-column overflow handling, and group-level rules (§4.3.1) apply unchanged.

Styling and colour for individual fields are **not** part of `Option_Field_Spec` and are explicitly out of scope (§1).

## 5. SPARK Strategy

Per ADR-0003 (SPARK Gold target for core) and the brief §C+§"Constraints":

| Unit | SPARK_Mode | Rationale |
|---|---|---|
| `Aclida.CLI.Help.Layout` | **On** for spec and body | Pure, no allocation, bounded loops. Primary verification target. Postconditions stated for `Pad_Right` (length) and `Measure_Definition_Width` (`<= Width`). `Word_Wrap` and `Render_Definition_List` use bounded `String_Type` operations only; if anystrings allocation prevents Gold, downgrade to Silver and document. |
| `Aclida.CLI.Help` (IR types + helpers) | **On** | Records and formal vectors only; no I/O. |
| `Aclida.CLI.Help.Renderer` | **On** for the default visitor; **Off** around the section-renderer access-to-function callback dispatch | Indirect calls fall outside SPARK; isolate them in a helper procedure `Apply_Override` annotated `SPARK_Mode => Off`. |
| `Aclida.CLI.Help.Builder` | **On** | Reads `Root_Command` accessor functions only; no exceptions; uses Result/Optional patterns where input invalid. |
| `Aclida.CLI.Commands.Root_Command` (new section-customization procedures) | unchanged from current setting | The customization procedures are simple field updates; SPARK status follows the rest of the package. |

**Gold-target effort budget (from brief §"Acceptance focus"):** Layout primitives must achieve at least Silver in Slice 1 with a clear path to Gold once `String_Type` SPARK ergonomics permit. Renderer and Builder target Bronze/Silver; Gold is non-goal for them in Part 1.

**Forbidden constructs in new code:**

- `Ada.Strings.Unbounded` for IR storage (use `String_Type`).
- Exceptions for control flow (use `Aclida.Results` if a fallible builder step is introduced — none currently planned).
- Standard `Ada.Containers.*` containers.

## 6. Dependencies

### Internal `with` graph

```
Aclida.CLI.Help.Layout         depends on:  String_Types
Aclida.CLI.Help                depends on:  String_Types, SPARK.Containers.Formal.Vectors,
                                            Aclida.CLI.Help.Layout (only types, optional)
Aclida.CLI.Help.Builder        depends on:  Aclida.CLI.Help, Aclida.CLI.Command, Aclida.CLI.Command.Options,
                                            Aclida.CLI.Arguments, Aclida.CLI.Arity, Aclida.CLI.Environment,
                                            Aclida.CLI.Commands.Root_Command (limited spec view)
Aclida.CLI.Help.Renderer       depends on:  Aclida.CLI.Help, Aclida.CLI.Help.Layout,
                                            (Aclida.CLI.Commands.Root_Command optional, only for overrides)
Aclida.CLI.Commands.Root_Command depends on: Aclida.CLI.Help, Aclida.CLI.Help.Builder, Aclida.CLI.Help.Renderer
```

> Historical (`Help.Formatters`, deleted A20) is omitted: the unit no longer
exists in the tree.

**No new external dependencies.** anystrings, SPARK.Containers.Formal, gnatprove, sparklib are already in `alire.toml`. `Ada.Strings.Unbounded` no longer appears on the help path (the legacy `Help.Formatters` that used it was deleted by A20).

### Circular-dependency note

`Help.Builder` reads `Root_Command_Access` via package spec only. `Root_Command` calls `Help.Builder` and `Help.Renderer`. The cycle is broken because the access type `Root_Command_Access` is declared in `Aclida.CLI.Commands.Root_Command`'s public spec and `Help.Builder` only `with`s that spec — no circularity at the unit level.

## 7. Error Handling

Per `ada-conventions` skill and ADR-0010 (functional Result types): library code must not raise exceptions for control flow.

The new pipeline has **no fallible operations** at runtime once preconditions are met:

- `Build_Help_Document` precondition `Natural (Command_Id) <= Command_Count` mirrors the existing API; no Result needed.
- `Render` is total over a well-formed `Help_Document`.
- Layout primitives use SPARK preconditions (e.g. `Pad_Right` Pre `Length (Text) <= Width`); violations are caller bugs, not runtime errors.

Section-renderer callbacks (`Section_Renderer_Func`) are user-supplied and may misbehave; the renderer treats `null` returned strings as empty and otherwise trusts the caller. We **do not** wrap user callbacks in exception handlers — consistent with project policy — and document the contract explicitly.

The legacy `Help_Text` record (with `Length` and `Format` fields) was **dropped** in Part 1 in favour of a plain `String_Type` return — aligning the entire help pipeline with ADR-0006 immediately rather than carrying a legacy `String` boundary (the retired types were fully deleted by A20). Callers that need length use `String_Types.Length`.

## 8. Risks and Open Questions

### Risks

| # | Risk | Mitigation |
|---|---|---|
| R1 | **Legacy `Help_Format` enum / `Help.Formatters` divergence.** (Part 1 risk.) | **Resolved by deletion (A20).** The legacy enum and `Help.Formatters` no longer exist; the runtime pipeline is the only help surface. |
| R2 | **SPARK Gold on `Word_Wrap` / `Render_Definition_List`** depends on `String_Type` proof support; loops over `Length (Text)` may need explicit invariants. | Slice 1 acceptance is Silver; Gold is best-effort. Document any unproved checks in `gnatprove` review and track them on the `gnatprove` skill backlog. |
| R3 | **Snapshot-test churn** (`aclida_help_tests.adb`, `aclida_root_command_tests.adb`). Two-pass alignment will change column widths versus the hardcoded 24/18. | Slice 7 explicitly allows expectation updates; reviewers verify only that semantic content (section presence, deprecation, env annotation, category grouping, inherited-options behaviour) is preserved. |
| R4 | **`Section_Renderer_Func` access-to-function** is incompatible with SPARK_Mode. | Isolate dispatch to a single `SPARK_Mode => Off` helper; the rest of `Renderer` stays in SPARK. |
| R5 | **`FUNC-HELP-004` (custom template support) semantics changes** — from "raw template strings" to "section-level customization". This is a requirement-content change, not a tech-spec choice. | **Resolved** in approval round: STATEMENT replacement text is in §11 and must be applied to `docs/requirements/02-functional.sdoc` as a follow-up. Pre-release, no superseded-requirement bookkeeping needed. |
| R6 | **Part 2 timing**: `Help.Formatters` produced stale output (legacy renderer) while the runtime path uses the new IR. | **Resolved by deletion (A20).** Exporter work now lives in `aclida-doc` (ADR-0024/0025). |

### Resolved Open Questions

All seven open questions raised during draft review have been resolved. Each entry below records the resolution and points to the section(s) of this document where the design was updated. No question remains pending; this section is preserved as a decision log.

1. **FUNC-HELP-004 wording update — RESOLVED (option a).** The requirement STATEMENT will be rewritten to describe the section-level customization surface; the exact replacement text is given in §11. Pre-release, no superseded-requirement bookkeeping needed. Updated in: §1 (architectural decision §4 already mandates section-level customization), §4.4 (customization API), §11.1 (replacement STATEMENT), §15 (traceability row).
2. **`Section_Examples` and `Section_See_Also` — RESOLVED (keep both).** Both kinds remain in `Section_Kind` as **optional** sections. The builder emits them only when the command actually has examples or see-also entries; the renderer skips them when empty; users may hide them via `Hide_Section`. Mandatory sections are limited to `Section_Header` (root) and `Section_Usage`. Updated in: §3.1 (enum), §4.4 (validation rules), §11.2 F3.
3. **`pragma Obsolescent` on `Help.Formatters` — RESOLVED (no).** The library is pre-release; deprecation pragmas are unnecessary. A doc comment in the `Help.Formatters` package header states the Part 2 rewiring intent. Updated in: §2 (Formatters disposition row).
4. **`Help_Text` return type — RESOLVED (switch to `String_Type` now).** Aligns the runtime help pipeline with ADR-0006 immediately. Callers that need length use `String_Types.Length`. If anystrings does not yet provide a `Text_IO` bridge for `String_Type`, that is tracked as a non-blocking follow-up (§11). Updated in: §3 intro, §4.6 (signatures), §7 (Error Handling), §11.2 F2.
5. **Group ordering — RESOLVED (alphabetical default with per-group `Display_Priority` hint).** `Section_Group` gains an `Display_Priority : Integer := 0` field; the builder sorts groups by `(Display_Priority, Title)` ascending; the uncategorised group is placed first. The hint is set at category-declaration time on `Root_Command` (`Set_Command_Category_Display_Priority` / `Set_Option_Category_Display_Priority`); there is **no** `Set_Group_Order` procedure. Updated in: §3.4 (record + ordering rule), §4.5 (new accessors), §15 (FUNC-HELP-009 row).
6. **`Width` parameter — RESOLVED (expose now as defaulted parameter; auto-detection deferred).** Every `Generate_Help` overload takes `Width : Positive := Default_Terminal_Width` (= 80). The renderer continues to **require** a width (two-pass layout depends on it); only **automatic terminal-width detection** is deferred. Part 2 owns: `isatty` probing, `COLUMNS` env-var, `TIOCGWINSZ`, dynamic width policy. Updated in: §1 (Out of scope list), §4.6 (signatures + Width prose), §11.3 (Part 2 scope).
7. **`Section_Order_Array` validation — RESOLVED (strict, via SPARK preconditions).** `Set_Section_Order` requires (1) no duplicates, and (2) the array covers every active (non-hidden) section kind. `Hide_Section` rejects mandatory kinds — `Section_Usage` always, `Section_Header` for the root command — via precondition. Hidden sections are exempt from the coverage rule. Updated in: §4.4 (Pre/Post contracts + validation rules prose), §5 (SPARK strategy — preconditions strengthen Silver-level proof).

## 9. Framework Survey

Survey of the five reference frameworks in `existing/frameworks/` for help-IR and definition-list patterns. Findings inform — but do not dictate — the Ada design.

### 9.1 Click (Python)

- **Source:** `existing/frameworks/click/src/click/formatting.py`, `core.py`, `exceptions.py`.
- **Model:** `HelpFormatter` is an imperative builder with `write_usage`, `write_dl(rows)`, `write_text`, `section(name)` context managers. Internally builds a list of `(left, right)` tuples.
- **Layout:** `measure_table(rows)` computes column widths up-front (true two-pass). `wrap_text(text, width, initial_indent, subsequent_indent)` handles word-wrap with paragraph preservation.
- **Customisation:** No raw template strings. Subclass `HelpFormatter` or override `Command.format_help_*` methods.
- **Takeaway for Aclida:** Click validates the **two-pass measure-then-render** pattern (matches fixed decision §3). Click's separation of `write_dl` from `wrap_text` mirrors our `Render_Definition_List` / `Word_Wrap` split in `Help.Layout`. Click does **not** use a typed IR — it goes straight from command → formatter — which is exactly the coupling we are removing.

### 9.2 Clap (Rust)

- **Source:** `existing/frameworks/clap/clap_builder/src/output/{help.rs,help_template.rs,fmt.rs,usage.rs}`.
- **Model:** Two paths, `AutoHelp` (default) and `HelpTemplate` (when user supplies a template string). Both write into a `StyledStr` (a sequence of styled spans — Clap's *styled text IR*).
- **Layout:** `clap_builder/src/output/textwrap/` provides word-wrap. Column widths computed by `display_width` over arg names (two-pass).
- **Customisation:** Clap **does** support raw template strings (`{usage}`, `{options}`, …). The Aclida brief (§4) explicitly **rejects** this approach in favour of section-level customization — closer to Picocli's model. Clap also offers `Command::override_help` (whole-help replacement), which we do **not** mirror.
- **Takeaway for Aclida:** `StyledStr` is a useful precedent for a future Part 2 styled IR but is too rich for Part 1 (we render plain text). Clap confirms that **separating styled-output sequencing from semantic structure** keeps renderers testable. The template-string mode is the anti-pattern we are explicitly avoiding.

### 9.3 Cobra (Go)

- **Source:** `existing/frameworks/cobra/command.go`.
- **Model:** **Template-string-driven.** `SetHelpTemplate(string)`, `SetUsageTemplate(string)` accept Go `text/template` strings. `defaultHelpFunc` calls `Tmpl(...)`. There is **no typed help IR**.
- **Layout:** No two-pass measurement; templates rely on `printf`-style `%-24s` formatting (the same hardcoded-width anti-pattern Aclida is removing).
- **Customisation:** Whole-template replacement, plus `SetHelpFunc` / `SetUsageFunc` for full overrides.
- **Takeaway for Aclida:** Cobra is a **negative reference** for Part 1. Its template approach is the model we are leaving behind. The one positive lesson is `SetHelpFunc` granularity — but the Aclida brief picks Picocli's section-level approach instead, which is finer-grained than `SetHelpFunc` and coarser than templates.

### 9.4 Picocli (Java)

- **Source:** `existing/frameworks/picocli/src/main/java/picocli/CommandLine.java` (search `IHelpFactory`, `class Help`, `IOptionRenderer`, `IParameterRenderer`).
- **Model:** **Closest match to the Aclida design.** `CommandLine.Help` is a typed object with named "section keys" (`SECTION_KEY_HEADER`, `SECTION_KEY_OPTION_LIST`, `SECTION_KEY_COMMAND_LIST`, …), a `Map<String, IHelpSectionRenderer>` of section-renderer overrides, and a `setHelpSectionMap` for reordering. Default renderers are `IOptionRenderer`, `IParameterRenderer`, `Layout`, `TextTable`.
- **Layout:** `TextTable` does explicit column-width measurement and word-wrap; it is the prior art for our `Render_Definition_List`.
- **Customisation:** `IHelpFactory` for whole-`Help` replacement (rare), `setHelpSectionRenderer(key, renderer)` for per-section override (common). **No template strings.**
- **Takeaway for Aclida:** Picocli is the **direct inspiration** cited in the Part 1 brief §E. Our `Section_Kind` enum plays the role of Picocli's section-key strings (typed instead of stringly), `Set_Section_Renderer` mirrors `setHelpSectionRenderer`, and `Set_Section_Order` mirrors Picocli's section-key list. Picocli's `TextTable` validates the two-pass approach in `Help.Layout`.

### 9.5 optparse-applicative (Haskell)

- **Source:** `existing/frameworks/optparse-applicative/src/Options/Applicative/Help/{Core.hs,Chunk.hs,Pretty.hs,Types.hs}`.
- **Model:** Builds a `Doc` (from `prettyprinter`) — a **declarative document IR** with combinators (`<>`, `</>`, `nest`, `indent`, `vsep`, `groupOrNestLine`). The `renderHelp` function lays the `Doc` out at a target width using Wadler-Leijen pretty-printing.
- **Layout:** Width-aware layout decisions are deferred to the pretty-printer; the program builds an abstract document, not a concrete string.
- **Customisation:** Compose `Doc`s with applicative/monoid operations. No section overrides; the user reconstructs the help via combinators.
- **Takeaway for Aclida:** optparse-applicative validates the **typed-IR-then-render** split that the Aclida brief mandates. Its declarative `Doc` is more expressive than we need for Part 1 but is a precedent for a richer Part 2 IR if styled output / multi-format export demands it. The `groupOrNestLine` combinator (group on one line if it fits, else break and nest) is a useful pattern for the "long left column → wrap to next line indented" overflow rule in `Render_Definition_List`.

### 9.6 Cross-framework synthesis

| Concern | Approach chosen for Aclida | Closest precedent |
|---|---|---|
| Typed help IR vs. format-strings | **Typed IR (`Help_Document`)** | Picocli's `Help` + section-key map; optparse-applicative's `Doc` |
| Two-pass column layout | **`Measure_Definition_Width` + `Render_Definition_List`** | Click's `measure_table` + `write_dl`; Picocli's `TextTable` |
| Customisation surface | **Section-kind overrides only, no templates** | Picocli's `setHelpSectionRenderer` |
| Width handling | **Parameter, default 80, no terminal probing** | Click's `FORCED_WIDTH` (test-only), Clap's `Command::term_width` (deferred to Part 2) |
| Free-text vs. tabular content | **Discriminated `Section_Content`** | Picocli's separate `IHelpSectionRenderer` types per section kind |
| Annotation modelling | **Discriminated `Annotation` records** | Click's tuple `(left, right)` pre-formatted (we go richer to allow restyling) |

## 10. Implementation Slices (verbatim from `08_help_pipeline_redesign_execution_breakdown.md`)

The execution breakdown document is authoritative for slice ordering. Reproduced here for traceability:

1. **Slice 1 — Layout primitives** (`Aclida.CLI.Help.Layout`).
2. **Slice 2 — Help IR types** (`Help_Document`, `Help_Section`, `Definition_Entry`, `Annotation`, …).
3. **Slice 3 — Builder** (`Build_Help_Document`).
4. **Slice 4 — Default plain-text renderer** (`Render`).
5. **Slice 5 — Integrate with `Root_Command`**: delete `Generate_Help_Internal`; `Generate_Help` overloads + `Handle_Help` go through builder + renderer.
6. **Slice 6 — Section customization API** (`Set_Section_Order`, `Hide_Section`, `Show_Section`, `Set_Section_Renderer`, `Clear_Section_Renderer`).
7. **Slice 7 — Test consolidation** and expectation updates.

## 11. Requirement Updates and Follow-ups

This section records (a) the verbatim replacement STATEMENT for FUNC-HELP-004 to be applied to `docs/requirements/02-functional.sdoc`, and (b) the human-only follow-up tasks needed before / during Phase 3.

### 11.1 FUNC-HELP-004 — replacement STATEMENT (verbatim)

The current FUNC-HELP-004 STATEMENT (which describes raw template-string support) MUST be replaced by the following text, preserving the existing UID, RATIONALE, and traceability metadata:

> Developers SHALL be able to customize the structure of help output by:
>
> - reordering the predefined sections,
> - hiding individual sections,
> - overriding the rendering of any single section with a custom renderer.
>
> Raw whole-help template strings SHALL NOT be exposed as the customization surface.

This document does **not** modify `docs/requirements/02-functional.sdoc`; the user applies the change manually (see §11.2 follow-up F1).

### 11.2 Follow-up tasks (human-owned)

| # | Task | Owner | Blocking for Phase 3? |
|---|------|-------|---|
| F1 | Apply the §11.1 replacement STATEMENT to `docs/requirements/02-functional.sdoc` FUNC-HELP-004. Preserve UID, RATIONALE, and existing relations. | Requirements maintainer | No — Phase 3 may proceed; F1 must land before requirement traceability re-check at end of Phase 3. |
| F2 | Verify `anystrings` provides an `Ada.Text_IO` bridge for `String_Type` (e.g. `Put_Line (S : String_Type)`). If absent, file an upstream issue against the `anystrings` crate. The new pipeline returns `String_Type`, so callers performing terminal output need a non-`String` bridge. | CLI lib maintainer | No — `Help_Text → String_Type` design holds regardless; only the *call site* in user code is affected. |
| F3 | Re-read `existing/frameworks-analysis/prompt-part1-runtime-help.md` and `existing/frameworks-analysis/08_help_pipeline_redesign_execution_breakdown.md` for any contradiction with the resolutions above. Expected: none — the resolutions are derived from the same source. Confirmed potential touch-points: the brief's §A list of section kinds (does it mention Examples/See-Also?) and any wording about "removing" sections. **Do not modify `existing/`**; surface contradictions in a follow-up tech-spec amendment if found. | CLI lib maintainer | No. |
| F4 | Confirm `existing/frameworks-analysis/roadmap.json` `doc_refs` for `HELP-PIPELINE-REDESIGN` still point to current docs. Expected: yes (no file paths changed). Run: `"$HOME/.deno/bin/deno" run -A tools/roadmap.ts show HELP-PIPELINE-REDESIGN --pretty`. | CLI lib maintainer | No. |
| F5 | **Add a new functional requirement `FUNC-HELP-013` to `docs/requirements/02-functional.sdoc`** covering §4.7 Options formatter configuration. Suggested STATEMENT: *"Developers SHALL be able to configure the order and placement of per-option fields (short flag, long flag, value placeholder, description, arity, default, allowed values, environment, deprecation) in the rendered Options and Inherited Options sections via a typed, declarative configuration record. Per-entry callbacks and raw template strings SHALL NOT be exposed."* Add `@relation(FUNC-HELP-013)` tags to `aclida-cli-help-builder.adb` (Pass B configuration consumption) and `aclida-cli-commands-root_command.{ads,adb}` (Pass B accessors). | Requirements maintainer | No — implementation of §4.7 may proceed under the existing FUNC-HELP-004 umbrella; F5 must land before requirement traceability re-check at end of Pass B. |

### 11.3 Part 2 scope (out of scope here, recorded for continuity)

The following capabilities are **deferred to Part 2** (separate roadmap entry) and explicitly **not** part of this design:

- Terminal capability detection (color support, Unicode support).
- Automatic terminal-width detection: `isatty` probing, reading the `COLUMNS` environment variable, `TIOCGWINSZ` ioctl, dynamic width policy.
- Rewiring `Help.Formatters` to consume `Help_Document` directly (man-page, markdown, terminal-color exporters). *(Historical Part 2 item: `Help.Formatters` was deleted by A20; the exporters now live in `aclida-doc`, ADR-0024/0025.)*
- Command-IR JSON dumping.
- Shell-completion changes.

## 12. Defer list (verbatim from `08_help_pipeline_redesign_execution_breakdown.md` §"Explicit defer list")

> Do not expand this slice to include:
>
> - terminal capability detection
> - auto terminal-width probing
> - color-policy work
> - man-page generation
> - markdown generation
> - command-IR JSON dumping
> - shell completion changes
>
> Those belong to later roadmap entries even if the code touched is nearby.

## 13. Verification checklist (verbatim from `08_help_pipeline_redesign_execution_breakdown.md` §"Suggested verification checklist")

Before considering the feature complete:

1. `Root_Command.Generate_Help_Internal` no longer exists.
2. New runtime help flows through builder then renderer.
3. No hardcoded `24` / `18` style width constants remain in the active runtime path.
4. Existing help tests pass, with expectation updates only where layout changed.
5. New public APIs have doc comments and requirement traceability tags.
6. New help data structures use project-compatible string/container choices.
7. Comments and docs clearly state that Part 2 exporters are downstream consumers of the same Help IR.
8. **(Pass A)** `aclida_help_pipeline_tests.adb` includes a regression test asserting that `Generate_Help (Root_Cmd)` for a command with at least one option carrying a default value, an arity constraint, an allowed-values set, an env-var binding, and a deprecation message renders the default inline metadata with deprecated text first in the right column, followed by the description and the remaining annotations `(arity)  [default: …]  Allowed: …  [env: …]`. The test fixture mirrors the `options_demo` example and the verbatim output cited in §17.
9. **(Pass A)** `aclida_help_pipeline_tests.adb` includes (a) a `Usage:` test asserting the rendered first line begins with `"Usage: " & Get_Name (Root_Cmd)` for both root (no path) and root-with-path invocations, and (b) an Authors test asserting a single-line `Authors: A, B` rendering when `Get_Authors` returns two authors.
10. **(Pass B)** `aclida_help_pipeline_tests.adb` includes a configuration test that calls `Set_Options_Format_Config` with a non-default `Options_Format_Config` (e.g. `Field_Description` on `Placement_New_Line`) and asserts the rendered output reflects the placement; a separate test asserts that `Set_Options_Format_Config` with an invalid config (duplicate field, no left-column flag, `Field_Description` count > 1) is rejected by the precondition under `pragma Assertion_Policy (Pre => Check)`.
11. **(Pass B)** `Populate_Options_Section` is no longer present in `aclida-cli-commands-root_command.adb`; `grep -n Populate_Options_Section libs/cli/src/aclida-cli-commands-root_command.adb` returns no matches.

## 14. Migration Plan

| Step | Action |
|---|---|
| M1 | Land Slice 1 (`Help.Layout`) with its own AUnit suite — measurement, wrapping, padding. No callers yet. |
| M2 | Land Slice 2 (IR types) inside `Aclida.CLI.Help`, additive. Legacy `Section_Kind`, `Help_Template`, `Extract_Sections` remain temporarily. |
| M3 | Land Slice 3 (`Help.Builder`) and Slice 4 (`Help.Renderer`). Add a temporary alternate procedure `Generate_Help_New` on `Root_Command` returning `String_Type` from the new pipeline; do not call it yet. Add a focused AUnit test that compares `Generate_Help_New` output against `Generate_Help_Internal` output for representative commands and tracks divergences. |
| M4 | Slice 5: switch every `Generate_Help` overload and `Handle_Help` to `Generate_Help_New`. Delete `Generate_Help_Internal`. Delete `Generate_Help_New` (rename to `Generate_Help`). Remove `Help_Template`, `Default_Template`, `Minimal_Template`, `Extract_Sections`, `Extract_Section`, `Format_Sections_Terminal`, `Format_Sections_Man_Page`, `Format_Sections_Markdown` from `Aclida.CLI.Help` body — *note*: their callers in `Help.Formatters` get a temporary inline copy until Part 2. |
| M5 | Slice 6: add the customisation API. |
| M6 | Slice 7: run the full AUnit suite; update only expectation strings where two-pass alignment changes column widths. Reviewers verify semantic-content invariants per §12 item 4. |
| M7 | Run `alr build` (debug + release), `alr gnatprove` on `Help.Layout`. Document any unproved checks. |

Roll-back: M1–M3 are additive and safe. M4 is the irreversible step (deletes `Generate_Help_Internal`) and must land in a single commit so bisect lands cleanly.

## 15. Traceability

| Requirement | Tech-spec section(s) | Builder responsibility | Renderer responsibility |
|---|---|---|---|
| FUNC-HELP-001 (auto-generate help) | §1, §4.2, §4.3, §4.6 | All sections produced from Command IR | Default visitor produces text |
| FUNC-HELP-002 (multi-format) | §2 (Formatters frozen), §8 R1, §8 R6 | IR is multi-format ready | Part 1 renders plain text only |
| FUNC-HELP-004 (section customization) | §4.4, §11 (replacement STATEMENT) | n/a | `Set_Section_Order` / `Hide_Section` / `Set_Section_Renderer` replace template strings |
| FUNC-HELP-005 (arity in help) | §3.2 (`Annot_Arity`), §4.2.1 (mandatory builder emission table) | Builder emits `Annot_Arity` per §4.2.1 — *not* via post-hoc orchestrator | Renderer formats `(required, …)` per §4.3.1 canonical order |
| FUNC-HELP-006 (allowed values) | §3.2 (`Annot_Allowed_Values`), §4.2.1 | Builder emits `Annot_Allowed_Values` per §4.2.1 | Renderer formats `Allowed: …` per §4.3.1 |
| FUNC-HELP-007 (defaults) | §3.2 (`Annot_Default_Value`), §4.2.1 | Builder emits `Annot_Default_Value` per §4.2.1 | Renderer formats `[default: …]` per §4.3.1 |
| FUNC-HELP-008 (deprecation) | §3.3 (`Is_Deprecated`), §3.2 (`Annot_Deprecated`), §4.2.1 | Builder marks deprecated entries **and** emits `Annot_Deprecated` per §4.2.1 | Renderer keeps deprecation text in the right column and places it before the description in default output |
| FUNC-HELP-009 (categories) | §3.4 (`Content_Group_List`, `Section_Group.Display_Priority`), §4.2 (Options/Subcommands), §4.5 (priority API) | Builder groups by category, sorts by `(Display_Priority, Title)` ascending; uncategorised first | Renderer prints group title + entries |
| FUNC-HELP-010 (epilogue) | §3.4 (`Wrap_On_Render = False`), §4.2, §4.3 (Epilogue row) | Builder reads `Get_Epilogue` | Renderer preserves formatting |
| FUNC-HELP-012 (category descriptions) | §3.4 (`Section_Group.Description`), §4.2 | Builder reads `Get_Command_Category_Description` / `Get_Option_Category_Description` | Renderer prints description after group title |
| FUNC-SHELL-002-E (env annotation) | §3.2 (`Annot_Env`), §4.2.1 (Options entries), §4.2 (Environment_Variables section) | Builder emits `Annot_Env` per §4.2.1 for Options entries; rows in `Environment_Variables` derived via `Env.Resolve_Effective_Name` | Renderer formats `[env: VAR, sensitive, empty value accepted]` per §4.3.1 |
| FUNC-HELP-013 (option formatter config — Pass B, candidate per §11.2 F5) | §4.7 (full design) | n/a — configuration is consumed by the renderer, not the builder | Renderer iterates `Get_Options_Format_Config (Root).Fields` |

## 16. Phase 3 Hand-off

Now that this spec is **Approved**, the `spec-to-ads` phase produces, in order:

1. `aclida-cli-help-layout.ads` (Slice 1)
2. `aclida-cli-help.ads` — rewritten IR types (Slice 2)
3. `aclida-cli-help-builder.ads` (Slice 3)
4. `aclida-cli-help-renderer.ads` (Slice 4)
5. `aclida-cli-commands-root_command.ads` — append section-customization procedures (Slice 6); body changes are Slice 5's domain.

Each `.ads` must carry the package header per `ada-conventions` skill, requirement traceability tags (`@relation(FUNC-HELP-xxx)`), and SPARK_Mode aspect per §5.

## 17. Amendment 2026-05-06 — Pass A regression fix + Pass B configurable Options formatter

**Status remains Approved.** This amendment was made *after* Phase 6 implementation landed and Phase 7 `/validate` ran clean (423/423 tests, traceability green) but *before* Part 1 was declared complete, in response to a rendering regression in `options_demo --help` versus the pre-redesign output. The amendment splits the remaining work into two passes:

- **Pass A — regression fix.** Restore the pre-redesign output of `options_demo --help` verbatim (annotation order, single-line Authors block, `Usage: <program> …` prefix). No new public API.
- **Pass B — configurable Options formatter.** Introduce a typed, declarative configuration (`Options_Format_Config`) controlling the order and placement of per-option fields, enabling alternative layouts such as the git-style group mockup below. New public API on `Root_Command`: `Set_Options_Format_Config`, `Get_Options_Format_Config`, `Default_Options_Format_Config`, `Is_Valid_Options_Format_Config`, plus the supporting types `Option_Field`, `Field_Placement`, `Option_Field_Spec`, `Options_Format_Config`.

Pass A and Pass B are part of the same feature (`HELP-PIPELINE-REDESIGN`); both must land before Part 1 is declared complete.

### 17.1 Sections changed in this amendment

| Section | Change | Reason |
|---|---|---|
| §1 (Overview / Out of scope) | Added "Styling and colour for individual option fields" to the Out-of-scope list | Bound §4.7 scope; visual styling is a Part 2 concern |
| §3.3 (`Definition_Entry`) | `Max_Entries_Per_Section` corrected from `256` to `32` | Match `aclida-cli-help.ads:174` (contradiction in the original spec — see §17.4) |
| §3.4 (`Section_Group`) | `Max_Groups_Per_Section` corrected from `32` to `8` | Match `aclida-cli-help.ads:205` (same contradiction) |
| §4.2 | Added §4.2.1 *Annotation emission for Options / Inherited_Options entries* (table mapping accessor → annotation → render text → driving requirement) and §4.2.2 *Orchestrator simplification* (mandates deletion of `Populate_Options_Section`) | Pass A regression root cause: the orchestrator at `aclida-cli-commands-root_command.adb:1107–1324` builds entries with empty `Annotations` vectors |
| §4.3 | Added §4.3.1 *Group rendering rules* (5-step sequence with mandatory blank-line separators, per-group `Left_Width` measurement, uncategorised-group handling) | Pass A: current renderer (`aclida-cli-help-renderer.adb:82–119`) omits blank lines between description and entries and between groups |
| §4.7 | **NEW** — *Options formatter configuration* (Pass B): `Option_Field`, `Field_Placement`, `Option_Field_Spec`, `Options_Format_Config`, `Default_Options_Format_Config`, `Set_/Get_Options_Format_Config`, `Is_Valid_Options_Format_Config` predicate, validation rules, renderer integration | Pass B sub-feature |
| §11.2 (Follow-ups) | Added F5 — propose new requirement `FUNC-HELP-013` covering §4.7 | Pass B is large enough to warrant its own requirement; do not modify `docs/requirements/` in this task |
| §13 (Verification checklist) | Added items 8–11 covering Pass A annotation regression, Usage prefix, single-line Authors, Pass B configuration test, and orchestrator-deletion grep | Pre-condition for declaring Part 1 complete |
| §15 (Traceability) | Strengthened FUNC-HELP-005/006/007/008/SHELL-002-E rows to point at §4.2.1 and §4.3.1; added FUNC-HELP-013 candidate row | Match the new annotation-emission contract |
| §17 (this section) | **NEW** — amendment summary + verbatim mockups | Audit trail |

No section was renumbered. No fixed architectural decision from §1 was changed. No capacity beyond the two corrections above was changed.

### 17.2 Pass A vs Pass B at a glance

| Concern | Pass A (regression fix) | Pass B (new sub-feature) |
|---|---|---|
| Scope | Restore pre-redesign output verbatim | Make per-option field order/placement user-configurable |
| New public API | **None** | `Option_Field`, `Field_Placement`, `Option_Field_Spec`, `Options_Format_Config`, `Default_Options_Format_Config`, `Set_/Get_Options_Format_Config`, `Is_Valid_Options_Format_Config` |
| Builder changes | Populate `Annotations` (5 sources, canonical order); fix `Usage:` prefix; emit single-line `Authors:` | Consume `Get_Options_Format_Config` indirectly via renderer (no builder change) |
| Renderer changes | Add blank-line separators in group rendering; preserve canonical annotation order with two-space joins | Iterate `Config.Fields (1 .. Length)` when non-default config is set |
| `Root_Command` changes | **Delete** `Populate_Options_Section` and the empty-`Group_List` placeholder pattern | Add config storage in private state + 4 public subprograms |
| Driving requirements | FUNC-HELP-005/006/007/008, FUNC-SHELL-002-E (no longer satisfied due to regression) | FUNC-HELP-004 umbrella + new FUNC-HELP-013 candidate (§11.2 F5) |
| New tests | §13 items 8–9 | §13 item 10 |
| Risk | Low — restores known-good behaviour | Medium — new public API surface; mitigated by typed enum + Pre-condition predicate |

### 17.3 Verbatim mockups

#### 17.3.1 Pre-redesign `options_demo --help` (target for Pass A — must be reproduced verbatim)

```
options_demo 0.1.0
Authors: Aclida Contributors

Usage: options_demo [OPTIONS]

Demonstrates Aclida option features: defaults, allowed values, arity, env vars.

Options:
  -p, --port <PORT>          TCP port to listen on  (optional)  [default: 8080]  Allowed: [0 .. 65535]
  -H, --host <HOST>          Hostname or IP to bind  (optional)  [default: 0.0.0.0]  [env: APP_HOST]
  -l, --log-level <LEVEL>    Logging verbosity  (optional)  [default: info]  Allowed: trace|debug|info|warn|error
  -v, --verbose              Enable verbose output  (optional)
      --legacy-flag          Old name for --verbose  (optional)  (DEPRECATED: use --verbose)
  -h, --help                 Display this help message and exit
  -V, --version              Display version information and exit
```

Pass A must reproduce this output character-for-character, modulo column-width recomputation (the new two-pass layout may shift the right-column origin by a few spaces — semantic content invariants per §13 item 4 are unchanged).

#### 17.3.2 Git-style group mockup (target shape unlocked by Pass B)

```
my-tool 1.0.0

Usage: my-tool [OPTIONS] <COMMAND>

Options:
  Connection options:
  Options that control how the tool connects to the remote service.

    -h, --host <HOST>        Hostname  (optional)  [default: localhost]
    -p, --port <PORT>        Port      (optional)  [default: 8080]

  Output options:
  Options that control the verbosity and format of the tool's output.

    -v, --verbose            Enable verbose output
    -q, --quiet              Suppress non-error output
    --format <FMT>           Output format  (optional)  [default: text]  Allowed: text|json|yaml
```

This shape is **not** a new pre-redesign baseline; it is the layout that becomes expressible once §4.7 is implemented and a user calls `Set_Option_Category_Description` (existing API, FUNC-HELP-012) plus, optionally, a non-default `Options_Format_Config`. The renderer rules in §4.3.1 (blank line between group description and entries; blank line between groups; per-group `Left_Width`) make the layout reachable; §4.7 makes the per-entry field placement configurable for users who want, e.g., `Field_Description` on its own indented line.

### 17.4 Contradictions found in the original spec (resolved by this amendment)

1. **Capacity figures.** §3.3 stated `Max_Entries_Per_Section := 256` and §3.4 stated `Max_Groups_Per_Section := 32`. The actual implementation in `libs/cli/src/aclida-cli-help.ads` uses `32` and `8` respectively (lines 174 and 205). The amendment corrects the spec text downward to match the code, per the explicit constraint *"Do NOT change Help_Document storage capacities."* No other capacity (`Max_Annotations_Per_Entry = 8` at line 148, `Max_Sections = 16` at line 265, `Max_Path_Depth`) was misstated.
2. **Annotation emission ownership.** §4.2 (original) said *"The builder is the only place that touches `Argument_Access`, `Command_Registry`, or `Root_Command` private state"*, but the as-merged code routes Options-section annotations through `Populate_Options_Section` in `aclida-cli-commands-root_command.adb`, which is precisely the path the original spec forbade. §4.2.1 + §4.2.2 reassert the original invariant and mandate deletion of the orchestrator.
3. **Group rendering blank lines.** §4.3 (original) specified *"group-list; per-group title + description + def-list"* but did not pin down whitespace; the as-merged renderer therefore omits blank-line separators. §4.3.1 makes the rule explicit.

No contradictions were found in §1, §5, §7, §8, §9, §10, §11, §12, §14, or §16.

### 17.5 Sub-decisions made in this amendment (recorded for review)

The following sub-decisions were made by the spec author during this amendment without re-consulting the user; each is reversible at review:

- **A1.** `Field_Value_Placeholder` is a separate `Option_Field` rather than being implicit in `Field_Long_Flag`. Rationale: lets users render `--port` without `<PORT>` (e.g. for ultra-narrow terminals) without losing access to the long name.
- **A2.** `Option_Field_Spec.Separator` defaults to a single space rather than two. Rationale: the **between-annotations** two-space join is a property of the canonical sequence in §4.3.1, not of `Option_Field_Spec`. Two-space separators between annotations are produced by setting `Separator => "  "` on the `Field_Arity` / `Field_Default` / `Field_Allowed` / `Field_Env` / `Field_Deprecated` entries in `Default_Options_Format_Config`.
- **A3.** One configuration applies to **both** `Section_Options` and `Section_Inherited_Options`. Rationale: users expect inherited options to render identically to own options; a separate config doubles the API surface for negligible benefit. If a use case emerges, a future amendment can add `Set_Inherited_Options_Format_Config` without breaking the existing API.
- **A4.** `Length = 0` in `Options_Format_Config` is treated as "use default" (passes validation). Rationale: lets `Get_Options_Format_Config` return a default-constructed record without requiring callers to call `Default_Options_Format_Config` first.
- **A5.** F5 proposes `FUNC-HELP-013` as a *new* requirement rather than a sub-clause of FUNC-HELP-004. Rationale: Pass B is large enough (4 new public subprograms, 4 new types, 5 validation rules) to warrant its own UID, and the existing FUNC-HELP-004 STATEMENT (§11.1) covers section-level customisation, not per-option-field customisation.

### 17.6 Diff stats

| Section | Lines added | Lines modified |
|---|---|---|
| §1 (Out of scope) | +1 | 0 |
| §3.3 (Max_Entries_Per_Section) | 0 | 1 |
| §3.4 (Max_Groups_Per_Section) | 0 | 1 |
| §4.2 (added §4.2.1 + §4.2.2) | ~30 | 0 |
| §4.3 (added §4.3.1) | ~20 | 2 (table rows clarified) |
| §4.7 (new) | ~95 | 0 |
| §11.2 (added F5) | +1 | 0 |
| §13 (added items 8–11) | +4 | 0 |
| §15 (5 row tightenings + new FUNC-HELP-013 row) | +1 | 5 |
| §17 (new) | this section | 0 |

Approximate totals: ~155 lines added, 9 lines modified, 0 lines deleted, 0 sections renumbered. Status: **Approved** unchanged.

---

*End of specification. Status: **Approved** (2026-05-05; amended 2026-05-06 — see §17). All seven original open questions resolved (see §8). Pass A regression fix + Pass B configurable Options formatter (§4.7) added without re-litigating any §1 architectural decision. Phase 3 (`spec-to-ads`) may proceed; follow-ups F1–F5 in §11.2 are tracked separately and do not block.*
