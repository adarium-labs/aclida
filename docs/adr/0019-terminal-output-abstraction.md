# Terminal Output Abstraction with Deferred-Style Buffer

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-06-20 (proposed); accepted 2026-06-25; implemented 2026-06-26 (T8 Phase 2a + T8b + T8c + T8d, commits 91b54c5, c932fdb, 742e22f, 8559f06, 799a0fc, 517aaf4); amended 2026-10-06 (Text_IO exceptions, Style.Render); amended 2026-10-09 (the legacy `Help.Formatters` file cited below was deleted by Track 2 W2-RL, A20); amended 2026-10-10 (extended by ADR-0036); amended 2026-12-31 (lot U7: Text_IO exemptions, see the amendment at the end)
* Extended by: ADR-0036 (§ Decision Outcome — the help custom-section-renderer callback returns a `Terminal_Buffer`; the Option C rejection is reaffirmed for that extension contract; proposed)

## Context and Problem Statement

The recently-fixed U+2026 (HORIZONTAL ELLIPSIS) bug in `Aclida.CLI.Help.Renderer` revealed a wider pattern: approximately 300 sites across five files in `libs/cli/src/` build terminal output by splicing ANSI escape sequences directly into `String` / `Unbounded_String` buffers and converting back to `String_Type` at the boundary. This pattern silently corrupts non-Latin-1 content under the `wide_string`, `wide_wide_string`, and `uxstring` anystrings backends, because:

* ANSI escape sequences are valid only as raw byte subsequences, but the surrounding buffers carry `String_Type` content that is round-tripped through `To_Latin_1` or `As_UTF_8` at unspecified points.
* The capability gate is bypassed at the splice sites: `Aclida.Style.Render` is capability-aware, but the inline `ANSI.Reset` / `ANSI.Bold` constants in `Help.Formatters` and `Errors` are not.
* The width and wrapping helpers in `Help.Layout` operated on the byte view rather than the code-point view, so column alignment was wrong for any string containing a wide character. They now measure terminal columns with `Style.Visible_Width`; `Pad_Right` counts code points.
* All affected sites call `Ada.Text_IO` directly at the final write, which bypasses the anystrings backend's own `String_Types.Text_IO` and therefore loses the backend's encoding guarantees.

Five files are affected (Bucket F): `aclida-cli-help-formatters.adb` (716 LOC, legacy color path), `aclida-cli-help-renderer.adb` (1055 LOC, active help path), `aclida-cli-help-layout.adb` (422 LOC), `aclida-cli-errors.adb` (540 LOC), and the four `aclida-cli-completion-shells-*_backend.adb` files (~540 LOC combined). A bespoke fix per file would entrench the byte-buffer pattern and leave the `Ada.Text_IO` boundary untouched.

How should the framework expose a terminal-output abstraction so that the help renderer, error formatter, and shell-completion generators can stay encoding-aware (carrying `String_Type` content) end-to-end, while still emitting valid ANSI-styled output at the very last moment, through the anystrings backend's own I/O entry point?

This ADR specifies the abstraction, the migration plan for the five Bucket F files, and the design rationale below. Track T8 implemented it: `libs/aclida_terminal/src/aclida-terminal.ads` and its body `libs/aclida_terminal/src/aclida-terminal.adb` are complete, and the Bucket F ports are listed in "Implementation Notes".

## Decision Drivers

* **Backend portability**: code under the new package must compile and behave identically on every anystrings backend the build accepts (`standard`, `wide_string`, `wide_wide_string`, `uxstring`, `vss`; `libs/cli/aclida_cli.gpr:13-14`). Writing through `String_Types.Text_IO` rather than `Ada.Text_IO` is the only way to honour the backend's encoding semantics at the I/O boundary.
* **No interleaved ANSI in user-composed `String_Type`**: the structural cause of the bug class must be eliminated, not patched per-site.
* **SPARK Gold posture** (ADR-0003): the styled-content value type and width measurement should be `SPARK_Mode => On`; only I/O may be `Off`.
* **Reuse existing internal primitives**: `Aclida.Style` (capability-aware styling), `Termicap.Capabilities` (TTY + color + size detection), `String_Types.Text_IO` (backend-agnostic I/O), and `Aclida.Defaults.Resolved_Terminal_Width` (single width authority per ADR-0016) must not be duplicated.
* **One API for two shapes**: build-then-print help texts (multi-KB) and one-shot error messages (tens of bytes) must share one representation, with no ceremony for the small case.
* **Reusability across crates**: the abstraction will be consumed by `aclida_cli` first, but also by future `aclida_prompts` and `aclida_progress` crates. It must therefore live as a sibling crate, not nested inside `aclida_cli`.
* **Testability**: rendered output must be inspectable without a TTY (a capture sink) and without global state.
* **Pre-1.0 freedom**: no backwards-compatibility shims, no deprecation cycles. The legacy `Aclida.Style.Render` is deleted when its last caller migrates. *(Amended 2026-10-06: `Render` was not deleted; see "Amendment 2026-10-06" below.)*
* **No new ANSI library**: capability detection stays in `Termicap`, ANSI byte production stays in `Aclida.Style` (with a small refactor — see Consequences).

## Considered Options

* **Option A — Deferred-style buffer** (chosen): `Terminal_Buffer = String_Type text + Style_Span vector`. Spans hold `(Start_Offset, Length, Style_Type)`. `Emit` walks the buffer and writes content runs and `Style.Prefix_For` / `Suffix_For` outputs through the same `String_Types.Text_IO.Put` calls, in order, against a `Terminal_Capabilities` snapshot.
* **Option B — Styled-document tree** (`Doc Ann`-style): a recursive variant record (`Plain | Styled | Concat | Newline`), flattened to a span stream before `Emit`. Inspired by Haskell's `prettyprinter-ansi-terminal`.
* **Option C — Streaming `Put` / `With_Style` API**: a stateful `Terminal` handle with `Put (T, Text)` and `With_Style (T, Style, ...)` block-form calls. Inspired by Rust's `crossterm` `queue!` / `execute!` macros.
* **Option D — Typed event stream**: producers emit events (`Style_Start | Text | Style_End | Newline`) directly into a sink. Matches `prettyprinter`'s `SimpleDocStream`.

Two further questions, independent of the value-type choice, were also decided here:

* **Crate placement.** Considered: (i) keep the package inside `libs/cli/src/` as `Aclida.CLI.Terminal`; (ii) extract to a sibling crate `libs/aclida_terminal/` exposing `Aclida.Terminal`. **Chosen: (ii).** The companion-crate layout already exists (`libs/style/`, `libs/reflow/`, `libs/layout/`, `libs/common/`), and the abstraction will be reused by `aclida_prompts` and `aclida_progress` which must not pull `aclida_cli`.
* **I/O backend.** Considered: (i) write through `Ada.Text_IO`; (ii) write through `String_Types.Text_IO` (the anystrings-provided Text_IO that the backend defines per-instantiation). **Chosen: (ii).** The whole point of staying in `String_Type` end-to-end is to honour the backend's encoding semantics; using `Ada.Text_IO` at the final write would re-introduce a Latin-1 / Wide_String / UXString mismatch at the OS boundary.

## Decision Outcome

Chosen option: **Option A — Deferred-style buffer, hosted in sibling crate `libs/aclida_terminal/`, performing every sink write through `String_Types.Text_IO`**, because:

* The value type `Terminal_Buffer` works unchanged for a 40-character error message (one or two spans) and for a multi-KB help document (dozens of spans). The producer chooses the granularity; the consumer pays no ceremony for either extreme.
* `Display_Width (Terminal_Buffer) = String_Types.Code_Point_Length (Text)` is a one-line SPARK function. Option B requires structural induction on `Concat` to prove width sums.
* Spans are non-nesting and sorted by offset, which matches `Aclida.Style.Style_Type`'s semantic vocabulary (`Section_Header`, `Literal`, `Deprecated_Annotation`, `Num`, ...). There is no need to compose two styles on one range. If that need ever appears, add `Aclida.Style.Compose` then; do not pre-pay for it.
* The encoding boundary collapses to a single `Emit` procedure that talks only to `String_Types.Text_IO`. Whichever anystrings backend the build is using, the OS-level encoding is the one the user already chose; the terminal package adds no second encoding decision.
* The sibling-crate placement frees future consumers (`aclida_prompts`, `aclida_progress`, downstream user apps) to depend on `aclida_terminal` without dragging `aclida_cli`.
* Prior art validates the shape: picocli's `Help.Ansi.Text` and Python `rich`'s `Text` + `Segment` are deferred-style buffers; both ship at far greater scale than Aclida targets. Ratatui's `Span` is the same idea at finer granularity.

The package exposes the API surface declared in `libs/aclida_terminal/src/aclida-terminal.ads`; T8 implemented the body in `libs/aclida_terminal/src/aclida-terminal.adb` (commit c932fdb).

### Refined Structural Invariant

**User-composed `String_Type` values** — `Terminal_Buffer.Text`, and anything passed as an argument to `Plain` / `Styled` / `Concat` / `Append_Newline` / `Indent` / `Repeat_Plain` — **never contain ANSI escape bytes.** This is the property that lets `Display_Width`, T7 wrapping, and any future text-processing primitive operate on `Terminal_Buffer.Text` without knowing or caring about styling.

The pure-ASCII ANSI escape subsequences returned by `Aclida.Style.Prefix_For` / `Suffix_For` are produced and consumed inside `Emit` only. They may briefly travel through transient `String_Type` values handed to `String_Types.Text_IO.Put`, and they are accumulated in the Capture sink's buffer when `Color_Enabled` is true (read out through `Captured` / `Render_To_String_Type`) — but they are never measured, wrapped, sliced, or stored in a `Terminal_Buffer`. The pure-ASCII range (codepoints 0..127) is safely representable in every anystrings backend, so this brief carrying through `String_Type` is a free-of-cost legibility win, not a Bucket F-style hazard.

### Positive Consequences

* ANSI escape bytes are produced exactly once per styled span, inside `Emit`, against a snapshot of `Terminal_Capabilities` taken at `Open` time. The "capability fetched but ignored" bug class (`help-formatters.adb`, `errors.adb`) becomes structurally impossible.
* `Buffer_To_ST` (the `Decode_UTF_8 + To_String_Type` fallback in `help-renderer.adb`, lines 50–51) and the `As_UTF_8` accumulator pattern are deleted: `String_Type` flows end-to-end inside `Terminal_Buffer.Text`.
* `Display_Width` is the single width abstraction consumed by T7 (`help-layout` redesign). The future UAX-11 width upgrade (likely via `umwi`) is internal to this package and never touches T7's call sites. **Status, 2026-11-18:** the help layout measures terminal columns with `Aclida.Style.Visible_Width` (umwi), not with `Display_Width`; `Display_Width` remains the v1 code-point approximation for callers of this package.
* The `Capture` sink gives AUnit a deterministic, TTY-independent way to test styled output via `Captured (T)` or the test-only `Render_To_String_Type`.
* All I/O goes through `String_Types.Text_IO`, so the OS-level encoding is whatever the backend defines for the current `STRING_TYPE` build configuration. The terminal package introduces no second encoding decision; `Ada.Text_IO` is never imported by `Aclida.Terminal`.
* Migration is incremental and file-by-file: five steps, each ending with `alr build` clean and a smoke build under a wide backend.
* `Aclida.Terminal` subsumes the ~25 direct `Ada.Text_IO.Put` / `Put_Line` calls in `aclida-cli-commands-root_command.adb`. A CI grep rule at the end of T8 enforces that `Ada.Text_IO` is forbidden across the workspace (with the two exception classes recorded in "Amendment 2026-10-06"), and `String_Types.Text_IO` is only `with`-ed by `aclida-terminal.adb`.
* Sibling-crate placement: future styled-output consumers (`aclida_prompts`, `aclida_progress`) depend on `aclida_terminal` directly; they do not need `aclida_cli`.

### Negative Consequences

* `Concat` is O(N) (string copy plus offset-shifted span append). Acceptable for help-text scale (≤ a few KB); not suitable for future paging / streaming output, which is out of scope.
* Span offsets are code-point indices into `Terminal_Buffer.Text`. Any future width-aware refactor (UAX-11, grapheme clusters) must preserve the offset semantic; this is enforced by keeping `Display_Width` as the sole abstraction over the metric.
* Requires a small contained refactor of `Aclida.Style`: add `Prefix_For (Style, Caps) return String_Types.String_Type` and `Suffix_For (Style, Caps) return String_Types.String_Type` accessors, returning pure-ASCII ANSI escape subsequences (or `Empty_String` when `Caps` disables color), and delete `Render` once the last Bucket F caller migrates. Tracked as part of T8 step 1. *(Amended 2026-10-06: `Prefix_For` / `Suffix_For` were added; `Render` survives, see "Amendment 2026-10-06".)* No separate ADR planned (the refactor is justified by this ADR).
* `Open` cannot be `SPARK_Mode => On` until `Termicap.Capabilities.Get` exposes a SPARK profile. Shipped as `Off` in v1 (the only non-I/O subprogram with that posture). Lifted when Termicap allows.
* Adding a new crate adds one more name to the workspace surface and one more line to `libs/cli/alire.toml`. Consumers in `libs/cli/src/` must learn `Terminal_Buffer`, but the API is intentionally small (six pure constructors, three width / accessor families, four I/O procedures, one test helper).

## Pros and Cons of the Options

### Option A — Deferred-style buffer

A flat record `Terminal_Buffer = (Text : String_Type; Spans : Style_Span_Vector)`. Pure constructors (`Plain`, `Styled`, `Concat`, `Append_Newline`, `Indent`, `Repeat_Plain`) return new values. `Emit` walks `Text` and `Spans` together, interleaving `Aclida.Style.Prefix_For` / `Suffix_For` calls around content writes — all four writes go through the same `String_Types.Text_IO.Put`.

* Good, because flat data leads to trivial SPARK contracts: `Display_Width = Length`, span invariants (sorted, non-overlapping, in-bounds) are stateable in a single predicate.
* Good, because the same value type covers a one-line error and a full help document without ceremony.
* Good, because span offsets in `String_Type` (code-point indices) survive the v1 → v2 width upgrade: only `Display_Width` changes, no spec churn.
* Good, because the deletion plan is concrete: `Buffer_To_ST` and `Aclida.Style.Render` both go.
* Good, because matches picocli + rich; the prior-art sweep confirmed this shape works at scale.
* Bad, because `Concat` is O(N) (string copy + offset-shifted span append).
* Bad, because if a future requirement asks for nested styles (`Bold` over `Literal` over `Highlight`), this representation needs extension.

### Option B — Styled-document tree (`Doc Ann`-style)

A recursive variant record: `Plain (S)`, `Styled (Style, Doc)`, `Concat (L, R)`, `Newline`. `Emit` flattens the tree to a `SimpleDocStream`-style flat sequence and walks that.

* Good, because `Concat` is O(1).
* Good, because compositional combinators map cleanly to the Wadler / Leijen prettyprinter lineage.
* Good, because nested annotations come for free.
* Bad, because recursive variant records in SPARK require structural induction proofs; Aclida's renderer never composes deeply enough to justify the cost.
* Bad, because emission still requires a flattening pass (a `SimpleDocStream`-like intermediate), so the "no copy" win is mostly illusory.
* Bad, because callers and T8 implementers must learn two representations (tree + flat stream).

### Option C — Streaming `Put` / `With_Style` API

A stateful `Terminal` handle. Callers use `Put (T, Text)`, `With_Style (T, Style, ...)` blocks, `New_Line (T)`. The buffer is flushed at end of stream or on demand.

* Good, because minimal types — just `Terminal`.
* Good, because lowest memory overhead; matches `crossterm` `queue!` / `execute!`.
* Bad, because stateful: the renderer cannot return a value and let the caller decide stdout vs stderr vs capture. This breaks `Errors.Format_Error`'s callers in `root_command.adb`, which dispatch the same formatted error to `Standard_Error`.
* Bad, because composition (`Indent`, `Concat`) becomes wrap-the-call-in-a-helper, more ceremony than `&` on values.
* Bad, because every operation mutates the handle: hostile to SPARK.

### Option D — Typed event stream

Producers emit events (`Style_Start | Text | Style_End | Newline`) directly into a sink. Matches `prettyprinter`'s `SimpleDocStream`.

* Good, because maximum decoupling between producer and sink; matches `SimpleDocStream` exactly.
* Bad, because forces every producer to think in events, not values: same ergonomics loss as Option C without C's simplicity gain.
* Bad, because no SPARK upside over Option A.

## API Surface

The full spec lives in `libs/aclida_terminal/src/aclida-terminal.ads`. The package is `Aclida.Terminal` (no `CLI` middle component, following the sibling-crate convention of `Aclida.Style`, `Aclida.Reflow`, `Aclida.Layout`).

Public types:

* `Style_Span` — `(Start_Offset : Positive; Length : Natural; Style : Aclida.Style.Style_Type)`.
* `Terminal_Buffer` — `(Text : String_Type; Spans : Style_Span_Vectors.Vector)` where the vector is a `SPARK.Containers.Formal.Unbounded_Vectors` instance (SPARK-compatible).
* `Color_Mode` — `(Auto, Always, Never)`.
* `Sink_Kind` — `(Stdout, Stderr, Capture)`.
* `Terminal (<>)` — `limited private`; constructed only by `Open`.

Public subprograms:

| Subprogram | Purpose | Body in T8 |
|---|---|---|
| `Plain (S)` | Lift a `String_Type` to a styleless `Terminal_Buffer` | pure |
| `Styled (Style, Text)` | Build a single-span buffer | pure |
| `Concat (L, R)` / `"&"` | Compose buffers; offset-shift R's spans | pure |
| `Append_Newline (B)` | Add a single LF code point | pure |
| `Indent (B, By)` | Prefix every line with N spaces | pure |
| `Repeat_Plain (C, N)` | Build N copies of a character with no style | pure |
| `Display_Width (B)` / `Display_Width (S)` | Code-point width (v1); consumed by T7 | pure |
| `Open (Kind, Color)` | Snapshot caps; resolve color; constructor | reads env + Termicap |
| `Kind_Of (T)`, `Caps (T)`, `Width (T)` | Pure accessors | pure |
| `Captured (T)` | Read accumulated `String_Type` from a `Capture` sink (may contain ANSI when `Color_Enabled`) | pure |
| `Emit (T, B)` / `Emit_Line (T, B)` / `New_Line (T)` / `Flush (T)` | The encoding boundary; writes only through `String_Types.Text_IO` | I/O |
| `Render_To_String_Type (B, Caps)` | Pure render for AUnit tests; returns the `String_Type` that `Emit` would push to the sink | pure |

## Width / Wrapping Policy (consumed by T7)

* **v1 metric**: code-point count via `String_Types.Code_Point_Length` (`Length` counts storage units on two back ends). An approximation of terminal columns, not a measurement of them: real column measurement is `Aclida.Style.Visible_Width` (umwi). Documented limitation.
* **ANSI bytes are zero-width automatically** — they never enter `Terminal_Buffer.Text`. This is the structural reason `Display_Width` can be SPARK-pure.
* **Ambiguous-width / CJK fullwidth / emoji ZWJ**: each code point counts as 1 in v1. Acceptable for help / usage output; not acceptable for table layout. Tracked under Open Questions; v2 will adopt UAX-11 via `umwi`.
* **Layout consumers (T7) call `Display_Width` only.** They never count characters themselves, never slice text by byte, never introspect spans. This contract makes the v1 → v2 transition transparent to T7. **Status, 2026-11-18:** the help layout measures terminal columns with `Aclida.Style.Visible_Width` (umwi), not with `Display_Width`; `Display_Width` remains the v1 code-point approximation for callers of this package.
* **Wrapping** remains in `Aclida.Reflow` and `Help.Layout` (T7's territory) and operates on `String_Type`; it measures terminal columns with `Aclida.Style.Visible_Width` (status 2026-11-18), not with `Display_Width`, which stays the v1 code-point approximation. The terminal package itself does no wrapping.

## Capability Handling

* `Caps : Terminal_Capabilities` is snapshotted at `Open` (not per-`Emit`). Reasons: deterministic behavior under terminal resize during a single render, one `Termicap.Capabilities.Get` lookup per command, testable with a fixed snapshot.
* Resolution order inside `Open`:
  1. `NO_COLOR` env var non-empty → effective color = off (overrides everything).
  2. `Color_Mode = Never` → off.
  3. `Color_Mode = Always` → on (force, even on non-TTY).
  4. `Color_Mode = Auto` → on iff sink is a TTY (`Caps.TTY_Stdout` / `Caps.TTY_Stderr` as appropriate) AND `Caps.Supports_Color`.
* `Open` passes the matching stream to `Termicap.Capabilities.Get`: `Stream => Stdout` for `Stdout` sinks, `Stream => Stderr` for `Stderr` sinks. `Capture` uses `Stdout` as a benign default — its `TTY_Stdout` will be false in any real test environment, so `Color = Auto` resolves to off for `Capture`.
* The resolved `Color_Enabled : Boolean` is stored in the handle and is not re-decided per `Emit` call.
* `Aclida.Style.Prefix_For` / `Suffix_For` are called from `Emit` only; the legacy `Aclida.Style.Render` is deleted with the last Bucket F caller. *(Amended 2026-10-06: `Render` survives; see "Amendment 2026-10-06".)*
* Non-TTY output (pipe / file redirect): ANSI silently stripped, identical to capture-mode output with `Color_Enabled = False`.
* **All sink writes go through `String_Types.Text_IO`** — never `Ada.Text_IO`. Content runs (from `Terminal_Buffer.Text`) and ANSI prefix / suffix subsequences (pure ASCII, returned by `Aclida.Style.Prefix_For` / `Suffix_For` as `String_Type` values) are pushed through the same `String_Types.Text_IO.Put` calls in order. Capture sinks substitute an in-memory `String_Type` accumulator for the underlying file; the same Put-pattern applies.

## Migration Plan (for T8)

Recommended porting order, ranked by risk-adjusted value. Every Bucket F file replaces its inline `ANSI.*` constants, its `Buffer_To_ST` round-trip, its `Ada.Text_IO.Put` / `Put_Line` boundary, and its `Format_*_Color` return-`String`-of-ANSI shape with a single path: build a `Terminal_Buffer`, hand it to `Aclida.Terminal.Emit*`.

| # | File | Effort | Why this rank |
|---|---|---|---|
| 1 ✅ | `aclida-cli-errors.adb` (540 LOC, one styled function) | Small (1–2 d) | Done in T8 Phase 2a (8559f06). Smallest scope; exercises the styled path end-to-end (Style spans, color gating, NO_COLOR); user-visible improvement on first migration; validates the API before larger files commit to it. `Format_Error_Color` returns `String` with inline ANSI today — already broken on wide backends. |
| 2 ✅ | `aclida-cli-completion-shells-{bash,fish,zsh,powershell}_backend.adb` (4 files, ~540 LOC combined) | Tiny (< 1 d total) | Done in T8 Phase 2a (742e22f). No ANSI; exercises the `Plain` path; mechanical replacement of `To_Latin_1` / `UB.Append` with `String_Type` operations; parallelizable across the four backends. |
| 3 ✅ | `aclida-cli-help-formatters.adb` (716 LOC, legacy color path) | Small (1–2 d) | Done in T8c (517aaf4). Largely deletion; rewires the missing capability gate; isolated to color helpers and `Format_Terminal_Color`. |
| 4 ✅ | `aclida-cli-help-layout.adb` (422 LOC, `SPARK_Mode => On` in spec, `Off` in body) | Medium (2–4 d) | Done before T8b (60f093b). Must precede the renderer (which delegates to layout); deletes the `To_Latin_1 → manipulate → To_String_Type` round-trip; `Display_Width` replaces hand-rolled column counting. |
| 5 ✅ | `aclida-cli-help-renderer.adb` (1055 LOC, active help path) | Medium (2–4 d) | Done in T8b (799a0fc). Largest scope, most-used path; deletes the six `Buffer_To_ST` call sites and the `As_UTF_8` accumulator; once `Layout` is migrated, `Renderer` simplifies considerably. |

After step 5: delete `Buffer_To_ST`, delete `Aclida.Style.Render` (not done; see "Amendment 2026-10-06"), delete the inline `ANSI` package in `aclida-cli-errors.adb`, and delete the inline ANSI constants in `aclida-cli-help-formatters.adb`. Fold the ~25 direct `Ada.Text_IO.Put` / `Put_Line` calls in `aclida-cli-commands-root_command.adb` into `Aclida.Terminal.Emit*` calls. Drop `with Ada.Text_IO;` from every `.adb` in `libs/cli/src/`. Add CI grep rules:

* **Forbidden anywhere in the workspace**: `with Ada.Text_IO;` and any direct `Ada.Text_IO.Put*` reference. *(Amended 2026-10-06: two exception classes, recorded in "Amendment 2026-10-06".)*
* **Forbidden outside `libs/aclida_terminal/src/aclida-terminal.adb`**: `with String_Types.Text_IO;` and any direct `String_Types.Text_IO.*` reference. `Aclida.Terminal.Emit*` is the only legitimate way for the rest of the workspace to write to stdout / stderr.

**Sequencing rule:** every migration step ends with `cd libs/cli && alr build` clean AND a smoke build under at least one wide backend (e.g. `STRING_TYPE.set = "uxstring"` in a non-committed `[environment]` block of `libs/cli/alire.toml`), per the project's anystrings validation contract.

## SPARK Posture

Spec: `SPARK_Mode => On` at the package level. No per-subprogram opt-outs in the spec — visibility into the API from SPARK code is preserved. The span vector is a `SPARK.Containers.Formal.Unbounded_Vectors` instance; `Style_Span` carries default initialization on every field so it satisfies the formal-container element-type contract.

Body (T8): `SPARK_Mode => On` at the package level, with explicit `SPARK_Mode => Off` on:

* `Emit`, `Emit_Line`, `New_Line`, `Flush` — perform I/O.
* `Open` — depends on `Termicap.Capabilities.Get`, which lacks a SPARK profile in v1. Lifted when Termicap exposes one.

All pure constructors and accessors (`Plain`, `Styled`, `Concat`, `Append_Newline`, `Indent`, `Repeat_Plain`, `Display_Width`, `Kind_Of`, `Caps`, `Width`, `Captured`, `Render_To_String_Type`) are `SPARK_Mode => On` in T8.

Current state: the spec is `SPARK_Mode => On` (`libs/aclida_terminal/src/aclida-terminal.ads:85`), but the implemented body is still `SPARK_Mode => Off` at the package level (`libs/aclida_terminal/src/aclida-terminal.adb:18-19`). Lifting the body to package-level `On` with per-subprogram opt-outs, as described above, is an open follow-up.

Invariants worth proving (T8 stretch goal, not blocking):

* `Display_Width (Concat (L, R)) = Display_Width (L) + Display_Width (R)`.
* After `Append_Newline`, the buffer's last code point is `LF`.
* Spans in any `Terminal_Buffer` are sorted by `Start_Offset`, non-overlapping, and in-bounds (`Start_Offset + Length - 1 <= Length (Text)`).

## Test Strategy

T8 ships AUnit tests under `libs/aclida_terminal/tests/`. Coverage targets, in priority order:

1. **Pure constructors** — `Plain`, `Styled`, `Concat`, `Append_Newline`, `Indent`, `Repeat_Plain` produce buffers whose `Text` and `Spans` match expected values for hand-built scenarios. Tested under all four anystrings backends via `tests/scripts/run-all-backends.sh` (or equivalent).
2. **Span offset arithmetic** — `Concat` shifts R's span offsets correctly. `Indent` shifts spans by `By` per line. `Append_Newline` leaves spans unchanged.
3. **`Display_Width`** — code-point count under `standard`, `wide_string`, `wide_wide_string`, `uxstring`; ANSI-free invariant verified by constructing a buffer with multiple styled spans and asserting `Display_Width = Length (Text)`.
4. **Capability resolution** — `Open` with all combinations of `Color_Mode` × `NO_COLOR` × TTY status (mocked via fixed `Caps`). `Color_Enabled` is set as documented.
5. **`Render_To_String_Type`** — preferred over `Capture` for byte-level inspection because it takes explicit `Caps` and skips env lookup. Tests assert that for a known buffer + `Caps` the returned `String_Type` matches an expected pattern (content + `Style.Prefix_For` + content + `Style.Suffix_For`).
6. **`Capture` sink** — `Open (Capture, Never)` + `Emit` + `Captured` returns plain content. `Open (Capture, Always)` + `Emit` + `Captured` returns content interleaved with ANSI.
7. **Backend smoke** — every test pass runs against the matrix `{standard, wide_string, wide_wide_string, uxstring}`. The `uxstring` pass is the one that catches `String` ↔ `String_Type` literal-overload ambiguity (see `.opencode/ada-lessons-learned.md`).
8. **No Ada.Text_IO** — a build-time grep test (or a `gnatcheck` rule) verifies that the workspace contains no `with Ada.Text_IO;` and no direct `Ada.Text_IO.Put*` references outside the exception classes of "Amendment 2026-10-06".

For Bucket F migration steps (T8 steps 1–5), each migrated file's existing test suite must continue to pass and the file's per-LOC count of `To_Latin_1` / `As_UTF_8` / `Buffer_To_ST` calls must drop monotonically. Regressions in either direction block the step.

## Anti-Patterns for T8 Implementers

1. **Never put ANSI bytes into a user-composed `String_Type`** — not into `Terminal_Buffer.Text`, not into any argument of `Plain` / `Styled` / `Concat` / `Indent` / `Repeat_Plain`. ANSI lives only as the pure-ASCII output of `Aclida.Style.Prefix_For` / `Suffix_For`, produced and consumed inside `Emit`, and (when `Color_Enabled`) in the `Capture` sink's read-only output buffer.
2. **Never call the legacy `Aclida.Style.Render`** from new code (the help path still calls it; see "Amendment 2026-10-06"). It returns a `String_Type` with ANSI spliced into user-facing content — the bug class this ADR exists to eliminate. Use the new `Prefix_For` / `Suffix_For` accessors.
3. **Never write `String'(1 => Some_Char)`** for a single-character literal. Under `wide_string` / `wide_wide_string` backends, Ada infers `Wide_String` / `Wide_Wide_String` and breaks overload resolution. Use `String_Types.From_Character (Some_Char)`.
4. **Never compare `Character_Type` to `Character`** — they coincide only under the `standard` backend. Convert via `Character_Type'Val (Character'Pos (...))` or use the anystrings comparison primitives.
5. **`Length (S)` is a storage-unit count, not a code-point count.** It is code points on `uxstring`, `vss` and `wide_wide_string`, bytes on `standard` and UTF-16 units on `wide_string`. Use `String_Types.Code_Point_Length` for a code-point count, `Display_Width` for the v1 code-point approximation of a width, and `Aclida.Style.Visible_Width` for real terminal columns.
6. **Never go `String_Type → bytes → manipulate → String_Type`** for content. That is the pattern this ADR deletes.
7. **Never call `Ada.Text_IO.Put` / `Put_Line` from ANYWHERE in the workspace** (the two exception classes of "Amendment 2026-10-06" never write to stdout / stderr). `Aclida.Terminal.Emit*` is the only legitimate path to stdout / stderr. Inside `Aclida.Terminal`'s body, the only legitimate Text_IO is `String_Types.Text_IO` — never `Ada.Text_IO`.
8. **Never gate on `Caps.Supports_Color` and then ignore the result.** That is the `help-formatters.adb` bug. Inside `Emit`, the resolved `Color_Enabled` boolean is checked once per styled span.
9. **Never let `Caps` change underfoot mid-`Emit`.** Snapshot at `Open`; pass through.
10. **Never overload subprograms on `String_Type` vs `String`** — they collide under the `standard` backend. Public API is `String_Type` only; raw `String` is never used.

## Open Questions / Risks

* **`Aclida.Style` refactor scope.** Adding `Prefix_For` / `Suffix_For` and deleting `Render` is an internal refactor justified by this ADR; no separate ADR planned. Tracked as part of T8 step 1. *(Resolved for `Prefix_For` / `Suffix_For` (commit 91b54c5); `Render` survives, see "Amendment 2026-10-06".)* Pre-condition: `Prefix_For` / `Suffix_For` must return a `String_Type` (not `String`) so that `Emit`'s pipeline stays uniform under `String_Types.Text_IO.Put`. The returned `String_Type` carries only ASCII codepoints.
* **`Termicap` SPARK profile.** `Open` ships as `SPARK_Mode => Off` in v1; revisit when Termicap exposes a SPARK-compatible API.
* **Display-width fidelity** (CJK fullwidth, emoji ZWJ sequences, variation selectors, ambiguous-width). Deferred to a future ADR with a real motivating use case (e.g. a `--tree` or table-rendering command). Likely implementation: `umwi` (already a sibling-crate dep).
* **Windows console** (`cmd.exe` without VT-mode). Behavior depends on Termicap's capability reporting on Windows; confirm before claiming portability.
* **`Flush` semantics.** Recommendation: line-buffered for `Stdout` / `Stderr` (matches `String_Types.Text_IO` default); no-op for `Capture`; explicit `Flush` for callers who care. To be finalized in T8.
* **Span offset stability under future width-aware slicing.** With code-point offsets and non-nesting spans, a future `Slice (B, From, To)` primitive (likely consumed by T7 wrapping) is straightforward; tracked.
* **Emoji surrogate-pair behavior under `wide_string` backend.** A code point that is one element in `wide_wide_string` may be a surrogate pair (two elements) in `wide_string`. Add a targeted AUnit test before T8 sign-off to confirm `String_Types.Length` normalizes correctly across backends — if it does not, `Display_Width` v1 has a different off-by-N under `wide_string`.
* **Legacy `libs/cli/src/aclida-style.ads`.** *(Closed: the duplicate no longer exists; `libs/cli/src/` contains no `aclida-style.*` file, and `Aclida.Style` comes only from `libs/style/src/aclida-style.ads`.)* A copy of `Aclida.Style` exists inside `libs/cli/src/` even though `libs/cli/alire.toml` already pins `aclida_style` to `../style`. This is unrelated to T5 / T8 but should be cleaned up — either delete the duplicate or document why both exist. Out of scope for this ADR; flagged for a separate housekeeping task.

## Links

* Refines: FUNC-HELP-* (help rendering pipeline)
* Refines: FUNC-CONF-013 (terminal width resolution; ADR-0016)
* Depends on: ADR-0003 (SPARK Gold target — pure value type and width measurement are `SPARK_Mode => On`)
* Depends on: ADR-0006 (Generic String Abstraction — `String_Type` flows end-to-end)
* Depends on: ADR-0016 (Discriminated Terminal Width Configuration — consumes `Resolved_Terminal_Width`)
* Depends on: external `Termicap` library (`Termicap.Capabilities.Get`, `Terminal_Capabilities`)
* Depends on: external `anystrings` library (`String_Types`, `String_Types.Text_IO`, `String_Types.From_Character`, `String_Types.Empty_String`, `SPARK.Containers.Formal.Unbounded_Vectors`)
* Refactors: `Aclida.Style` (adds `Prefix_For` / `Suffix_For : String_Type`; `Render` kept, see "Amendment 2026-10-06")
* Related: ADR-0014 (Shell Completion Architecture — the four `Completion.Shells.*_backend` files migrated in step 2)
* Related: ADR-0018 (`String_Type` Return for User-Value Getters — same `String_Type`-everywhere principle)
* Blocks: T8 (Terminal Output Abstraction Implementation + Bucket F porting)
* Blocks: T7 (Help-Layout Refactor — consumes `Display_Width`)

## Momus Sign-off

Reviewed by Momus on 2026-06-20. Three must-fix items raised and resolved before submission:

1. **SPARK container violation.** Initial spec used `Ada.Containers.Vectors` for `Style_Span_Vectors`, which is not in the SPARK subset. Resolved by switching to `SPARK.Containers.Formal.Unbounded_Vectors` (the same family already used by `aclida-cli-context.ads` and `aclida-cli-types-constrained-strings.ads`). `Style_Span` gained default initialization on `Start_Offset` and `Length` to satisfy the formal-container element-type contract.
2. **`Render_To_Bytes` invariant contradiction (post-review revision).** Momus flagged that returning `String_Type` with embedded ANSI conflicts with the "no ANSI in `String_Type`" rule and proposed renaming to `Render_To_Bytes : String`. After the I/O-backend decision (writes go through `String_Types.Text_IO`, not `Ada.Text_IO`), the invariant has been refined to "no ANSI in **user-composed** `String_Type` values" — output `String_Type` values produced by `Emit` and its pure twin `Render_To_String_Type` MAY carry pure-ASCII ANSI subsequences, since they are written immediately and never measured, wrapped, or sliced. Function name reverted to `Render_To_String_Type` accordingly. Trade-off recorded in "Refined Structural Invariant" above.
3. **`Open` stream parameter unspecified.** Momus flagged that `Termicap.Capabilities.Get` defaults to `Stream => Stdout`, which would silently break for `Stderr` sinks. Resolved by documenting in the spec and the "Capability Handling" section that `Open` passes the matching stream per `Sink_Kind`.

Seven should-fix items also applied: refined invariant wording; missing capability flag rename clarification; `LF` constant subtle wording in `Append_Newline`'s doc; explicit ADR-0016 cross-reference for `Width (T)`; explicit `Captured` semantics under both `Color_Enabled` truth values; "Test Strategy" section added; "Capture sink Color_Mode interaction" added to anti-patterns implicitly via the refined invariant.

Post-Momus decisions, both from user direction (2026-06-25): crate placement moved from `libs/cli/src/aclida-cli-terminal.{ads,adb}` to sibling crate `libs/aclida_terminal/src/aclida-terminal.{ads,adb}` exposing `Aclida.Terminal`; all sink writes route through `String_Types.Text_IO` (the anystrings backend's Text_IO) — `Ada.Text_IO` is banned workspace-wide. The refined invariant and the API surface table reflect these changes.

## Implementation Notes

The five Bucket F file ports landed across six commits:

* `91b54c5` — `feat(style): add Prefix_For / Suffix_For capability-aware accessors`. The `Aclida.Style` refactor required by the Negative-Consequences section.
* `c932fdb` — `feat(terminal): implement Aclida.Terminal body and test crate (T8 Phase 2a)`. Replaces the spec-stub with the real `Terminal_Buffer` + `Emit` body.
* `742e22f` — `refactor(cli/completion): port shell backends to String_Type (T8 Phase 2a)`. Step 2 of the migration plan.
* `8559f06` — `refactor(cli/errors): port to Terminal_Buffer + delete inline ANSI (T8 Phase 2a)`. Step 1.
* `799a0fc` — `refactor(cli/help): port renderer to Aclida.Terminal-friendly String_Type (T8b)`. Step 5.
* `517aaf4` — `refactor(cli): port root_command + legacy color formatter to Aclida.Terminal (T8c)`. Step 3 plus the `Ada.Text_IO` removal across `aclida-cli-commands-root_command.adb`.

T8d (Phase 3 wrap-up) lands alongside this ADR update and:

* Adds three end-to-end Unicode regression tests (`aclida_unicode_help_tests`, `aclida_unicode_error_tests`, `aclida_unicode_completion_tests`) that assert byte-for-byte survival of U+2026 and a U+1F468 U+200D U+1F4BB ZWJ sequence through the help renderer, error formatter, and Bash completion-script generator.
* Adds `scripts/check-no-ada-text-io.sh`, the CI grep rule referenced above, wired into `.github/workflows/ci.yml`. It also added `scripts/check-string-types-text-io.sh`, removed on 2026-12-31 (amendment at the end of this record). The scope is `libs/*/src/` — Alire pin caches, build outputs, and test fixtures are deliberately excluded (test fixtures legitimately use `Ada.Text_IO` to materialise completion-script output to disk).

### Wide-backend status

*(Superseded: the unit suites now pass on the five backends `standard`, `wide_string`, `wide_wide_string`, `uxstring` and `vss`, and `tools/run_e2e.sh --all-backends` runs the end-to-end scenarios on them; see `docs/known-issues.md:381-382`. The paragraph below records the state at T8d.)*

The standard backend is green (1258/1258 tests). The `vss` backend currently fails to compile in `aclida-cli-completion-shells-{zsh,fish,powershell}_backend.adb` because of pre-existing ambiguous-`&` operator resolution between `String_Types`' wide-string and standard-string overloads. The failure surfaces only under `vss` / `wide_string` / `wide_wide_string` / `uxstring`; it was already present after T8 Phase 2a (commit 742e22f) and is unrelated to the renderer / formatter / root-command ports. Fixing it requires qualifying the ~190 `&` operands in the four shell backends with `To_String_Type` or explicit `String'(...)` — a mechanical follow-up tracked outside ADR-0019.

### Known follow-ups (deliberately out of scope here)

* *(Closed: both getters now return `String_Type`, `libs/cli/src/aclida-cli-command.ads:306,310`.)* `Aclida.CLI.Command.Get_Description` / `Get_Long_Description` still return `Standard.String` via `To_Latin_1`, dropping non-Latin-1 code points before they reach `Aclida.CLI.Help.Builder`. The unicode help test (T8d) feeds its payload through `Args.Set_Description` to bypass this. Promoting the two getters to return `String_Type` is a small data-flow fix tracked under the AST/Context user-value extraction track (T2).
* Pre-existing `Ada.Strings.Unbounded` use clauses inside `aclida-cli-help-formatters.adb` (Man page + Markdown formatters) are kept by design: ROFF and Markdown are non-terminal formats with no ANSI escapes, so the Aclida.Terminal scope does not cover them.

## Amendment 2026-10-06

### Ada.Text_IO exception classes

On 2026-10-06 the ban on `Ada.Text_IO` in `libs/*/src` had two exception classes; that count is superseded by the amendment of 2026-12-31 at the end of this record, which lists the three exemptions of the script. Neither writes to stdout / stderr, so `Aclida.Terminal.Emit*` remains the only path to the terminal.

1. **`Ada.Text_IO.Float_IO` for typed-value image rendering.** `libs/cli/src/aclida-cli-types-constrained-floats.adb` and `libs/cli/src/aclida-cli-types-constrained-fixed_point.adb` instantiate `Ada.Text_IO.Float_IO` to format a numeric value into a `String` buffer (`F_IO.Put (Buffer, ...)`). No file or stream is touched.
2. **Docgen tool file I/O.** `libs/docgen/src/aclida_docgen-writer.adb` reads the dump from a file or from standard input with `Ada.Text_IO.Open` / `Get_Line`. `aclida_docgen` is a documentation tool, not a framework library, and this is input file I/O, not terminal output. The tool's usage text is terminal output and is not covered by this exception: it goes through `Aclida.Terminal` like every other terminal write.

Enforcement rule: `scripts/check-no-ada-text-io.sh` accepts class 1 by pattern (an `Ada.Text_IO.Float_IO` reference, and the `with Ada.Text_IO;` of a unit whose every other `Ada.Text_IO` reference is `Float_IO`) and class 2 by name (an allowlist holding `aclida_docgen-writer.adb` alone). Any other `with Ada.Text_IO` or `Ada.Text_IO.` reference under `libs/*/src` fails the check, except the exemptions listed in the amendment of 2026-12-31 at the end of this record (that list supersedes the two classes above). The script runs in CI (`.github/workflows/ci.yml:290-291`).

### Aclida.Style.Render survives

`Aclida.Style.Render` was not deleted, and its deletion is no longer part of this ADR's migration plan:

* It is the public styling API of the `aclida_style` crate, traced to that crate's own requirements (`FUNC-STYLE-020` .. `028`, `FUNC-STYLE-089`; `libs/style/src/aclida-style.ads:511-547`, `requirements/llr/llr_26_style_render.yaml`). The spec defines it as observationally equivalent to `Prefix_For (S, C) & T & Suffix_For (S, C)` (`libs/style/src/aclida-style.ads:567-568`).
* KI-039 added an overload taking an explicit `Background_Mode`, which reads no detection cache and does no I/O (`libs/style/src/aclida-style.ads:608-613`; `docs/known-issues.md:366-372`).
* The help path still calls it. T8b moved the renderer's accumulators to `String_Type` but kept styled fragments flowing through `Render`, concatenated as `String_Type` (`libs/cli/src/aclida-cli-help-renderer.adb:8-13`); `libs/cli/src/aclida-cli-help.adb`, `libs/cli/src/aclida-cli-help-builder.adb` and `libs/cli/src/aclida-cli-help-formatters.adb` do the same.

Consequence for the "Refined Structural Invariant": help text built by those units carries ANSI subsequences produced by `Render`, so it falls outside the invariant and must not be measured or wrapped after styling. Porting the help path to `Terminal_Buffer` spans, after which `Render` would have no caller in `libs/cli/src`, is an open follow-up. Removing `Render` from `aclida_style` itself would also require changing that crate's requirements.

## Amendment 2026-12-31

* The CI rule `scripts/check-string-types-text-io.sh` was removed in commit `6ae87fc0`, with its CI step. It restricted
  `String_Types.Text_IO` to the body of `Aclida.Terminal`; `String_Types` is removed by ADR-0045, so the check guarded
  nothing.
* `scripts/check-no-ada-text-io.sh` stays in CI (`.github/workflows/ci.yml:290-291`). It reports a line of a `.ads` or
  `.adb` file under `libs/*/src` that matches `with[[:space:]]+Ada\.Text_IO` or `Ada\.Text_IO\.`
  (`scripts/check-no-ada-text-io.sh:149`), so it also reports `Ada.Text_IO.Stream_IO`. It skips comment-only lines,
  and the paths that contain `/alire/cache/`, `/obj/`, `/lib/`, `/config/` or `/tests/` (lines 129-136).
* Its exemptions are three (lines 99-117, 144-186):
  1. the docgen writer `libs/docgen/src/aclida_docgen-writer.adb`, skipped as a whole file;
  2. the platform writer `libs/aclida_terminal/src/aclida-terminal-platform.adb`, where a line passes if it holds
     `Ada.Text_IO.Flush`, `.Standard_Output`, `.Standard_Error` or `.File_Type`, or is the plain
     `with Ada.Text_IO;`;
  3. the two files `libs/cli/src/aclida-cli-types-constrained-floats.adb` and
     `libs/cli/src/aclida-cli-types-constrained-fixed_point.adb`, where a line passes if it holds
     `Ada.Text_IO.Float_IO` or is the plain `with Ada.Text_IO;` (Float_IO image formatting).
* The script looks only for references to `Ada.Text_IO`. It does not look for other output calls. The native write of
  the terminal (`Write_All`, `libs/aclida_terminal/src/aclida-terminal-platform.adb:126-169`) names no `Ada.Text_IO`
  entity, so the script does not check it.
