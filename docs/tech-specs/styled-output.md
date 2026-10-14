# Technical Specification: Styled Output (`aclida_style`)

**Roadmap ID:** STYLED-OUTPUT
**Requirements:**
FUNC-STYLE-005, FUNC-STYLE-006, FUNC-STYLE-007,
FUNC-STYLE-010, FUNC-STYLE-011, FUNC-STYLE-012, FUNC-STYLE-013, FUNC-STYLE-015, FUNC-STYLE-016,
FUNC-STYLE-020, FUNC-STYLE-021, FUNC-STYLE-022, FUNC-STYLE-023, FUNC-STYLE-024, FUNC-STYLE-025, FUNC-STYLE-026, FUNC-STYLE-027, FUNC-STYLE-028,
FUNC-STYLE-030, FUNC-STYLE-031, FUNC-STYLE-032, FUNC-STYLE-033, FUNC-STYLE-034, FUNC-STYLE-035, FUNC-STYLE-036,
*proposed:* FUNC-STYLE-037 (see appendix),
FUNC-STYLE-040, FUNC-STYLE-041, FUNC-STYLE-042, FUNC-STYLE-043, FUNC-STYLE-044, FUNC-STYLE-045, FUNC-STYLE-046,
FUNC-STYLE-050, FUNC-STYLE-051, FUNC-STYLE-052
**Date:** 2026-05-11
**Status:** Implemented (roadmap STYLED-OUTPUT done)

## Revision History

| Date       | Status                | Notes |
|------------|-----------------------|-------|
| 2026-05-11 | Draft                 | Initial design produced from Phase 1 sdoc + canonical spec §5. |
| 2026-05-11 | **Approved**          | Phase 2 human gate cleared. Five resolved decisions folded in (OQ-1..OQ-5). New Phase 1 Sync appendix lists the sdoc edits required to keep traceability aligned with the resolutions. |

**Phase 2 resolutions folded into this revision:**

- **OQ-1 (resolved — drop):** Each color setter has exactly two overloads — `(RGB)` and `(Color_Index_256)`. `Color_Index_16` flows through the `Color_Index_256` overload via Ada subtype compatibility. Reflected in §3.3, §4.1, §10.
- **OQ-2 (resolved — accept both):** `Hex` accepts both `#RRGGBB` (6-digit) and `#RGB` (3-digit short form, each digit duplicated: `#f80` → `#ff8800`). Both forms are case-insensitive. Reflected in §3.4, §4.6, §7.
- **OQ-3 (resolved — minimal):** OSC 8 URL validation rejects only (a) ASCII control bytes `0x00..0x1F` and `0x7F`, plus (b) the byte sequence `0x1B 0x5C` (`ESC \`, the only ST form `aclida_style` itself emits). No scheme requirement, no length cap, BEL `0x07` is covered by clause (a). Reflected in §4.4, §7.
- **OQ-4 (resolved — add now):** Diagnostic `Try_Hyperlink` returning a `Hyperlink_Result` (Result-pattern over `String_Type`) is added alongside the total `Hyperlink`. Both share the same validation routine. The total `Hyperlink` continues to silently degrade per `Fallback_Policy`. Reflected in §3.4, §4.4, §7.
- **OQ-5 (resolved — defer):** SPARK promotion of `Stripping` (Silver/Gold) and `Hex` (Silver) is deferred to Phase 8. Phase 3 ships them with `SPARK_Mode => Off` and explicit promotion candidate markers in the body headers. Reflected in §5.

---

## 1. Overview

`aclida_style` is the styled-output companion crate of the Aclida ecosystem. It turns immutable style values plus a terminal-capability snapshot into ANSI-decorated `String_Type` text suitable for direct emission to a terminal stream. The crate is consumed primarily by `aclida_cli` (help rendering, error coloring) and by user code that wants a Lip-Gloss-flavoured styling API on top of Ada/SPARK.

The crate has three concentric responsibilities:

1. **Style values.** An immutable `Style_Type` builder that records foreground/background colors (using termicap's color types — no local color model), text attributes (bold, italic, …), and presence flags for inheritance via `Merge`.
2. **Capability-aware rendering.** A `Render` function that consults a `Termicap.Capabilities.Terminal_Capabilities` snapshot, calls `Termicap.Downsampling.Downsample` for any color stored as `RGB` / `Color_Index_256`, and emits a single combined SGR sequence wrapping the input text with a trailing full-reset. When the capability snapshot reports `Termicap.Color.None`, no SGR is emitted (text passes through unchanged).
3. **ANSI-aware measurement.** A `Strip_Ansi` parser tolerant of CSI, OSC, DCS/SOS/PM/APC, and stray-`ESC` sequences, plus a `Visible_Width` function that delegates to `Umwi.Count` on the stripped UTF-8 form.

Crucially, the crate **consumes** termicap's downsampling, hyperlink, and color types rather than redefining them. There is no local `Color_Kind`, no local `Color_Level`, and no parallel hyperlink-support enum. The override policy (`NO_COLOR`, `FORCE_COLOR`, `CLICOLOR`, `CLICOLOR_FORCE`) is handled entirely by termicap; `aclida_style` only reacts to the resulting `Terminal_Capabilities` record.

**In scope (this spec):**

- Style builder (`With_Foreground`, `With_Background`, `With_Attribute`, convenience `With_Bold`/`With_Italic`/`With_Underline`).
- `Merge` for parent/child style composition (child overrides on set fields, parent fills on unset).
- `Render` returning a `String_Type` containing a single combined SGR + text + reset.
- `Hyperlink` OSC 8 emission with `Plain_Text` / `Text_Then_URL` fallback policies and minimal URL validation.
- `Try_Hyperlink` diagnostic Result-pattern variant exposing URL-validation failure to the caller.
- `Strip_Ansi` and `Visible_Width` measurement utilities.
- Result-pattern hex parser (`Hex` → `Termicap.Downsampling.RGB`) accepting `#RRGGBB` and `#RGB`.

**Out of scope:**

- Layout, borders, alignment → `aclida_layout`.
- Paragraph wrapping → `aclida_reflow`.
- Capability detection itself, terminal identity, override parsing → `termicap`.
- Grapheme width tables → `umwi`.
- ASCII-only fallbacks for box-drawing characters (belongs to `aclida_layout`).

The design intentionally tracks the Lip-Gloss (Go) public surface — immutable builder, `Render(text)`, `Width` measurement — adapted to Ada's tagged-private idioms and the Result-pattern rule in `libs/style/src/AGENTS.md`.

---

## 2. Affected Packages

### Added (single unit, flat `libs/style/src/`)

> **Revision note (2026-05-11, Phase 3 gate):** The original design proposed
> a parent + four child packages (`Aclida.Style.ANSI`, `.Stripping`, `.Hex`,
> `.URL_Validation`). User review at the Phase 3 gate rejected that split as
> an anti-pattern, because all child packages would have consisted entirely
> of re-exports (`renames`) of declarations on the parent. The crate is now
> a **single flat package** `Aclida.Style`. Internal helpers (the ANSI
> emission routines, the Strip_Ansi parser, the URL validation routine, the
> Hex parser) move into the package **body** in Phase 6 — they remain
> implementation detail, not public API.

| Unit (file) | Purpose |
|---|---|
| `Aclida.Style` (`aclida-style.ads`) | **Sole public package of the crate.** Declares `Attribute`, `Attribute_Array`, `Style_Type` (tagged private), `Default_Style` constant, `New_Style` constructor, all `With_*` builder/`Merge` operations, `Render`, `Hyperlink`/`Try_Hyperlink` with `Hyperlink_Fallback` + `Hyperlink_Error_Record` + `Hyperlink_Results` instantiation, `Strip_Ansi`, `Visible_Width`, `Hex` with `Hex_Results` instantiation, and the 16 named-color helpers. SPARK_Mode = Off in Phase 3; promotion deferred to Phase 8 per §5. |

### Kept (unchanged in this phase)

| Unit | Notes |
|---|---|
| `aclida-style.gpr`, `alire.toml` | Already pin termicap `^1.0.0`, umwi `~0.1.0`, anystrings, functional, sparklib, distance, vaton. No changes required. |
| `libs/style/src/AGENTS.md` | Conventions stay authoritative; this spec complies with them (flat src/, spec-first, Result pattern). |

### Not added (explicit non-decisions)

- No `Aclida.Style.Color` package. The crate has no local color model (FUNC-STYLE-007). All color values flow in as `Termicap.Downsampling.RGB` or `Color_Index_256` (with `Color_Index_16` as a subtype of the latter).
- No `Aclida.Style.Capabilities` package. The capability record `Termicap.Capabilities.Terminal_Capabilities` is passed in by callers; the crate does not call `Termicap.Capabilities.Get` itself (keeps `Render` referentially transparent and testable).
- **No child packages of any kind.** The crate is small enough (~12 public subprograms, ~7 public types) that splitting it adds friction without payoff. Lip-Gloss (the canonical Go reference) is also a single flat package.

### Dependency direction

```mermaid
flowchart TD
    Cli["aclida_cli (consumer)"] --> Style["aclida_style"]
    Style --> Termicap["termicap (Capabilities, Downsampling, Color, Hyperlinks)"]
    Style --> Umwi["umwi (Count, Configuration)"]
    Style --> Any["anystrings (String_Type)"]
    Style --> Common["aclida_common (Results)"]
```

As built, `aclida_style` compiles `libs/common/src` as its own sources
instead of depending on the `aclida_common` crate.

`aclida_style` MUST NOT depend on `aclida_cli`, `aclida_layout`, or `aclida_reflow`.

---

## 3. Type Design

### 3.1 Public types

| Type | Visibility | Definition (informal) | Requirement |
|---|---|---|---|
| `Attribute` | public enum | `(Bold, Dim, Italic, Underline, Blink, Reverse_Video, Strikethrough)` | FUNC-STYLE-010 |
| `Attribute_Array` | public | `array (Attribute) of Boolean with Pack` | FUNC-STYLE-010 |
| `Style_Type` | tagged private | record carrying fg/bg colors, attribute set, presence flags | FUNC-STYLE-010, FUNC-STYLE-011 |
| `Hyperlink_Fallback` | public enum | `(Plain_Text, Text_Then_URL)` | FUNC-STYLE-030 |
| `Hex_Result` | public (subtype) | `Aclida.Results.Result_Type` over `RGB` / `String_Error` | FUNC-STYLE-005 |
| `Hyperlink_Error` | public enum | `(Url_Contains_Control_Char, Url_Contains_ST_Sequence)` | proposed FUNC-STYLE-037 (see appendix) |
| `Hyperlink_Result` | public (subtype) | `Aclida.Results.Result_Type` over `String_Type` / `Hyperlink_Error_Record` | proposed FUNC-STYLE-037 |

### 3.2 Private record layout

```ada
type Style_Type is tagged record
   Foreground_Color : Termicap.Downsampling.Downsampled_Color :=
                        (Level => Termicap.Color.None);
   Background_Color : Termicap.Downsampling.Downsampled_Color :=
                        (Level => Termicap.Color.None);
   Attributes       : Attribute_Array := (others => False);
   Has_Foreground   : Boolean := False;
   Has_Background   : Boolean := False;
end record;
```

**Rationale for separate `Has_Foreground` / `Has_Background` flags despite a `None` level being available:**

- `Level => None` already means "no color", but `Merge` (FUNC-STYLE-016) needs to distinguish *"child explicitly cleared the color"* from *"child has no opinion"*. The presence flag captures intent: `Has_Foreground = False` ⇒ inherit from parent; `Has_Foreground = True ∧ Foreground_Color.Level = None` ⇒ explicit reset (forwards-compatible if a future `With_Foreground_None` setter is added).
- Without the flag, every "child without color preference" would silently override the parent.

This matches the explicit private-representation mandate of FUNC-STYLE-010.

### 3.3 Color value boundary (OQ-1 resolution)

Color inputs to the builder are termicap value types exclusively:

- `Termicap.Downsampling.RGB`             — record `{ Red, Green, Blue : Component }`.
- `Termicap.Downsampling.Color_Index_256` — `0 .. 255`.
- `Termicap.Downsampling.Color_Index_16`  — `subtype Color_Index_16 is Color_Index_256 range 0 .. 15`.

Because `Color_Index_16` is an Ada *subtype* of `Color_Index_256` (not a derived type), Ada overload resolution does not distinguish two function overloads that differ only by subtype on the same base type. **Per OQ-1 (resolved 2026-05-11):** each color setter has **exactly two overloads** — `(Style_Type, RGB)` and `(Style_Type, Color_Index_256)`. There is no `Color_Index_16` overload. Callers passing a `Color_Index_16` value (e.g., the named constructors of FUNC-STYLE-006) bind to the `Color_Index_256` overload automatically; the subtype constraint `0 .. 15` is preserved at the call site, and `Render` honours it by detecting `Index_256 in 0 .. 15` and emitting a `30..37 / 90..97 / 40..47 / 100..107` SGR per FUNC-STYLE-022 (no silent upgrade).

The builder stores all inputs **as `Downsampled_Color` values without performing any downsampling at insertion time**:

- `RGB` inputs are stored with `Level => Termicap.Color.True_Color`.
- `Color_Index_256` inputs are stored with `Level => Termicap.Color.Extended_256`. Inputs that happen to fall in `0 .. 15` (the `Color_Index_16` range) are detected at render time and emitted as `Basic_16` SGR forms per FUNC-STYLE-022.

Actual capability-driven downsampling happens inside `Render` per FUNC-STYLE-021 / FUNC-STYLE-028. This keeps the `Style_Type` value independent of any specific terminal, so the same `Style_Type` can be rendered on multiple streams with different capabilities.

### 3.4 Result types

#### 3.4.1 `Hex_Result` (FUNC-STYLE-005)

```ada
package Hex_Results is new Aclida.Results
  (Ok_Type    => Termicap.Downsampling.RGB,
   Error_Type => Aclida.Errors.String_Error);

subtype Hex_Result is Hex_Results.Result_Type;
```

Errors carry a human-readable message: `"missing # prefix"`, `"length must be 4 or 7 characters"`, `"invalid hex digit at position N"`. No exceptions cross the package boundary.

#### 3.4.2 `Hyperlink_Result` (proposed FUNC-STYLE-037 — see appendix)

```ada
type Hyperlink_Error_Kind is
  (Url_Contains_Control_Char,   --  C0/C1/DEL byte detected (OQ-3 clause a)
   Url_Contains_ST_Sequence);   --  Embedded ESC \ detected   (OQ-3 clause b)

type Hyperlink_Error_Record is record
   Kind            : Hyperlink_Error_Kind;
   Offending_Index : Natural;   --  1-based byte index in Url_Text, or 0 when N/A
end record;

package Hyperlink_Results is new Aclida.Results
  (Ok_Type    => String_Types.String_Type,
   Error_Type => Hyperlink_Error_Record);

subtype Hyperlink_Result is Hyperlink_Results.Result_Type;
```

Used **only** by `Try_Hyperlink`. The total `Hyperlink` function continues to return a bare `String_Type` per FUNC-STYLE-031.

---

## 4. Interface Design

The public spec mirrors canonical `aclida_terminal_libs_spec.md` §5.2 with the §3.3 overload adjustment and the additions for `Try_Hyperlink` and the dual-form `Hex`. Pseudocode (final signatures determined in Phase 3 `.ads` writing):

### 4.1 Builder (OQ-1 reflected)

```
Default_Style : constant Style_Type;   --  FUNC-STYLE-011

function With_Foreground
   (Style_Value : Style_Type;
    Color_Value : Termicap.Downsampling.RGB) return Style_Type;

function With_Foreground
   (Style_Value : Style_Type;
    Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type;
--  No Color_Index_16 overload (OQ-1). Callers pass Color_Index_16 values
--  here directly; the subtype constraint is preserved.

function With_Background  -- two overloads, symmetric to fg
   (...);

function With_Attribute
   (Style_Value     : Style_Type;
    Attribute_Value : Attribute) return Style_Type;

function With_Bold      (Style_Value : Style_Type) return Style_Type;
function With_Italic    (Style_Value : Style_Type) return Style_Type;
function With_Underline (Style_Value : Style_Type) return Style_Type;
```

All builders are pure functions returning fresh `Style_Type` values. The receiver is `in` (Ada-conventions skill: avoid `in out` for value-returning builders). Immutability matches FUNC-STYLE-012, FUNC-STYLE-013, FUNC-STYLE-015.

### 4.2 Composition

```
function Merge (Parent_Style, Child_Style : Style_Type) return Style_Type;
```

Semantics (FUNC-STYLE-016):

- `Has_Foreground := Parent.Has_Foreground or else Child.Has_Foreground`
- `Foreground_Color := (if Child.Has_Foreground then Child.Foreground_Color else Parent.Foreground_Color)`
- Same for background.
- `Attributes (A) := Parent.Attributes (A) or else Child.Attributes (A)` — additive, never subtractive.

### 4.3 Render

```
function Render
   (Style_Value  : Style_Type;
    Text         : String_Type;
    Capabilities : Termicap.Capabilities.Terminal_Capabilities) return String_Type;
```

Algorithm (FUNC-STYLE-020 .. FUNC-STYLE-028):

1. If `Capabilities.Color = Termicap.Color.None` and the style has no attributes → return `Text` unchanged (FUNC-STYLE-026).
2. For each set color, decide the emission level:
   - If the stored color is `Color_Index_256` with `Index_256 in 0 .. 15` (i.e., a `Color_Index_16` value), keep it at `Basic_16` whenever `Capabilities.Color /= None` — FUNC-STYLE-022.
   - Otherwise call `Termicap.Downsampling.Downsample (Source, Target => Capabilities.Color)` — FUNC-STYLE-028.
   Inspect the resulting discriminant `Level`:
   - `True_Color`   → `38;2;R;G;B` / `48;2;R;G;B`
   - `Extended_256` → `38;5;N`     / `48;5;N`
   - `Basic_16`     → `30..37, 90..97` / `40..47, 100..107`
   - `None`         → omit color SGR for that channel
3. Build a single combined SGR open sequence `ESC [ p1 ; p2 ; … m` with attribute codes (`1, 2, 3, 4, 5, 7, 9`) and color codes in stable order (attributes first, then fg, then bg). One sequence per render, not per attribute (FUNC-STYLE-024).
4. Concatenate `SGR_Open & Text & SGR_Reset`, where `SGR_Reset = ESC [ 0 m` (always full reset; never per-attribute close codes — FUNC-STYLE-025).
5. Return as `String_Type` built through anystrings, never `Ada.Strings.Unbounded` directly.

Render is a pure function with respect to the capability snapshot; the same `(Style, Text, Capabilities)` triple always yields the same bytes. The strip-round-trip invariant `Strip_Ansi (Render (S, T, Caps)) = T` is asserted by FUNC-STYLE-027 and falls out of construction.

### 4.4 Hyperlinks (OQ-3, OQ-4 reflected)

#### 4.4.1 Total form

```
function Hyperlink
   (Url_Text        : String_Type;
    Label_Text      : String_Type;
    Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
    Fallback_Policy : Hyperlink_Fallback := Plain_Text) return String_Type;
```

Behaviour (FUNC-STYLE-030 .. FUNC-STYLE-036):

1. Branch on `Capabilities.Hyperlinks.Support` (FUNC-STYLE-032):
   - `Supported` | `Likely_Supported` → continue to step 2.
   - `Unknown` → conservative; treat as `Unsupported`; jump to step 4.
   - `Unsupported` → jump to step 4.
2. Run **shared URL validation** on `Url_Text` (see §4.4.3). On failure, jump to step 4.
3. Emit `OSC 8 ; ; URL ESC \  Label  OSC 8 ; ; ESC \` per FUNC-STYLE-033 (always `ESC \` form unless `Capabilities.Hyperlinks` indicates a BEL-only terminal). Return the assembled `String_Type`.
4. Apply `Fallback_Policy`:
   - `Plain_Text` → return `Label_Text` unchanged (FUNC-STYLE-034).
   - `Text_Then_URL` → return `Label_Text & " (" & Url_Text & ")"` (FUNC-STYLE-035).

The total form **never** raises and **never** returns `Result`. Validation failures degrade silently per FUNC-STYLE-036, matching FUNC-STYLE-031.

#### 4.4.2 Diagnostic form (proposed FUNC-STYLE-037)

```
function Try_Hyperlink
   (Url_Text        : String_Type;
    Label_Text      : String_Type;
    Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
    Fallback_Policy : Hyperlink_Fallback := Plain_Text) return Hyperlink_Result;
```

Behaviour:

- **Identical happy path** to `Hyperlink`: when emission succeeds (or when fallback is taken because `Support ∈ {Unknown, Unsupported}` rather than because of validation failure), returns `Hyperlink_Results.Ok (Output)` where `Output` is the same `String_Type` `Hyperlink` would have produced.
- When the URL validation routine of §4.4.3 rejects the URL, returns `Hyperlink_Results.Err (Hyperlink_Error_Record'(Kind => …, Offending_Index => …))`. The `String_Type` payload is *not* returned in this branch — callers that want the fallback string can call `Hyperlink` afterward.
- Both functions share the same private validation routine; behaviour parity is structural, not by convention.

This allows `aclida_cli` (or any caller) to log validation failures without losing the silent-degradation guarantee of the canonical `Hyperlink` API.

#### 4.4.3 Shared URL validation (OQ-3 resolution)

The validation routine consulted by both `Hyperlink` and `Try_Hyperlink` rejects `Url_Text` if and only if:

- **(a)** any UTF-8-decoded code point lies in `U+0000 .. U+001F` *or* equals `U+007F` (DEL). Note: this clause covers BEL (`U+0007`); we do not need a separate check for the BEL-form ST because we never emit BEL-ST ourselves (FUNC-STYLE-033) and the byte itself is already excluded by clause (a).
- **(b)** the underlying byte stream contains the two-byte sequence `0x1B 0x5C` (`ESC \`) — the canonical OSC ST that we ourselves emit.

Otherwise the URL is accepted. **No scheme requirement, no length cap.** This is intentionally narrower than the current FUNC-STYLE-036 statement (which mentions C1 control bytes `0x80..0x9F`); see appendix for the requested sdoc edit. The minimal ruleset matches what the OSC 8 wire format actually requires to remain unambiguous.

`Url_Text` is treated as UTF-8 at the `String_Type` boundary (project mandate). The validation walks code points for clause (a) and the underlying byte view for clause (b); both passes are O(N) over the URL length and require no allocation.

### 4.5 Measurement utilities

```
function Strip_Ansi   (Input_Text : String_Type) return String_Type;

function Visible_Width
   (Input_Text   : String_Type;
    Width_Config : Umwi.Configuration := Umwi.Default) return Natural;
```

Contracts (FUNC-STYLE-050, FUNC-STYLE-051, FUNC-STYLE-052; see also FUNC-STYLE-027 for the Render-side invariant):

- `Strip_Ansi` is idempotent: `Strip_Ansi (Strip_Ansi (S)) = Strip_Ansi (S)`.
- `Visible_Width (S) = Umwi.Count (To_UTF8 (Strip_Ansi (S)), Conf => Width_Config).Width`.
- `Visible_Width (Render (Style, Text, Caps)) = Visible_Width (Text)` — holds by construction because `Render` only wraps `Text` with zero-visible-width SGR/reset, and `Strip_Ansi` removes both.

### 4.6 Hex helper (OQ-2 reflected)

```
function Hex (Hex_String : String_Type) return Hex_Result;
```

Accepted forms (case-insensitive throughout):

- **6-digit `#RRGGBB`** (length 7) — each pair `RR`, `GG`, `BB` is a hex byte forming the corresponding `RGB` component.
- **3-digit `#RGB`** (length 4) — each digit is duplicated to form the 6-digit form: `#RGB` → `#RRGGBB`. Examples: `#f80` → `#ff8800`, `#abc` → `#aabbcc`, `#000` → `#000000`.

Failure modes (returned as `Hex_Results.Err (Make_Error (msg))`):

- Missing `#` prefix.
- Length is neither 4 nor 7.
- Any character after `#` is not a hex digit `0-9 / a-f / A-F`.

No other inputs are accepted. There is no whitespace tolerance, no `0x` prefix variant, no alpha channel.

---

## 5. SPARK Strategy (OQ-5 reflected)

Roadmap entry sets `spark_level = none` for STYLED-OUTPUT. This spec is more granular and **defers SPARK promotion to Phase 8** per OQ-5:

| Module | Phase 3 SPARK_Mode | Phase 8 candidate | Rationale |
|---|---|---|---|
| `Aclida.Style` (spec) | `On` | — | Pure declarations; helps downstream provers see the interface. |
| `Aclida.Style` (body) | `Off` | No (orchestrator only) | `Render` performs dynamic string concatenation via anystrings and calls into `Termicap.Downsampling.Downsample`, whose Gold-level contracts cover the math but whose interaction with `String_Type` is not yet SPARK-friendly. |
| `Aclida.Style.ANSI` (body) | `Off` | Silver (Phase 8) | Pure arithmetic and string concatenation; provable once we wrap anystrings concat in a SPARK-friendly bounded buffer. |
| `Aclida.Style.Stripping` (body) | `Off` | **Silver / Gold (Phase 8)** | The CSI/OSC state machine is pure, total, and operates on a bounded input — natural candidate for `Loop_Invariant` proof of idempotence (FUNC-STYLE-050). **Explicit Phase 8 promotion target.** |
| `Aclida.Style.Hex` (body) | `Off` | **Silver (Phase 8)** | Pure parser, bounded loop, Result return. **Explicit Phase 8 promotion target.** |
| `Aclida.Style.URL_Validation` (body) | `Off` | Silver (Phase 8) | Pure, bounded, total — could prove the rejection postcondition. Bonus target if the campaign has time. |

**Phase 3 ships every body with `SPARK_Mode => Off`.** Phase 8 SPARK campaign target list:

1. `Aclida.Style.Stripping` — Silver minimum, Gold for idempotence.
2. `Aclida.Style.Hex` — Silver.
3. *(stretch)* `Aclida.Style.URL_Validation`, `Aclida.Style.ANSI` — Silver.

No package in this crate uses tasking, exceptions, or access types. All error paths return `Result` values or default to documented safe fallbacks. This matches the no-exceptions mandate of `libs/style/src/AGENTS.md` and the ada-conventions skill.

`pragma Pure` is **not** retained on `Aclida.Style` because `Render`'s dependence on `Termicap.Capabilities.Terminal_Capabilities` and on `Termicap.Downsampling` does not satisfy `Pure`. `pragma Preelaborate` is also unsuitable. Phase 3 will **remove** the `pragma Pure` from the current stub — this is a deliberate breaking change of the placeholder, not of any released API.

---

## 6. Dependencies

### Runtime (already pinned in `libs/style/alire.toml`)

| Crate | Version pin | Use |
|---|---|---|
| `anystrings` | local pin | `String_Type` instantiation (mandatory per project conventions) |
| `termicap`   | `^1.0.0`   | `Capabilities.Terminal_Capabilities`, `Color.Color_Level` (with `None`), `Downsampling.{RGB, Color_Index_16, Color_Index_256, Downsampled_Color, Downsample}`, `Hyperlinks.{Hyperlinks_Result, Hyperlinks_Support}` |
| `umwi`       | `~0.1.0`   | `Count`, `Configuration`, `UTF8_String` |
| `sparklib`   | (transitive) | Available for Phase 8 SPARK promotion. |
| `functional` | local pin  | Reserved; no current direct use |
| `distance`   | (transitive of termicap) | Not used directly |
| `vaton`      | (transitive of termicap) | Not used directly |

### Build-time

- `gnatprove` available as Alire crate; **not** invoked in Phase 3, kept for the Phase 8 SPARK campaign on `Stripping` and `Hex`.
- `alr` is the only sanctioned build driver (`alr build`, `alr printenv`). Direct `gprbuild` / `gnat` invocation is forbidden by project policy.

### Reverse dependencies (downstream)

- `aclida_cli`'s help renderer (post Help Pipeline Redesign) will optionally consume `Aclida.Style.Render` and `Aclida.Style.Visible_Width`. This is **Part 2 of HELP-PIPELINE-REDESIGN**, not in scope here. The `aclida_style` API must compile and pass tests without any aclida_cli call site.
- `aclida_layout`, `aclida_reflow`, `aclida_prompts`, `aclida_progress` (future) will consume `Render` and `Visible_Width`.

No circular dependencies.

---

## 7. Error Handling (OQ-2, OQ-3, OQ-4 reflected)

The crate is library code: it MUST NOT raise exceptions across package boundaries (per `libs/style/src/AGENTS.md` and the ada-conventions skill).

| Failure mode | Strategy | Visible to caller as |
|---|---|---|
| Invalid hex string passed to `Hex` (missing `#`, wrong length, non-hex digit) | Return `Hex_Results.Err`. | `Hex_Result` Err variant. |
| Hex string accepted in either `#RRGGBB` or `#RGB` form (OQ-2) | Short form expanded by digit-duplication before parsing. | `Hex_Results.Ok (RGB)`. |
| URL contains C0/DEL control byte (OQ-3 clause a) — `Hyperlink` call | Silently downgrade to fallback path (FUNC-STYLE-036). | `String_Type` per `Fallback_Policy`. |
| URL contains `ESC \` byte sequence (OQ-3 clause b) — `Hyperlink` call | Silently downgrade to fallback path. | `String_Type` per `Fallback_Policy`. |
| URL fails validation — `Try_Hyperlink` call (OQ-4) | Return `Hyperlink_Results.Err` with structured kind + 1-based byte offset. | `Hyperlink_Result` Err variant. |
| URL passes validation but `Capabilities.Hyperlinks.Support ∈ {Unknown, Unsupported}` — `Try_Hyperlink` call | Return `Hyperlink_Results.Ok (fallback_string)` (no error — capability constraint, not a URL fault). | `Hyperlink_Result` Ok variant. |
| `Capabilities.Color = None` while style has colors | Drop color SGR; emit attributes only (FUNC-STYLE-026 + FUNC-STYLE-023(d)). | `String_Type` without color sequences. |
| `Capabilities.Hyperlinks.Support` in `{Unknown, Unsupported}` — `Hyperlink` call | Fallback per policy. | `String_Type` per fallback rule. |
| Internal anystrings concat failure (theoretically impossible for bounded growth) | Body must `pragma Assert` rather than propagate. | N/A — invariant. |
| Malformed ANSI in `Strip_Ansi` input | Drop the stray `ESC` byte, resume scanning. | Best-effort stripped `String_Type` (FUNC-STYLE-050). |

**Why two hyperlink functions?** The total `Hyperlink` matches FUNC-STYLE-031's signature contract and the Lip-Gloss API shape — callers writing `Put_Line (Hyperlink (...))` get a guaranteed `String_Type` and never need to thread `Result` through every styled-text site. The diagnostic `Try_Hyperlink` (proposed FUNC-STYLE-037) lets observability-conscious callers (CLI debug logs, link checkers, `--verbose` modes) distinguish "URL was malformed" from "terminal doesn't support OSC 8". They share the same validation routine, so behaviour parity is structural.

---

## 8. Resolved Decisions (formerly Open Questions)

The following questions were raised during Phase 1 design and resolved by the Phase 2 human gate on **2026-05-11**:

| ID | Question | Resolution | Folded into |
|---|---|---|---|
| OQ-1 | Drop the `Color_Index_16` overload, or rename one of the overloads (e.g. `With_Foreground_16`)? | **Drop.** Two overloads only: `(RGB)` and `(Color_Index_256)`. Subtype handles `Color_Index_16` callers. | §3.3, §4.1, §10. Already aligned with FUNC-STYLE-012 / FUNC-STYLE-013 comments. |
| OQ-2 | `Hex` accepts `#RRGGBB` only, or also `#RGB` short form? | **Accept both.** `#RGB` expands by digit-duplication (`#f80` → `#ff8800`). | §3.4, §4.6, §7. Requires sdoc edit to FUNC-STYLE-005 — see appendix. |
| OQ-3 | Final URL validation rules (FUNC-STYLE-036)? | **Reject only:** (a) C0 controls `0x00..0x1F` and DEL `0x7F`; (b) embedded `ESC \` (`0x1B 0x5C`). No scheme, no length cap. BEL covered by clause (a). | §4.4.3, §7. Requires sdoc edit to FUNC-STYLE-036 — see appendix. |
| OQ-4 | Add `Try_Hyperlink` (Result variant) now or later? | **Now.** Total `Hyperlink` preserved unchanged (FUNC-STYLE-031); `Try_Hyperlink` added alongside it, sharing the validation routine. | §3.4, §4.4.2, §7. Requires new requirement UID — proposed FUNC-STYLE-037, see appendix. |
| OQ-5 | SPARK promotion timing for `Stripping` and `Hex`? | **Defer to Phase 8.** Phase 3 ships `SPARK_Mode => Off`. `Stripping` (Silver/Gold) and `Hex` (Silver) are explicit Phase 8 campaign targets. | §5. |

### Remaining risks (not requiring further resolution)

1. **SGR ordering stability.** Cross-checking against Lip-Gloss / Chalk / Rich byte-for-byte requires a stable parameter order. We commit to: `attributes (ascending Attribute'Pos) ; foreground ; background`. Any deviation breaks golden tests. Documented in §4.3 step 3.
2. **`pragma Pure` removal.** Documented in §5. No external impact (crate unpublished).
3. **UTF-8 round-trip in `Strip_Ansi`.** The parser must avoid splitting multi-byte UTF-8 mid-sequence. Decoding through `Wide_Wide_Character` is robust but expensive. Performance budget unset — flagged for benchmark in Phase 8.
4. **Hyperlink URL `String_Type` byte semantics.** Some `String_Type` instantiations may carry encodings other than UTF-8; the project-wide instance is UTF-8 (anystrings design). If a non-UTF-8 instance is ever introduced, OSC 8 emission must add an encoding gate.

---

## 9. Framework Survey

How other ecosystems solve the same problem, and what we inherit vs. depart from.

### 9.1 Survey of vendored references

The `existing/` directory contains shallow read-only clones of `clap`, `click`, `cobra`, `optparse-applicative`, `picocli`. None of these is primarily a styling crate, but several embed an ANSI-emission helper:

| Framework | Language | Styling support | Pattern |
|---|---|---|---|
| `clap` | Rust | Via separate crate `anstyle` / `clap_builder::output::Colorizer` | Builder of `Style` with `fg`, `bg`, attributes; emitted via `Display` adapter that consults `clap`'s color-choice enum (`auto`/`always`/`never`). |
| `click` | Python | `click.style(text, fg=, bg=, bold=, …)` | Free function returning a string; respects `CLICOLOR`/`CLICOLOR_FORCE` via `should_strip_ansi` on the stream. |
| `cobra` | Go | Indirect; relies on `fatih/color` or `lipgloss` (separate Bubble Tea ecosystem crate) | Cobra itself ships no styling; conventions defer to the host project. |
| `optparse-applicative` | Haskell | None native (plain text help via `ansi-wl-pprint`'s `Doc`) | Pretty-printer based; styling carried in `Doc` annotations, rendered with terminal-aware backend. |
| `picocli` | Java | `picocli.Help.Ansi` + `picocli.Help.Ansi.Style` | Markup mini-language inside help strings (`@|bold,fg(red) text|@`), parsed and emitted as ANSI when `Ansi.AUTO.enabled()` returns true. |

### 9.2 The Lip-Gloss (Go) reference

Lip-Gloss is the primary inspiration named in the project README. Its key shape:

- **Immutable `Style` struct.** Setters return a new `Style` — no in-place mutation.
- **`Render(string) string`** — single render call wraps the input with SGR + reset.
- **`Width(string) int`** — visible width ignoring ANSI; same as our `Visible_Width`.
- **`Hyperlink` is a separate helper.** Not part of the `Style` builder.
- **No formal capability detection.** Lip-Gloss delegates to `termenv` (the Go analog of `termicap`) for "current color profile" via package-global state.

We inherit immutability, the `Render(text)` signature, `Width` measurement, and the separation of hyperlinks from styles. We **depart** on:

- **No global capability state.** Caller passes `Terminal_Capabilities` explicitly. Makes `Render` referentially transparent (testable with synthetic capability records) and avoids the Go-ism of `lipgloss.SetColorProfile` mutating package globals.
- **No local color model.** Lip-Gloss defines its own `Color`, `ANSIColor`, `AdaptiveColor`, etc. We reuse termicap types verbatim (FUNC-STYLE-007).
- **Diagnostic `Try_Hyperlink`.** Lip-Gloss has no equivalent; URLs that contain control characters silently corrupt the terminal stream there. Our OQ-4 resolution adds a Result-pattern variant exclusively for Aclida.

### 9.3 Surprises and pitfalls observed

- **`chalk` (JavaScript), `Rich` (Python), and Lip-Gloss all emit per-attribute reset codes** in some code paths (e.g. `ESC [22m` to close bold). This is buggy in nested-style scenarios because reset codes can override outer style attributes unintentionally. Canonical spec §5.3 mandates **always full reset (`ESC [0m`)** — we follow this and avoid the bug entirely. (FUNC-STYLE-025 codifies this.)
- **Picocli's markup mini-language** (`@|…|@`) is tempting for help strings but pulls a runtime parser into every styled string. We deliberately avoid it; styles compose programmatically via `Merge`, not via embedded markup.
- **Click strips ANSI from non-TTY streams** by post-processing the rendered string. We rely on `termicap` having already resolved this in `Capabilities.Color`, so our `Render` simply branches on the level — no post-processing pass. This is cleaner but requires `termicap` to be authoritative; if a future caller wants "render with full color and let me strip later", they can call `Strip_Ansi (Render (…))`.
- **None of the surveyed frameworks combines `RGB` + `256` + `16` color inputs in a single builder.** They typically either (a) have one polymorphic `Color` constructor (Lip-Gloss `lipgloss.Color("#FF0000")`, parsing the string) or (b) separate functions per palette (`chalk.red()` vs `chalk.rgb(…)`). Our overload-on-color-input approach is Ada-idiomatic; OQ-1 confirms two overloads per setter is sufficient given Ada's subtype semantics.
- **`Strip_Ansi` correctness is harder than it looks.** Rich's stripper missed DCS/SOS/PM/APC for years (CVE-class bug for terminals that interpret them). Canonical spec §5.5 enumerates the full set we must handle. We invest in a thorough state machine in `Aclida.Style.Stripping` and flag it for SPARK promotion.
- **Lip-Gloss accepts both `#RRGGBB` and `#RGB`.** `termenv` only accepts the 6-digit form. Our OQ-2 follows Lip-Gloss for ergonomic parity.

### 9.4 What we adopt

| From | What |
|---|---|
| Lip-Gloss | Immutable builder, `Render`, `Width`, hyperlink helper, dual hex form. |
| `termenv` | Capability-driven color selection — but via termicap, not a local mirror. |
| `Rich` | The CSI/OSC/DCS strip taxonomy (canonical §5.5). |
| Picocli | Idea of attribute composition independent of color — we map it to `Attribute_Array` + `Merge`. |

### 9.5 What we reject

| Reject | Reason |
|---|---|
| Picocli's `@|…|@` markup language | Adds runtime parsing for every styled string. |
| Lip-Gloss's `AdaptiveColor (Light, Dark)` | Belongs in a higher layer once termicap exposes background-luminance classification reliably; out of scope for v1. |
| Per-attribute SGR reset codes | Buggy under nesting (see §9.3). |
| Lip-Gloss's package-global color profile | Hurts testability. |
| Local color model | Violates FUNC-STYLE-007. |
| Silent URL corruption (Lip-Gloss / chalk behaviour) | Replaced with FUNC-STYLE-036 minimal validation + `Try_Hyperlink` diagnostic path. |

---

## 10. Traceability

| Requirement | Addressed by |
|---|---|
| FUNC-STYLE-005 (`Hex` convenience constructor) | §3.4.1, §4.6 — accepts `#RRGGBB` and `#RGB` per OQ-2 (sdoc edit pending — see appendix) |
| FUNC-STYLE-006 (named 16-color constants) | Returned `Color_Index_16` values flow through the `Color_Index_256` overload of `With_Foreground` / `With_Background` (§3.3, §4.1) |
| FUNC-STYLE-007 (no local color model) | §3.3, §2 "Not added" |
| FUNC-STYLE-010 (`Style_Type` private record + `Attribute` enum) | §3.1, §3.2 |
| FUNC-STYLE-011 (`Default_Style` constant) | §4.1 |
| FUNC-STYLE-012 (`With_Foreground` two-overload) | §4.1 — exactly two overloads per OQ-1 |
| FUNC-STYLE-013 (`With_Background` two-overload) | §4.1 |
| FUNC-STYLE-015 (attribute setters) | §4.1 |
| FUNC-STYLE-016 (`Merge` semantics) | §4.2 |
| FUNC-STYLE-020 (`Render` signature + caller-supplied capabilities) | §4.3 |
| FUNC-STYLE-021 (termicap boundary — color/override delegation) | §4.3 step 2, §6 |
| FUNC-STYLE-022 (no silent upgrade for 16-color inputs) | §3.3 storage policy + §4.3 step 2 detection of `Index_256 in 0 .. 15` |
| FUNC-STYLE-023 (SGR color emission forms) | §4.3 step 2 cases True_Color / Extended_256 / Basic_16 / None |
| FUNC-STYLE-024 (single combined SGR) | §4.3 step 3 |
| FUNC-STYLE-025 (full reset only) | §4.3 step 4 |
| FUNC-STYLE-026 (no-ANSI passthrough on `Capabilities.Color = None`) | §4.3 step 1 |
| FUNC-STYLE-027 (strip-round-trip invariant) | §4.3 closing paragraph, §4.5 |
| FUNC-STYLE-028 (Downsample contract for RGB / 256) | §4.3 step 2 |
| FUNC-STYLE-030 (`Hyperlink_Fallback` enum) | §3.1 |
| FUNC-STYLE-031 (`Hyperlink` total signature) | §4.4.1 — preserved unchanged by OQ-4 |
| FUNC-STYLE-032 (four-state Support classification, conservative `Unknown`) | §4.4.1 step 1 |
| FUNC-STYLE-033 (OSC 8 byte structure with `ESC \` ST) | §4.4.1 step 3 |
| FUNC-STYLE-034 (`Plain_Text` fallback) | §4.4.1 step 4 |
| FUNC-STYLE-035 (`Text_Then_URL` fallback) | §4.4.1 step 4 |
| FUNC-STYLE-036 (URL minimal validation) | §4.4.3 — sdoc edit pending per OQ-3 (see appendix) |
| **proposed FUNC-STYLE-037** (`Try_Hyperlink` diagnostic variant) | §3.4.2, §4.4.2 — new requirement per OQ-4 (see appendix) |
| FUNC-STYLE-040 .. FUNC-STYLE-046 (ANSI escape encoding details) | §4.3 SGR algorithm, §2 `Aclida.Style.ANSI` |
| FUNC-STYLE-050 (Strip_Ansi tolerance / idempotence) | §4.5, §2 `Aclida.Style.Stripping` |
| FUNC-STYLE-051 (Visible_Width = Umwi.Count over stripped UTF-8) | §4.5 |
| FUNC-STYLE-052 (Render preserves Visible_Width) | §4.5 — also asserted by FUNC-STYLE-027 from the stripping side |

All 35 currently approved FUNC-STYLE-* requirements are mapped. The proposed FUNC-STYLE-037 is enumerated in the appendix for Phase 1 sync.

---

## 11. Test Strategy (preview, not a substitute for Phase 3 test plan)

Aligned with canonical spec §5.6:

- **Golden byte-stream tests** for combinations of `(Style, Terminal_Capabilities)` covering all four `Color_Level` targets × `RGB`/`256`/`16` inputs × each `Attribute`.
- **Round-trip:** `Visible_Width (Render (S, T, Caps)) = Visible_Width (T)` for arbitrary `S`, `T`, `Caps`.
- **Strip idempotence:** `Strip_Ansi (Strip_Ansi (X)) = Strip_Ansi (X)`.
- **Stripped equality:** `Strip_Ansi (Render (S, T, Caps)) = T` (FUNC-STYLE-027).
- **Hyperlink branches:** golden tests for all four `Hyperlinks_Support` × two `Hyperlink_Fallback` combinations, for both `Hyperlink` (total) and `Try_Hyperlink` (Result).
- **`Try_Hyperlink` validation reporting:** for each rejection clause (control char, embedded `ESC \`), assert the returned `Hyperlink_Error_Record.Kind` and `Offending_Index`.
- **Validation parity:** for any `(Url, Label, Caps, Policy)`, if `Try_Hyperlink (...) = Ok (S)` then `Hyperlink (...) = S`. If `Try_Hyperlink (...) = Err (...)` then `Hyperlink (...)` equals the configured fallback string.
- **`Hex` parser:** round-trip for `#000`/`#fff`/`#abc` short form; equality `Hex ("#abc") = Hex ("#aabbcc")`; rejection of length 3, 5, 8; rejection of non-hex digits.
- **Override integration smoke test:** with a `Termicap.Capabilities.Terminal_Capabilities` constructed via `Termicap.Capabilities.Assemble`, verify `Render` honours each `Color_Level` without `aclida_style` ever calling `Termicap.Override` itself.
- **Cross-language byte-for-byte parity:** compare with `lipgloss` / `chalk` / `rich` outputs for a fixed input matrix; document any unavoidable single-vs-multiple-SGR differences.

Test crate placement: `libs/style/tests/` (separate Alire crate, AUnit, per project convention).

---

## 12. Migration / Compatibility

The current `libs/style/src/aclida-style.ads` is an unreleased stub (`pragma Pure`, no operations). Phase 3 will replace its contents. There are no external consumers yet, so no migration burden.

`termicap` and `umwi` versions are already pinned in `libs/style/alire.toml` at the versions required by this design — no bumps needed.

`aclida_cli` does not currently import `Aclida.Style`. The Help Pipeline Redesign (Part 2) will be the first internal consumer; that work depends on this spec landing first.

---

## 13. Phase 3 Acceptance Criteria

The `.ads` and `.adb` files produced in Phase 3 will be considered conformant when:

1. All five units enumerated in §2 exist, flat in `libs/style/src/`, with `aclida-style[-child].{ads,adb}` naming.
2. Public spec matches §4. Two color-setter overloads per direction (no `Color_Index_16` overload). Both `Hyperlink` and `Try_Hyperlink` are exposed.
3. `alr build` (debug and release) succeeds with no warnings under `-gnatwa -gnatyM120 -gnat2022`.
4. `alr build` of the future `libs/style/tests/` test crate passes the round-trip and idempotence invariants of §4.5 and the validation-parity property of §11.
5. No `Ada.Exceptions.Raise_Exception` in the bodies. No `pragma Pure`. No use of `Standard.String` outside boundary conversions handled inside `Aclida.Style.Stripping`.
6. No local `Color_Kind`, `Color_Level`, `Hyperlinks_Support`, or any type duplicating a termicap type.
7. The shared URL-validation routine is called by both `Hyperlink` and `Try_Hyperlink` (single source of truth; verifiable by inspection or a coverage trace).
8. Section §10 traceability table updated if any UID is dropped or its mapping changes.
9. The Phase 1 sdoc edits enumerated in §15 have been applied (verifiable by grepping the relevant FUNC-STYLE-005, FUNC-STYLE-036, and the new FUNC-STYLE-037 entries).

---

## 14. References

- Canonical spec: `existing/frameworks-analysis/aclida_terminal_libs_spec.md` §5 (lines 322-522).
- Roadmap entry: `existing/frameworks-analysis/roadmap.json` → `STYLED-OUTPUT` (target_crate `aclida_style`, tier 4).
- Requirements: `docs/requirements/02-functional/style/{color,style,render,hyperlink,ansi,width}.sdoc`.
- termicap public types: vendored at `libs/style/alire/cache/pins/termicap_bb43f2cf/src/termicap-{capabilities,color,downsampling,hyperlinks}.ads`.
- umwi public types: `~/.local/share/alire/builds/umwi_0.1.0_*/src/umwi.ads`.
- Project Ada conventions: `.opencode/skills/ada-conventions/SKILL.md`.
- Crate-local conventions: `libs/style/src/AGENTS.md`.
- Lip-Gloss reference (Go): `github.com/charmbracelet/lipgloss` (not vendored; behaviour cited from canonical spec and public docs).
- Related ADRs: ADR-0006 (generic string abstraction), ADR-0003 (SPARK Gold target for core — informs §5 SPARK strategy).

---

## 15. Phase 1 Sync — Required sdoc Edits

The Phase 2 resolutions of OQ-2, OQ-3, and OQ-4 widen or pin down behaviour beyond the current sdoc statements. The orchestrator MUST apply the following surgical edits to `docs/requirements/02-functional/style/*.sdoc` to keep the requirements set aligned with this approved tech-spec. **This tech-spec does NOT modify the sdoc files itself** — these are explicit instructions for a follow-up commit.

### 15.1 Edit 1 — FUNC-STYLE-005: widen accepted hex forms (OQ-2)

**File:** `docs/requirements/02-functional/style/color.sdoc`

**Current STATEMENT (lines 52-59):**

> The ``aclida_style`` package MAY provide a ``Hex`` convenience function that
> accepts a ``String_Types.String_Type`` value in the format ``"#RRGGBB"``
> (case-insensitive hexadecimal digits, exactly six digits after the ``#``) and
> returns a ``Termicap.Downsampling.RGB`` value. If the input string is not a
> well-formed six-digit hex color string, the function MUST return a failure via
> the ``Aclida.Results`` Result pattern rather than raising an exception. The
> exact error-result type name is deferred to the Phase 2 technical specification.

**Proposed REPLACEMENT STATEMENT:**

> The ``aclida_style`` package MAY provide a ``Hex`` convenience function that
> accepts a ``String_Types.String_Type`` value in either of the following
> case-insensitive formats and returns a ``Termicap.Downsampling.RGB`` value:
>
> (a) ``"#RRGGBB"`` — six hexadecimal digits after the ``#``. Each pair
>     ``RR``, ``GG``, ``BB`` is the corresponding 8-bit RGB component.
> (b) ``"#RGB"`` — three hexadecimal digits after the ``#``. Each digit is
>     duplicated to form the equivalent six-digit value (e.g., ``"#f80"``
>     denotes the same color as ``"#ff8800"`` and ``"#abc"`` denotes the
>     same color as ``"#aabbcc"``).
>
> If the input string is not a well-formed hex color string in one of these
> two forms, the function MUST return a failure via the ``Aclida.Results``
> Result pattern rather than raising an exception. The result instantiation
> name is ``Hex_Result`` (instantiated as
> ``Aclida.Results (Ok_Type => Termicap.Downsampling.RGB,
> Error_Type => Aclida.Errors.String_Error)``).
>
> No other input forms are accepted: there is no whitespace tolerance, no
> ``0x`` prefix variant, and no alpha channel. The ``#`` prefix is mandatory.

**Optional COMMENT addition** (append to the existing comment block):

> The dual-form acceptance (six-digit and three-digit) matches Lip-Gloss
> ergonomics and the resolved Phase 2 OQ-2 decision (2026-05-11).

### 15.2 Edit 2 — FUNC-STYLE-036: pin down validation rules (OQ-3)

**File:** `docs/requirements/02-functional/style/hyperlink.sdoc`

**Current STATEMENT (lines 170-183):**

> Before constructing and emitting an OSC 8 sequence, the ``Hyperlink`` function
> MUST validate ``Url_Text`` minimally:
>
> (a) ``Url_Text`` MUST NOT contain C0 control characters (code points
>     0x00–0x1F) or C1 control characters (code points 0x80–0x9F) in its
>     UTF-8 decoded form.
> (b) ``Url_Text`` MUST NOT contain the String Terminator byte sequence
>     ``ESC \`` (bytes 0x1B 0x5C).
>
> If either constraint is violated, the function MUST fall back to the configured
> ``Fallback_Policy`` rather than emitting a malformed OSC sequence, regardless
> of the ``Support`` classification.

**Proposed REPLACEMENT STATEMENT:**

> Before constructing and emitting an OSC 8 sequence, the ``Hyperlink`` and
> ``Try_Hyperlink`` functions MUST validate ``Url_Text`` against exactly the
> following two rules — no others:
>
> (a) No code point in ``Url_Text`` (after UTF-8 decoding) MAY lie in the
>     range ``U+0000 .. U+001F`` (C0 controls), and no code point MAY equal
>     ``U+007F`` (DEL). This clause subsumes BEL (``U+0007``), so the
>     BEL-form String Terminator is rejected by clause (a) and does not
>     require a separate rule.
> (b) The underlying byte stream of ``Url_Text`` MUST NOT contain the
>     two-byte sequence ``0x1B 0x5C`` (``ESC \``), which is the canonical
>     OSC String Terminator that ``aclida_style`` itself emits per
>     FUNC-STYLE-033.
>
> No other validation rules apply. There is NO scheme requirement
> (``http:``, ``https:``, etc. are not mandated). There is NO length cap.
> There is NO check on C1 controls (``U+0080 .. U+009F``); those bytes are
> valid UTF-8 continuation-byte payloads and do not interfere with the OSC
> wire format.
>
> If either rule (a) or (b) is violated:
>
> - ``Hyperlink`` MUST fall back to the configured ``Fallback_Policy``
>   silently, regardless of the ``Support`` classification (preserves the
>   total signature contract of FUNC-STYLE-031).
> - ``Try_Hyperlink`` MUST return a ``Hyperlink_Results.Err`` carrying a
>   ``Hyperlink_Error_Record`` whose ``Kind`` field identifies the specific
>   violated rule (``Url_Contains_Control_Char`` for clause a,
>   ``Url_Contains_ST_Sequence`` for clause b) and whose ``Offending_Index``
>   field gives the 1-based byte index of the first violation in
>   ``Url_Text``, or ``0`` if a meaningful index cannot be reported.
>
> Both functions MUST share a single underlying validation routine; behaviour
> parity on accept/reject is structural.

**COMMENT replacement** (replace existing comment block):

> This validation is intentionally minimal — it prevents only sequences that
> would corrupt the terminal's escape-sequence parser or prematurely terminate
> the OSC string. Full URI syntax validation (RFC 3986) is out of scope.
> The rule set was pinned down by the Phase 2 OQ-3 resolution (2026-05-11);
> the earlier mention of C1 controls was removed because C1 bytes are valid
> UTF-8 continuation-byte payloads that do not affect the OSC wire format.

### 15.3 Edit 3 — Insert new requirement FUNC-STYLE-037: `Try_Hyperlink` diagnostic variant (OQ-4)

**File:** `docs/requirements/02-functional/style/hyperlink.sdoc`

**Insertion point:** at the end of the existing `[[SECTION]]` block (after the closing of FUNC-STYLE-036's COMMENT, before the `[[/SECTION]]` line at file line 192). FUNC-STYLE-037 is the next free integer in the hyperlink series (existing range 030..036).

**Proposed new REQUIREMENT block:**

```sdoc
[REQUIREMENT]
UID: FUNC-STYLE-037
STATUS: Approved
PRIORITY: Should
TITLE: Try_Hyperlink Diagnostic Result Variant
STATEMENT: >>>
The ``aclida_style`` package SHALL provide a ``Try_Hyperlink`` function
alongside the total ``Hyperlink`` function defined by FUNC-STYLE-031:

``function Try_Hyperlink (Url_Text : String_Types.String_Type; Label_Text : String_Types.String_Type; Capabilities : Termicap.Capabilities.Terminal_Capabilities; Fallback_Policy : Hyperlink_Fallback := Plain_Text) return Hyperlink_Result``

The return type ``Hyperlink_Result`` is an instantiation of ``Aclida.Results``
with ``Ok_Type => String_Types.String_Type`` and
``Error_Type => Hyperlink_Error_Record``, where
``Hyperlink_Error_Record`` has the form:

``type Hyperlink_Error_Kind is (Url_Contains_Control_Char, Url_Contains_ST_Sequence);``
``type Hyperlink_Error_Record is record Kind : Hyperlink_Error_Kind; Offending_Index : Natural; end record;``

Behaviour rules:

(a) ``Try_Hyperlink`` MUST share the same URL validation routine as
    ``Hyperlink`` (the routine specified by FUNC-STYLE-036 as amended).

(b) When validation passes and ``Capabilities.Hyperlinks.Support`` is
    ``Supported`` or ``Likely_Supported``, ``Try_Hyperlink`` MUST return
    ``Hyperlink_Results.Ok (Output)`` where ``Output`` is byte-equal to the
    OSC 8 sequence ``Hyperlink`` would produce.

(c) When validation passes but ``Capabilities.Hyperlinks.Support`` is
    ``Unknown`` or ``Unsupported``, ``Try_Hyperlink`` MUST return
    ``Hyperlink_Results.Ok (Fallback_Output)`` where ``Fallback_Output``
    is the same fallback string ``Hyperlink`` would produce under the same
    ``Fallback_Policy``. This is NOT an error condition — a missing
    capability is not a URL fault.

(d) When validation fails, ``Try_Hyperlink`` MUST return
    ``Hyperlink_Results.Err`` with a ``Hyperlink_Error_Record`` whose
    ``Kind`` field identifies the violated rule of FUNC-STYLE-036 and
    whose ``Offending_Index`` field gives the 1-based byte index of the
    first violation in ``Url_Text`` (or ``0`` if a meaningful index cannot
    be reported).

(e) The total ``Hyperlink`` function MUST remain unchanged in signature
    and silent-degradation semantics (FUNC-STYLE-031, FUNC-STYLE-034,
    FUNC-STYLE-035, FUNC-STYLE-036). ``Try_Hyperlink`` is an additional
    public entry point, not a replacement.
<<<
COMMENT: >>>
This requirement was added by the Phase 2 OQ-4 resolution (2026-05-11).
The diagnostic variant exists for callers that want to log or surface
malformed-URL failures (e.g., link checkers, ``--verbose`` modes,
``aclida_cli`` debug logs) without forcing every styled-text site to
thread ``Result`` types through. The total ``Hyperlink`` remains the
primary, ergonomic API.
<<<
```

### 15.4 Verification of edits

After applying the three edits above, the orchestrator should verify:

```bash
grep -hE "^UID: FUNC-STYLE-" docs/requirements/02-functional/style/*.sdoc | sort -u
```

…produces the existing 35 UIDs **plus** `FUNC-STYLE-037` (total 36 UIDs across the style sub-directory). No other UIDs should appear; the integer 037 must not collide with any existing entry (verified: hyperlink.sdoc currently runs 030..036; ansi.sdoc runs 040..046; width.sdoc runs 050..052 — 037 is in the free gap).

No edits are required to:

- `docs/requirements/02-functional/style/style.sdoc` (FUNC-STYLE-010..016) — already aligned (the comments on FUNC-STYLE-012 / FUNC-STYLE-013 explicitly document the OQ-1 outcome).
- `docs/requirements/02-functional/style/render.sdoc` (FUNC-STYLE-020..028) — already aligned with the rendering algorithm.
- `docs/requirements/02-functional/style/ansi.sdoc` (FUNC-STYLE-040..046) — out of scope for OQ-1..OQ-5.
- `docs/requirements/02-functional/style/width.sdoc` (FUNC-STYLE-050..052) — out of scope for OQ-1..OQ-5.

*End of specification — Status: Approved. Phase 3 (`.ads` writing) may proceed once the three sdoc edits in §15 have been committed.*
