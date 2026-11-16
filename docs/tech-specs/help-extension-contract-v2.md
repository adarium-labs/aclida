# Technical Specification: Help Extension Contract v2 (Pull Facade)

**Roadmap ID:** none — Track 2 design episode (decision A23 of
`workflow/track2-review-campaign/questions.md`), amendment of
`help-pipeline-redesign.md` (HELP-PIPELINE-REDESIGN)
**Requirements:** `llr_12_help.3` (FUNC-HELP-004, custom section renderers),
`llr_12_help.1` (FUNC-HELP-001, help IR / owning handle), `llr_12_help.2`
(FUNC-HELP-002, terminal rendering); closes KI-040
**Date:** 2026-10-10
**Status:** Implemented (ADR-0036 accepted 2026-10-10)
**Feature run state:** `workflow/help-extension-contract-v2/`

> This document is the v2 of the help *extension* contract only: the
> per-section custom-renderer callback (`Aclida.CLI.Help.Renderer_Func`) and
> the public help types it drags along (`Help_Section`, `Section_Group`,
> `Group_List`, `Definition_List`, the `Help.Layout` list primitives). The
> builder → IR → renderer pipeline of `help-pipeline-redesign.md` is
> unchanged in shape; that document carries a pointer to this one.

## 0. Decisions at a glance

| # | Decision (task `architecture.md`) | Conclusion |
|---|---|---|
| 1 | Package placement | The facade (index subtypes + query functions) lives in `Aclida.CLI.Help`, next to the handle it reads; the IR records move to that package's **private part**; the two list-taking layout primitives move to a new **private child** `Aclida.CLI.Help.List_Layout`; `Aclida.CLI.Help.Layout` keeps only its `String_Type` primitives; `Aclida.CLI.Help.Renderer` gains `Render_Section`. Flat `src/`, dash-encoded: `aclida-cli-help-list_layout.{ads,adb}`. |
| 2 | Type hierarchy / API shape | `Renderer_Func` becomes `access function (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer`. The callback *pulls* content through total query functions guarded by `Pre` (`Is_Built`, index bounds) and bounded by `Post` (configuration constants). Captured-handle discipline (ADR-0015 spirit): the callback receives the handle and a position, never a name to look up. No `Result` type is needed: every query is total under its precondition. |
| 3 | String handling | `String_Type` only, on every accessor and in `Terminal_Buffer.Text`. No `String` overloads. Every value crossing the contract is ≤ 8 KiB on all five backends, enforced by the compile probe. Callback output never contains ANSI bytes (ADR-0019 invariant), so wide backends cannot be corrupted by a custom renderer. |
| 4 | SPARK strategy | Query functions declared `SPARK_Mode => On` with explicit `Pre`/`Post`; bodies target Silver (AoRTE) and read the heap IR through the owning access (`Is_Built` ⇒ non-null). The indirect call through `Renderer_Func` stays in the existing `SPARK_Mode => Off` island of `Help.Renderer`; `Free` stays `Off`. Proof debt stays under KI-039. |
| 5 | Dependencies | **None new.** `Aclida.CLI.Help` gains `with Aclida.Terminal` (crate `aclida_terminal`, already a dependency of `aclida_cli` since FUNC-CMD-022 / ADR-0019). |
| 6 | Open questions | §12: OQ1 emission form (recommended: `Terminal_Buffer` value), OQ2 fate of `Help.Layout` (recommended: split), OQ3 scope of the builder-temporaries fix (recommended: inside v2, in-place construction), OQ4 an LLR for the 8 KiB bound (recommended: yes, one derived statement). |

## 1. Problem

### 1.1 Facts (KI-040, `docs/known-issues.md`)

Two public help contracts pass records by value whose size is dominated by
inline bounded formal vectors:

* `Aclida.CLI.Help.Renderer_Func` — the custom-section-renderer callback —
  takes `Section : Help_Section` (`libs/cli/src/aclida-cli-help.ads:370`).
* `Aclida.CLI.Help.Layout.Measure_Definition_Width` and
  `Render_Definition_List` take `Entries : Definition_List`
  (`libs/cli/src/aclida-cli-help-layout.ads`).

Measured by `libs/cli/tests/probe_help_surface` (`'Size / 8`, W2-RL3 re-review):

| backend | `Help_Section` | `Group_List` | `Definition_List` | `Definition_Entry` (derived) |
|---|---:|---:|---:|---:|
| standard, wide_string, wide_wide_string | 754,624 | 754,568 | 47,112 | ≈ 368 |
| uxstring | 951,776 | 951,688 | 59,400 | ≈ 464 |
| vss | 1,936,448 | 1,936,264 | 120,840 | ≈ 944 |

`Definition_Entry` is derived as `Definition_List / Max_Entries_Per_Section`
(128); it carries two `String_Type` fields, two Booleans and an inline
`Annotation_List (Max_Annotations_Per_Entry = 8)`. The detailed allowed-values
annotation holds an `Allowed_Value_Details`, which is a
`SPARK.Containers.Formal.Unbounded_Vectors` instance
(`libs/cli/src/aclida-cli-arguments.ads:751`), i.e. heap-backed and small
inline — which is why an entry stays under 1 KiB.

GNAT passes these `in` parameters by reference, so no copy happens today and
the 8 MiB stack probes pass on every backend. But by-reference passing of a
by-copy record type is a GNAT choice, not a language guarantee (RM 6.2(3-6)):
a different compiler, or a future GNAT, may copy. The project is AoRTE by
design (no run-time error by construction, callers prove contracts); a
contract whose safe execution depends on an unspecified implementation choice
is the last open instance after Track 2 W2 removed every other one.

### 1.2 What W2 already settled (do not re-litigate)

* `Help_Document` is a 64-bit `limited private` owning handle over a heap IR
  (A22, W2-RL2): `Is_Built`, idempotent `Free`, `Build_Help_Document` fills a
  caller-provided handle, `Renderer.Render` has `Pre => Is_Built`.
* `Section_Vector` and its formal-vector instance are in the private part of
  `Aclida.CLI.Help` (A23, W2-RL3): an application can no longer declare a
  12–31 MB document.
* Both test seams (`Help.Test_Seam`, `Help.Builder.Test_Seam`) are child units
  compiled by the **test project** (`libs/cli/tests/src`), not shipped.
* `Root_Command.Generate_Help_Core` builds, renders and frees on every path,
  including a raising section renderer; live-object counters prove it.
* Compile probes (`libs/cli/tests/scripts/check_help_surface.sh`) run after
  each backend's AUnit run (W2-RL4).

### 1.3 Root causes (for the record)

1. **Inline bounded formal vectors nested in value records**: a `Help_Section`
   carries `Section_Content`, whose heaviest variant is a `Group_List` of 16
   groups × 128 entries × (2 strings + 8 annotations) — 16,384 `Annotation`
   slots inline, present whether or not the section has any group.
2. **Discriminated records with a default discriminant pay the heaviest
   variant** (`Section_Content`, `Annotation`): a free-text section is as big
   as a sixteen-group options section.
3. **The backend factor multiplies through the nesting**: `vss`'s
   `Virtual_String` is ~2.6× the `standard` `Unbounded_String` per field, and
   there are ~50,000 string fields in one section.
4. **By-value contracts** expose 1–3 to applications.
5. **Shipped test seams** exposed the full IR (fixed in W2-RL3).

The v2 contract removes 4 from the public surface and makes 1–3 invisible to
applications; it does not require changing the internal representation (§11).

## 2. Direction (A23) and design goals

The human chose **Option B — pull facade à la picocli**: the custom-renderer
callback receives the `Help_Document` handle plus a section identity and
**pulls** content through SPARK-contracted query functions; no value crossing
the contract exceeds ~8 KiB. Optionally composed with styled, sink-ready
emission (the `Terminal_Buffer` of ADR-0019).

Design goals, in priority order:

| Goal | Statement | Checked by |
|---|---|---|
| G1 | No public help contract passes or returns an object larger than 8 KiB on any supported backend. | compile probe size gate (§9.4) on all five backends |
| G2 | Invalid states are impossible by construction: a callback cannot free, rebuild, copy or retain the document it reads. | Ada mode and limitedness rules (§5.6), negative compile probes |
| G3 | Every query is total under a stated `Pre`, with a `Post` bounding its result by a configuration constant, so a SPARK caller can prove its loops. | GNATprove on the spec contracts (KI-039 debt noted) |
| G4 | Styled-ready: a custom renderer can emit styled content without ever splicing ANSI bytes into a `String_Type` (ADR-0019 structural invariant). | `Terminal_Buffer` return (§5.7) |
| G5 | Backend-identical behaviour; tests and probes on `standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`. | `run-all-backends.sh` |
| G6 | One signature change, not two: the contract chosen now must survive the pending ADR-0019 renderer migration unchanged. | §5.7, §12 OQ1 |

## 3. Framework survey

The human's cross-framework claim — *no reference framework passes a full
section object by value to an extension; the two converging patterns are a
facade over a live model and incremental emission* — is **confirmed** on the
reference clones under `existing/frameworks/` (read-only, not in this
worktree). Citations are `path:line` in those clones.

### 3.1 picocli (Java) — facade over a live model ✔

* `CommandLine.IHelpSectionRenderer` is `String render(Help help)`
  (`picocli/src/main/java/picocli/CommandLine.java:15508-15517`): the
  extension receives the whole `Help` object, not a section value, and pulls
  what it needs.
* The default section map wires each section key to a method of `Help`:
  `help.header()`, `help.synopsis(...)`, `help.optionList()`,
  `help.commandList()`, `help.exitCodeList()`, `help.footer()`
  (`CommandLine.java:8031-8060`); `Help.optionList()` composes the default
  layout from `createDefaultLayout()`, `createDefaultOptionSort()` and the
  label renderer (`CommandLine.java:16071-16073`).
* Assembly is a loop over section keys calling `renderer.render(help)` and
  appending the result (`CommandLine.java:2792-2797`).
* **Takeaway:** the callback gets a handle to the live help model plus the
  ability to re-use the default rendering of any section. This is the shape
  of v2: `Renderer_Func (Document, Section)` + `Help.Renderer.Render_Section`.

### 3.2 clap (Rust) — incremental emission into a styled buffer ✔

* All help writing goes into a `StyledStr` (`clap_builder/src/builder/styled_str.rs:24`,
  a `String` carrying ANSI-aware styled spans); `AutoHelp::write_help`
  (`clap_builder/src/output/help_template.rs:43`) and `HelpTemplate::write_*`
  (`write_display_name` :258, `write_args` :469, `write_arg` :515,
  `write_subcommands` :939) append to the writer; `Command::render_help`
  returns the `StyledStr` (`clap_builder/src/builder/command.rs:1001`).
* The extension points are value replacements, not per-section callbacks:
  `help_template` (`command.rs:2310`, a `StyledStr` template with
  placeholders), `override_help` / `override_usage` (`command.rs:2241`,
  `:2199`).
* **Takeaway:** clap never hands a section object to user code; what the
  user supplies and receives is a styled text value. `StyledStr` is the
  precedent for returning `Terminal_Buffer` from a callback (§5.7).

### 3.3 click (Python) — incremental emission through a formatter ✔

* `HelpFormatter` (`click/src/click/formatting.py:104`) is an imperative
  writer: `write_usage` (:147), `write_heading` (:185), `write_text` (:194),
  `write_dl(rows)` (:210, measures the two columns then writes), `section`
  (:255) and `indentation` (:270) context managers, `getvalue` (:278).
* `Command.format_help` calls `format_usage`, `format_help_text`,
  `format_options`, `format_epilog` in sequence (`click/src/click/core.py:1120-1135`);
  extension is by overriding these methods or subclassing the formatter.
* **Takeaway:** the extension writes into a stream it is given; it never
  receives a section value. This is the "streaming" alternative of §12 OQ1,
  rejected for Aclida on ADR-0019 grounds.

### 3.4 cobra (Go) — template over a live command + writer ✔

* `SetHelpFunc(f func(*Command, []string))` (`cobra/command.go:333`) and
  `SetUsageFunc` (`:313`) receive the live `*Command`; `SetHelpTemplate` /
  `SetUsageTemplate` (`:358`, `:318`) take a `text/template` string evaluated
  by `tmpl` (`cobra/cobra.go:179`) against the command, which exposes
  accessor methods (`LocalFlags` `:1716`, `InheritedFlags` `:1744`,
  `Commands` `:1332`, `UseLine` `:1482`, `UsageString` `:526`).
* Output goes to the command's writer (`OutOrStdout`, `:393`).
* **Takeaway:** a pull model over the live command (accessor methods) with
  emission into a writer; no section value is ever constructed.

### 3.5 optparse-applicative (Haskell) — document values, no section callback ✔

* `ParserHelp` is a record of eight `Chunk Doc` fields (`helpError`,
  `helpSuggestions`, `helpHeader`, `helpUsage`, `helpDescription`,
  `helpBody`, `helpGlobals`, `helpFooter`;
  `optparse-applicative/src/Options/Applicative/Help/Types.hs:12-20`);
  `renderHelp cols` lays the document out (`Types.hs:43-46`).
* Customisation composes `Doc` values (`headerDoc`, `footerDoc`,
  `progDescDoc` in `src/Options/Applicative/Builder.hs:450-469`); there is no
  per-section override hook.
* **Takeaway:** sections are *lazy document values* (a `Doc` is a tree
  rendered on demand), which is the functional cousin of a pull facade; the
  size of what crosses an API is a closure, not a materialised table.

### 3.6 Synthesis

| Concern | picocli | clap | click | cobra | optparse-applicative | **Aclida v2** |
|---|---|---|---|---|---|---|
| What the extension receives | live `Help` object | nothing (values replace) | a formatter stream | live `*Command` | — | `Help_Document` handle + `Section_Index` |
| How content is read | accessor methods | — | methods on the command | accessor methods | `Doc` values | `Help.*` query functions with `Pre`/`Post` |
| What the extension produces | `String` (may hold ANSI) | `StyledStr` | writes to the stream | writes to the writer | `Doc` | `Aclida.Terminal.Terminal_Buffer` (styled, ANSI-free) |
| Default rendering reusable from the extension | yes (`help.optionList()`) | no | yes (`format_*`) | yes (`UsageString`) | yes (`Doc` combinators) | yes (`Help.Renderer.Render_Section`) |
| Section value passed by value | **no** | **no** | **no** | **no** | **no** | **no** |

## 4. Type design

### 4.1 Public surface of `Aclida.CLI.Help` after v2

| Declaration | Today | v2 | Why |
|---|---|---|---|
| `Section_Kind`, `Section_Content_Kind`, `Annotation_Kind` | public | public | enumerations, 1 byte |
| `Annotation`, `Annotations_Equal`, `Details_Equal`, `Annotation_Vectors` / `Annotation_List` | public | public | ≤ ~110 B per annotation; needed to read an entry's annotations |
| `Definition_Entry` | public | public | ≤ 1 KiB (default config), ≤ 3.5 KiB at `Max_Annotations_Per_Entry = 32` on `vss`; returned by value by `Entry_At` |
| `Definition_Entries_Equal` | public | private | only the private `Definition_Vectors` needs it |
| `Definition_Vectors` / `Definition_List` | public | **private** | 47–121 KB; no public operation takes it any more |
| `Section_Group`, `Section_Groups_Equal`, `Group_Vectors` / `Group_List` | public | **private** | 47 KB–1.9 MB |
| `Section_Content` | public | **private** | heaviest-variant record |
| `Help_Section`, `Help_Sections_Equal` | public | **private** | 754 KB–1.9 MB |
| `Section_Vectors` / `Section_Vector`, `Help_Document_IR` | private | private | unchanged (A23) |
| `Max_Sections`, `Max_Annotations_Per_Entry`, `Max_Entries_Per_Section`, `Max_Groups_Per_Section`, `Max_Examples` | public | public | bounds of the `Post` contracts; `Root_Command` uses `Max_Sections` / `Max_Examples` |
| `Example_Entry`, `Make_Example` | public | public | 16 × 2 strings; `Root_Command.Add_Example` API |
| `Example_Vector`, `Example_Count (Example_Vector)` | public | **private** | 2.5–10 KB; examples are read one at a time through `Root_Command.Example_Count` / `Example_At` (A8) |
| `Help_Document`, `Is_Built`, `Free` | public | public | unchanged |
| `Renderer_Func` | public | public, **new profile** | §4.3 |
| `Section_Index`, `Group_Index`, `Entry_Index` | — | **new** public subtypes | §4.2 |
| query functions of §5 | — | **new** public | the facade |
| `Get_Arity_Description`, `Get_Option_Arity_Description` | public | public | unchanged |

Everything that becomes private is still visible to the child bodies
(`Help.Builder`, `Help.Renderer`), to the private child `Help.List_Layout`
and to the test-project seams (child units see the parent's private part).

### 4.2 Index subtypes

```ada
subtype Section_Index is Positive range 1 .. Max_Sections;            --  position of a section in a document
subtype Group_Index   is Positive range 1 .. Max_Groups_Per_Section;  --  position of a group in a section
subtype Entry_Index   is Positive range 1 .. Max_Entries_Per_Section; --  position of an entry in a group
```

A **position** is the section identity handed to the callback (A23 allowed
"`Section_Kind` or section identity"). Reasons: (a) it is unique even if a
future `Section_Custom` API injects several custom sections (today every kind
occurs at most once — `Section_Custom` is never built, it is only the filler
value of `Section_Order_Storage`); (b) it makes every query `Pre` a plain
bound check that SPARK discharges from `Section_Count`'s `Post`; (c) the kind
is one query away (`Kind_Of`), and `Find_Section` goes the other way for a
renderer that wants to read a *different* section (e.g. a custom usage
renderer that quotes the description).

### 4.3 The callback

```ada
--  Per-section renderer override (FUNC-HELP-004), v2.
--
--  Called by Help.Renderer for the visible section at position Section of
--  a BUILT document, instead of the default layout.  The callback PULLS the
--  section's content through the query functions of this package and
--  returns the section's rendered text as a styled buffer whose Text never
--  contains ANSI escape bytes (ADR-0019); the pipeline materialises styles
--  against the terminal capabilities.  Document_Width (Document) is the
--  rendering width.  The handle is valid for the duration of the call only
--  (mode `in` on a limited type: it cannot be freed, rebuilt, copied or
--  retained — see "Handle lifetime").
type Renderer_Func is access function
  (Document : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer;
```

Compared with v1 (`(Section : Help_Section; Width : Positive) return String_Type`):

* `Help_Section` by value → handle + position (G1, G2);
* `Width` dropped: `Document_Width (Document)` is the single source (the
  renderer passed `Doc.IR.Width` anyway);
* `String_Type` → `Terminal_Buffer` (G4, G6; §5.7 and OQ1).

`Root_Command.Set_Section_Renderer` / `Clear_Section_Renderer` /
`Get_Section_Renderer` keep their names and parameter lists; only the type
of `Renderer` changes.

### 4.4 `Definition_Entry` stays a public value

An entry is the natural unit a custom renderer formats, and it is small
(§1.1). Returning it by value from `Entry_At` keeps the facade to one entry
accessor instead of ten field accessors, and keeps `Annotation_List`
iteration where it already is (`Annotation_Vectors.Element`). Its size bound
is part of the contract: `Definition_Entry'Size / 8 <= 8192` on every
backend at the **maximum** configuration (`Max_Annotations_Per_Entry = 32`),
asserted by the compile probe (§9.4). If a future configuration knob broke
the bound, the probe fails before the API does.

### 4.5 Normalised group model

Content has three shapes in the IR (`Content_Free_Text`,
`Content_Definition_List`, `Content_Group_List`). Exposing two entry families
(section-level entries and group-level entries) would double the entry
accessors. The facade therefore presents **every list section as a sequence
of groups**:

| `Content_Kind_Of` | `Group_Count` | group 1 | entries |
|---|---|---|---|
| `Content_Free_Text` | 0 | — | — |
| `Content_Definition_List` | 1 | title `""`, description `""`, priority 0, overflow 0, not overflow | the section's entries |
| `Content_Group_List` | *n* ≤ `Max_Groups_Per_Section` | the groups, builder order (uncategorised first) | each group's entries |

`Content_Kind_Of` remains available for renderers that care about the
distinction (e.g. to print a sub-heading only for real groups). The
normalisation is stated in the `Post` of `Group_Count` and `Group_Title`.

## 5. Interface design

All sketches are Ada spec form inside this document; no `.ads` is written by
the architecture task. Names follow the codebase's query style
(`Is_Built`, `Example_Count`, `Aclida.Terminal.Kind_Of` / `Width`) and the
style guide's predicate rule (`Is_` / `Has_` for Booleans).

### 5.1 Document-level queries (`Aclida.CLI.Help`)

```ada
--  Number of sections in a built document (hidden sections are not in the
--  document: the builder drops them).
function Section_Count (Document : Help_Document) return Natural
with Pre  => Is_Built (Document),
     Post => Section_Count'Result <= Max_Sections;

--  Target rendering width the document was built for.
function Document_Width (Document : Help_Document) return Positive
with Pre => Is_Built (Document);

--  Program name carried by the document (Root_Command.Get_Name).
function Application_Name (Document : Help_Document) return String_Type
with Pre => Is_Built (Document);

--  Kind of the section at Section (declared first: Find_Section's Post uses it).
function Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Kind
with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

--  Position of the first section of kind Kind, 0 when the document has none.
function Find_Section (Document : Help_Document; Kind : Section_Kind) return Natural
with Pre  => Is_Built (Document),
     Post => Find_Section'Result <= Section_Count (Document)
             and then (Find_Section'Result = 0
                       or else Kind_Of (Document, Find_Section'Result) = Kind);

function Has_Section (Document : Help_Document; Kind : Section_Kind) return Boolean
is (Find_Section (Document, Kind) > 0)
with Pre => Is_Built (Document);
```

### 5.2 Section-level queries

```ada
--  Title stored by the builder (already translated through the i18n seam;
--  Empty_String for Header / Usage / Description / Epilogue).
function Title_Of (Document : Help_Document; Section : Section_Index) return String_Type
with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

--  Optional pre-list explanatory text (Empty_String when none).
function Description_Of (Document : Help_Document; Section : Section_Index) return String_Type
with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

--  Visibility flag.  The renderer never calls an override for an invisible
--  section; a renderer reaching another section through Find_Section
--  checks it.
function Is_Visible (Document : Help_Document; Section : Section_Index) return Boolean
with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

function Content_Kind_Of (Document : Help_Document; Section : Section_Index) return Section_Content_Kind
with Pre => Is_Built (Document) and then Section <= Section_Count (Document);

--  Free-text content, as stored (the renderer wraps it when
--  Is_Wrapped_On_Render; epilogue-style sections are preserved verbatim).
function Text_Of (Document : Help_Document; Section : Section_Index) return String_Type
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Content_Kind_Of (Document, Section) = Content_Free_Text;

function Is_Wrapped_On_Render (Document : Help_Document; Section : Section_Index) return Boolean
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Content_Kind_Of (Document, Section) = Content_Free_Text;

--  Groups of a list section (normalised model, §4.5).
function Group_Count (Document : Help_Document; Section : Section_Index) return Natural
with Pre  => Is_Built (Document) and then Section <= Section_Count (Document),
     Post => (case Content_Kind_Of (Document, Section) is
                when Content_Free_Text       => Group_Count'Result = 0,
                when Content_Definition_List => Group_Count'Result = 1,
                when Content_Group_List      => Group_Count'Result <= Max_Groups_Per_Section);
```

### 5.3 Group-level queries

```ada
function Group_Title
  (Document : Help_Document; Section : Section_Index; Group : Group_Index) return String_Type
with Pre  => Is_Built (Document)
             and then Section <= Section_Count (Document)
             and then Group <= Group_Count (Document, Section),
     Post => (if Content_Kind_Of (Document, Section) = Content_Definition_List
              then Length (Group_Title'Result) = 0);

function Group_Description
  (Document : Help_Document; Section : Section_Index; Group : Group_Index) return String_Type
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Group <= Group_Count (Document, Section);

function Group_Display_Priority
  (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Integer
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Group <= Group_Count (Document, Section);

--  Entries the builder dropped at capacity (C12 "... N more" marker).
function Group_Overflow_Count
  (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Natural
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Group <= Group_Count (Document, Section);

--  True for the builder's explicit overflow group (Q13 identity flag).
function Is_Overflow_Group
  (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Boolean
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Group <= Group_Count (Document, Section);

function Entry_Count
  (Document : Help_Document; Section : Section_Index; Group : Group_Index) return Natural
with Pre  => Is_Built (Document)
             and then Section <= Section_Count (Document)
             and then Group <= Group_Count (Document, Section),
     Post => Entry_Count'Result <= Max_Entries_Per_Section;
```

### 5.4 Entry-level query

```ada
--  The entry at Position in Group, by value (≤ 8 KiB on every backend, §4.4).
--  Is_Hidden entries are carried as the builder left them.
function Entry_At
  (Document : Help_Document; Section : Section_Index; Group : Group_Index; Position : Entry_Index)
   return Definition_Entry
with Pre => Is_Built (Document)
            and then Section <= Section_Count (Document)
            and then Group <= Group_Count (Document, Section)
            and then Position <= Entry_Count (Document, Section, Group);
```

Typical callback loop (every index range is provable from the `Post`s):

```ada
function Options_As_Table (Document : Help_Document; Section : Section_Index) return Term.Terminal_Buffer is
   Acc : Term.Terminal_Buffer := Term.Styled (Help_Styles.Section_Header, Help.Title_Of (Document, Section));
begin
   Acc := Term.Append_Newline (Acc);
   for G in 1 .. Help.Group_Count (Document, Section) loop
      for E in 1 .. Help.Entry_Count (Document, Section, G) loop
         declare
            Row : constant Help.Definition_Entry := Help.Entry_At (Document, Section, G, E);
         begin
            if not Row.Is_Hidden then
               Acc := Acc & Term.Plain (Row.Left_Column) & Term.Plain (Tab) & Term.Plain (Row.Right_Column);
               Acc := Term.Append_Newline (Acc);
            end if;
         end;
      end loop;
   end loop;
   return Acc;
end Options_As_Table;
```

### 5.5 Reusing the default rendering: `Help.Renderer.Render_Section`

```ada
package Aclida.CLI.Help.Renderer is
   function Render (Doc : Help_Document; Root : Root_Command_Access) return String_Type
   with Pre => Is_Built (Doc);                                        --  unchanged
   function Render (Doc : Help_Document) return String_Type
   with Pre => Is_Built (Doc);                                        --  unchanged

   --  Default rendering of ONE section, without override dispatch, as a
   --  styled buffer.  Lets a custom renderer decorate, indent or box the
   --  framework's own output of its section (or of another section reached
   --  through Find_Section) — picocli's help.optionList() from inside an
   --  IHelpSectionRenderer.  Renders with the default options format
   --  (Set_Options_Format_Config is a Root_Command setting the callback has
   --  no handle to) and the document's shared options column width.
   function Render_Section (Doc : Help_Document; Section : Section_Index) return Aclida.Terminal.Terminal_Buffer
   with Pre => Is_Built (Doc) and then Section <= Section_Count (Doc);
end Aclida.CLI.Help.Renderer;
```

**Interim limitation (recorded, not hidden):** until the ADR-0019 migration
of `help-renderer.adb` from `Aclida.Style.Render` to `Styled` spans is done,
`Render_Section` returns an **unstyled** buffer (the default text rendered
with colour disabled, lifted with `Plain`), because the default path still
produces ANSI inside a `String_Type` and that must not be lifted into a
`Terminal_Buffer`. The signature is final; only the span content grows when
the migration lands.

### 5.6 Handle lifetime inside a callback

The rule is enforced by the language, not by documentation:

| Attempted action inside the callback | Why it is rejected at compile time |
|---|---|
| `Free (Document)` | `Free` takes `in out`; an `in` formal cannot be an `in out` actual (RM 6.4.1(5)) |
| `Build_Help_Document (..., Document => Document)` | same: the handle parameter is `in out` |
| `Copy := Document` or returning the handle | `Help_Document` is `limited` (no assignment, no copy-return) |
| `Document'Access` for later use | the formal is not `aliased` (RM 3.10.2(24)); only the GNAT-specific `'Unchecked_Access` could, and it is outside the contract (documented in the `Renderer_Func` comment) |

The handle is valid for the dynamic extent of the call: `Generate_Help_Core`
frees the IR after `Render` returns, normally or by exception (unchanged,
W2-RL2 R1). Re-entrancy: a callback may call `Root_Command.Generate_Help`
(a different document, separate heap IR); `Run` itself is not re-entrant
(ADR-0013) but help generation is. The nested case is covered by the 8 MiB
stack probe (§9.3). The pipeline never calls an override for a section that
is not visible, and never with an unbuilt handle (`Render` has
`Pre => Is_Built`), so inside a callback `Is_Built (Document)` holds and
every query precondition reduces to bound checks.

### 5.7 Emission: `Terminal_Buffer` value (decision; alternatives in OQ1)

The callback returns an `Aclida.Terminal.Terminal_Buffer`
(`libs/aclida_terminal/src/aclida-terminal.ads:117-120`: `String_Type` text +
sorted non-nesting `Style_Span` vector; the text **never** contains ANSI
bytes). Consequences:

* A plain-text renderer writes `Term.Plain (Text)`; a styled one composes
  `Styled`, `Concat` / `"&"`, `Append_Newline`, `Indent`, `Repeat_Plain`.
  No custom renderer ever calls the legacy `Aclida.Style.Render`
  (ADR-0019 anti-pattern 2) and none can corrupt a wide backend.
* The pipeline (`Help.Renderer.Render` with `Root`) materialises the buffer
  once per override:
  ```ada
  B    : constant Term.Terminal_Buffer := Override (Doc, I);
  Acc  := Acc & Term.Render_To_String_Type (B, Caps, Term.Resolve_Background_Mode (B, Caps));
  ```
  with the same `Caps` the default path already uses
  (`Termicap.Capabilities.Get`), so colour gating of custom output equals
  the framework's own. The known limitation that help colour is decided from
  the process capabilities rather than the injected sink
  (`run-injected-sinks.md` § Risks) is unchanged by v2.
* `Generate_Help` keeps returning `String_Type` output bytes; `Run` keeps
  emitting it through `Term.Plain` as today. When the ADR-0019 renderer
  migration completes, `Render` returns a `Terminal_Buffer`, `Run` emits it
  on the active sink, and **the callback contract does not change** (G6).

Rejected forms are compared in OQ1. In short: a `String_Type` return is
ambiguous about ANSI and would force a second signature change at the
ADR-0019 migration; streaming into an `aliased in out Terminal` is ADR-0019's
Option C, rejected there for the renderer because the output stops being a
value (no `Generate_Help` result without opening a capture sink, no
post-processing, colour decided by the sink).

### 5.8 Fate of `Help.Layout` (decision; alternatives in OQ2)

| Primitive | Parameters | v2 location |
|---|---|---|
| `Percent_Of`, `Word_Wrap`, `Hanging_Wrap`, `Wrap_Lines`, `Pad_Right` | `String_Type` / scalars | stay **public** in `Aclida.CLI.Help.Layout` — the in-crate wrapping primitives custom renderers may use (`aclida_reflow` is **not** a dependency of `aclida_cli`, and adding one needs an ADR) |
| `Measure_Definition_Width`, `Render_Definition_List` | `Definition_List` | move to the new **private child** `Aclida.CLI.Help.List_Layout` (`private package`): its visible part may name the parent's private `Definition_List` (RM 10.1.1(12), 7.3.1(3)); `Help.Renderer`'s body and `Help.Test_Seam`'s body `with` it; applications cannot (`with Aclida.CLI.Help.List_Layout` is illegal outside the subsystem) |

`Help.Layout`'s package header is rewritten accordingly (no mention of
definition lists); its SPARK posture is unchanged.

### 5.9 `Root_Command` surface

Unchanged names: `Set_Section_Renderer (Root, Kind, Renderer)`,
`Clear_Section_Renderer`, `Get_Section_Renderer`, `Section_Renderer_Map`.
Only `Renderer_Func`'s profile changes. `Generate_Help` overloads unchanged.
Doc comment of `Set_Section_Renderer` gains the three-line summary of the
contract (pull through `Help.*`, return a `Terminal_Buffer`, handle valid for
the call).

### 5.10 Builder: construct sections in place (internal, recommended; scope in OQ3)

The builder's internal signatures also pass `Help_Section` by value
(`Append_Sec (Doc : in out Help_Document_IR; Sec : Help_Section)`,
`aclida-cli-help-builder.adb:295`; every `Build_*_Section` returns a
`Help_Section`). To keep its stack small it allocates each section, group
list, definition list, registry copy and command copy with `new` through
local access types (`:690-706`, `:720-735`, `:838-890`, `:1614-1617`,
`:1626-1637`, …) and copies the designated object out (`return Sec_Ptr.all`).
No `Ada.Unchecked_Deallocation` is instantiated anywhere in the builder, so
**these temporaries are never released** (a GNAT local access type without
`Storage_Size` allocates from the global heap; nothing reclaims it at scope
exit). Order of magnitude per `--help`: two `Help_Section` temporaries per
section (≈ 13 sections × 2 × 754 KB ≈ 20 MB on `standard`, ≈ 50 MB on `vss`)
plus the lists, the registry and the command copies. A one-shot CLI never
notices; an embedder or the test suite does (hundreds of renders). This is
a **static-reading finding** (no `Unchecked_Deallocation` instantiation in
the unit, `grep` verified); it was not measured in the design episode because
the architecture session's shell blocks `leaks` and `time`. The one-line
check for the next task that touches the builder:
`leaks --atExit -- libs/cli/examples/help_demo/bin/help_demo` (seven renders;
expect leaked blocks of 754,624 B on `standard`).

v2 recommends **in-place construction**: `Build_Help_Document` appends a
default-initialised section to `IR.Sections` and fills it through
`Section_Vectors.Reference (IR.Sections, Last)` (the formal vector's
`not null access Element_Type` accessor on the already-`aliased` vector);
groups and entries are appended straight into that section. No section
temporary, no by-value `Help_Section` inside the library either, and the
leak disappears structurally rather than by adding thirty `Free` calls. The
registry/command copies (`Reg_Ptr`, `Cmd_Ptr`) become renames of the
root's own registry (`Root.Get_Registry` returned by value when this spec was
written; ADR-0043 D5 removed it, and the registry is read through the targeted
queries of ADR-0043 D4) or are freed explicitly. Whether this lands inside v2 or as
its own remediation line first is OQ3.

## 6. SPARK strategy

| Unit | SPARK_Mode | v2 posture |
|---|---|---|
| `Aclida.CLI.Help` spec | On | Query functions carry the `Pre`/`Post` of §5; `Renderer_Func` is declared as today (access-to-function in a SPARK spec, calls in Off islands). |
| `Aclida.CLI.Help` body (queries) | On, Silver target | Each query dereferences `Document.IR` (non-null by `Is_Built` in `Pre`) and reads one component or one formal-vector element through `Constant_Reference` / `Element`. Loops in `Find_Section` carry a loop invariant on the scanned prefix. `Free` and the live counters stay `Off`. If GNATprove rejects the access-type read in a SPARK body (ownership rules on the pool-specific `Help_Document_IR_Access`), the query bodies are moved to an `Off` island with the contracts kept on the spec — the contract is the deliverable, the proof is KI-039 debt either way. |
| `Aclida.CLI.Help.List_Layout` | On (spec and body), Silver | the moved primitives keep the postconditions they have in `Help.Layout` today (`Measure_Definition_Width'Result <= Width`). |
| `Aclida.CLI.Help.Layout` | On | unchanged (`Pad_Right` Post, Gold candidates). |
| `Aclida.CLI.Help.Renderer` | body Off (today) | `Render_Section` is a thin public entry over the existing internal `Render_Section`; the override dispatch and `Render_To_String_Type` call stay in the Off body. |
| `Aclida.CLI.Help.Builder` | body Off (today) | in-place construction uses `Section_Vectors.Reference` (ownership-friendly: the IR is reached only through the handle's access). |

No `pragma Assume`, no suppressed checks (ADR-0003 hygiene rule). The
`Post`s are the proof lever for applications: a SPARK custom renderer proves
`G in Group_Index` from `Group_Count'Result <= Max_Groups_Per_Section` and
`E in Entry_Index` from `Entry_Count'Result <= Max_Entries_Per_Section`.

Prove task outcome (2026-10-10): GNATprove accepts the access-type reads, so
the facade body stays `SPARK_Mode => On` and is proved at Silver (no Off
island). `Section_Count`, `Content_Kind_Of`, `Group_Count` and `Entry_Count`
carry a `Refined_Post` in the body stating their exact IR value (through
`Constant_Reference`, allocation-free); that is what discharges the index
preconditions of the other queries and their bounded `Post`s. The arity
composers and `List_Layout.Render_Definition_List` are declared `with
Side_Effects` (KI-039 cache writes), which removed the legality errors that
used to abort the analysis of the whole unit. Residuals and the per-unit
table: `workflow/help-extension-contract-v2/notes.md`.

## 7. Dependencies

* **No new crate.** `Aclida.CLI.Help` (spec) gains `with Aclida.Terminal;`
  (crate `aclida_terminal`, in `libs/cli/alire.toml` since FUNC-CMD-022 /
  ADR-0019). `Aclida.Terminal` depends on `String_Types`, `Aclida.Style`,
  `Termicap.Capabilities` and `SPARK.Containers.Formal.Unbounded_Vectors`,
  all already in the closure; it does not depend on `Aclida.CLI`, so no
  cycle.
* `aclida_reflow` is **not** added: the in-crate `Help.Layout` string
  primitives remain the public wrapping helpers (OQ2).
* Internal `with` graph after v2:
  ```mermaid
  flowchart LR
      Help["Aclida.CLI.Help"]
      Layout["Aclida.CLI.Help.Layout (public child)"]
      ListLayout["Aclida.CLI.Help.List_Layout (PRIVATE child)"]
      Builder["Aclida.CLI.Help.Builder (as today, + nothing)"]
      Renderer["Aclida.CLI.Help.Renderer (body)"]
      Root["Root_Command (unchanged)"]
      ST["String_Types"]
      Vectors["SPARK.Containers.Formal.Vectors"]
      Terminal["Aclida.Terminal"]
      Style["Style"]
      Termicap["Termicap"]
      Help --> ST
      Help --> Vectors
      Help -->|"type only"| Terminal
      Layout --> ST
      ListLayout -->|"private part"| Help
      ListLayout --> Layout
      Renderer --> Layout
      Renderer --> ListLayout
      Renderer --> Terminal
      Renderer --> Root
      Renderer --> Style
      Renderer --> Termicap
      Root --> Help
      Root --> Builder
      Root --> Renderer
  ```

## 8. Error handling

* No new fallible operation: every query is total under its `Pre`; a
  violated `Pre` is a caller bug surfaced by the assertion policy, not a
  run-time condition to report (same posture as `Pad_Right`, `Render`'s
  `Is_Built`). No `Aclida.Results` type is introduced.
* A raising callback propagates unchanged; `Generate_Help_Core` releases the
  document on that path (unchanged, tested by
  `Test_Render_Releases_Merged_List_On_Raising_Renderer` and the live-document
  tests). The project policy of not wrapping user callbacks in handlers is
  unchanged (`help-pipeline-redesign.md` §7).
* A callback returning `Empty_Buffer` renders nothing for its section (the v1
  "null string = empty" rule, now typed).

## 9. Test and probe strategy

### 9.1 Test seams after v2 (test project only, unchanged mechanism)

`Aclida.CLI.Help.Test_Seam` (child of `Help`, compiled from `libs/cli/tests/src`):

* **Removed:** `Help_Section_Access`, `Section_Reference`, `Width`,
  `App_Name` — superseded by the public facade (`Kind_Of`, `Title_Of`, …,
  `Document_Width`, `Application_Name`). Tests read sections through the
  same contract applications use, which is itself a test of the contract.
* **Kept:** `Live_Document_Count`, `Live_Merged_List_Count`.
* **Added — layout fixture** for the list primitives that moved to the
  private child (the tests at `aclida_help_layout_tests.adb:584-602`,
  `:865-…` and `aclida_help_pipeline_tests.adb:478-554` build a
  `Definition_List` by hand today):
  ```ada
  procedure Reset_Layout_Fixture;                                  --  empties the seam-owned heap list
  procedure Append_Layout_Entry (Item : Definition_Entry)
  with Pre => Layout_Fixture_Count < Max_Entries_Per_Section;
  function  Layout_Fixture_Count return Natural;
  function  Measure_Layout_Fixture (Width : Positive) return Natural
  with Post => Measure_Layout_Fixture'Result <= Width;
  function  Render_Layout_Fixture (Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
    return String_Type;
  ```

`Aclida.CLI.Help.Builder.Test_Seam` (child of `Help.Builder`): its
`Append_Group_Entry (Groups : in out Group_List; …)` can no longer be in a
visible part (`Group_List` becomes private in the grandparent). Replaced by
a **routing fixture** with the same semantics for the overflow tests
(`aclida_help_layout_tests.adb:1247-1373`):

```ada
procedure Reset_Routing_Fixture;
procedure Route_Entry
  (Title, Description : String_Type; Priority : Integer; Def_Entry : Definition_Entry; Limit : Positive)
with Pre => Limit <= Max_Groups_Per_Section;
function Routed_Group_Count return Natural;
type Routed_Group is record
   Title          : String_Type;
   Entry_Count    : Natural;
   Overflow_Count : Natural;
   Is_Overflow    : Boolean;
end record;                                                       --  small summary, never the group
function Routed_Group_At (Group : Positive) return Routed_Group
with Pre => Group <= Routed_Group_Count;
function Routed_Entry_At (Group, Position : Positive) return Definition_Entry;
```

### 9.2 Tests to migrate (from the current tree)

| File | Lines | Change |
|---|---|---|
| `aclida_help_pipeline_tests.adb` | 96-131 | the four library-level renderers (`Custom_Usage_Renderer`, `Custom_Description_Renderer`, `Cleared_Desc_Renderer`, `Raising_Renderer`) take `(Document, Section)` and return `Term.Plain (…)`; `Raising_Renderer` still raises |
| | 153 | `Help_Sections_Equal` (now private) → compare `Kind_Of` |
| | 247, 1744-1789 | `Doc_Seam.Section_Reference (…).all` → facade queries (`Kind_Of`, `Content_Kind_Of`, `Group_Count`, `Entry_At`); `Annotation_Index (E : Definition_Entry, …)` unchanged |
| | 478-554 | hand-built `Definition_List` + `Layout.Render_Definition_List` → layout fixture |
| `aclida_help_layout_tests.adb` | 237-321 | section/group scans → facade |
| | 584-602, 865-… | list primitives → layout fixture |
| | 1068-1121, 1210-1229 | `Section_Group` locals → `Routed_Group` / facade |
| | 1247-1373 | `Seam_Append` / `Group_List` fixtures → routing fixture |
| `aclida_help_topic_tests.adb` | 711-824 | `Section_Reference` + `Definition_Vectors.Element` → `Find_Section` + `Entry_At` |
| `aclida_exit_code_tests.adb` | 665-676 | same |
| `aclida_typed_env_vars_tests.adb` | 883-1244 | **no change** — `Help_Section_Test` is the name of an AUnit test-case type, not the IR type |
| `aclida_help_stack_probe_tests.adb` | — | add the nested-callback probe (§9.3) |
| `tests/probe_help_surface/src/help_surface_probe.adb` | 38-69 | becomes the size gate (§9.4) |
| `aclida-cli-help-test_seam.{ads,adb}`, `aclida-cli-help-builder-test_seam.{ads,adb}` | — | §9.1 |

New tests the `test-generation` task derives from the contract: one per
query's `Post` (normalised model on the three content kinds; `Find_Section`
absent/present; `Entry_At` round-trips the builder's entries), the
`Render_Section` decoration case, the `Empty_Buffer` case, and the assertion
cases (`Text_Of` on a list section, index past the count) under
`pragma Assertion_Policy (Pre => Check)`.

### 9.3 Stack probes (8 MiB task, every backend)

Keep the two existing probes (A20 production `--help`, A22 handle API) and
add **`Test_Custom_Renderer_Fits_8MiB_Stack`** (A23): a custom renderer
installed on `Section_Options` that, inside the callback, (1) walks every
group and entry through the facade, (2) calls `Renderer.Render_Section` on
the section it was invoked for and on the `Section_Description` section found
through `Find_Section`, and (3) calls `Root_Command.Generate_Help` for a
sub-command (nested build + render, a second heap document) — all under
`task Probe with Storage_Size => 8 * 1024 * 1024`, asserting no
`Storage_Error`, non-empty output and `Live_Document_Count` back to its
baseline. This bounds the *worst* nesting the contract permits.

### 9.4 Compile probes (`check_help_surface.sh`, run by `run-all-backends.sh`)

* **Positive probe** (`help_surface_probe.adb`, application-style, `with`s
  the shipped library only): builds a document through the public handle
  API, installs a facade-based custom renderer, renders, frees, then
  **asserts** — not merely prints — `'Size / 8 <= 8192` for every public
  help type an application can name: `Help_Document`, `Definition_Entry`,
  `Annotation`, `Annotation_List (Max_Annotations_Per_Entry)`, `Example_Entry`,
  and `Aclida.Terminal.Terminal_Buffer`.
  Exit 1 on the first violation; the sizes stay printed for the record. The
  probe is built once per backend; the threshold is a script constant
  (`MAX_PUBLIC_HELP_TYPE_BYTES=8192`, OQ4).
* **Negative probes** (must fail to compile with the expected marker), one
  source each, selected by the existing `NEGATIVE_MAIN` scenario variable:
  1. `Section_Vector` not visible (existing);
  2. `Help.Test_Seam` not shipped (existing);
  3. `Help.Help_Section` not visible (new);
  4. `Help.Group_List` not visible (new);
  5. `Help.Definition_List` not visible (new);
  6. `Help.Example_Vector` not visible (new, A8);
  7. `with Aclida.CLI.Help.List_Layout;` rejected as a private child
     (`"List_Layout" is a private child` / `not visible` marker, new);
  8. a v1-profile callback (`(Section : …; Width : Positive) return String_Type`)
     cannot be passed to `Set_Section_Renderer` (`expected type "Renderer_Func"`
     marker, new) — this is the probe that pins the migration.
  The script's `run_negative` accepts one marker today; probes 3–5 may share
  one source if the implementation prefers (GNAT reports all three errors),
  with `run_negative` extended to require every marker of a list.

## 10. Migration

### 10.1 `help_demo` (`libs/cli/examples/help_demo/src/help_demo_scenarios.adb:201-262`)

```ada
--  v2: pull the description through the facade, return a styled buffer.
function Ascii_Box_Description_Renderer
  (Document : Hlp.Help_Document; Section : Hlp.Section_Index) return Term.Terminal_Buffer
is
   Width : constant Positive := Hlp.Document_Width (Document);
   …  --  Title / Inner / Top_Line / Bot_Line / Boxed / Wrapped as today
begin
   if Hlp.Content_Kind_Of (Document, Section) = Hlp.Content_Free_Text then
      return Term.Plain (To_String_Type
        (Top_Line & ASCII.LF & Wrapped (To_Latin_1 (Hlp.Text_Of (Document, Section))) & Bot_Line & ASCII.LF & ASCII.LF));
   else
      return Hlp.Renderer.Render_Section (Document, Section);   --  not a free-text section: framework default
   end if;
end Ascii_Box_Description_Renderer;
```

Scenario 4's `Set_Section_Renderer` / `Clear_Section_Renderer` calls are
unchanged. The example's `with Aclida.Terminal;` is added; the comments in
`help_demo.adb:38` and `alire.toml:8` are reworded ("custom renderer pulling
the section through the help facade"). The `To_Latin_1` box (ASCII-only text,
`docs/improvement-backlog.md:1324,1362`) is pre-existing and out of scope.
**Correction (P12).** An end-to-end golden *does* cover `help_demo`
(`libs/cli/examples/help_demo/tests/help_demo.md:64-87`, the 80-column box):
the migrated renderer must stay byte-identical, checked by `gmake e2e` /
`tools/run_e2e.sh --all-backends`. The aggregate examples build
(`tools/run_e2e.sh`) must still compile it.

### 10.2 Documentation

* `docs/features.md` — row 123 ("Per-section renderer overrides") cites
  `Renderer_Func` v2 and the facade; plus a migration note block in §5, in
  the style of the existing "Validator migration (RRB-F1)" note (lines
  102-111). **Outline:**
  > **Help custom renderers v2 (KI-040 closed).** A section renderer no
  > longer receives a `Help_Section` by value. Old:
  > `function (Section : Help.Help_Section; Width : Positive) return String_Type`.
  > New: `function (Document : Help.Help_Document; Section : Help.Section_Index) return Aclida.Terminal.Terminal_Buffer`.
  > Read the section through `Help.Kind_Of`, `Help.Title_Of`, `Help.Text_Of`,
  > `Help.Group_Count`, `Help.Entry_Count`, `Help.Entry_At`, …; the width is
  > `Help.Document_Width`; the framework's own rendering of a section is
  > `Help.Renderer.Render_Section`. Return `Aclida.Terminal.Plain (Text)` for
  > plain text, `Styled`/`&`/`Append_Newline` for styled text — never splice
  > ANSI into a `String_Type`. `Help_Section`, `Section_Group`, `Group_List`
  > and `Definition_List` are no longer public; `Help.Layout` keeps the
  > `String_Type` primitives (`Word_Wrap`, `Hanging_Wrap`, `Wrap_Lines`,
  > `Pad_Right`, `Percent_Of`). The handle is valid for the duration of the
  > callback only.
* `docs/known-issues.md` — KI-040 status moves to "fixed (v2, ADR-0036)" at
  implementation; the design pointer is added now.
* `docs/architecture/03-building-blocks.md` — Help block updated (planned
  surface marked as proposed until implementation).
* `docs/tech-specs/help-pipeline-redesign.md` — amendment pointer (done with
  this document).
* LLR impact for the `llr` task (no requirements are edited by this task):
  `llr_12_help.3` and `llr_12_help.1` `meta.decision` notes gain the v2
  sentence; OQ4 proposes one derived statement for the 8 KiB bound.

### 10.3 Order of implementation (input to the `plan` task)

1. `Aclida.CLI.Help` spec: index subtypes, queries, `Renderer_Func` v2, IR
   types to the private part; body: queries.
2. `Aclida.CLI.Help.List_Layout` (private child) with the two moved
   primitives; `Help.Layout` trimmed; `Help.Renderer` body re-pointed;
   `Render_Section` public.
3. `Help.Renderer.Render`: override call site materialises the buffer.
4. Builder: in-place construction (OQ3) — may be step 3b or a separate line.
5. Seams v2, tests migrated (§9.2), new tests, probes (§9.3, §9.4).
6. `help_demo`, docs, LLR decision notes, `.pot` regeneration check
   (`tools/i18n_extract/scripts/regen_pot.sh --check` — no msgid changes
   expected, only `#:` line references).
7. Gate: `gmake test`, `run-all-backends.sh` (all five, with the probes),
   `tools/run_e2e.sh --all-backends`, `gmake trace-check`, `tools/prove.sh cli`
   (still red per KI-039; **no new** unproved check on the new units beyond
   the recorded access-type reads).

## 11. Is an IR size reduction also needed?

**No, not for the contract.** After v2 an application cannot name, declare,
receive or return any object larger than 8 KiB from the help subsystem; the
12–31 MB IR lives on the heap behind the handle and is reached only by
reference. The internal sizes become a memory-footprint and construction-cost
concern of the library, not a safety property of the extension contract.

Recorded for a later, separate decision (`docs/improvement-backlog.md`
candidate "HELP-IR-SLIM"): replacing the inline bounded `Definition_List` /
`Group_List` by `SPARK.Containers.Formal.Unbounded_Vectors` (as
`Allowed_Value_Details` already is) would shrink a built document to its
actual content (tens of KB), remove the heaviest-variant cost and make the
builder's heap temporaries moot. The facade's contracts are representation-
independent (`Post` bounds are the configuration constants either way), so
that change would not touch the public surface. The builder temporaries leak
(§5.10) is the one internal item v2 should not leave behind (OQ3).

## 12. Open questions

### OQ1 — Emission form of the callback (structural; recommendation: **(b)**)

| Option | Signature | Pros | Cons |
|---|---|---|---|
| (a) `String_Type` return | `… return String_Type` | smallest diff from v1; no `Aclida.Terminal` in the callback's `with` list | ambiguous about ANSI: a styled custom renderer must splice escapes via the legacy `Aclida.Style.Render` (ADR-0019 anti-pattern), breaking wide backends; a **second** signature change is needed when the renderer migrates to spans (violates G6) |
| **(b) `Terminal_Buffer` return** | `… return Aclida.Terminal.Terminal_Buffer` | styled and ANSI-free by construction (G4); survives the ADR-0019 migration unchanged (G6); a plain renderer costs one `Plain (…)`; matches clap's `StyledStr` and ADR-0019 Option A | custom renderers `with Aclida.Terminal`; until the default renderer migrates, `Render_Section` returns an unstyled buffer (§5.5 interim) |
| (c) streaming | `procedure (Document; Section; Sink : aliased in out Aclida.Terminal.Terminal)` | zero output copies; same shape as the injected-sink `Run` (FUNC-CMD-022); click/cobra precedent | ADR-0019 Option C, rejected there for the renderer: output stops being a value, so `Generate_Help return String_Type` must open a Capture sink inside (an `Open` with side effects, colour resolved by the sink, `Capture + Auto` = no colour); the framework cannot post-process or measure a section; tests inspect only through capture; `Terminal` has unknown discriminants, so a callback cannot create a scratch sink |

### OQ2 — Fate of `Help.Layout` (structural; recommendation: **(a)**)

| Option | Shape | Pros | Cons |
|---|---|---|---|
| **(a) split** | `Help.Layout` public with the `String_Type` primitives; list primitives to the private child `Help.List_Layout` | applications keep in-crate wrapping helpers (no new `aclida_reflow` dependency, no ADR); the list primitives are unreachable to applications; renderer and seams reach them as siblings | one more (private) unit; the layout tests for lists go through a seam fixture |
| (b) `Help.Layout` entirely private | `private package Aclida.CLI.Help.Layout` | one unit, nothing moves | applications lose `Word_Wrap` / `Pad_Right` unless `aclida_reflow` is added to `aclida_cli` (needs an ADR) or the seam re-exports them (test-only); every layout test needs the seam |
| (c) keep lists public, pass by `access constant` | `Measure_Definition_Width (Entries : not null access constant Definition_List; …)` | explicit by-reference without moving code | an application can still declare a 47–121 KB `Definition_List` and a 754 KB–1.9 MB `Group_List`; contradicts G1's spirit and A23's "invalid states impossible" |

### OQ3 — Scope of the builder-temporaries fix (scope; recommendation: **(a)**)

| Option | Pros | Cons |
|---|---|---|
| **(a) inside v2, via in-place construction (§5.10)** | structural fix (no temporaries at all), done while the builder is already open; removes the last by-value `Help_Section` passing inside the library too | widens the v2 diff into the builder; the review must check every `Build_*_Section` |
| (b) separate remediation line before v2 (explicit `Unchecked_Deallocation` of every temporary, live-counter tests) | small, reviewable alone; ships first | adds ~30 `Free` calls and exception handlers that in-place construction then deletes; two passes over the same code |
| (c) record only (KI-041), fix post-release | zero scope change | a leak of tens of MB per `--help` stays in the pre-release tree and in every long-running embedder; the test suite leaks hundreds of MB per run |

### OQ4 — Requirement for the 8 KiB bound (requirements; recommendation: **yes**)

Add one derived LLR under `hlr_4_cli_help.2` (customisation), verification
`test` (the positive compile probe), text in EARS form: *"The framework shall
not pass or return, through any public help extension contract, an object
larger than 8 KiB on any supported string backend; the help document shall be
reachable from an extension only through its owning handle."* It gives the
compile-probe gate a statement to `--@covers` and records the threshold
(8192 bytes) as a requirement rather than a script constant. Alternative:
keep the bound as a tech-spec/test property only (no LLR) — simpler, but the
trace gate then has nothing to tie the probe to.

## 13. Traceability

| Requirement | Section(s) | What changes |
|---|---|---|
| `llr_12_help.3` (FUNC-HELP-004, custom renderers) | §4.3, §5, §9, §10 | the override contract becomes the pull facade; `Set_Section_Renderer` family unchanged in name |
| `llr_12_help.1` (FUNC-HELP-001, IR / handle) | §4.1, §5.10, §11 | IR records private; in-place construction |
| `llr_12_help.2` (FUNC-HELP-002, terminal rendering) | §5.5, §5.7 | `Render_Section`; override output materialised through `Aclida.Terminal` |
| FUNC-CMD-022 (injected sinks, ADR-0013) | §5.7 | unchanged; emission limitation noted |
| ADR-0019 (terminal output abstraction) | §5.7, OQ1 | `Terminal_Buffer` as the callback value; Option C rejection reaffirmed for the extension contract |
| ADR-0003 (SPARK ladder) | §6 | contracts on the spec, Silver target on bodies, debt under KI-039 |
| KI-040 | whole document | closed by implementation of this spec |
