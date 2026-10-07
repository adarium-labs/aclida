# Technical Specification: Man Page Generation (`aclida-man` External Tool)

**Requirements:** FUNC-MAN-001..027, REQ-MAN-001..016 (`docs/requirements/man-pages.sdoc`;
FUNC-MAN-001..027 and REQ-MAN-001..008 Approved at the 2026-09-24 Phase 1 gate, REQ-MAN-009..016
Draft); consumes REQ-IRJSON-001..021
(`docs/requirements/02-functional/cli/command-ir-json-dump.sdoc`)
**Roadmap:** MAN-PAGE-GEN (T3 doc band)
**Date:** 2026-09-24 (revised 2026-10-03: dialect `aclida-2`, ADR-0033, and the rendering of the
new facets, REQ-MAN-012..016)
**Status:** Implemented (roadmap MAN-PAGE-GEN done)

> **Naming note (2026-10-03).** This document was written before ADR-0025 / ADR-0028. The
> shipped crate is the generic tool `libs/docgen` (Ada root `Aclida_Docgen`, binary `aclida-doc`,
> `--format man|markdown`); the identifiers `aclida-man`, `Aclida_Man.*` and `libs/man` below are
> the historical names of the same units (`Aclida_Docgen.Man_Renderer`, `Json_Reader`, `Model`, ...).
> The renderer decisions of this document are current; the shared-core decisions (decode-to-UTF-8
> model, format selector) live in `markdown-doc-generation.md`, which supersedes §3.3 and §3.4
> here. Section 4 (layout, facet matrix) is the single source of truth for the man renderer.

---

## 1. Overview

`MAN-PAGE-GEN` ships **`aclida-man`**, an external, schema-only tool crate that renders groff
`man(7)` pages from the **Command IR JSON dump document** (ADR-0023, ADR-0033; envelope
`"opencli": "0.1"`, `"schema": "aclida-2"` — the strict gate accepts nothing else, REQ-MAN-001).
The distribution shape is fixed by ADR-0024 (Option C): the tool consumes only the dump
document — via the pipe recipe `myapp __dump-registry | aclida-man --output-dir man/` — and
MUST NOT import any `Aclida.CLI.*` unit; only the `libs/common` utilities crate is permitted
(REQ-MAN-002). The JSON reader is hand-rolled, strict, and purpose-built for the known
superset schema (REQ-MAN-001), mirroring the emitter's no-JSON-dependency decision. Because
the tool never touches Aclida public APIs, later extraction is a move, not a port.

New at this gate:

* **REQ-IRJSON-011 (Approved)** adds the root-only `info` member `"x-aclida-authors": [...]`
  (registration order, omitted when empty, uniform lowercase `\uXXXX` escaping) — the source
  facet for FUNC-MAN-020 (AUTHORS). The libs/cli-only code change of this feature is the
  emitter facet + tests (§2).
* **Pure-ASCII ROFF output** (REQ-MAN-004) is the accepted reading of FUNC-MAN-014: non-ASCII
  content is preserved at the ROFF level via groff Unicode character escapes. The mechanism
  is decided in §3.3 (escape-to-escape translation without decoding).
* **Subcommand cross-reference layout** (FUNC-MAN-010 vs FUNC-MAN-019, delegated by the gate):
  child pages in a dedicated `.SH SUBCOMMANDS` section; `SEE ALSO` carries parent + sibling
  refs + caller-supplied extras; no entry duplicated across both sections (§4.3).

SPARK: none — the tool is a string-heavy executable (`SPARK_Mode (Off)` everywhere;
roadmap `spark_level: none`). Errors still follow the Result pattern, no exceptions. No new
external dependencies. Output is deterministic and golden-pinnable (FUNC-MAN-015, REQ-MAN-004).

### 1.1 Architecture and Data Flow

```
stdin / --input FILE             aclida-man process
      |                                 |
      v                                 |
  [dump bytes] --(pure-ASCII UTF-8)--> Json_Reader.Read
                                         |  strict, schema-aware, path-precise errors
                                         |  Result (Model | Error), no exceptions
                                         v
                                    Dump_Model (command tree: options, arguments,
                                         exit codes, env facets, authors, topics)
                                         |
                                         v
                                    Renderer.Render_Tree (Model, Tool_Options)
                                         |  one Page per non-hidden command,
                                         |  depth-first in registration order
                                         v
                                    Page vector (filename, roff bytes)
                                         |
                                         v
                                    Writer.Write_Pages (output-dir, pages)
                                            exit 0 | 1 usage | 2 dump | 3 I/O
```

Two-phase design (parse to model, then render) is chosen over streaming render:

* The reader is the one place that understands JSON + schema strictness; the renderer is the
  one place that understands man(7) — neither interleaves the other's concerns.
* The renderer needs random access to the tree for the inherited-options ancestor walk
  (FUNC-MAN-026), filename collision detection, and cross-reference sets — a model makes
  those trivial and provably deterministic.
* Dump documents are small (tens of KB); holding one model costs nothing and keeps memory
  bounded by document size, not I/O chunking.

Single-pass streaming was rejected: it would force the reader to know rendering order and
duplication rules, and would make path-precise schema diagnostics harder (errors surfacing
mid-render).

## 2. Affected Packages

| Package / file | Change |
|---|---|
| `libs/man/` — **NEW Alire tool crate** (binary name: `aclida-man`) | This spec: §4 design, §11 packaging |
| `libs/cli/src/aclida-cli-command-serialization.adb` | **Only libs/cli change** — REQ-IRJSON-011 emitter facet: `Dump_Input` gains a bounded authors feed (exactly like `App_Version`/`Env_Prefix`, because `Authors` lives on `Root_Command` and this package must not `with` it); `Serialize_To_JSON` emits `"x-aclida-authors"` in the root `info` object when non-empty. Registry/`Command` APIs untouched; `Root_Command` stays un-withed (the `__dump-registry` handler feeds `Get_Authors` order) |
| `libs/cli/src/aclida-cli-command-serialization.ads` | `Make_Dump_Input` gains an authors parameter; `Dump_Input` record extension; doc updates. NOTE: existing goldens do **not** drift — with zero authors the facet is omitted, so the pinned two-command golden document stays byte-identical |
| `libs/cli/tests/src/aclida_command_serialization_tests.adb` | New AUnit tests: authors facet present / registration order / omission-when-empty / REQ-IRJSON-009 escaping parity. No existing golden edits needed (see above) — showcase_app (which calls `Add_Author` twice today) is the end-to-end vehicle |
| `libs/cli/examples/doc_producer_demo/` | **NEW** purpose-built multi-subcommand producer example (own `.gpr` + `alire.toml`, examples pattern per REQ-MAN-003): ancestor options for inheritance, help topics (`M.Topic`), env bindings in all shapes (prefix-derived, explicit, sensitive), declared exit codes, categories, deprecations, hidden command/options. Its `__dump-registry` output feeds the tool's golden fixtures and doubles as the shared vehicle for MARKDOWN-DOC-GEN (REQ-MAN-006) |
| `docs/architecture/03-building-blocks.md` | External-tool crate note (Tier 3 doc band) |
| `existing/frameworks-analysis/roadmap.json` | MAN-PAGE-GEN status transitions via `tools/roadmap.ts` |

Zero impact otherwise: help pipeline, parser, completion, hooks — no other `libs/cli` unit
changes. `meta/aclida` does NOT include the tool crate (REQ-MAN-003).

## 3. Type Design

### 3.1 Tool Result types (no exceptions, Result pattern)

`Aclida.Results` (generic, `libs/common`) is instantiated locally per module with tool-local
types; no `Aclida.CLI` unit is involved. The generic itself depends only on
`Functional.Result`, so instantiating it does not pull `String_Type` into tool code.

```ada
   --  Aclida_Man.Errors
   type Error_Kind is (K_Usage, K_Invalid_Dump, K_Io);
   Max_Message : constant := 512;
   type Error_Record is record
      Kind        : Error_Kind := K_Invalid_Dump;
      Message     : String (1 .. Max_Message);
      Length      : Natural := 0;          --  meaningful part of Message
      Path        : String (1 .. 256);     --  document path, "$.command.commands[2]" style
      Path_Length : Natural := 0;
   end record;
   function Make_Error (Kind : Error_Kind; Msg : String; Doc_Path : String := "") return Error_Record;
```

Each fallible module instantiates once, e.g.
`package Parser_Results is new Aclida.Results (Success_Type => Model.Document, Error_Type => Error_Record);`
Messages are truncated to `Max_Message` by construction and never split a `\[uXXXX]` escape
(all builders append whole protected fragments).

### 3.2 Dump model (`Aclida_Man.Model`)

Purpose-built for the known `aclida-2` shape (REQ-IRJSON-002/003, ADR-0033), tolerant of
unknown `x-aclida-*` members (REQ-MAN-001). Text is `Ada.Strings.Unbounded.Unbounded_String`;
the tree uses access-chained nodes (arbitrary depth, no registry caps). The model below is the
**reader-facing subset** the renderers use; the authoritative declaration is
`libs/docgen/src/aclida_docgen-model.ads`. Members marked NEW are added by REQ-MAN-012..016
(the other facts are already read by the shipped reader):

```ada
   type Type_Value_Node is record               --  x-aclida-type.values[] (REQ-IRJSON-019)
      Value, Image : Unbounded_String;          --  input spelling (rendered), Ada image (not rendered)
      Aliases      : String_Vectors.Vector;
      Description  : Unbounded_String;
   end record;

   type Type_Facts is record                    --  x-aclida-type of a value holder
      Has_Type : Boolean := False;
      Kind     : Unbounded_String;              --  integer | modular | float | fixed_point | enumeration |
                                                --  string | boolean | boolean_presence
      Minimum, Maximum : Unbounded_String;      --  read; NOT rendered (the Allowed text carries them)
      Values   : Type_Value_Vectors.Vector;
      Case_Insensitive : Boolean := False;      --  NEW (REQ-MAN-013)
      Presence_Means   : Boolean := False;      --  NEW (REQ-MAN-014, presence-mode sentence)
   end record;                                  --  modulus/digits/delta/acceptsRadix/booleanForms/validators/
                                                --  string constraints: tolerated, not modelled (REQ-MAN-016)

   type Option_Node is record                   --  options[] (flags included)
      Name, Description    : Unbounded_String;
      Aliases              : String_Vectors.Vector;
      Required, Hidden, Inheritable, Builtin : Boolean;  --  Inheritable <- base "recursive"
      Has_Value, Value_Optional : Boolean;      --  holder present / holder "required": false
      Value_Max            : Natural;           --  holder arity max (absent = unbounded, ADR-0033 s8)
      Placeholder          : Unbounded_String;
      Value_Type           : Type_Facts;        --  holder x-aclida-type
      Occurrences          : Occurrence_Policy; --  x-aclida-occurrences
      No_Negation          : Boolean;           --  x-aclida-no-negation
      Has_Allowed          : Boolean;  Allowed_Text : Unbounded_String;  --  x-aclida-allowed (help text)
      Category_Name, Category_Description : Unbounded_String;
      Has_Env, Env_Allow_Empty, Sensitive : Boolean;  Env_Name : Unbounded_String;
      Deprecated           : Boolean;  Deprecation_Message : Unbounded_String;
      Default_Value, Default_Hint, Delimiters : Unbounded_String;
      Default_Values       : String_Vectors.Vector;  --  every declared default (string | array)
      Accepted_Values      : String_Vectors.Vector;  --  read, not rendered (REQ-MAN-016)
      Completion_Hint      : Unbounded_String;  Completion_Provider : Boolean;  --  read, not rendered
   end record;

   type Argument_Node is record                 --  arguments[] of a command (positionals)
      Name, Description    : Unbounded_String;
      Required, Hidden     : Boolean;           Arity_Min, Arity_Max : Natural;
      Has_Kind             : Boolean;  Kind : Unbounded_String;   --  <- x-aclida-type.kind
      Has_Env              : Boolean;  Env_Name : Unbounded_String;
      Default_Values       : String_Vectors.Vector;  Default_Hint : Unbounded_String;
      Allowed_Text         : Unbounded_String;  Value_Type : Type_Facts;
      Sensitive, Deprecated : Boolean;  Deprecation_Message : Unbounded_String;
      Category_Name, Category_Description : Unbounded_String;
   end record;

   type Environment_Node is record              --  x-aclida-environments[] (command-scoped, ADR-0032)
      Name, Description    : Unbounded_String;
      Default, Default_Hint, Allowed : Unbounded_String;  Default_Values : String_Vectors.Vector;
      Inheritable, Hidden  : Boolean;           --  <- "recursive", "hidden"
      Sensitive, Allow_Empty, Required : Boolean;
      Value_Type           : Type_Facts;        --  "type" (kind, values, caseInsensitive, presenceMeans)
      Category_Name, Category_Description : Unbounded_String;
   end record;

   type Constraint_Ref is record                --  NEW: argument reference {name, command?}
      Name, Command : Unbounded_String;         --  Command = "" for the root
   end record;

   type Constraint_Tree;                        --  NEW: condition / effect node (recursive, access-chained)
   --  Op : Unbounded_String (the dump's op string, kebab-case; unknown ops kept verbatim),
   --  Arg : Constraint_Ref, Args : Ref_Vectors.Vector, Value / Minimum / Maximum : Unbounded_String,
   --  Values : String_Vectors.Vector, Message : Unbounded_String, Of_Nodes : Tree_Ptr_Vectors.Vector

   type Constraint_Node is record               --  NEW: x-aclida-constraints[] of a node (REQ-IRJSON-021)
      Kind, Id, Message : Unbounded_String;     --  kind: mutually-exclusive | ... | value | rule
      Is_Warning        : Boolean;              --  severity "warning" (absent/"error" = False)
      Inheritable       : Boolean;              --  "recursive" (absent = False), ADR-0034
      Members           : Ref_Vectors.Vector;
      When_Tree, Then_Tree : Tree_Ptr;          --  null when absent
   end record;

   type Shortcut_Provider_Node is record        --  NEW: info.x-aclida-shortcuts.providers[]
      Name    : Unbounded_String;
      Entries : Shortcut_Entry_Vectors.Vector;  --  {Alias, Expansion tokens}; empty for a dynamic provider
   end record;

   type Command_Node is record
      Name, Description, Long_Description : Unbounded_String;
      Aliases              : String_Vectors.Vector;
      Hidden, Deprecated, Builtin : Boolean;    Deprecation_Message : Unbounded_String;
      Mode_Is_Direct, Mode_Is_Hybrid, Mode_Is_Topic : Boolean;   --  x-aclida-parsing-mode
      Category_Name, Category_Description : Unbounded_String;    --  command's own x-aclida-category
      Options              : Option_Vectors.Vector;       --  own, registration order
      Arguments            : Argument_Vectors.Vector;     --  own, registration order
      Environments         : Environment_Vectors.Vector;  --  standalone entries declared here
      Subcommands          : Command_Ptr_Vectors.Vector;  --  "commands", registration order
      Exit_Codes           : Exit_Code_Vectors.Vector;    --  declaration order
      Examples             : Example_Vectors.Vector;      --  x-aclida-examples
      Metadata             : Metadata_Vectors.Vector;     --  root only
      Constraints          : Constraint_Vectors.Vector;   --  NEW, declared on this node (ADR-0034)
      Env_Names            : String_Vectors.Vector;       --  DERIVED by the reader from x-aclida-env
      --  Documentation facts (ADR-0035, REQ-IRJSON-022), this command's page only:
      See_Also             : String_Vectors.Vector;       --  x-aclida-see-also, verbatim "name(S)" / "name"
      Files                : File_Vectors.Vector;         --  x-aclida-files {path, description}
      Standards            : String_Vectors.Vector;       --  x-aclida-standards
      Bugs, History        : Unbounded_String;            --  x-aclida-bugs, x-aclida-history
      Custom_Sections      : Custom_Section_Vectors.Vector;  --  x-aclida-custom-sections {title, content}
      Builtin_Role         : Unbounded_String;            --  x-aclida-builtin-role (read, not rendered)
      Unknown_X_Count      : Natural;                     --  tolerated unknown members (verbose)
   end record;

   type Document is record
      Opencli_Version, Schema_Version : Unbounded_String;  --  echoed strictly ("0.1" / "aclida-2")
      Title, Summary, Version         : Unbounded_String;  --  info block
      Env_Prefix_Present              : Boolean;           --  x-aclida-env-prefix (presence only)
      Authors                         : String_Vectors.Vector;   --  x-aclida-authors
      Epilogue                        : Unbounded_String;        --  x-aclida-epilogue
      Value_Providers                 : String_Vectors.Vector;   --  NEW, precedence order
      Shortcut_Providers              : Shortcut_Provider_Vectors.Vector;  --  NEW, chain order
      Has_Shortcuts                   : Boolean;                 --  NEW
      Description                     : Unbounded_String;        --  info.description (ADR-0035)
      License                         : License_Facts;           --  info.license {name, identifier?, url?}
      Contact                         : Contact_Facts;           --  info.contact {name?, url?, email?}
      Man                             : Man_Defaults;            --  info.x-aclida-man (Section 0 = absent)
      Root                            : Command_Ptr;
   end record;
```

Reader rules for the documentation facts (ADR-0035, REQ-IRJSON-022): a wrong JSON type is a
reader error like any other member; a `license` without `name`, a `contact` with none of its
members, a file without `path`, a custom section without `title` or `content` are reader
errors; `x-aclida-man.section` outside 1..9 fails with "x-aclida-man.section must be a man
section from 1 to 9". Unknown members inside `license` / `contact` / `x-aclida-man` and the
file / custom-section objects follow §3.5 (warned, x-aclida-* silent). An unknown
`x-aclida-builtin-role` value is kept with a warning; an `x-aclida-see-also` entry that
`Model.Parse_Page_Reference` (the one `NAME` / `NAME(S)` parser, shared with `--see-also`)
rejects is kept verbatim with a warning and rendered as a bare name.

Model text is **format-neutral decoded UTF-8** since ADR-0025 (the markdown tech spec §3.2-§3.4
supersedes the ROFF-protected-ASCII model of §3.3 below). Tree helper queries live here too:
`Chain_Of` (root..node ancestor chain for inherited-option walks), `Visible_Subcommands`,
`Option_Value_Placeholder` / `Argument_Placeholder` (holder name upper / `VALUE` fallback), and
(NEW) `Constraints.Page_Constraints` (the constraints in scope on a page's command:
`recursive` ones of the ancestors, root first, then its own; a reference `{name, command?}`
is resolved against the tree for the hidden check, §4.3 CONSTRAINTS, ADR-0034). The reader
**derives** `Env_Names` and propagates the root's built-in recursive `--help` into the own options
of every descendant (REQ-MAN-007, FUNC-MAN-026): the dump carries no roll-up.

### 3.3 UTF-8 strategy — escape-to-escape translation without decoding (gate decision)

**Chosen: escape-to-escape translation** in the reader's string scanner. The alternative —
decode to code points (UTF-8 bytes under the standard backend), then re-encode to
`\[uXXXX]` at emit — was rejected because it adds a UTF-8 decode/encode state machine and a
byte↔code-point round trip for zero output difference: the output is pure ASCII either way
(REQ-MAN-004).

Mechanism. Per REQ-IRJSON-009 the dump is pure-ASCII JSON whose non-ASCII content is
uniformly emitted as lowercase `\uXXXX` escapes (surrogate pairs for astral code points).
The reader's string scanner therefore translates JSON escape text directly to
ROFF-protected text, **never decoding to characters**:

| JSON input | Reader action | Model text |
|---|---|---|
| short escapes `\b \f \t \n \r` | structural decode | LF/HT bytes (§4.4); CR normalised → LF (`\r\n` → LF; lone `\r` → LF — line-ending normalisation, not a content change) |
| `\"` `\/` | decode literal chars | `"` / `/` |
| `\\` | decode literal backslash | `\\` (the escaped-literal form mandated by FUNC-MAN-013; §3.4 explains why this composes safely) |
| `\u0009` / `\u000a` / `\u000d` | parsed as the equivalent short escape | HT / LF / LF byte |
| other `\uXXXX` < 0x20, and `\u007f` | non-printable code point, kept losslessly | `\[uXXXX]` (groff diagnoses a missing glyph on text devices — visible, honest, lossless; cannot occur from the Aclida producer in practice) |
| `\uXXXX` = 0x20..0x7E | ASCII printable | literal pass-through |
| `\uXXXX` non-ASCII BMP (e.g. `\u00e9`) | direct transliteration, case preserved | `\[u00e9]` |
| `\uD83D\uDE00` (high + low surrogate pair) | pair combine: `0x10000 + (hi-0xD800)*0x400 + (lo-0xDC00)` — plain integer math on the hex digits, no UTF-8 anywhere | single `\[u1f600]` |
| lone surrogate (high without following low, or leading low) | — | **Result error** (schema violation; the producer never emits one) |
| raw bytes 0x20..0x7E | pass-through | that character |

* Astral resolution is exactly the surrogate-pair row above: adjacent `\uD8xx\uDcxx` folds
  to one `\[uXXXXX]` (up to six lowercase hex digits, mirroring the producer's lowercase
  normalisation). Groff ≥ 1.20 renders the named glyph `uXXXX` (groff_char(7)'s
  "caf\[u00E9]" Unicode fallback); six digits cover the whole astral range.
* **No-loss clause (FUNC-MAN-014):** every code point in the dump survives into a
  groff-renderable escape; nothing is dropped, replaced, or truncated. The only
  transformations are CR→LF line-ending normalisation and the `\[uXXXX]` rendering of
  non-LF/CR/HT control characters (which gain a *visible* representation).
* **Golden consequence (pinned in §10.3):** a dump string emitted as
  `"caf\u00e9 \ud83d\ude00"` must flow through the pipeline so the rendered page contains
  `caf\[u00e9] \[u1f600]` — one escape in, one escape out, no decode in between.

### 3.4 Escaping invariants (FUNC-MAN-013)

Exactly-once semantics by construction — no pass re-scans a previous pass's output for the
same rule:

1. **Reader** (`Aclida_Man.Roff_Escape.Protect_String`): JSON escape text → ROFF-protected
   model text (§3.3 table). After this pass, backslashes in model text appear only as `\\`
   (escaped literal) or as `\[uXXXX]` heads.
2. **Render side** (`Aclida_Man.Roff_Escape.Escape_Line`), applied per OUTPUT text line as
   the last step before buffering: every `-` → `\-`; then, after line assembly,
   `Aclida_Man.Roff_Escape.Guard_Line_Start` prefixes `\&` to text lines whose first
   character is `.` or `'` (groff's two control characters).

**Hyphen rule: escape ALL hyphen-minus in human-readable output** — the universal
FUNC-MAN-013 reading; the divergence from the workbench's narrower
`(^|[\s(|[])-(?=[\w-])` contextual rule is deliberate: under groff text typesetting a bare
`-` may become a MINUS sign on PostScript/PDF devices while `\-` is the hyphen-minus glyph,
one universal rule is trivially testable, and the render side never re-reads its own `\-`
insertions (composition safety). The workbench's narrower rule protects nothing the
universal rule harms — it only leaves prose hyphens unescaped (the minus-on-PDF hazard).
Tokens get the same treatment automatically since the rule is per-line:
`\fB\-\-verbose, \-v\fR` and `.BR showcase_app\-install (1)` match workbench golden
conventions.

**Backslash spelling `\\` (not roff-idiomatic `\e`):** the approved requirement text
(FUNC-MAN-013, REQ-MAN-006) fixes `\\`, and both render identically. Composition safety:
the render side never parses backslashes at all — it touches only `-`, line starts, and the
structural bytes the reader already produced — so `\\` cannot collide with `\[uXXXX]` or
later insertions. (The workbench uses `\e`; divergence documented, goldens pin `\\`.)

**Line-start guard scope:** text lines only — macro/control lines (`.SH`, `.TP`, `.TH`,
`.PP`, `.SS "..."`, `.IP \(bu 2`, `.RS/.nf/.fi/.RE`) are emitted on separate code paths
with fixed ASCII payloads, so body-text escapes can never corrupt macro syntax. A body line
starting with a protected escape (e.g. an accented word after reader protection) begins
with `\` — an escape, not a control character — and needs no guard.

### 3.5 Unknown-member policy (REQ-MAN-001 tolerance + strictness)

* Unknown `x-aclida-*` members: silently ignored (the extension namespace is open by
  design); counted for `--verbose` diagnostics.
* Unknown non-`x-aclida` members inside known objects: tolerated with a stderr warning
  (`aclida-man: warning: unknown member at <path>` — never fatal, schema drift within
  `aclida-2` must not break rendering, but must be observable).
* Known members with a wrong JSON type (e.g. `options: "x"`), missing envelope markers, or
  wrong marker values (`opencli`/`schema`): **hard Result error** carrying the document
  path (§7).
* Duplicate keys within one object: last value wins + `--verbose` warning (JSON producers
  here are single emitters; the warning keeps the discipline observable).

## 4. Interface Design

Crate root name: **`Aclida_Man`** — it is not part of the `Aclida.CLI` hierarchy (sibling
crate root, mirroring `Aclida`/`Aclida.Results` under `libs/common`). Files: flat `src/`,
dash-encoded, 120-col, Ada 2022, `pragma SPARK_Mode (Off)` throughout — no subdirectories.

### 4.1 Module decomposition

| File | Package / unit | Responsibility |
|---|---|---|
| `aclida_man.adb` | `Aclida_Man` (main procedure; no spec — exec-crate precedent `hello_world.adb`) | Thin glue: parse argv (§4.7), read input, reader → renderer → writer, map outcomes to exit codes (§7.2); `--help` |
| `aclida_man-errors.ads/adb` | `Aclida_Man.Errors` | `Error_Record`, `Make_Error`, shared `Aclida.Results` instantiation support, message/path builders |
| `aclida_man-model.ads` | `Aclida_Man.Model` | Dump model records (§3.2), tree helpers (ancestor chain, page queries), bounded vector instantiations |
| `aclida_man-json_reader.ads/adb` | `Aclida_Man.Json_Reader` | Hand-rolled strict JSON reader for `aclida-2` (the retired `aclida-1` marker is rejected, REQ-MAN-001): tokenizer + schema-aware parser; `Read (Data : String) return Parser_Result`; envelope gate; path-precise diagnostics; delegates string scanning to `Protect_String` |
| `aclida_man-roff_escape.ads/adb` | `Aclida_Man.Roff_Escape` | `Protect_String` (reader-side, §3.3), `Escape_Line` (universal `\-`), `Guard_Line_Start` (`\&` for `.`/`'`) — pure functions, prime unit-test seams |
| `aclida_man-roff.ads/adb` | `Aclida_Man.Roff` | Output buffer: control-line and text-line emitters, paragraph assembly from model text (LF semantics, §4.4), `.TH/.SH/.TP/.IP/.SS/.BR` helpers, verbatim/example blocks |
| `aclida_man-renderer.ads/adb` | `Aclida_Man.Renderer` | `Render_Tree`: one page per non-hidden command (registration order); per-section emitters (§4.3); inherited-option derivation; SEE ALSO composition; `--no-section` selection; `Section_Order` fixed table (FUNC-MAN-024 seam) |
| `aclida_man-filename.ads/adb` | `Aclida_Man.Filename` | Page-name/filename derivation per FUNC-MAN-011/021 (hierarchical separator, space→separator, collision detection); one name builder shared by refs + files so cross-references cannot drift from filenames |
| `aclida_man-options.ads/adb` | `Aclida_Man.Options` | Tool CLI surface (§4.7): argv parse, validation (section 1..9 subtype, separator charset, date shape, see-also syntax, suppression names), `Tool_Options` record, usage text |
| `aclida_man-writer.ads/adb` | `Aclida_Man.Writer` | The only I/O module: `Read_Input` (stdin or file), `Write_Pages` (create dir, LF-terminated files), Result-carried failures |

### 4.2 Page assembly contract (determinism hooks)

`Renderer` builds pages as line vectors; nothing reads wall-clock time, locale, process
identity, or unordered containers (registration/dump order everywhere; the only sorting is
the explicit alphabetical ordering of SEE ALSO refs, byte-wise with a stable tiebreak).
Two runs over the same dump + options are byte-identical (FUNC-MAN-015) — pinned by the
§10.2 determinism test.

### 4.3 Section layout and rendering rules (fixed order; ¶ = conditional on facet presence)

```
.\" banner | .TH | .SH NAME | .SH SYNOPSIS | .SH DESCRIPTION
| [.SH OPTIONS (+ .SS category groups)]¶
| [.SH OPTIONS INHERITED FROM PARENT COMMANDS]¶   (subcommand pages, FUNC-MAN-026)
| [.SH ARGUMENTS (+ .SS category groups)]¶ | [.SH CONSTRAINTS]¶ (REQ-MAN-012)
| [.SH SUBCOMMANDS]¶ | [.SH SHORTCUTS]¶ (root only, REQ-MAN-015) | [.SH ENVIRONMENT (+ .SS groups)]¶
| [.SH FILES]¶ (REQ-MAN-017) | [.SH EXAMPLES]¶ | [.SH EXIT STATUS]¶
| [.SH STANDARDS]¶ | [.SH HISTORY]¶ (REQ-MAN-017) | [.SH NOTES]¶ (root only, REQ-MAN-015)
| [.SH BUGS]¶ | [.SH "<CUSTOM TITLE>"]¶... (REQ-MAN-017) | [.SH METADATA]¶ (root only, REQ-MAN-015)
| [.SH AUTHORS]¶ (root page only; the contact closes it) | [.SH COPYRIGHT]¶ (root only, REQ-MAN-017)
| [.SH SEE ALSO]¶
```

`Section_Order` (FUNC-MAN-023 seam) = the declaration order of `Heading_Kind`, positions 1..22:
NAME, SYNOPSIS, DESCRIPTION, OPTIONS, OPTIONS INHERITED, ARGUMENTS, CONSTRAINTS, SUBCOMMANDS,
SHORTCUTS, ENVIRONMENT, FILES, EXAMPLES, EXIT STATUS, STANDARDS, HISTORY, NOTES, BUGS, custom
sections (`H_Custom_Sections`, one slot for all of them, registration order inside), METADATA,
AUTHORS, COPYRIGHT, SEE ALSO.

Rationale: the four mandatory sections lead in FUNC-MAN-008's order; the optional order
follows man-pages(7)'s canonical listing (OPTIONS < ARGUMENTS < ENVIRONMENT < EXIT STATUS
< EXAMPLES < AUTHORS < SEE ALSO) with `SUBCOMMANDS` inserted at clap_mangen's position,
AUTHORS before SEE ALSO (man-pages(7)), SEE ALSO last (also cobra's position). Sections
whose facets are absent are omitted entirely — no empty heads.

* **NAME** (FUNC-MAN-005): `<page name> \- <description>`; the name uses the token rule
  (all hyphens), the description comes from `description` (root fallback: `info.title`). A
  NAME line is never empty — makewhatis/whatis index it.
* **SYNOPSIS** (FUNC-MAN-006): page-name token; `[\fICOMMAND\fR]` appended when non-hidden
  subcommands exist; `[\fIOPTIONS\fR]` appended when the page has any visible options and
  the mode is not `direct`; then positional placeholders from `arguments[]`:
  `\fINAME\fR` when required (arity min > 0), `[\fINAME\fR]` when optional (clap_mangen's
  bracket convention — a documented divergence from the unbracketed workbench golden), a
  trailing `...` outside the italic when variadic (`\fIPATHS\fR...`, single ellipsis).
  Placeholder text derivation mirrors the workbench (strip non-name chars, uppercase,
  `VALUE` fallback); the producer's option value-holder name is the constant `VALUE`, so
  option placeholders are `\fIVALUE\fR` / `\fIVALUE\fR...`.
* **DESCRIPTION** (FUNC-MAN-007): `x-aclida-long-description` if present, else `description` (the
  requirement's prefer-long reading; the workbench prints both — divergence documented).
  Deprecated commands append `[deprecated]`, or `Deprecated: <deprecationMessage>` when a
  message is carried (workbench's option-level marking, raised to command level).
  On the ROOT page, when `info.x-aclida-value-providers` is non-empty, the last paragraph is
  the value-precedence sentence of REQ-MAN-015.
* **OPTIONS** (FUNC-MAN-008, REQ-MAN-009/010/013): `.TP` per visible own option, dump order.
  Head: short aliases first then the long name, bold (`\fB\-h, \-\-help\fR`; a flag without
  `x-aclida-no-negation` reads `\-\-[no-]name`); a value holder appends the italic bracketed
  placeholder `\fI<NAME>\fR` (`...` when variadic or repeatable; optional value
  `[=\fI<WHEN>\fR]`). Body: `(DEPRECATED: msg)` lead when a message exists, the description,
  then ONE annotation line in the help's canonical order — arity token (`(optional[, multiple
  values][, repeatable])`), `(values separated by ',')`, `[default: <x>]` (declared defaults
  joined by `, `, else the hint), `Allowed: <help text>` **or** the enumeration values block
  (below), `(case-insensitive)`, `[env: E[, sensitive]]` / `[sensitive value]`,
  `(deprecated)`.
  **Values block** (REQ-MAN-013): when an enumeration value carries a description or aliases the
  `Allowed:` token is replaced by `.RS 4` / `Allowed:` / per value a `.TP` with the bold `value`
  spelling and `description (aliases: a, b)` / `.RE` after the body paragraph (the help's
  detailed block). Ranges and string constraints are never re-derived from `x-aclida-type`.
  **Category grouping:** uncategorised options first (no `.SS`), then one `.SS "<name>"` group
  per category in first-encounter order.
* **OPTIONS INHERITED FROM PARENT COMMANDS** (FUNC-MAN-026): derived from the model tree —
  NOT the help renderer (schema-only rule). For each subcommand page: walk the ancestor
  chain nearest-ancestor-first, collect each ancestor's visible options carrying base
  `recursive: true` (REQ-IRJSON-017), de-duplicate by option name (nearest wins), then drop
  names covering the page's own options (the root's built-in `--help` is propagated by the
  reader into every descendant's own options). Flat list (no `.SS`, cobra-convention) with
  identical `.TP` formatting, after local OPTIONS.
* **ARGUMENTS** (picocli's `Arguments` section, workbench position; REQ-MAN-014): `.TP` per
  visible positional — italic placeholder head; body = `(DEPRECATED: msg)` lead, description,
  then one tail in the canonical order `(required)`, `(kind: <kind>)`, `[default: <x>]`,
  `Allowed:`/values block, `(case-insensitive)`, `[env: E[, sensitive]]`/`[sensitive value]`,
  `(deprecated)`. Positionals with `x-aclida-category` are grouped (`.SS`, ungrouped first).
* **CONSTRAINTS** (REQ-MAN-012, ADR-0034): a page lists the `x-aclida-constraints` entries in
  scope on its command: the `recursive` entries of each ancestor node, root first, then the
  entries of its own node, registration order (the ENVIRONMENT order of standalone entries);
  entries naming a hidden argument/command are dropped everywhere. One `.IP \(bu 2` bullet per
  entry: `[<id>: ]<sentence>[ (warning)]` (+ `Reported as: <message>` line). The sentence comes
  from one pure builder `Aclida_Docgen.Constraints.Describe` (relationship phrases + condition/effect phrase
  tables of REQ-MAN-012; unknown op -> `(not describable)`); the same builder is shared by the
  Markdown renderer through a format-neutral sentence-part model (reference / literal / text
  parts), so the two formats cannot drift. References bold, literals italic.
* **SUBCOMMANDS** (FUNC-MAN-010, gate layout): per non-hidden child, registration order:
  `.TP`, `.BR <child page name> (§)`, the child's description, then an
  `Aliases: a, b` plain-text line when the child declares aliases. Dedup rule: a child is
  referenced HERE, never in SEE ALSO. Alias names are listed as text, not `.BR` refs —
  alias pages are not generated, so alias refs would dangle (clap_mangen emits only real
  page refs; same reasoning).
* **ENVIRONMENT** (FUNC-MAN-016 + REQ-MAN-007): entries = the page's EFFECTIVE option set
  (own + inherited, own first, ancestor-chain order), in encounter order:
  `.TP \fBNAME\fR` with the name VERBATIM from `x-aclida-env` — never re-derived, re-cased,
  or re-prefixed (the dump already carries effective, prefix-resolved names;
  REQ-MAN-007 forbids re-derivation) — plus body `Read as the fallback value for
  \fB--flag\fR.` and ` Empty values allowed.` when `x-aclida-env-allow-empty` is set.
  Order: standalone entries in scope (`x-aclida-environments[]`, FUNC-ENV-014: inheritable
  ones of each ancestor, root first, then the page's own; hidden skipped), own option-bound
  rows, own positional-bound rows, inherited option-bound rows, then env names derived by the
  reader from `x-aclida-env` and not yet covered (bare-name entries); one entry per name, first
  wins. Sensitive options contribute their names like any other — sensitivity governs runtime
  value redaction, not documentation. **Standalone entry body** (REQ-MAN-014): description,
  `(required)`, `(kind: <kind>)`, `[default: <x>]`, `Allowed:`/values block,
  `(case-insensitive)`, `[sensitive value]`, `Empty values allowed.`, and for a
  `boolean_presence` type the presence-mode sentence. Categorised standalone entries are
  displayed last, in `.SS "<category>"` groups (scope/first-wins decided before display).
* **EXAMPLES** (FUNC-MAN-017, `x-aclida-examples`, REQ-IRJSON-016): per example a `.TP` entry —
  the command line in bold on its own text line (never a macro argument, quotes stay literal),
  then the description paragraph. (Produced by all current producers; no longer dormant.)
* **SHORTCUTS** (REQ-MAN-015, root only, after SUBCOMMANDS): `Shortcut providers, consulted in
  this order: p1, p2.`; per provider with `entries` a `.SS "Provider <name>"` and per entry a
  `.TP` bold alias + `Expands to <root> <tokens>.`; entry-less (dynamic) providers are only
  named.
* **NOTES** (REQ-MAN-015, root only): the `x-aclida-epilogue` through the paragraph model, after
  EXIT STATUS. **METADATA** (root only, after NOTES): `.TP` per root `metadata` item, bold name,
  value body. Both precede AUTHORS.
* **EXIT STATUS** (FUNC-MAN-018 + REQ-MAN-008): `.TP` + bold code + description, declaration
  order; wholly omitted when `exitCodes` is absent (facts only, no invented defaults).
* **AUTHORS** (FUNC-MAN-020 + REQ-IRJSON-011 gate decision): root page ONLY — `.SH AUTHORS`,
  one `.PP`-separated entry per author string in registration order. `.TH` attribution
  stays derived from `--source`/`--manual` defaults and overrides (FUNC-MAN-012's five
  independent fields); clap_mangen's single-author `.TH` usage is noted but not followed
  (we carry N authors).
* **SEE ALSO** (FUNC-MAN-019 + REQ-MAN-008 + REQ-MAN-017 + gate layout): one `.BR` line
  alternating bold names and roman `(S),` tails (`a (1), b (2)`), alphabetically sorted
  (byte-wise by name, then section; a bare entry before a sectioned one of the same name),
  contents = parent page ref + all non-hidden SIBLING page refs (same parent, excluding self)
  + the page's `x-aclida-see-also` entries + caller `--see-also name(sec)` extras, deduped by
  name+section (an absent section is its own key: a bare dump `git` and `git(1)` are two
  entries). Every entry carries its own section (the last one too). A `--see-also NAME`
  without `--section` binds to the run's section (§4.5); a dump entry without a section
  (ADR-0035 section 0) and a dump entry the parser rejects are bare bold names with no section
  tail; a name with a space is a quoted argument. Child refs never appear here (gate rule: no duplication with
  SUBCOMMANDS). Present only when the combined set is non-empty (also on the root page).
* **Documentation facts** (REQ-MAN-017, ADR-0035), on the page of the command that declares
  them (no inheritance): **FILES** — `.TP`, the path in italic (`\fI<path>\fR`, man-pages(7)
  convention for file names), the description as body; **STANDARDS** — one `.PP`-separated
  paragraph per entry; **HISTORY**, **BUGS** — the text through the paragraph model;
  **custom sections** — `.SH "<TITLE>"`, the declared title with ASCII a-z upper-cased (man
  headings are upper case; other characters, non-ASCII letters included, are kept; LF/HT
  become spaces; `"` is `\(dq`), content through the paragraph model; the Markdown renderer
  keeps the title as declared. Root page only: the **contact** closes AUTHORS as a last
  `.PP` paragraph `Contact: <name> <<email>>, <<url>>` (declared members only; a contact
  alone opens AUTHORS); **COPYRIGHT** — `License: <name> (<identifier>), <<url>>`.
  `info.description` is the root long description: it is the fallback of the root
  DESCRIPTION, never a second paragraph. `x-aclida-builtin-role` is read, not rendered.
* **Topic pages** (REQ-MAN-006): a `x-aclida-parsing-mode: "topic"` command renders through the SAME
  pipeline — it is a first-class page (deliberate divergence from cobra, which skips
  help-topic commands: our topics are dump-named commands). Fact-driven effects fall out:
  topics declare no options/arguments, so no OPTIONS/ARGUMENTS/SUBCOMMANDS sections appear,
  and their `x-aclida-long-description` (the body the help pipeline prints verbatim) becomes the
  DESCRIPTION body. No special-casing — pinned by the topic golden.

### 4.4 Paragraph model (mirrors the workbench `toBlocks` semantics)

Model text splits on blank lines (`LF [space/tab] LF`) into paragraphs; a paragraph whose
lines all start with space/tab is verbatim (`.RS 4`/`.nf`/`.fi`/`.RE`, lines escaped per
§3.4; embedded HT preserved); otherwise plain lines with `.PP` separators. Three or more
consecutive blank output lines collapse to one; every page ends with exactly one LF.

### 4.5 `.TH` fields (FUNC-MAN-012)

`.TH <title> <section> "<date>" "<source>" "<manual>"` — five fields, each configurable:

| Field | Default |
|---|---|
| title | root page: upper-cased root command name; subcommand pages: upper-cased qualified page name (whatis-correct, cobra precedent; the workbench instead uses the constant app title — divergence favouring `apropos` quality). `--title` > `info.x-aclida-man.title` override the root page only |
| section | `--section` (given on the command line, `Tool_Options.Section_Given`) > `info.x-aclida-man.section` > 1 (Section_Number subtype 1..9, FUNC-MAN-009); `Man_Renderer.Effective_Section` |
| date | `--date` (YYYY-MM-DD) > `SOURCE_DATE_EPOCH` (seconds → UTC date; an invalid value is a usage error, because silently falling back would break reproducibility) > today (UTC) |
| source | `--source` > `info.x-aclida-man.source` > `<info.title>[ <info.version>]` |
| manual | `--manual` > `info.x-aclida-man.manual` > `<info.title>` |

Precedence (ADR-0035, REQ-MAN-017): an explicit option overrides the dump's `x-aclida-man`
member, which overrides the derived default; an empty option value counts as not given.
Every cross-reference (`.TH` section, filenames, all same-run `.BR` sections, the bare `--see-also`
extras) uses the same effective section number (FUNC-MAN-009's same-run rule); a
`--see-also NAME` without `--section` is marked `Bound_To_Run_Section` at parse time and binds
to the effective section at render time. Leading `.\` banner line: fixed ASCII
`.\" Generated from the Command IR JSON dump by aclida-man; do not edit.`

### 4.6 Facet → rendering matrix (`aclida-2`)

Every key of the `aclida-2` dump (ADR-0033) appears here: **R** = rendered, **read** = read by the
strict reader and not rendered (explicit non-goal, REQ-MAN-016), **tol** = tolerated unknown
`x-aclida-*` member. Consumed rows are the tool's behavioural contract. Last column = requirement.

| # | Dump key | Decision | Req |
|---|---|---|---|
| 1 | `opencli`, `schema` | strict envelope gate; only `"aclida-2"` accepted (`aclida-1` rejected) | REQ-MAN-001 |
| 2 | `info.title` | `.TH` manual/source defaults; root NAME fallback | FUNC-MAN-012 |
| 3 | `info.summary` | not consumed (redundant with root `description`) | — |
| 4 | `info.version` | `.TH` source default suffix | FUNC-MAN-012 |
| 5 | `info.x-aclida-env-prefix` | not consumed (names already effective) | REQ-MAN-007 |
| 6 | `info.x-aclida-authors` | R: `.SH AUTHORS`, root only | FUNC-MAN-020 |
| 7 | `info.x-aclida-epilogue` | R: `.SH NOTES`, root only | REQ-MAN-015 |
| 8 | `info.x-aclida-value-providers` | R: value-precedence paragraph ending the root DESCRIPTION | REQ-MAN-015 |
| 9 | `info.x-aclida-shortcuts` | R: `.SH SHORTCUTS`, root only (static entries `.SS`/`.TP`; dynamic providers named) | REQ-MAN-015 |
| 10 | `info.x-aclida-unknown-params`, `-collected-argument-warning`, `-conflict-strategy`, `-variadic-terminator` | read/tol, not rendered (engine tuning; help parity) | REQ-MAN-016 |
| 11 | `info.x-aclida-hooks` | tol, not rendered (internal extension points) | REQ-MAN-016 |
| 12 | `command.name` | page names, filenames, NAME, `.TH` titles, SYNOPSIS token | FUNC-MAN-005/011 |
| 13 | `command.description` | NAME text; DESCRIPTION fallback; SUBCOMMANDS text | FUNC-MAN-005/007 |
| 14 | `command.x-aclida-long-description` | R: DESCRIPTION body (preferred); topic body | FUNC-MAN-007 |
| 15 | `command.aliases` | SUBCOMMANDS `Aliases:` line | FUNC-MAN-010 |
| 16 | `command.hidden` | page excluded | FUNC-MAN-004 |
| 17 | `command.x-aclida-deprecated` / `-deprecation-message` | DESCRIPTION `[deprecated]` / `Deprecated: <msg>` | FUNC-MAN-007 |
| 18 | `command.x-aclida-parsing-mode` | `direct` suppresses `[OPTIONS]` in SYNOPSIS; `topic` = first-class page, no special case | FUNC-MAN-006, REQ-MAN-006 |
| 19 | `command.x-aclida-category` | not consumed by man (SUBCOMMANDS is ungrouped) | — |
| 20 | `command.x-aclida-builtin` | not marked: built-ins render like any command/option | REQ-MAN-016 |
| 21 | `command.x-aclida-unknown-params` / `-collected-argument-warning` (overrides) | not rendered | REQ-MAN-016 |
| 22 | `command.commands[]` | recursion + SUBCOMMANDS + SEE ALSO (parent/siblings) | FUNC-MAN-004/010/019 |
| 23 | `command.options[].name`, `aliases`, `description`, `required`, `hidden` | OPTIONS head/body; filtered when hidden | FUNC-MAN-008, REQ-MAN-009 |
| 24 | `options[].group` | not consumed (help grouping id) | — |
| 25 | `options[].recursive` | inherited-options derivation (ancestors carrying it) | FUNC-MAN-026 |
| 26 | `options[].arguments[0]` (holder: `name`, `required:false`, `arity`) | placeholder `<NAME>`, optional value `[=<NAME>]`, `...` when max > 1 or absent (unbounded) | REQ-MAN-009/010 |
| 27 | `options[].arguments[0].x-aclida-type` | R only for `values` details and `caseInsensitive`; `kind` not rendered for options; rest read/not rendered | REQ-MAN-013/016 |
| 28 | `options[].arguments[0].acceptedValues` | read, not rendered (duplicates Allowed / values) | REQ-MAN-016 |
| 29 | `options[].arguments[0].x-aclida-delimiter`, `-delimiter-alternatives` | `(values separated by ',')` | REQ-MAN-010 |
| 30 | `options[].x-aclida-implicit-value`, `-word-capture` | read, not rendered | REQ-MAN-010 |
| 31 | `options[].x-aclida-default` (string / array / `""`) | `[default: a, b]`; `""` = no token | REQ-MAN-009/014 |
| 32 | `options[].x-aclida-default-hint` | `[default: <hint>]` when no default | REQ-MAN-010 |
| 33 | `options[].x-aclida-allowed` | `Allowed: <text>` (or replaced by the values block) | REQ-MAN-009/013 |
| 34 | `options[].x-aclida-occurrences` | `...` suffix + `repeatable` token | REQ-MAN-009 |
| 35 | `options[].x-aclida-no-negation` | suppresses `--[no-]name` | REQ-MAN-009 |
| 36 | `options[].x-aclida-env`, `-env-allow-empty` | `[env: E]`; ENVIRONMENT row (+ `Empty values allowed.`) | REQ-MAN-007/009 |
| 37 | `options[].x-aclida-sensitive` | `[env: E, sensitive]` / `[sensitive value]` | REQ-MAN-009 |
| 38 | `options[].x-aclida-deprecated` / `-deprecation-message` | `(deprecated)` / `(DEPRECATED: msg)` lead | REQ-MAN-009 |
| 39 | `options[].x-aclida-category` | `.SS` groups, uncategorised first | REQ-MAN-009 |
| 40 | `options[].x-aclida-completion-hint`, `-completion-provider` | not rendered (completion facets) | REQ-MAN-016 |
| 41 | `options[].x-aclida-builtin` | not marked | REQ-MAN-016 |
| 42 | `arguments[].name`, `description`, `required`, `arity`, `hidden` | SYNOPSIS placeholder; ARGUMENTS head/body | FUNC-MAN-006/008 |
| 43 | `arguments[].x-aclida-type.kind` | `(kind: <kind>)` in ARGUMENTS | REQ-MAN-014 |
| 44 | `arguments[].x-aclida-default` / `-default-hint` / `-allowed` | `[default: ...]`, `Allowed:`/values block, `(case-insensitive)` | REQ-MAN-013/014 |
| 45 | `arguments[].x-aclida-env`, `-sensitive`, `-deprecated(+message)` | `[env: ...]`, `[sensitive value]`, `(deprecated)` / `(DEPRECATED: msg)` | REQ-MAN-014 |
| 46 | `arguments[].x-aclida-category` | `.SS` groups in ARGUMENTS | REQ-MAN-014 |
| 47 | `arguments[].x-aclida-completion-hint`, `-completion-provider`, `acceptedValues` | not rendered | REQ-MAN-016 |
| 48 | `command.x-aclida-environments[]` (`name`, `description`) | ENVIRONMENT standalone rows (scope: ancestors' `recursive`, then own; `hidden` skipped) | REQ-MAN-009, FUNC-ENV-014 |
| 49 | `x-aclida-environments[].default`, `defaultHint`, `allowed`, `required`, `sensitive`, `allowEmpty`, `category`, `type` | entry tail: `(required)`, `(kind: ..)`, `[default: ..]`, `Allowed:`/block, `(case-insensitive)`, `[sensitive value]`, `Empty values allowed.`; `boolean_presence` -> presence-mode sentence; `.SS` groups last | REQ-MAN-014 |
| 50 | `x-aclida-environments[].recursive` | scope selection | REQ-MAN-009 |
| 51 | `command.exitCodes[]` | EXIT STATUS `.TP` list | FUNC-MAN-018, REQ-MAN-008 |
| 52 | `command.x-aclida-examples[]` | EXAMPLES (`command` bold, `description`) | FUNC-MAN-017 |
| 53 | root `command.metadata[]` | `.SH METADATA` | REQ-MAN-015 |
| 54 | `command.x-aclida-constraints[]` (any node, `recursive`) | `.SH CONSTRAINTS` (constraints in scope on the page's command, ADR-0034; hidden dropped; English builder) | REQ-MAN-012 |
| 55 | `command.x-aclida-prerequisites[]` | not consumed (§8 R5) | REQ-MAN-016 |
| 55a | `info.description` | root DESCRIPTION fallback (never twice: it equals the root long description) | REQ-MAN-017 |
| 55b | `info.license` {`name`, `identifier`, `url`} | `.SH COPYRIGHT`, root only | REQ-MAN-017 |
| 55c | `info.contact` {`name`, `url`, `email`} | last AUTHORS paragraph, root only | REQ-MAN-017 |
| 55d | `info.x-aclida-man` {`section`, `title`, `source`, `manual`} | `.TH` / section precedence (§4.5) | REQ-MAN-017 |
| 55e | `command.x-aclida-see-also[]` | SEE ALSO entries of the page | REQ-MAN-017 |
| 55f | `command.x-aclida-files[]` | `.SH FILES` | REQ-MAN-017 |
| 55g | `command.x-aclida-standards[]` | `.SH STANDARDS` | REQ-MAN-017 |
| 55h | `command.x-aclida-history` / `x-aclida-bugs` | `.SH HISTORY` / `.SH BUGS` | REQ-MAN-017 |
| 55i | `command.x-aclida-custom-sections[]` | `.SH "<TITLE>"` each, after BUGS | REQ-MAN-017 |
| 55j | `command.x-aclida-builtin-role` | read, not rendered (built-ins keep their treatment) | REQ-IRJSON-022 |
| 56 | removed roll-ups (`x-aclida-envNames`, `x-aclida-categories`) | not in the dump; env-name list derived by the reader from `x-aclida-env` | REQ-MAN-007 |
| 57 | unknown `x-aclida-*` members | tolerated, ignored (counted in `--verbose`) | REQ-MAN-001 |
| 58 | `__dump-registry` node | never present (REQ-IRJSON-008) | — |

Type members `modulus`, `digits`, `delta`, `acceptsRadix`, `booleanForms`, `validators`, `minimum`,
`maximum` and the string-constraint members are read or tolerated and never rendered: the help's own
`x-aclida-allowed` text already carries the effective bounds (REQ-MAN-013/016).

### 4.7 Tool CLI surface (`Aclida_Man.Options`)

```
usage: aclida-man [options]

  --output-dir DIR     (REQUIRED) directory for generated pages (created if missing)
  --input FILE         read the dump from FILE instead of standard input
  --section N          man section 1..9 (default: x-aclida-man.section, else 1)  FUNC-MAN-009
  --separator S        filename/reference separator, default "-"             FUNC-MAN-011/021
  --title T            override the .TH title on the root page
  --source S           override .TH source (default "<title> <version>")
  --manual M           override .TH manual (default "<title>")
  --date YYYY-MM-DD    override .TH date (else SOURCE_DATE_EPOCH, else today UTC)   FUNC-MAN-012
  --see-also NAME(S)   caller-supplied SEE ALSO entry, repeatable (S in 1..9;
                       omitted section = the run's effective section, §4.5)   FUNC-MAN-019
  --no-section NAME    suppress one optional section; repeatable / comma-separated:
                       ENVIRONMENT, EXAMPLES, EXIT_STATUS, SEE_ALSO, AUTHORS, CONSTRAINTS, SHORTCUTS, NOTES, METADATA,
                       SUBCOMMANDS, FILES, STANDARDS, HISTORY, BUGS, CUSTOM_SECTIONS (every custom section),
                       COPYRIGHT (mandatory sections rejected -> usage error)   FUNC-MAN-023, REQ-MAN-017
  --verbose            surface unknown-member / tolerated-content warnings
  --help               usage text (exit 0)
```

Validation: section ∈ 1..9 (subtype); separator = 1..4 printable-ASCII chars, none of
`/ . \ SPACE` or control characters; `--date` matches `YYYY-MM-DD`; `--see-also` parses a
non-empty name + `(S)`; unknown flags/positionals are usage errors. `SOURCE_DATE_EPOCH`
parse failure is likewise a usage error (§4.5 determinism contract).

**Deferred by design** (could-priority requirements keep architecture hooks):

* FUNC-MAN-027 (`mdoc(7)`) — NO placeholder flag now; adding `--format man|mdoc` later is
  additive in a pre-release tool, and a no-op flag would invite scripts to rely on it
  before it renders anything. The package boundary (`Aclida_Man.Roff` vs the future
  `Aclida_Man.Mdoc`) is the seam.
* FUNC-MAN-022 (custom section injection) — deferred with a sketch: future
  `--inject-section before|after <NAME> --file F` reading a raw-roff/structured-text file,
  picocli-template-style; pass-through is caller-escaped except on explicit opt-in
  (FUNC-MAN-022's comment rule). Since ADR-0035 the application itself declares custom
  sections (`x-aclida-custom-sections`, rendered after BUGS, escaped like any model text);
  caller-side injection stays deferred.
* FUNC-MAN-023 (reordering) — suppression is implemented (`--no-section`); reordering is
  deferred with a concrete seam: the section order is a fixed, documented table
  (`Section_Order`) in `Aclida_Man.Renderer`, so a future `--section-order` is a list
  permutation validated against that table, not a redesign.
* FUNC-MAN-024 (i18n) — all English headings route through one `Heading` helper of
  constants in `Aclida_Man.Renderer`; a future locale parameter swaps that single lookup
  (picocli resource-bundle precedent; nothing foreclosed).

### 4.8 Sample rendering (shape illustration — `doc_producer_demo install` page excerpt)

```
.\" Generated from the Command IR JSON dump by aclida-man; do not edit.
.TH DOC_PRODUCER_DEMO 1 "2026-09-24" "doc_producer_demo 0.1.0" "doc_producer_demo"
.SH NAME
doc_producer_demo\-install \- Install a package snapshot
.SH SYNOPSIS
doc_producer_demo\-install [\fIOPTIONS\fR] \fITARGET\fR
.SH DESCRIPTION
Install a package snapshot
Long-form body text...
.SH OPTIONS
.SS "Output options:"
.TP
\fB\-\-verbose, \-v\fR
Increase verbosity
.TP
\fB\-\-target, \-t\fR \fIVALUE\fR
Snapshot target [env: DEMO_REGISTRY; default: stable]     <- env names VERBATIM (REQ-MAN-007)
.SH OPTIONS INHERITED FROM PARENT COMMANDS
.TP
\fB\-\-config, \-c\fR \fIVALUE\fR
Path to the demo configuration file
.SH SUBCOMMANDS
.TP
.BR doc_producer_demo\-install\-dry\-run (1)
Preview the install plan without writing
.SH ENVIRONMENT
.TP
\fBDEMO_REGISTRY\fR
Read as the fallback value for \fB\-\-target\fR.
.SH EXIT STATUS
.TP
.B 0
Install completed
.TP
.B 65
Target not found
.SH SEE ALSO
.BR doc_producer_demo (1), doc_producer_demo\-config (1)
```

The root page additionally ends with (REQ-IRJSON-011 / FUNC-MAN-020; two registered
authors, `.PP`-separated, subcommand pages omit the section):

```
.SH AUTHORS
Demo Maintainers
.PP
Demo Contributors
```

Byte-exact goldens live in the fixtures (§10.3); this excerpt is illustrative, not a pin.

## 5. SPARK Strategy

None. Every unit is `pragma SPARK_Mode (Off)` — string-heavy text processing, no proof
obligations (roadmap `spark_level: none`). The Result pattern (no exceptions) still holds
as a house rule; domain ranges are enforced by explicit subtypes (Section_Number 1..9,
bounded message/path lengths), so the design keeps most of SPARK's discipline at zero
gnatprove cost. libs/cli's SPARK surface is untouched (the REQ-IRJSON-011 facet lives
inside the existing `SPARK_Mode (Off)` serialization unit).

## 6. Dependencies

`libs/man` depends on exactly ONE project crate: **`aclida_common`** (manifest
`[[depends-on]] aclida_common = "*"` + `[[pins]]` path `../common`), used only for
`Aclida.Results`. Accepted consequences (documented in the crate README):

* `functional` enters the closure via `Aclida.Results` (an existing project dependency,
  not a new one). `anystrings` and friends also appear in the solution because
  `aclida_common`'s manifest declares them — but no tool unit compiles against them and
  the executable links none of that code (only the generic Result instantiation is used).
* A self-authored minimal Result record was considered and rejected: `Aclida.Results` IS
  the house pattern (REQ-MAN-001 names it); a second error-handling idiom in-tree costs
  more review effort than one transitive, unused-by-us dependency charges.
* No JSON library, no new external dependencies: the hand-rolled strict reader mirrors
  the emitter's no-JSON-dependency decision (ADR-0023) as REQ-MAN-001 requires.
* The no-coupling guarantee is structural: `aclida_man.gpr` never `with`s
  `aclida_cli.gpr`, so `Aclida.CLI.*` is not compilable from the tool at all
  (REQ-MAN-002's compile-level verifiability), enforced again by §10.5's closure check.

## 7. Error Handling

### 7.1 Error model

Result pattern end to end; no exceptions escape `main`. Every error prints one
`aclida-man: <message>[ at <document path>]` diagnostic to stderr and maps to an exit
code. Reader errors carry the document path (`$.command.commands[2].options[0]`
style) and, where feasible, the byte position; renderer/writer errors carry the page or
path involved.

### 7.2 The tool's own exit codes

| Exit | Meaning | Sources |
|---|---|---|
| 0 | pages written | — |
| 1 | tool usage error | bad flag/value, missing `--output-dir`, invalid `--section`/`--separator`/`--date`/`--see-also`/`--no-section`, unreadable input source, invalid `SOURCE_DATE_EPOCH` |
| 2 | invalid dump | malformed JSON; envelope violations; schema violations on known members (each a Result error carrying its `$.path`); output-filename collision |
| 3 | environment / write failure | output-dir creation failed, unwritable file, disk-full-class I/O |

(picocli's codegen tool uses 0/1/2 + a custom code — the same 0/1/2+custom shape.)

## 8. Risks and Open Questions

* **R1 (two-phase vs streaming — settled, §1.1).** Model-first costs one document-sized
  allocation; dumps are tens of KB, and the ancestor-walk/cross-ref/collision needs make
  the model pay for itself.
* **R2 (groff Unicode fallback range).** `\[uXXXX]` is documented for groff ≥ 1.20;
  pre-1.20 or exotic renderers may show fallback glyphs for unusual code points. Cons:
  mitigation is just the groff parse gate (§10.4) running under the developer's groff;
  modern groff covers the full range. Accept and monitor.
* **R3 (non-ASCII in command names).** With escape-to-escape, a command name carrying
  non-ASCII produces filenames/refs containing `\[uXXXX]` literally. Rationale: a single
  string representation (decode-just-for-filenames was rejected as a second representation);
  lossless, and groff renders the escape consistently in text. Pathological producer
  input; documented as accepted edge behaviour.
* **R4 (EXAMPLES) — resolved 2026-10-03.** The dump carries `x-aclida-examples`
  (REQ-IRJSON-016) and the section is rendered; nothing dormant remains.
* **R5 (prerequisites / constraints).** Constraints are now rendered (REQ-MAN-012, §4.3);
  `x-aclida-prerequisites` stays unrendered (matrix row 55, REQ-MAN-016).
* **R7 (constraint scope).** Resolved by ADR-0034 (2026-10-04): a page lists the constraints
  the runtime evaluates for its command (declaring node + `recursive`), so a global rule appears
  on every page and a command rule on its subtree only; covered by REQ-MAN-012 AC-5.
* **R8 (English phrase tables).** The CONSTRAINTS sentences are renderer constants (a FUNC-MAN-024
  localisation seam); a new `op` in the dump degrades to `(not describable)`, never to a
  guessed sentence.
* **R6 (binary naming).** gprbuild names executables after the main source
  (`aclida_man`); the required `aclida-man` comes from
  `package Builder is for Executable ("aclida_man.adb") use "aclida-man"; end Builder;`.
  A documented gpr attribute; verified once in Phase 6. Cosmetic risk only.

**Open question 1 (non-blocking, for the Phase 2 gate):** should `--see-also` extras
dedupe against auto refs by name+section (proposed — idempotent invocations) or append
verbatim? The spec assumes dedupe; a one-word maintenance confirmation seals it.

## 9. Framework Survey

Sources: `existing/frameworks/` (clap_mangen vendored; cobra doc; picocli codegen; click),
the repo analyses `raw_clap/5.3_Man_Page_Generation.md`,
`raw_cobra/4.1_Man_Pages.md`, `raw_picocli/8.1_Man_Page_Generation.md`,
`02_feature_catalog.md §9` (a placeholder survey — the raw analyses are the substance),
and the reference workbench (`existing/spec-cli/workbench`, read-only shape oracle).

* **clap (clap_mangen):** builds `man(7)` ROFF directly via the `roff` crate (the strongest
  precedent for ADR-0024's direct-roff approach). Five-field `.TH` (title = display name,
  section default `"1"`, date default empty, source default `<name> <version>`, manual
  default empty — §4.5 follows with fuller defaults). Its SYNOPSIS expands every option
  inline (`-s, --flag` bold, `<VAL>` / `[<VAL>]` italic; required → `<>`, optional →
  `[]` markers). We adopt its marker/bracket conventions but emit the `[OPTIONS]`
  placeholder (cobra/workbench style) because inline expansion bloats subcommand pages
  whose options are listed under OPTIONS anyway. Per-subcommand pages via `generate_to`,
  hidden subcommands skipped; `SUBCOMMANDS` section = `.TP name-sub(section)` + about
  lines; OPTIONS head `-s, --long <VALUE>` with `[default: ...]` appended and an
  `.RS`-wrapped body line for env bindings (our `[env: NAME]` annotation compresses the
  same fact); `AUTHORS` section from `Command::author()`. Escaping fully delegated to the
  roff crate.
* **cobra (cobra/doc):** markdown → md2man → roff. `GenManHeader` {Title, Section `"1"`,
  Date (SOURCE_DATE_EPOCH-aware), Source, Manual}; local OPTIONS plus **`OPTIONS INHERITED
  FROM PARENT COMMANDS` from `InheritedFlags` after the local block** (our FUNC-MAN-026
  layout is lifted verbatim); deprecated-with-message flags drop their shorthand;
  `EXAMPLE` section from `cmd.Example`; `SEE ALSO` = parent + children, alphabetically
  sorted, comma-joined; `GenManTreeOptions.CommandSeparator` = FUNC-MAN-021's knob;
  filename spaces → separator (FUNC-MAN-011 comment honoured). Cobra SKIPS help-topic
  commands when generating pages — we deliberately differ (topics are first-class dump
  commands; REQ-MAN-006 pins their pages). cobra duplicates child refs into SEE ALSO —
  our gate's no-duplication rule drops them (§4.3).
* **picocli (ManPageGenerator / picocli-codegen):** emits AsciiDoc for asciidoctor — a
  two-step pipeline that ADR-0024's direct-roff avoids. Sections `Options`, `Arguments`,
  `Commands`, `Exit status` (from `usageMessage().exitCodeList()` — our EXIT STATUS
  shape); hidden filtering throughout; template-directory customisation (the sketch behind
  our FUNC-MAN-022 deferral); standalone tool with exit codes 0/1/2 + custom (precedent
  for our 0/1/2/3); localization via resource bundles (FUNC-MAN-024 precedent); filename
  = `qualifiedName("-")` with whitespace → `_`.
* **click (click-man):** external PyPI generator (not vendored in the repo's click clone
  — itself evidence of the external-tool distribution model). It walks the click command
  tree emitting one roff page per command; the ecosystem story is uniform: NO framework
  emits roff from the shipping binary. `02_feature_catalog.md §9` records the same
  external-generator pattern across all surveyed frameworks.
* **Workbench (`existing/spec-cli/workbench/src/render/man.ts` + goldens):** the
  read-only conformance oracle. Adopted: banner + `.TH` line shape; NAME `name \- desc`
  with token-extracted hyphens; `[OPTIONS]`/`[COMMAND]` synopsis placeholders; `.SS`
  category groups with the uncategorised group unheaded; `Deprecated:` message paragraph;
  `.TP`-based OPTIONS/ENVIRONMENT/EXIT STATUS entries; AUTHORS root-only with `.PP`
  joins; 3-blank-line collapse + trailing newline. Divergences (each justified above):
  universal `\-` vs narrower rule; `\\` vs `\e`; long-only DESCRIPTION; bracketed optional
  positionals; `SUBCOMMANDS` naming (gate) vs the workbench's `.SH COMMANDS`; per-page
  `.TH` titles vs constant app title; SEE ALSO tree-derived vs the workbench's
  caller-facet-only list; `.nf`-block EXAMPLES vs `.TP`-style (FUNC-MAN-017's
  fixed-width wording); pure-ASCII `\[uXXXX]` output vs the workbench's raw-UTF-8
  passthrough (REQ-MAN-004).

## 10. Test Strategy (REQ-MAN-005 / REQ-MAN-006)

### 10.1 Fixture generation — real producers only

| Fixture dump | Producer | Notes |
|---|---|---|
| `test-data/dumps/showcase_app.json` | `showcase_app __dump-registry` (22+ KB today; gains `x-aclida-authors` with REQ-IRJSON-011) | end-to-end golden |
| `test-data/dumps/doc_producer_demo.json` | new producer example (multi-subcommand tree, ancestor options, topics, env in all binding shapes, exit codes, deprecations, hidden command + options, categories, authors) | the shared vehicle for MARKDOWN-DOC-GEN |
| `test-data/dumps/hello_world.json` | `hello_world __dump-registry` | root-only, mandatory sections only |

`scripts/regen_fixtures.sh` (tool crate, never wired into tests) rebuilds the producer
apps, runs their `__dump-registry` into the pinned files, and prints a diffstat;
committing a changed fixture is always a reviewed, explicit act (REQ-MAN-006's
no-automatic-overwrite rule). The producer example lives at
`libs/cli/examples/doc_producer_demo/` and is never part of the tool's gpr — the regen
script builds and invokes it.

### 10.2 Harness and suite layout

AUnit suite `tests/aclida_man_tests.gpr` + `alire.toml` (mirroring the
`libs/common/tests` harness shape: one harness main registering per-module suites), single
binary `bin/aclida_man_tests` invoked directly (never `alr run` — the multi-candidate
lesson does not apply to a single-binary crate, but direct invocation is pinned anyway).
Test groups:

1. **Reader units** — envelope gate, tree/order decode; escape identity corpus (short
   escapes, `\u0041` pass-through, `\u00e9` → `\[u00e9]`, `\ud83d\ude00` → `\[u1f600]`,
   lone surrogate → error, CR normalisation, `\\` → `\\`, tab/LF handling); malformed
   corpus (~12 cases: truncations, bad escapes, wrong-typed known members, missing
   envelope, unknown non-x member warning) each asserting the Result error's kind +
   document path (REQ-MAN-001).
2. **Renderer units** — hand-built models (test-side builders, no JSON): section
   suppression/validation, option head + fixed annotation order, inherited-derivation
   (nearest-wins dedup), ENVIRONMENT composition incl. derived env-name fallback, CONSTRAINTS scope/sentences, values block, SEE ALSO
   sort + dedup + extras merge, topic page shape, `.TH` defaults and per-field overrides.
3. **Escaping units** (FUNC-MAN-013 / REQ-MAN-006): leading `-` → `\-`; backslash →
   `\\`; `.`/`'` line starts → `\&.`/`\&'`; mid-line `-` → `\-`; composed stage order;
   LF/HT structural handling.
4. **Filename units** (FUNC-MAN-011/021): hierarchical derivation, space replacement,
   custom separator, collision detection.
5. **Golden tree tests** — full pipeline over each pinned dump, byte-compare every page
   against `test-data/goldens/<producer>/<page>.<section>` (single backend-independent
   golden set, REQ-MAN-004).
6. **Determinism** (FUNC-MAN-015) — two full runs over the same dump → byte-identical
   trees (in-test double render; script variant ALSO re-runs with identical options and
   `--date` pinned).

### 10.3 Golden plan

`test-data/goldens/{showcase_app,doc_producer_demo,hello_world}/` pin at minimum: a
root-only page (minimal envelope); the multi-subcommand tree with inherited options;
env-backed pages (prefix-derived, explicit, and sensitive `x-aclida-env` names rendered
byte-for-byte — REQ-MAN-007's testable clause); declared exit codes; topic pages (the
tool's pinned topic rendering made explicit); and an escaping-heavy page whose producer
strings include `\uXXXX` escapes, literal backslashes, leading `.`/`'`/`-` characters,
long paragraphs, and verbatim blocks (carried inside `doc_producer_demo` descriptions).
The `aclida-2` facet coverage list of REQ-MAN-016 applies on top: constraints of every kind
(incl. warning + message, sub-command reference, hidden member), enumeration values block and
`caseInsensitive`, positional facets, standalone environment facets incl. category and
presence-mode, epilogue, metadata, value provider, static shortcut provider; a dump carrying
every non-goal member must render identically to one without (AC-1).
Updated goldens arrive only inside reviewed commits with their rationale byte-drift is
always a decision (REQ-MAN-006). Goldens are NOT expected to byte-match the workbench's
`existing/spec-cli/workbench/goldens/man/*` (different producer + §9's documented
divergences) — those remain read-only shape oracles.

### 10.4 groff parse gate (REQ-MAN-005)

`scripts/groff_gate.sh` (tool crate; name aligned with the README and the Phase 4
implementation; style follows `libs/cli/scripts/run-all-backends.sh`): after the golden
run, for each generated page — if `groff` exists, run `groff -man -Tutf8 -ww <page> >
/dev/null`; else if `man -l` exists, run it; else if `mandoc` exists, run `mandoc -T lint
<page>` (macOS dev machines ship `mandoc`, not `groff` — the probe order covers the common
environments). A non-zero formatter exit (or fatal diagnostic) fails the check. If NONE of
the three formatters is installed, the script prints `SKIP: no groff/man/mandoc formatter
found (parse-validity gate skipped)` and
exits 0 — a visible skip, not a silent pass; with `ACLIDA_MAN_STRICT=1` (CI) the skip is a
hard failure. Scope: parse validity only (exit status + fatal diagnostics); typographic
appearance is out of scope.

### 10.5 No-coupling check (REQ-MAN-002)

`scripts/check_no_coupling.sh`: (1) asserts neither `aclida_man.gpr` nor the tests gpr
contains a `with "aclida_cli` line; (2) after `alr build`, greps every ALI file under the
tool's `obj/` for `Aclida.CLI` dependency records (ALI with-clause lines) — any hit fails
the run, naming the offending unit. Wired into the same runner script and into CI; with
the gpr-level absence of `aclida_cli` this enforces the closure at both project and
compilation levels.

## 11. Packaging — crate location and mono-repo layout

**Location: `libs/man/`** — a sibling Alire crate next to `libs/common`/`libs/cli`:

* `libs/` is the mono-repo's crate root precedent (every distributable unit lives there;
  `meta/aclida` aggregates `libs/*`). The tool is a consumer crate, but its whole point is
  crate-level independence from `libs/cli` — a sibling slot under `libs/` best expresses
  "crate, not framework".
* `tools/` holds `.ts`/`.sh` build tooling — a different concern; folding a distributable
  binary crate in with dev scripts would blur the extraction boundary.
* A `libs/tools/` tier would have a single member until DOC-PIVOT-era renderers multiply;
  and even then they are crates first. Zero code impact either way (ADR-0024 rule 3).

```
libs/man/
├── aclida_man.gpr         # Main aclida_man.adb; Executable renamed "aclida-man" (§8, R6)
├── alire.toml             # name aclida_man; aclida_common dependency (path pin ../common)
├── README.md              # pipe recipe, single-backend justification, exit codes, build
├── src/                   # flat, dash-encoded (§4.1); SPARK_Mode Off; Ada 2022; 120-col
├── tests/
│   ├── aclida_man_tests.gpr + alire.toml   # AUnit harness (libs/common/tests shape)
│   └── src/               # per-module suites + golden tests (§10.2)
├── test-data/
│   ├── dumps/             # pinned producer dumps (§10.1)
│   └── goldens/           # single backend-independent golden tree (§10.3)
└── scripts/               # regen_fixtures.sh, groff_gate.sh, check_no_coupling.sh
```

**String backend: plain `String`, single standard-backend build.** The tool never touches
Aclida public APIs (no `String_Type` can leak in), its input is pure-ASCII UTF-8 bytes
(REQ-IRJSON-009 policy) and its output is pure ASCII (REQ-MAN-004) — no `Character_Type`
exists at any boundary, so there is no per-backend variation to exercise and the
four-backend battery has no target; the README + `alire.toml` comment pin this
single-backend justification and note the exemption from the multi-backend discipline
(libs/cli tests remain multi-backend and unrelated to this crate). §3.3's machinery is
byte-level, so a hypothetical wide-backend consumer would change nothing.

**Producer example packaging:** `libs/cli/examples/doc_producer_demo/` with its own
`.gpr` + `alire.toml` (examples pattern; pins `aclida_cli` by relative path like its
siblings) — REQ-MAN-003's examples-pattern clause is satisfied there; the tool crate needs
no example app itself (its user-facing surface is the documented recipe + `--help`).

## 12. Implementation Phasing

1. **Reader** — `Roff_Escape.Protect_String` + the escape/identity corpus first (the
   surrogate-pair rules land with their tests), then `Json_Reader` + `Model` + the
   malformed corpus with path diagnostics.
2. **Model helpers** — ancestor chain, page queries, placeholder derivation (pure, tested).
3. **Renderer core** — `Roff` buffer, paragraph model, mandatory sections + `.TH`; golden
   the root-only dump.
4. **Full sections** — OPTIONS (+categories), inherited, ARGUMENTS, SUBCOMMANDS,
   ENVIRONMENT, EXAMPLES, EXIT STATUS, SEE ALSO, AUTHORS; `Filename` + collision set;
   escaping tests.
5. **CLI** — `Options` parse + `Writer` + thin main + exit-code mapping + `--help`.
6. **libs/cli REQ-IRJSON-011 facet + integration** — `Dump_Input` authors feed, emitter,
   AUnit (existing goldens unchanged); `doc_producer_demo`; fixture regen; goldens pinned;
   groff gate + no-coupling scripts; README; roadmap update via `tools/roadmap.ts`.

Sequencing note: phases 1-5 run on today's producer dumps (valid documents — the author
facet is optional in the schema), so only the AUTHOR-golden assertions in phase 6 depend on
the emitter change; ordering the facet last keeps the tool functioning as the schema audit.

## 13. Traceability (requirements coverage matrix — all 40 UIDs; rows added 2026-10-03 first)

| Requirement | Resolved by |
|---|---|
| REQ-MAN-009..011 | §4.3 OPTIONS/ARGUMENTS/ENVIRONMENT bullets, §4.6 rows 23-39 |
| REQ-MAN-012 | §3.2 `Constraint_*`, §4.3 CONSTRAINTS, §4.6 row 54, §8 R7/R8 |
| REQ-MAN-013 | §4.3 values block + `(case-insensitive)`, §4.6 rows 27/28/33 |
| REQ-MAN-014 | §4.3 ARGUMENTS and standalone ENVIRONMENT bodies, §4.6 rows 31/43-50 |
| REQ-MAN-015 | §4.3 value precedence, SHORTCUTS, NOTES, METADATA; §4.6 rows 7-9, 53 |
| REQ-MAN-016 | §4.6 (read / not-rendered rows), §10.3 coverage list, §14 |
| REQ-MAN-017 | §3.2 documentation facts, §4.3 FILES .. COPYRIGHT + SEE ALSO merge, §4.5 precedence, §4.6 rows 55a-55i, §4.7 `--no-section` names |
| REQ-IRJSON-022 | §3.2 reader rules (consumed members), §4.6 rows 55a-55j |


| Requirement | Resolved by |
|---|---|
| FUNC-MAN-001 | §1, §1.1 (dump-only input, pipe recipe, no registry access) |
| FUNC-MAN-002 | §3.4, §4.3, §10.4 (man(7) groff-consumable ROFF) |
| FUNC-MAN-003 | §1, §2, §11 (standalone crate, no runtime flag, no libs/cli entry point) |
| FUNC-MAN-004 | §4.3 (one page per command, recursive, hidden excluded) |
| FUNC-MAN-005 | §4.3 NAME |
| FUNC-MAN-006 | §4.3 SYNOPSIS |
| FUNC-MAN-007 | §4.3 DESCRIPTION |
| FUNC-MAN-008 | §4.3 OPTIONS (+ mandatory order) |
| FUNC-MAN-009 | §4.5, §4.7 (`--section` 1..9; `.TH` + `.BR` same-run) |
| FUNC-MAN-010 | §4.3 SUBCOMMANDS (gate layout, `.BR` refs, qualified names) |
| FUNC-MAN-011 | §4.1 `Filename`, §4.3 (hierarchical + space replacement) |
| FUNC-MAN-012 | §4.5 (five fields, defaults, SOURCE_DATE_EPOCH) |
| FUNC-MAN-013 | §3.4 (escape rules + test pins §10.2-3) |
| FUNC-MAN-014 | §3.3 (Unicode no-loss at ROFF level) |
| FUNC-MAN-015 | §4.2, §10.2-6 (byte-identical runs) |
| FUNC-MAN-016 | §4.3 ENVIRONMENT |
| FUNC-MAN-017 | §4.3 EXAMPLES (+ §8 R4 dormancy note) |
| FUNC-MAN-018 | §4.3 EXIT STATUS |
| FUNC-MAN-019 | §4.3 SEE ALSO (+ `--see-also` §4.7) |
| FUNC-MAN-020 | §4.3 AUTHORS (+ REQ-IRJSON-011 source facet) |
| FUNC-MAN-021 | §4.7 `--separator`, §4.1 (one name builder kept shared by refs + files) |
| FUNC-MAN-022 | §4.7 deferral sketch |
| FUNC-MAN-023 | §4.7 (`--no-section` implemented; ordering via fixed table + deferral) |
| FUNC-MAN-024 | §4.7 (heading-constant seam) |
| FUNC-MAN-025 | prerequisite realized by the dump's `exitCodes` facet — consumed at §4.3 |
| FUNC-MAN-026 | §4.3 inherited subsection (dump-tree derivation, dedup, after local OPTIONS) |
| FUNC-MAN-027 | §4.7 deferral + `Roff`/future `Mdoc` seam |
| REQ-MAN-001 | §3.3, §3.5, §5, §6 (strict purpose-built reader, escapes, no exceptions, no JSON deps) |
| REQ-MAN-002 | §6, §10.5 (no `Aclida.CLI.*`; gpr + ALI closure enforcement) |
| REQ-MAN-003 | §2, §11 (standalone Alire crate, `aclida-man` binary, examples pattern) |
| REQ-MAN-004 | §3.3 (pure-ASCII ROFF), §10.3 (single backend-independent golden set) |
| REQ-MAN-005 | §10.4 (groff/man gate, visible skip, CI strict) |
| REQ-MAN-006 | §10.1-§10.3 (real-producer fixtures, byte-stable goldens, explicit regen) |
| REQ-MAN-007 | §4.3 ENVIRONMENT (verbatim effective names, no re-derivation) + §10.3 env test |
| REQ-MAN-008 | §4.3 EXIT STATUS / SEE ALSO (documents facts only; no invented entries) |

## 14. Scope notes (revised 2026-10-03, no requirement edits)

* `x-aclida-examples` is produced by every current producer (REQ-IRJSON-016): FUNC-MAN-017 is
  live, no longer dormant (former R4).
* `x-aclida-type` is now a real typed-value object, not a completion hint (ADR-0033; the hint is
  `x-aclida-completion-hint`). The man renderer uses only `values` details and `caseInsensitive`;
  `kind` is shown for positionals and standalone environment entries (§4.6 rows 27, 43, 49).
* The option-level `recursive` flag is emitted (base OpenCLI, REQ-IRJSON-017): the inherited set
  is the nearest-first ancestors' options carrying it (FUNC-MAN-026).
* Constraints are documented (REQ-MAN-012); the SYNOPSIS deliberately does NOT derive `[--a|--b]`
  alternations from `mutually-exclusive` rules (help-usage parity; REQ-MAN-016).
* Open for the maintainer: the variadic terminator `++` is not rendered (§4.6 row 10).
