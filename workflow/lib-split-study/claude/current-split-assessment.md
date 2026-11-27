# Current split assessment — Claude track

Status: 2026-11-21. Inputs: `libs/*` (alire.toml, gpr, src), `existing/frameworks-analysis/aclida_terminal_libs_spec.md`
(canonical spec, 2026-05-11), `existing/frameworks-analysis/roadmap.json` Tier 4,
`existing/layout-frameworks-analysis/global_report.md`, `../termicap`, `../umwi`, `../anystring`.
Capability IDs (`C-xx`) refer to [`capability-catalogue.md`](capability-catalogue.md).

## 1. What exists today

| Crate | Size (Ada lines, src) | Responsibility as built | SPARK reality | Depends on |
|---|---|---|---|---|
| `aclida_common` | ~1 970 | `Aclida` root package, `Results`, `Errors`, `Conversion`, `Containers.String_Vectors` | SPARK On (`libs/common/src/aclida-results.ads:34`) | anystrings, functional, radix_literals |
| `aclida_cli` | ~74 000 (97 specs) | parser, validation, execution machine, hooks, help builder + **help layout + word wrap**, diagnostics rendering, completion (5 shells), i18n, environment | 39 specs On, 64 units with explicit Off; 1.0.0 gated on full proof | anystrings, functional, termicap, aclida_style, aclida_terminal (`libs/cli/alire.toml` `[[depends-on]]`) |
| `aclida_style` | ~2 440 (one package) | `Style_Type` builder, SGR emission, OSC 8, `Strip_Ansi`, `Visible_Width`, **background-detection cache + XTVERSION query** | no `SPARK_Mode` at all ("Off (Phase 3)", `libs/style/src/aclida-style.ads:120`) | termicap, umwi, anystrings, functional, vaton, radix_literals; **compiles `../common/src`** (`libs/style/aclida_style.gpr:8`) |
| `aclida_reflow` | ~1 680 (one package) | `Wrap`, `Fill`, `Indent`, `Dedent`, `Truncate` on **ANSI-embedded strings** | spec "On" in comment, no pragma; body Off (`libs/reflow/src/aclida-reflow.ads:62`) | umwi, anystrings, aclida_style (unused at run time, `aclida-reflow.ads:56-58`) |
| `aclida_layout` | 10 (empty package) | nothing yet (`libs/layout/src/aclida-layout.ads`) | — | aclida_style, anystrings |
| `aclida_terminal` | ~1 540 | `Terminal_Buffer` = ANSI-free text + sorted `Style_Span` vector; `Open`/`Emit` to stdout/stderr/capture; EPIPE handling | spec On; bodies Off (`libs/aclida_terminal/src/aclida-terminal.adb:21`) | termicap, umwi, anystrings, functional, aclida_style |
| `aclida_docgen` | ~13 300 | man/markdown generator from the Command IR JSON dump (own roff, markdown, unicode helpers) | — | aclida_cli, aclida_common |
| `termicap` (fixed, external) | ~21 000 | capability detection, **plus**: raw-mode probe session on `/dev/tty`, SIGWINCH self-pipe, Win32 VT enable, `Cell_Width` tables, terminfo parser, override mode, downsampling | Gold for downsampling/cell width, Silver-written elsewhere, not yet proved end-to-end (`../termicap/alire.toml` long-description) | sparklib (+ win32ada on Windows) |
| `umwi` (external, LGPL-3.0) | — | UAX #11 width, UAX #29 clusters, emoji | `Preelaborate`, not SPARK (access-to-function matchers, `../umwi/src/umwi.ads:315`) | — |
| `anystrings` | — | `String_Type` over 5 backends + `String_Types.Width` (thin wrapper over umwi) | partially proved (length contracts) | uxstrings, vss_text, umwi |

```mermaid
graph TD
  cli[aclida_cli] --> style[aclida_style]
  cli --> term[aclida_terminal]
  cli --> termicap
  term --> style
  term --> termicap
  term --> umwi
  reflow[aclida_reflow] --> style
  reflow --> umwi
  layout[aclida_layout - empty] --> style
  style --> termicap
  style --> umwi
  style -. "compiles ../common/src" .-> common[aclida_common]
  docgen[aclida_docgen] --> cli
  docgen --> common
  anystrings --> umwi
```

## 2. Structural findings (independent of the catalogue)

F1. **Scope gap: the plan covers ~¼ of the goal.** The canonical spec names six crates but specifies only
static output (style, reflow, layout); `aclida_prompts` and `aclida_progress` are names only
(`aclida_terminal_libs_spec.md:16-24`). Roadmap Tier 4 lists prompts, progress, spinners, multi-progress, layout
(`roadmap.json` tier 4) but **nothing** for: terminal input decoding, raw mode, event runtime, line editor,
full-screen rendering (cell buffer + diff), widgets, fuzzy matching, markdown rendering, logging, config/XDG,
process/PTY, signals. Those are exactly the layers that the AI-harness and interactive-tool archetypes need.

F2. **Two incompatible styled-text models.** `aclida_reflow` operates on strings with embedded ANSI and replays
SGR at line breaks (`aclida-reflow.ads:11-16`, `:114-116`), while `aclida_terminal` enforces the opposite
invariant — `Terminal_Buffer.Text` never contains ANSI, styles live in spans (`aclida-terminal.ads:19-25`, `:135`),
adopted to close the "Bucket F" corruption class under wide backends (ADR-0019). `aclida_style.Visible_Width` /
`Strip_Ansi` also assume ANSI-in-string. The stack therefore has no single intermediate representation; the
layout review already asked for one ("segment stream / line or cell buffer",
`existing/layout-frameworks-analysis/global_report.md:54-68`).

F3. **`aclida_style` mixes a pure model with I/O.** One 973-line spec holds the value model (`Style_Type`,
`Merge`, SGR prefix/suffix — provable) and side effects: a protected-object detection cache calling
`Termicap.Color.Dark_Light.Detect`, and an active XTVERSION query (`aclida-style.ads:58-121`). Consequence: no
SPARK at all in the crate, and any crate that wants only the style *value* (a widget library, the help model)
inherits terminal probing.

F4. **Duplicated responsibilities.**
- Word wrap: `aclida_cli` has its own `Word_Wrap`/`Wrap_Lines` (`libs/cli/src/aclida-cli-help-layout.adb:81`,
  `:183`) instead of `aclida_reflow`; help layout (definition lists, column sizing) lives in
  `Aclida.CLI.Help.Layout`/`List_Layout`, i.e. `aclida_layout`'s job is done privately inside `cli`.
- Width: **three** providers — `umwi` (LGPL, unproved), `Termicap.Cell_Width` (SPARK Gold, Unicode 3/13/16,
  `../termicap/src/termicap-cell_width.ads`), `String_Types.Width` (wrapper over umwi). `Aclida.Terminal.Display_Width`
  is a fourth, code-point-count approximation (`aclida-terminal.ads:28-31`).
- `aclida_docgen` re-implements markdown/roff escaping and a unicode helper locally.

F5. **Dependency direction: `cli` → presentation.** `aclida_cli` depends on `aclida_style`, `aclida_terminal` and
`termicap` for help/diagnostics (17 units `with` them, e.g. `aclida-cli-help.ads:103-104`,
`aclida-cli-errors.adb:18-22`, `aclida-defaults.ads:46`). For the 1.0.0 proof claim
(memory: release-target-1-0-0) this means the proved parser's closure includes two crates with **zero** proved
code, and publication of `cli` requires publishing `style` + `terminal` first. The parser core needs only a
*styled-document value* and a *width function*, not capability probing.

F6. **Build hygiene that blocks Alire publication.** `aclida_style` compiles `../common/src` into its own library
(`aclida_style.gpr:8`) instead of depending on `aclida_common` — two copies of `Aclida.Results` etc. in any
closure that also withs common (and the `style` proof baseline re-reports common's findings,
`tools/proof_baseline/style.txt` = 28 lines = `common.txt`). Version constraints disagree: `anystrings ~0.1.0`
(common/style/reflow/terminal) vs `~0.3.0` (cli/layout) while anystring is `0.3.0-dev`; `umwi ~0.1.0`
(reflow/terminal) vs `~0.2` required by anystrings, umwi is `0.2.0`. Only `path` pins hide these
contradictions; an index solve would fail.

F7. **termicap owns terminal-mode I/O that a runtime must own.** `Termicap.OSC.Probe_Session` opens `/dev/tty`,
switches to raw mode and does blocking sentinel queries (`../termicap/src/termicap-osc.ads:140-342`);
`Termicap.Sigwinch` installs a self-pipe (`termicap-sigwinch.ads:67-138`); Windows VT enable is in
`windows/termicap-win32_vt.ads:41-91`. That is fine for one-shot CLI detection, but once an event loop owns stdin,
probe responses arrive interleaved with keystrokes and must be decoded by the runtime's input parser. Reusable:
the pure parsers (`Termicap.OSC.Parsing`, DA1, DECRPM, XTVERSION classification). Not reusable inside a running
TUI: the blocking session. `termicap` is fixed, so the new split must *consume its parsers* and keep its own
raw-mode/console layer — while avoiding a second, conflicting SIGWINCH handler.

F8. **Granularity is inverted relative to need.** Three single-package crates (`style`, `reflow`, `layout`) for
the smallest concern (static text), zero crates for the largest (interaction), and `aclida_cli` as a 74 kLOC
monolith that also carries reusable plumbing (i18n catalogue, environment access, shell completion, Damerau-Levenshtein
suggestions, code-point slicing) that prompts/TUI apps would want without the parser.

## 3. Catalogue mapping

Coverage per layer (from the **Today** column of `capability-catalogue.md`; "partial" = exists but in the wrong
place, with the wrong model, or one platform only):

| Layer | In-scope rows | Some provider today | No provider | Who provides |
|---|---:|---:|---:|---|
| L0 OS boundary | 13 | 8 | 5 | termicap (tty, size, VT enable, SIGWINCH POSIX, probe-only raw mode), aclida_terminal (EPIPE, write path) |
| L1 Capability | 11 | 10 | 1 | termicap — the strongest part of the ecosystem |
| L2 Codecs | 11 | 5 | 6 | aclida_style (SGR, OSC 8, Strip_Ansi), termicap reply parsers |
| L3 Text core | 8 | 6 | 2 | umwi / termicap / anystrings (width ×3), aclida_reflow, cli (wrap duplicate) |
| L4 Style model | 6 | 4 | 2 | aclida_style, termicap Downsampling |
| L5 Document IR | 10 | 4 | 6 | aclida_terminal (`Terminal_Buffer`, capture), cli (definition lists, private) |
| L6 Screen rendering | 12 | 2 | 10 | aclida_terminal (write path, capture sink) |
| L7 Runtime | 8 | 0 | 8 | — |
| L8 Interaction | 17 (+1 hook) | 0 | 17 | — (cli Damerau-Levenshtein is a different algorithm) |
| L9 Rich text | 5 (+1 hook) | 1 | 4 | cli diagnostics rendering (docgen writes markdown, the other direction) |
| LP Plumbing | 8 (+1 hook) | 5 | 3 | cli (parser, i18n, env), anystrings (env) |
| **Total** | **109 + 3 hooks** | **45** | **64** | |

"Some provider" counts misplaced or wrong-model providers too (§ 3.2–3.3): of the 45, the ones in L2–L5 are
mostly in the wrong crate or on the ANSI-in-string model.

Reading: everything the four archetypes share at the bottom (detection, colour) is in good shape because of
termicap; everything an *interactive* program needs (L6–L8: screen, runtime, prompts, editor, progress, fuzzy,
widgets) is absent, and the middle layers that exist (L2–L5) are split across crates along the wrong lines.

### 3.1 Gaps by archetype (core capabilities with no provider today)

| Archetype | Missing core capabilities (catalogue IDs) |
|---|---|
| AI harness | input decoder C29/C30, session guard C74, inline viewport C64, line/cell diff C61–C63, frame scheduler C68, event queue C75, editor C82–C84, prompts-as-widgets C87, fuzzy C93, keymap C95, streaming markdown C101–C102, highlighter hook C103, diff view C104, PTY C10, structured-output hook C112 |
| Package manager | live region with logs above C65, progress model/render C91–C92, prompts C87–C89, human formatting C114, status-verb line C59, log formatter C105, config dirs C109 |
| Infra tool | static tables C55, prompts with accessible variant C87–C89, pager/editor launch C12, sanitiser C35 (partial), structured-output hook C112, watch mode via C75/C76 |
| Interactive TUI | everything in L6–L8, mouse routing C99, constraint layout C96, widgets C97 |

### 3.2 Overlaps

| Capability | Providers today | Problem |
|---|---|---|
| C36/C38 width | umwi, `Termicap.Cell_Width`, `String_Types.Width`, `Aclida.Style.Visible_Width`, `Aclida.Terminal.Display_Width` | five entry points, two semantics (cluster width vs code-point count) |
| C39 wrap | `Aclida.Reflow.Wrap`, `Aclida.CLI.Help.Layout.Word_Wrap` | two implementations, two text models |
| C51 styled text | ANSI-in-`String_Type` (style, reflow) vs `Terminal_Buffer` spans (terminal, cli) | F2 |
| C20/C47 background mode | termicap Gold classifier + aclida_style protected cache | detection state duplicated inside a value crate |
| C14 colour policy | termicap cascade, `Aclida.Terminal.Open` (`NO_COLOR` re-read) | env read twice |

### 3.3 Misplaced responsibilities

| Responsibility | Today | Should be |
|---|---|---|
| Background detection, XTVERSION hyperlink confirmation (I/O) | `aclida_style` | terminal boundary (`Open` snapshot) |
| Definition-list / help column layout | `aclida_cli` private | layout crate |
| Word wrap | `aclida_cli` | text crate |
| ANSI stripping | `aclida_style` | codec layer (VT stream parser) |
| `aclida_common` sources | compiled inside `aclida_style` | own crate dependency |
| Terminal size default (`Termicap.Dimensions.DEFAULT_COLUMNS`) | `aclida_cli` specs (`aclida-defaults.ads:46`, `aclida-cli-diagnostics-rendering.ads:72`) | terminal snapshot (cli should not `with` termicap directly) |

### 3.4 Dependency direction problems

```mermaid
graph LR
  cli[aclida_cli - proof target 1.0.0] -->|public types| style[aclida_style - no SPARK, I/O cache]
  cli -->|public types| term[aclida_terminal - bodies Off]
  cli -->|direct| termicap
  reflow[aclida_reflow] -.->|declared, unused| style
  layout[aclida_layout - empty] -.->|declared| style
```

1. The proved parser depends, **through its public API**, on a crate with no SPARK annotations and package-level
   mutable state (`aclida_style`), so the 1.0.0 "proved" claim has an unproved island inside its closure.
2. `aclida_cli` bypasses the terminal abstraction and `with`s `Termicap` directly in eight compilation units,
   three of them specs (`aclida-cli-help.ads:107` private, `aclida-cli-diagnostics-rendering.ads:50`,
   `aclida-defaults.ads:46`; bodies `aclida-cli-errors.adb:21-22`, `aclida-cli-help-renderer.adb:31`,
   `aclida-cli-help-list_layout.adb:33`, `aclida-defaults.adb:1`, `aclida-cli-commands-root_command.adb:56`).
3. `aclida_reflow` and `aclida_layout` declare a dependency on `aclida_style` they do not use, which pins their
   release cadence to style's.
4. Nothing depends *upward* (no cycles) — the graph is fixable by moving code, not by inverting it.

### 3.5 What the current split gets right (keep)

- `termicap` as an external, record/enum-returning detection crate with no rendering — matches the
  "capability detection vs screen model" boundary that is stable in every ecosystem
  (`slices/rust-and-others.md` § 19.3).
- `Terminal_Buffer`'s ANSI-free text + spans invariant (ADR-0019) — the right IR; it should become the *only* one.
- No local colour model; downsampling delegated to termicap's Gold package.
- `aclida_terminal` as a sibling crate "so prompts/progress can depend on it without pulling `aclida_cli`"
  (`aclida-terminal.ads:51-55`) — the right instinct, applied to too small a scope.
