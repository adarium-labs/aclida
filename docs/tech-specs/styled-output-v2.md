# Technical Specification: Styled Output v2 (Adaptive Color, Background Detection)

**Roadmap ID:** STYLED-OUTPUT (v2 amendment — peer to `styled-output.md`)
**Requirements (27 Approved across two sdocs, 2026-06-01):**
- Feature A — Background mode detection: FUNC-STYLE-060, 061, 062, 063, 064 (5, `adaptive.sdoc`)
- Feature B — Color_Profile degradation: FUNC-STYLE-070, 071, 072, 073, 074, 075, 076, 077, 078, 079 (10, `color.sdoc`)
- Feature C — Adaptive_Color + precedence: FUNC-STYLE-080, 081, 082, 083, 084, 085, 086, 087, 088, 089, 089B (11, `adaptive.sdoc`)
- Style_Type Unknown fallback builder (formerly Feature D range): FUNC-STYLE-091 (1, `adaptive.sdoc`)

**Date:** 2026-06-01 (Round 1 Phase 2 revisions applied)
**Status:** Implemented (roadmap STYLED-OUTPUT done)
**Phase:** 2 (Technical Specification — Round 1 revisions)
**v1 peer:** `docs/tech-specs/styled-output.md` — **not amended**; this document stands alongside it.

## Revision History

| Date       | Status | Notes |
|------------|--------|-------|
| 2026-06-01 | Draft  | Initial v2 tech-spec produced from approved Phase 1 sdoc (`adaptive.sdoc` Features A+C+D, `color.sdoc` Feature B) and the six Phase-1 human-gate resolutions OQ-STYLE-A-1..A-6. |
| 2026-06-01 | Draft  | Round 1 Phase 2 review revisions — three corrections applied atomically. **C1** §3.2 `Style_Type` per-channel storage refactored from the parallel `Has_*` flag chain (Adaptive > Profile > literal) to a single `Color_Channel` discriminant variant per channel; precedence becomes structural (one `case` on `Foreground.Kind` / `Background.Kind`, no `Has_*_Adaptive` / `Has_*_Profile` / `Has_Foreground` / `Has_Background` flags). **C2** §3.3 `Color_Profile` refactored from the three `(Has_X, Value_X)` pair fields to a single discriminant variant enumerating the 8 slot subsets (`Profile_None` plus the 7 non-empty subsets `{T}`, `{S}`, `{B}`, `{T,S}`, `{T,B}`, `{S,B}`, `{T,S,B}`); no `Has_*` booleans at any level. **C3** Feature D (Theme palettes) removed from scope entirely; FUNC-STYLE-090 and FUNC-STYLE-092..099 deleted from `adaptive.sdoc` (9 UIDs); FUNC-STYLE-091 (`With_Unknown_Background_Fallback`) retained at UID 091 as the sole surviving requirement in the formerly-Theme range — it belongs semantically to Feature A but the UID slot keeps it in the 090..099 section. OQ-STYLE-A-3 re-reverted from "Theme IS in v2 scope" back to "Deferred — caller's concern". OQ count in §8 drops from 8 to 6. Total v2 UID count drops from 36 to 27 (5 + 10 + 11 + 1). |
| 2026-06-01 | Draft  | Round 2 Phase 2 review revisions. **C4** §3.3 `Color_Profile` refactored from the 8-variant `Profile_Slots` enumeration to three independent Boolean discriminants (`Has_True`, `Has_S`, `Has_B`); the 8 slot subsets are now expressed structurally as the cross product of 3 Booleans, no enumeration needed. `Profile_Slots` is deleted; §3.3 / §4.1 / §4.3 / §4.5 / §10 / §13 stop referring to it. The §4.1 transition table is restated as a Boolean-cross-product table. **Builder identifiers** `True_C` / `S_256` / `B_16` / `Has_S` / `Has_B` are placeholder names; Phase 3 MUST rename them to the spelled-out forms per coding style (e.g., `True_Color_Value`, `Color_256_Value`, `Color_16_Value`, `Has_Color_256`, `Has_Color_16`). **OQ-V2-1** resolved (later superseded — see Round 3 row): tech-spec adopted `subtype Background_Mode is Termicap.Color.Dark_Light.Theme_Kind` (binary) plus a `Theme_Outcome (Detected : Boolean)` wrapper. **OQ-V2-2** resolved: cache strategy is configurable via `Background_Detection_Strategy is (Cached_With_Auto_Invalidation, Always_Check)`, default `Cached_With_Auto_Invalidation`; package-level setter `Set_Background_Detection_Strategy`. `Refresh_Background_Cache` is preserved as an explicit-nuke API independent of strategy. **OQ-V2-3** resolved: cache state uses a package-private `protected` object in the body, procedures only (no entry barriers). **OQ-V2-4..6** deferred to Phase 4 (spec-to-test); test-strategy line items added to §11. §8 OQ count drops from 6 to 0. |
| 2026-06-03 | Draft  | Round 3 Phase 2 review revisions. **C5** Reverses the Round 2 OQ-V2-1 disposition: `Background_Mode` is now a **native** `aclida_style` ternary enumeration `type Background_Mode is (Unknown, Dark, Light);`. The Round 2 `subtype Background_Mode is Termicap.Color.Dark_Light.Theme_Kind` is dropped; the `Theme_Outcome (Detected : Boolean)` wrapper is deleted; termicap's `Theme_Kind` is consumed only at the cache projection boundary (§4.4 step 6). Rationale: subtyping to a binary upstream type added a wrapper layer and a sdoc divergence flag for no real gain; the native ternary form matches the sdoc (FUNC-STYLE-060 already specifies the ternary literal set) and the existing §4.3 `Resolve_Adaptive` body, which always assumed three cases. Default semantics: `Unknown_Background_Fallback` default remains `Light`; the resolver maps `Unknown → Light` via the fallback. **Bounded-operation rationale** added to §4.4 thread-safety paragraph to record explicitly *why* `Detect_Theme` MUST run outside the protected mutex (Ada bounded-operation contract; `pragma Detect_Blocking`; throughput; benign race). Sections updated: Revision History, OQ-A-6 bullet, §2 dependency diagram, §2 affected-packages table, §3.1 type table, §4 §4.1 cache-accessor comment, §4 line-379 divergence note (deleted), §4.4 cache section (full rewrite — wrapper removed, projection inlined), §6 termicap coordination (rewritten), §7 error table (Theme_Outcome rows replaced), §8 OQ-V2-1 disposition, §10 traceability row 060, §13 acceptance criterion 13, §14 termicap pin reference. **Sdoc alignment note:** `adaptive.sdoc` line 134 still writes `subtype Background_Mode is Termicap.Color.Dark_Light.Background_Mode;` (a Round 1 artefact). Recommended (separate small patch, out of scope for this Round 3 edit): replace that line with the native `type Background_Mode is (Unknown, Dark, Light)` declaration. No UID assignments shift. |

**v1 → v2 deltas folded into this revision:**

- **OQ-A-1 (CRITICAL):** Background mode is detected lazily at first `Render`, cached in `aclida_style` package-private state. `Termicap.Capabilities.Terminal_Capabilities` is NOT modified. **This breaks the v1 "`Render` is referentially transparent w.r.t. `Capabilities`" invariant** asserted in `styled-output.md` §1 and §4.3. The breakage is acknowledged here and called out again in §1 "Departure from v1".
- **OQ-A-2 + A-4:** Unknown-mode fallback is a per-`Style_Type` field (`Unknown_Background_Fallback : Background_Mode := Light`). Default is `Light`. Set via the `With_Unknown_Background_Fallback` builder (FUNC-STYLE-091).
- **OQ-A-3 (RE-REVERSED Round 1):** Whole-palette `Theme` is OUT of v2 scope. The morning reversal of 2026-06-01 ("Theme IS in v2") is itself reversed by the evening Round 1 review. Callers compose their own theme records around `Style_Type` and `Adaptive_Color`.
- **OQ-A-5 (Round 1 amended):** `Style_Type` private record uses a per-channel `Color_Channel` discriminant variant. The literal Ada record is fixed in §3.2. The variant satisfies the same logical intent as the parallel-fields layout from FUNC-STYLE-088's STATEMENT (per-channel adaptive storage, Unknown_Background_Fallback, mutual exclusion by precedence) but encodes the precedence structurally and removes every `Has_*` boolean.
- **OQ-A-6 (Round 3 amended 2026-06-03):** `Background_Mode` is **owned natively by `aclida_style`** as `type Background_Mode is (Unknown, Dark, Light);`. Termicap's `Theme_Kind` is consumed only at the cache projection boundary (§4.4 step 6) and is not re-exposed by the package surface. No termicap upstream change is required — see §6.

---

## 1. Overview

`aclida_style` v2 extends the v1 crate with three orthogonal capabilities:

1. **Feature A — Background mode detection.** A native ternary enumeration `type Background_Mode is (Unknown, Dark, Light);` owned by `aclida_style`. Termicap's `Detect_Theme` produces a binary `Theme_Kind` plus a success flag; the FUNC-STYLE-064 projection maps `Theme_Result` to `Background_Mode` at the cache boundary (`Success=True, Theme=Dark→Dark`; `Success=True, Theme=Light→Light`; `Success=False→Unknown`). Cached inside `aclida_style`.
2. **Feature B — `Color_Profile`.** A capability-agnostic container with up to three independently optional slots (True_Color, Extended_256, Basic_16). Resolution at render time follows two rules: **no upsampling** (FUNC-STYLE-075) and **downsampling beats no-upsampling** (FUNC-STYLE-076).
3. **Feature C — `Adaptive_Color`.** A pair of `Color_Profile` values (`Light_Profile`, `Dark_Profile`) resolved at render time against the detected (or fallback) `Background_Mode`. With the Round 1 variant-record refactor, channel storage is `Color_Channel` with kinds `{None, Literal, Profile, Adaptive}`; the precedence chain `Adaptive > Profile > Literal > None` is now structural and enforced by the discriminant rather than by a Has_*-flag chain (FUNC-STYLE-089B is satisfied by construction).

Theme palettes (formerly Feature D) are out of scope: callers compose their own theme records around `Style_Type` and `Adaptive_Color`. See §9 "Framework Survey" for the rationale and the user-side cookbook pattern.

The v2 design preserves every public surface of v1 verbatim. Existing callers of `With_Foreground (RGB)` / `With_Background (Color_Index_256)` / `Render` / `Hyperlink` continue to compile and produce identical output unless they opt into v2 types.

### Departure from v1 (must read)

The v1 spec (`styled-output.md` §1 and §4.3) asserts:

> "Render is a pure function with respect to the capability snapshot; the same `(Style, Text, Capabilities)` triple always yields the same bytes."

**v2 weakens this invariant.** When the `Style_Type` carries any `Adaptive_Color` (directly via a `With_Foreground (Adaptive_Color)` / `With_Background (Adaptive_Color)` write), `Render` consults an `aclida_style`-internal, lazily-populated detection cache (FUNC-STYLE-061). Two `Render` calls with byte-identical `(Style, Text, Capabilities)` arguments MAY produce different output if:

- the cache was empty on the first call and is populated on the second, OR
- the terminal session changed (e.g., the user backgrounded the process and switched themes), OR
- `Refresh_Background_Cache` was called between them.

This breakage is **accepted** as a Phase-1 trade-off (OQ-A-1, 2026-06-01). The alternative — extending `Terminal_Capabilities` with a `Background_Mode` field — was rejected because it would force every caller of `Termicap.Capabilities.Get` to inherit detection costs and would require a termicap API change with a larger blast radius. The v2 trade-off keeps the breakage localised to `aclida_style`.

**In scope (this document):** Types A/B/C, builder extensions, two-phase Render algorithm, cache design, `Refresh_Background_Cache`, framework survey delta, sdoc sync notes. **Variant-based storage** for both `Style_Type` channels and `Color_Profile`.

**Out of scope:** Whole-palette Theme type (Feature D, removed Round 1 — callers roll their own); layout, reflow, prompts, progress; SPARK promotion of new units (deferred to a later phase); any change to the v1 surface beyond purely additive overloads and the documented private-record extension.

---

## 2. Affected Packages

### Single-package crate preserved

v1 settled on a single flat `Aclida.Style` package (see v1 §2, "Revision note (2026-05-11, Phase 3 gate)"). v2 **keeps the single-package layout**. All new public types — `Background_Mode` (subtype), `Color_Profile`, `Adaptive_Color` — and all builders go into `aclida-style.ads`. New internal helpers (cache, two-phase resolver) go into the package body.

| Unit (file) | v2 change | Purpose |
|---|---|---|
| `Aclida.Style` (`aclida-style.ads`) | **Extended** | Adds: `Background_Mode` enumeration (native ternary — `(Unknown, Dark, Light)`), `Current_Background_Mode`, `Refresh_Background_Cache`, `Channel_Kind` + `Color_Channel` variant, `Color_Profile` discriminant variant + builders + `Color_Profile_Result`, `Adaptive_Color` + builders, new `With_Foreground`/`With_Background` overloads (RGB / Color_Index_256 / Color_Profile / Adaptive_Color), `With_Unknown_Background_Fallback`. |
| `Aclida.Style` (`aclida-style.adb`) | **Extended** | New: package-private cache (protected object), single-`case` channel resolver, Color_Profile slot resolution helpers. |
| `aclida-style.gpr`, `alire.toml` | unchanged | termicap pin already satisfies the dependency (see §6). |
| `libs/style/src/AGENTS.md` | unchanged | Conventions remain authoritative. |

### Not added (explicit non-decisions)

- **No child packages.** The single-package mandate from v1 §2 still applies. v2 adds ~9 public subprograms and 3 public types (`Color_Profile`, `Adaptive_Color`, `Color_Channel` — the last being part of the private record's variant) — comfortably within the size envelope of a flat package.
- **No new crates.** No new Alire dependencies (see §6).
- **No modification to `Termicap.Capabilities.Terminal_Capabilities`** (FUNC-STYLE-061). The capability snapshot continues to carry `Color`, `Unicode`, `Hyperlinks`, TTY flags; background mode is sourced **only** from the aclida_style detection cache.
- **No Theme type, no Theme builders, no `Theme_*_Slot` accessors, no `With_Theme`.** Feature D was removed by the Round 1 review (2026-06-01).

### Dependency direction

```
aclida_cli (consumer)
   └── aclida_style v2
           ├── termicap        (Capabilities, Downsampling, Color, Hyperlinks,
           │                    Color.Dark_Light.Theme_Kind (consumed at
           │                    cache projection only — not re-exported),
           │                    Color.Dark_Light.Detect.Detect_Theme,
           │                    Color.Dark_Light.Detect.Theme_Result)
          ├── umwi            (Count, Configuration) — unchanged
          ├── anystrings      (String_Type)          — unchanged
          └── aclida_common   (Results)              — unchanged
```

`aclida_style` v2 MUST NOT depend on `aclida_cli`, `aclida_layout`, or `aclida_reflow`.

---

## 3. Type Design

### 3.1 Public types added in v2

| Type | Visibility | Definition (informal) | Requirement |
|---|---|---|---|
| `Background_Mode` | public **enumeration** (native) | `type Background_Mode is (Unknown, Dark, Light);` — owned by `aclida_style`, not a subtype of any termicap type. Termicap's `Theme_Kind` is consumed only at the §4.4 cache projection. | FUNC-STYLE-060 |
| `Color_Profile` | private; **discriminant variant** (three independent Booleans) | Three Boolean discriminants `Has_True`, `Has_S`, `Has_B` — one per slot. Their cross product covers the 8 possible slot subsets without enumerating them. Each Boolean gates the presence of one slot field (`True_C : RGB`, `S_256 : Color_Index_256`, `B_16 : Color_Index_256 in 0..15`). Immutable. | FUNC-STYLE-070, 079 |
| `Empty_Color_Profile` | public constant | `Color_Profile` with all three Boolean discriminants `False` (no slot populated). | FUNC-STYLE-071 |
| `Color_Profile_Result` | public (subtype) | `Aclida.Results.Result_Type` over `Color_Profile` / `Aclida.Errors.String_Error`. Returned only by the hex-string profile builder. | FUNC-STYLE-073 |
| `Adaptive_Color` | tagged private | Record carrying `Light_Profile, Dark_Profile : Color_Profile`. Immutable. | FUNC-STYLE-080 |
| `Empty_Adaptive_Color` | public constant | `Adaptive_Color (Light_Profile => Empty_Color_Profile, Dark_Profile => Empty_Color_Profile)`. | FUNC-STYLE-088 |
| `Channel_Kind` | public enumeration | `(Channel_None, Channel_Literal, Channel_Profile, Channel_Adaptive)`. Used as the discriminant of `Color_Channel`. | FUNC-STYLE-088, 089B |
| `Color_Channel` | private; **discriminant variant** (4 alternatives) | Storage for one foreground/background channel of `Style_Type`. Variant carries the active source. Immutable. | FUNC-STYLE-088, 089B |
| `Background_Detection_Strategy` | public enumeration | `(Cached_With_Auto_Invalidation, Always_Check)`. Default `Cached_With_Auto_Invalidation`. Selects cache behaviour for the lazy detection cache. Set via package-level `Set_Background_Detection_Strategy`. | OQ-V2-2 resolution |

`Style_Type` itself remains a **tagged private** type (v1 §3.1); v2 only extends its private record layout (§3.2).

### 3.2 `Style_Type` private record — `Color_Channel` variant (OQ-A-5 Round 1 amended)

The literal Ada source to be written into `aclida-style.ads` (private part) in Phase 3:

```ada
--  Discriminant for the per-channel storage variant.  The four kinds
--  correspond, in increasing precedence, to:
--    Channel_None     — no color set on this channel (default).
--    Channel_Literal  — a resolved Downsampled_Color (v1 literal path).
--    Channel_Profile  — a Color_Profile (Feature B).
--    Channel_Adaptive — an Adaptive_Color (Feature C; wins per FUNC-STYLE-089B).
--  Precedence (FUNC-STYLE-089B) is now structural: the discriminant value IS
--  the precedence level.  No Has_*_Adaptive / Has_*_Profile / Has_Foreground /
--  Has_Background booleans are needed; Render branches once per channel on
--  Foreground.Kind / Background.Kind.

type Channel_Kind is
   (Channel_None,
    Channel_Literal,
    Channel_Profile,
    Channel_Adaptive);

type Color_Channel (Kind : Channel_Kind := Channel_None) is record
   case Kind is
      when Channel_None     => null;
      when Channel_Literal  =>
         Literal_Color  : Termicap.Downsampling.Downsampled_Color;
      when Channel_Profile  =>
         Profile_Color  : Color_Profile;
      when Channel_Adaptive =>
         Adaptive_Value : Adaptive_Color;
   end case;
end record;

--  Style_Type private record (FUNC-STYLE-088, refactored Round 1 2026-06-01).
--  Replaces the v1 layout (Foreground_Color + Background_Color +
--  Has_Foreground + Has_Background) AND the prior v2 Round 0 layout (which
--  added Has_Foreground_Profile/Foreground_Profile, Has_Foreground_Adaptive/
--  Foreground_Adaptive_Color, and the six Theme_* slot fields).  The Round 1
--  variant collapses all five tiers of channel storage (Adaptive > Profile >
--  literal > none) into a single Color_Channel per channel, and removes the
--  six Theme_* slots entirely (Feature D removed; users compose their own
--  theme records — see §9 Framework Survey delta).

type Style_Type is tagged record
   Foreground                  : Color_Channel := (Kind => Channel_None);
   Background                  : Color_Channel := (Kind => Channel_None);
   Attributes                  : Attribute_Array := (others => False);
   Unknown_Background_Fallback : Background_Mode := Light;
end record;
```

**Notes:**

- `Default_Style` is this record with every field at its declared default. Specifically, both channels are `(Kind => Channel_None)` (no color, identical to v1 behaviour for a default-constructed style), `Attributes` is all-False, and `Unknown_Background_Fallback` defaults to `Light` (FUNC-STYLE-062, FUNC-STYLE-091).
- **Reconciliation with FUNC-STYLE-088:** FUNC-STYLE-088's STATEMENT enumerates five parallel fields (`Has_Foreground_Adaptive`, `Foreground_Adaptive_Color`, `Has_Background_Adaptive`, `Background_Adaptive_Color`, `Unknown_Background_Fallback`). The Round 1 variant satisfies the same **logical** intent (per-channel adaptive storage + per-style fallback + mutual exclusion by precedence) more cleanly: the `Adaptive_Color` value lives inside the `Channel_Adaptive` variant of the channel record, and precedence is enforced structurally instead of by a `Has_*_Adaptive` flag tier. The sdoc text is preserved unchanged; the Phase 2 tech-spec chooses the cleaner physical form (see the OQ-A-5 entry in `adaptive.sdoc` Resolutions Summary).
- **Precedence at render time (FUNC-STYLE-089B):** the chain "Adaptive > Profile > Literal > None" is now a single `case` on `Color_Channel.Kind` (§4.3). The Round 0 reading of "Setting Adaptive does not clear Literal/Profile — they coexist; only first set wins at render time" is replaced: in Round 1 a setter call **constructs a fresh channel value** with the appropriate `Kind`, so prior writes on the same channel are overwritten. Last-write-wins per channel — matches the user expectation and the FUNC-STYLE-089B "last adaptive write wins" commentary.
- The v1 invariant that `Default_Style` renders as plain text (no SGR for a style with no attributes / no fg / no bg) is preserved by the all-`Channel_None` default plus the all-False attributes.

### 3.3 `Color_Profile` three-Boolean discriminant variant (OQ-A-5 / FUNC-STYLE-079 Round 2 amended)

The literal Ada source to be written into `aclida-style.ads` (private part) in Phase 3. Identifiers `True_C`, `S_256`, `B_16`, `Has_S`, `Has_B` are **placeholder names** for the tech-spec; Phase 3 MUST rename to the spelled-out forms per coding style (`True_Color_Value`, `Color_256_Value`, `Color_16_Value`, `Has_Color_256`, `Has_Color_16`):

```ada
--  Color_Profile slot population (FUNC-STYLE-070, 079; Round 2 2026-06-01).
--  Round-1 used an 8-variant Profile_Slots enumeration that enumerated the
--  power set of {True_Color, Extended_256, Basic_16}.  Round 2 replaces it
--  with three independent Boolean discriminants — one per slot.  The 8
--  possible slot subsets are now expressed structurally as the cross product
--  Has_True x Has_S x Has_B; no enumeration is needed.  Channel resolution
--  at render time becomes three nested case-when-True branches per channel
--  (see §4.3 Resolve_Profile).
--
--  16-color values are stored as Color_Index_256 in the 0..15 subrange per
--  FUNC-STYLE-074(b); the 16-color slot field type is therefore
--  Color_Index_256.

type Color_Profile
  (Has_True : Boolean := False;
   Has_S    : Boolean := False;
   Has_B    : Boolean := False) is record

   case Has_True is
      when True  => True_C : Termicap.Downsampling.RGB;
      when False => null;
   end case;

   case Has_S is
      when True  => S_256 : Termicap.Downsampling.Color_Index_256;
      when False => null;
   end case;

   case Has_B is
      when True  => B_16  : Termicap.Downsampling.Color_Index_256;  --  in 0..15
      when False => null;
   end case;

end record;
```

**Notes on the three-Boolean form:**

- The 8 slot subsets are expressed structurally as the cross product of three Boolean discriminants. No enumeration over the power set is required, and the variant shape for "no slot present" is the trivial `(False, False, False)` case.
- Per FUNC-STYLE-007, every slot field type is a public termicap type; no local color model is introduced.
- The `B_16` field is typed `Color_Index_256` (not `Color_Index_16`) because FUNC-STYLE-074(b) shares the 256-color slot with 16-color inputs via subtype constraint at the API surface; the storage type is always `Color_Index_256` and at render time the `0..15` subrange is detected and emitted via Basic_16 SGR (FUNC-STYLE-022).
- **Placeholder name notice (Phase 3 mandate).** The discriminant names `Has_True`, `Has_S`, `Has_B` and the slot field names `True_C`, `S_256`, `B_16` in the Ada block above are tech-spec placeholders. Phase 3 MUST rename them to fully spelled-out forms per `existing/CODING_STYLE.md` and the `ada-conventions` skill (no abbreviations, no single-letter identifiers); suggested names are `Has_True_Color`, `Has_Color_256`, `Has_Color_16` for the discriminants and `True_Color_Value`, `Color_256_Value`, `Color_16_Value` for the slot fields. `Has_True` retains its spelling because `True_Color` is the canonical termicap level name.
- **Why three Booleans rather than one 8-variant enum:** Round 1's reading of the user constraint forbade `Has_*` *fields*, which the enumeration form satisfied. The Round 2 review clarified that the same constraint does not forbid `Has_*` *discriminants*: discriminants are part of the type's identity, not a parallel boolean tier sitting alongside a value field. The three-Boolean form encodes the same 8 subsets with fewer per-variant field names and a more obvious cross-product structure for render-time dispatch. The Round 1 `Profile_Slots` enumeration and the 7 non-empty-subset references (§3.3 / §4.1 / §4.3 / §4.5) are deleted accordingly.

### 3.4 `Adaptive_Color` private representation (informal)

```ada
type Adaptive_Color is tagged record
   Light_Profile : Color_Profile := Empty_Color_Profile;
   Dark_Profile  : Color_Profile := Empty_Color_Profile;
end record;
```

No outer discriminant; same shape regardless of construction path (FUNC-STYLE-081 stores `Common` into both slots; FUNC-STYLE-082 stores `Light` and `Dark` respectively). Each profile inside is itself a discriminant variant (§3.3), so the two-profile pair fully describes the adaptive value.

---

## 4. Interface Design

### 4.1 Builder extensions

All builders are **value-returning functions** with an `in` receiver (no `in out`), matching v1's immutable-builder convention and the ada-conventions skill.

**Feature A — fallback configuration (FUNC-STYLE-091):**

```
function With_Unknown_Background_Fallback
   (Style_Value : Style_Type;
    Mode        : Background_Mode) return Style_Type;
--  FUNC-STYLE-091. Default in Default_Style is Light. Passing Unknown is
--  accepted (treated as Light at render time per FUNC-STYLE-091 statement).
```

**Feature B — `Color_Profile` builders:**

```
Empty_Color_Profile : constant Color_Profile;          --  FUNC-STYLE-071

--  True-color slot (two overloads, FUNC-STYLE-072)
function With_True_Color
   (Profile     : Color_Profile;
    Color_Value : Termicap.Downsampling.RGB) return Color_Profile;
function With_True_Color
   (Profile     : Color_Profile;
    R, G, B     : Termicap.Downsampling.Color_Component) return Color_Profile;

--  True-color slot from hex string (FUNC-STYLE-073)
function With_True_Color
   (Profile    : Color_Profile;
    Hex_String : String_Type) return Color_Profile_Result;

--  256-color slot (FUNC-STYLE-074) — also accepts Color_Index_16 by subtype
function With_Color_256
   (Profile     : Color_Profile;
    Color_Value : Termicap.Downsampling.Color_Index_256) return Color_Profile;
```

**Setter semantics under the §3.3 three-Boolean discriminant layout.** Each `With_True_Color` / `With_Color_256` call constructs a fresh `Color_Profile` whose three Boolean discriminants are the per-slot OR of the input profile's discriminants with the slot being set (the targeted Boolean becomes `True`; the other two are carried over unchanged). The slot value for the targeted Boolean is the new input; values for any other already-present slots are carried over from the input profile. The transition is therefore total over 8 input discriminant triples × 3 input slot kinds and is implementable as one straight-line constructor per builder; no enumeration over `Profile_Slots` is needed.

Cross-product table (`(Has_True, Has_S, Has_B)` triples → resulting triples):

| Input `(Has_True, Has_S, Has_B)` | Add True_Color → | Add Color_256 → | Add Color_16 → |
|---|---|---|---|
| `(F, F, F)` | `(T, F, F)` | `(F, T, F)` | `(F, F, T)` |
| `(T, F, F)` | `(T, F, F)` *(True_C replaced)* | `(T, T, F)` | `(T, F, T)` |
| `(F, T, F)` | `(T, T, F)` | `(F, T, F)` *(S_256 replaced)* | `(F, T, T)` |
| `(F, F, T)` | `(T, F, T)` | `(F, T, T)` | `(F, F, T)` *(B_16 replaced)* |
| `(T, T, F)` | `(T, T, F)` *(True_C replaced)* | `(T, T, F)` *(S_256 replaced)* | `(T, T, T)` |
| `(T, F, T)` | `(T, F, T)` *(True_C replaced)* | `(T, T, T)` | `(T, F, T)` *(B_16 replaced)* |
| `(F, T, T)` | `(T, T, T)` | `(F, T, T)` *(S_256 replaced)* | `(F, T, T)` *(B_16 replaced)* |
| `(T, T, T)` | `(T, T, T)` *(True_C replaced)* | `(T, T, T)` *(S_256 replaced)* | `(T, T, T)` *(B_16 replaced)* |

"Replaced" means the new slot field value overrides the old in the resulting profile — consistent with the v1 builder semantics that "setting a slot a second time overwrites it" (FUNC-STYLE-072 STATEMENT). 16-color via `With_Color_256` with a value in `0..15` follows the **Add Color_16** column: the value lands in the `B_16` field (under `Has_B`) rather than in the `S_256` field, because at render time FUNC-STYLE-022 distinguishes the Basic_16 path by the `Has_B`-with-value-in-0..15 carrier. Callers who want the value to live in the 256-color slot pass it through `With_Color_256` with a value outside `0..15`. The transition table covers both interpretations.

**Feature B — Style_Type Color_Profile overloads (third overloads of `With_Foreground` / `With_Background`):**

```
function With_Foreground   --  FUNC-STYLE-077
   (Style_Value : Style_Type;
    Color_Value : Color_Profile) return Style_Type;
function With_Background   --  FUNC-STYLE-078
   (Style_Value : Style_Type;
    Color_Value : Color_Profile) return Style_Type;
```

Each overload returns a `Style_Type` whose target channel is `(Kind => Channel_Profile, Profile_Color => Color_Value)`. Any previous content of that channel (None / Literal / Profile / Adaptive) is overwritten — last write wins on that channel.

**Feature C — `Adaptive_Color` builders:**

```
Empty_Adaptive_Color : constant Adaptive_Color;        --  FUNC-STYLE-088

function Adaptive_Color_For                            --  FUNC-STYLE-081
   (Common : Color_Profile) return Adaptive_Color;
function Adaptive_Color_For                            --  FUNC-STYLE-082
   (Light : Color_Profile;
    Dark  : Color_Profile) return Adaptive_Color;
```

**Feature C — Style_Type Adaptive_Color overloads (fourth overloads of `With_Foreground` / `With_Background`):**

```
function With_Foreground   --  FUNC-STYLE-084
   (Style_Value : Style_Type;
    Color_Value : Adaptive_Color) return Style_Type;
function With_Background   --  FUNC-STYLE-085
   (Style_Value : Style_Type;
    Color_Value : Adaptive_Color) return Style_Type;
```

Each overload returns a `Style_Type` whose target channel is `(Kind => Channel_Adaptive, Adaptive_Value => Color_Value)`. Same last-write-wins behaviour as the Color_Profile overloads.

**v1-compatible literal overloads (preserved verbatim from v1 §4.1):**

```
function With_Foreground (Style_Value : Style_Type;
                          Color_Value : Termicap.Downsampling.RGB) return Style_Type;
function With_Foreground (Style_Value : Style_Type;
                          Color_Value : Termicap.Downsampling.Color_Index_256)
                          return Style_Type;
function With_Background (Style_Value : Style_Type;
                          Color_Value : Termicap.Downsampling.RGB) return Style_Type;
function With_Background (Style_Value : Style_Type;
                          Color_Value : Termicap.Downsampling.Color_Index_256)
                          return Style_Type;
```

Each of these v1 overloads constructs the channel as `(Kind => Channel_Literal, Literal_Color => Downsampled_Color'(…))` — the input bare color is wrapped into a `Downsampled_Color` at its native level (True_Color or Extended_256 — Color_Index_16 callers use the Color_Index_256 overload per FUNC-STYLE-007). v1 byte output is preserved because Phase 2 §4.3 detects `Channel_Literal` and emits the same SGR sequence v1 would have emitted.

**Feature A — cache accessors (package-level):**

```
function Current_Background_Mode return Background_Mode;     --  FUNC-STYLE-063
procedure Refresh_Background_Cache;                          --  §4.4

--  Background detection strategy (OQ-V2-2 resolution, Round 2 2026-06-01).
--  Cached_With_Auto_Invalidation is the default: cache hit only if the
--  current Cache_Key (isatty(0), $COLORFGBG, $TERM) matches the captured key
--  from a prior call; otherwise re-detect and refresh.  Always_Check skips
--  the cache entirely; Detect_Theme is invoked on every Render that touches
--  an Adaptive_Color.  Refresh_Background_Cache nukes the cache unconditionally
--  regardless of strategy.

type Background_Detection_Strategy is
   (Cached_With_Auto_Invalidation,
    Always_Check);

procedure Set_Background_Detection_Strategy
   (Strategy : Background_Detection_Strategy);
--  Package-level mutator; mutates the protected-object-guarded module state.

function Current_Background_Detection_Strategy
   return Background_Detection_Strategy;
```

`Current_Background_Mode` returns a `Background_Mode` directly. Under the Round 3 native-ternary design (§3.1), the three literals `Unknown`, `Dark`, `Light` are all reachable: the cache holds whichever was last projected from `Detect_Theme`'s `Theme_Result`, and `Unknown` is the canonical "detection failed or not attempted" value. No discriminated wrapper is needed; the Round 2 `Theme_Outcome (Detected : Boolean)` is dropped.

### 4.2 Composition (Merge)

`Merge` (v1, FUNC-STYLE-016) folds the new variant-based channel storage as follows. For each channel `C ∈ {Foreground, Background}`:

```
if Child.C.Kind /= Channel_None then
   Result.C := Child.C;        -- child's channel wins entirely (any non-None kind)
else
   Result.C := Parent.C;       -- inherit from parent
end if;
```

This is the variant-record analog of v1's "child-wins-if-set" rule applied at the level of the discriminant. The Round-0 rule "Has_Adaptive (C) := Parent.Has_Adaptive (C) or else Child.Has_Adaptive (C)" is no longer needed: the variant value carries everything, and the "precedence chain" is internal to a single channel value — not a cross-channel inheritance concern. Attributes still merge additively per v1 §4.2.

`Unknown_Background_Fallback` is taken from `Child` when it differs from the parent's value; equivalently, the standard "child-wins" rule applies (the field is total).

**Theme merge is no longer present** — Feature D was removed (Round 1).

### 4.3 Render — single-case channel resolution algorithm

`Render` signature is **unchanged** from v1 (`(Style_Value, Text, Capabilities) → String_Type`). The Round 1 algorithm is simpler than the Round 0 chain because variant kinds collapse the precedence into one `case`.

```
1. If Capabilities.Color = Termicap.Color.None
      and Style.Foreground.Kind = Channel_None
      and Style.Background.Kind = Channel_None
      and (every Attribute is False)
   → return Text unchanged (FUNC-STYLE-026 carried over).

2. For each channel C ∈ {Foreground, Background}:
   case Style.C.Kind is
      when Channel_None     => D (C) := Downsampled_Color'(Level => None);
                               --  no SGR emitted for C
      when Channel_Literal  => D (C) := Style.C.Literal_Color;
                               --  v1 path: emit the stored Downsampled_Color
                               --  unchanged (it is already at a fixed level
                               --  chosen by the v1 setter)
      when Channel_Profile  => D (C) := Resolve_Profile
                                          (Style.C.Profile_Color,
                                           Capabilities.Color);
                               --  Feature B no-upsampling / downsampling rules
                               --  (FUNC-STYLE-075, 076)
      when Channel_Adaptive => Active : constant Color_Profile :=
                                 Resolve_Adaptive
                                   (Style.C.Adaptive_Value,
                                    Style.Unknown_Background_Fallback);
                               D (C) := Resolve_Profile
                                          (Active, Capabilities.Color);
                               --  Feature C two-phase (mode then level)
   end case;

3. Build the combined SGR per v1 §4.3 step 3:
   attributes (ascending Attribute'Pos)
     ; foreground SGR derived from D (Foreground)
     ; background SGR derived from D (Background)
   One combined sequence, attributes-then-fg-then-bg ordering preserved.

4. Concatenate SGR_Open & Text & SGR_Reset (ESC [ 0 m). Return.
```

**`Resolve_Adaptive`** is the helper for the adaptive branch:

```
function Resolve_Adaptive (A        : Adaptive_Color;
                           Fallback : Background_Mode) return Color_Profile
is
   Mode : constant Background_Mode := Get_Cached_Or_Detect;
begin
   case Mode is
      when Dark    => return A.Dark_Profile;
      when Light   => return A.Light_Profile;
      when Unknown =>
         --  FUNC-STYLE-087 — consult Style.Unknown_Background_Fallback;
         --  Unknown as a fallback value is treated as Light (FUNC-STYLE-091).
         case Fallback is
            when Dark            => return A.Dark_Profile;
            when Light | Unknown => return A.Light_Profile;
         end case;
   end case;
end Resolve_Adaptive;
```

**`Resolve_Profile`** is the helper for the Color_Profile no-upsampling / downsampling rules; it branches on the three Boolean discriminants. The eight discriminant triples collapse into the same FUNC-STYLE-075 / FUNC-STYLE-076 logic — "pick the highest defined slot ≤ Target; else downsample from the lowest defined":

```
function Resolve_Profile (P      : Color_Profile;
                          Target : Termicap.Color.Color_Level)
                          return Termicap.Downsampling.Downsampled_Color is
begin
   --  Case-when-True on Has_True / Has_S / Has_B in turn.  Each branch knows
   --  exactly which slot fields are accessible (the discriminant gates the
   --  case-when-True branch of the variant record).  All eight (Has_True,
   --  Has_S, Has_B) triples are covered by the cross product below.

   case P.Has_True is
      when True =>
         case P.Has_S is
            when True =>
               case P.Has_B is
                  when True  => return Resolve_TSB (P, Target);
                  when False => return Resolve_TS  (P, Target);
               end case;
            when False =>
               case P.Has_B is
                  when True  => return Resolve_TB (P, Target);
                  when False => return Resolve_T  (P, Target);
               end case;
         end case;
      when False =>
         case P.Has_S is
            when True =>
               case P.Has_B is
                  when True  => return Resolve_SB (P, Target);
                  when False => return Resolve_S  (P, Target);
               end case;
            when False =>
               case P.Has_B is
                  when True  => return Resolve_B (P, Target);
                  when False => return Downsampled_Color'(Level => None);
               end case;
         end case;
   end case;
end Resolve_Profile;
```

Each helper (`Resolve_T`, `Resolve_S`, `Resolve_B`, `Resolve_TS`, `Resolve_TB`, `Resolve_SB`, `Resolve_TSB`) applies FUNC-STYLE-075 (pick the highest defined slot whose level ≤ Target — emit as-is) and FUNC-STYLE-076 (else downsample from the lowest defined slot to Target via `Termicap.Downsampling.Downsample`). The (False, False, False) leaf returns `Level => None` directly (no SGR emitted). Concrete contents of the single-slot helpers, transcribed from the Round 1 algorithm:

- `Resolve_T (P, Target)`: if `Target >= True_Color` emit `P.True_C` as-is; else `Downsample (P.True_C, Target)`.
- `Resolve_S (P, Target)`: if `Target >= Extended_256` emit `P.S_256` as-is; else `Downsample (P.S_256, Target)`.
- `Resolve_B (P, Target)`: if `Target >= Basic_16` emit `P.B_16` as-is (treated as Basic_16); else `Downsampled_Color'(Level => None)`.

The two-and-three-slot helpers (`Resolve_TS`, `Resolve_TB`, `Resolve_SB`, `Resolve_TSB`) walk the defined slots in descending fidelity order (True_Color → Extended_256 → Basic_16) and emit the first one whose level ≤ Target; if none qualifies, they `Downsample` from the lowest-fidelity defined slot to Target. The two user-stated priority rules (FUNC-STYLE-075 / FUNC-STYLE-076) are preserved exactly.

`Get_Cached_Or_Detect` is the cache-lookup side defined in §4.4.

**Totality (FUNC-STYLE-089, FUNC-STYLE-099):** every variant case of `Color_Channel.Kind` produces a `Downsampled_Color`; every leaf of the three-Boolean cross product `(Has_True, Has_S, Has_B)` produces a `Downsampled_Color` (the all-`False` triple yields `Level => None`, the seven non-empty triples dispatch to `Resolve_*` helpers, each of which is total per FUNC-STYLE-075 / FUNC-STYLE-076); `Render` therefore raises no exception and never returns a Result for any combination of inputs. (FUNC-STYLE-099 referenced the Theme path which no longer exists; the totality argument now relies on Channel_None / Channel_Literal / Channel_Profile / Channel_Adaptive each being individually total, and on the three-Boolean cross product being exhaustive by construction.)

### 4.4 Background mode detection — cache design (Round 3 amended)

Per FUNC-STYLE-061 and FUNC-STYLE-064 the cache lives in the `aclida-style.adb` body as package-private state.

- **OQ-V2-1 resolution (Round 3 amended 2026-06-03).** Detection routine is `Termicap.Color.Dark_Light.Detect.Detect_Theme` (pinned at `libs/style/alire/cache/pins/termicap_bb43f2cf/src/termicap-color-dark_light-detect.ads`). `Background_Mode` is a **native** `aclida_style` enumeration `type Background_Mode is (Unknown, Dark, Light);` (see §3.1). Termicap's `Theme_Kind` (binary, `(Dark, Light)`) is consumed only at the cache projection in step 6 below: `Theme_Result` projects total-and-deterministically into `Background_Mode` per the FUNC-STYLE-064 table. The Round 2 `Theme_Outcome (Detected : Boolean)` wrapper is dropped; the native `Unknown` literal supersedes it. Sdoc / tech-spec alignment is restored: both layers now describe `Background_Mode` as ternary.
- **OQ-V2-2 resolution.** Cache strategy is configurable via the `Background_Detection_Strategy` enum (§4.1). Default `Cached_With_Auto_Invalidation`: a cache hit only fires if the freshly-recomputed `Cache_Key` (isatty(0), $COLORFGBG, $TERM) matches the captured key from the previous call; otherwise the cache re-detects and refreshes. `Always_Check` skips the cache entirely; `Detect_Theme` runs on every adaptive `Render`. The strategy is mutable at package level via `Set_Background_Detection_Strategy`.
- **OQ-V2-3 resolution.** Cache state uses a package-private `protected` object in the body — procedures only, no entry barriers. The protected interface is documented below.

**Cache state and protected interface (informal, body-only):**

```ada
type Cache_Key is record
   Stdin_Is_TTY  : Boolean;
   COLORFGBG_Env : String_Type;
   TERM_Env      : String_Type;
end record;

type Cache_Entry is record
   Populated : Boolean         := False;
   Key       : Cache_Key;
   Mode      : Background_Mode := Unknown;
end record;

--  Package-private protected object guarding the cache entry and the
--  package-level Strategy state.  Procedures only — no entry barriers
--  required because the operations never block.  Three operations cover
--  "read-current", "capture-key + swap-on-mismatch", and "reset"
--  per OQ-V2-3.
protected Detection_Cache is
   procedure Snapshot
     (Out_Populated : out Boolean;
      Out_Key       : out Cache_Key;
      Out_Mode      : out Background_Mode);
   --  Read-current.  Always returns the current entry state without mutation.

   procedure Install
     (Strategy     : in Background_Detection_Strategy;
      Captured_Key : in Cache_Key;
      Detected     : in Background_Mode);
   --  Capture-key + swap-on-mismatch.  Atomically:
   --    - If Strategy = Always_Check: overwrite the entry unconditionally.
   --    - Else (Cached_With_Auto_Invalidation):
   --        if not Populated, or Captured_Key /= Entry_State.Key,
   --        overwrite; otherwise leave the entry untouched.

   procedure Reset;
   --  Nuke the entry irrespective of strategy.

   procedure Set_Strategy (Strategy : Background_Detection_Strategy);
   function  Get_Strategy return Background_Detection_Strategy;
   --  Module-level strategy lives on the same protected object so that
   --  Snapshot / Install / Set_Strategy share a single mutex.
private
   Entry_State     : Cache_Entry;
   Active_Strategy : Background_Detection_Strategy :=
      Cached_With_Auto_Invalidation;
end Detection_Cache;
```

**Cache-key composition (FUNC-STYLE-064 verbatim):**

```
Key.Stdin_Is_TTY  := the result of isatty(0) at the call time.
Key.COLORFGBG_Env := the value of the COLORFGBG environment variable
                     at the call time, or the empty String_Type
                     if the variable is not set.
Key.TERM_Env      := the value of the TERM environment variable at the
                     call time, or the empty String_Type if the variable
                     is not set.
```

**Detection flow (`Get_Cached_Or_Detect`):**

```
1. S := Detection_Cache.Get_Strategy.

2. K := compose Cache_Key from current isatty(0), $COLORFGBG, $TERM.

3. Detection_Cache.Snapshot (Populated, Cached_Key, Cached_Mode).

4. If S = Cached_With_Auto_Invalidation and Populated and Cached_Key = K
   then return Cached_Mode.

5. R := Termicap.Color.Dark_Light.Detect.Detect_Theme (Timeout_Ms => 1_000).

6. New_Mode :=
      case R.Success is
         when True =>
            case R.Theme is   --  R.Theme : Termicap.Color.Dark_Light.Theme_Kind
               when Termicap.Color.Dark_Light.Dark  => Dark;
               when Termicap.Color.Dark_Light.Light => Light;
            end case;
         when False => Unknown;
      end case;

7. Detection_Cache.Install (S, K, New_Mode).

8. Return New_Mode.
```

The projection step (6) is the FUNC-STYLE-064 mapping: termicap's binary `Theme_Kind` plus the `Success` flag project total-and-deterministically into the native ternary `Background_Mode`. Callers do not branch on termicap types directly; `Render`'s adaptive resolver consumes `Background_Mode` and either selects the matching profile (`Dark` / `Light`) or consults `Style.Unknown_Background_Fallback` (`Unknown`) — see §4.3 `Resolve_Adaptive` for the dispatch.

`Refresh_Background_Cache` (public) calls `Detection_Cache.Reset`. The next adaptive `Render` re-runs steps 2–7 regardless of strategy.

`Set_Background_Detection_Strategy` (public, §4.1) calls `Detection_Cache.Set_Strategy`. The active strategy is consulted on the very next adaptive `Render`. Switching from `Cached_With_Auto_Invalidation` to `Always_Check` does NOT clear the entry; switching back relies on the key-equality check in step 4 — if the key has drifted in the meantime, the cache re-detects automatically.

**Environment-override interaction:** termicap's own override layer (`NO_COLOR`, `FORCE_COLOR`, `CLICOLOR`, `CLICOLOR_FORCE`) is handled inside `Detect_Theme` and inside `Capabilities.Get`. `aclida_style` does NOT read those variables directly. If a user wants to suppress adaptive resolution entirely they can either (a) call `Termicap.Override.Set_Override (Force_None)` (which makes `Capabilities.Color = None` → step 1 of `Render` short-circuits anyway) or (b) avoid passing `Adaptive_Color` values into their styles.

**Thread safety and `Detect_Theme` placement.** The protected object serialises all reads, writes, and strategy mutations on a single mutex. Concurrent adaptive `Render` calls from multiple tasks therefore observe consistent cache state. Critically, step 5 (`Detect_Theme`) runs **outside** the protected object. This is deliberate, not an oversight, and rests on three arguments:

1. **Bounded-operation contract.** Ada protected operations are required to be bounded in time (ARM 9.5.1, plus the project's general convention of avoiding potentially-blocking calls inside protected actions). `Detect_Theme` performs OSC 11 stdout/stdin I/O with a configurable timeout (default 1000 ms here). Wrapping it inside a protected procedure would violate the bounded-operation guarantee and would be flagged by `pragma Detect_Blocking` and by any Ravenscar-flavoured restriction profile.
2. **Throughput.** Holding the mutex across the OSC probe would serialise every concurrent first-touch adaptive `Render` behind a single ≤1 s window. With `Detect_Theme` outside the mutex, concurrent first-touch `Render` calls probe in parallel and contend only for the constant-time `Snapshot` / `Install` operations.
3. **Race is benign.** Two tasks racing through step 5 will both detect before either reaches step 7; the second `Install` overwrites the first (last writer wins). Both detections query the same terminal and return the same `Theme_Result`; the cache converges immediately. The cost is at most N redundant probes on cold start in a multi-task application — well under any user-perceptible threshold.

A stricter single-flight discipline (a "probe in progress" entry barrier on the protected object, parking latecomers until the first probe lands) is technically possible but adds complexity for a race that has no observable bad effect. It is not adopted in v2; if a future profile genuinely cannot tolerate the redundant probes, the single-flight pattern can be retrofitted without changing the public surface.

### 4.5 `Color_Profile` value type — semantics

Per FUNC-STYLE-070: three independently-optional slots, now encoded as the three-Boolean discriminant of §3.3. Per FUNC-STYLE-071: `Empty_Color_Profile` is `(Has_True => False, Has_S => False, Has_B => False)`. Builders (FUNC-STYLE-072..074) follow the cross-product transition table in §4.1; each call returns a fresh `Color_Profile` whose discriminant triple is the per-slot OR of the input profile's triple with the slot being added (the targeted Boolean becomes `True`, the others are carried over; the slot field for the targeted Boolean carries the new value, the others carry over from the input).

**Resolution at render time** (FUNC-STYLE-075, 076) follows the case-on-discriminant pattern of §4.3's `Resolve_Profile`:

- **No upsampling (FUNC-STYLE-075).** Within each populated discriminant triple, the highest defined slot S such that `Level(S) <= Capabilities.Color` wins. Emit unchanged.
- **Downsampling priority (FUNC-STYLE-076).** If no populated slot satisfies the above (every defined slot is strictly above `Capabilities.Color`), take the **lowest** defined slot in the triple and call `Termicap.Downsampling.Downsample` with `Target => Capabilities.Color`. The Downsample contract guarantees the result.
- **All-`False` triple (`(False, False, False)` — `Empty_Color_Profile`).** Emit `Downsampled_Color (Level => None)`; no SGR for that channel.

Hex-string parsing reuses the v1 `Hex` function (FUNC-STYLE-005 + v1 OQ-2 dual-form acceptance). No re-implementation. The hex builder wraps the parsed RGB into a fresh `Color_Profile`: the input profile's `(Has_True, Has_S, Has_B)` triple is updated to `(True, Has_S, Has_B)` and the `True_C` field is replaced by the parsed RGB value.

---

## 5. SPARK Strategy

v2 keeps the v1 stance: SPARK promotion is deferred. Specifically:

| Unit / surface | Phase 3 SPARK_Mode | Promotion candidate | Rationale |
|---|---|---|---|
| `Aclida.Style` (spec) | `On` | — | Pure declarations; tagged-private types, discriminant variants, and constants only. Helps downstream provers. |
| `Aclida.Style` (body, render path) | `Off` | No (v3+) | Calls into `Termicap.Color.Dark_Light.Detect.Detect_Theme` (SPARK_Mode Off — performs terminal I/O). The render single-case dispatcher is otherwise pure but the detection call taints the call graph. |
| `Aclida.Style.Detection_Cache` (protected object inside body) | `Off` | No (v3+) | Tasking + global state; outside SPARK Silver/Gold scope today. |
| `Resolve_Profile` helper (discriminant case) | `Off` | Silver (v3+) | Pure, bounded, total. Good candidate once we wrap anystrings concat in a SPARK-friendly buffer. Defer until v3. |
| `Adaptive_Color` builders, `Color_Profile` builders | `Off` | Silver (v3+) | Pure record manipulation, discriminant-aware. Same deferral. |

No new SPARK promotion is committed in this amendment; the v1 §5 Phase 8 candidates (Stripping, Hex) remain the prior targets. The v2 amendment **does not regress** any existing SPARK status. The Round 1 variant-record refactor (C1, C2) is SPARK-friendly: discriminant records with case-on-discriminant render and builder logic are well-understood by GNATprove; the prover can verify that every populated variant case yields a valid `Downsampled_Color`. No new tasking, no exceptions, no access types outside the protected object internals.

---

## 6. Dependencies

### Runtime

| Crate | Version pin | v2 use |
|---|---|---|
| `anystrings` | local pin (unchanged) | `String_Type` for cache key, hex input, render output. |
| `termicap`   | `^1.0.0` (unchanged) | New v2 surface used: `Termicap.Color.Dark_Light.Theme_Kind` (consumed at cache projection only — not re-exported), `Termicap.Color.Dark_Light.Detect.Detect_Theme`, `Termicap.Color.Dark_Light.Detect.Theme_Result`. All previously consumed types unchanged. |
| `umwi`       | `~0.1.0` (unchanged) | Unchanged. |
| `aclida_common` | local | `Results` instantiations for `Color_Profile_Result`. |
| `sparklib`, `functional`, `distance`, `vaton` | unchanged | No new direct use. |

### Termicap coordination (Round 3 — no upstream change required)

Round 3 (2026-06-03) settles `Background_Mode` ownership: `aclida_style` declares it **natively** as `type Background_Mode is (Unknown, Dark, Light);` (§3.1). Termicap's `Theme_Kind` is not re-exported by the public surface; it is consumed only at the cache projection boundary inside the body, where `Detect_Theme`'s `Theme_Result` is projected into the native enum via the FUNC-STYLE-064 table (§4.4 step 6).

The pinned termicap source at `libs/style/alire/cache/pins/termicap_bb43f2cf/src/termicap-color-dark_light.ads` provides (unchanged):

```ada
--  In Termicap.Color.Dark_Light
type Theme_Kind is (Dark, Light);   --  binary; no Unknown literal
```

**Detection routine:** `Termicap.Color.Dark_Light.Detect.Detect_Theme (Timeout_Ms : Natural := 1_000) return Theme_Result` — already exported by the pinned termicap; no upstream change.

**Theme_Result projection:** `Theme_Result (Success : Boolean := False)` carries either `Theme : Theme_Kind` (when `Success`) or `Error : Detect_Error` (when not). The cache (§4.4 step 6) projects the result into a `Background_Mode` literal directly:

```
Theme_Result (Success => True,  Theme => Dark)   →  Background_Mode'(Dark)
Theme_Result (Success => True,  Theme => Light)  →  Background_Mode'(Light)
Theme_Result (Success => False, Error => <any>)  →  Background_Mode'(Unknown)
```

**No upstream change is required for Phase 3 to begin.** The Round 1 plan to extend termicap with a ternary `Background_Mode` enum is withdrawn; the projection lives entirely inside `aclida_style`. The Round 2 `Theme_Outcome (Detected : Boolean)` wrapper is also dropped — the native `Unknown` literal supersedes it.

**Sdoc alignment.** The sdoc `FUNC-STYLE-060` STATEMENT already describes `Background_Mode` as `(Dark, Light, Unknown)`. The earlier Round 2 sdoc-divergence flag is **resolved** by Round 3 — both layers now agree on the ternary enum. The only sdoc edit recommended (out of scope for this Round 3 tech-spec patch) is a small wording change: `adaptive.sdoc` line 134 currently writes `subtype Background_Mode is Termicap.Color.Dark_Light.Background_Mode;` (a Round 1 artefact written before termicap was confirmed to lack the enum); that line should be revised to declare a native enum (no subtype). The change is text-only; no UID assignments shift.

### Build-time

- `alr` only (project-wide; no direct `gprbuild`). Unchanged.
- `gnatprove` not invoked in Phase 3 of v2 (SPARK promotion deferred).

### Reverse dependencies (downstream)

- Other future consumers (`aclida_layout`, `aclida_prompts`, `aclida_progress`) inherit the v2 surface trivially via the same single `Aclida.Style` package.
- Callers who want a semantic palette (formerly served by Feature D's `Theme`) compose their own record around `Aclida.Style.Adaptive_Color` — see §9.3 for the user-side cookbook.

No circular dependencies.

---

## 7. Error Handling

The crate remains library code: **no exceptions across the package boundary** (`libs/style/src/AGENTS.md`, ada-conventions skill).

| Failure mode | v2 strategy | Caller observation |
|---|---|---|
| `Detect_Theme` fails (no TTY, OSC timeout, COLORFGBG absent) | Cache populates with `Mode => Unknown` (FUNC-STYLE-064 third row). | `Render` selects the `Style_Type.Unknown_Background_Fallback` profile (default Light). Output is a normal styled string. |
| `Adaptive_Color` resolved against `Capabilities.Color = None` | The Channel_Adaptive case resolves to a `Color_Profile`, then `Resolve_Profile` emits Level=None for `Capabilities.Color = None` (FUNC-STYLE-023(d) carried over from v1). | Output is plain text with attribute SGR only. |
| Channel previously written as Literal/Profile, then re-written with Adaptive | The setter overwrites the channel: the new variant is `Channel_Adaptive`. Adaptive wins per FUNC-STYLE-089B; the precedence rule is satisfied by construction. | Render emits adaptive-resolved colors. |
| Hex parsing failure inside `With_True_Color (Color_Profile; Hex_String)` | Returns `Color_Profile_Result.Err (String_Error)` — the v1 `Hex_Result` error type wrapped. | Caller pattern-matches on the Result. |
| Multiple successive setter calls on the same channel | Last call wins: each setter constructs a fresh `Color_Channel` with the appropriate `Kind`. | Expected — variant-record setter semantics. |
| Concurrent `Render` calls during first detection | Protected object serialises; only the first writer populates; later callers read the populated value. | No exception; output is correct on all threads. |
| `Refresh_Background_Cache` called concurrently with `Render` | Protected guard serialises; the call between cache clear and next `Render` may produce a slightly different result, which is the intended behaviour. | Caller-visible only via the next `Render`. |
| `Set_Background_Detection_Strategy` switched mid-process | Protected guard serialises the strategy mutation with cache reads; subsequent adaptive `Render` calls observe the new strategy. Switching to `Always_Check` does NOT clear the cache (use `Refresh_Background_Cache` for that). | Caller-visible only via the next `Render`. |
| `Detect_Theme` succeeds and returns `Theme_Kind = Dark` or `Light` | Projected at §4.4 step 6 to `Background_Mode'(Dark)` or `Background_Mode'(Light)`; cache stores it; render selects the matching adaptive branch (`Dark_Profile` or `Light_Profile`) without consulting the fallback. | Output matches the detected mode. |
| `Detect_Theme` returns `Theme_Result (Success => False)` | Projected at §4.4 step 6 to `Background_Mode'(Unknown)`; cache stores it; render selects `Style.Unknown_Background_Fallback` (a `Background_Mode` value, defaulting to `Light`; passing `Unknown` as the fallback itself is treated as `Light` per FUNC-STYLE-091). | Output matches the configured fallback. |

**No new `Result` types beyond `Color_Profile_Result`.** `Render` remains total per FUNC-STYLE-089 (FUNC-STYLE-099, the Theme totality req, is removed with Feature D — its content is subsumed by FUNC-STYLE-089's general adaptive totality argument applied through `Resolve_Profile`).

---

## 8. Open Questions (pre-Phase-3)

All six pre-Round-2 open questions are resolved by the Round 2 revision (2026-06-01):

| ID | Round 2 disposition |
|---|---|
| OQ-V2-1 | **Resolved (Round 3 amended 2026-06-03).** `Termicap.Color.Dark_Light.Detect.Detect_Theme` is THE detection routine. `Background_Mode` is a **native** `aclida_style` enumeration `type Background_Mode is (Unknown, Dark, Light);` (§3.1). Termicap's binary `Theme_Kind` is consumed only at the cache projection in §4.4 step 6; the projection table is documented in §6 (Termicap coordination). No termicap upstream change required. The Round 2 `Theme_Outcome (Detected : Boolean)` wrapper is dropped — the native `Unknown` literal supersedes it. Sdoc / tech-spec alignment is restored; the only outstanding sdoc edit is a small wording fix to `adaptive.sdoc` line 134 (drop the subtype wording, declare native enum) — see §6 sdoc-alignment note. |
| OQ-V2-2 | **Resolved.** Configurable strategy: `Background_Detection_Strategy is (Cached_With_Auto_Invalidation, Always_Check)`, default `Cached_With_Auto_Invalidation`, mutable via `Set_Background_Detection_Strategy` (§4.1, §4.4). `Refresh_Background_Cache` preserved as explicit-nuke API. |
| OQ-V2-3 | **Resolved.** Cache state lives on a package-private `protected` object in the body. Procedures only — no entry barriers (none of the operations block). Protected interface documented in §4.4 (`Snapshot`, `Install`, `Reset`, `Set_Strategy`, `Get_Strategy`). |
| OQ-V2-4 | **Deferred to Phase 4 (spec-to-test).** Confirm via golden tests in Phase 4 (§11). |
| OQ-V2-5 | **Deferred to Phase 4 (spec-to-test).** Confirm structural equality behaviour with a dedicated test in Phase 4 (§11). |
| OQ-V2-6 | **Deferred to Phase 4 (spec-to-test).** Enumerate the full matrix `(Has_True × Has_S × Has_B) × Capabilities.Color × Background_Detection_Strategy × Background_Mode` in the Phase 4 test plan (§11). |

**Total OQ count in §8: 0.**

(Two former OQs — Round 0 OQ-V2-6 "`With_Theme` precedence" and OQ-V2-7 "`Theme_Fg` vs `Foreground_Adaptive_Color`" — were removed with Feature D in Round 1.)

---

## 9. Framework Survey delta

This section extends v1 §9 with the v2-specific lessons from Lipgloss.

### 9.1 Lipgloss `AdaptiveColor`

```go
lipgloss.AdaptiveColor{Light: "#000000", Dark: "#FFFFFF"}
style.Foreground(lipgloss.AdaptiveColor{...})
```

Each slot is a **bare string** parsed at render time. Lipgloss resolves Light/Dark via `termenv.HasDarkBackground()` and falls back implicitly to the Light branch when detection fails.

Aclida v2 mapping:

| Lipgloss | Aclida v2 |
|---|---|
| Bare `Light`/`Dark` color string | `Color_Profile` with up to three explicit per-level slots (richer; supports per-capability overrides). |
| Implicit `HasDarkBackground() == false` on detection failure | Explicit `Unknown_Background_Fallback : Background_Mode := Light`, configurable per `Style_Type` (FUNC-STYLE-091). |
| No diagnostic Result for malformed colors | `Color_Profile_Result` for hex builder (FUNC-STYLE-073). |
| Package-global mutable color profile | Local mutable detection cache only; no global color profile state. |

**Aclida tighter than Lipgloss:** per-channel adaptive overload is one of four `With_Foreground`/`With_Background` overloads, disambiguated by Ada types (RGB, Color_Index_256, Color_Profile, Adaptive_Color). Lipgloss takes a generic `Color` interface and parses at render time.

### 9.2 Lipgloss `CompleteColor`

```go
lipgloss.CompleteColor{TrueColor: "#FF0000", ANSI256: "124", ANSI: "1"}
```

Lipgloss requires **all three** levels. Aclida `Color_Profile` makes each slot **independently optional** (FUNC-STYLE-070), with explicit no-upsampling (FUNC-STYLE-075) and downsampling-priority (FUNC-STYLE-076) rules. This is broader than Lipgloss but designed to be a strict superset semantically: a Lipgloss `CompleteColor` is representable as a `Color_Profile` whose discriminant triple is `(True, True, True)` with all three slot fields populated.

### 9.3 Theme palettes — removed from v2 (Round 1 review)

Theme palette support was REMOVED from v2 by the Phase 2 Round 1 review on 2026-06-01. The framework survey for theme palette idioms remains relevant as context for the removal decision:

| Framework | Theme palette equivalent | Notes |
|---|---|---|
| Lipgloss (Go) | None first-class; idiomatic user-defined struct of `AdaptiveColor` values. | Users hand-roll a Go struct around `lipgloss.AdaptiveColor`. |
| Chalk (JS) | Package-global `chalk.level` plus user-defined helpers. | No structured semantic-slot type. |
| Rich (Python) | `Theme` class with named styles (not just colors); supports inheritance via TOML files. | More elaborate than what Aclida would have offered; Rich's Theme carries full Style values. |
| Picocli (Java) | None. | — |
| termenv (Go) | Color profile + dark-bg query; no palette type. | Detection layer only, as termicap is to Aclida. |

**Aclida v2 decision (Round 1 review):** users compose their own record types around `Aclida.Style.Adaptive_Color`. The canonical Ada idiom for a semantic palette:

```ada
with Aclida.Style; use Aclida.Style;

package My_App.Palette is
   type My_Palette is record
      Fg, Bg, Accent, Error, Warning, Success : Adaptive_Color;
   end record;

   App_Palette : constant My_Palette :=
     (Fg      => Adaptive_Color_For (Common => Fg_Profile),
      Bg      => Adaptive_Color_For (Common => Bg_Profile),
      Accent  => Adaptive_Color_For (Light => Accent_L, Dark => Accent_D),
      Error   => Adaptive_Color_For (Common => Error_Profile),
      Warning => Adaptive_Color_For (Common => Warning_Profile),
      Success => Adaptive_Color_For (Common => Success_Profile));
end My_App.Palette;
```

The user pulls slots out of the palette and uses them with the standard `With_Foreground (Adaptive_Color)` overload (FUNC-STYLE-084). This matches the Lipgloss / Go-idiomatic pattern and avoids putting non-color policy (semantic role naming, slot extensibility, theme merge semantics) into the styling crate.

Phase 2 reviewer's rationale (2026-06-01): "I do not find the usefulness of Theme type, I think you can remove it. Users can roll their own record for warning/success/etc." The Aclida v2 stance: the styling crate provides the *primitive* (`Adaptive_Color`); semantic palettes are application code.

### 9.4 Pitfall observed: detection caching strategies

- Lipgloss / termenv cache the dark-bg query in package globals.
- Rich queries on demand each `console.print`.
- chalk has no detection — relies on env vars.

Aclida v2 takes a third option: **lazy, body-local, thread-safe, explicit-refresh**. This is closer to Lipgloss/termenv than to Rich but keeps the mutable state inside the body of a single package (no `lipgloss.SetColorProfile`-style global mutator). The departure from v1's referential transparency (§1 "Departure from v1") is the cost we accept; in exchange we avoid pushing detection cost onto every `Capabilities.Get` call.

### 9.5 What v2 adopts / rejects

| From | What v2 adopts |
|---|---|
| Lipgloss `AdaptiveColor` | Per-slot Light/Dark pairing. |
| Lipgloss `CompleteColor` | Per-capability color override (broadened to optional slots; encoded via the §3.3 three-Boolean discriminant). |
| Lipgloss implicit-Light-on-detection-failure | Default fallback = Light, but **made configurable** (FUNC-STYLE-091). |
| Variant records (Ada idiom) | Channel storage and Color_Profile representation are discriminant variants, not Has_*+value pairs (Round 1 refactor). |

| Reject | Reason |
|---|---|
| Lipgloss bare-string color slots | Replaced by typed `Color_Profile`; preserves FUNC-STYLE-007 invariant. |
| Lipgloss package-global color profile mutation | Replaced by `Refresh_Background_Cache` (single sanctioned mutation). |
| Rich Theme class (attribute-bearing semantic palette) | Out of scope (Round 1); attribute composition stays in `Merge`. Users hand-roll their own palette record around `Adaptive_Color`. |
| Mandatory three-level `CompleteColor` | Replaced by optional slots + no-upsampling rule + three-Boolean discriminant. |
| Round 0's Has_*_Adaptive / Has_*_Profile / Has_Foreground / Has_Background boolean tier on Style_Type | Replaced by the §3.2 `Color_Channel` variant (Round 1). |
| Round 0's (Has_True_Color, True_Color, …) sextuple on Color_Profile | Replaced by Round 1's 8-variant `Profile_Slots`, then by Round 2's three Boolean discriminants `(Has_True, Has_S, Has_B)`. |

---

## 10. Traceability

All 27 v2 UIDs are mapped to one or more sections.

| Requirement | Addressed by |
|---|---|
| FUNC-STYLE-060 (`Background_Mode` ternary enum, native to aclida_style) | §3.1, §6 (termicap coordination) |
| FUNC-STYLE-061 (lazy detection cache, no `Terminal_Capabilities` modification) | §4.4, §3.1 |
| FUNC-STYLE-062 (Unknown fallback default Light, no exception) | §4.3 (`Resolve_Adaptive`), §3.2, §7 |
| FUNC-STYLE-063 (`Current_Background_Mode` accessor) | §4.1 |
| FUNC-STYLE-064 (termicap delegation, cache key composition) | §4.4 cache-key listing |
| FUNC-STYLE-070 (`Color_Profile` value type, three optional slots) | §3.1, §3.3 (three-Boolean discriminant), §4.5 |
| FUNC-STYLE-071 (`Empty_Color_Profile` constant) | §3.1, §4.1 (= all-False discriminant triple `(False, False, False)`) |
| FUNC-STYLE-072 (True-color slot builders, two overloads) | §4.1 transition table |
| FUNC-STYLE-073 (Hex slot builder + `Color_Profile_Result`) | §3.1, §4.1, §4.5 |
| FUNC-STYLE-074 (256-color slot builder; 16-color via subtype) | §4.1 |
| FUNC-STYLE-075 (no-upsampling resolution rule) | §4.3 `Resolve_Profile` three-Boolean cross-product dispatch, §4.5 |
| FUNC-STYLE-076 (downsampling fallback rule) | §4.3 `Resolve_Profile` three-Boolean cross-product dispatch, §4.5 |
| FUNC-STYLE-077 (`With_Foreground (Color_Profile)` third overload) | §4.1 |
| FUNC-STYLE-078 (`With_Background (Color_Profile)` third overload) | §4.1 |
| FUNC-STYLE-079 (Style_Type record extension for Profile fields) | §3.2 (encoded as the Channel_Profile variant) |
| FUNC-STYLE-080 (`Adaptive_Color` value type) | §3.1, §3.4 |
| FUNC-STYLE-081 (`Adaptive_Color_For (Common)` constructor) | §4.1 |
| FUNC-STYLE-082 (`Adaptive_Color_For (Light, Dark)` constructor) | §4.1 |
| FUNC-STYLE-083 (single-color inputs via degenerate `Color_Profile`) | §4.1, §4.5 |
| FUNC-STYLE-084 (`With_Foreground (Adaptive_Color)` fourth overload) | §4.1, §3.2 (Channel_Adaptive variant) |
| FUNC-STYLE-085 (`With_Background (Adaptive_Color)` fourth overload) | §4.1, §3.2 (Channel_Adaptive variant) |
| FUNC-STYLE-086 (Render two-phase resolution: mode → profile → SGR) | §4.3 algorithm |
| FUNC-STYLE-087 (Unknown fallback via `Style_Type.Unknown_Background_Fallback`) | §4.3 `Resolve_Adaptive`, §3.2 |
| FUNC-STYLE-088 (Style_Type private record extension for v2; logical field set) | §3.2 (variant satisfies logical intent — see Reconciliation note) |
| FUNC-STYLE-089 (Render totality on Adaptive path) | §4.3 closing paragraph, §7 |
| FUNC-STYLE-089B (Adaptive > Profile > literal precedence — structural via variant) | §3.2 Channel_Kind ordering, §4.3 single-case dispatch |
| FUNC-STYLE-091 (`With_Unknown_Background_Fallback` builder) | §4.1, §3.2 |

**Coverage check: 27 unique UIDs cited. All 27 v2 UIDs covered (Feature A: 5; Feature B: 10; Feature C: 11 [includes 089B]; surviving 091: 1). Feature D UIDs FUNC-STYLE-090, 092..099 were removed by the Round 1 review (2026-06-01) and are no longer part of v2 scope; the §10 row count drops accordingly from 35 to 27.**

---

## 11. Test Strategy preview

(Not a substitute for the Phase-3 test plan. AUnit, separate Alire crate at `libs/style/tests/`.)

**Phase 3 acceptance criteria (§13) drive the test selection:**

- **Cache lifecycle tests:**
  - First `Render` triggering `Adaptive_Color` populates the cache; second call uses cached value (verifiable by mocking `Detect_Theme` and asserting call count).
  - `Refresh_Background_Cache` clears state; next adaptive `Render` re-detects.
  - Concurrent `Render` calls from N tasks produce identical output; `Detect_Theme` is called exactly once (protected-object invariant).

- **Variant-channel render correctness:**
  - For each Background_Mode ∈ {Dark, Light, Unknown} × each Color_Level ∈ {None, Basic_16, Extended_256, True_Color} × each `Color_Channel.Kind` ∈ {None, Literal, Profile, Adaptive}, assert the resolved SGR byte sequence matches a golden file.
  - Precedence test: a Style with `With_Foreground (RGB)` then `With_Foreground (Color_Profile)` then `With_Foreground (Adaptive_Color)` emits the adaptive-resolved color (the final write wins, channel.Kind = Channel_Adaptive).

- **`Color_Profile` discriminant transitions:**
  - All 24 entries of the §4.1 transition table (8 input discriminant triples × 3 add operations T/S/B) are exercised; each transition's resulting discriminant triple and slot field values are asserted.
  - No-upsampling: `(False, True, False)` discriminant triple (only the 256-color slot populated), terminal = TrueColor → emits 256-color SGR (`38;5;N`).
  - Downsampling: `(True, False, False)` discriminant triple (only the True_Color slot populated), terminal = Basic_16 → calls `Downsample`, emits 16-color SGR.
  - Empty: `(False, False, False)` discriminant triple (`Empty_Color_Profile`) → no color SGR for that channel.

- **Adaptive resolution:**
  - For each (Background_Mode × Unknown_Background_Fallback) combination, render with an `Adaptive_Color` and assert the selected branch matches `Resolve_Adaptive`'s case table.

- **Fallback behavior:**
  - `Detect_Theme` returns `(Success => False)` (simulated): cache stores `Unknown`; render selects `Style.Unknown_Background_Fallback` (Light by default).
  - `With_Unknown_Background_Fallback (S, Dark)` then render with Unknown: render selects Dark_Profile.

- **Totality / regression invariants:**
  - For 1000 randomly-generated `(Style_Type, Text, Capabilities)` triples (FUNC-STYLE-089): `Render` produces a valid `String_Type` and never raises.
  - v1 invariants preserved: `Strip_Ansi (Render (S, T, Caps)) = T` for any v1-shaped Style.
  - A `Default_Style`-equivalent style (Foreground.Kind = Channel_None, Background.Kind = Channel_None, all attributes False) renders byte-identically to v1.

- **Cross-version compatibility:**
  - Every v1 golden test (from v1 §11) continues to pass with v2 code.

- **API surface tests:**
  - Compile-time check: `With_Foreground` has exactly 4 overloads (RGB, Color_Index_256, Color_Profile, Adaptive_Color). Same for `With_Background`.
  - All builders return by value (no `in out`).
  - No `Theme` type, no `With_Theme`, no `Theme_*_Slot` accessors exist in the public surface (compile-time absence verifiable by `grep`).

- **Deferred OQs (Round 2) — Phase 4 test items:**
  - **OQ-V2-4 (SGR byte ordering).** For every Style with both foreground and background carrying `Adaptive_Color`, assert the rendered SGR sequence preserves the v1 ordering `attributes ; fg ; bg` — confirmed by byte-for-byte golden comparison against a v1 fixture style projected through the v2 path. No public API change is involved; this is a regression guard.
  - **OQ-V2-5 (`Adaptive_Color` equality / hash).** Phase 4 tests rely on Ada's default structural equality `=` for `Color_Profile` (three-Boolean discriminant) and `Adaptive_Color` (record of two `Color_Profile` fields). The test plan MUST include: (i) reflexivity (`X = X`); (ii) commutativity (`X = Y` ↔ `Y = X`); (iii) the round-trip "two builder chains yielding the same logical slot set compare equal" (e.g., `With_Color_256 (Empty, V) = With_Color_256 (Empty, V)`); (iv) the negative "two builder chains yielding different discriminants compare unequal". If a hash function is needed for any future container use, Phase 4 introduces a dedicated subprogram rather than relying on `'Image` — flagged but deferred.
  - **OQ-V2-6 (full combination matrix).** Phase 4 enumerates the full Cartesian product `(Has_True × Has_S × Has_B) × Capabilities.Color × Background_Detection_Strategy × Background_Mode` and verifies the rendered byte sequence for each cell against a golden file. Cardinality: 8 × 4 × 2 × 2 = 128 base cells per channel; multiplied across (Foreground, Background) channel positions plus the (Channel_Adaptive vs Channel_Profile vs Channel_Literal vs Channel_None) source kinds the matrix is bounded but large — the test harness MUST generate the golden files from a single oracle helper rather than authoring 128+ fixtures by hand.

---

## 12. Migration / Compatibility (v1 → v2)

**Existing v1 callers do not need to change anything.** Every v1 surface is preserved verbatim:

- `With_Foreground (RGB)` and `With_Foreground (Color_Index_256)` continue to compile and produce identical byte output. Internally each constructs a `Color_Channel` with `Kind => Channel_Literal`. v2 adds two more overloads (Color_Profile, Adaptive_Color); Ada disambiguates by parameter type.
- `Render` signature is byte-identical to v1. A `Style_Type` with both channels at `Channel_None` and all attributes False renders byte-identically to v1 (Channel_None case in §4.3).
- `Default_Style` has the same observable value; new variant representation defaults to all-`Channel_None`.
- `Hyperlink`, `Try_Hyperlink`, `Strip_Ansi`, `Visible_Width`, `Hex`, named-color constants — all unchanged.
- `Merge` is extended per §4.2; v1 inputs produce v1 results.

**The one observable behavioural change** is the §1 "Departure from v1": rendering a Style **that includes an `Adaptive_Color` value** (Channel_Adaptive variant) is no longer referentially transparent in `Capabilities`. Pure-v1 styles (Channel_None / Channel_Literal only) remain fully referentially transparent.

**No breaking changes** in:
- Constants or constant values.
- Type names, package name, or visibility.
- Result instantiations.
- ANSI byte output for v1 styles.

**Documentation migration:** Callers wanting adaptive styling for the first time will follow the v1 → v2 cookbook:
1. Build a `Color_Profile` via `Empty_Color_Profile` and the slot builders (transition table in §4.1).
2. Wrap in `Adaptive_Color_For (Common => …)` if no light/dark differentiation needed, otherwise `Adaptive_Color_For (Light => …, Dark => …)`.
3. Pass to `With_Foreground` / `With_Background`.
4. Optionally `With_Unknown_Background_Fallback (S, Dark)` if the application targets a known-dark default.

Callers wanting a semantic palette (warning / success / error coloring) compose their own record around `Adaptive_Color` — see §9.3 for the canonical pattern. The styling crate intentionally does not ship a `Theme` type.

---

## 13. Phase 3 Acceptance Criteria

The `.ads` / `.adb` files produced in Phase 3 will be considered conformant when:

1. The single `Aclida.Style` package exposes exactly:
   - The unchanged v1 surface.
   - The native `Background_Mode` enumeration (`(Unknown, Dark, Light)`), `Current_Background_Mode`, `Refresh_Background_Cache`.
   - `Color_Profile` (private; three Boolean discriminants per §3.3 — Phase-3-renamed identifiers per coding style) + `Empty_Color_Profile` + `Color_Profile_Result` + all builders from §4.1.
   - `Adaptive_Color` (tagged private) + `Empty_Adaptive_Color` + both `Adaptive_Color_For` overloads.
   - Fourth `With_Foreground` and `With_Background` overloads taking `Adaptive_Color`.
   - Third `With_Foreground` / `With_Background` overloads taking `Color_Profile`.
   - `With_Unknown_Background_Fallback`.
   - `Channel_Kind` enumeration (public; used as the discriminant of the private `Color_Channel` variant; exposed for tooling/test purposes).
2. The private record of `Style_Type` matches §3.2 literal Ada code field-for-field, including the `Color_Channel` discriminant variant for both `Foreground` and `Background` and the `Unknown_Background_Fallback` field.
3. The private record of `Color_Profile` matches §3.3 literal Ada code: three Boolean discriminants `Has_True`, `Has_S`, `Has_B` (or the Phase-3-renamed equivalents per coding style — see §3.3 placeholder notice), each gating one slot field. No `Profile_Slots` enumeration appears in the spec.
4. **No `Has_*` boolean exists in the private record of `Style_Type` or `Color_Profile`.** Verifiable by grep.
5. **No `Theme` type, no `With_Theme`, no `Theme_*_Slot` accessor exists in any part of the package.** Verifiable by grep.
6. `alr build` (debug and release) succeeds with no warnings under `-gnatwa -gnatyM120 -gnat2022`.
7. The aclida_style detection cache is a protected object in the body, populated lazily on first adaptive `Render`, and is the **only** package-private mutable state.
8. `Render` does NOT call `Termicap.Color.Dark_Light.Detect.Detect_Theme` for a `Style_Type` with both channels' Kind /= `Channel_Adaptive`. Verifiable by mock + call count.
9. The precedence chain Adaptive > Profile > Literal > None is enforced by the §3.2 discriminant ordering and the §4.3 single-case dispatch; there is no parallel boolean tier anywhere.
10. No exception path crosses the package boundary on any of the 1000-tuple random test (FUNC-STYLE-089).
11. The v1 invariants (Strip round-trip, Visible_Width preservation, single combined SGR) hold for any v1-shaped style.
12. `Refresh_Background_Cache` exists, is documented, and is the only public side-effecting subprogram.
13. Termicap coordination (OQ-V2-1, Round 3 amended): `Background_Mode` is a **native** `aclida_style` enumeration `type Background_Mode is (Unknown, Dark, Light);` — not a subtype of any termicap type. Termicap's binary `Theme_Kind` is consumed only at the §4.4 step-6 cache projection. No `Theme_Outcome` wrapper exists in the spec or body. No termicap upstream change is required.
14. v1 golden tests pass unchanged.
15. New v2 golden tests (matrix from §11) pass.

---

## 14. References

- v1 peer document: `docs/tech-specs/styled-output.md` (Approved 2026-05-11).
- v2 sdoc inputs:
  - `docs/requirements/02-functional/style/adaptive.sdoc` (Features A and C — FUNC-STYLE-060..064, 080..089B; surviving FUNC-STYLE-091; Feature D / FUNC-STYLE-090, 092..099 removed Round 1).
  - `docs/requirements/02-functional/style/color.sdoc` (Feature B — FUNC-STYLE-070..079 Approved).
- Canonical spec: `existing/frameworks-analysis/aclida_terminal_libs_spec.md` §5.
- Roadmap entry: `existing/frameworks-analysis/roadmap.json` → `STYLED-OUTPUT`.
- termicap public types (pinned at `libs/style/alire/cache/pins/termicap_bb43f2cf/`):
  - `src/termicap-color-dark_light.ads` — `Theme_Kind (Dark, Light)`, `LUMINANCE_THRESHOLD = 128`, `Luminance`, `Classify_Theme`, `Is_Dark`, `Is_Light`. Round 3 (2026-06-03) confirms `aclida_style` consumes `Theme_Kind` only at the §4.4 cache projection; `Background_Mode` is a native `aclida_style` enumeration `(Unknown, Dark, Light)`, not a subtype. The Round 1 plan to add `Background_Mode (Dark, Light, Unknown)` upstream is withdrawn.
  - `src/termicap-color-dark_light-detect.ads` — `Theme_Result (Success : Boolean := False)`, `Detect_Theme`, `MAX_TIMEOUT_MS = 30_000`.
  - `src/termicap-capabilities.ads` — `Terminal_Capabilities` (no `Background_Mode` field, unchanged in v2).
  - `src/termicap-downsampling.ads` — `RGB`, `Color_Index_16`, `Color_Index_256`, `Downsampled_Color`, `Downsample` overloads.
- Lipgloss reference (Go): `github.com/charmbracelet/lipgloss` — `AdaptiveColor`, `CompleteColor`, package-global color profile.
- Project Ada conventions: `.opencode/skills/ada-conventions/SKILL.md`.
- Crate-local conventions: `libs/style/src/AGENTS.md`.
- Related ADRs: ADR-0003 (SPARK Gold target informs §5), ADR-0006 (generic string abstraction informs the `String_Type` cache-key field), ADR-0011 (polymorphic argument hierarchy — informs the variant-record idiom adopted in §3.2 / §3.3).
