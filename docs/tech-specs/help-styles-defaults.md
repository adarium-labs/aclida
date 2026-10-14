# Technical Specification: Default Help Styles & Color Palette for Aclida.Defaults

**Requirements:** (none — UX feature, no FUNC-* UIDs)
**Date:** 2026-06-05
**Status:** Draft

> **Amendment 2026-10-11 (config-v2, ADR-0037 accepted, gate answer A6):** the
> process-global `Aclida.Defaults.Help_Styles` variable is withdrawn. The help
> palette becomes `Aclida.CLI.Help.Help_Styles`, set per root
> (`Set_Help_Styles`) and copied into the help document at build. The error
> roles move to `Aclida.CLI.Errors.Error_Styles`, an explicit parameter of
> `Format_Error_Color`. `Error_Hint`, `Suggestion_Invalid`, `Example_Code` and
> `Hyperlink` are removed. The palette *values* below stand. §3.3 (D2) and
> §4.3 are superseded by `docs/tech-specs/config-v2.md` §3.7 / §4.7.

**Revision History:**
- 2026-06-05 Round 0 — Initial draft (16-field palette, four adaptive fields).
- 2026-06-05 Round 1 — Revisions after review against `existing/help-color-analysis/SYNTHESIS.md`:
  added `Required_Marker` field (17 total); switched `Literal` to Bold + Bright_Blue,
  `Placeholder` to Italic + Bright_Magenta, `Argument_Name` to Bright_Magenta
  (Cliffy precedent per user direction); switched `Deprecated_Annotation` to
  Bold + Red (user choice); dropped adaptive variants on Literal and
  Deprecated_Annotation (saturated colours legible on both backgrounds); added
  inline-markup out-of-scope clause to §1; added OQ-HSD-7 (Color_Choice enum),
  OQ-HSD-8 (type placement), OQ-HSD-9 (Required_Marker adaptivity); §9 now
  delegates to SYNTHESIS.md.

## 1. Overview

This tech-spec defines a default help-output color palette and a small layout-constant addition for `Aclida.Defaults`. It introduces one new public record (`Help_Styles_Configuration`), one factory function (`Default_Help_Styles`), one runtime-overridable variable (`Help_Styles`), and one layout constant (`Default_Wide_Terminal_Width = 100`). It does **not** change any existing API.

Two design pillars carried over from the cross-framework survey (see §9):

- **Colored-by-default with auto-detection.** `Aclida.Style.Render` already honors `Termicap.Capabilities` and respects `NO_COLOR` / `CLICOLOR` via the termicap override layer (cited in `docs/tech-specs/styled-output-v2.md` §4.4 last paragraph). Aclida.Defaults therefore exposes *styled* defaults; capability gating is delegated. No `Color_Enabled : Boolean` flag is needed in `Help_Styles_Configuration` (D1).
- **Adaptive light/dark palettes.** Where mode matters (literals, deprecated annotations, suggestion-for-invalid), the palette uses `Aclida.Style.Adaptive_Color_For (Light, Dark)`. Where it does not (errors render correctly on both backgrounds), plain literal colors are used (D3).

The tech-spec extends the existing runtime-override surface established by `docs/tech-specs/unified-defaults-config.md`: it mirrors the precedent of the existing `Config : Defaults_Configuration` mutable package-level variable with a parallel `Help_Styles : Help_Styles_Configuration := Default_Help_Styles` (D2).

**In scope:** the 16-field palette record, the `Default_Help_Styles` factory, the mutable `Help_Styles` variable, one layout constant (D5), and the contract that all help rendering MUST funnel through `Aclida.Reflow` primitives (D6).

**Out of scope:** changing `Aclida.Style` or `Aclida.Reflow`; introducing a `NO_COLOR` flag inside `Aclida.Defaults`; adding theme presets beyond the single hybrid palette; modifying the help pipeline (`docs/tech-specs/help-pipeline-redesign.md`) — only the renderer's call sites consume these styles. Picocli-style inline markup (`@|style text|@` syntax for in-string styling) is also out of scope — defer per existing/help-color-analysis/SYNTHESIS.md §6.8.

## 2. Affected Packages

| Unit | Change | Purpose |
|---|---|---|
| `Aclida.Defaults` (`libs/cli/src/aclida-defaults.ads`) | **Extended** | Adds `Help_Styles_Configuration`, `Default_Help_Styles`, `Help_Styles`, `Default_Wide_Terminal_Width`. New `with Aclida.Style;` clause. |
| `Aclida.Defaults` (`libs/cli/src/aclida-defaults.adb`) | **Extended** | Body of `Default_Help_Styles` builds the 16-field palette using `Aclida.Style` builders. |
| `Aclida.CLI.Help.Renderer` (consumer, future) | **No change in this spec** | Will read `Aclida.Defaults.Help_Styles` and call `Aclida.Style.Render` per section / annotation / option-name during default-renderer dispatch (`docs/tech-specs/help-pipeline-redesign.md` §4.3.1). |

**Dependency direction (Aclida.Defaults v2):**

```mermaid
flowchart TD
    Cli["aclida_cli (consumer)"] --> Defaults["Aclida.Defaults"]
    Defaults --> Style["Aclida.Style (Style_Type, Color_Profile, Adaptive_Color, builders)"]
    Defaults --> Reflow["Aclida.Reflow (consumer contract, see §4.4)"]
    Defaults -->|"transitive via Aclida.Style"| Caps["Termicap.Capabilities"]
    Defaults -->|"transitive via Aclida.Style"| Down["Termicap.Downsampling"]
    Defaults -->|"transitive via Aclida.Reflow / Aclida.Style"| Umwi["Umwi"]
```

No new Alire crates. No subdirectories. Per `libs/style/src/AGENTS.md` and `libs/reflow/src/AGENTS.md`, the work is purely additive to a flat `src/`.

## 3. Type Design

### 3.1 `Help_Styles_Configuration` record

A flat record of seventeen `Aclida.Style.Style_Type` fields, one per semantic role used by the help renderer. Field order matches the natural reading order of help output (header → usage → option name → metavar → annotations → error path → hyperlink). All fields default to `Aclida.Style.Default_Style` (plain text); `Default_Help_Styles` populates them with the palette.

| # | Field | Default style | Rationale |
|---|---|---|---|
| 1 | `Section_Header` | Bold + Underline | Clap-rs `header`; picocli `headerHeading`. Mode-independent. |
| 2 | `Usage_Prefix` | Bold | Literal word "Usage:" — clap-rs `usage`, picocli usage heading. |
| 3 | `Literal` | Bold + Bright_Blue | Option flag names `--help`, `-v`. Cliffy precedent (brightBlue for `--verbose`/`-v`); also matches commander.js example colour scheme. Mode-independent — Bright_Blue is saturated and legible on both backgrounds, so no adaptive variant. |
| 4 | `Placeholder` | Italic + Bright_Magenta | Metavars `<FILE>`, `<PORT>`. Cliffy precedent (brightMagenta for argument name inside brackets); the italic carries clap-rs / picocli convention. Mode-independent. |
| 5 | `Command_Name` | Bold | Subcommand names. Picocli `commands`; clap-rs `literal`. |
| 6 | `Argument_Name` | Bright_Magenta | Positional argument rows in tables. Cliffy precedent. Mode-independent. |
| 7 | `Required_Marker` | Bold + Yellow | Marker for required options/positionals (picocli's TextTable column 1 convention; Cliffy hint "required" colour). Bold draws the eye; Yellow signals "you must supply this". |
| 8 | `Default_Annotation` | Dim | `[default: 8080]`. Click footnote convention; clap-rs `context`. |
| 9 | `Allowed_Annotation` | Dim | `Allowed: trace\|debug\|info`. Same rationale; kept separate per existing Aclida.Defaults precedent (Annotation_Allowed_* string slot already exists). |
| 10 | `Env_Annotation` | Dim | `[env: VAR]`. Same; kept separate per existing precedent. |
| 11 | `Deprecated_Annotation` | Bold + Red | `(DEPRECATED: …)`. Strong "going away" signal at the same visual weight as Error_Message — see OQ-HSD-9. Mode-independent. |
| 12 | `Error_Message` | Bold + Red | Top-line error. Picocli `errors`; clap-rs `error`. Red survives on both light and dark. |
| 13 | `Error_Hint` | `Default_Style` (plain) | "Try `prog --help`." Plain so the eye returns to the error itself. |
| 14 | `Suggestion_Valid` | Green | "did you mean `--verbose`?". Clap-rs `valid`. Green is mode-independent. |
| 15 | `Suggestion_Invalid` | Adaptive yellow (`Light => 130`, `Dark => Bright_Yellow`) | The user's typo echoed back. Clap-rs `invalid`. ADAPTIVE — yellow can wash out on light backgrounds. |
| 16 | `Example_Code` | Dim | Code blocks under "Examples:". Click `style='code'` convention. |
| 17 | `Hyperlink` | Underline | "See Also:" URLs. `Aclida.Style.Hyperlink` (OSC 8) already underlines on supporting terminals; we keep the SGR plain so OSC 8 styling drives the visual. No colour: see OQ-HSD-4. |

Concrete style construction is shown in §4.

**Adaptive-color encoding (D3, D4).** Most fields in the palette use named 16-colour constants (`Bright_Blue`, `Bright_Magenta`, `Red`, `Green`, `Yellow`) which are saturated enough to remain legible on both light and dark backgrounds without per-mode variants. Only `Suggestion_Invalid` uses `Adaptive_Color` because vanilla `Yellow` visibly washes out on light backgrounds — the same concern that ADRs around terminal theming repeatedly surface. The adaptive encoding for that single field is:

```
Adaptive_Color_For
   (Light => With_Color_256 (Empty_Color_Profile, 130),
    Dark  => With_Color_256 (Empty_Color_Profile, Bright_Yellow))
```

The renderer then applies it via `New_Style.With_Foreground (Adaptive_Color_For (...))`. At render time, `Aclida.Style.Render` consults its background-mode cache (`docs/tech-specs/styled-output-v2.md` §4.4) and selects the matching profile. The v2 default for `Aclida.Style.Style_Type` already sets `Unknown_Background_Fallback => Light` (see `libs/style/src/aclida-style.ads:827`); no explicit `With_Unknown_Background_Fallback` call is needed in `Default_Help_Styles`.

### 3.2 Layout constant (D5)

```
Default_Wide_Terminal_Width : constant := 100;
```

Sits next to the existing `Default_Terminal_Width = 80`, `Default_Indent = 2`, `Default_Definition_List_Gap = 2`, `Default_Option_Width = 24`. Renderer/Reflow callers may opt into 100 when they want clap-rs-style wide layout; the default remains 80 (OQ-HSD-3).

### 3.3 Runtime-overridable variable (D2)

```
Help_Styles : Help_Styles_Configuration := Default_Help_Styles;
```

Mirrors the existing `Config : Defaults_Configuration` pattern from `docs/tech-specs/unified-defaults-config.md`. This is the single source of truth that the renderer reads. Applications wishing to retheme call e.g. `Aclida.Defaults.Help_Styles.Error_Message := New_Style.With_Foreground (Bright_Red).With_Bold;` once at startup. See OQ-HSD-1.

## 4. Interface Design

### 4.1 Public surface (additions to `Aclida.Defaults`)

```ada
--  Per-role style table consumed by the default help renderer.
--  Every field defaults to Aclida.Style.Default_Style (plain).  Use
--  Default_Help_Styles to obtain the opinionated palette.
type Help_Styles_Configuration is record
   Section_Header        : Aclida.Style.Style_Type;
   Usage_Prefix          : Aclida.Style.Style_Type;
   Literal               : Aclida.Style.Style_Type;
   Placeholder           : Aclida.Style.Style_Type;
   Command_Name          : Aclida.Style.Style_Type;
   Argument_Name         : Aclida.Style.Style_Type;
   Required_Marker       : Aclida.Style.Style_Type;
   Default_Annotation    : Aclida.Style.Style_Type;
   Allowed_Annotation    : Aclida.Style.Style_Type;
   Env_Annotation        : Aclida.Style.Style_Type;
   Deprecated_Annotation : Aclida.Style.Style_Type;
   Error_Message         : Aclida.Style.Style_Type;
   Error_Hint            : Aclida.Style.Style_Type;
   Suggestion_Valid      : Aclida.Style.Style_Type;
   Suggestion_Invalid    : Aclida.Style.Style_Type;
   Example_Code          : Aclida.Style.Style_Type;
   Hyperlink             : Aclida.Style.Style_Type;
end record;

--  Factory returning the opinionated palette.  Function (not constant) per
--  D8 — mirrors the existing Title_*_Default functions in Aclida.Defaults
--  which already return String_Type values.  Keeps the override pattern
--  uniform with the existing Config surface.
function Default_Help_Styles return Help_Styles_Configuration;

--  Runtime-overridable palette.  Mirrors the existing
--  Config : Defaults_Configuration variable.
Help_Styles : Help_Styles_Configuration := Default_Help_Styles;

--  Opt-in wide layout constant.  Default_Terminal_Width = 80 remains the
--  baseline; callers wanting clap-rs-style 100-column layout assign this.
Default_Wide_Terminal_Width : constant := 100;
```

### 4.2 `Default_Help_Styles` body sketch

Constructed using only existing `Aclida.Style` builders. The named 16-colour constants (`Bright_Blue`, `Bright_Magenta`, `Yellow`, `Red`, `Green`, `Bright_Yellow`) live in `Aclida.Style` and have type `Termicap.Downsampling.Color_Index_16` — verified at `libs/style/src/aclida-style.ads:663–682`.

```ada
function Default_Help_Styles return Help_Styles_Configuration is
   use Aclida.Style;

   --  Adaptive helper local to the body — only used by Suggestion_Invalid.
   function Adaptive (Light_Index, Dark_Index :
                        Termicap.Downsampling.Color_Index_256)
                      return Adaptive_Color
   is
      Light_Prof : constant Color_Profile :=
         With_Color_256 (Empty_Color_Profile, Light_Index);
      Dark_Prof  : constant Color_Profile :=
         With_Color_256 (Empty_Color_Profile, Dark_Index);
   begin
      return Adaptive_Color_For (Light => Light_Prof, Dark => Dark_Prof);
   end Adaptive;

   Result : Help_Styles_Configuration;
begin
   Result.Section_Header        :=
      New_Style.With_Bold.With_Attribute (Underline);
   Result.Usage_Prefix          := New_Style.With_Bold;
   Result.Literal               :=
      New_Style.With_Foreground (Bright_Blue).With_Bold;
   Result.Placeholder           :=
      New_Style.With_Foreground (Bright_Magenta).With_Italic;
   Result.Command_Name          := New_Style.With_Bold;
   Result.Argument_Name         := New_Style.With_Foreground (Bright_Magenta);
   Result.Required_Marker       :=
      New_Style.With_Foreground (Yellow).With_Bold;
   Result.Default_Annotation    := New_Style.With_Attribute (Dim);
   Result.Allowed_Annotation    := New_Style.With_Attribute (Dim);
   Result.Env_Annotation        := New_Style.With_Attribute (Dim);
   Result.Deprecated_Annotation :=
      New_Style.With_Foreground (Red).With_Bold;
   Result.Error_Message         :=
      New_Style.With_Foreground (Red).With_Bold;
   Result.Error_Hint            := Default_Style;
   Result.Suggestion_Valid      := New_Style.With_Foreground (Green);
   Result.Suggestion_Invalid    :=
      New_Style.With_Foreground
        (Adaptive (Light_Index => 130, Dark_Index => Bright_Yellow));
   Result.Example_Code          := New_Style.With_Attribute (Dim);
   Result.Hyperlink             := New_Style.With_Attribute (Underline);
   return Result;
end Default_Help_Styles;
```

`With_Unknown_Background_Fallback (Light)` is the v2 default for every `Style_Type` (per `libs/style/src/aclida-style.ads:827`); we therefore do not need to call it explicitly. D4 is satisfied by the type default.

### 4.3 Consumer contract (informative)

The default renderer described in `docs/tech-specs/help-pipeline-redesign.md` §4.3 reads `Aclida.Defaults.Help_Styles.<role>` and calls `Aclida.Style.Render (Style, Text, Capabilities)` per segment. Capability detection is delegated to `Termicap.Capabilities.Get` (`Aclida.Style.Render`'s default argument at `aclida-style.ads:546`). No new accessor is introduced; the variable is read directly.

### 4.4 Reflow contract (D6)

All help rendering — header, usage line, definition-list columns, group descriptions, examples — MUST funnel through `Aclida.Reflow.Wrap` / `Fill` / `Indent` / `Truncate` for column math. Rationale: `Aclida.Reflow` already handles ANSI preservation (`docs/tech-specs/text-reflow.md` §4.5) and Umwi-aware visible width (`text-reflow.md` §4.6). Hand-rolled column counting would double-count or miscount ANSI escape sequences produced by `Aclida.Style.Render`. This is a tech-spec invariant the renderer's `.ads`/`.adb` must honor; it is not enforced by this package's API.

## 5. SPARK Strategy

Aligned with the precedents in `unified-defaults-config.md` and `Aclida.Style`:

| Surface | SPARK_Mode | Rationale |
|---|---|---|
| `Aclida.Defaults` (spec — additions) | `On` (inherited) | Pure declarations: a record type, a constant, one variable, one function spec. SPARK-compatible. |
| `Aclida.Defaults` (body — `Default_Help_Styles`) | `Off` | Calls `Aclida.Style` builders whose body is `SPARK_Mode => Off` (per `styled-output-v2.md` §5). |

No new contracts (`Pre`/`Post`) on the public surface — `Default_Help_Styles` is total and unconditional. No `pragma Pure` (the function constructs `Style_Type` values whose body is impure).

## 6. Dependencies

Explicit listing per the brief's MUST-DO:

| Dependency | Reason | Direct or transitive |
|---|---|---|
| `Aclida.Style` | `Style_Type`, `Color_Profile`, `Adaptive_Color`, `New_Style`, `With_Foreground`, `With_Background`, `With_Bold`, `With_Italic`, `With_Attribute`, `With_Color_256`, `Empty_Color_Profile`, `Adaptive_Color_For`, named 16-color constants. | Direct (new `with` clause). |
| `Aclida.Reflow` | Consumer-contract dependency (D6). The renderer wrapping `Aclida.Defaults.Help_Styles` MUST call `Wrap`/`Fill`/`Indent`/`Truncate` for layout — Aclida.Defaults itself does not call Reflow. | Documentary only; no `with` clause needed in `aclida-defaults.ads`. |
| `Termicap.Capabilities` | Consulted by `Aclida.Style.Render` at the call site (default argument `Termicap.Capabilities.Get`). | Transitive via `Aclida.Style`. |
| `Termicap.Downsampling` | Type names for color literals (`Color_Index_256`, `RGB`, `Color_Component`). | Transitive via `Aclida.Style`. |
| `Umwi` | Used by `Aclida.Reflow.Wrap_Options`-fed visible-width measurement. | Transitive via `Aclida.Reflow` at the consumer site. |

No new Alire crates. No SPARK-friendly variant types are added by this spec.

## 7. Error Handling

`Default_Help_Styles` is a total function: it constructs sixteen `Style_Type` values using only total builders (`New_Style`, `With_Bold`, `With_Italic`, `With_Foreground (RGB|Color_Index_256|Color_Profile|Adaptive_Color)`, `With_Color_256`, `Adaptive_Color_For`, `With_Attribute`). None of those builders return a Result; none can fail. Therefore:

- `Default_Help_Styles` returns `Help_Styles_Configuration` directly (no Result wrapping).
- No exceptions are raised across the package boundary.
- Hex-string parsing is *not* used (we picked `Color_Index_256` indices to avoid the `Color_Profile_Result` round-trip — see OQ-HSD-6).

`Aclida.Style.Render` at the call site is total (`FUNC-STYLE-089`) — it never raises. `NO_COLOR` / `CLICOLOR` enforcement happens inside `Termicap.Capabilities.Get` (cited in `styled-output-v2.md` §4.4 last paragraph). The tech-spec relies on this; see OQ-HSD-2.

If a future revision wants user-supplied hex strings in the palette, the appropriate hook is `With_True_Color (Empty_Color_Profile, Hex_String)` which returns `Color_Profile_Result`. That call site lives in *user code* (e.g. the application's startup override), not in `Default_Help_Styles`.

**Background-mode detection trade-off (documented per brief MUST-DO).** Every adaptive `Render` triggers the detection cache on first use. The cache strategy is `Cached_With_Auto_Invalidation` (the `Aclida.Style` default at `aclida-style.ads:184`); the first adaptive `Render` of a help session pays the OSC 11 probe cost (default timeout 1000 ms), every subsequent `Render` in the same session reads the cached `Background_Mode` for free. This is acceptable for help output because help rendering is one-shot (the user typed `--help`) and the cache short-circuits to `Unknown` when stdout/stdin is not a TTY (no probe). Renderer documentation should note this; see OQ-HSD-5.

## 8. Risks and Open Questions

| ID | Question | Recommendation |
|---|---|---|
| **OQ-HSD-1** | Should `Help_Styles` be a mutable package-level variable (current `Defaults_Configuration` pattern) or immutable with a single override hook (e.g. `Set_Help_Styles`)? | **Mutable**, matches `Aclida.Defaults.Config` precedent (`unified-defaults-config.md`). Adding a setter for parity with `Set_Background_Detection_Strategy` is reversible later if a thread-safety concern emerges (Aclida.Defaults is currently process-startup-only). |
| **OQ-HSD-2** | Should `NO_COLOR` be checked inside Aclida.Defaults (force all styles to `Default_Style`) or trust `Aclida.Style.Render` to do it via `Termicap.Capabilities`? | **Trust Render.** Single source of truth. Termicap's override layer (`styled-output-v2.md` §4.4) already handles `NO_COLOR`, `FORCE_COLOR`, `CLICOLOR`, `CLICOLOR_FORCE`. Duplicating the check in Aclida.Defaults would create two policies; if they ever drift the user can't reason about which won. |
| **OQ-HSD-3** | Should `Default_Wide_Terminal_Width = 100` be the *default* (clap-rs choice) or remain opt-in alongside the existing `Default_Terminal_Width = 80`? | **Keep 80 default; expose 100 as a constant.** Backwards-compatible with the existing `unified-defaults-config.md` v1 contract. Clap-rs ships 100 by default but it does so as a new framework; we are extending an established package. |
| **OQ-HSD-4** | Should the `Hyperlink` style include an explicit color (Blue, traditional web-link) or just Underline (no color, terminal-faithful)? | **Underline only.** `Aclida.Style.Hyperlink` emits OSC 8; on supporting terminals the terminal already paints links per the user's color scheme. Adding Blue on top would double-style and would compete with the user's preferred theme. Power users can override `Help_Styles.Hyperlink := New_Style.With_Foreground (Blue).With_Attribute (Underline);`. |
| OQ-HSD-5 | Background-mode detection has a one-shot cost on first adaptive `Render`. Is that acceptable inside help output? | **Yes** — help output is by definition one-shot (the user typed `--help`); the `Cached_With_Auto_Invalidation` strategy (`styled-output-v2.md` §4.4) means the cost is paid once and amortized over the whole render. The cache also short-circuits when stdout/stdin is not a TTY. Note this trade-off in package-header documentation of the renderer. |
| OQ-HSD-6 | The hex-style "exact RGB" palette knobs (e.g. picocli `0xD7AF00`) are not exposed in the default palette — we picked `Color_Index_256` indices. Is that the right precision? | **Yes for v1.** `Color_Index_256` rounds gracefully under downsampling (FUNC-STYLE-076), survives 16-color terminals, and avoids the `Color_Profile_Result` plumbing inside Aclida.Defaults. A future revision can layer a `With_True_Color`-based palette when there is demand. |
| OQ-HSD-7 | Should Aclida expose an explicit `type Color_Choice is (Auto, Always, Never)` enum mirroring clap-rs's `ColorChoice`? | **No.** `Aclida.Style.Render` already consumes `Termicap.Capabilities.Terminal_Capabilities`, which is the project's single capability override surface (NO_COLOR, FORCE_COLOR, TTY detection all flow through Termicap per `styled-output-v2.md` §4.4). Adding a parallel knob in Aclida.Defaults would split the policy; if Termicap and Defaults ever drift the user cannot reason about which wins. Power users who want force-on/force-off pass an overridden `Terminal_Capabilities` value to `Aclida.Style.Render` or mutate the Termicap override layer at startup. |
| OQ-HSD-8 | Should the `Help_Styles_Configuration` type live in `Aclida.Defaults` (current decision) or in a renderer module (e.g. `Aclida.CLI.Help.Styles`) as suggested by `existing/help-color-analysis/SYNTHESIS.md` §6.1.2? | **Aclida.Defaults.** Three reasons: (a) explicit user direction; (b) the existing `Defaults_Configuration` precedent (`unified-defaults-config.md`) already places help-rendering-aware settings — `Title_*_Default`, `Tag_*_Default`, `Prefix_Usage_Default`, the layout constants — in `Aclida.Defaults`; the style palette is the natural next member of that family. (c) one runtime-override knob is easier for downstream apps than two. Tradeoff acknowledged: `Aclida.Defaults` does grow with renderer details, which mildly couples the package to the help renderer's contract. Considered acceptable. |
| OQ-HSD-9 | Should `Required_Marker` be adaptive (Yellow on dark, Dark-Yellow #130 on light) for better legibility, given that vanilla Yellow can wash out on light backgrounds — same concern that prompted `Suggestion_Invalid` to be adaptive? | **Non-adaptive (`Bold + Yellow`) for v1.** Required markers are typically short (e.g. `*` or `(required)`) and bolded, so the contrast survives most light themes even with washed-out yellow. The adaptive variant is one builder call away if user feedback shows otherwise. |

No gaps were found in `Aclida.Style` v2 or `Aclida.Reflow` for this palette; the survey in §6 of `styled-output-v2.md` confirms every type used here is public.

## 9. Framework Survey

This tech-spec relies on the cross-framework survey in
`existing/help-color-analysis/SYNTHESIS.md` (599 lines, generated 2026-06-05 from
five independent LLM analyses covering Clap, Click, Cobra, Picocli,
optparse-applicative, Cliffy, Commander.js, oclif, plus Lipgloss as a styling
reference). Key findings folded into this tech-spec:

- **§3 palette** draws from SYNTHESIS §5.3 "convergent default colour scheme" and
  §6.2's recommended `Help_Color_Scheme` slot list. Deviations from the
  synthesis recommendation:
    - `Literal`/`Placeholder`/`Argument_Name` follow Cliffy precedent (Bright_Blue,
      Bright_Magenta) per user direction, rather than clap-rs's bold/plain.
    - `Required_Marker` added (synthesis §6.2 mentions it; user approved).
    - `Deprecated_Annotation` uses Bold + Red (user choice; stronger than the
      Dim + Strikethrough suggested by synthesis §6.2).
- **§4 architecture** follows the synthesis §5.2 "named semantic slots" pattern
  (clap-rs Styles + picocli ColorScheme), §6.1 (Help IR carries no style info;
  scheme lives at the defaults / renderer boundary), and §6.5 (NO_COLOR /
  capability detection delegated to Termicap, not duplicated here).
- **§3.2 layout constants** consistent with synthesis §4.5 (terminal width 80
  baseline, 100 opt-in matches clap-rs default).
- **§5 SPARK strategy** is project-internal; synthesis does not constrain it.

The orchestrator's original framework digest (clap, picocli, click, cobra,
optparse-applicative summaries) is subsumed by the synthesis document — refer
to it for cross-framework tables (§4.1 architecture, §4.2 section ordering,
§4.3 colour mapping, §4.4 attributes, §4.5 widths) and per-framework
source-file pointers (§8).

---

*End of specification. Status: Draft. Promote to Approved before Phase 3 (`spec-to-ads`).*
