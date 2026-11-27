# Proposed split — Claude track

Status: 2026-11-21. Inputs: [`capability-catalogue.md`](capability-catalogue.md) (C01–C117),
[`archetype-requirements.md`](archetype-requirements.md) (H/P/I/T, DR-1..DR-8),
[`current-split-assessment.md`](current-split-assessment.md) (F1–F8), slices under `slices/`.

## 0. Verdict

The current split is **not coherent with the goal**: it covers static output only, carries two incompatible
styled-text models, mixes I/O into the style crate, duplicates width and wrap, and makes the parser depend on
unproved presentation crates (assessment F1–F8). It should be replaced by **11 library crates + `termicap`**,
cut along three seams that the evidence shows to be stable across ecosystems:

1. **Purity seam** — pure, bounded value/codec/model code vs OS/I/O boundary code (crossterm `parse_event` vs
   `sys/`, anstyle vs anstream, nucleo-matcher vs nucleo, opentui native core vs bindings; `slices/rust-and-others.md`
   § 19.3, `slices/python-ts.md` § 16.2).
2. **Escape seam** — *no crate below the codec layer ever sees an ESC byte*. Text is spans + style values; escape
   sequences exist only in one codec crate and at the write boundary (closes the "Bucket F" bug class
   structurally, ADR-0019, and resolves F2).
3. **Archetype seam** — package managers and infra tools must get progress, prompts, tables and live regions
   **without** the event runtime and its tasks (DR-3); AI harnesses get rich text without forcing it on others.

## 1. Crate set

| # | Crate | Layer(s) | Responsibility (one line) | SPARK posture | Tasks? |
|---|---|---|---|---|---|
| — | `termicap` (fixed, external) | L1 | Capability detection, env policy, pure reply parsers, colour downsampling, code-point width tables | as today (Gold/Silver + FFI boundary) | protected SIGWINCH state |
| 1 | `aclida_common` | base | `Results`, `Errors`, `Conversion`, containers | Gold (as today) | no |
| 2 | **`aclida_text`** | L3, L4, L5-IR | Style values, styled span/line IR, width & graphemes, wrap/truncate/cut/pad, themes (tokens), human formatting | **Gold**, no I/O, no ESC | no |
| 3 | **`aclida_vt`** | L2, L6-core | All escape-sequence codecs (SGR/OSC/cursor/modes encoders; input, reply and VT-stream decoders; sanitiser) + screen model (cell buffer, diff, line differ, inline-viewport and live-region bookkeeping, mode-set diff) | **Gold** | no |
| 4 | `aclida_layout` | L5 | Measure/render protocol, boxes & borders, join/place, tables (integer width solver), trees, columns, definition lists, integer flex/constraint solver for rectangles | Gold (solvers), Silver (trees on formal containers) | no |
| 5 | `aclida_terminal` (reworked) | L0, L1-glue, L6-write | Stream handles + capability snapshot, capability-aware writer (IR → bytes via `aclida_vt`), raw/console modes, **terminal session guard**, signals → events, input byte source, Windows VT | SPARK specs, **bodies Off** (documented boundary) | protected objects (writer lock, signal events) |
| 6 | `aclida_process` | L0 | Spawn with pipes, PTY/ConPTY, resize forwarding, terminal hand-over, `$EDITOR`/`$PAGER` launch | specs On, bodies Off | protected (exit status) |
| 7 | **`aclida_interact`** | L7-caller, L8 | Component **models** (prompt reducers, text-buffer/editor core, line editor, progress + ETA + rate limiter, spinner frames, fuzzy matcher, keymap) + **line-mode drivers** (caller-driven loops: prompts, live region with logs above, multi-progress, pager-less paging) + non-TTY behaviours | models Gold, drivers Off/Silver | none by default; optional `Ticker` task child |
| 8 | **`aclida_tui`** | L7, L8-widgets | Event runtime (protected queue, input task, render scheduler, timers, fixed effect pool), MVU program, inline and full-screen drivers, widgets (list, table, text area, dialog, scroll view, tabs, gauge, charts), focus & mouse routing | Silver (Jorvik), widget render Gold | **yes** (static tasks) |
| 9 | `aclida_richtext` | L9 | Markdown → IR (incl. streaming commit), diff model + view, **highlighter hook** | Silver/Gold | no |
| 10 | `aclida_app` | LP | Config/data/cache dirs (XDG / Known Folders / macOS), layered lookup, log sinks + formatter, **structured-output writer hook** | specs On, bodies Off | protected (log sink) |
| 11 | `aclida_cli` | LP | Parser, commands, validation, help & diagnostics **models**, completion, i18n | Gold target (Track 3) | no |
| tool | `aclida_docgen` | — | man/markdown generator (unchanged) | — | — |

Eleven libraries sits inside the 8–12 band the Go reader derived from charm's ~25 modules adjusted for Alire's
per-crate cost (`slices/go.md` § 13.5) and next to ratatui's 7-crate workspace (`slices/rust-and-others.md` § 2.5).

### 1.1 Dependency graph

```mermaid
graph TD
  subgraph external[External, owner's crates]
    termicap
    anystrings
    umwi
  end
  common[aclida_common]
  text[aclida_text]
  vt[aclida_vt]
  layout[aclida_layout]
  terminal[aclida_terminal]
  process[aclida_process]
  interact[aclida_interact]
  tui[aclida_tui]
  rich[aclida_richtext]
  app[aclida_app]
  cli[aclida_cli]

  text --> common
  text --> anystrings
  text --> termicap
  anystrings --> umwi
  vt --> text
  vt --> termicap
  layout --> text
  terminal --> vt
  terminal --> termicap
  process --> terminal
  interact --> layout
  interact --> terminal
  tui --> interact
  rich --> layout
  app --> terminal
  cli --> layout
  cli --> terminal
```

Rules: (a) arrows only point down; (b) the four pure crates (`text`, `vt`, `layout`, `richtext`) depend on no
boundary crate; (c) only `aclida_tui` declares tasks; (d) `aclida_cli` depends on nothing above
`aclida_terminal`; (e) `termicap` usage from `text`/`vt` is restricted to its pure packages
(`Downsampling`, `Cell_Width`, `OSC.Parsing`, `DA1`, `DECRPM`, `Color` types) — an Alire dependency still links
the whole crate, see open question Q4.

### 1.2 Which archetype needs which crates

| Archetype | Minimum closure | Tasks pulled |
|---|---|---|
| Plain CLI (`alr`-like, kubectl-like) | cli + terminal (+ text, vt, layout) | none |
| Package manager | + interact (+ app) | none (optional ticker) |
| Infra tool | + interact + process + app | none |
| Interactive TUI | + tui (+ process) | input, render, effect pool |
| AI harness | + tui + richtext + process + app | same |

This is the test the split was designed against (DR-3): a progress bar never brings a task into a program that
did not ask for one.

## 2. Public surface sketches

Package names are chosen to **preserve** today's public names where `aclida_cli` already exposes them
(`Aclida.Style.Style_Type` in `aclida-cli-help.ads:368-378` and `aclida-cli-errors.ads:286-289`;
`Aclida.Terminal.Terminal` in `aclida-cli-commands-root_command.ads:1857`), so the Track 3 impact is a crate move,
not an API rename (§ 5).

### `aclida_text` (pure)
- `Aclida.Style` — `Style_Type` (value, `Merge`, builders), `Attribute`, colour channels over
  `Termicap.Downsampling` types; `Adaptive_Color` resolved by **parameter** `Background : Background_Mode`
  (no cache, no probe — those move to `aclida_terminal`, fixing F3).
- `Aclida.Text` — `Styled_Line` (text + sorted non-overlapping style runs; successor of `Terminal_Buffer`),
  `Styled_Text` (lines), constructors `Plain`, `Styled`, `"&"`, `Indent`, `Repeat`.
- `Aclida.Text.Width` — `Cluster_Width`, `Width (Styled_Line)`, `Width_Method` (code point vs grapheme), one
  provider (Q2).
- `Aclida.Text.Wrap` — `Wrap`, `Fill`, `Truncate (…, Ellipsis : Styled_Line)`, `Cut (From, To)`, `Pad`, `Align`
  — all on `Styled_Line` (successor of `aclida_reflow`, minus ANSI-in-string handling).
- `Aclida.Text.Themes` — `Token` enumeration-or-key → `Style_Type` map; loading from files is app-level.
- `Aclida.Text.Human` — bytes, durations, rates, counts.

### `aclida_vt` (pure)
- `Aclida.VT.Encode` — `SGR (From, To : Style_Type; Level : Color_Level)`, cursor/erase/scroll, `Set_Mode`,
  OSC 8/52/9/777/0/7/9;4/133, sync-update pair; all return byte sequences, never write.
- `Aclida.VT.Input` — `Decoder` state machine: `Feed (Decoder, Bytes, Events, Consumed)`,
  `Flush_Timeout (Decoder)` for lone ESC; `Event` = Key | Mouse | Paste | Focus | Resize | Reply; kitty CSI-u,
  SGR mouse, bracketed paste, UTF-8; bounded scratch with a **defined** overflow outcome (unknown sequence),
  never an exception (AoRTE rule).
- `Aclida.VT.Replies` — DA1/DECRPM/OSC 10/11/XTVERSION/kitty flags/CPR as events, delegating to termicap's pure
  parsers.
- `Aclida.VT.Stream` — Williams-style VT parser (transition table): `Strip`, `To_Styled_Line` (ingest tool
  output), `Sanitise`.
- `Aclida.VT.Screen` — `Cell`, `Buffer (Width, Height)`, `Diff (Prev, Next) → Ops`, `Line_Frame` differ,
  `Inline_Viewport` (reserved rows, `Commit_Above`), `Mode_Set` + `Mode_Delta`, `Frame_Decision` (fps cap, idle,
  keystroke fast path).
- `Aclida.VT.Emulator` (late) — screen model for child output.

### `aclida_layout` (pure)
- `Aclida.Layout.Renderables` — `Renderable` interface: `Measure (Options) → (Min, Max)`,
  `Render (Options) → Styled_Text`.
- `Aclida.Layout.Boxes`, `.Borders` (incl. ASCII fallback), `.Join`, `.Place`, `.Tables` (ratio
  distribute/reduce), `.Trees`, `.Columns`, `.Definition_Lists` (moved from `Aclida.CLI.Help.List_Layout`).
- `Aclida.Layout.Rects` — `Rect`, `Split (Area, Constraints, Direction, Spacing) → Rect_Array`; constraints
  Length/Percent/Ratio/Min/Max/Fill with a deterministic integer algorithm (no Cassowary: heavy and cached in
  ratatui *because* it is slow, `slices/rust-and-others.md` § 2.8).

### `aclida_terminal` (boundary)
- `Aclida.Terminal` — `Terminal` handle (kept name), `Open (Stdout | Stderr | Capture)` snapshots
  `Termicap.Capabilities` and resolves `Background_Mode` once (moved from `aclida_style`), `Emit (Styled_Text)`
  through a capability-aware writer (pass / downgrade / strip, anstream pattern), per-stream protected writer (fixes
  the "not task-safe" note at `aclida-terminal.ads:69-77`).
- `Aclida.Terminal.Session` — limited controlled `Session`: raw mode, alt-screen, mouse, paste, focus, kitty flags,
  sync-output enable; restored on finalisation, on `Suspend`, and from the signal path.
- `Aclida.Terminal.Input_Source` — blocking/timeout byte read on the controlling tty (`/dev/tty`, `CONIN$`),
  Windows input records → bytes or events.
- `Aclida.Terminal.Signals` — resize (reuses `Termicap.Sigwinch` self-pipe, no second handler), interrupt, suspend
  → protected event box.

### `aclida_process` (boundary)
- `Aclida.Process` — `Spawn (Command, Args, Env, Cwd, Stdio)`, `Wait`, `Kill`; `Aclida.Process.PTY` — `Open`,
  `Resize`, `Read/Write`; Unix pty and ConPTY behind one type; `Hand_Over (Session, Run)` for suspend-and-run;
  `Edit_File`, `Page (Styled_Text)`.

### `aclida_interact`
- `Aclida.Prompts` — pure reducers per kind (`Confirm`, `Text`, `Password`, `Select`, `Multi_Select`, `Number`,
  `Path`), `Outcome` = Answered | Cancelled | Interrupted | Not_A_Terminal (inquire's contract,
  `slices/rust-and-others.md` § 6), `Theme` interface, `Ask` drivers (caller-driven), accessible/plain variants.
- `Aclida.Editing` — `Text_Buffer` (lines, grapheme cursor, selection, undo records, kill ring),
  `Line_Editor` (history, completion menu) with hook interfaces `Completer`, `Hinter`, `Highlighter`, `Validator`,
  `History_Store` (reedline's trait list, `slices/rust-and-others.md` § 7.5).
- `Aclida.Progress` — `Bar`/`Spinner` models, protected position counters, ETA estimator (fixed point), rate
  limiter, templates; `Multi` live region with `Print_Above` and `Suspend`; non-TTY fallback lines.
- `Aclida.Fuzzy` — fzf-compatible scorer with bounded scratch and match positions (nucleo-matcher shape).
- `Aclida.Keymaps` — action ↔ key bindings, chords, help rows.

### `aclida_tui`
- `Aclida.TUI.Runtime` — `Program` generic over `Model`/`Message`; `Post (Message)` from any task;
  `Every (Interval, Message)`; `Run_Effect (Effect)` on a fixed worker pool; inline or full-screen viewport.
- `Aclida.TUI.Widgets.*` — renderers for `aclida_interact` models (one model, two renderers: line-mode and
  widget, the huh/gh pattern) plus list, table, scroll view, tabs, dialog, gauge, sparkline, text area.
- `Aclida.TUI.Focus`, `.Mouse` (hit-testing over rects).

### `aclida_richtext`
- `Aclida.Rich.Markdown` — block parser → `Styled_Text`; `Stream` with `Push (Chunk)`, `Committed`, `Pending`
  (codex commit-tick + table hold-back).
- `Aclida.Rich.Diff` — line diff (Myers), unified/side-by-side views.
- `Aclida.Rich.Highlight` — `Highlighter` interface: `Tokens (Language, Line, State) → Token_Runs`; theme maps
  tokens to styles. Engines are out of scope (brief).

### `aclida_app`
- `Aclida.App.Dirs` (config/data/cache/state per OS), `Aclida.App.Config_Lookup` (env > file > default; schema
  app-level), `Aclida.App.Logging` (levels, styled / plain / structured formatter via hook),
  `Aclida.App.Structured_Output` (writer interface, `--format` selector; encoders out of scope).

## 3. Concurrency model per layer

```mermaid
flowchart LR
  subgraph caller[Caller-driven: text, vt, layout, richtext, interact]
    A[pure functions] --> B[drivers loop on Input_Source with timeout]
  end
  subgraph runtime[aclida_tui runtime: Jorvik]
    IT[input task: blocking read -> Decoder -> Post] --> Q[(protected event queue)]
    ST[signal handler -> protected box] --> Q
    TT[timer task: delay until next tick] --> Q
    WP[fixed effect workers] --> Q
    Q --> M[owner task: Update model]
    M --> RS[render scheduler: Frame_Decision -> Diff -> protected writer]
  end
```

- **Pure crates**: no state, no tasks; everything is a function of explicit inputs (lipgloss v2 removed its
  renderer for this reason, `slices/go.md` § 3.3).
- **`aclida_interact`**: single-threaded, caller-driven loops (dialoguer/clack/indicatif shape). Shared progress
  counters are protected objects so worker tasks *of the application* can update them; drawing happens in the
  caller when the rate limiter allows (indicatif, `slices/rust-and-others.md` § 3.4). A spinner that must animate
  while the caller blocks uses the optional `Aclida.Progress.Ticker` task (one shared task, not one per bar —
  indicatif's regret).
- **`aclida_tui`**: tasks. One input task (needed on Windows where console reads block, and simpler than a
  portable `poll` over tty fd + signal pipe + wake pipe), one timer task, a **fixed** effect pool (SPARK/Jorvik
  has no dynamic task creation; bubbletea's leaked-goroutine pattern is impossible and undesirable,
  `slices/go.md` § 1.4), one owner task running `Update`, renderer driven by `Frame_Decision`.
- **Single-thread alternative** (considered): a `poll`/`WaitForMultipleObjects` loop as in crossterm/termwiz. It
  works on POSIX and avoids tasking, but needs per-OS multiplexing code in the boundary and a helper thread
  for blocking Windows console reads anyway (`slices/python-ts.md` § 16.4). It is kept as the *caller-driven*
  mode of `aclida_interact`, not as the runtime.

## 4. Platform abstraction

- One boundary crate per concern (`aclida_terminal`, `aclida_process`, `aclida_app`), platform bodies selected by
  GPR `Source_Dirs` like termicap does today (`../termicap/src/{posix,windows}`), no feature matrix (tui-textarea's
  9-way feature matrix is the failure mode, `slices/rust-and-others.md` § 19.4).
- Windows baseline: **Windows 10+ VT mode only** for output; input records decoded into the same `Event` type
  as VT input; ConPTY for children. No legacy-console renderer (C73 Out) — rich and crossterm both carry a second
  renderer for it and call it a maintenance cost (`slices/python-ts.md` § 1.9). Owner decision Q6.
- Capability detection stays in `termicap`; Aclida adds only (a) the in-loop asynchronous probe path (C19: encode
  query with `aclida_vt`, decode the reply from the input stream with termicap's parsers) and (b) width-method
  agreement (C22).

## 5. What moves where

| From (today) | To | Note |
|---|---|---|
| `aclida_style`: `Style_Type`, builders, `Merge`, colour channels, `Hex` | `aclida_text` (`Aclida.Style`, name kept) | made pure: no cache |
| `aclida_style`: SGR `Prefix_For`/`Suffix_For`, OSC 8 emission | `aclida_vt` (`Aclida.VT.Encode`) | |
| `aclida_style`: background-detection cache, XTVERSION hyperlink confirmation | `aclida_terminal` (`Open` snapshot) | the only I/O in style today (F3) |
| `aclida_style`: `Strip_Ansi` | `aclida_vt` (`Stream.Strip`) | |
| `aclida_style`: `Visible_Width` | `aclida_text` (`Width`) | single provider (Q2) |
| `aclida_reflow` (whole crate) | `aclida_text` (`Aclida.Text.Wrap`) rebased on `Styled_Line` | ANSI-in-string path dropped; ANSI input is ingested by `aclida_vt.Stream` first |
| `aclida_terminal`: `Terminal_Buffer`, `Style_Span`, pure combinators | `aclida_text` (`Styled_Line`/`Styled_Text`) | `Terminal_Buffer` kept as a subtype/rename during migration |
| `aclida_terminal`: `Open`, `Emit`, `Platform` | `aclida_terminal` (stays) | + session, input source, signals |
| `aclida_layout` (empty) | `aclida_layout` (stays, now specified) | layout review's measure → allocate → render order (`global_report.md:39-52`) |
| `aclida_cli`: `Help.Layout.Word_Wrap`, `Wrap_Lines` | `aclida_text.Wrap` | removes duplicate (F4) |
| `aclida_cli`: `Help.List_Layout` (definition lists) | `aclida_layout.Definition_Lists` | after 1.0.0 (private package, no API impact) |
| `aclida_cli`: `Damerau_Levenshtein`, `Code_Point_Slice` | stay (parser-specific) | `Aclida.Fuzzy` is a different algorithm |
| `aclida_cli`: `I18n` | stays for now | Q7 (shared catalogue later) |
| `aclida_style.gpr` compiling `../common/src` | `with "aclida_common"` dependency | F6, independent of the split |
| `termicap`: blocking `Probe_Session` | unchanged; used **before** the runtime starts | in-loop probing via `aclida_vt` (C19) |
| `termicap`: `Cell_Width` | consumed by `aclida_text.Width` | Q2 |

## 6. Granularity rationale

| Criterion | Many small (charm, anstyle: 20–25) | **Proposed (11)** | Few large (4) |
|---|---|---|---|
| Alire cost per crate (alire.toml, pins, index PR, CI job, proof baseline; CI quota 2 000 min/month) | 20+ pipelines; version skew already visible with 7 crates (F6) | 11; one pipeline per crate, pure crates prove fast | 4 |
| Proof claim granularity ("crate X proved Gold") | fine, but many claims to maintain | each pure crate is fully Gold; boundary crates carry the documented `Off` | a large crate mixes Gold and Off → no clean claim |
| Re-proof / re-release blast radius for `aclida_cli` 1.0.0 | small | `cli` depends on `text`, `vt`, `layout`, `terminal` only — the stable bottom | `cli` depends on a core crate that also holds screen, input, richtext churn |
| Archetype fit (DR-3) | fine | P/I never pull tasks or richtext | P/I pull the runtime |
| Contributor mental load | high | moderate | low |
| Evidence | Go modules are near-free (`slices/go.md` § 2.1); Alire has no workspace release tooling | ratatui core/widgets/backends + facade (`slices/rust-and-others.md` § 2.5, § 19.2); clack core/prompts (`slices/python-ts.md` § 6.2) | rich, termwiz, notcurses monoliths; ratatui split itself *out* of this after two years (§ 2.9) |

Cuts are made **only** where one of the three seams (purity, escape, archetype) or a stability difference
exists; never per widget (Inquirer per-prompt packages, `slices/python-ts.md` § 16.2) and never for sugar.

## 7. Alternatives considered

### A1 — Few large crates (`aclida_core`, `aclida_platform`, `aclida_ui`, `aclida_cli`)
`aclida_core` = text + vt + layout + richtext; `aclida_platform` = terminal + process + app; `aclida_ui` = interact
+ tui. **Lost because**: (1) `aclida_cli` 1.0.0 would depend on `aclida_core`, whose screen/input/markdown code
churns long after the parser is frozen, coupling its releases and proof baselines to TUI work; (2) package
managers would link `aclida_ui` and its tasks to draw a progress bar (DR-3 violated) unless `aclida_ui` is split
again — which recreates `interact`/`tui`; (3) no clean per-crate Gold claim. Its genuine advantage (fewer
pipelines) is kept by grouping input and screen into one `aclida_vt` rather than two crates.

### A2 — Charm-style fine grain (~20 crates)
`aclida_color`, `_sgr`, `_width`, `_wrap`, `_input`, `_cellbuf`, `_viewport`, `_progress`, `_spinner`, `_prompts`,
`_editor`, `_fuzzy`, `_keymap`, `_table`, `_box`, `_tree`, `_markdown`, `_diff`, … **Lost because**: per-crate cost
in Alire and CI is real (assessment F6 already shows skew at 7 crates; GitHub Actions quota), Alire lacks Go's
MVS/vanity cheapness, and fine grain did not prevent charm from duplicating width logic four times
(`slices/go.md` § 13.2). Kept from it: OS code isolated in small boundary crates, `vt` codecs as one stable
low-level crate (charm `x/ansi`).

### A3 — Status quo + canonical spec (add `aclida_prompts`, `aclida_progress`)
**Lost because**: no input decoding, runtime, screen model, editor, fuzzy or rich text anywhere (F1) — the H and T
archetypes are unreachable; the two text models (F2) and style I/O (F3) remain; `aclida_prompts` and
`aclida_progress` as separate crates would each need the same input loop, live region and non-TTY policy, which
is why the proposal merges them into `aclida_interact` (clack and dialoguer put prompts, spinner and progress on
one substrate; harnesses build prompts as widgets of the same models).

### A4 — `aclida_cli` with no terminal dependency at all (typer-style adapter crate)
`cli` would emit only help/diagnostic **models**; a separate `aclida_cli_term` would print them. Purest, and
directly supported by typer (`slices/python-ts.md` § 7.2). **Not recommended now** because `Root_Command.Run`
must print help and errors out of the box and already exposes `Aclida.Terminal.Terminal` in its public API
(`aclida-cli-commands-root_command.ads:1857`); an adapter crate would either be mandatory (no gain) or force
users to wire output. The proposal keeps the typer *lesson* — help/diagnostics as models rendered through
`aclida_layout`, with `aclida_terminal` as the only I/O dependency — and leaves the full cut as Q1.

## 8. Impact on the in-flight `libs/cli` work (Track 3)

- **API exposure forces timing.** `aclida_cli`'s public specs name `Aclida.Style.Style_Type` (help/error themes)
  and `Aclida.Terminal.Terminal`/`Terminal_Buffer` (`Run`, diagnostics, help renderer). Moving these types after
  1.0.0 is a major-version break; before 1.0.0 it is free (no 0.1.0, pre-release, `requirements editable
  pre-release`). Package names are therefore **kept** (`Aclida.Style`, `Aclida.Terminal`) and only their crate
  homes change; `Terminal_Buffer` stays as a rename of `Styled_Text` during migration.
- **Proof effect is positive.** Today the help/diagnostics units call `aclida_style`, which has no SPARK at all,
  and `aclida_terminal`, whose bodies are Off. After phase 1, `cli` reaches `Aclida.Style`/`Aclida.Text` in a
  Gold crate; only `Emit` crosses into `Off`, which is the "unavoidable I/O" boundary the 1.0.0 rule allows.
- **Scope for Track 3**: one lot (phase 1 below) touching `with` clauses, `Word_Wrap` → `Aclida.Text.Wrap`,
  `Termicap.Dimensions` defaults through `aclida_terminal`, and re-proof of the help/diagnostics units. No change
  to parser, validation, execution machine, hooks or completion.
- **Publication**: 1.0.0 requires publishing `cli`'s dependencies first. With this split they are `aclida_common`,
  `aclida_text`, `aclida_vt`, `aclida_layout` (definition lists can stay private in `cli` until after 1.0.0 — then
  `cli` does not need `aclida_layout` for 1.0.0) and `aclida_terminal` — all small and stable. That is strictly
  better than publishing today's `aclida_style` (no SPARK, hidden cache) as a 1.0.0 dependency.
- **Not to do during Track 3**: no runtime, interact, tui or richtext work in the `libs/cli` worktrees; the other
  orchestrator's lots must not be rebased on moving terminal-stack code. Phase 1 lands as one dedicated lot
  between proof lots.

## 9. Phased build order

```mermaid
gantt
  dateFormat YYYY-MM-DD
  axisFormat %b
  section Phase 0 hygiene (now, no cli code)
  F6 build fixes, ADR for the split, width provider decision :p0, 2026-11-24, 10d
  section Phase 1 text foundation (Track 3 lot, before 1.0.0)
  aclida_text (style pure + IR + width + wrap) :p1a, after p0, 20d
  aclida_vt encoders + Stream strip/sanitise :p1b, after p0, 10d
  aclida_terminal rework (writer, Open snapshot, background mode) :p1c, after p1b, 10d
  cli switch: with clauses, Word_Wrap removal, re-proof :p1d, after p1c, 10d
  section Phase 2 line-mode (P + I archetypes)
  aclida_layout boxes, tables, trees, rect solver :p2a, after p1d, 20d
  aclida_vt input decoder + line differ + live region :p2b, after p1d, 20d
  aclida_terminal session guard, input source, signals :p2c, after p2b, 15d
  aclida_interact prompts, progress, spinner, fuzzy, keymap :p2d, after p2c, 25d
  aclida_app + aclida_process (spawn, pager, editor) :p2e, after p2c, 20d
  section Phase 3 full screen (T archetype)
  aclida_vt cell buffer, diff, inline viewport, mode diff :p3a, after p2d, 20d
  aclida_tui runtime + MVU + widgets :p3b, after p3a, 35d
  aclida_process PTY / ConPTY :p3c, after p2e, 15d
  section Phase 4 harness (H archetype)
  aclida_interact text buffer + line editor :p4a, after p3b, 20d
  aclida_richtext markdown streaming, diff, highlight hook :p4b, after p3b, 25d
  section Later
  VT emulator, images, charts, concurrent fuzzy, async probes :p5, after p4b, 30d
```

(Durations are relative sizing only; the order is the recommendation.)

Exit criteria per phase:
- **P0**: every crate depends on `aclida_common` instead of compiling it; version constraints consistent
  (`anystrings`, `umwi`); ADR "terminal suite split" accepted; Q2 decided.
- **P1**: `aclida_text` and `aclida_vt` (encoders) proved Gold, 0 unproved; `cli` suite green on 5 backends; cli
  proof baseline not regressed; `aclida_style`/`aclida_reflow` crates retired.
- **P2**: a cargo-like demo (status verbs, multi-progress with logs above, `--color`, non-TTY fallback, confirm +
  select prompts) and a gh-like demo (table, pager, prompt with accessible variant) run on Linux, macOS, Windows.
- **P3**: a btop/fzf-like demo (full-screen and inline, mouse, resize, suspend/resume, fuzzy list).
- **P4**: a minimal harness demo (inline viewport, scrollback commit, streaming markdown, multi-line editor with
  paste tokens, approval dialog, PTY tool output, JSON-lines headless mode).
