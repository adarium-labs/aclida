# Archetype requirements — Claude track

Status: 2026-11-21. Sources: [`slices/apps-ai-harness.md`](slices/apps-ai-harness.md) (codex, opencode, pi-mono,
oh-my-pi, gemini-cli, Claude Code `[memory]`) and [`slices/apps-tools.md`](slices/apps-tools.md) (cargo, uv, pnpm,
docker-cli, gh, kubectl, k9s, lazygit, fzf, btop). Evidence is `existing/cli-apps/<app>/path:line` as quoted in the
slices; this document cites the most telling lines and points to the slice section for the rest.

Criticality: **C** core (the app is broken or unusable without it), **I** important (visible degradation),
**N** nice. Frequency = number of apps of the archetype where the capability was found by targeted search
(absence = "not found", not "proved absent").

## 0. The four archetypes and what drives them

```mermaid
flowchart LR
  subgraph AIH[AI harness: 6 apps]
    a1[inline live region + scrollback commit]
    a2[multi-line editor + popups]
    a3[streaming markdown + diff]
  end
  subgraph PM[Package manager: 3 apps]
    p1[multi-progress + logs above]
    p2[non-TTY / CI degradation]
    p3[machine-readable output]
  end
  subgraph INF[Container / infra: 4 apps]
    i1[tables + format selector]
    i2[watch mode, raw tty passthrough]
    i3[deep sub-commands, prompts, pager]
  end
  subgraph INT[Interactive TUI: 3 apps + k9s]
    t1[full-screen event loop + widgets]
    t2[fuzzy matcher, mouse, keymaps]
    t3[render performance]
  end
  AIH --> S[shared base: capability record, style, width, input decoding, terminal session guard, process/PTY]
  PM --> S
  INF --> S
  INT --> S
```

The archetypes are not a ladder: an AI harness needs *less* full-screen machinery than lazygit but *more* text
machinery (streaming markdown, editor) than any other archetype; a package manager needs almost no input at all.
That is the main argument against a single "TUI framework" crate that everything must depend on.

## 1. AI harness (codex, opencode, pi-mono, oh-my-pi, gemini-cli, Claude Code)

Detail: `slices/apps-ai-harness.md` §§ 1–10, matrix § 7.

| # | Capability | Freq /6 | Crit | Key evidence |
|---|---|---|---|---|
| H1 | Inline viewport: live region at the bottom, finished history committed to native scrollback | 6 | C | codex `codex-rs/tui/src/insert_history.rs:1-3,53`; opencode `packages/tui/src/mini/footer.ts:3`; gemini `ui/components/MainContent.tsx:7` (`<Static>`) |
| H2 | Re-render history from source on resize (not stored wrapped) | 6 | C | codex `tui.rs:1315-1320,1603-1697` |
| H3 | Raw mode, key decoding, kitty keyboard protocol (modified Enter = newline) | 6 | C | codex `tui.rs:258-278,265-271`; pi `tui/src/terminal.ts:21-31` |
| H4 | Bracketed paste + large-paste placeholder token | 6 | C | codex `bottom_pane/chat_composer.rs:498,2020`; pi `components/editor.ts:32-35` |
| H5 | Multi-line editor: history, undo, kill-ring, word motions, (vim 4/6) | 6 | C | codex `chat_composer.rs`; pi `components/editor.ts:356,373`; omp `tui/src/vim.ts:514` |
| H6 | Slash-command popup + `@file` fuzzy picker + generic fuzzy matcher | 6 | C | codex `bottom_pane/command_popup.rs`, `file_search_popup.rs`; pi `tui/src/fuzzy.ts:88,121` |
| H7 | Modal approval / permission dialogs, select & multi-select lists | 6 | C | codex `bottom_pane/approval_overlay.rs`; opencode `routes/session/permission.tsx`; omp `overlays/approval-dialog.ts` |
| H8 | Streaming markdown → styled lines (incremental commit, tables held back until closed) | 6 | C | codex `markdown_stream.rs`, `streaming/chunking.rs:1-5`, `table_holdback.rs` |
| H9 | Syntax highlighting of code/diffs — **hook** (engine is syntect / tree-sitter / highlight.js) | 6 | I | codex `diff_render.rs:25,674`; opencode tree-sitter; gemini `CodeColorizer.tsx` |
| H10 | Diff rendering (unified, coloured) | 6 | C | codex `diff_render.rs`; omp `chrome/diff.ts` |
| H11 | Spinner / status line / shimmer | 6 | C–I | codex `status_indicator_widget.rs` |
| H12 | Frame-rate limiter with keystroke fast path (16–33 ms) | 6 | C | codex `tui/frame_rate_limiter.rs:4,12-13` (120 fps cap); pi `tui.ts:617` (16 ms); omp `frame-rate.ts:1-12` |
| H13 | Sub-process + PTY, streaming tool output, vt parsing of child output | 6 | C | codex `utils/pty/src/{pty,process}.rs`, `vt100` dep; gemini `@lydell/node-pty`, `@xterm/headless` |
| H14 | Headless mode (`exec`, `-p`) + JSONL event stream + TTY gating | 6 | C | codex `exec/src/cli.rs:88-93`; pi `coding-agent/src/main.ts:109-117,697` |
| H15 | Terminal restore on every exit path (panic, signal) | 6 | C | codex `tui_panic_tests.rs`; omp `terminal.ts:1106` |
| H16 | Colour level + light/dark background detection (OSC 10/11), themes | 6 | C/I | codex `terminal_probe.rs:29,262`; opencode `theme/system.ts:11-12` |
| H17 | Suspend/resume (SIGTSTP/SIGCONT) with termios restore | 6 | I | codex `tui/job_control.rs:23,62,209` |
| H18 | External editor `$VISUAL`/`$EDITOR` | 6 | I | codex `external_editor.rs:20,39` |
| H19 | Clipboard write (native, OSC 52 fallback, tmux-aware); image paste | 6 | I | codex `clipboard_copy.rs:6-10`, `clipboard_paste.rs` |
| H20 | Windows console modes (VT in/out, input record mode, Shift+Enter workaround) | 6 | C/I | codex `tui.rs:259,263,274`; omp `windows-input-mode.ts` (467 lines) |
| H21 | Pager overlay / transcript browser (in-app, not `less`) | 6 | I | codex `pager_overlay.rs` |
| H22 | Full-screen alt-screen mode | 6 (optional in 5) | I | opencode `app.tsx` (main UI); gemini `interactiveCli.tsx:70-80` (off for screen readers) |
| H23 | Capability probing (DA1 sentinel, DECRQM, XTVERSION) + multiplexer rules | 4–5 | I/C | omp `terminal-capabilities.ts:270-307` (1 603 lines); codex `terminal_program_status.rs` |
| H24 | OSC 8 hyperlinks kept out of layout width | 4 | I | codex `terminal_hyperlinks.rs:4,847` |
| H25 | Notifications OSC 9 / 777 / BEL (+ OS fallback) | 4 | I/N | codex `notifications/osc.rs:1,65`; omp `desktop-notify.ts:1-12` |
| H26 | Synchronized output (DEC 2026) | 2–3 | C where used | omp `tui.ts:91-100` |
| H27 | Mouse (mostly alt-screen only) | 6 | N–I | gemini `interactiveCli.tsx:78-80` |
| H28 | Images (kitty / iTerm2 / sixel) | 5 | N | omp `kitty-graphics.ts`, `sixel.ts` |
| H29 | Config/home dir, log-to-file | 6 | I | omp `packages/utils/src/dirs.ts:7-8` (XDG) |
| H30 | Screen-reader mode | 1 | C (for gemini) | gemini `interactiveCli.tsx:70-80` |
| — | i18n of UI strings | 0 | — | none found |
| — | Stand-alone line-mode prompt library | 0 | — | every app builds prompts as widgets of its own TUI |
| — | Multi-progress bars | 1 (omp widget) | N | — |

**Shape.** Two rendering families coexist: an immediate-mode cell grid (codex/ratatui, opencode/opentui) and
string-line components with a line differ (pi, omp, ink in gemini). Five of six apps support an inline path; a
library offering only alt-screen would fail 5/6 (`apps-ai-harness.md` § 8). Concurrency: async runtime or single
JS loop + render throttle; model streaming, tool processes and input are multiplexed into one UI thread.

## 2. Package manager (cargo, uv, pnpm)

Detail: `slices/apps-tools.md` Part 1, Part 4 (a)/(b).

| # | Capability | Freq /3 | Crit | Key evidence |
|---|---|---|---|---|
| P1 | Colour + `--color auto/always/never` + `NO_COLOR`/`FORCE_COLOR`/`CLICOLOR_FORCE` | 3 | C | cargo `src/cargo/core/shell.rs:369-380`; uv `env_vars.rs:1004-1018` |
| P2 | Explicit non-TTY / CI degradation rule (hidden progress + plain fallback line) | 3 | C | uv `progress.rs:238-262`; pnpm `main.ts:318` |
| P3 | Terminal width detection, ANSI-aware truncation with ellipsis | 3 | C | cargo `progress.rs:388`; pnpm `cli-truncate` |
| P4 | Logs interleaved above a live region (clear → print → redraw) | 3 | C | cargo `progress.rs`; uv `MultiProgress`; pnpm `liveOutput.ts` |
| P5 | Single progress bar with throttle | 3 | C | cargo `progress.rs` |
| P6 | Multi-bar concurrent progress, bytes/ETA/rate | 2 | C | uv (indicatif `MultiProgress`); pnpm |
| P7 | Status verbs (right-aligned "Compiling") | 1 | C (cargo) | cargo `shell.rs` |
| P8 | Machine-readable output (`--message-format json`, ndjson) — **format writer, schema is app-level** | 3 | C | cargo `machine_message`; pnpm ndjson reporter |
| P9 | Verbosity levels / logging | 3 | C | cargo `shell.rs:540` |
| P10 | Prompts (confirm, password) | 2 | I | uv-console; pnpm enquirer |
| P11 | Subprocess spawn with captured/prefixed output | 3 | C | pnpm lifecycle scripts; cargo build scripts |
| P12 | Unicode width + ASCII fallback for glyphs | 3 / 1 | C / I | cargo ASCII fallback |
| P13 | OSC 8 + OSC 9;4 terminal progress | 1 | N | cargo |
| P14 | Windows console enablement | 3 | C/I | cargo `shell.rs:681` |

**Shape.** A reporter/event bus feeding a renderer chosen by stream capability, UI driven from one thread
(`apps-tools.md` Part 4 (b)). No input decoding beyond prompts; no full-screen. This archetype is satisfiable by
"style + width + live region + progress + prompts + plumbing", with **no event runtime**.

## 3. Container / infra tool (docker-cli, gh, kubectl, k9s)

Detail: `slices/apps-tools.md` Part 2.

| # | Capability | Freq /4 | Crit | Key evidence |
|---|---|---|---|---|
| I1 | Tables with column alignment, tty vs non-tty modes, truncation | 3 (+k9s widget) | C | gh `table_printer.go`; docker tabwriter fork; kubectl `liggitt/tabwriter` |
| I2 | Output format selector (`-o json/yaml/jsonpath/template`, `--json --jq`) — **selector hook only**, engines out of scope | 3 | C | kubectl printers; gh `--jq` |
| I3 | Watch / refresh mode | 4 | C | kubectl `--watch`; docker stats |
| I4 | Raw tty passthrough + resize + signal forwarding (exec/attach) | 2 | C | docker `cli/command/container/tty.go:98` |
| I5 | Streaming output | 3 | C | — |
| I6 | Prompts with accessible/non-interactive variant + "can prompt" predicate | 2 | C (gh) | gh `pkg/prompter`, `iostreams.go:276,475` |
| I7 | Pager (`$PAGER`) with fallback | 1 | C (gh) | gh `StartPager` |
| I8 | Spinner with non-TTY fallback | 1 | I | gh `iostreams.go:304-316` |
| I9 | External editor | 3 | I | kubectl `editor.go` |
| I10 | Plugins as external executables | 4 | I | — (process helper only) |
| I11 | Stream object: tty bit per stream, colour, width, injectable for tests | 3 | C | gh `iostreams.go:101-199`; docker `cli/streams/*.go` |
| I12 | Untrusted-text sanitiser (strip control sequences) | 2 | C | gh `untrusted.go`; k9s `prompt.go:157` |
| I13 | Full-screen dashboard (page stack, tables, filter prompt, skins, suspend) | 1 (k9s) | C for k9s | k9s on tview |
| I14 | Deep sub-command tree, exit codes, completion | 4 | C | (provided by `aclida_cli` today) |
| I15 | Windows console handling | 4 | C | docker `streams/out.go:52` |

**Shape.** kubectl proves a deep CLI works with zero decoration; docker shows progress as a *protocol*; gh needs a
full "IOStreams" object (prompter, pager, spinner, tty bits, sanitiser); the dashboard layer is used by 1 of 4
(`apps-tools.md` Part 4 (b)).

## 4. Interactive TUI (lazygit, fzf, btop; k9s partially)

Detail: `slices/apps-tools.md` Part 3.

| # | Capability | Freq /3 | Crit | Key evidence |
|---|---|---|---|---|
| T1 | Raw mode, alt-screen, resize, terminal session guard restoring on every exit | 3 | C | btop signals `263-317` |
| T2 | Input parser: keys, SGR mouse, paste, focus | 3 | C | btop `btop_input.cpp:131`; fzf `light.go` |
| T3 | Event loop on one thread, producers on others posting closures/messages | 3 (+k9s) | C | k9s `QueueUpdateDraw`; lazygit `Update*` |
| T4 | Panels / layout engine, scrolling lists, selectable tables | 3 | C | lazygit (gocui fork), btop |
| T5 | Fuzzy matcher with bonus scoring and match positions | 2 (+k9s) | C | fzf `src/algo/algo.go` |
| T6 | Mouse | 3 | C/I | lazygit C |
| T7 | Keymaps: action ↔ key, user override, generated help | 3 | C | fzf `--bind`; lazygit keybinding config |
| T8 | Themes with colour-depth fallback | 3 | C | btop themes `155-173`; fzf `options.go:726` |
| T9 | Suspend/resume | 3 | C | — |
| T10 | Subprocess + PTY, embed child ANSI output | 2 | C | lazygit `cmd_obj_runner:261` |
| T11 | Inline partial-screen mode; `/dev/tty` input while stdin is data | 1 (fzf) | C for fzf | fzf `--height` |
| T12 | Render performance: single write per frame, sync output, content-only updates | 3 | C | btop single-write frames + 2026 |
| T13 | Charts: braille graphs, meters | 1 (btop) | C for btop | btop |
| T14 | Text area (multi-line) | 1 (lazygit) | I | lazygit `text_area.go` |
| T15 | Non-interactive filter mode (`fzf --filter`) | 1 | I | fzf |

## 5. Cross-archetype matrix (capability groups)

| Capability group | AI harness | Package mgr | Infra | Interactive | Layer it implies |
|---|---|---|---|---|---|
| Stream capability record (tty per stream, colour level, width, CI, NO_COLOR) | C | C | C | C | detection (termicap) |
| Styled text value + colour downgrade at the write boundary | C | C | C | C | style core |
| Unicode width / graphemes / wrap / truncate | C | C | C | C | text core |
| Tables (static) | I (markdown) | N | C | — | static layout |
| Structured-output writer hook (JSON lines / format selector) | C | C | C | N | plumbing hook |
| Live region + logs above + throttle | C | C | I | — | line-mode renderer |
| Progress bars / spinners (+ non-TTY fallback) | I (spinner) | C | I | — | line-mode widgets |
| Line-mode prompts (confirm/select/text/password) + accessible variant | (as widgets) | I | C (gh) | — | interaction core + line renderer |
| Raw mode + terminal session guard + signals | C | I (prompts) | C (exec) | C | OS boundary |
| Input decoding (keys, kitty, paste, mouse, focus) | C | I (prompts) | I | C | input core |
| Event runtime (message queue, timers, producers) | C | — | I (watch, k9s) | C | runtime |
| Cell / line buffer + diff renderer | C | — | I | C | render core |
| Inline viewport + scrollback commit | C | (live region) | — | I (fzf) | render core |
| Multi-line editor core (history, undo, completion hooks) | C | — | — | I | editor |
| Fuzzy matcher | C | — | I | C | standalone |
| Widgets (list, table, text area, dialog, scroll view) | C | — | C (k9s) | C | widgets |
| Constraint layout (flex / ratios) | I | — | C (k9s) | C | layout |
| Markdown renderer (streaming) + highlighter hook | C | — | N (gh) | — | rich text |
| Diff renderer | C | — | — | I (lazygit) | rich text |
| Process spawn + PTY + vt parsing of child output | C | C (spawn) | C | C | process |
| Pager / external editor launch | I | — | C/I | I | process helpers |
| OSC 8 / 52 / 9 / 777 / title / images | I–N | N | — | N | sequences |
| Config / XDG paths, file logging, verbosity | I | C | I | C | plumbing |
| Sanitiser for untrusted text | I (tool output) | — | C | — | text core |
| i18n | — | — | — | N (lazygit) | plumbing (exists in cli) |

## 6. Derived design requirements

DR-1. **Two output families must share one text model.** Static/line-mode output (package managers, infra) and
cell/line-diff rendering (harnesses, TUIs) both consume "styled spans with known width". One intermediate
representation (span/segment line), not ANSI-embedded strings (`current-split-assessment.md` F2).

DR-2. **Inline-first rendering.** The render core must support an inline viewport with scrollback commit and
resize re-render as a first-class mode; full-screen is a configuration of the same renderer (H1, H2, H22, T11).

DR-3. **Package managers and infra tools must not pay for the event runtime.** Live region, progress, spinner,
tables and prompts must be usable with no runtime task, from a caller-driven loop (P-archetype shape; indicatif
draws in the caller thread, `slices/rust-and-others.md` § 3.4).

DR-4. **Non-TTY degradation is a library contract, not an app afterthought** (P2, I6, I8, H14): every
interactive component has a defined non-TTY behaviour (plain line, hidden, error "cannot prompt").

DR-5. **Terminal session guard** — one object that owns raw mode, alt-screen, mouse/paste/kitty/focus modes and
restores them on every exit path including exceptions, signals and suspend (H15, H17, T1).

DR-6. **Pure cores where the bugs are**: input decoding, width/wrap, buffer diff, editor buffer, fuzzy scoring,
layout solving, progress rate/ETA maths are all pure, bounded and heavily used — SPARK Gold targets.

DR-7. **Hooks, not engines**, for highlighting (H9), structured-output formats (I2, P8, H14) and markdown parsing
of exotic extensions; the library supplies the token → style and value → writer seams.

DR-8. **Windows is not optional**: every archetype has Windows console code (H20, P14, I15; btop the only
exception). The OS boundary must cover console modes, VT enable, input records, ConPTY.
