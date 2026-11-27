# Aclida library-split study — comparative synthesis

2026-11-21. Inputs: two blind tracks (`claude/` — Opus 5.5 lead + 5 Sonnet 5.5 readers; `codex/` — GPT-6.1 Sol
lead + 5 readers), each cross-reviewed by the other vendor (`review-of-claude-by-terra.md`,
`review-of-codex-by-opus.md`). Corpus: 55 new clones + existing references (`existing/tui-frameworks/MANIFEST.md`).
Brief: [`BRIEF.md`](BRIEF.md). This document is the orchestrator's reconciliation; the owner's decisions are
pending (§ 6).

## 1. Answer to the question

**The current split is not coherent with the goal.** Both tracks reach this independently, and both reviews
confirm the driving evidence (Terra: 25 spot checks, 2 refuted claims — neither about the current state; Opus: 70
spot checks, 65 confirmed, none of the split-driving claims refuted).

| # | Finding on today's split | Claude | Codex | Evidence (confirmed by review) |
|---|---|---|---|---|
| 1 | Covers static output only: no input decoding, event runtime, line editor, full-screen rendering, widgets, process/PTY | F1 | ✓ | `aclida_terminal_libs_spec.md:16-24`; `libs/layout/src/aclida-layout.ads:1-10` (empty) |
| 2 | Two incompatible styled-text models: ANSI-in-string (`reflow`) vs text + style spans (`aclida_terminal`) | F2 | ✓ | `aclida-reflow.ads:10-32`; `aclida-terminal.ads:19-31,129-143` |
| 3 | `style` hides I/O (background cache, XTVERSION query, `Termicap.Capabilities.Get` as default parameter) → none of it is SPARK | F3 | ✓ | `aclida-style.ads:58-77,112-121`; `aclida-style.adb:830-835` |
| 4 | Width/wrap duplicated (3–4 width providers; CLI has its own `Word_Wrap`) | F4 | ✓ | `aclida-cli-help-layout.adb:76-105` |
| 5 | `cli` (the 1.0.0 proof target) depends on unproved `style` + `aclida_terminal` and exposes their types publicly | F5 | ✓ | `libs/cli/alire.toml:38-55`; `aclida-cli-help.ads:367-381`; `root_command.ads:1854-1858` |
| 6 | Packaging only works thanks to path pins: `style` compiles `../common/src`; anystrings `~0.1` vs `~0.3`, umwi `~0.1` vs `~0.2` unsatisfiable | F6 | R9 | `aclida_style.gpr:1-8`; `libs/*/alire.toml` |
| 7 | termicap owns raw mode, blocking probes and the SIGWINCH handler — incompatible with an event loop owning input; plain `Detect` already writes a DA1 query | F7 | ✓ + R6 | `termicap-osc.ads:290-342`; `termicap-sigwinch.ads:55-122`; `termicap-capabilities.ads:158-161` |
| 8 | Granularity inverted: three one-package crates for static text, none for interaction; `cli` (74 k lines) holds reusable plumbing | F8 | ✓ | — |

## 2. Where the two tracks converge (high confidence)

1. **Three seams** cut the suite: *purity* (pure models/codecs vs OS drivers — crossterm, anstyle/anstream,
   nucleo-matcher/nucleo, prompt-toolkit), *escape* (no ESC byte in the text model; escapes only in a codec and at
   the write boundary), *presentation lifetime* (append-only output, live region in the main screen, full screen —
   independently selectable, sharing styled text, geometry and one session owner).
2. **One owner of the terminal**: raw mode, input reader, probes, resize signal, suspend/restore — never two
   readers. termicap probes run before the session lease; its pure reply parsers are reused, not rewritten.
3. **Style becomes a pure value**; background/capabilities are explicit inputs; detection moves to the terminal
   crate.
4. **One width/grapheme policy**, with typed offsets (storage index vs grapheme index vs cell column).
5. **Concurrency**: one owner mutates UI state and presents frames; producers (input, process reads, timers,
   workers) post bounded typed events; no task per widget; a caller-driven mode exists for embedded loops.
6. **Windows**: modern VT + console input records + ConPTY first; documented plain fallback on legacy conhost.
7. **Track 3 is not disturbed mid-lot**; `cli` stops exposing terminal handle types.
8. **Out of scope stays out**: syntax highlighting, data formats and network are hooks only (highlighter
   interface, structured-output writer interface).
9. **Medium granularity** (≈ 11–13 release units), not charm-style micro-crates, not one monolith.

## 3. Where they diverge, and the arbitration

| Topic | Claude | Codex | Reviews | Arbitration |
|---|---|---|---|---|
| Text substrate | `aclida_text` (pure IR) + `aclida_vt` (all codecs **and** screen model) | one `aclida_render` (style, text, width, reflow, cells, encoding) | Terra F8: `vt` is a kitchen sink; Opus R7: "pure" render pulls termicap | **`text` + `vt` (codecs only)**; cell surface/diff go to layout/runtime. Keeps the escape seam a crate boundary (no ESC below `vt`). |
| Interaction | one `aclida_interact` (prompt reducers, editor, progress, fuzzy, keymaps, line-mode drivers) | `editor`, `prompts`, `progress` separate | both warn against premature crates (Terra F10, Opus R4/R5) | **One `aclida_interact`** with child packages and a documented split trigger (first external adopter wanting the editor alone). Decision D2. |
| Runtime + widgets | one `aclida_tui` | `runtime` + `widgets` | Opus R4: `widgets → document` edge wrong | **One `aclida_tui`**; `document` never required by widgets (document offers a viewer adapter). |
| Process/PTY | `aclida_process` | inside `aclida_app` | Opus R5: app is a grab-bag forcing runtime | **`aclida_platform`** (paths, spawn/pipes, PTY/ConPTY; depends on common only); editor/pager hand-over glue in terminal/tui. |
| App plumbing | `aclida_app` (dirs, config lookup, logging, structured output) | `aclida_app` incl. i18n, process | Terra F10: design gate; Opus R5: one precedence engine | **`aclida_app` deferred to a design gate**; config precedence stays CLI's provider seam (app/platform only supply providers); i18n stays in CLI until a 2nd consumer. |
| Progress/prompts without tasks | explicit rule DR-3 | progress → runtime | Opus R2 | Satisfied once the runtime core is a sequential Step machine (§ 4). |
| `cli` dependencies | `text` + `terminal` (+ `layout` after 1.0.0) | `render` only | Terra F5, Opus R1/R12 | `cli → text + vt + terminal` (writer) at 1.0.0; `layout` later. Graph must be **versioned per phase**. |

## 4. Fixes both reviews require (apply whichever split is chosen)

| Fix | Source | Content |
|---|---|---|
| X1 — 1.0.0 vs migration | Opus R1 (P1), Terra F5 | State where 1.0.0 falls in the phase plan and whether the CLI presentation contract is part of the 1.0.0 API. Decision D1. |
| X2 — SPARK and tasking | Opus R2 (P1), Terra F6 | Ravenscar/Jorvik is a **partition-wide** profile: a library imposing it constrains every application (`select`, dynamic tasks…). Runtime core = sequential SPARK queue + Step machine; tasks/protected wrappers in Off driver children; optional Jorvik adapter for apps that opt in. 1-day spike (gnatprove + gnatbind, mixed partition) before the runtime phase. Decision D3. |
| X3 — Gold over text content | Terra F1 (P1), Opus R3 | anystrings contracts are length-only and its Width/grapheme façade is Off: "wrap preserves content", "undo restores text" cannot be stated today. Name exact Gold unit sets, no crate-wide "Gold" slogan. Decision D4. |
| X4 — Terminal_Control lease | Terra F3 (P1), Opus R6/R11 | One exclusive lease: acquisition order, pre-lease probe phase, raw-mode owner, input-reader owner, sole `Termicap.Sigwinch` consumer, no `Get`/`Detect` during a lease (only `Dimensions`), suspend/restore, abnormal-exit restore (`Last_Chance_Handler`, SIGINT/SIGTERM, SIGTSTP/SIGCONT), Windows equivalent (resize from console records). termicap parsers are the decoding authority for replies. |
| X5 — Buildable dependency graph | Terra F2 (P1), Opus R12 | Direct-dependency matrix (manifest) + package `with` matrix; graph redrawn from them; compile-only empty consumer per archetype closure in a spike. |
| X6 — Evidence hygiene | Terra F4/F9, Opus R10 | Claude Code row is memory: recount harness frequencies as "5 sourced + 1 memory"; catalogue columns per row, not per family; expand path aliases. |
| X7 — Catalogue gaps | Opus R8 | Add: synchronized output (DEC 2026), OSC 52 clipboard write (read = hook), abnormal-exit restore, OSC 9;4 taskbar progress, window title / notifications. |
| X8 — Capability record | Opus R7 | `text` defines its own capability value record (colour level, hyperlinks, Unicode level, background); `terminal` maps the termicap snapshot into it; review rule: no default parameter in pure specs may call a `Side_Effects` function. |
| X9 — Phase-0 hygiene | Terra/Opus, F6/R9 | Unify version constraints; one owner per source dir (`style` stops compiling `common/src`); before any crate is created or renamed. |

## 5. Reconciled target (orchestrator's recommendation, pending D1–D7)

| # | Crate | Responsibility | SPARK posture | Tasks |
|---|---|---|---|---|
| — | `termicap` (owner's, external) | detection, env policy, pure reply parsers, downsampling, cell-width tables | as today | its SIGWINCH box, consumed only by `terminal` |
| 1 | `aclida_common` | Results, Errors, Conversion, containers — nothing else | Gold | no |
| 2 | `aclida_text` | style values, capability record, styled-span IR (no ESC), width policy, wrap/truncate/pad, themes (tokens), human formatting | Gold on index records; trusted Unicode boundary | no |
| 3 | `aclida_vt` | escape codecs only: SGR/OSC/cursor/mode encoders, input decoder (keys, mouse, paste, focus), reply routing over termicap parsers, VT stream strip/sanitise/ingest | Gold | no |
| 4 | `aclida_layout` | measure/allocate/paint, cell surface, boxes, tables, trees, columns, definition lists, integer rect solver | Gold solvers, Silver containers | no |
| 5 | `aclida_terminal` | Terminal_Control lease (X4), capability snapshot → record, capability-aware writer, input byte source, signals, Windows VT/console records | specs On, bodies Off | protected writer, signal box |
| 6 | `aclida_platform` | app dirs (XDG / Known Folders / macOS), spawn + pipes, PTY/ConPTY, resize forwarding | specs On, bodies Off | protected exit status |
| 7 | `aclida_interact` | models: prompt reducers, text buffer + line editor (completer/hinter/highlighter/validator hooks), progress + ETA + rate limit, spinner, fuzzy matcher, keymaps; caller-driven line-mode drivers (prompts, live region with print-above, multi-progress); non-TTY behaviour | models Gold, drivers Off | none mandatory; optional ticker in an Off child |
| 8 | `aclida_tui` | Step machine + sequential event queue (SPARK), frame scheduler + diff, sync output, inline and full-screen viewports, task host (Off) + optional Jorvik adapter, widgets, focus, mouse hit-testing, editor/pager hand-over | Step/queue Gold/Silver, host Off | yes, in the host child only |
| 9 | `aclida_document` | streaming Markdown (source-preserving, revisable, bounded), diff model/views, highlighter hook | staged Gold | no |
| 10 | `aclida_app` *(design gate)* | log sinks/formatter, structured-output writer hook, config file providers plugged into CLI's provider seam | specs On, bodies Off | protected log sink |
| 11 | `aclida_cli` | parser, commands, help/diagnostics models, completion, i18n | Track 3 Gold target | no |
| tool | `aclida_docgen` | offline doc generator | — | — |

```mermaid
graph TD
  subgraph ext[Owner's external crates]
    termicap
    anystrings
    umwi
  end
  common[aclida_common]
  text[aclida_text]
  vt[aclida_vt]
  layout[aclida_layout]
  terminal[aclida_terminal]
  platform[aclida_platform]
  interact[aclida_interact]
  tui[aclida_tui]
  document[aclida_document]
  app[aclida_app]
  cli[aclida_cli]
  docgen[aclida_docgen]

  text --> common
  text --> anystrings
  text --> termicap
  anystrings -.-> umwi
  vt --> text
  vt --> termicap
  layout --> text
  terminal --> vt
  terminal --> termicap
  platform --> common
  interact --> layout
  interact --> vt
  interact --> terminal
  tui --> interact
  tui --> platform
  document --> layout
  app --> terminal
  cli --> vt
  cli --> terminal
  docgen --> cli
```

Archetype closures: plain CLI = cli (+ text, vt, terminal); package manager = + interact (+ app) — **no tasks**;
infra tool = + interact + platform + app; interactive TUI = + tui; AI harness = + tui + document + platform + app.
Edges shown are the 1.0.0+1 target; X5 requires a per-phase, per-package version of this graph before work starts.

### Phased order (sketch)

0. Owner decisions (§ 6), X9 hygiene, X5 spike (empty consumers), ADR superseding
   `aclida_terminal_libs_spec.md`, roadmap Tier 4 rewrite.
1. `text` + `vt` (encoders) + reworked `terminal` writer; migrate `style`/`reflow`/`Terminal_Buffer`; CLI switch
   (D1).
2. `layout` (measure/allocate/paint, tables, definition lists); CLI help reuses it after 1.0.0.
3. `terminal` lease, input decoder, Windows drivers, fake driver for tests.
4. `interact` (prompts, progress, line editor) — package-manager archetype demo.
5. Runtime spike (X2), then `tui` — btop/fzf-like demo (inline + full screen, mouse, resize, suspend).
6. `platform` (PTY/ConPTY) + `document` — minimal harness demo (inline viewport, scrollback commit, streaming
   Markdown, multi-line editor, approval dialog, PTY tool output, JSON-lines headless mode).
7. `app` if the design gate passes.

## 6. Decisions for the owner

| ID | Decision | Options | Recommendation |
|---|---|---|---|
| D1 | Is the CLI presentation contract part of 1.0.0? | A: one dedicated Track 3 lot before 1.0.0 switches CLI public types to `text`/`terminal` writer; B: ship 1.0.0 on today's `style`/`terminal`, split in 2.0.0 | **A** (Claude Q3, Opus R1) |
| D2 | Granularity of interaction/TUI | A: reconciled 11 (+docgen) — one `interact`, one `tui`; B: Codex 13 — editor/prompts/progress/runtime/widgets separate | **A** with split triggers |
| D3 | Tasking posture | A: sequential SPARK core, tasks in Off host child, optional Jorvik adapter; B: Jorvik runtime in `tui` | **A** + 1-day spike |
| D4 | Gold over text content | A: add a ghost code-point content model to anystrings; B: Gold cores on index records, `String_Type` storage only; C: relabel to AoRTE + structural | **B now, A later** |
| D5 | Evolve termicap? | A: keep fixed (pre-lease probes only, accept link cost); B: allow `termicap_core` split (pure) and a probe-transport seam | **A now, B when termicap next changes** |
| D6 | Windows floor | A: Windows 10+ VT + console records + ConPTY, plain fallback on legacy conhost; B: also a legacy Win32 renderer | **A** |
| D7 | Secret input guarantee | A: no echo/history/logging only; B: + best-effort zeroization; C: strict zeroization (non-uniform storage) | **A**, B later |
