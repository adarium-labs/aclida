# Technical Specification: Text Reflow (`aclida_reflow`)

**Roadmap ID:** TEXT-REFLOW
**Requirements:**
FUNC-REFLOW-005, FUNC-REFLOW-006, FUNC-REFLOW-007, FUNC-REFLOW-008, FUNC-REFLOW-009,
FUNC-REFLOW-010, FUNC-REFLOW-011, FUNC-REFLOW-012, FUNC-REFLOW-013, FUNC-REFLOW-014, FUNC-REFLOW-015, FUNC-REFLOW-016, FUNC-REFLOW-017,
FUNC-REFLOW-020, FUNC-REFLOW-021, FUNC-REFLOW-022, FUNC-REFLOW-023, FUNC-REFLOW-024,
FUNC-REFLOW-025, FUNC-REFLOW-026, FUNC-REFLOW-027, FUNC-REFLOW-028, FUNC-REFLOW-029,
FUNC-REFLOW-030, FUNC-REFLOW-031, FUNC-REFLOW-032, FUNC-REFLOW-033, FUNC-REFLOW-034,
FUNC-REFLOW-040, FUNC-REFLOW-041, FUNC-REFLOW-042, FUNC-REFLOW-043, FUNC-REFLOW-044, FUNC-REFLOW-045, FUNC-REFLOW-046,
FUNC-REFLOW-050, FUNC-REFLOW-051, FUNC-REFLOW-052, FUNC-REFLOW-053, FUNC-REFLOW-054,
FUNC-REFLOW-060, FUNC-REFLOW-061, FUNC-REFLOW-062
**Date:** 2026-05-13
**Status:** Implemented (roadmap TEXT-REFLOW done)

## Revision History

| Date       | Status | Notes |
|------------|--------|-------|
| 2026-05-13 | Draft  | Initial design produced from Phase 1 sdoc (43 UIDs across 8 sub-areas) + canonical spec §6 + scaffolding crate (`libs/reflow/`, `alire.toml` already pins `umwi`, `aclida_style`, `anystrings`). |

---

## 1. Overview

`aclida_reflow` is the text-reflow companion crate of the Aclida ecosystem. It transforms a UTF-8 `String_Type` containing optional ANSI escape sequences into a wrapped, indented, or truncated `String_Type` suitable for terminal emission. Width is measured in display columns via `umwi`; ANSI sequences are tokenised and preserved across line breaks but never participate in width accounting.

The crate has five concentric responsibilities:

1. **Tokenisation.** Split input into a stream of opaque tokens: `Word`, `Whitespace_Run`, `Newline`, `Ansi_Escape`. Tabs are expanded to spaces at tokenisation time relative to the running visible column.
2. **Width measurement.** Every column count flows through `Umwi.Count (Umwi.UTF8_String (Raw), Width_Config).Width` — never `String'Length`, never a hand-rolled tally. Default `Width_Config` is provided by `Wrap_Options.Ambiguous_Wide` mapping (see §4.6).
3. **Greedy wrap.** `Wrap` produces one or more output lines whose visible width is ≤ `Wrap_Options.Width`, applying `Initial_Indent` to the first line and `Subsequent_Indent` to every later line, with `Long_Word_Mode` choosing between overflow and break-anywhere when a single word exceeds the budget.
4. **Paragraph awareness.** `Fill` extends `Wrap` to multi-paragraph input: blank-line runs (≥1 line containing only whitespace or zero characters) become paragraph separators and are preserved verbatim between wrapped paragraphs.
5. **Auxiliary operators.** `Indent`/`Dedent` (line-level, no width logic), `Truncate` (cluster-walk to the target column, optional styled ellipsis), plus internal ANSI-stack management used by all wrappers when `Preserve_Ansi => True`.

The crate **consumes** `umwi` for grapheme widths and **shares** ANSI-classification knowledge with `aclida_style` (the active-style stack model and the CSI/Fe tokeniser shape). `aclida_reflow` does **not** parse SGR parameters — sequences are stored as opaque byte spans, replayed verbatim, and closed by `ESC [ 0 m` when a line break interrupts an active style.

**In scope (this spec):**

- `Wrap_Options` record with `Width`, `Initial_Indent`, `Subsequent_Indent`, `Tab_Width`, `Break_On_Hyphens`, `Preserve_Ansi`, `Ambiguous_Wide`, `Long_Word_Policy` (FUNC-REFLOW-005..009).
- `Long_Word_Mode` enum: `Overflow`, `Break_Anywhere` (FUNC-REFLOW-005).
- Single-paragraph `Wrap` (FUNC-REFLOW-010..017).
- Multi-paragraph `Fill` (FUNC-REFLOW-020..024).
- `Indent` and `Dedent` (FUNC-REFLOW-025..029).
- `Truncate` with styled-ellipsis support (FUNC-REFLOW-030..034).
- ANSI preservation across wraps (FUNC-REFLOW-040..046), including the §6.4 golden test.
- Width policy mediated by `umwi` (FUNC-REFLOW-050..054).
- Tab expansion at tokenisation time (FUNC-REFLOW-060..062).

**Out of scope:**

- Style construction → `aclida_style` (consumed in tests only; not a runtime call site for v1).
- UAX #14 line-breaking algorithm → future enhancement (canonical spec §6.5). v1 breaks on whitespace + adjacent wide grapheme boundaries only.
- Hyphenation dictionaries / soft hyphens. `Break_On_Hyphens => True` is honoured as a no-op in v1 (see §8, OQ-2).
- BiDi reordering / RTL line composition.
- Box drawing, padding, alignment → `aclida_layout`.

The design tracks Python's `textwrap` for the multi-paragraph contract (`fill` joins paragraphs with `\n` runs), Go's `muesli/reflow` for the ANSI-aware tokeniser and active-style replay, and Rust's `textwrap` crate for the `Wrap_Options`-style configuration record.

---

## 2. Affected Packages

### Added (flat `libs/reflow/src/`, per project mandate)

| Unit (file) | Purpose |
|---|---|
| `Aclida.Reflow` (`aclida-reflow.ads`) | **Sole public package of the crate.** Declares `Long_Word_Mode`, `Wrap_Options`, `Default_Wrap_Options` constant, and the five public functions `Wrap`, `Fill`, `Indent`, `Dedent`, `Truncate`. Mirrors `Aclida.Style`'s single-flat-package shape (see `docs/tech-specs/styled-output.md` §2, Phase 3 gate revision note: re-export-only child packages were rejected as an anti-pattern). Internal helpers live in the package body in Phase 3 — see §2 "Internal modules". |

### Internal modules (package body only, not exposed)

| Module (private to body) | Purpose |
|---|---|
| `Reflow.Tokens` (body-local helper) | Tokeniser producing `Token_Vector`. Handles tab expansion, CRLF/LF normalisation for `Wrap` (single paragraph) vs paragraph-break detection for `Fill` (multi-paragraph). |
| `Reflow.Ansi` (body-local helper) | CSI / Fe classifier (matches `Aclida.Style.Strip_Ansi`'s state machine shape), active-style stack maintenance, line-break style replay. |
| `Reflow.Wrapper` (body-local helper) | Greedy fit loop, indent application, long-word policy dispatch, output assembly via `anystrings.Concat` + `Append_Character`. |

Per `libs/reflow/src/AGENTS.md` ("Do NOT create subdirectories — flat src/ only"), these are **not** separate `.ads`/`.adb` files. They are nested packages or sectioned helpers inside `aclida-reflow.adb`. The names appear only as commentary section banners in the body.

### Kept (already scaffolded)

| Unit | Notes |
|---|---|
| `aclida_reflow.gpr` | Existing scaffolding. Phase 3 mirrors `aclida_style.gpr`'s `build_mode` + `coverage_mode` pattern. No changes required by this spec. |
| `alire.toml` | Already pins `anystrings = "~0.1.0"`, `umwi = "~0.1.0"`, `termicap = "^1.0.0"`, `aclida_style = "*"` (path-pinned to `../style`), `functional`, `sparklib`, `gnatprove`, `distance`, `vaton`. No changes required. |
| `libs/reflow/src/AGENTS.md` | Conventions stay authoritative; this spec complies with them (flat src/, spec-first, Result pattern, no exceptions). |
| `libs/reflow/src/aclida-reflow.ads` | Current placeholder (`package Aclida.Reflow is end Aclida.Reflow;`). Phase 3 fills it. |

### Dependency direction

```mermaid
flowchart TD
    Cli["aclida_cli (future help-renderer consumer)"] --> Reflow["aclida_reflow"]
    Reflow --> Umwi["umwi (Count, Configuration, UTF8_String)"]
    Reflow --> Any["anystrings (String_Type, Concat, Get_Slice, ...)"]
    Reflow --> Style["aclida_style (consumed for SHARED ANSI classification only, see §6)"]
    Reflow --> Common["aclida_common (currently empty for this crate; reserved for Results if a Try_* form is added later)"]
```

As built, `libs/reflow/alire.toml` depends on `anystrings`, `umwi` and
`aclida_style` (plus `gnatprove`, `sparklib`); there is no `aclida_common`
dependency.

`aclida_reflow` MUST NOT depend on `aclida_cli`, `aclida_layout`, `aclida_prompts`, `aclida_progress`. Per canonical spec §6 (`existing/frameworks-analysis/aclida_terminal_libs_spec.md` line 174), the hard dependency on `aclida_style` is accepted as the recommended choice ("ANSI preservation is part of the value proposition").

---

## 3. Type Design

### 3.1 Public types

| Type | Visibility | Definition (informal) | Requirement |
|---|---|---|---|
| `Long_Word_Mode` | public enum | `(Overflow, Break_Anywhere)` | FUNC-REFLOW-005 |
| `Wrap_Options` | public record | Width, indents, tab width, break flags, ANSI preservation, ambiguous-width policy, long-word policy | FUNC-REFLOW-005..009 |
| `Default_Wrap_Options` | public constant | All defaults per FUNC-REFLOW-005..009 (Width=80, indents=empty, Tab_Width=8, Break_On_Hyphens=True, Preserve_Ansi=True, Ambiguous_Wide=False, Long_Word_Policy=Overflow) | FUNC-REFLOW-005..009 |

### 3.2 `Wrap_Options` record layout

```ada
type Long_Word_Mode is (Overflow, Break_Anywhere);

type Wrap_Options is record
   Width             : Positive       := 80;                        -- FUNC-REFLOW-005
   Initial_Indent    : String_Type    := Null_String_Type;          -- FUNC-REFLOW-006
   Subsequent_Indent : String_Type    := Null_String_Type;          -- FUNC-REFLOW-007
   Tab_Width         : Positive       := 8;                         -- FUNC-REFLOW-008
   Break_On_Hyphens  : Boolean        := True;                      -- FUNC-REFLOW-009
   Preserve_Ansi     : Boolean        := True;                      -- FUNC-REFLOW-041
   Ambiguous_Wide    : Boolean        := False;                     -- FUNC-REFLOW-051
   Long_Word_Policy  : Long_Word_Mode := Overflow;                  -- FUNC-REFLOW-005
end record;
```

**Declaration order constraint (Ada-conventions skill):** `Long_Word_Mode` is declared **before** `Wrap_Options` because the latter references the former in a default expression. The `.ads` will use a forward-decl-free layout (enum first, record second).

**Why `Long_Word_Policy` and not `Long_Word_Policy_Mode`?** FUNC-REFLOW-005 fixes the field name as `Long_Word_Policy`. The type carrying its value is `Long_Word_Mode` (also fixed by sdoc literal). Ada permits this divergence.

**Default symbol naming:** `Default_Wrap_Options` (not `Default`, not `Wrap_Options_Default`) — matches `Aclida.Style.Default_Style` precedent.

`Null_String_Type` here denotes whatever empty-value the project's `String_Types.String_Type` exposes — Phase 3 will resolve to the canonical empty literal (e.g., `String_Types.Empty` or `To_String_Type ("")`). The sdoc default is "the empty string" without committing to a constructor name.

### 3.3 No public error types (rationale)

All five public functions return `String_Type` directly. No `Result_Type` instantiation is needed because:

- Tokenisation cannot fail: malformed UTF-8 falls back to byte-level scanning (see §7).
- A malformed ANSI sequence is treated as a stray `ESC` byte and forwarded to the output exactly as `Aclida.Style.Strip_Ansi` would treat it (FUNC-REFLOW-044). No error escapes.
- Width 0 / negative inputs are forbidden by the `Positive` Ada subtype — Ada's constraint check fires at the call site, not inside the library.
- `Truncate` width 0 is permitted by FUNC-REFLOW-030 ("non-negative `Natural`") — but the sdoc actually fixes `Width : Positive`. Phase 3 follows the sdoc; passing 0 is a caller error, raised by Ada subtype check at the boundary (this is the only acceptable exception in the API, and it is raised by the Ada runtime, not by library code).

If observability needs (verbose logging of tokeniser decisions) ever justify a diagnostic variant, the precedent set by `aclida_style.Try_Hyperlink` (Phase 2 OQ-4 resolution) shows how to add a `Try_*` form alongside the total function. **Not in scope for v1.**

---

## 4. Interface Design

The public spec finalises canonical `aclida_terminal_libs_spec.md` §6.2 with field-name and default-value updates folded from the approved sdoc UIDs. Pseudocode (final signatures determined in Phase 3 `.ads` writing).

### 4.1 Single-paragraph wrap

```
function Wrap
   (Text    : String_Type;
    Options : Wrap_Options := Default_Wrap_Options) return String_Type;
```

Behaviour (FUNC-REFLOW-010..017):

1. **Empty input → empty output** (FUNC-REFLOW-017). No leading indent is emitted for empty input.
2. **CRLF/LF normalisation.** All `U+000A` and `U+000D U+000A` runs inside `Text` are replaced with a single `U+0020` (space) before tokenisation — `Wrap` treats input as a single paragraph regardless of embedded newlines (FUNC-REFLOW-010, canonical spec §6.2 lines 560-561). Use `Fill` (§4.2) when paragraph awareness is required.
3. **Tokenisation.** Stream input into `Word`, `Whitespace_Run`, `Ansi_Escape` tokens; tabs expanded per §4.7 (FUNC-REFLOW-060..062).
4. **Greedy fit.** Maintain `current_visible_width` per line, starting at `Visible_Width (Initial_Indent)` for line 1 and `Visible_Width (Subsequent_Indent)` for every later line (FUNC-REFLOW-011, 012).
5. **Style replay.** When `Preserve_Ansi => True` and the active-style stack is non-empty when a line break is chosen, emit `ESC [ 0 m` at end-of-line and re-emit the active style at the start of the next line (after the indent) — see §4.6 and the golden test in §6.4 of the canonical spec (FUNC-REFLOW-042, 043, 045).
6. **Long-word policy** (FUNC-REFLOW-015):
   - `Overflow`: place a word that exceeds `Options.Width - Visible_Width (Subsequent_Indent)` on its own line; the line's visible width will exceed `Options.Width` (documented overflow).
   - `Break_Anywhere`: splits the long word at grapheme-cluster boundaries via `Umwi.Clusters`/`Umwi.Next_Cluster`, so every emitted line fits within `Options.Width`. A single cluster wider than `Options.Width` (e.g. a wide emoji and a near-zero budget) falls back to overflow for that one cluster only (documented edge case). **OQ-1 resolved by umwi fork.**
7. **Output assembly.** Lines are joined by `U+000A` (single line-feed, never CRLF). No trailing newline is appended (FUNC-REFLOW-013). Output is constructed entirely through `anystrings.Concat` / `Append_Character` against an accumulator — no `Unbounded_String`, no plain `String`.

`Wrap` is referentially transparent with respect to `(Text, Options)`. No global state.

### 4.2 Multi-paragraph fill

```
function Fill
   (Text    : String_Type;
    Options : Wrap_Options := Default_Wrap_Options) return String_Type;
```

Behaviour (FUNC-REFLOW-020..024):

1. **Paragraph split.** Scan `Text` for blank-line runs. A line is "blank" if its content between two `U+000A` boundaries is empty or consists entirely of `U+0020` / `U+0009` / `U+000D`. Two or more blank lines form a paragraph separator (FUNC-REFLOW-021). The **exact run count of blank lines** between two non-blank paragraphs is preserved verbatim in the output (FUNC-REFLOW-021).
2. **Per-paragraph wrap.** Each non-blank paragraph is wrapped with `Wrap (Paragraph_Text, Options)` — including the embedded-newline normalisation rule of §4.1 step 2 (FUNC-REFLOW-020).
3. **Initial-indent scope** (FUNC-REFLOW-022): `Options.Initial_Indent` applies to the first line of the **first paragraph only**. For all later paragraphs, the first line of the paragraph uses `Options.Subsequent_Indent` (matching Python `textwrap.fill` semantics). This is the most common reading of "initial indent" across reference frameworks (Python, Rust `textwrap`).
4. **Empty input → empty output** (FUNC-REFLOW-024). No trailing newline.

### 4.3 Indent / Dedent

```
function Indent (Text : String_Type; Prefix : String_Type) return String_Type;
function Dedent (Text : String_Type) return String_Type;
```

Behaviour (FUNC-REFLOW-025..029):

- `Indent` (FUNC-REFLOW-025): split `Text` on `U+000A`; prepend `Prefix` to every line including the first; rejoin with `U+000A`. If a line is empty, it stays empty (no prefix) — matches Python `textwrap.indent` with `predicate=lambda s: s.strip()`. **No width logic, no `Wrap_Options`** — the canonical spec line 569 takes only `(Text, Prefix)`.
- `Dedent` (FUNC-REFLOW-026): compute the longest common leading whitespace run (sequence of `U+0020`/`U+0009`) across all non-empty lines; strip that exact byte prefix from every line. Empty lines are ignored when computing the common prefix (FUNC-REFLOW-027) and pass through unchanged. If the common prefix is empty, the input is returned unchanged (FUNC-REFLOW-028).
- Both operate line-by-line; **neither touches ANSI sequences** — they are pass-through bytes in a line's content (FUNC-REFLOW-029).
- Idempotence: `Indent (Indent (T, P), P) = Indent (T, P & P)` (compositional); `Dedent (Dedent (T)) = Dedent (T)` (idempotent after first call — common prefix is necessarily empty on the second pass).

### 4.4 Truncate

```
function Truncate
   (Text     : String_Type;
    Width    : Positive;
    Ellipsis : String_Type := To_String_Type ("…")) return String_Type;
```

Behaviour (FUNC-REFLOW-030..034):

1. **Width measurement.** Compute `W := Umwi.Count (Umwi.UTF8_String (As_UTF_8 (Text)), Default_Width_Config).Width`. If `W <= Width`, return `Text` unchanged (FUNC-REFLOW-030).
2. **Ellipsis budget.** Compute `E := Visible_Width (Ellipsis)`. If `E >= Width`, return `Ellipsis` truncated to fit — concretely, if `E > Width` we return the longest prefix of `Ellipsis` whose visible width is ≤ `Width`. If `E = Width`, return `Ellipsis` unchanged (FUNC-REFLOW-032).
3. **Cluster walk.** Iterate clusters from the start of `Text`, accumulating a byte-prefix whose visible width is ≤ `Width - E`. Stop at the last cluster boundary that satisfies the budget. **Implementation note (OQ-1):** since `umwi` exposes no public cluster iterator, the body uses incremental `Umwi.Count` calls on growing byte-prefixes to detect the boundary — O(N²) in the worst case but acceptable for help-text sizes (< 1 KiB).
4. **ANSI preservation** (FUNC-REFLOW-031): ANSI tokens within the kept prefix are emitted verbatim. If the cut point is inside an active style (i.e., the active-style stack is non-empty at the boundary), the result is `<kept prefix> & Ellipsis & ESC[0m` — the ellipsis appears **inside** the active style so it is rendered with the same colour/attributes as the surrounding text (canonical UX: the user sees a styled `…` rather than an out-of-band marker). The full reset closes any active SGR.
5. **Default ellipsis** (FUNC-REFLOW-033): `To_String_Type ("…")` — the single Unicode code point `U+2026` (HORIZONTAL ELLIPSIS), one display column.
6. **Empty input** (FUNC-REFLOW-034): return empty `String_Type` unchanged regardless of `Width`.

`Truncate` does NOT consult `Wrap_Options.Ambiguous_Wide` — it uses `Umwi.Default` (which maps to `Context => Narrow`). If callers need wide-ambiguous truncation, they pre-measure via `aclida_style.Visible_Width` with their own `Umwi.Configuration` and call `Truncate` only as a fallback. (See OQ-3 in §8.)

### 4.5 ANSI handling

**Token model** (FUNC-REFLOW-040):

- `CSI`: `ESC [ <params> <final>` where `<params> ⊂ 0x30..0x3F ∪ 0x20..0x2F` and `<final> ∈ 0x40..0x7E`. The whole sequence is a single opaque `Ansi_Escape` token.
- `Fe`: `ESC <byte>` where `<byte> ∈ 0x40..0x5F` and is **not** `0x5B` (`[`, which would have started a CSI). Two-byte opaque `Ansi_Escape` token.
- A stray `ESC` (followed by EOF or by a byte outside the above ranges) is dropped from the output (FUNC-REFLOW-044, matching `Aclida.Style.Strip_Ansi`).

**No SGR parameter parsing** (FUNC-REFLOW-040 last clause): the wrapper does not interpret the digits between `ESC [` and the final byte. It only distinguishes "this CSI is an SGR with final byte `m` and params == `0` exactly" (full reset; clears the active-style stack) from "any other SGR / CSI" (push onto the active-style stack).

**Active-style stack** (FUNC-REFLOW-045, 046):

- A bounded `Token_Index_Vector` (or equivalent) recording, for each non-reset SGR seen so far in the current line's source position, the byte-range index of the original token.
- An SGR with parameter list exactly `0` (i.e., the three bytes `ESC [ 0 m` and only those three, plus any tolerated leading `;0;` variants per FUNC-REFLOW-046 — conservatively, **any SGR whose parameter list contains a 0 token clears the stack**, matching `aclida_style`'s reset detection).
- At a wrap point, the stack contents are replayed verbatim at the start of the next non-empty output line, after the `Subsequent_Indent`.

**Reset shape** (FUNC-REFLOW-046): the wrapper emits `ESC [ 0 m` (three bytes, parameter `0`) at end-of-line when the stack is non-empty. It does NOT emit per-attribute close codes (`22`, `23`, etc.) — this matches `Aclida.Style.Render`'s full-reset policy (`docs/tech-specs/styled-output.md` §4.3 step 4).

### 4.6 Width policy

Every visible-width measurement in the body is computed by exactly one expression shape:

```ada
function Visible_Width
   (Raw            : String_Type;
    Ambiguous_Wide : Boolean) return Natural
is
   Config : constant Umwi.Configuration :=
     (Context              => (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow),
      Honor_Emoji_Selectors => True,
      Honor_Emoji_Modifiers => True,
      Reject_Illegal        => False);
begin
   return Natural (Umwi.Count (Umwi.UTF8_String (As_UTF_8 (Raw)), Config).Width);
end Visible_Width;
```

This mirrors `libs/style/src/aclida-style.adb:632-645`. **The `Wrap_Options.Ambiguous_Wide : Boolean` field is the public knob; the body translates it to `Umwi.Configuration.Context := (Narrow | Wide)` at every Umwi call site** (FUNC-REFLOW-050, 051, 052). The sdoc's reference to "`Ambiguous_Wide`" as if it were an umwi field is a factual error — see §8 OQ-2 and §15 Phase 1 Sync.

**Defaults** (FUNC-REFLOW-051): `Ambiguous_Wide => False`, matching Python `wcwidth` convention and `aclida_style.Visible_Width`'s `Umwi.Default`.

**Width budget never includes the indent's measurement twice** (FUNC-REFLOW-053): the wrapper starts each line with `current := Visible_Width (Indent_For_This_Line, Options.Ambiguous_Wide)`, then accumulates token widths from there.

**ANSI tokens contribute 0 columns** (FUNC-REFLOW-054): the tokeniser tags `Ansi_Escape` tokens with `Width => 0` regardless of `umwi`'s opinion on the bytes themselves. This is enforced at the token-construction site, not at the `Umwi.Count` site (which would otherwise see escape bytes as Cc control chars).

### 4.7 Tab expansion

At tokenisation time (FUNC-REFLOW-060, 062):

1. Maintain a running `current_column : Natural` starting at 0 at the start of each input line.
2. On encountering `U+0009`, compute `Pad := Options.Tab_Width - (current_column mod Options.Tab_Width)` (FUNC-REFLOW-061) and emit `Pad` spaces (`U+0020`) into the token stream. `Pad` is always in `1 .. Tab_Width` — a tab at a column already aligned to `Tab_Width` produces a full `Tab_Width`-column jump.
3. For all other characters, advance `current_column` by their visible width.
4. **No `U+0009` survives into the wrapped output** (FUNC-REFLOW-062). The wrapper's later stages see only spaces.

`Tab_Width` is `Positive`, so the Ada subtype prevents `0`; FUNC-REFLOW-008's "≥ 1" is enforced by the type system.

---

## 5. SPARK Strategy

Roadmap entry sets `spark_level = none` for TEXT-REFLOW. This spec aligns with that level and the `aclida_style` precedent (`docs/tech-specs/styled-output.md` §5):

| Module | Phase 3 SPARK_Mode | Phase 8 candidate | Rationale |
|---|---|---|---|
| `Aclida.Reflow` (spec) | `On` | — | Pure declarations; declarative shape for proof-friendly downstream callers. |
| `Aclida.Reflow` (body) | `Off` | No (orchestrator only) | Dynamic anystrings concatenation, calls into `Umwi.Count` (`UTF8_String` decode), and active-style stack updates are not yet SPARK-friendly. |
| Internal tokeniser | `Off` | Silver (Phase 8 stretch) | State machine over UTF-8 bytes — provable with `Loop_Invariant` over byte index. |
| Internal ANSI classifier | `Off` | Silver (Phase 8 stretch) | Pure, bounded, total — mirrors `Aclida.Style.Stripping` candidate. |
| Internal greedy wrapper | `Off` | No | Heavy on dynamic string growth; better invested elsewhere. |
| `Indent`, `Dedent` | `Off` | Silver (Phase 8 stretch) | Pure line-level operations, no Umwi calls; tractable. |
| `Truncate` | `Off` | No | O(N²) Umwi cluster boundary search; postpone until `umwi` exposes a cluster iterator. |

**Phase 3 ships every body with `SPARK_Mode => Off`.** Phase 8 considerations are advisory only.

No package in this crate uses tasking, exceptions (other than Ada subtype-check failures at the boundary, see §3.3), or access types. All error paths return well-defined `String_Type` values or pass through unchanged. This matches the no-exceptions mandate of `libs/reflow/src/AGENTS.md` and the ada-conventions skill.

`pragma Pure` is **not** declared on `Aclida.Reflow` because the body calls `Umwi.Count`, which is not `Pure`. `pragma Preelaborate` is also unsuitable. The current placeholder (`package Aclida.Reflow is end Aclida.Reflow;`) carries no pragma — Phase 3 adds none.

---

## 6. Dependencies

### Runtime (already pinned in `libs/reflow/alire.toml`)

| Crate | Version pin | Use |
|---|---|---|
| `anystrings`   | `~0.1.0` (path pin) | `String_Type`, `Concat`, `Append_Character`, `Get_Slice`, `As_UTF_8`, `Get_Length`, `Find_Index` — for tokeniser byte-range slicing and output assembly |
| `umwi`         | `~0.1.0`            | `Count`, `Configuration`, `UTF8_String`, `Counts.Width`, `Context (Narrow | Wide)` — for every visible-width measurement |
| `aclida_style` | `*` (path pin to `../style`) | Hard dependency per canonical spec §6 line 174. Consumed at runtime in v1 for **type re-use only** (no behavioural calls): the tech-spec leaves a door open for sharing the CSI/Fe classifier and `Strip_Ansi`'s state-machine table once they are made body-internal helpers. v1 does NOT call `Render`, `Visible_Width`, or `Strip_Ansi` from `Aclida.Style`. **Rationale for hard dep regardless:** prevents version skew when `aclida_layout` (which depends on both) is added; matches canonical spec recommendation. |
| `functional`   | `^4.0.0` (commit pin) | Reserved; no current direct use |
| `sparklib`     | `^15.1.0`           | Available for Phase 8 stretch promotion |
| `distance`     | `~0.1.0`            | Transitive (via termicap/aclida_style); not used directly |
| `vaton`        | `~0.1.0`            | Transitive; not used directly |
| `termicap`     | `^1.0.0`            | Transitive (via aclida_style); not used directly — reflow is **capability-agnostic**, it doesn't downsample colours |

### Build-time

- `gnatprove` available as Alire crate; **not** invoked in Phase 3.
- `alr build` is the only sanctioned build driver. Direct `gprbuild` / `gnat` invocation is forbidden by project policy and by `libs/reflow/src/AGENTS.md` (the ada-conventions skill mandate).

### Reverse dependencies (downstream)

- `aclida_layout` (future) consumes `Wrap` and `Truncate` for `With_Width` / `With_Height` box content fitting.
- `aclida_cli`'s help renderer (post HELP-PIPELINE-REDESIGN) will optionally consume `Wrap` / `Fill` / `Indent` for description blocks. Not in scope here.

No circular dependencies.

---

## 7. Error Handling

The crate is library code: it MUST NOT raise exceptions across package boundaries (per `libs/reflow/src/AGENTS.md` and the ada-conventions skill).

| Failure mode | Strategy | Visible to caller as |
|---|---|---|
| Empty input to `Wrap` / `Fill` / `Truncate` | Return empty `String_Type` immediately (FUNC-REFLOW-017, 024, 034). | Empty `String_Type`. |
| Embedded newlines in `Wrap` input | Normalised to single space pre-tokenisation. Caller did not get paragraph awareness — they should have called `Fill`. | Single-line output as if input were one logical paragraph. |
| Malformed UTF-8 in input | `Umwi.Count` is called with `Reject_Illegal => False`; invalid sequences are width-counted by umwi's fallback policy (typically 1 column per byte). Output preserves original bytes verbatim. | `String_Type` with same malformed bytes echoed; visible width may be inaccurate. |
| Malformed ANSI sequence (stray `ESC`, unterminated CSI) | Stray `ESC` byte is dropped (matches `Aclida.Style.Strip_Ansi`, FUNC-REFLOW-044). An unterminated CSI absorbs bytes up to EOF as part of the opaque token; the resulting line may still emit those bytes but the active-style stack is unaffected. | Best-effort output; never raises. |
| Single word wider than `Width` budget with `Long_Word_Policy => Overflow` | Word placed alone on its line, line's visible width exceeds `Width` (documented per FUNC-REFLOW-015). | `String_Type` with one over-wide line. |
| Single word wider than `Width` budget with `Long_Word_Policy => Break_Anywhere` | **v1: treated as `Overflow`** (see §4.1 step 6 and §8 OQ-1). | Same as Overflow. |
| `Truncate` with `Ellipsis` wider than `Width` | Ellipsis truncated by cluster-walk to fit `Width` exactly (FUNC-REFLOW-032). | `String_Type` containing a truncated ellipsis only. |
| `Truncate` cut inside active SGR | Reset `ESC [ 0 m` appended after styled ellipsis (FUNC-REFLOW-031). | Properly-closed `String_Type`. |
| Tab at column 0 with `Tab_Width = 8` | Expands to 8 spaces (FUNC-REFLOW-061: `8 - (0 mod 8) = 8`). | 8-space prefix. |
| `Wrap_Options.Width = 0` | Forbidden by `Positive` subtype — Ada runtime raises `Constraint_Error` at the call site (not inside library code). | `Constraint_Error` at boundary. |
| Internal anystrings concat failure (theoretically impossible for bounded growth) | Body uses `pragma Assert` rather than propagating. | N/A — invariant. |

**Why no Result pattern?** All five public functions are total and produce well-defined `String_Type` outputs even for degenerate inputs. Adding a `Result_Type` instantiation would add noise without observable benefit. If a future requirement surfaces a per-call diagnostic need (e.g., "tell me whether wrapping had to break a word"), it will be added as a `Try_*` variant in a follow-up phase, mirroring `aclida_style.Try_Hyperlink`.

---

## 8. Risks and Open Questions

| ID | Question | Recommendation | Resolves in |
|---|---|---|---|
| OQ-1 | `Long_Word_Mode => Break_Anywhere` implementation gap (umwi previously lacked a cluster iterator). | **Resolved by umwi fork** (`/home/heziode/workspaces/umwi`, exposes `Next_Cluster`, `Clusters`, `Grapheme_Cluster`, `UTF8_Grapheme_Cluster`). Body now does true cluster-boundary breaking; `Truncate` does an O(N) cluster walk. | Resolved during reflow Phase B/C (see `.sisyphus/plans/reflow-umwi-update.md`). |
| OQ-2 | The reflow sdoc UIDs (FUNC-REFLOW-006, 011, 051) reference `Ambiguous_Wide` as if it were a field on `Umwi.Configuration`. The actual `Umwi.Configuration` record has `Context : (Narrow | Wide)`; `Ambiguous_Wide` is the local `Wrap_Options` knob, not an umwi field. | **Translate at the body boundary** (see §4.6): `Wrap_Options.Ambiguous_Wide` maps to `Umwi.Configuration.Context := (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow)`. This spec documents the mapping; the sdoc UIDs need a clarifying note — see §15 Phase 1 Sync. | Phase 2 human gate; sdoc edit in Phase 1 sync. |
| OQ-3 | Should `Truncate` honour `Wrap_Options.Ambiguous_Wide` or always use the umwi default (`Narrow`)? Current spec uses default. | **Keep default for v1.** `Truncate` takes only `(Text, Width, Ellipsis)` per FUNC-REFLOW-030..034 — adding `Options` would expand the signature beyond the sdoc-locked one. Callers needing wide-ambiguous truncation can pre-compute their cut point and pass a sliced `String_Type`. Revisit if user feedback justifies a 4-parameter form. | Phase 2 human gate. |
| OQ-4 | `Break_On_Hyphens => True` is the default per FUNC-REFLOW-009, but Python `textwrap`'s hyphen logic requires soft-hyphen tables and is non-trivial. | **Honour as no-op in v1**: when `True`, the tokeniser does not split words containing `-`. The flag is preserved in the API for forward compatibility (changing the default later would be a breaking change; setting it now matches the canonical spec and Python convention). Document as "reserved for future enhancement" in the `.ads`. | Phase 2 human gate. |
| OQ-5 | `Fill` is currently specified to use `Subsequent_Indent` for the first line of every paragraph after the first (Python convention). The sdoc (FUNC-REFLOW-022) says "applies to the first line" without disambiguating "first line of input" vs "first line of every paragraph". | **Confirm "first line of input only"** — matches Python, matches user expectation for help text where the second paragraph is logically a continuation. Calling out for explicit approval. | Phase 2 human gate. |
| OQ-6 | The `aclida_style` runtime dependency is pinned in `alire.toml` but the body in v1 does not actually call any `Aclida.Style` subprograms. | **Keep the pin** (canonical spec recommendation). Avoid the pin being mistakenly removed in a future cleanup — add a comment in `alire.toml` referencing this OQ and the canonical spec line 174. The dependency becomes load-bearing in v2 when shared ANSI classification helpers are extracted to a body-local helper of `aclida_style`. | Phase 2 human gate. |

---

## 9. Framework Survey

How each reference framework solves paragraph wrapping with terminal-aware width and ANSI preservation.

### 9.1 Python — `textwrap` (stdlib)

**File:** `Lib/textwrap.py` (CPython).
**Model:** A `TextWrapper` class carrying configuration (`width`, `initial_indent`, `subsequent_indent`, `expand_tabs`, `replace_whitespace`, `drop_whitespace`, `break_long_words`, `break_on_hyphens`, `tabsize`, `max_lines`, `placeholder`). Methods `wrap` (returns `list[str]`), `fill` (returns `str` with `\n` separators).
**Width model:** `len(str)` (UTF-16 code units in Python 3). **No Unicode column awareness** — CJK width is wrong unless callers wrap with their own `wcwidth` helper.
**ANSI:** Not supported. ANSI bytes count as visible characters; wrap points fall mid-escape.
**Paragraph awareness:** `wrap` is single-paragraph (newlines collapsed); `fill` is single-paragraph too — multi-paragraph callers split on `\n\n` themselves and re-join. **Our `Fill` is richer** (preserves blank-run count per FUNC-REFLOW-021).
**Long-word policy:** `break_long_words : bool`. True (default) → break at exactly `width`. False → overflow. **Our `Long_Word_Mode` is an enum** for forward compatibility (more policies possible).
**Hyphenation:** `break_on_hyphens=True` (default) splits compound words at `-` characters. **Implemented via a complex regex** (`wordsep_simple_re`/`wordsep_re`). v1 of `aclida_reflow` does NOT implement this (OQ-4).
**Lesson taken:** record-based options, default values, `wrap` / `fill` naming, `initial_indent`/`subsequent_indent` semantics.
**Lesson rejected:** width = code units; ANSI-unaware.

### 9.2 Rust — `textwrap` (mgeisler/textwrap)

**File:** `src/lib.rs`, `src/word_separators.rs`, `src/wrap_algorithms.rs`.
**Model:** `Options<'a>` builder struct; functions `wrap(text, options)` and `fill(text, options)`; pluggable `WordSeparator` trait and `WrapAlgorithm` enum (`FirstFit` vs `OptimalFit`).
**Width model:** `unicode-width` crate (compatible with `umwi`). Honours `ambiguous_wide` via crate feature flag.
**ANSI:** Optional via `terminal_size` + the separate `console`/`crossterm` integration. Mainline `textwrap` does NOT handle ANSI in wrap points — users pipe through `strip_ansi_escapes` first or use `console::strip_ansi_codes`. **Our `aclida_reflow` is ANSI-aware at the tokeniser level** (FUNC-REFLOW-040..046).
**Long-word policy:** `Options::break_words : bool`. Same binary choice as Python.
**Hyphenation:** `WordSplitter` trait with `HyphenSplitter`, `NoHyphenation`, and (optional) `hyphenation` crate for dictionary-based break opportunities.
**Lesson taken:** builder-record shape (`Wrap_Options`), separation of "word-finding" from "wrapping", Unicode width as a first-class input.
**Lesson rejected:** trait-object dispatch for `WordSeparator` / `WrapAlgorithm` — overkill for v1 and impossible without Ada generics or class-wide types.

### 9.3 Go — `muesli/reflow` (used by `lipgloss`)

**Files:** `wordwrap/wordwrap.go`, `wrap/wrap.go`, `ansi/buffer.go`, `ansi/writer.go`.
**Model:** Stream-oriented `io.Writer` wrappers. `wordwrap.NewWriter(width)` returns an `io.Writer` that re-emits its input wrapped. `ansi.Buffer` is a Bytes-backed buffer that **tracks active CSI/SGR codes** and re-emits them after line breaks — **exactly the model we adopt** in §4.5.
**Width model:** `rivo/uniseg` (grapheme cluster + East Asian width). Equivalent to `umwi`.
**ANSI:** First-class. The `ansi.Buffer` parses CSI minimally (start byte, params, final byte) just to detect SGR resets vs. SGR setters. Non-SGR CSI passes through opaque. **This is the canonical reference** for our active-style stack model.
**Paragraph awareness:** `wrap` is line-oriented (`\n` is a hard break, never a soft one). `muesli/reflow` does NOT have a `Fill` equivalent; Bubbletea callers compose `wrap` + their own paragraph splitter.
**Long-word policy:** Implicit `Break_Anywhere` at exactly `width` — Go's stream-writer model can't backtrack easily. **We diverge** by exposing `Overflow` as the default (matches Python intuition for help text).
**Lesson taken:** the active-style stack model (§4.5), the opaque-CSI-token approach, the per-line full-reset emission, the golden-test fixture shape (`\x1b[1;31m...\x1b[0m` round-trip).
**Lesson rejected:** stream-writer API. Ada users expect pure `function (Text, Options) return String_Type` shapes; an `io.Writer`-style design fights anystrings.

### 9.4 Go — `lipgloss` (high-level)

**Files:** `style.go`, `align.go`, `borders.go`.
**Model:** Lipgloss is a layout library on top of `muesli/reflow`. Its `Style.Render` calls `wordwrap.String(s, width)` internally when `Width(n)` is set on the style.
**Lesson taken:** the function-on-value API shape we already adopted in `aclida_style`. Reflow is consumed transparently.
**Lesson rejected:** none — layout-level concerns are out of scope for `aclida_reflow`.

### 9.5 Haskell — `prettyprinter`

**File:** `Prettyprinter/Internal.hs`, `Prettyprinter/Render/Terminal.hs`.
**Model:** Wadler/Leijen-style algebraic pretty-printer. `Doc ann` is a tree of `line` / `nest` / `group` / `flatAlt` constructors; a renderer reduces it to lines given an available width. The `ann` parameter carries terminal annotations (colour, attributes); `Prettyprinter.Render.Terminal` interprets them into ANSI.
**Width model:** Char counts (NOT Unicode-aware). Known limitation; users add their own width function via `layoutPretty` options.
**ANSI:** Annotations carry semantic styling (`color Red`, `bold`); the renderer emits SGR open/close around each annotated sub-tree. The renderer **stacks annotations** as it descends the document tree — conceptually identical to our active-style stack, but driven by tree structure rather than by parsing bytes.
**Paragraph awareness:** Implicit via document tree: `vsep` joins with line breaks, `vcat` for hard breaks. No "blank line preservation" concept — paragraphs are document nodes.
**Long-word policy:** Words never break (no analogue to `Break_Anywhere`). `group` may collapse the document to a single line if it fits.
**Lesson taken:** the conceptual model — "annotations form a stack, you re-emit the stack at line boundaries". This is what we do in §4.5, except we recover the stack by parsing existing ANSI bytes rather than building from annotations.
**Lesson rejected:** tree-based document model is too invasive for a wrap-existing-strings library. `aclida_reflow` operates on already-styled `String_Type` input.

### 9.6 Java — `picocli` `Ansi.Text`

**File:** `picocli/CommandLine.java` (~9000 lines, search for `class Text` and `class Ansi`).
**Model:** `Ansi.Text` is an immutable styled-segment list. `wrapText(text, width)` operates on segments, treating each segment's text as opaque and re-emitting style around break points. Width is `text.length()` — NOT Unicode-aware (a 2017-era design).
**ANSI:** First-class via `Ansi.Text`. Style boundaries align with segment boundaries; wrapping splits segments at character indices.
**Lesson taken:** opaque-segment model is similar to our `Word` / `Whitespace_Run` token model; "split segment at break, re-emit style" is the same idea.
**Lesson rejected:** segment splitting requires a richer object model than tokens. Our approach (parse ANSI, maintain a stack, emit raw byte spans) is leaner.

### 9.7 Cross-framework features NOT implemented in v1

| Feature | Where present | v1 status | Phase 8 reconsider |
|---|---|---|---|
| Hyphenation dictionaries | Rust `textwrap` (optional), Python (regex-based) | **No** (OQ-4) | Maybe |
| UAX #14 line-breaking | None of the surveyed libs implement full UAX #14 | **No** (canonical spec §6.5 defers) | Yes |
| BiDi reordering | None | **No** | No (out of scope for terminal CLI) |
| `max_lines` + `placeholder` (Python) | Python `textwrap` | **No** | Maybe (useful for help text) |
| `OptimalFit` (Knuth-Plass) | Rust `textwrap` | **No** (greedy only) | Maybe |

### 9.8 Summary

The `aclida_reflow` design takes its **API shape** from Python `textwrap` (record options, `wrap`/`fill`/`indent`/`dedent` set), its **width model** from Rust `textwrap` + `unicode-width` (umwi-equivalent), and its **ANSI model** from Go `muesli/reflow` (active-style stack, opaque-CSI tokens, per-line full-reset). This is a deliberately conservative synthesis: every choice has at least one battle-tested precedent.

---

## 10. Traceability

All 43 approved FUNC-REFLOW-* UIDs are covered. The 8 sdoc sub-areas map to the 5 public functions and their shared infrastructure as follows:

| UID | Area | Covered in §§ | Notes |
|---|---|---|---|
| FUNC-REFLOW-005 | options.Long_Word_Mode + Wrap_Options.Long_Word_Policy | §3.2, §4.1 step 6 | Enum literals `Overflow`, `Break_Anywhere` fixed by sdoc |
| FUNC-REFLOW-006 | options.Initial_Indent default | §3.2, §4.1 step 4 | Empty `String_Type` |
| FUNC-REFLOW-007 | options.Subsequent_Indent default | §3.2, §4.1 step 4 | Empty `String_Type` |
| FUNC-REFLOW-008 | options.Tab_Width default = 8 | §3.2, §4.7 | `Positive` subtype |
| FUNC-REFLOW-009 | options.Break_On_Hyphens default = True | §3.2, §8 OQ-4 | v1 no-op |
| FUNC-REFLOW-010 | wrap.embedded-newline normalisation | §4.1 step 2 | CRLF/LF → single space |
| FUNC-REFLOW-011 | wrap.indents | §4.1 step 4, §4.6 | Visible-width-aware budget |
| FUNC-REFLOW-012 | wrap.first-line uses Initial_Indent | §4.1 step 4 | |
| FUNC-REFLOW-013 | wrap.line separator | §4.1 step 7 | `U+000A`, no trailing newline |
| FUNC-REFLOW-014 | wrap.greedy fit | §4.1 step 5, step 6 | |
| FUNC-REFLOW-015 | wrap.long-word policy | §4.1 step 6 | `Break_Anywhere` falls back to `Overflow` in v1 (OQ-1) |
| FUNC-REFLOW-016 | wrap.empty Wrap_Options.Width validation | §3.3, §7 | `Positive` subtype check at boundary |
| FUNC-REFLOW-017 | wrap.empty input | §4.1 step 1, §7 | Empty in → empty out |
| FUNC-REFLOW-020 | fill.per-paragraph Wrap | §4.2 step 2 | |
| FUNC-REFLOW-021 | fill.preserves blank-run count | §4.2 step 1 | Exact run count preserved |
| FUNC-REFLOW-022 | fill.Initial_Indent scope | §4.2 step 3, §8 OQ-5 | First paragraph's first line only |
| FUNC-REFLOW-023 | fill.embedded newlines within paragraph | §4.1 step 2 (inherited via §4.2) | |
| FUNC-REFLOW-024 | fill.empty input | §4.2 step 4 | |
| FUNC-REFLOW-025 | indent.prefix every line | §4.3 (Indent) | |
| FUNC-REFLOW-026 | dedent.common prefix | §4.3 (Dedent) | |
| FUNC-REFLOW-027 | dedent.ignore empty lines | §4.3 (Dedent) | |
| FUNC-REFLOW-028 | dedent.no common prefix | §4.3 (Dedent) | Input unchanged |
| FUNC-REFLOW-029 | indent/dedent ignore ANSI | §4.3 | Pass-through bytes |
| FUNC-REFLOW-030 | truncate.basic semantics | §4.4 step 1 | `W <= Width` ⇒ unchanged |
| FUNC-REFLOW-031 | truncate.styled ellipsis + reset | §4.4 step 4 | Cut-inside-style emits `ESC[0m` |
| FUNC-REFLOW-032 | truncate.ellipsis wider than Width | §4.4 step 2 | Truncate ellipsis itself |
| FUNC-REFLOW-033 | truncate.default ellipsis | §4.4 step 5 | `U+2026` |
| FUNC-REFLOW-034 | truncate.empty input | §4.4 step 6 | |
| FUNC-REFLOW-040 | ansi.tokeniser CSI/Fe | §4.5 (Token model) | Opaque |
| FUNC-REFLOW-041 | ansi.Preserve_Ansi default = True | §3.2, §4.1 step 5 | |
| FUNC-REFLOW-042 | ansi.line break inside style | §4.1 step 5, §4.5 | `ESC[0m` at EOL |
| FUNC-REFLOW-043 | ansi.replay at line start | §4.1 step 5, §4.5 | After indent, before content |
| FUNC-REFLOW-044 | ansi.stray ESC dropped | §4.5, §7 | Matches `aclida_style.Strip_Ansi` |
| FUNC-REFLOW-045 | ansi.active-style stack | §4.5 | Bounded vector |
| FUNC-REFLOW-046 | ansi.SGR `0` detection | §4.5 | Any SGR with `0` param clears stack |
| FUNC-REFLOW-050 | width.Umwi.Count | §4.6 | Sole measurement expression |
| FUNC-REFLOW-051 | width.Ambiguous_Wide default = False | §3.2, §4.6, §8 OQ-2 | Maps to `Umwi.Context => Narrow` |
| FUNC-REFLOW-052 | width.Context translation | §4.6, §8 OQ-2 | Documented mapping |
| FUNC-REFLOW-053 | width.indent participates in budget | §4.6 | Measured per line |
| FUNC-REFLOW-054 | width.ANSI = 0 columns | §4.6 | Enforced at tokeniser |
| FUNC-REFLOW-060 | tabs.expand at tokenisation | §4.7 | |
| FUNC-REFLOW-061 | tabs.alignment formula | §4.7 step 2 | `Tab_Width - (col mod Tab_Width)` |
| FUNC-REFLOW-062 | tabs.no `U+0009` in output | §4.7 step 4 | |

**Coverage:** 43 / 43 UIDs.

---

## 11. Testing Strategy

Phase 3 ships an AUnit suite under `libs/reflow/tests/` mirroring `libs/style/tests/`. The following categories are required for sign-off; specific fixture sizes are Phase 3 decisions.

1. **Golden round-trip** (FUNC-REFLOW-040..046): the canonical-spec §6.4 fixture (`Hello \x1b[31;1mWorld\x1b[0m of Reflow` wrapped to `Width => 10`) — exact byte match against the expected three-line output. **Required**.
2. **Empty input** (FUNC-REFLOW-017, 024, 034): one assertion per public function. Empty in → empty out.
3. **CRLF/LF normalisation** (FUNC-REFLOW-010, 023): inputs containing `\r\n`, `\n`, `\r` standalone, mixed.
4. **Indent/dedent idempotence** (§4.3): `Dedent (Dedent (T)) = Dedent (T)`; `Indent (T, "")` = `T`.
5. **Width fixtures** (FUNC-REFLOW-050, 051): each line of `Wrap (text, opts)` satisfies `Visible_Width (line, opts.Ambiguous_Wide) <= opts.Width` except for `Overflow` lines.
6. **CJK fixtures** (FUNC-REFLOW-050): full-width Han / Hangul / Kana paragraphs wrapped to even and odd widths.
7. **Ambiguous-Wide** (FUNC-REFLOW-051): inputs containing U+00A1, U+00A4 etc. measured with both `Ambiguous_Wide => False` and `True`; wrap output differs accordingly.
8. **Tab expansion** (FUNC-REFLOW-060, 061): tabs at columns 0, 3, 7, 8; `Tab_Width` = 4 and 8.
9. **ANSI integrity cross-check**: pipe `Wrap` output through `Aclida.Style.Strip_Ansi` and assert that the stripped text equals the result of `Wrap` applied to the stripped input (modulo whitespace normalisation). This is **test-only** and is the sole place `aclida_reflow` tests link against `aclida_style`.
10. **Long-word overflow** (FUNC-REFLOW-015): input containing a 20-character word with `Width => 10` and both `Long_Word_Policy` values produce identical output in v1 (per OQ-1).
11. **Truncate styled-cut** (FUNC-REFLOW-031): input `"\x1b[31mABCDEFGHIJ\x1b[0m"` truncated to `Width => 5` with default ellipsis produces `"\x1b[31mABCD…\x1b[0m"`.

Property tests (QuickCheck-style; Phase 8 candidate):

- `Strip_Ansi (Wrap (T, O)) = Wrap (Strip_Ansi (T), O)` (modulo whitespace normalisation in `Wrap`'s pre-pass).
- `Visible_Width (line, O.Ambiguous_Wide) <= O.Width` for every line of `Wrap (T, O)` unless an `Overflow` line is involved.
- `Indent (T, P)` lines `=` `T` lines each prefixed with `P` (or empty if `T`'s line was empty).

---

## 12. Performance Considerations

Help text and CLI output are small inputs (typically < 4 KiB). The crate is **not** optimised for log-scale streams. Specific notes:

- `Truncate` runs an O(N) single cluster pass via `Umwi.Next_Cluster` (umwi fork added this in 2026-06). Previously documented as a Phase 8 candidate — now resolved in v1.
- `Wrap` is O(N) in input bytes for the tokeniser pass and O(L × token-count) for the greedy fit, where L is the line count.
- The active-style stack is bounded by the source token count; no unbounded growth.
- Output is built through `anystrings.Concat`/`Append_Character`; the underlying representation amortises growth. **No `Unbounded_String` is used in this crate.**
- No allocation happens at "non-style" wrap points beyond what `anystrings` does internally for the output accumulator.

If profiling later reveals hot paths in CLI startup, the candidate optimisations are: (a) replace incremental `Umwi.Count` in `Truncate` with a cluster iterator once available, (b) cache `Visible_Width` of `Initial_Indent` / `Subsequent_Indent` per call (currently re-measured per line — trivial fix in Phase 3).

---

## 13. Open Test Fixtures (Phase 3 follow-up)

These fixtures must exist by end of Phase 3 but their content is determined during implementation, not now:

1. **The `aclida_terminal_libs_spec.md` §6.4 golden test** — fixture content is already canonical.
2. **A CJK + ANSI mixed fixture** — combines FUNC-REFLOW-046 (active-style replay) with FUNC-REFLOW-050 (umwi-driven width).
3. **A "wide ambiguous toggles output" fixture** — same input wrapped twice with opposite `Ambiguous_Wide` values producing different line breaks.

---

## 14. Acceptance Criteria

Phase 2 sign-off requires:

1. All 43 FUNC-REFLOW-* UIDs covered (see §10).
2. The `Wrap_Options` record matches FUNC-REFLOW-005..009 field names and defaults exactly (§3.2).
3. The five public functions match canonical-spec §6.2 signatures (§4.1..§4.4).
4. The 6 open questions in §8 are resolved by human review (OQ-1..OQ-6).
5. The Phase 1 Sync edits in §15 are accepted (or rejected with rationale).
6. Dependency declaration matches the existing `alire.toml` (§6); no new crates added.

Phase 3 will then proceed to write `libs/reflow/src/aclida-reflow.ads` (spec first), the body, the AUnit test suite, and one example app per `libs/reflow/examples/` convention.

---

## 15. Phase 1 Sync (sdoc edits required)

Two sdoc files need clarifying edits to match the umwi reality verified during Phase 2 design. These are **non-substantive clarifications**, not requirement changes — the user-facing semantics are unchanged.

### 15.1 `docs/requirements/02-functional/reflow/width.sdoc` — FUNC-REFLOW-051

The current text references "Ambiguous_Wide" as if it were an attribute on `Umwi.Configuration`. Recommended clarification:

> **`Wrap_Options.Ambiguous_Wide : Boolean` defaults to `False`.** At every measurement site, the implementation translates this flag to `Umwi.Configuration.Context := (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow)`. The umwi configuration record does not expose an `Ambiguous_Wide` field directly; the translation is the canonical mapping for East-Asian-Width-Ambiguous handling.

Same clarification applies to FUNC-REFLOW-006 and FUNC-REFLOW-011 where they cross-reference the field.

### 15.2 `docs/requirements/02-functional/reflow/options.sdoc` — FUNC-REFLOW-005 — OBSOLETE

**Obsolete since 2026-06-04.** The umwi fork now exposes a public cluster iterator, so `Break_Anywhere` is implemented at full fidelity (no v1 fallback). No sdoc edit required.

### 15.3 No sdoc edits required for FUNC-REFLOW-022

OQ-5's question (whether `Initial_Indent` applies to "first line of input" vs "first line of every paragraph") is answered by §4.2 step 3 in this spec. The sdoc text already says "the first line" which is most-naturally read as "the first line of the input as a whole" — confirming this reading via §4.2 is sufficient; no sdoc edit needed.

---

## Appendix A: Proposed roadmap update

After Phase 2 approval, the `existing/frameworks-analysis/roadmap.json` entry for TEXT-REFLOW should add a `doc_refs` pointer:

```
"doc_refs": [
  "docs/tech-specs/text-reflow.md:1:end",
  "existing/frameworks-analysis/aclida_terminal_libs_spec.md:523:631"
]
```

Use `tools/roadmap.ts update TEXT-REFLOW --add-doc-ref "docs/tech-specs/text-reflow.md"` (see `AGENTS.md` "Workflow Tooling").
