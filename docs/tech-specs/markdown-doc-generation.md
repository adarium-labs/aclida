# Technical Specification: Markdown Documentation Generation (`aclida-doc` Multi-Format Doc Tool)

**Requirements:** FUNC-MKDN-001..020, REQ-MKDN-001..012 (`docs/requirements/markdown-docs.sdoc`;
001..019 and REQ-MKDN-001..006 Approved at the 2026-09-25 Phase 1 gate, FUNC-MKDN-008/020 and
REQ-MKDN-007..012 Draft); consumes REQ-IRJSON-001..021
(`docs/requirements/02-functional/cli/command-ir-json-dump.sdoc`); reconciles
FUNC-MAN-001..027 / REQ-MAN-001..016 (`docs/requirements/man-pages.sdoc`)
**ADRs:** ADR-0025 (one generic crate, one binary, format selector — the governing decision),
ADR-0024 (external, schema-only, dump-only), ADR-0023 (pivot-first dump), ADR-0033 (`aclida-2`)
**Roadmap:** MARKDOWN-DOC-GEN (T3 doc band)
**Date:** 2026-09-25 (revised 2026-10-03: dialect `aclida-2` and rendering of the new facets)
**Status:** Implemented (roadmap MARKDOWN-DOC-GEN done; 2026-09-25 Phase 2 gate, see §8 gate decisions); 2026-10-03 additions Draft

---

## 1. Overview

`MARKDOWN-DOC-GEN` delivers **GitHub Flavored Markdown (GFM/CommonMark) reference
documentation** rendered from the **Command IR JSON dump document** (schema `aclida-2`, ADR-0033,
envelope `"opencli": "0.1"`). Per ADR-0025 the feature is not a new crate: the existing
schema-only man tool at `libs/man` is refactored into **one generic, format-neutral
documentation tool crate** with **one binary** and a **format selector**, in which the
existing man renderer and the new Markdown renderer are sibling modules over a shared
`Json_Reader` / `Model` / `Writer` / `Options` / `Errors` core. The pipe recipe generalises to:

```sh
myapp __dump-registry | aclida-doc --format markdown --output-dir docs/
myapp __dump-registry | aclida-doc --output-dir man/          # --format man (the default)
```

This tech-spec settles every decision the 2026-09-25 Phase 1 gate deferred (crate/binary
identity, format-selector spelling and default, page organisation, heading hierarchy,
options rendering, synopsis grammar, inherited representation, topic rendering, ASCII
ellipsis, escaping/Unicode, lint gate, golden strategy, facet matrix, exit-code contract),
and it records the one architectural consequence ADR-0025 forces on the man side: the
shared `Model` must hold **format-neutral decoded text**, so the reader's escape-to-escape
translation (man tech-spec §3.3) is replaced by a **decode-to-UTF-8** read plus a
**man render-side re-encode** that keeps the man goldens byte-identical (§3.4, §3.5, §8 R1).

New at this gate:

* **One crate, one binary, format selector** (REQ-MKDN-001/006): crate `libs/docgen`, binary
  `aclida-doc`, `--format man|markdown`, default `man`. Adding a format is a renderer module
  plus a format value — no new crate, binary, manifest, or option parser (§4.7).
* **Format-neutral shared core** (REQ-MKDN-001): one `Json_Reader`, one `Model`, one
  `Writer`, one `Options`, one `Errors`. Renderer-specific output escaping lives only in the
  renderer modules (§3.4).
* **Markdown renderer** (FUNC-MKDN-002..019): per-command GFM pages with the fixed section
  layout of §4.3, the facet matrix of §4.6, and CommonMark escaping (§3.6).
* **Real-producer goldens for both formats** (REQ-MKDN-002): the same three pinned dumps feed
  `goldens/man/` and `goldens/markdown/`; regeneration stays an explicit reviewed act (§10.3).
* **Markdown lint gate** (REQ-MKDN-003): `scripts/markdown_lint.sh`, best-effort with a visible
  graceful skip, strict under `ACLIDA_DOCGEN_STRICT=1` (§10.4).
* **Schema-only decoupling** (REQ-MKDN-001): no `Aclida.CLI.*` import, only `libs/common`; the
  existing closure check is retargeted to cover every renderer's dependency closure (§10.5).

SPARK: none — the tool is a string-heavy executable (`SPARK_Mode (Off)` everywhere; roadmap
`spark_level: none`). Errors follow the Result pattern, no exceptions. No new external
dependencies. Both formats are deterministic and golden-pinnable (FUNC-MKDN-018, REQ-MKDN-002).

### 1.1 Architecture and Data Flow

```
stdin / --input FILE                 aclida-doc process
      |                                    |
      v                                    |
  [dump bytes] --(pure-ASCII UTF-8)--> Json_Reader.Read
                                         |  strict, schema-aware, path-precise errors
                                         |  JSON \uXXXX -> UTF-8 scalars (format-neutral!)
                                         |  Result (Model | Error), no exceptions
                                         v
                                    Dump_Model (command tree; text = UTF-8 decoded)
                                         |
                                         v
                                    Renderer.Render_Tree (Document, Tool_Options)
                                         |  dispatch on Tool_Options.Format
                                         |
                       +-----------------+------------------+
                       v                                    v
              Man_Renderer.Render_Tree            Markdown_Renderer.Render_Tree
              (UTF-8 -> \[uXXXX]/\\ + \-)         (UTF-8 -> CommonMark escaping)
                       |                                    |
                       +-----------------+------------------+
                                         v
                                    Page vector (filename, body bytes)
                                         |
                                         v
                                    Writer.Write_Pages (output-dir, pages)
                                            exit 0 | 1 usage | 2 dump | 3 I/O
```

Two-phase design (parse to model, then dispatch to a renderer) is retained from the man
tech-spec §1.1: the reader is the one place that understands JSON + schema strictness; each
renderer is the one place that understands its output grammar. The dispatcher adds one
format-discriminated branch; the writer and exit mapping are format-independent.

Single-pass streaming is rejected for the same reasons as man: the renderer needs random
access to the tree for the inherited-options ancestor walk (FUNC-MKDN-015), the
command-category grouping of the Commands section (FUNC-MKDN-010), filename collision
detection, and cross-reference sets.

## 2. Affected Packages

| Package / file | Change |
|---|---|
| `libs/man/` → **`libs/docgen/`** | **Rename + refactor** into the generic tool crate: Alire crate `aclida_man` → `aclida_docgen`, project `aclida_docgen.gpr`, config `aclida_docgen.adc`, binary `aclida-man` → `aclida-doc`, Ada root `Aclida_Man` → `Aclida_Docgen`, main unit `Aclida_Docgen_Main` (§4.1, §11) |
| `libs/docgen/src/aclida_docgen-unicode.ads/adb` | **NEW** — `Aclida_Docgen.Unicode`: UTF-8 encode/decode, scalar validation, roff scalar image (§3.3) |
| `libs/docgen/src/aclida_docgen-json_reader.*` | String scanner now **decodes** JSON `\uXXXX` (incl. surrogate pairs) to UTF-8 bytes; escape inventory validation moves here; lone surrogate still a Result error (§3.4) |
| `libs/docgen/src/aclida_docgen-model.ads` | Text semantics change to format-neutral UTF-8; `Command_Node` gains command-level category fields; `Argument_Node` gains an optional kind/type field; doc updates (§3.2) |
| `libs/docgen/src/aclida_docgen-options.*` | Adds `Output_Format` (`Format_Man`, `Format_Markdown`), `--format`, `Tool_Options.Format`, and man-only-flag rejection under Markdown; usage text (§4.7) |
| `libs/docgen/src/aclida_docgen-renderer.*` | Becomes the **format dispatcher**; owns the shared `Page`/`Page_Vectors` types (§4.1) |
| `libs/docgen/src/aclida_docgen-man_renderer.*` | **Renamed from `Renderer`**; per-command man page assembly and section catalogue unchanged in behaviour (§4.1) |
| `libs/docgen/src/aclida_docgen-roff_escape.*` | Reader-side `Protect_String`/`Has_Well_Formed_Escapes` removed; render-side gains `Protect_Output_Line` (UTF-8 → `\[uXXXX]`/`\\`/`\-` + line guard) (§3.4) |
| `libs/docgen/src/aclida_docgen-markdown_renderer.*` | **NEW** — `Aclida_Docgen.Markdown_Renderer`: per-command GFM page assembly, section catalogue, facet mapping (§4.1-§4.6) |
| `libs/docgen/src/aclida_docgen-markdown.ads/adb` | **NEW** — `Aclida_Docgen.Markdown`: deterministic Markdown output buffer (heading/table/fence/list/text emitters) |
| `libs/docgen/src/aclida_docgen-markdown_escape.ads/adb` | **NEW** — `Aclida_Docgen.Markdown_Escape`: inline escaping, table-cell escaping, code spans, block line-start guard (§3.6) |
| `libs/docgen/src/aclida_docgen-filename.*` | Stays **shared**; `Page_Name` shared by both renderers; adds an extension-parameterised filename helper (`.N` vs `.md`) (§4.1) |
| `libs/docgen/src/aclida_docgen-writer.*` | Unchanged behaviour; only the page/option types it references are renamed (§4.1) |
| `libs/docgen/src/aclida_docgen-errors.*` | Unchanged shape; diagnostic label becomes `aclida-doc` (§7) |
| `libs/docgen/tests/**` | Renamed harness; man reader/renderer tests adapted to decode/re-encode semantics; new Unicode, Markdown-escape, Markdown-renderer, format-selector, and Markdown-golden suites (§10.2) |
| `libs/docgen/test-data/goldens/` | Restructured to per-format trees `goldens/{man,markdown}/<producer>/` (ADR-0025 rule 4); existing man goldens move byte-identically (§10.3) |
| `libs/docgen/scripts/regen_fixtures.sh` | Extended to render **both** formats from the same three pinned dumps (§10.1, §10.3) |
| `libs/docgen/scripts/markdown_lint.sh` | **NEW** — best-effort structural Markdown lint gate mirroring `groff_gate.sh` (§10.4) |
| `libs/docgen/scripts/{groff_gate,check_no_coupling}.sh` | Retargeted to the renamed crate/binary/gpr/test names; closure check covers every renderer (§10.4-§10.5) |
| `libs/docgen/README.md` | Rewritten for the generic multi-format tool: both recipes, format selector, exit codes, single-backend justification (§11) |
| `docs/guide/how-to/markdown-docs.md` | **NEW** — user how-to for the Markdown recipe |
| `docs/guide/how-to/man-pages.md` | Binary/recipe references updated from `aclida-man` to `aclida-doc [--format man]` |
| `docs/requirements/man-pages.sdoc` (REQ-MAN-003) | Reconciliation comment already recorded by ADR-0025 (binary-name clause superseded); no requirement text change |
| `docs/architecture/03-building-blocks.md` | External-tool crate note (Tier 3 doc band), generic multi-format shape |

Zero impact on `libs/cli`: no `libs/cli/src` change, no `libs/cli` test change, no runtime
`--markdown`/`--help-markdown` flag (FUNC-MKDN-003), no `libs/cli` Markdown entry point.
`meta/aclida` does **not** include the tool crate (unchanged). The `doc_producer_demo` example
is reused as-is (REQ-MKDN-004); no new producer example.

## 3. Type Design

### 3.1 Tool Result types (no exceptions, Result pattern)

`Aclida.Results` (generic, `libs/common`) stays instantiated locally per module with
tool-local types; no `Aclida.CLI` unit is involved. `Aclida_Docgen.Errors` keeps the existing
`Error_Kind` (`K_Usage`, `K_Invalid_Dump`, `K_Io`), the bounded `Error_Record`
(message + document path + byte position), and the `Make_Error` / `Extend_Message` builders.
Only the human-facing tool label changes to `aclida-doc`.

### 3.2 Dump model (`Aclida_Docgen.Model`) — format-neutral text

The model shape is inherited from the man tool with **one semantic change and two additive
fields**:

* **Text semantics (the ADR-0025 consequence).** Model text is **format-neutral decoded
  UTF-8**, not ROFF-protected ASCII. JSON `\uXXXX` escapes (including surrogate pairs) are
  decoded to the original characters at read time (§3.4). Non-ASCII content occupies its
  UTF-8 byte sequence in the `Unbounded_String`; LF and HT are the only control bytes.
  Renderers own all output escaping: the man renderer re-encodes to `\[uXXXX]`/`\\` (§3.4),
  the Markdown renderer applies CommonMark escaping (§3.6). This is the boundary discipline
  ADR-0025's negative-consequence clause demands ("format-specific logic must not leak into
  the shared core"): a roff-escaped model would have leaked man(7) into the shared core.
* **`Command_Node` gains `Category_Name` / `Category_Description`** (the command's own
  `x-aclida-category`, REQ-IRJSON-005), consumed by the Markdown Commands grouping
  (FUNC-MKDN-010). The `x-aclida-categories[]` roll-up no longer exists (ADR-0033).
* **`Argument_Node` carries `Has_Kind` / `Kind`** (from `x-aclida-type.kind`), plus (2026-10-03,
  `aclida-2`) the positional value facets — default / default hint, allowed text, `Value_Type`,
  sensitive, deprecation, category — and `Environment_Node` the entry facets (`required`,
  `sensitive`, `allowEmpty`, `type`, `category`).
* **2026-10-03 additions shared with the man renderer** (the declaration of record is
  `libs/docgen/src/aclida_docgen-model.ads`; man tech spec §3.2 lists the record shapes):
  `Type_Facts` gains `Case_Insensitive` / `Presence_Means`; a `Constraint_Node` tree (kind, id,
  severity, message, members `{name, command?}`, condition / effect trees) on the root; the
  document gains `Value_Providers` and the shortcut providers. Everything is format-neutral; the
  constraint sentence builder lives beside the model (not in a renderer) and yields
  format-neutral parts (text / reference / literal) that each renderer styles.
* **Documentation facts (ADR-0035, REQ-IRJSON-022), shared with the man renderer** (man tech spec
  §3.2): the document gains `Description`, `License`, `Contact` and `Man` (`x-aclida-man`,
  man-only); `Command_Node` gains `See_Also` (verbatim strings), `Files`, `Standards`, `Bugs`,
  `History`, `Custom_Sections` and `Builtin_Role` (read, not rendered). Unbounded vectors.

Everything else (access-chained tree, registration order everywhere, per-option
`x-aclida-*` facets, `exitCodes`, derived env names, `Environments`, `Authors`, `Epilogue`,
`Metadata`, tree helpers `Chain_Of` / `Visible_Subcommands` / placeholder derivation) is unchanged.

### 3.3 Unicode module (`Aclida_Docgen.Unicode`) — NEW

The single home of the UTF-8 machinery both the reader (JSON escape → bytes) and the man
renderer (bytes → `\[uXXXX]`) need:

```ada
   subtype Code_Point is Natural range 0 .. 16#10_FFFF#;

   function Is_Scalar (C : Code_Point) return Boolean;            --  not a UTF-16 surrogate
   function Encode (C : Code_Point) return String;                --  1..4 UTF-8 bytes
   function Is_Valid_UTF8 (S : String) return Boolean;

   --  Decodes the scalar starting at S(Index); advances Index past it.
   procedure Decode_Next
     (S : String; Index : in out Positive; Code : out Code_Point; Ok : out Boolean);

   --  The roff scalar image used by the man render side (§3.4):
   --  "\[u" + lowercase hex + "]", zero-padded to 4 digits for BMP scalars
   --  and minimal-width for astral scalars (golden-preserving, §3.5).
   function Roff_Image (C : Code_Point) return String;
```

`Roff_Image` is the exact inverse of the reader's decode for the pinned dump corpus:
`\u0080` → scalar 0x80 → `\[u0080]`, `\ud83d\ude00` → scalar 0x1F600 → `\[u1f600]`. The
zero-pad-to-4 rule for BMP is **not** the man tech-spec's `Unicode_Escape` "no leading zeros"
prose — it is the actual behaviour the committed man goldens prove (`\[u0080]`, `\[u0094]`,
`\[u00e2]`), and it is what golden neutrality requires (§3.5, §8 R1).

### 3.4 Read side — decode-to-UTF-8, and man render-side re-encode

**Reader (`Json_Reader`).** The string scanner translates JSON escapes directly to decoded
UTF-8 bytes, with the escape inventory validated first (lone surrogates are a `K_Invalid_Dump`
Result error, path-precise, as today):

| JSON input | Reader action | Model text |
|---|---|---|
| short escapes `\b \f \t \n \r` | structural decode | LF / HT bytes; CR normalised → LF (`\r\n` → LF, lone `\r` → LF) |
| `\"` `\/` | decode literal | `"` / `/` |
| `\\` | decode literal backslash | one `\` byte |
| `\u0009` / `\u000a` / `\u000d` | parsed as the equivalent short escape | HT / LF / LF byte |
| `\uXXXX` = 0x20..0x7E | ASCII printable | literal pass-through |
| other `\uXXXX` scalar (BMP or astral) | decode to code point, encode UTF-8 | 1..4 UTF-8 bytes (surrogate pairs folded to one astral scalar) |
| lone surrogate (high without following low, or leading low) | — | **Result error** (schema violation) |
| raw bytes 0x20..0x7E | pass-through | that character |

No roff escape text is produced anywhere in the reader. `Roff_Escape.Protect_String` and
`Has_Well_Formed_Escapes` are removed from the shared reader path; the escape-inventory
predicate moves into `Json_Reader` (JSON strictness belongs to the JSON reader).

**Man render side (`Roff_Escape.Protect_Output_Line`).** One pass per output text line over
the decoded model text — the exact inverse translation, golden-preserving:

| Model scalar | Man output |
|---|---|
| ASCII 0x20..0x7E, except `\` and `-` | literal |
| `\` | `\\` (escaped-literal form, FUNC-MAN-013's mandated spelling) |
| `-` | `\-` (universal hyphen rule, man tech-spec §3.4) |
| LF / HT | structural byte |
| 0x7F, other C0 controls | `\[uXXXX]` (4-digit zero-padded) |
| non-ASCII BMP scalar | `\[uXXXX]` (4-digit zero-padded) |
| astral scalar | `\[uXXXXX]` (minimal-width lowercase hex) |

Then `Guard_Line_Start` prefixes `\&` to lines beginning `.`/`'`. Exactly-once by construction:
the pass reads model bytes once and its own `\\` / `\[uXXXX]` output is never re-scanned (the
hyphen rule touches only `-`; hex digits and the guard's first-character test cannot corrupt
an inserted escape). Output is pure ASCII (REQ-MAN-004) — the man renderer's `Is_Pure_ASCII`
Post is unchanged.

**Markdown render side.** No roff translation at all: decoded UTF-8 text flows to
`Markdown_Escape` (§3.6) and is emitted as UTF-8 bytes (REQ-MKDN-017). This is the direct
satisfaction of FUNC-MKDN-017 ("decode those escape sequences so that the emitted Markdown
carries the original characters, including surrogate pairs").

### 3.5 Man golden neutrality (hard obligation)

The refactor MUST leave every committed man golden byte-identical. The reader's
escape-to-escape translation and the new decode→re-encode pair are byte-equal for the whole
pinned corpus by construction (§3.3/§3.4 tables): same literal ASCII, same LF/HT, same `\\`,
same 4-digit BMP escapes, same folded astral escapes, same CR→LF normalisation. §10.2 group 7
pins this; a drifted man golden after the refactor is a defect, not a reviewed drift.

Two accepted edge amendments (documented, not golden-visible on the pinned corpus):

* A command name carrying non-ASCII now yields a **UTF-8** filename (was `\[uXXXX]` literally,
  man tech-spec §8 R3). Pathological producer input; single-representation rule preserved.
* The man tech-spec §3.3 "escape-to-escape, never decode" decision is **superseded** by
  ADR-0025's format-neutral shared core; the no-loss and pure-ASCII output guarantees are
  unchanged (§3.4).

### 3.6 Markdown escaping (`Aclida_Docgen.Markdown_Escape`) — NEW

Two content classes, mirroring the man renderer's exactly-once discipline (FUNC-MKDN-016):

1. **Token fields** (command/option/argument names, placeholders, env names, aliases, file
   paths, category names) are emitted inside **inline-code spans** via `Code_Span`, so every
   Markdown metacharacter inside is literal. `Code_Span` uses one backtick by default; when the
   token itself contains backticks it uses a fence one longer than the longest internal run,
   padded with spaces (the CommonMark inline-code rule). Tokens are schema-constrained to
   name-safe characters, so this is a defensive, tested corner.
2. **Free-text fields** (descriptions, `x-aclida-long-description`, deprecation messages, example
   descriptions, author strings, exit-code meanings, env descriptions) pass through
   `Escape_Text`, which applies, in this order, per line:
   * backslash-escape the inline metacharacter set `\ ` `` ` `` ` * _ [ ] < > |` (backslash
     first), so no emphasis, link, code span, raw HTML, or table pipe is formed;
   * **block line-start guard**: backslash-escape the first non-space character when the line
     would otherwise open a block construct (`#`, `>`, `-`, `+`, `*`, `` ` ``, `~`, or a digit
     run followed by `.`/`)`). This is the Markdown analogue of the man renderer's `\&` guard.
   Non-ASCII bytes are untouched. `Escape_Table_Cell` additionally collapses internal LF and
   blank-line runs to a single space (a table cell is single-line) and therefore guarantees the
   `|`-escaping of rule 1; multi-paragraph content belongs in non-table sections.

Exactly-once: no pass re-scans its own output (the line-start guard runs after inline
escaping and only prepends a backslash; the escaping set excludes the backslash it inserts
because it is applied left-to-right on the source, never on the result).

The generator's **own** punctuation is ASCII: the ellipsis is `...` (three full stops), never
U+2026 (FUNC-MKDN-006's scope note, pinned by §10.2 group 6). Model **content** may legitimately
contain U+2026 (decoded from `\u2026`) and is emitted verbatim — the ASCII rule governs the
generator's spelling, not the user's text.

## 4. Interface Design

Crate root name: **`Aclida_Docgen`** — a sibling crate root (not part of `Aclida.CLI`),
mirroring `Aclida_Man`/`Aclida.Results`. Files: flat `src/`, dash-encoded, 120-col, Ada 2022,
`pragma SPARK_Mode (Off)` throughout — no subdirectories.

### 4.1 Module decomposition

| File | Package / unit | Responsibility | Format |
|---|---|---|---|
| `aclida_docgen_main.adb` | `Aclida_Docgen_Main` (main procedure; no spec) | Thin glue: parse argv, read input, reader → dispatcher → writer, map outcomes to exit codes (§7.2); `--help` | shared |
| `aclida_docgen-errors.ads/adb` | `Aclida_Docgen.Errors` | `Error_Record`, `Make_Error`, exit-code constants, Result instantiation support | shared |
| `aclida_docgen-options.ads/adb` | `Aclida_Docgen.Options` | Tool CLI surface (§4.7): `Output_Format`, `Tool_Options`, `Parse`, validation, usage text | shared |
| `aclida_docgen-model.ads/adb` | `Aclida_Docgen.Model` | Format-neutral dump model (§3.2), tree helpers, bounded vector instantiations | shared |
| `aclida_docgen-unicode.ads/adb` | `Aclida_Docgen.Unicode` | UTF-8 codec, scalar validation, roff scalar image (§3.3) | shared |
| `aclida_docgen-json_reader.ads/adb` | `Aclida_Docgen.Json_Reader` | Hand-rolled strict JSON reader; envelope gate; path-precise diagnostics; JSON escapes → UTF-8 (§3.4) | shared |
| `aclida_docgen-writer.ads/adb` | `Aclida_Docgen.Writer` | The only I/O module: `Read_Input`, `Write_Pages` (create dir, LF-terminated files) | shared |
| `aclida_docgen-filename.ads/adb` | `Aclida_Docgen.Filename` | Shared `Page_Name` (hierarchical, separator, space→separator) plus extension-parameterised filename derivation; one name builder shared by refs and files | shared |
| `aclida_docgen-renderer.ads/adb` | `Aclida_Docgen.Renderer` | Format dispatcher; owns shared `Page`/`Page_Vectors`; calls the selected renderer | shared |
| `aclida_docgen-roff_escape.ads/adb` | `Aclida_Docgen.Roff_Escape` | Man render-side `Protect_Output_Line`, `Guard_Line_Start`, `Is_Pure_ASCII` | man |
| `aclida_docgen-roff.ads/adb` | `Aclida_Docgen.Roff` | Man output buffer + `.TH/.SH/.SS/.TP/...` macro layer (unchanged boundary; FUNC-MAN-027 seam) | man |
| `aclida_docgen-man_renderer.ads/adb` | `Aclida_Docgen.Man_Renderer` | Per-command man page assembly; section catalogue; inherited-option derivation; SEE ALSO; `--no-section` | man |
| `aclida_docgen-markdown_escape.ads/adb` | `Aclida_Docgen.Markdown_Escape` | `Escape_Text`, `Escape_Table_Cell`, `Code_Span` (§3.6) | markdown |
| `aclida_docgen-markdown.ads/adb` | `Aclida_Docgen.Markdown` | Deterministic Markdown output buffer: heading, paragraph, table, fenced block, list, HTML-comment emitters | markdown |
| `aclida_docgen-markdown_renderer.ads/adb` | `Aclida_Docgen.Markdown_Renderer` | Per-command GFM page assembly; section catalogue; facet mapping; cross-links | markdown |

`Filename` stays shared: `Page_Name` (root..leaf token, separator-aware) is used by both
renderers so a Markdown link can never drift from the file it names (the man one-builder rule
generalised). `Man_Renderer` derives `Page_Name & "." & section`; `Markdown_Renderer` derives
`Page_Name & ".md"`. The man `Page_Filename` becomes a thin man-renderer wrapper.

`Renderer.Page` is the shared output unit:

```ada
   type Page is record
      Filename  : Unbounded_String;   --  "myapp-install.1" or "myapp-install.md"
      Body_Text : Unbounded_String;   --  full file bytes incl. one trailing LF
   end record;
```

`Renderer.Render_Tree` dispatches on `Tool_Options.Format` and returns one common
`Page_Vectors.Vector`, so `Writer.Write_Pages` and the exit mapping are format-blind.

### 4.2 Page assembly contract (determinism hooks)

Both renderers build pages as line vectors; nothing reads wall-clock time, locale, process
identity, or unordered containers (registration/dump order everywhere; the man renderer's
SEE ALSO sort is its only sort; the Markdown renderer sorts nothing). Two runs over the same
dump + options are byte-identical for either format (FUNC-MKDN-018, FUNC-MAN-015) — pinned by
§10.2 group 8. No generation timestamp is emitted (cobra's auto-gen tag is deliberately not
followed; the fixed HTML-comment banner of §4.3 carries no date).

### 4.3 Markdown section layout and rendering rules (fixed order; ¶ = conditional on facet presence)

Page organisation decision (FUNC-MKDN-004/REQ-MKDN-004): **one Markdown page per non-hidden
command** (root and every non-hidden subcommand, depth-first in registration order), matching
the man renderer and cobra's `GenMarkdownTree`. Rationale: stable per-command URLs, small
diffs, lazy navigation, and static-site ergonomics; the workbench's single combined page is a
shape oracle for section content, not organisation. The root command page **is** the index
(§4.3 Commands) — no separate `index.md` is emitted (no duplicated content); a site that wants
`index.md` aliases the root page in its own config (documented).

Heading hierarchy decision:

* **H1 (`#`) = the document title, once per page.** Root page: `# \`<info.title>\`` (fallback
  root command name) from the dump `info` block (FUNC-MKDN-005). Non-root page: `# \`<qualified
  command name>\`` (the command's own heading). Every page is its own document, so every page
  has exactly one H1.
* **H2 (`##`) = every section** (Usage, Description, Options, Options inherited from parent
  commands, Arguments, Commands, Environment, Examples, Exit status, See also).
* **H3 (`###`) = unused by default**; reserved seam for a future combined-page mode / nested
  category subsections (documented, not emitted).
* Category labels inside Options/Commands are **bold `**Name**`** paragraphs, not headings
  (workbench parity; keeps the heading anchor tree clean).
* **Anchors/ids:** GFM auto-anchors only; no explicit `{#id}` attributes (not GFM-portable).
* **Cross-links:** **relative file paths** (`showcase_app-install.md`), because pages are
  separate files in one flat output directory. In-page anchors are used only if a future
  single-page mode lands. The shared `Filename.Page_Name` keeps link and filename identical.

Fixed assembly order (man order, for cross-renderer parity):

```
<!-- banner --> | # <H1> | [summary paragraph]¶ | [version paragraph]¶ | [authors paragraph]¶
| [contact paragraph]¶ (root only, REQ-MKDN-013)
| [## Usage] (always)
| [## Description]¶
| [## Options (+ **category** groups)]¶
| [## Options inherited from parent commands]¶
| [## Arguments (+ **category** groups)]¶ | [## Constraints]¶ (REQ-MKDN-008)
| [## Commands (+ **category** groups)]¶ | [## Shortcuts]¶ (root only, REQ-MKDN-011)
| [## Environment (+ **category** groups)]¶ | [## Files]¶ (REQ-MKDN-013) | [## Examples]¶
| [## Exit status]¶ | [## Standards]¶ | [## History]¶ (REQ-MKDN-013)
| [## Notes]¶ (root only, REQ-MKDN-011) | [## Bugs]¶ | [## <custom title>]¶... (REQ-MKDN-013)
| [## Metadata]¶ (root only, REQ-MKDN-011) | [## License]¶ (root only, REQ-MKDN-013)
| [## See also]¶
```

`Section_Order` = the declaration order of `Heading_Kind`, positions 1..20: Usage, Description,
Options, Options inherited, Arguments, Constraints, Commands, Shortcuts, Environment, Files,
Examples, Exit status, Standards, History, Notes, Bugs, custom sections (`H_Custom_Sections`, one
slot), Metadata, License, See also — the man relative order (man tech spec §4.3).

Conditional omission (FUNC-MKDN-019): a section whose facet is absent is omitted entirely —
no empty heading, empty table, or placeholder. Only **Usage** is unconditional (every command
has an invocation line, FUNC-MKDN-006); Description is omitted when both description fields
are empty (FUNC-MKDN-007), and every other section is omitted when its facet is absent.

Per-section rules:

* **Banner** (deterministic): `<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->`
  on its own line; no timestamp.
* **Header (FUNC-MKDN-005):** H1, then a summary paragraph from `info.summary` (fallback root
  `description`), then `Version <version>` when `info.version` is present, then
  `Authors: <a1>, <a2>` when the root `info.x-aclida-authors` facet is present (registration
  order). Absent fields are omitted, never fabricated. Authors live in the header only; there
  is no separate `## Authors` section (a deliberate divergence from man's root-page AUTHORS
  section, justified by FUNC-MKDN-005's header wording).
* **Usage (FUNC-MKDN-006):** `## Usage` + a **bare fenced code block** (no language tag —
  the content is a grammar fragment, not shell; workbench parity) containing:
  `<qualified invocation>` + `[COMMAND]` when non-hidden subcommands exist + `[OPTIONS]` when
  visible options exist and `x-aclida-parsing-mode ≠ direct` + positional placeholders. Positionals use
  `<NAME>` (required, arity min > 0), `[NAME]` (optional), and a trailing `...` for variadic
  (arity max > 1); placeholder text comes from `Model.Argument_Placeholder` (strip non-name
  chars, uppercase, `VALUE` fallback). Option value placeholders do not appear in the synopsis
  (the `[OPTIONS]` placeholder covers them; man parity).
* **Description (FUNC-MKDN-007):** `x-aclida-long-description` when present, else `description`; body
  assembled by the paragraph model (blank-line split; all-indented paragraphs become fenced
  code blocks; plain paragraphs are escaped line-by-line). A deprecated command appends a
  `**Deprecated:** <message>` paragraph, or `**Deprecated.**` when no message is carried.
* **Options (FUNC-MKDN-008):** `## Options`, then per first-encounter category group a bold
  `**Name** — description` label (uncategorised group unheaded) and a GFM table:

  ```
  | Option | Description |
  | --- | --- |
  | `--config-file, -c PATH` | Path to an alternate configuration file (default: /etc/app.conf; env: APP_CONFIG) |
  ```

  Option cell: `Code_Span` of the comma-joined spellings (`--[no-]flag` unless
  `x-aclida-no-negation`; optional value `--color[=WHEN]`), plus ` PLACEHOLDER` (`...` when
  variadic or repeatable). Description cell: escaped description + the annotation suffix in the
  man/REQ-MAN-009 canonical order —
  `(required; repeatable; values separated by ','; default: <x>; allowed: <x>; case-insensitive;
  env: <NAME>; sensitive value; deprecated[: <msg>])` — omitted whole when empty. The `allowed`
  part is omitted when an enumeration values list follows the table (REQ-MKDN-009):
  `Allowed values for `<name>`:` + one `- `value` — description (aliases: `a`, `b`)` item per value
  (the `value` spelling, never the Ada image), after the table holding the row, in row order.
  Visible own options only, dump order, uncategorised group first.
* **Options inherited from parent commands (FUNC-MKDN-015):** `## Options inherited from parent
  commands` immediately after `## Options`; same table shape; derived from the dump tree only
  (`Model.Chain_Of`, nearest-ancestor-first, de-duplicated by option name nearest-wins, the
  page's own option names dropped), flat (no category groups). This is cobra's exact section
  and the man renderer's `OPTIONS INHERITED FROM PARENT COMMANDS`, in Markdown form.
* **Arguments (FUNC-MKDN-009):** `## Arguments` + table `| Argument | Description |`, one row
  per visible positional, dump order: `Code_Span` name + description + the suffix
  `(required; variadic; kind: <kind>; default: <x>; allowed: <x>; case-insensitive; env: <NAME>;
  sensitive value; deprecated[: <msg>])` (REQ-MKDN-010); positionals with `x-aclida-category`
  are grouped like options (ungrouped table first, then `**Category**` + own table). `kind` comes
  from `x-aclida-type.kind` (absent for an untyped positional).
* **Constraints (REQ-MKDN-008, ADR-0034):** `## Constraints` after Arguments; a page lists the
  `x-aclida-constraints` entries in scope on its command (`recursive` entries of each ancestor
  node, root first, then its own node's; `Aclida_Docgen.Constraints.Page_Constraints`, shared
  with man); entries naming hidden arguments/commands dropped. One
  `- ` item per entry: `[`<id>`: ]<sentence>[ (warning)][ Reported as: <message>]`; references and
  literals in code spans. The sentence builder is the SAME function as the man renderer's
  (format-neutral sentence parts: text / reference / literal), only the emphasis differs.
* **Commands (FUNC-MKDN-010):** `## Commands` + per category group (bold label) a table
  `| Command | Description |`; each row links the child page by relative path and wraps the
  qualified name in a code span: `` [`showcase_app install`](showcase_app-install.md) ``.
  Description cell appends `(aliases: a, b)` when aliases exist and `(topic)` for topic
  commands. Grouping uses the child's own `x-aclida-category` (§3.2, §8 R3); children with no
  category are ungrouped.
* **Environment (FUNC-MKDN-012, REQ-MKDN-010):** one table `| Variable | Effect |`, ordering:
  standalone entities in scope on the page's command (`x-aclida-environments[]`: ancestors'
  `recursive` ones root first, then own; hidden skipped; FUNC-ENV-014), own option-bound rows,
  own positional-bound rows, inherited option-bound rows, then env names derived by the reader
  from `x-aclida-env` and not yet covered; one row per name, first wins. Names are **verbatim**
  from the dump (REQ-MAN-007 analogue). Effect texts: the entity description + the consolidated
  suffix `(required; kind: <kind>; default: <x>; allowed: <x>; case-insensitive; sensitive value;
  empty values allowed; presence-mode: setting the variable, whatever its value, means <b>)`
  for standalone entries; `Read as the fallback value for `--flag`.` (+ ` Empty values
  allowed.`) for bound rows; an empty cell for unbound derived names. Categorised standalone
  entries are displayed after the other rows in `**Category**` groups with their own table.
  The values list of REQ-MKDN-009 follows the table when per-value details exist.
* **Examples (FUNC-MKDN-020, `x-aclida-examples`):** `## Examples` + table `| Example |
  Description |`, one row per example: command line in a code span (`|` escaped), description
  escaped. Produced by all current producers (no longer dormant).
* **Shortcuts (REQ-MKDN-011, root only):** `## Shortcuts`: paragraph `Shortcut providers,
  consulted in this order: `p1`, `p2`.`, then per provider with entries `**Provider `name`**` and
  a table `| Alias | Expansion |` (`<root> <tokens>` in a code span); dynamic providers only named.
* **Notes / Metadata (REQ-MKDN-011, root only):** `## Notes` = `x-aclida-epilogue` through the
  paragraph model; `## Metadata` = table `| Name | Value |` from root `metadata[]`. No YAML front
  matter. The value-precedence sentence (providers present) closes the root Description.
* **Exit status (FUNC-MKDN-011):** `## Exit status` + table `| Code | Meaning |`, declaration
  order; omitted whole when `exitCodes` is absent (facts only, no invented defaults).
* **See also (FUNC-MKDN-014):** `## See also` + a bullet list of relative links: parent first
  (when the page is not the root), then non-hidden siblings (same parent, excluding self) in
  **registration order**. Child commands are linked from the Commands table and never repeated
  here (the man no-duplication rule). Then the page's `x-aclida-see-also` entries (REQ-MKDN-013)
  as code spans, verbatim (`aclida(7)`), in dump order, exact duplicates dropped — they name
  pages outside the generated set, so no link and no sorting; the section also appears on the
  root page when it carries entries. Caller-supplied `--see-also` extras stay man-only (§14).
* **Documentation facts (REQ-MKDN-013, ADR-0035)**, on the page of the command that declares
  them (no inheritance), in the man relative order: `## Files` — a list
  ``- `path`: description`` (description collapsed to one escaped line, omitted when absent);
  `## Standards` — one paragraph per entry; `## History`, `## Bugs` — the paragraph model;
  custom sections — `## <title as declared>` (one escaped line; man upper-cases it, Markdown does
  not) + the paragraph model. Root page only: the contact is a header paragraph after the
  authors line, `Contact: <name> <email>, <url>` with the email and the URL as CommonMark
  autolinks when they are autolink-safe (else escaped text); `## License` (after Metadata) —
  ``<name> (`<identifier>`), <url>`` (declared members only). `info.description` is the root
  Description fallback, never a second paragraph. `x-aclida-man` is man-only (no effect).
* **Topic commands (FUNC-MKDN-013):** `x-aclida-parsing-mode: "topic"` commands are first-class pages
  rendered through the **same** pipeline (man parity; deliberate divergence from cobra, which
  skips help topics). Fact-driven effects fall out with no special-casing: topics declare no
  options/arguments, so Options/Arguments/Commands sections are omitted and their
  `x-aclida-long-description` is the Description body. They are discoverable through the parent's
  Commands table, marked `(topic)`.

### 4.4 Paragraph model (shared semantics)

Model text splits on blank lines (`LF [space/tab] LF`) into paragraphs; a paragraph whose lines
all start with space/tab becomes a fenced code block (``` ... ```, lines escaped per §3.6);
otherwise plain lines are escaped and emitted. Three or more consecutive blank output lines
collapse to one; every page ends with exactly one LF. The man renderer keeps its existing
`Roff.Append_Paragraphs` (verbatim blocks as `.RS/.nf/.fi/.RE`).

### 4.5 Sample rendering (shape illustration — `doc_producer_demo install` excerpt)

````markdown
<!-- Generated from the Command IR JSON dump by aclida-doc; do not edit. -->

# `doc_producer_demo install`

Install a package snapshot

## Usage

```
doc_producer_demo install [OPTIONS] <TARGET>
```

## Description

Install a package snapshot

Long-form body text...

## Options

**Output options** — Settings that affect how results are rendered.

| Option | Description |
| --- | --- |
| `--verbose, -v` | Increase verbosity (default: false) |
| `--target, -t VALUE` | Snapshot target (env: DEMO_REGISTRY; default: stable) |

## Options inherited from parent commands

| Option | Description |
| --- | --- |
| `--config, -c VALUE` | Path to the demo configuration file |

## Commands

| Command | Description |
| --- | --- |
| [`doc_producer_demo install dry-run`](doc_producer_demo-install-dry-run.md) | Preview the install plan without writing |

## Environment

| Variable | Effect |
| --- | --- |
| `DEMO_REGISTRY` | Read as the fallback value for `--target`. |

## Exit status

| Code | Meaning |
| --- | --- |
| 0 | Install completed |
| 65 | Target not found |

## See also

- [`doc_producer_demo`](doc_producer_demo.md)
````

The root page additionally begins with `# \`doc_producer_demo\``, the `info.summary`
paragraph, `Version 0.1.0`, and `Authors: Demo Maintainers, Demo Contributors` when the
`x-aclida-authors` facet is present. Byte-exact goldens live in the fixtures (§10.3); this
excerpt is illustrative, not a pin. The man renderer's §4.8 excerpt is unchanged.

### 4.6 Facet → rendering matrix (`aclida-2`)

**R** = rendered, **read** = read/tolerated and not rendered (explicit non-goal, REQ-MKDN-012 /
REQ-MAN-016). The shared reader and model are common with the man renderer (man tech spec §4.6 is
the twin matrix; a fact rendered by one format and not the other is a defect, REQ-MKDN-012).

| # | Dump key | Decision | Req |
|---|---|---|---|
| 1 | `opencli`, `schema` | strict gate, only `"aclida-2"` | REQ-MAN-001 |
| 2 | `info.title` / `summary` / `version` | root H1 (fallback root name) / summary paragraph / `Version <v>` | FUNC-MKDN-005 |
| 3 | `info.x-aclida-env-prefix` | not consumed (names already effective) | REQ-MAN-007 |
| 4 | `info.x-aclida-authors` | header `Authors: a, b` (no AUTHORS section) | FUNC-MKDN-005 |
| 5 | `info.x-aclida-epilogue` | R: `## Notes`, root only, after Exit status | REQ-MKDN-011 |
| 6 | `info.x-aclida-value-providers` | R: precedence sentence closing the root Description | REQ-MKDN-011 |
| 7 | `info.x-aclida-shortcuts` | R: `## Shortcuts` (providers paragraph; per static provider `**Provider `name`**` + `Alias | Expansion` table), root only | REQ-MKDN-011 |
| 8 | `info.x-aclida-unknown-params`, `-collected-argument-warning`, `-conflict-strategy`, `-variadic-terminator`; command overrides | read/tol, not rendered | REQ-MKDN-012 |
| 9 | `info.x-aclida-hooks` | tol, not rendered | REQ-MKDN-012 |
| 10 | `command.name` | page names, filenames, qualified invocation, H1, links | FUNC-MKDN-004/006 |
| 11 | `command.description` | summary fallback; Description fallback; Commands text | FUNC-MKDN-007/010 |
| 12 | `command.x-aclida-long-description` | Description body (preferred); topic body | FUNC-MKDN-007 |
| 13 | `command.aliases` | Commands cell `(aliases: a, b)` | FUNC-MKDN-010 |
| 14 | `command.x-aclida-category` | Commands category grouping | FUNC-MKDN-010 |
| 15 | `command.hidden` | page excluded | FUNC-MKDN-004 |
| 16 | `command.x-aclida-deprecated` / `-deprecation-message` | Description `**Deprecated:** <msg>` | FUNC-MKDN-007 |
| 17 | `command.x-aclida-parsing-mode` | `direct` suppresses `[OPTIONS]`; `topic` = first-class page + `(topic)` marker | FUNC-MKDN-006/013 |
| 18 | `command.x-aclida-builtin` | not marked | REQ-MKDN-012 |
| 19 | `command.commands[]` | recursion + Commands table + See also | FUNC-MKDN-010/014 |
| 20 | `options[].name`, `aliases`, `description`, `required`, `hidden` | Options table cell/description; hidden filtered | FUNC-MKDN-008 |
| 21 | `options[].recursive` | inherited-options derivation | FUNC-MKDN-015 |
| 22 | `options[].group` | not consumed | — |
| 23 | `options[].arguments[0]` holder (`name`, `required:false`, `arity`) | `NAME`, optional `[=NAME]`, `...` | FUNC-MKDN-008, REQ-MKDN-007 |
| 24 | holder `x-aclida-delimiter` / `-alternatives` | description part `values separated by ','` | REQ-MKDN-007 |
| 25 | `options[].x-aclida-occurrences` | `...` + `repeatable` part | FUNC-MKDN-008 |
| 26 | `options[].x-aclida-no-negation` | suppresses `--[no-]name` | FUNC-MKDN-008 |
| 27 | `options[].x-aclida-allowed` | `allowed: <text>` part (omitted when the values list is used) | FUNC-MKDN-008, REQ-MKDN-009 |
| 28 | `x-aclida-type.values` (+aliases, descriptions) | R: `Allowed values for `<name>`:` list after the table | REQ-MKDN-009 |
| 29 | `x-aclida-type.caseInsensitive` | part `case-insensitive` | REQ-MKDN-009 |
| 30 | `x-aclida-type.kind` | R for positionals and environment entries only; not for options | FUNC-MKDN-009, REQ-MKDN-010 |
| 31 | `x-aclida-default` (string/array/`""`) / `-default-hint` | `default: a, b` part; `""` no part | REQ-MKDN-007/010 |
| 32 | `options[].x-aclida-env`, `-env-allow-empty` | `env: E` part; Environment row | FUNC-MKDN-012 |
| 33 | `x-aclida-sensitive` | `sensitive value` part (options, positionals, environment) | FUNC-MKDN-008, REQ-MKDN-010 |
| 34 | `x-aclida-deprecated` (+message), options/positionals | `deprecated[: msg]` part | FUNC-MKDN-008, REQ-MKDN-010 |
| 35 | `x-aclida-category` (options, positionals) | bold category label + own table | FUNC-MKDN-008, REQ-MKDN-010 |
| 36 | `arguments[]` (`name`, `description`, `required`, `arity`, `hidden`, `x-aclida-env`) | Usage placeholder; Arguments table; env row | FUNC-MKDN-006/009/012 |
| 37 | `command.x-aclida-environments[]` + `recursive`, `hidden` | Environment standalone rows (scope: ancestors' recursive, then own) | FUNC-MKDN-012 |
| 38 | environment entry `default`/`defaultHint`/`allowed`/`required`/`type`/`sensitive`/`allowEmpty` | consolidated `(required; kind: ..; default: ..; allowed: ..; sensitive value; empty values allowed)` | REQ-MKDN-010 |
| 39 | environment entry `category`; `boolean_presence` + `presenceMeans` | category groups after the other rows; `presence-mode: ...` part | REQ-MKDN-010 |
| 40 | `command.exitCodes[]` | Exit status table | FUNC-MKDN-011 |
| 41 | `command.x-aclida-examples[]` | Examples table (code span, escaped pipe) | FUNC-MKDN-020 |
| 42 | root `command.metadata[]` | `## Metadata` table (no front matter) | REQ-MKDN-011 |
| 43 | `completion-hint`, `completion-provider`, `acceptedValues`, type `modulus`/`digits`/`delta`/`acceptsRadix`/`booleanForms`/`validators`/string constraints | read/tol, not rendered | REQ-MKDN-012 |
| 44 | `command.x-aclida-prerequisites` | not consumed | REQ-MKDN-012 |
| 44a | `info.description` | root Description fallback (never twice) | REQ-MKDN-013 |
| 44b | `info.license` | `## License`, root only | REQ-MKDN-013 |
| 44c | `info.contact` | `Contact:` header paragraph after the authors, root only | REQ-MKDN-013 |
| 44d | `info.x-aclida-man` | read, not rendered (man-only) | REQ-MKDN-013 |
| 44e | `command.x-aclida-see-also[]` | `## See also` code-span items after the links | REQ-MKDN-013 |
| 44f | `command.x-aclida-files[]` | `## Files` list | REQ-MKDN-013 |
| 44g | `command.x-aclida-standards[]` | `## Standards` | REQ-MKDN-013 |
| 44h | `command.x-aclida-history` / `x-aclida-bugs` | `## History` / `## Bugs` | REQ-MKDN-013 |
| 44i | `command.x-aclida-custom-sections[]` | `## <title>` each, after Bugs | REQ-MKDN-013 |
| 44j | `command.x-aclida-builtin-role` | read, not rendered | REQ-IRJSON-022 |
| 45 | `x-aclida-env` roll-up names (derived by the reader) | uncovered-name rows with empty effect | FUNC-MKDN-012 |
| 46 | `x-aclida-constraints[]` (any node, `recursive`) | `## Constraints` (scope of the page's command, ADR-0034; hidden dropped; shared sentence builder) | REQ-MKDN-008 |
| 47 | unknown `x-aclida-*` | tolerated, counted in `--verbose` | REQ-MAN-001 |
| 48 | `__dump-registry` node | never present | REQ-IRJSON-008 |

(Rows 31-35 keep the numbering of the option facets for the three entity kinds; the man matrix lists
them per entity.)

### 4.7 Tool CLI surface (`Aclida_Docgen.Options`)

```
usage: aclida-doc [options]

  --format FORMAT      output format: man | markdown (default: man)             REQ-MKDN-006
  --output-dir DIR     (REQUIRED) directory for generated pages (created if missing)
  --input FILE         read the dump from FILE instead of standard input
  --separator S        filename/reference separator, default "-"  (shared by both formats)
  --date YYYY-MM-DD    reproducibility date (man .TH date; accepted but unused by markdown)
  --verbose            surface unknown-member / tolerated-content warnings
  --help               usage text (exit 0)

  man-only (rejected under --format markdown):
  --section N          man section 1..9 (default: x-aclida-man.section, else 1) FUNC-MAN-009
  --title T / --source S / --manual M   .TH field overrides (> x-aclida-man)    FUNC-MAN-012
  --see-also NAME(S)   caller-supplied SEE ALSO entry, repeatable               FUNC-MAN-019
  --no-section NAME    suppress one optional man section                        FUNC-MAN-023
```

The man precedence of ADR-0035 (option > `info.x-aclida-man` > derived default) and the new
`--no-section` names (FILES, STANDARDS, HISTORY, BUGS, CUSTOM_SECTIONS, COPYRIGHT) are specified
in the man tech spec §4.5 / §4.7; none of them affects Markdown.

**Format selector decision.** Spelling `--format man|markdown` (ADR-0025's example). Default
`man`: with no selector, `aclida-doc` is behaviourally the former `aclida-man`, so the rename
is a surface alias and the Markdown renderer is strictly opt-in (`--format markdown`). An
unknown format value is a **usage error, exit 1** (REQ-MKDN-006).

**Shared vs format-specific options.** `--format`, `--output-dir`, `--input`, `--separator`,
`--date`, `--verbose`, `--help` are shared (REQ-MKDN-006's "same input, output-directory,
date/reproducibility, and verbose options"). `--date` is accepted under Markdown but has no
output effect (Markdown carries no date, FUNC-MKDN-018). The man-only flags are **rejected as
usage errors under `--format markdown`** (exit 1, clear diagnostic) rather than silently
ignored, so a script cannot believe section numbering or `.TH` overrides mattered; the
rejection is explicit, testable, and additive to the option parser (the honest alternative to
a no-op). `--separator` stays shared because the shared `Filename.Page_Name` derives Markdown
filenames with it too.

**Backward surface mapping.** `aclida-man`'s entire flag set, exit-code contract (0/1/2/3), and
stdin/file input semantics are preserved verbatim under `--format man`; only the program name
changes (`aclida-doc`). REQ-MAN-003's fixed binary-name clause is superseded by ADR-0025 and no
compatibility alias is shipped (pre-release policy, `AGENTS.md`).

**Deferred by design** (architecture hooks kept):

* **Markdown definition-list mode** — the pre-pivot intake's `Format_Markdown` (list) vs
  `Format_Markdown_Tables` (table) resolves to a **single table mode** now (FUNC-MKDN-008:
  "resolve into a single option"). A future `--markdown-style table|list` is a renderer-module
  enum value, not a redesign (the `Markdown_Renderer` style seam). No placeholder flag today
  (mirroring FUNC-MAN-027's treatment).
* **Markdown caller-supplied See also extras** — FUNC-MKDN-014's MAY; deferred (the man
  `--see-also` name(section) syntax does not map to relative `.md` links).
* **Single-page/stream Markdown output** — per-command pages are the decision; a future
  `--single-page` is additive.
* **mdoc(7)** (FUNC-MAN-027) — unchanged deferral; the `Roff`/future `Mdoc` boundary is the seam.

Validation rules are inherited: `--section` ∈ 1..9; `--separator` = 1..4 printable-ASCII chars
excluding `/ . \ SPACE` and controls; `--date` matches `YYYY-MM-DD`; `--see-also` parses
non-empty name + `(S)`; unknown flags/positionals and an invalid `SOURCE_DATE_EPOCH` are usage
errors.

## 5. SPARK Strategy

None. Every unit is `pragma SPARK_Mode (Off)` — string-heavy text processing, no proof
obligations (roadmap `spark_level: none`). The Result pattern (no exceptions) remains a house
rule; domain ranges are enforced by explicit subtypes (Section_Number 1..9, `Code_Point`,
bounded message/path lengths). `libs/cli`'s SPARK surface is untouched (no `libs/cli` change).

## 6. Dependencies

`libs/docgen` depends on exactly ONE project crate: **`aclida_common`** (manifest
`[[depends-on]] aclida_common = "*"` + `[[pins]]` path `../common`), used only for
`Aclida.Results`. Accepted consequences (documented in the crate README):

* `functional` enters the closure transitively via `Aclida.Results` (an existing project
  dependency, not a new one); `anystrings` appears in the solution through `aclida_common`'s
  manifest but no tool unit compiles against it and the executable links none of it.
* No JSON library, no Markdown library, no template engine: the hand-rolled strict reader and
  the hand-rolled renderers mirror the emitter's no-dependency decision (ADR-0023/ADR-0024).
* The no-coupling guarantee is structural: `aclida_docgen.gpr` never `with`s `aclida_cli.gpr`,
  so `Aclida.CLI.*` is not compilable from the tool at all (REQ-MKDN-001 / REQ-MAN-002's
  compile-level verifiability), enforced again by §10.5's closure check over **every** renderer.

## 7. Error Handling

### 7.1 Error model

Result pattern end to end; no exceptions escape `main`. Every error prints one
`aclida-doc: <message>[ at <document path>]` diagnostic to stderr and maps to an exit code.
Reader errors carry the document path (`$.command.commands[2].options[0]` style) and, where
feasible, the byte position; renderer/writer errors carry the page or path involved.

### 7.2 Exit codes (shared binary + format selector)

| Exit | Meaning | Sources |
|---|---|---|
| 0 | pages written | — |
| 1 | tool usage error | bad flag/value, **unknown `--format`**, **man-only flag under `--format markdown`**, missing `--output-dir`, invalid `--section`/`--separator`/`--date`/`--see-also`/`--no-section`, unreadable input source, invalid `SOURCE_DATE_EPOCH` |
| 2 | invalid dump | malformed JSON; envelope violations; schema violations on known members (each a Result error carrying its `$.path`); output-filename collision; a renderer invariant (either format) |
| 3 | environment / write failure | output-dir creation failed, unwritable file, disk-full-class I/O |

The contract is unchanged from the man tool (picocli's 0/1/2+custom shape); the only new exit-1
sources are the format selector's rejection cases (REQ-MKDN-006).

## 8. Risks and Open Questions

* **R1 (shared-core decode refactor — the top risk, settled in §3.3-§3.5).** ADR-0025's
  format-neutral core forces the reader to decode JSON escapes to UTF-8 and the man renderer to
  re-encode to `\[uXXXX]`/`\\`. This supersedes the man tech-spec §3.3 "escape-to-escape,
  never decode" decision. Mitigation: the mapping is a byte-exact inverse for the pinned corpus
  (§3.5); man goldens are pinned as a hard non-drift obligation (§10.2 group 7); the reader's
  man-specific tests are adapted, not deleted. Residual risk is confined to unpinned exotic
  escapes; the reader's escape-inventory tests cover them.
* **R2 (Markdown lint linter availability/rule scope).** markdownlint is not universally
  installed and its default rule set mixes structural and stylistic rules. Mitigation: a
  visible graceful skip, a curated config that keeps structural rules and disables documented
  stylistic ones, and `ACLIDA_DOCGEN_STRICT=1` for CI (§10.4). Accept and monitor.
* **R3 (command-category ambiguity) — RESOLVED.** The `x-aclida-categories[]` roll-up no longer
  exists (ADR-0033); the Commands grouping uses each command's own `x-aclida-category`.
* **R4 (positional kind) — RESOLVED.** The positional `x-aclida-type.kind` is emitted
  (REQ-IRJSON-019) and rendered as the `kind:` part; an untyped positional has none.
* **R5 (Examples dormancy) — RESOLVED.** `x-aclida-examples` is produced and rendered
  (FUNC-MKDN-020).
* **R7 (values list vs table).** A GFM cell cannot hold a list, so enumeration values details
  follow the table (REQ-MKDN-009); a page with many enumerated options gets several lists.
  Accepted; row order is kept so the list reads in table order.
* **R8 (constraint scope).** As in the man spec (R7), resolved by ADR-0034: a page lists the
  constraints in scope on its command (REQ-MKDN-008).
* **R6 (binary/crate rename churn).** The rename touches every file, the README, both scripts,
  the guides, and the golden root. Mitigation: §12 phase 1 is a mechanical rename with the
  existing man goldens staying green; pre-release policy permits the break.

**Phase 2 gate decisions (2026-09-25, all confirmed):**

1. Crate/binary identity: `libs/docgen` / `aclida_docgen` / `aclida-doc`, `--format
   man|markdown`, default `man` — CONFIRMED.
2. R3 command-category heuristic: first `x-aclida-categories[]` entry — ACCEPTED
   (golden-pinned; revisit if DOC-PIVOT adds a disambiguated command-category key).
   SUPERSEDED 2026-10-02: the reader never consumed that entry (the grouping was dead code);
   the producer now emits the disambiguated per-command `x-aclida-category` and the reader
   reads it.
3. `--date` under Markdown: accepted no-op — CONFIRMED.
4. R1 decode refactor: accepted (man output must stay byte-identical through the
   decode/re-encode change). The man page banner tool name was updated to `aclida-doc`
   as a separate reviewed one-line golden regeneration, per gate decision.

## 9. Framework Survey

Sources: `existing/frameworks/` (cobra/doc vendored; oclif readme; cliffy; picocli; click;
clap), the repo analyses `raw_cobra/4.2_Markdown_Documentation.md`,
`raw_cobra/4_Documentation_Generation.md`, `02_feature_catalog.md §10` (a placeholder survey —
the raw analysis and the vendored source are the substance), the pre-pivot intake
`prompt-part2-doc-generation.md`, and the read-only workbench oracle
(`existing/spec-cli/workbench/src/render/markdown.ts` + `goldens/markdown/showcase_app.md`).

* **cobra (`cobra/doc`) — the closest peer.** `GenMarkdown` / `GenMarkdownCustom` /
  `GenMarkdownTree` / `GenMarkdownTreeCustom`. **One `.md` file per command** (spaces →
  underscores; extension `.md`), recursion skipping unavailable and additional-help-topic
  commands. Per-file structure: `## <command path>` (H2), short description, optional
  `### Synopsis` (long description), a **bare fenced code block** with `UseLine()`,
  `### Examples` (fenced), `### Options` and **`### Options inherited from parent commands`**
  (both as fenced `flags.PrintDefaults()` text, not tables), and `### SEE ALSO` as Markdown
  bullets with **relative `.md` links** to parent + children (alphabetically sorted).
  Customisation via a `linkHandler` and a `filePrepender`; an auto-generation timestamp is
  appended unless disabled. Adopted: per-command `.md` files; the inherited-options section
  name and position; relative `.md` links; the bare usage fence. Rejected: the timestamp
  (determinism, FUNC-MKDN-018); fenced-`PrintDefaults` options (we use GFM tables per
  FUNC-MKDN-008); skipping help topics (we render them first-class, FUNC-MKDN-013); child
  duplication into SEE ALSO (we keep the man no-duplication rule); the `-`-in-name filename
  collision hazard cobra documents in its own comment (our shared `Filename` collision check
  makes it a Result error, exit 2).
* **oclif (`oclif readme`).** A single README with `<!-- usage -->` / `<!-- commands -->` /
  `<!-- toc -->` tag-replacement, or `--multi` (one page per topic under `--output-dir`,
  `--nested-topics-depth`); GitHub-slugger anchors for the table of contents; commands sorted
  by id, hidden filtered; source links and EJS templates. Validates the multi-page option and
  the "generator is an external command, not a runtime flag" distribution. Rejected: a template
  engine (EJS; we render in Ada), tag-replacement into a user README (we emit a standalone
  tree), TOC slugger (we use relative file links, not in-page anchors).
* **cliffy (Deno).** No native Markdown doc generator in the vendored tree (only a changelog
  entry about Markdown formatting in argument help). Confirms Markdown export is not a
  universal framework feature.
* **picocli.** No Markdown generator; its documentation path is AsciiDoc → asciidoctor via
  `picocli-codegen` (`ManPageGenerator`). Confirms Markdown is a distinct ecosystem niche and
  that a two-step AsciiDoc pipeline is the alternative ADR-0024's direct-render approach avoids.
* **click.** No Markdown generator; man pages come from the external `click-man` package.
  Confirms the external-tool distribution model (ADR-0024).
* **clap.** `unstable-markdown` is doc-comment parsing, not documentation export; `clap_mangen`
  is man-only. Confirms no Markdown export in clap.
* **Workbench (`existing/spec-cli/workbench`, read-only shape oracle).** The same worked
  superset example as the man renderer. Adopted: `# \`app\`` H1 + summary; `## Description`;
  `## Usage` with a bare fence; `## Commands available under ...` tables grouped by category
  (bold labels); `## Arguments` table; `## Options` tables grouped by category with the
  `(annotations)` tail; `## Environment` tables; `## Examples` with ```shell blocks and
  descriptions; `## Exit status` table; 3-blank-line collapse and one trailing newline;
  option/argument tokens in backticks. Divergences (each justified above): per-command pages
  and per-page H1 vs the workbench's single page with H1 app + H3 subcommands; relative `.md`
  links vs in-page anchors; ASCII `...` vs the workbench's Unicode ellipsis; the inherited
  section (man/cobra) vs the workbench's flattened option list; topic markers; **no** license
  line (the Aclida dump carries no `info.license` — verified; the workbench prints
  `License: unknown`, which we must not fabricate, FUNC-MKDN-005); no
  precedence/shortcuts/builtins/hooks/constraints/files/standards sections (superset-only
  facets the Aclida producer does not emit, man matrix parity); no auto-generation timestamp;
  escaped `<`/`>`/pipes; a dedicated `## See also` from the dump tree vs the workbench's
  `x-aclida-see-also` facet line.
* **Pre-pivot intake (`prompt-part2-doc-generation.md`).** Its in-framework `Format_Markdown` /
  `Format_Markdown_Tables` and `Root_Command.Set_Help_Format` are NULL AND VOID
  (ADR-0023/0024); its section mapping (`## Usage`, `## Options`, `## Commands`,
  `## Environment Variables`, `## See Also`, backticked tokens, inline `(default: ...)` /
  `[env: ...]`) survives as behavioural guidance, now realized by the external tool. The
  two-mode distinction resolves to the single table mode (§4.7).

## 10. Test Strategy (REQ-MKDN-002 / REQ-MKDN-003)

### 10.1 Fixture generation — real producers only, both formats

| Fixture dump | Producer | Notes |
|---|---|---|
| `test-data/dumps/showcase_app.json` | `showcase_app __dump-registry` | end-to-end golden; authors, topics, standalone env entities, exit codes, categories |
| `test-data/dumps/doc_producer_demo.json` | `doc_producer_demo` example (unchanged) | multi-subcommand tree, ancestor options, topics, env in all binding shapes, exit codes, deprecations, hidden command + options, categories, authors |
| `test-data/dumps/hello_world.json` | `hello_world __dump-registry` | root-only, mandatory sections only |

`scripts/regen_fixtures.sh` (never wired into tests) builds the producers and the `aclida-doc`
binary, re-dumps into the pinned files, then renders **both formats from the same dumps** into
a comparison tree and prints a diffstat. Committing changed fixtures or goldens is always a
reviewed, explicit act (`--force`; REQ-MKDN-002's no-auto-overwrite rule). The producer example
lives at `libs/cli/examples/doc_producer_demo/` and is never part of the tool's gpr.

### 10.2 Harness and suite layout

AUnit suite `tests/aclida_docgen_tests.gpr` + `alire.toml` (mirroring the current
`libs/man/tests` harness: one harness main registering per-module suites), single binary
`bin/aclida_docgen_tests` invoked directly (never `alr run`). Test groups:

1. **Unicode units** — `Encode`/`Decode_Next` round-trips (ASCII, 2/3/4-byte, astral),
   `Is_Valid_UTF8`, `Roff_Image` widths (BMP zero-padded to 4, astral minimal), surrogate
   rejection.
2. **Reader units** — envelope gate, tree/order decode; escape corpus: short escapes, `\u0041`
   → `A`, `\u00e9` → UTF-8 `é`, `\ud83d\ude00` → UTF-8 `😀`, lone surrogate → error, CR
   normalisation, `\\` → one backslash; malformed corpus (~12 cases) asserting kind + document
   path (REQ-MAN-001 discipline inherited).
3. **Man render-side units** — `Protect_Output_Line`: ASCII pass-through, `\`→`\\`, `-`→`\-`,
   UTF-8 `é`→`\[u00e9]`, astral `😀`→`\[u1f600]`, controls `\[u007f]`, `.`/`'` line guard,
   composed order, `Is_Pure_ASCII`.
4. **Markdown escape units** — inline metacharacter escaping (`|`, `<`, `>`, `` ` ``, `*`, `_`,
   `[`, `]`, `\`), line-start block guard set, table-cell LF collapse, `Code_Span` backtick-run
   handling, composed order.
5. **Markdown renderer units** — hand-built models (test-side builders, no JSON): H1 rules,
   header version/authors, Usage grammar (direct/topic/variadic/optional), Options table +
   fixed annotation order + category grouping, inherited derivation (nearest-wins dedup),
   Arguments annotations, Commands grouping + links + `(topic)`/aliases, Environment table
   ordering + verbatim names, Exit status, See also order + no child duplication, conditional
   omission, ASCII `...` pin.
6. **Format selector units** — default `man`; `--format markdown`; unknown format → usage
   error; man-only flag under Markdown → usage error; `--separator` applied to both.
7. **Man golden-neutrality tests** — full man pipeline over each pinned dump, byte-compare
   against the moved `goldens/man/<producer>/` tree (must be unchanged by the refactor).
8. **Markdown golden tree tests** — full Markdown pipeline over each pinned dump, byte-compare
   against `goldens/markdown/<producer>/`; the rendered page set corresponds 1:1 to the golden
   directory.
9. **Determinism** (FUNC-MKDN-018) — two full runs per format over the same dump → byte-identical
   trees.

### 10.3 Golden plan

`test-data/goldens/{man,markdown}/<producer>/` (ADR-0025 rule 4's per-format trees). The
existing man goldens (33 files) move byte-identically under `goldens/man/` in the refactor
commit. The Markdown tree pins at minimum: a root-only page (minimal envelope); the
multi-subcommand tree with inherited options; env-backed pages (prefix-derived, explicit, and
sensitive `x-aclida-env` names rendered byte-for-byte — REQ-MAN-007's testable clause);
declared exit codes; topic pages; command-category grouping; and an escaping-heavy page whose
producer strings include `\uXXXX` escapes, literal backslashes, leading `.`/`'`/`-`/`#`
characters, long paragraphs, verbatim blocks, and pipes/angle brackets in descriptions.
Updated goldens arrive only inside reviewed commits with their rationale — byte drift is always
a decision (REQ-MKDN-002). The Markdown goldens are **not** expected to byte-match the
workbench's `goldens/markdown/showcase_app.md` (different producer + §9's documented
divergences); those remain read-only shape oracles.

### 10.4 Gates — Markdown lint and man parse validity

`scripts/markdown_lint.sh` (new; style follows `groff_gate.sh`): after the golden run, for each
generated `*.md` page, if a structural Markdown linter is installed, run it with a curated
config that keeps structural rules and disables documented stylistic ones; a non-zero verdict
(rule violation) fails the check. Probe order: `markdownlint-cli2`, then `markdownlint`, then
`mdl`. If none is installed, print
`SKIP: no markdownlint found (structural lint gate skipped)` and exit 0 — a **visible** skip,
not a silent pass; with `ACLIDA_DOCGEN_STRICT=1` (CI) the skip is a hard failure. Scope:
structural validity only (exit status / error-level findings); stylistic preferences are out
of scope and tolerated visibly, mirroring REQ-MAN-005's mandoc STYLE handling.

`scripts/groff_gate.sh` is retained unchanged in behaviour for the man format (probe order
groff → mandoc → man, visible skip, `ACLIDA_DOCGEN_STRICT=1` strict); only paths and the crate
name change. The strict env var is renamed `ACLIDA_MAN_STRICT` → `ACLIDA_DOCGEN_STRICT` (one
name for the generic tool; pre-release, no compatibility alias).

### 10.5 No-coupling check (REQ-MKDN-001 / REQ-MAN-002)

`scripts/check_no_coupling.sh` is retargeted to `aclida_docgen.gpr` and
`tests/aclida_docgen_tests.gpr`: (1) asserts neither gpr contains a `with "aclida_cli` line;
(2) after `alr build`, greps **every** ALI file under the tool's and the tests' `obj/`
(including the Markdown renderer's and the dispatcher's) for `Aclida.CLI` dependency records —
any hit fails the run, naming the offending unit. Because the check walks all ALI files rather
than a module list, it covers every renderer's closure automatically (REQ-MKDN-001's "cover
every renderer's dependency closure").

## 11. Packaging — crate location and mono-repo layout

**Location: `libs/docgen/`** — a sibling Alire crate next to `libs/common`/`libs/cli`,
replacing `libs/man` in place (same slot, new identity). `libs/` is the mono-repo's crate root
precedent; the tool's whole point is crate-level independence from `libs/cli`, so a sibling
slot under `libs/` best expresses "crate, not framework". `tools/` stays dev tooling.

```
libs/docgen/
├── aclida_docgen.gpr       # Main aclida_docgen_main.adb; Executable renamed "aclida-doc"
├── aclida_docgen.adc       # crate configuration pragmas (renamed)
├── alire.toml              # name aclida_docgen; aclida_common dependency (path pin ../common)
├── README.md               # both recipes, format selector, exit codes, single-backend note
├── src/                    # flat, dash-encoded (§4.1); SPARK_Mode Off; Ada 2022; 120-col
├── tests/
│   ├── aclida_docgen_tests.gpr + alire.toml   # AUnit harness
│   └── src/                # per-module suites + both golden suites (§10.2)
├── test-data/
│   ├── dumps/              # pinned producer dumps (unchanged)
│   └── goldens/{man,markdown}/<producer>/     # per-format golden trees (ADR-0025 rule 4)
└── scripts/                # regen_fixtures.sh, groff_gate.sh, markdown_lint.sh, check_no_coupling.sh
```

**String backend: plain `String`, single standard-backend build.** The tool never touches
Aclida public APIs (no `String_Type` can leak in); its input is pure-ASCII UTF-8 bytes
(REQ-IRJSON-009 policy) and its decoded model/output text is UTF-8 handled at byte level. There
is no `Character_Type` at any boundary, so the four-backend battery has no target; the README
and `alire.toml` comment pin this single-backend justification and note the exemption
(REQ-MKDN-005). The man output stays pure ASCII; the Markdown output is UTF-8 (FUNC-MKDN-017)
and backend-independent by construction (REQ-MKDN-005: single golden set, no per-backend
variants). `libs/cli`'s multi-backend test discipline is unaffected.

**Producer example packaging:** unchanged (`libs/cli/examples/doc_producer_demo/` with its own
`.gpr` + `alire.toml`); the tool crate needs no example app itself.

## 12. Implementation Phasing

1. **Rename (mechanical)** — `libs/man` → `libs/docgen`, crate/gpr/adc/test/binary/Ada-root
   renames; goldens moved under `goldens/man/`; man goldens and existing tests green. No
   behavioural change.
2. **Unicode + decode refactor** — add `Unicode`; move JSON-escape handling into `Json_Reader`
   (decode to UTF-8); replace `Roff_Escape.Protect_String` with `Protect_Output_Line`; adapt
   reader/renderer unit tests; **prove man goldens byte-identical** (§3.5).
3. **Format selector + dispatcher** — `Options.Output_Format` + `--format` (default man),
   `Renderer` dispatcher, shared `Page` types, man-only-flag rejection; format-selector tests.
4. **Markdown escaping + buffer** — `Markdown_Escape` and `Markdown` (heading/table/fence/list
   emitters); escape unit tests.
5. **Markdown renderer** — sections in the fixed §4.3 order, facet matrix §4.6, cross-links,
   category grouping, inherited options, topic markers; renderer unit tests.
6. **Goldens + gates + docs** — extend `regen_fixtures.sh` to both formats; pin
   `goldens/markdown/`; `markdown_lint.sh`; retarget `groff_gate.sh` / `check_no_coupling.sh`;
   README + `docs/guide/how-to/markdown-docs.md` + `man-pages.md` updates; architecture note;
   roadmap update via `tools/roadmap.ts`.

Sequencing note: phases 1-2 run on today's producer dumps (valid documents) so the man side
stays fully functional while the shared core is refactored; Markdown output lands only after
phase 4, keeping the two formats independently verifiable throughout.

## 13. Traceability (requirements coverage matrix — all 25 UIDs; rows added 2026-10-03 first)

| Requirement | Resolved by |
|---|---|
| FUNC-MKDN-020 | §4.3 Examples (table, escaped pipe), §4.6 row 41 |
| REQ-MKDN-007 | §4.3 Options bullets (optional value, delimiters, default hint) |
| REQ-MKDN-008 | §3.2 constraint model (shared with man), §4.3 Constraints, §4.6 row 46 |
| REQ-MKDN-009 | §4.3 values list + `case-insensitive`, §4.6 rows 27-29 |
| REQ-MKDN-010 | §4.3 Arguments / Environment suffix grammar and category groups, §4.6 rows 30-39 |
| REQ-MKDN-011 | §4.3 value precedence, Shortcuts, Notes, Metadata; §4.6 rows 5-7, 42 |
| REQ-MKDN-012 | §4.6 (read / not-rendered rows), §10.3, §14 |
| REQ-MKDN-013 | §3.2 documentation facts, §4.3 Files .. License + See also entries, §4.6 rows 44a-44i |


| Requirement | Resolved by |
|---|---|
| FUNC-MKDN-001 | §1, §1.1, §6 (dump-only input, pipe recipe, no registry/help-IR access, no parallel metadata store) |
| FUNC-MKDN-002 | §3.6, §4.3, §10.4 (GFM/CommonMark output, static-site consumable, lint gate) |
| FUNC-MKDN-003 | §1, §2, §11 (one binary with a format selector; no runtime flag; no `libs/cli` entry point) |
| FUNC-MKDN-004 | §4.3 (one page per non-hidden command, recursive; hidden excluded) |
| FUNC-MKDN-005 | §4.3 header (H1 app name + version + authors; absent fields omitted) |
| FUNC-MKDN-006 | §4.3 Usage, §4.7 (fenced usage grammar; ASCII `...`) |
| FUNC-MKDN-007 | §4.3 Description (long preferred, fallback short, omitted when absent) |
| FUNC-MKDN-008 | §4.3 Options (GFM table, dump order, category grouping, annotation tail) |
| FUNC-MKDN-009 | §4.3 Arguments, §4.6 rows 32-36 (name/description/kind-when-present/annotations) |
| FUNC-MKDN-010 | §4.3 Commands (qualified links, registration order, category grouping) |
| FUNC-MKDN-011 | §4.3 Exit status (table, declaration order, omitted when absent) |
| FUNC-MKDN-012 | §4.3 Environment (one table, verbatim names, standalone + bound + roll-up) |
| FUNC-MKDN-013 | §4.3 topic commands (first-class pages + `(topic)` marker) |
| FUNC-MKDN-014 | §4.3 See also (parent + siblings, registration order, no invented refs) |
| FUNC-MKDN-015 | §4.3 Options inherited (dump-tree derivation, dedup, dedicated subsection) |
| FUNC-MKDN-016 | §3.6 (pipe escaping, code-span tokens, `<`/`>` escaping, block guard) |
| FUNC-MKDN-017 | §3.4, §3.6, §11 (decode `\uXXXX` to UTF-8, lossless, single golden set) |
| FUNC-MKDN-018 | §4.2, §10.2 group 9 (byte-identical runs; no timestamps/locale/PID) |
| FUNC-MKDN-019 | §4.3 (conditional omission; no empty heading/table/placeholder) |
| REQ-MKDN-001 | §1, §4.1, §6, §10.5 (one generic crate; shared reader/model/writer/options/errors; no `Aclida.CLI.*`; closure check per renderer) |
| REQ-MKDN-002 | §10.1-§10.3 (real-producer fixtures, reuse the three pinned dumps, explicit reviewed regen, byte-stable Markdown goldens) |
| REQ-MKDN-003 | §10.4 (markdownlint best-effort, visible skip, CI strict) |
| REQ-MKDN-004 | §2, §10.1 (reuse `doc_producer_demo`; no new producer example) |
| REQ-MKDN-005 | §3.2, §11 (backend-independent by construction; single golden set; single-backend build) |
| REQ-MKDN-006 | §4.7, §7.2 (format selector, default man, additive renderers, unknown format = exit 1) |

## 14. Scope notes (revised 2026-10-03, no requirement edits)

* **Definition-list Markdown mode deferred.** FUNC-MKDN-008's two-mode intake hint resolves to
  a single table mode; a future `--markdown-style table|list` is an additive renderer enum
  (§4.7), no placeholder flag now.
* **Separate `index.md` not emitted.** The root command page is the navigation index (§4.3).
* **Command-category grouping uses the command's own `x-aclida-category`** (§4.6 row 14); the
  removed `x-aclida-categories[]` roll-up is not read (ADR-0033).
* **Positional kind is rendered** from `x-aclida-type.kind` (FUNC-MKDN-009 amendment); an untyped
  positional has no kind part (former R4 resolved).
* **Examples are produced** by every producer (REQ-IRJSON-016) and rendered (FUNC-MKDN-020); the
  former dormancy R5 is resolved.
* **Facets rendered since 2026-10-03:** constraints (REQ-MKDN-008), enumeration values lists and
  `case-insensitive` (REQ-MKDN-009), positional/environment parity (REQ-MKDN-010), value
  precedence, Shortcuts, Notes, Metadata (REQ-MKDN-011). **Explicit non-goals** (REQ-MKDN-012 /
  REQ-MAN-016): completion hints/providers, built-in markers, info parser settings, hooks,
  type members already carried by the Allowed text, `acceptedValues`, `x-aclida-env-prefix`,
  `x-aclida-prerequisites`, YAML front matter.
* **`info.license` not consumed** (absent from the producers): the header must not fabricate a
  license line (FUNC-MKDN-005).
* **Man edge amendments** (§3.5): non-ASCII command names yield UTF-8 filenames; the man tech-spec
  §3.3 escape-to-escape decision is superseded by the format-neutral core.
* **`ACLIDA_MAN_STRICT` -> `ACLIDA_DOCGEN_STRICT`** rename (pre-release, no alias).
* Open for the maintainer: the variadic terminator `++` is not rendered. (The constraint
  listing follows the command scope of ADR-0034.)
