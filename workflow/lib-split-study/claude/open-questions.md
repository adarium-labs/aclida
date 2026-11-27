# Open questions for the owner — Claude track

Status: 2026-11-21. Each question: context, options, recommendation (**R**). Ordered by urgency: Q1–Q4 block
phase 0/1 (and therefore touch Track 3); the rest can wait until their phase.

## Q1 — Should `aclida_cli` depend on `aclida_terminal` at all? (blocks phase 1)

Context: today `cli` → `aclida_style` + `aclida_terminal` + `termicap` (assessment F5). Its public API exposes
`Aclida.Style.Style_Type` and `Aclida.Terminal.Terminal` (`aclida-cli-help.ads:368-378`,
`aclida-cli-commands-root_command.ads:1857`). typer confines rendering to one optional adapter module
(`slices/python-ts.md` § 7.2).

| Option | Effect |
|---|---|
| A. `cli` → `aclida_text` + `aclida_terminal` (+ `aclida_layout` after 1.0.0) | help/diagnostics are IR models, rendered through Gold crates; only `Emit` is I/O; out-of-the-box printing kept |
| B. `cli` → `aclida_text` only; new `aclida_cli_term` adapter prints | purest parser closure; users (or a facade) must wire output; API break of `Run (Stdout, Stderr)` |
| C. keep today's `cli` → `aclida_style` + `aclida_terminal` | no work now; 1.0.0 ships depending on an unproved style crate with a hidden I/O cache |

**R: A.** Keeps the existing public package names and UX, gives a clean "only I/O is Off" claim, and leaves B
possible later without breaking callers that use the default `Run`.

## Q2 — Which width/grapheme provider is canonical? (blocks phase 1)

Context: three providers today — `umwi` (LGPL-3.0, Preelaborate, not SPARK), `Termicap.Cell_Width` (SPARK Gold,
Unicode 3/13/16, code points only), `String_Types.Width` in anystrings (wrapper over umwi) — plus
`Aclida.Terminal.Display_Width` (code-point count) (assessment F4). Every reference ecosystem has a single leaf
width crate, and charm's duplication is called a regret (`slices/go.md` § 13.2).

| Option | Proof | Licence | Clusters |
|---|---|---|---|
| A. `Termicap.Cell_Width` for code points + umwi clusters via `String_Types.Width` (trusted, documented boundary) | Gold for width, trusted for segmentation | umwi LGPL stays transitive | yes |
| B. umwi for everything | none (trusted) | LGPL | yes |
| C. A now, then a SPARK UAX #29 segmenter inside `aclida_text` | Gold end-to-end eventually | Apache only | yes |

**R: A then C.** Use the Gold table that already exists, isolate umwi behind one package of `aclida_text`, and
plan the SPARK segmenter as a late phase item; delete `Display_Width` (code-point count).

## Q3 — When does phase 1 land relative to Track 3 and 1.0.0?

Context: moving the crate homes of `Style_Type` / `Terminal_Buffer` after 1.0.0 is a major-version break; before
it, free (no 0.1.0; requirements editable pre-release). Phase 1 touches only `with` clauses, `Word_Wrap` and the
help/diagnostics units of `cli`.

| Option | Risk |
|---|---|
| A. Phase 1 as one dedicated Track 3 lot before 1.0.0, between proof lots | re-proof of help/diagnostics units; one more lot |
| B. Freeze; ship 1.0.0 on today's `style`/`terminal`; do the split for 2.0.0 | publishes `aclida_style` (no SPARK) as a 1.0.0 dependency; guaranteed 2.0.0 soon after |
| C. Do phase 1 after the Track 3 proof lots, still before 1.0.0 | proofs of the touched units redone twice |

**R: A**, scheduled by the Track 3 orchestrator at a point where no proof lot is open on the help/diagnostics
units.

## Q4 — Pure crates depending on `termicap` (blocks phase 1)

Context: `aclida_text` needs `Termicap.Downsampling` colour types (spec rule: no second colour model,
`aclida-style.ads:58-62`) and `Cell_Width`; `aclida_vt` needs the pure reply parsers. An Alire dependency on
`termicap` links its C/FFI sources and platform bodies into every consumer of the pure crates.

| Option | Effect |
|---|---|
| A. Accept: pure crates `with` only pure termicap packages; link cost tolerated | no termicap change |
| B. Split termicap into `termicap_core` (pure: colour types, downsampling, cell width, parsers, classifiers) + `termicap` (detection, FFI) | cleanest closure; termicap is "fixed" but owned by the owner |
| C. Aclida defines its own colour types, converts at the boundary | violates the existing no-second-colour-model rule |

**R: A now, B when termicap next changes** — B is a termicap-internal refactor that does not change its public
package names.

## Q5 — Terminal ownership between termicap and the runtime

Context: termicap's `Probe_Session` opens `/dev/tty`, enters raw mode and blocks on sentinel queries
(`termicap-osc.ads:140-342`); `Termicap.Sigwinch` installs its own handler (`termicap-sigwinch.ads:67-138`).
Inside a running TUI, replies arrive interleaved with keystrokes (bubbletea, opentui decode them in the input
stream, `slices/go.md` § 1.4, `slices/python-ts.md` § 5.5).

| Option | Effect |
|---|---|
| A. Probe fully before the runtime starts (`Get_Full`), never during | simple; no live re-probe (theme change, terminal switch under tmux) |
| B. A + in-loop probes encoded by `aclida_vt`, decoded with termicap's pure parsers | matches harness practice; no termicap change |
| C. Add a "probe transport" interface to termicap so its probe logic can run over an Aclida-owned byte stream | single probe logic; termicap API addition |

**R: B now, C if the duplicated query sequencing grows.** Also: reuse `Termicap.Sigwinch` (pipe FD) in
`aclida_terminal` instead of installing a second handler.

## Q6 — Windows baseline

| Option | Effect |
|---|---|
| A. Windows 10+ with VT processing only; input records decoded to the common event type; ConPTY for children | one renderer; matches codex/omp/crossterm practice |
| B. Also support legacy conhost via a Win32-API renderer | second renderer (rich, crossterm, anstyle-wincon carry one and pay for it) |

**R: A.** termicap already classifies `Legacy_Conhost`; on it, Aclida degrades to plain (no colour) output.

## Q7 — i18n home

Context: `Aclida.CLI.I18n` exists, bound to parser messages; prompts/TUI will need translated strings too; no AI
harness and only lazygit among the apps use i18n (`archetype-requirements.md` § 5).

**R:** keep it in `cli` until after 1.0.0; later extract a message-catalogue package to `aclida_app` if
`aclida_interact` gains translatable built-in strings (prompt hints, "y/N").

## Q8 — Runtime concurrency model

| Option | Effect |
|---|---|
| A. `aclida_tui` uses Jorvik tasks (input, timer, fixed effect pool, owner); `aclida_interact` caller-driven, optional shared ticker task | portable (blocking Windows reads), SPARK-supported, no task in P/I programs |
| B. Single-thread `poll`/`WaitForMultipleObjects` loop everywhere | no tasking; per-OS multiplexing code; helper thread still needed for Windows console |
| C. Tasks everywhere, including prompts/progress | simplest code; forces tasking on every CLI that shows a spinner |

**R: A** (`proposed-split.md` § 3).

## Q9 — TUI programming model

| Option | Evidence | SPARK |
|---|---|---|
| A. MVU (`Update` pure, `View` → IR / buffer) with immediate-mode widget renderers | bubbletea, ink/React, textual (messages), ratatui widgets | `Update` and renderers provable; no aliasing |
| B. Retained mutable widget tree with focus chain | tview, Terminal.Gui, lanterna, urwid | object graph with access types; ownership proofs hard |
| C. Pure immediate mode, app writes its own loop | ratatui | provable, but every app re-implements the loop, focus, timers |

**R: A**, with widgets as pure `Render (Model, Area, Buffer)` functions so ratatui-style immediate use stays
possible without the runtime.

## Q10 — Styled-text IR storage

Context: AoRTE rule — no bounded buffers fed by caller data (memory `aclida-aorte`); `Terminal_Buffer` already uses
`SPARK.Containers.Formal.Unbounded_Vectors` + `String_Type`.

**R:** keep `String_Type` text + formal unbounded vector of style runs per line; cell buffers allocated from the
terminal size on resize (heap, ownership pointers), never fixed maximum sizes. Expect Silver on container-heavy
operations and Gold on index arithmetic; budget proof effort accordingly.

## Q11 — Merge `aclida_prompts` and `aclida_progress` (canonical names) into `aclida_interact`?

**R: yes.** Both need the same input loop, live-region bookkeeping and non-TTY policy (clack, dialoguer,
indicatif share one substrate; `slices/rust-and-others.md` § 19.4). Keep `Aclida.Prompts` and `Aclida.Progress`
as package names so the canonical vocabulary survives.

## Q12 — Crate family prefix

Context: spec § 14 item 3 left "`aclida_*` vs neutral prefix" open. The terminal crates are useful to Ada
programs that do not use the parser.

| Option | Effect |
|---|---|
| A. Keep `aclida_*` | one brand; packages already under `Aclida.*` |
| B. Neutral prefix for the terminal suite (e.g. `tuie_*`) | signals independence from the parser; renames every package |

**R: A.** Package roots are already `Aclida.*`; independence is shown by the dependency graph (nothing below
`aclida_cli` depends on it).

## Q13 — Markdown scope in `aclida_richtext`

**R:** CommonMark blocks + inline emphasis/code/links + GFM tables and task lists; no raw HTML, no math (opencode's
LaTeX/mermaid are app-level). Code fences go through the highlighter hook. Streaming API from day one
(commit finished blocks, hold back open fences/tables — codex pattern).

## Q14 — Documentation and roadmap follow-up

Context: `existing/frameworks-analysis/aclida_terminal_libs_spec.md` is the declared canonical source of truth and
names six crates; roadmap Tier 4 has 13 features and none for input, runtime, screen, editor, fuzzy or rich text.

**R:** after the owner's decisions, write an ADR "terminal suite crate split" that supersedes the canonical
spec's § 0.2/§ 3, and add Tier 4 roadmap features per phase (P0–P4 of `proposed-split.md` § 9).

## Q15 — Facade meta-crate

**R: not now.** Alire crates cannot re-export packages; a facade would only aggregate dependencies. Revisit when
publishing the suite.
