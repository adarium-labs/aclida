# Slice: rust-and-others (Claude track, reader)

Paths are repo-relative to `/home/heziode/workspaces/aclida-next`. `R=existing/tui-frameworks/rust`,
`L=existing/layout-frameworks`. Items tagged `[memory]` are not backed by a file read in this study.
Evidence is gathered with targeted greps (manifests, entry points, key types); sizes are in lines.

Slice contents: Rust (crossterm, ratatui family, indicatif, console, dialoguer, inquire, reedline, nucleo,
tui-textarea, anstyle, wezterm-termwiz), Java (jline3, lanterna), .NET (Terminal.Gui, spectre.console), C
(notcurses, linenoise, ncurses-snapshots).

---

## 1. crossterm (Rust)

### 1.1 Identity
- Path `R/crossterm`; Rust, v0.29.0, edition 2024, MSRV 1.85 (`R/crossterm/Cargo.toml:3,12-13`). "A crossplatform terminal library for manipulating terminals" (`Cargo.toml:5`).
- Layers: terminal I/O backend (raw mode, size, alt-screen), input parsing (bytes → events), event runtime (poll/read/stream), styling (SGR, colours, hyperlinks), clipboard (OSC 52). No layout, no widgets, no capability database.

### 1.2 Capability inventory
| Capability | Evidence |
|---|---|
| Raw mode (Unix termios via `rustix`, saved-state mutex, idempotent) | `R/crossterm/src/terminal/sys/unix.rs:52-66` |
| Controlling-TTY fallback: stdin if a tty, else open `/dev/tty` | `R/crossterm/src/terminal/sys/file_descriptor.rs:49-60` |
| Windows raw mode / console mode | `src/terminal/sys/windows.rs:31` |
| Windows VT enablement (`ENABLE_VIRTUAL_TERMINAL_PROCESSING`) with ANSI-support probe | `src/ansi_support.rs:5,17` |
| Terminal size | `src/terminal.rs:141` |
| Alt screen, line wrap, scroll up/down, clear, set size | `src/terminal.rs:166-471` |
| Synchronized update (mode 2026) as `BeginSynchronizedUpdate`/`EndSynchronizedUpdate` | `src/terminal.rs:540-600` |
| Kitty keyboard flags query (`supports_keyboard_enhancement`) and CSI `?…u` parse | `src/terminal/sys/unix.rs:100`, `src/event/sys/unix/parse.rs:262` |
| Primary device attributes (DA1) parse, used as query sentinel | `parse.rs:294` |
| Key/mouse/focus/paste events; modifiers; `KeyCode` | `src/event/key_code.rs` (544), `key_event.rs`, `mouse.rs`, `modifiers.rs` |
| CSI-u (kitty) key decoding, SGR mouse, bracketed paste, UTF-8 assembly | `parse.rs:499,723,818,830` |
| OSC 52 clipboard (feature `osc52`) | `Cargo.toml:41-42`, `src/clipboard.rs` |
| Hyperlinks (OSC 8) in style | `src/style/hyperlink.rs` |
| Command abstraction (`write_ansi` + `execute_winapi`) | `src/command.rs:12-55` |

### 1.3 API shape
- **Imperative, immediate, no state held**: `enable_raw_mode()`, `execute!(stdout, EnterAlternateScreen, EnableMouseCapture)`, then `event::poll(timeout)` / `event::read()` (`src/event.rs:234,279`). `Command` trait (`src/command.rs:12-29`) is a value that writes an ANSI string, plus a Windows-legacy fallback `execute_winapi` and `is_ansi_code_supported` (`:36`): one command type, two renderers.
- Event type is a plain enum `Event::{Key,Mouse,Resize,FocusGained/Lost,Paste}` [memory for variant names; types in `src/event.rs`].

### 1.4 Architecture
- Layers: `terminal/sys/{unix,windows}` → `event/sys/{unix,windows}` (parser + poll) → `event/source` (platform `EventSource`, `src/event/source.rs`) → `event/read.rs` (`InternalEventReader`, filter, queue; `read.rs:14,44`) → public `poll`/`read`/`EventStream` (`stream.rs`).
- **Concurrency**: single global reader behind a mutex; user thread calls `poll(timeout)`. Unix source = `mio::Poll` registering the tty fd and a `signal-hook` SIGWINCH source (`src/event/source/unix/mio.rs:16,42-50,98,125-126`); alternative `use-dev-tty` feature polls raw fds and a self-pipe for WINCH (`source/unix/tty.rs:57,68`). Windows source = `WaitForMultipleObjects` over console handle + waker event (`src/event/sys/windows/poll.rs:8,37-54`). `EventStream` (feature `event-stream`) spawns a wake task that bridges the blocking poll to `futures::Stream` (`src/event/stream.rs:36-53`). So: **one OS thread reads, user code multiplexes by timeout**; async is an adapter.
- Parser: a pure function `parse_event(&[u8], input_available) -> io::Result<Option<InternalEvent>>` (`parse.rs:26-30`); `Ok(None)` = "need more bytes". Lone ESC is disambiguated by `input_available` (`parse.rs:34-41`): ESC is emitted only when no further input is pending. Dispatch on byte 1 (`O` SS3, `[` CSI → `parse_csi` `:137`). The 1610-line file is mostly tests.
- Rendering: none (callers emit commands; `queue!`+`flush`).

### 1.5 Crate/package split
- One crate; Windows split out as `crossterm_winapi` (separate repo/crate) (`Cargo.toml:55-57`). Features gate dependencies: `events` (mio, signal-hook), `event-stream` (futures-core), `bracketed-paste`, `serde`, `osc52` (base64), `use-dev-tty` (filedescriptor, rustix process) (`Cargo.toml:21-44`). Default = `["bracketed-paste","events"]`.
- Rationale `[inference]`: terminal backend is the leaf that every TUI shares; ratatui depends on it through an adapter crate (see §2) because crossterm version churn (0.28 vs 0.29 features, `ratatui/Cargo.toml:34-37`) must not leak.

### 1.6 Platform layer
- Unix: termios via rustix; signals: only SIGWINCH is handled (SIGTSTP/SIGINT/SIGCONT left to the app). Windows: console API, VT enable, WaitForMultipleObjects. No ConPTY handling (consumer side only).
- Non-TTY: `/dev/tty` fallback (§1.2). No NO_COLOR/dumb handling here (that lives in `console`, `anstyle` ecosystem, §5).
- Kitty protocol, bracketed paste, mouse (SGR), focus, sync output, OSC 8, OSC 52: all present (table above). Graphics: no.

### 1.7 Unicode width
- None in crossterm; widths are the consumer's concern (ratatui uses `unicode-width`, §2.7).

### 1.8 Ideas to copy
- **Input parser as pure function over a byte slice returning `Option`** (need-more-data) — maps directly to a SPARK Gold `Parse (Buffer; More_Input) return Result` with a bounded consumed-count postcondition. High value.
- `Command` value + renderer split → `Command` interface with `Write_ANSI`; Windows fallback is a separate implementation behind the same interface.
- Idempotent raw-mode enter/leave with saved termios stored once (`unix.rs:52-66`).
- Synchronized-update wrapper pair.

### 1.9 Pitfalls
- Global mutable reader and raw-mode state (mutex statics): hard to prove / test; Ada equivalent should be a protected object or an explicit handle.
- ESC disambiguation depends on a racy "is input available" probe; no timeout-based disambiguation (`parse.rs:36-41`).
- Windows legacy path doubles every command's surface (`execute_winapi`).

---

## 2. ratatui family (ratatui, ratatui-core, -widgets, -crossterm, -termion, -termwiz, -macros)

### 2.1 Identity
- Path `L/ratatui` workspace (`L/ratatui/Cargo.toml:1-14`); Rust edition 2024, MSRV 1.88 (`:25-26`). `ratatui` 0.30.0, `ratatui-core` 0.1.0, `ratatui-widgets` 0.3.0, `ratatui-macros` 0.7.0, backends 0.1.0 (`:49-56`).
- Layers: layout, styling, text model, cell buffer + diff, backend abstraction, terminal/frame/viewport management, widgets, macros. No input, no event runtime (delegated to crossterm/termion/termwiz).

### 2.2 Capability inventory
| Capability | Evidence |
|---|---|
| Constraint layout over `kasuari` (Cassowary) with `Flex`, spacers, spacing, margin | `L/ratatui/ratatui-core/src/layout/layout.rs:10-11,136,738`; `flex.rs`; `constraint.rs` (526); `rect.rs` (1114) |
| Layout cache (thread_local with `std`, `critical-section` mutex for `no_std`) | `layout.rs:35-56,317-323`; feature `layout-cache` (`ratatui-core/Cargo.toml:41-42`) |
| `Buffer`/`Cell` + `diff` | `ratatui-core/src/buffer/buffer.rs` (1582), `cell.rs`, `diff.rs:89,110,130,166` |
| Per-cell display width, wide-char skip handling | `buffer/cell_width.rs` (160), `diff.rs:130` |
| `Backend` trait: `draw`, cursor ops, `append_lines`, flush | `ratatui-core/src/backend.rs:166-212`; `terminal/backend.rs` |
| `Terminal`, `Frame`, `Viewport::{Fullscreen,Inline,Fixed}`, `insert_before` | `ratatui-core/src/terminal/{render,frame,viewport,inline}.rs`; `viewport.rs:62`; `inline.rs:109` |
| Style: `Color`, `Modifier`, `Style`, `Stylize`; palette feature | `ratatui-core/src/style.rs:16-88`; workspace dep `palette` (`Cargo.toml:41`) |
| Text model `Span/Line/Text`, wrap/reflow | `ratatui-core/src/text/`, `ratatui-widgets/src/reflow.rs` |
| Widgets: Block, Paragraph, List, Table, Tabs, Gauge, Chart, BarChart, Sparkline, Canvas, Calendar, Scrollbar, Clear | `ratatui-widgets/src/*.rs` listing |
| Backends | `ratatui-crossterm/src/lib.rs` (1171), `ratatui-termion`, `ratatui-termwiz` (one `lib.rs` each) |
| Macros for layout/line/span/text/row | `ratatui-macros/src/*.rs` |

### 2.3 API shape
- **Immediate mode, widget-as-value**: `Widget::render(self, area: Rect, buf: &mut Buffer)` (`ratatui-core/src/widgets/widget.rs:70-76`); `StatefulWidget` adds an associated `State` (`stateful_widget.rs:124-130`). App owns state and event loop; `terminal.draw(|frame| …)` (`terminal/render.rs:80`) with `ratatui::init()/run(f)` conveniences (`ratatui/src/init.rs:318`). **No MVU framework, no widget tree, no retained mode**; the app writes its own loop.

### 2.4 Architecture
- Render pass: `try_draw` → `autoresize` → user callback fills current `Buffer` → diff against previous → `backend.draw(changes)` → flush → `swap_buffers` (`terminal/render.rs:188-218`; doc steps `:28-32,115-119`). **Strategy = double cell buffer + cell diff**, backend gets an iterator of changed cells (`backend.rs:166`). `diff.rs` skips cells flagged skip or with forced width (`:110,130,164-168`) to handle multi-width glyphs/graphics.
- No explicit synchronized-output (2026) in core (grep of `terminal/*.rs`, `ratatui-crossterm/src/lib.rs` found only unrelated "synchronized" words); apps wrap with crossterm commands `[inference]`.
- Concurrency: none in the library; render is synchronous on the caller thread. Layout cache is thread-local (`layout.rs:49`).
- Inline viewport: `Viewport::Inline(n)` reserves n lines in scrollback and `insert_before` pushes history above (`inline.rs:109`): the key piece for AI-harness-style UIs.

### 2.5 Crate split and rationale (author-stated)
Dependency direction (`L/ratatui/ARCHITECTURE.md:86-98`):
```mermaid
graph TD
  ratatui --> ratatui_widgets
  ratatui --> ratatui_core
  ratatui --> ratatui_crossterm
  ratatui --> ratatui_termion
  ratatui --> ratatui_termwiz
  ratatui --> ratatui_macros
  ratatui_widgets --> ratatui_core
  ratatui_crossterm --> ratatui_core
  ratatui_termion --> ratatui_core
  ratatui_termwiz --> ratatui_core
  ratatui_crossterm --> crossterm
  ratatui_termwiz --> termwiz
  ratatui_termion --> termion
```
- Stated reasons (`ARCHITECTURE.md:9-10, 105-126`): "improve modularity, reduce compilation times, enable more flexible dependency management, and provide better API stability for third-party widget libraries". `ratatui-core` is "designed for maximum stability"; widget libraries depend on it; backends are isolated from core churn; `ratatui` can evolve freely via re-exports. Origin: RFC issue #1388, PRs #1459/#1460/#1508 (`ARCHITECTURE.md:187-190`; `CHANGELOG.md:861,1522`).
- Release 0.30.0 headline: "no_std support for embedded targets, modularized architecture" (`CHANGELOG.md:15`); `no_std` was made explicit in core (`CHANGELOG.md:227,829`) with `std` as a feature and `critical-section` for the cache (`ratatui-core/Cargo.toml:41,69`).
- Features on the facade select backend: default `crossterm, underline-color, all-widgets, macros, layout-cache` (`ratatui/Cargo.toml:30`); `crossterm_0_28`/`crossterm_0_29` select backend crate version (`:34-37`).
- Granularity lesson: facade + core + widgets + one crate per backend. The **backend per crate** lets a third-party backend avoid depending on widgets; the core is the only API-stable surface.

### 2.6 Platform layer
Delegated to the backend crate (crossterm default). `Backend` trait is deliberately tiny (draw cells, cursor, clear, size, flush) (`backend.rs:166-212`). Termwiz backend gives Windows-legacy + terminfo path `[inference]`.

### 2.7 Unicode width
`unicode-width`, `unicode-segmentation`, `unicode-truncate` as direct deps of core (`ratatui-core/Cargo.toml:80-82`); per-cell width in `buffer/cell_width.rs`.

### 2.8 Ideas
- **Cell buffer + diff** is pure and finite: `Buffer` (fixed-size array of `Cell`), `diff(prev,next)` — ideal SPARK Gold core (index bounds, no allocation beyond buffer). The diff skips wide-char continuation cells (`diff.rs:110,130`).
- **Layout**: Cassowary via `kasuari` is heavy (2926-line `layout.rs` incl. tests); a simplified deterministic solver (Length/Percentage/Ratio/Min/Max/Fill with explicit priority) is provable; caching exists *because* the solver is slow (`layout.rs:35-56`).
- `Viewport::Inline` + `insert_before` model.
- `Backend` trait ≈ Ada interface with ≈8 primitives; backends as separate crates behind Alire features.
- Widget = `render(area, buf)` pure function of (state, area) → buffer writes; testable with `TestBackend`/buffer asserts (`buffer/assert.rs`).

### 2.9 Pitfalls
- Monolith → 5-crate split took ~two years of RFC/PRs and a 0.30 breaking release (`BREAKING-CHANGES.md:101-229`); 0.28/0.29 crossterm duality forced version features.
- Layout algorithm behaviour changes (`Flex::Legacy` kept for compatibility, `BREAKING-CHANGES.md:147,764`); layout cache opt-in in core (`:229`).
- `ratatui-termion` excluded from default workspace because it does not compile on Windows (`Cargo.toml:6-10`).


---

## 3. indicatif (Rust)

### 3.1 Identity
- `R/indicatif`, v0.18.6, edition 2021, "A progress bar and cli reporting library" (`R/indicatif/Cargo.toml:3,6`). Layers: progress+spinners, text formatting (templates, human bytes/duration), draw-target abstraction. Sits on `console` (`Cargo.toml:15`).

### 3.2 Capability inventory
| Capability | Evidence |
|---|---|
| `ProgressBar` (position/len/message, spinner via steady tick) | `R/indicatif/src/progress_bar.rs:26-30,182` |
| `MultiProgress` (add/insert/remove, `println`, `suspend`, `clear`) | `src/multi.rs:140,207-329` |
| Draw targets: stdout/stderr at N Hz (default 20), hidden when not a TTY or `TERM=dumb`, custom `TermLike` | `src/draw_target.rs:29,49-80,136-140`; `src/term_like.rs:8-60` |
| Rate limiter with burst capacity | `src/draw_target.rs:446-490` |
| `ProgressStyle` templates `{bar} {pos}/{len} {eta}` with user-defined keys (`ProgressTracker`) | `src/style.rs:28,145,153` |
| ETA/rate estimator (doubly smoothed steps/sec) | `src/state.rs:417-434` |
| Iterator adapters, `wrap_read/write`, async stream wrap, rayon par-iter | `src/iter.rs`, `src/rayon.rs`, feature `futures` (`Cargo.toml:41`) |
| In-memory target for tests via `vt100` emulator | `src/in_memory.rs`, feature `in_memory` (`Cargo.toml:40`) |
| Human formatting: bytes (`unit-prefix`), durations | `src/format.rs`, `Cargo.toml:17` |

### 3.3 API shape
Imperative handle objects, cheap `Clone`: `ProgressBar` = `Arc<Mutex<BarState>>` + lock-free `Arc<AtomicPosition>` + optional `Ticker` (`progress_bar.rs:26-30`). Worker threads call `pb.inc(1)` from anywhere. `MultiProgress::add(pb)` re-targets the bar's draw target to a shared `MultiState` (`draw_target.rs:63`, `Arc<RwLock<MultiState>>`).

### 3.4 Architecture (MultiProgress draw-target + thread model)
```mermaid
graph LR
  W1[worker thread inc] -->|AtomicPosition| PB[ProgressBar]
  T[Ticker thread] -->|lock BarState, tick| PB
  PB -->|drawable?| DT[ProgressDrawTarget]
  DT -->|rate_limiter.allow| RL[RateLimiter]
  DT -->|Multi variant| MS[MultiState RwLock]
  MS -->|ordered visual lines, zombie reaping| TERM[Term buffered stderr]
```
- **Threads**: no global render thread. Each `ProgressBar` redraws *synchronously in the caller's thread* when the rate limiter allows (`draw_target.rs:183-222`: `drawable(force_draw, now)` returns `None` unless `force_draw || rate_limiter.allow(now)`). A **per-bar optional ticker thread** (`enable_steady_tick`, `progress_bar.rs:182`) exists only for spinners/idle bars: it holds a `Weak<Mutex<BarState>>`, ticks, drops the lock, then waits on a `Condvar` with timeout (`progress_bar.rs:710-790`); it exits when the bar is finished or the `Weak` dies, and `Drop` joins it (`:714-718`).
- **Rate limiter**: token bucket, `interval = 1000/rate` ms, `MAX_BURST` capacity, carries the sub-ms remainder (`draw_target.rs:446-490`). Position updates use atomics (`AtomicPosition`, `state.rs:27,247`) so hot loops do not lock on every `inc`.
- **Multi draw**: `MultiState` keeps an ordered list of bars and the number of lines drawn; each redraw moves the cursor up N lines, rewrites the visible lines, clears leftovers. **Zombie algorithm**: a dropped-but-unfinished bar stays on screen until the next `println`/`suspend` (`multi.rs:106-135,353-376`). `println(msg)` prints above the bars; `suspend(f)` hides bars while the closure prints (`multi.rs:310-329`).
- **Rendering strategy**: line-oriented repaint (relative cursor moves + clear_line), *not* a cell diff; output goes through `Term::buffered_stderr` and is flushed per frame (`draw_target.rs:49-60`). No synchronized-output mode.
- Non-TTY: a hidden target draws nothing (`draw_target.rs:76-80`); callers add their own plain-log fallback.

### 3.5 Crate split / features
Single crate; optional deps: `rayon`, `tokio` (io-util), `futures-core`, `unicode-segmentation`+`unicode-width`, `vt100` (test emulation), `web-time` for wasm (`Cargo.toml:15-41`). `console` is the only structural dependency, with `default-features=false, features=["ansi-parsing","std"]` (`:15`): terminal state/width/styling are not reimplemented. Author-stated rationale not found; `[inference]` progress is a policy layer above a terminal-abstraction layer.

### 3.6 Platform / 3.7 Unicode
Delegated to `console` (§4). Width: `unicode-width` default, `improved_unicode` adds grapheme segmentation (`Cargo.toml:37-39`).

### 3.8 Ideas to copy
- **Draw target as an interface** (`TermLike`: width/height, cursor moves, write_line, clear_line, flush — `term_like.rs`) → one Ada interface; test target with an in-memory emulator.
- **Token-bucket rate limiter** is pure integer arithmetic → SPARK candidate (`draw_target.rs:462-490`). **Estimator** and **template parser/renderer** are pure functions.
- **Decouple counting from drawing**: atomic position + lock-free `inc`, draw only when due. Ada: protected object holding the counter; one render task or caller-driven draw.
- Zombie/suspend semantics for logs interleaved with bars (needed for the package-manager archetype).
- Weak-reference ticker so abandoned bars cannot keep a thread alive; Ada analogue: task terminating on a protected "finished" flag with a timed entry.

### 3.9 Pitfalls
- N bars with steady tick = N threads (`progress_bar.rs:739`); one shared ticker would be better.
- `TermLike::height` default `20` marked FIXME for the next major (`term_like.rs:22-25`).
- Multi-bar correctness relies on cursor-up arithmetic with wrapped lines; resize races `[inference]`.

---

## 4. console (Rust)

### 4.1 Identity
`R/console`, v0.16.6, "A terminal and console abstraction for Rust" (`R/console/Cargo.toml:2-4`). Layers: capability detection (env + isatty), styling, text measure (ANSI strip, width, truncate), line-mode terminal I/O (read_key, read_line, secure line), cursor helpers. ~4.5k lines.

### 4.2 Capability inventory
| Capability | Evidence |
|---|---|
| `Term` handle (stdout/stderr/buffered/read-write pair) | `R/console/src/term.rs:154-221` |
| `TermFeatures`: attended, colours, true colour, msys tty, emoji, `TermFamily` | `term.rs:83-150` |
| Colour policy: `NO_COLOR`, `CLICOLOR`, `CLICOLOR_FORCE`, `COLORTERM=truecolor/24bit`, dumb | `src/utils.rs:15-18,46-50`; `src/unix_term.rs:25-41`; `term.rs:571-578` |
| `Style`/`Color` (8/256)/`StyledObject` | `utils.rs:139-148,283,608` |
| `measure_text_width`, ANSI parsing/stripping (`ansi-parsing`) | `utils.rs:115`; `src/ansi.rs` (639) |
| `read_key`/`Key`/`read_secure_line`/`read_line_initial_text` | `term.rs:267-372`; `src/kb.rs`; `unix_term.rs:130,250,343` |
| Cursor move, clear line/screen/last N lines, title, show/hide cursor | `term.rs:429-527` |
| Windows: enable `ENABLE_VIRTUAL_TERMINAL_PROCESSING` when possible, else legacy console colours; `ReadConsoleInputW` keys | `src/windows_term/mod.rs:133-146,418-529`; `windows_term/colors.rs` (450) |
| macOS quirk: ttys cannot be polled, use `select` | `unix_term.rs:199-209` |
| wasm stub | `src/wasm_term.rs`; `lib.rs:113-118` |

### 4.3 API/architecture
Imperative, **blocking**, no event loop. `read_single_key` sets termios raw for one key, then restores (no persistent raw session); escape sequences are completed with a short timed poll (`unix_term.rs:250-343`). Features `std`, `alloc`, `unicode-width`, `ansi-parsing`, `windows-console-colors` (`Cargo.toml:25-30`) give a `no_std`+`alloc` subset.

### 4.4 Split rationale
`[inference]` `console` is the shared substrate for `indicatif` and `dialoguer` (all `console-rs` org, `Cargo.toml` homepage/repository fields): one crate owns "what terminal am I on and how do I style/measure text"; the two policy crates (progress, prompts) depend on it and not on each other.

### 4.5 Ideas / pitfalls
- Colour policy is ~10 lines of env + isatty rules: in Aclida this belongs in `termicap`, not in a second env-sniffing copy.
- Pitfall: `Style` consults process-global "colors enabled" state `[memory]` — hard to reason about; Ada should pass a policy value.
- Pitfall: no persistent raw mode, no resize event, no mouse: unsuitable as a TUI base.

---

## 5. dialoguer (Rust)

- `R/dialoguer`, v0.12.0, "A command line prompting library" (`Cargo.toml:3-4`), 3.4k lines. Layer: line-mode prompts. Depends on `console` + `shell-words`; features `editor` (tempfile), `password` (zeroize), `fuzzy-select` (fuzzy-matcher), `history`, `completion` (`Cargo.toml:16-29`).
- Prompts: Confirm, Input (validator/history/completion/initial text), Password, Select, MultiSelect, Sort, FuzzySelect, Editor (`src/prompts/*.rs`, `src/edit.rs`).
- **Theme trait** with ~20 `format_*` methods writing to `&mut dyn fmt::Write` (`src/theme/mod.rs:17-259`); `SimpleTheme`, `ColorfulTheme` (`theme/simple.rs:4`, `colorful.rs:10`). Rendering is separated from interaction via `TermThemeRenderer`, which tracks lines drawn so it can `clear()` them (`prompts/select.rs:6,203,248-301`). **Interaction loop**: hide cursor, loop `term.read_key()`, mutate selection, re-render, show cursor on exit (`select.rs:218-290`).
- Non-TTY: `if !term.is_term()` returns an error (`select.rs:194`) — prompts refuse rather than degrade to defaults.
- Ideas: Theme-as-interface (render separate from state machine); prompt state is a pure reducer `(State, Key) → State` provable in SPARK (index in range, wrap-around), rendering in a separate non-SPARK unit. Pitfalls: blocking `read_key` only (no resize/timer); no cancellation contract beyond Esc/`interact_opt`.

---

## 6. inquire (Rust)

- `R/inquire` is a workspace of `inquire/` + `inquire-derive/` (derive macros); `inquire` v0.9.5, edition 2018, "interactive prompts on terminals" (`R/inquire/inquire/Cargo.toml:2-4`). Layer: line-mode prompts (Text, Password, Select, MultiSelect, Confirm, CustomType, DateSelect, Editor — dirs under `src/prompts/`).
- **Three-layer split inside one crate**, with the backend chosen by feature: `crossterm` (default), `termion`, `console` (`Cargo.toml:25-42`; `src/terminal/{crossterm,termion,console}.rs`). Each implements a `read_key` (`terminal/crossterm.rs:66`, `termion.rs:44`, `console.rs:27`) into a crate-owned `Key` type.
- **Prompt state machine as a trait**: `Prompt<Backend>` with `setup`, `pre_cancel`, `submit`, `handle(InnerAction)`, `render(&Backend)`, `format_answer` (`src/prompts/prompt.rs:44-112`); a generic driver loops key → `InnerAction` → `handle` → `render`. Rendering goes through per-prompt backend traits (`TextBackend`, `SelectBackend`, `MultiSelectBackend`, `PasswordBackend`, `EditorBackend`, `CustomTypeBackend`) all extending `CommonBackend: InputReader` (`src/ui/backend.rs:15-67`). So keys, state, and drawing are three separable concerns; a test backend exists (`src/terminal/test.rs`).
- **Frame renderer with row hashing**: `FrameRow` stores content + hash, `FrameState` wraps graphemes to terminal width with tab expansion and tracks cursor (`src/ui/frame_renderer.rs:27-186`): a line-diff repaint of the prompt region.
- Errors: `NotTTY` (mapped from errno 25/6), `OperationCanceled`, `OperationInterrupted` (Ctrl-C) as distinct variants (`src/error.rs:15-29,65`) — the cleanest cancel/interrupt/non-TTY contract of the prompt libs.
- Optional: fuzzy (`fuzzy-matcher`), chrono dates, tempfile editor, experimental multi-line input (`Cargo.toml:25-32`).
- Ideas: `Prompt` trait + generic driver maps to an Ada generic package or tagged interface; the three error outcomes as a discriminated result type. Pitfall: backend×prompt trait matrix grows combinatorially (6 backend traits).

---

## 7. reedline (Rust)

### 7.1 Identity
`R/reedline`, v0.53.0, "A readline-like crate for CLI text input" by the Nushell project (`R/reedline/Cargo.toml:1-9`). Layer: **line editor** (multi-line, history, completion, hints, highlight, validation, menus, vi/emacs/helix modes). Source: `engine.rs` 10392 lines, `painting/painter.rs` 4419 lines.

### 7.2 Capability inventory
| Capability | Evidence |
|---|---|
| Editor core: line buffer, graphemes, clip buffer, undo stack, word motions | `R/reedline/src/core_editor/{line_buffer,editor,edit_stack,graphemes,clip_buffer,word}.rs` |
| Edit modes: emacs, vi, helix; keybinding tables (serde) | `src/edit_mode/{emacs,vi,helix,keybindings}.rs` |
| Pluggable traits (all `Send`): `Prompt`, `Menu`, `History`, `Highlighter`, `Validator`, `Hinter`, `EditMode`; `Completer` | `prompt/base.rs:268`, `menu/mod.rs:77`, `history/base.rs:213`, `highlighter/mod.rs:24`, `validator/mod.rs:6`, `hinter/mod.rs:33`, `edit_mode/base.rs:11`, `completion/base.rs:187` |
| Menus: columnar, list, IDE, description | `src/menu/*.rs` |
| History: in-memory, file-backed, SQLite (feature) | `src/history/{file_backed,sqlite_backed}.rs`; `Cargo.toml:57-61` |
| Terminal guards: raw mode, bracketed paste, kitty keyboard, tty mode, semantic prompt (OSC 133) | `src/terminal_extensions/{raw_mode,bracketed_paste,kitty,tty_mode,semantic_prompt}.rs`; `engine.rs:36-37,267-271,631-645` |
| External printer (print lines above the prompt from other threads) via bounded `sync_channel` | `src/external_printer.rs:11,24-38` (feature `external_printer`) |
| Paste handling hooks: paste interceptor, paste-burst | `src/paste_interceptor.rs`, `src/paste_burst_hook.rs` |
| Painter tracking scroll/cursor anchor, prompt-region repaint | `src/painting/painter.rs` (comments `:251-261,364-366,487,580-597`) |
| Auto-pairs, status line | `src/auto_pairs.rs`, `src/status_line.rs` |
| System clipboard (feature) | `Cargo.toml:62`, `arboard` |

### 7.3 API/architecture
- **Imperative blocking `read_line(&mut prompt) -> Signal`**, event loop inside the engine: reads crossterm events, maps via `EditMode` to `ReedlineEvent`, applies to `Editor`, repaints via `Painter`. `Reedline::create().with_highlighter(..).with_completer(..)` builder. Not MVU; the line editor *owns* the input loop while active.
- Concurrency: single thread; other threads can print through `ExternalPrinter` (channel) — the multiplexing answer for "log lines while editing" (`external_printer.rs`).
- **Rendering**: repaint of the prompt + buffer + menu region relative to a remembered anchor row; heavy logic to detect that something else scrolled the terminal (`painter.rs:251-261,580-597`, referencing nushell/reedline#1130). Not full-screen; no cell diff.
- Depends on crossterm (+serde), `nu-ansi-term`, `unicode-width`, `unicode-segmentation`, `strip-ansi-escapes` (`Cargo.toml:15-25`); Windows via `crossterm_winapi`; Unix `rustix` termios.

### 7.4 Crate split
Single crate; heavy optional features (`sqlite`, `system_clipboard`, `external_printer`, `bashisms`). Rationale `[inference]`: a line editor is one cohesive state machine; they split *extension points* into traits rather than into crates.

### 7.5 Ideas / pitfalls
- **Trait list is a ready-made interface checklist** for an Ada line editor: Prompt, EditMode, Completer, Hinter, Highlighter, Validator, History, Menu. `Highlighter` is the owner-sanctioned extension hook (syntax highlighting out of scope).
- **Editor core separated from painter and from terminal**: `core_editor` is a pure buffer model (graphemes, cursor, undo) → SPARK Gold candidate; painter is the I/O layer.
- Pitfalls: 10k-line `engine.rs` and 4k-line `painter.rs` are monoliths; scroll/anchor detection is a long bug tail (many nushell issue references); needs kitty/paste guards that restore on drop (RAII → Ada controlled types).

---

## 8. nucleo (Rust)

### 8.1 Identity
`R/nucleo`, workspace of `nucleo-matcher` v0.3.1 (matcher) and `nucleo` v0.5.0 (async matching engine), "plug and play high performance fuzzy matcher", from the Helix project, MPL-2.0 (`R/nucleo/Cargo.toml:2-5,14-16`; `matcher/Cargo.toml:2-5`). Layer: fuzzy matching (fzf-style) + concurrent result list.

### 8.2 Capability inventory
| Capability | Evidence |
|---|---|
| `Matcher::fuzzy_match/fuzzy_indices` (optimal, Smith-Waterman-like DP) | `R/nucleo/matcher/src/lib.rs:204,218`; `src/fuzzy_optimal.rs` (348) |
| Greedy fuzzy (fast path), substring, exact, prefix match + indices | `lib.rs:338,354,438,454,531,561,596,622`; `fuzzy_greedy.rs`, `exact.rs` |
| Scoring constants (fzf v2 compatible): `SCORE_MATCH=16`, `PENALTY_GAP_START=3`, `PENALTY_GAP_EXTENSION=1`, boundary/camel/non-word/consecutive bonuses | `matcher/src/score.rs:6-48` |
| Bounded workspace: `MAX_MATRIX_SIZE=100 KiB`, `MAX_HAYSTACK_LEN=2048`, haystack over `u16::MAX` rejected | `matcher/src/matrix.rs:9-12,133-137,163-164` |
| Unicode: Latin normalization, case folding, optional grapheme segmentation; `Utf32Str` | `matcher/src/chars/{normalize,case_fold}.rs`; `utf32_str.rs`; features `matcher/Cargo.toml:16-19` |
| Pattern language (fzf atoms: `^`, `$`, `'`, `!`) with `AtomKind`, multi-column | `matcher/src/pattern.rs` (566), `src/pattern.rs` |
| Prefilter (memchr skip) | `matcher/src/prefilter.rs`; dep `memchr` (`Cargo.toml:12`) |
| Async engine: `Nucleo<T>` with `Injector`, `tick`, `snapshot`, rayon thread pool, parallel sort, lock-free `boxcar` append-only vector | `R/nucleo/src/lib.rs:59-96,277-350`; `worker.rs`; `boxcar.rs` (786); `par_sort.rs` (895) |

### 8.3 API/architecture
- Matcher: `&mut Matcher` owns reusable scratch matrices (fixed-size arrays: `haystack: [char; 2048]`, `bonus: [u8; 2048]`, `matrix: [u8; 100 KiB]` — `matrix.rs:133-137`) → no per-call allocation, **bounded by construction**. Result is `Option<u16>` score; indices optional.
- Engine: items pushed from any thread via `Injector` (calls a user `notify` callback, `lib.rs:59-96`); matching runs on a rayon pool with a cancel flag (`worker.rs:34,120`); the UI thread calls `tick(timeout)` and reads an immutable `Snapshot` (`lib.rs:342`). **Event loop is the host's; nucleo only signals "something changed"** — a clean model for TUI integration.

### 8.4 Crate split
Two crates: pure matcher (deps: `memchr`, optional `unicode-segmentation`; no threads) and engine (adds `parking_lot`, `rayon`) (`Cargo.toml:14-16`, `matcher/Cargo.toml:12-19`). Rationale `[inference]`: matcher reusable by anyone (single-shot, e.g. dialoguer/inquire-like prompts) without pulling a thread pool. **Textbook pure-core / concurrent-shell split.**

### 8.5 Ideas / pitfalls
- Matcher scoring is integer-only `u16`, bounded input (2048 chars, 100 KiB matrix): direct SPARK Gold fit (range-checked arithmetic, static bounds), with `Utf32Str` ≈ Ada `Wide_Wide_String` slices.
- Pitfalls: engine uses `unsafe` internally (`worker.rs:165 pub(crate) unsafe fn run`); MPL-2.0 license (copy-left, relevant if porting); lock-free vector is not portable to SPARK — use protected object + snapshot copy.

---

## 9. tui-textarea (Rust)

- `R/tui-textarea`, v0.7.0, "simple yet powerful text editor widget for ratatui and tui-rs" (`R/tui-textarea/Cargo.toml:2,6-9`). Layer: multi-line editor widget (not a line editor). ~4.8k lines; `textarea.rs` 2433.
- Features gate **backend/ratatui version matrix**: `crossterm`, `termion`, `termwiz`, `no-backend`, plus `tuirs-*` for legacy `tui` 0.19 and crossterm 0.25 (`Cargo.toml:21-32`); optional `search` (regex), `serde` (`:30-32`). This matrix is a cautionary tale (see §19.4).
- Model: `Vec<String>` lines + cursor + selection + `History` undo/redo (`src/history.rs:126-169`, edit records applied to `lines`), `CursorMove` enum (`cursor.rs:18`), scroll viewport (`scroll.rs`), regex search (`textarea.rs:2204-2310`), per-line highlight spans (`highlight.rs`), word motions (`word.rs`). **Input is backend-neutral**: `TextArea::input(impl Into<Input>) -> bool` (`textarea.rs:272`); `src/input/` converts crossterm/termion/termwiz events into its own `Input`.
- Render: `textarea.widget()` returns a ratatui `Widget` (`textarea.rs:1653`).
- Ideas: model (lines, cursor, undo as edit records) separable from widget; fuzz target dir exists (`tui-textarea/fuzz`) — evidence that an editor buffer wants property/fuzz tests (in Ada: SPARK proof of cursor-in-bounds). Pitfall: `Vec<String>` with char-index cursors vs grapheme clusters (uses `unicode-width` only, `Cargo.toml:41`); reedline's `graphemes.rs` is more careful.

---

## 10. anstyle family (Rust, `rust-cli` org)

### 10.1 Identity and split
`R/anstyle` is a workspace of **20 small crates** (`R/anstyle/Cargo.toml:2` `members = ["crates/*"]`); README groups them as core, parsers, converters, integrations, utilities (`R/anstyle/README.md:1-24`). Line counts (src): `anstyle` 1648, `anstream` 2562, `anstyle-parse` 1378, `anstyle-lossy` 559, `anstyle-wincon` 473, `anstyle-hyperlink` 475, `anstyle-progress` 301, `anstyle-query` 242, `colorchoice` 115.

```mermaid
graph TD
  anstyle[anstyle: Style Color Effects, no_std]
  query[anstyle-query: env/CI/NO_COLOR/truecolor lookup]
  choice[colorchoice: global ColorChoice atomic]
  parse[anstyle-parse: VT state machine, no_std]
  wincon[anstyle-wincon: legacy Windows console]
  lossy[anstyle-lossy: RGB/256/16 downgrade]
  stream[anstream: AutoStream, strip, adapters]
  hyper[anstyle-hyperlink: OSC 8]
  prog[anstyle-progress: OSC 9;4]
  stream --> anstyle
  stream --> parse
  stream --> choice
  stream --> query
  stream --> wincon
  wincon --> anstyle
  lossy --> anstyle
  integ[anstyle-crossterm / -termcolor / -syntect / -owo-colors / -yansi / -ansi-term] --> anstyle
```
(dependency edges per `R/anstyle/crates/anstream/Cargo.toml:33-43`; others `[inference]` from crate descriptions.)

### 10.2 Capabilities
| Capability | Evidence |
|---|---|
| Value types: `Color` (Ansi/Ansi256/Rgb), `Ansi256Color(u8)`, `RgbColor(u8,u8,u8)`, `Effects(u16)` bitset, `Style` | `crates/anstyle/src/color.rs:4,352,476`; `effect.rs:9`; `style.rs:18` |
| `no_std` core | `anstyle/src/lib.rs:47`; keyword `no_std` (`Cargo.toml:6`) |
| Env queries: `clicolor`, `clicolor_force`, `no_color`, `term_supports_color`, `term_supports_ansi_color`, `truecolor`, `is_ci` | `anstyle-query/src/lib.rs:23,34,49,55,89,115,128` |
| Global override `ColorChoice::{Auto,AlwaysAnsi,Always,Never}` in an `AtomicUsize` | `colorchoice/src/lib.rs:9,14,31,44` |
| **`AutoStream<S: RawStream>`**: wraps a writer; `auto/always/always_ansi/never` constructors; strips escapes or converts to console calls depending on policy | `anstream/src/auto.rs:19-130`; `strip.rs`, `wincon.rs`, `adapter/` |
| **VT parser as `no_std` state machine** with `Perform` visitor (print, execute, csi, osc, hook/put/unhook, esc dispatch) | `anstyle-parse/src/lib.rs:31,62,101,350,388-420` |
| Lossy colour conversion between truecolor/256/16 | `anstyle-lossy/src/lib.rs` |
| Windows legacy console styling | `anstyle-wincon/src` |
| OSC 8 hyperlinks, OSC 9;4 progress | `anstyle-hyperlink`, `anstyle-progress` |

### 10.3 Architecture insight
The ecosystem separates **(a) values** (`anstyle`), **(b) policy** (`anstyle-query` for what to do, `colorchoice` for override), **(c) mechanism** (`anstream` applies the policy on the *write path*), **(d) adapters** to ~6 other libraries. Libraries emit styles unconditionally and the *stream* degrades them: `println!` on an `AutoStream` strips ANSI when piped. This removes colour logic from every app.

### 10.4 Ideas
- **`AutoStream` pattern for Ada**: a styled-text writer type that consults a capability record (from `termicap`) and either passes, downgrades (`anstyle-lossy`) or strips (parser-based). Strips and downgrades via the pure `Perform` state machine = SPARK Gold material.
- `no_std` split of values vs policy vs mechanism is exactly the stable boundary Aclida `style` should keep; integration crates avoid a combinatorial dependency matrix.
- Pitfall: global `ColorChoice` atomic is ambient state; prefer an explicit parameter.

---

## 11. wezterm termwiz (Rust)

### 11.1 Identity
`R/wezterm-termwiz/termwiz` v0.24.0 "Terminal Wizardry for Unix and Windows" (`termwiz/Cargo.toml:4-8`), a crate inside the WezTerm monorepo, and the only one in this slice combining *every* layer: capabilities (terminfo + probing), terminal I/O (Unix/Windows), input parsing, surface/cell model with change log, rendering to terminfo/Windows, line editor, widgets with Cassowary layout (`src/{caps,terminal,input.rs,render,lineedit,widgets}`).

### 11.2 Capability inventory
| Capability | Evidence |
|---|---|
| `Terminal` trait: `set_raw_mode/cooked`, `enter/exit_alternate_screen`, `get/set_screen_size`, `probe_capabilities`, `render(&[Change])`, `flush`, `poll_input(Option<Duration>)` | `termwiz/src/terminal/mod.rs:66-106` |
| Unix terminal (termios, SIGWINCH via **self-pipe**, no SA_RESTART) and Windows console terminal | `terminal/unix.rs:237,416-452`; `terminal/windows.rs` (848) |
| `Capabilities`: from env (`TERM`, `COLORTERM`, `NO_COLOR`), terminfo database, hint struct `ProbeHints` | `caps/mod.rs:59-104` (`NO_COLOR_ENV` at `:65`) |
| **Active probing** via escape queries (XTVERSION, text-area size in cells and pixels, tmux passthrough) | `caps/probed.rs:13,76-81,139-156` |
| `InputParser::parse(bytes, callback, maybe_more)` (1993-line `input.rs`) | `src/input.rs:628,1455-1460` |
| Render backends: terminfo and Windows | `src/render/{terminfo,windows}.rs` |
| Line editor (`lineedit`: actions, buffer, history, host) | `src/lineedit/*.rs` |
| `widgets` (feature `widgets`: cassowary + fnv): `Widget` trait and `Ui` | `src/widgets/{mod,layout}.rs:53,179`; `Cargo.toml:47` |
| Image support (feature `image`) | `Cargo.toml:46,49-52` |

### 11.3 Architecture and split
- **Change-list rendering**: terminals consume `&[Change]` (cursor, attributes, text, clear…) produced by a `Surface` that keeps a screen model and can diff (surface/cell/escape-parser live in sibling crates `wezterm-surface`, `wezterm-cell`, `wezterm-escape-parser`, `wezterm-color-types`, `wezterm-input-types`, `wezterm-bidi`, `wezterm-char-props`: `Cargo.toml:36-46`). **Termwiz is the facade over a family of small crates extracted from the WezTerm monorepo** — the split went *toward* small crates so the terminal emulator and the TUI library share parsers and cell types.
- Concurrency: poll-based; `poll_input(wait)` blocks; SIGWINCH delivered by self-pipe so it can be select()ed; no async.
- Render strategy: change list → backend-specific encoder (terminfo or Windows console API), i.e. **same API on legacy Windows and VT terminals**.

### 11.4 Ideas / pitfalls
- Probing queries (XTVERSION, size in pixels) plus tmux passthrough wrapping are the model for a capability probe that complements `termicap` heuristics.
- `Terminal` trait + `Change` log is a smaller seam than ratatui's Backend: producers emit semantic changes; the encoder is swapped (terminfo/Windows).
- Pitfall: breadth — it is a "everything" crate with 30 direct dependencies including regex, image, sha2, pest (`Cargo.toml:14-45`); versions track WezTerm, not semver stability; `edition = "2018"`.

---

## 12. jline3 (Java) — `J=existing/tui-frameworks/java`

### 12.1 Identity and module split
- `J/jline3`: "terminal handling, line editing with history and completion, key bindings, Unicode and mouse support, prompts, shell framework" (`J/jline3/CLAUDE.md:5`). Maven multi-module (`pom.xml:54-72`): `native`, `terminal` (52k lines), `terminal-ffm` (4.4k), `terminal-jni` (2k), `reader` (23.7k), `shell`, `builtins` (27k), `console-ui`, `prompt` (13k), `console` (11.7k), `console-provider`, `style` (2.4k), `picocli`, `groovy`, `remote-ssh`, `remote-telnet`, `jansi-core`, `demo`, `graal`.
- Layers: terminal I/O + capabilities (`terminal`), native bindings (`terminal-ffm`/`-jni`/`native`), line editor (`reader`), prompts (`prompt`, `console-ui`), styling (`style`, `utils/AttributedString`), shell/commands (`shell`, `builtins`), remote terminals (`remote-ssh/telnet`).

### 12.2 Capabilities (evidence)
| Capability | Evidence |
|---|---|
| `TerminalProvider` SPI (`name`, `sysTerminal(...)`, pty/ext terminal): **platform layer pluggable at runtime** | `J/jline3/terminal/src/main/java/org/jline/terminal/spi/TerminalProvider.java:54-75`; discovery by `META-INF/services` and on-demand loading, not `ServiceLoader` (`:290-337`) |
| Providers: `ffm` (Java 22+ FFM), `jni`, `exec` (spawns `stty`), `dumb` fallback; chosen by `TerminalBuilder` | `terminal/TerminalBuilder.java:56-66,482-527`; `terminal-ffm/.../ffm/`; `terminal-jni/.../jni/{linux,osx,freebsd,solaris,win}` |
| Windows driver: Kernel32 via FFM (`ReadConsoleInputW`, `WaitForSingleObject`, `SetConsoleMode | ENABLE_VIRTUAL_TERMINAL_PROCESSING`), console writer + `WindowsAnsiWriter` fallback | `terminal-ffm/.../ffm/Kernel32.java:80,211,294`; `NativeWinSysTerminal.java:150,280`; `terminal/impl/AbstractWindowsTerminal.java:339 processKeyEvent`, `:656-677` maps Ctrl-C/Ctrl-\\/Ctrl-Z to `raise(Signal.INT/QUIT/TSTP)` |
| Termios mapping per OS (Linux, macOS, FreeBSD, AIX, Solaris) | `terminal/impl/{Linux,OsX,FreeBsd,Aix,Solaris}TermiosMapping.java` |
| Signals abstraction `Terminal.Signal` (INT, QUIT, TSTP, WINCH, INFO) with native handlers | `AbstractWindowsTerminal.java:214,235`; `terminal/impl/NativeSignalHandler.java` |
| Capability DB: `InfoCmp.Capability` (terminfo) + `ColorSupport`, `dumb`/`dumb-color` types | `utils/InfoCmp.java:68`; `terminal/Terminal.java:97,108`; `impl/ColorSupport.java` |
| Mouse tracking modes; kitty keyboard; graphics (Kitty, iTerm2, Sixel) | `Terminal.java:1034`; `impl/{MouseSupport,KittyKeyboardSupport,KittyGraphics,ITerm2Graphics,SixelGraphics}.java` |
| Grapheme-cluster mode 2027 (auto-enabled if supported) and synchronized output | `TerminalBuilder.java:268,804-812`; grep hits for 2026 in `Terminal.java`, `AbstractTerminal.java`, `utils/Display.java` |
| `Display`: **line-diff screen updater** using `DiffHelper` (per-line prefix/suffix diff), `update(List<AttributedString>, cursorPos)` | `utils/Display.java:81,403-428,646`; `utils/DiffHelper.java` |
| `AttributedString/Builder/Style`, `StyleResolver`, `WCWidth` (906 lines) | `utils/{AttributedString,AttributedStyle,StyleResolver,WCWidth}.java` |
| Non-blocking input streams/readers with timeouts, pump threads | `utils/NonBlocking*.java`, `PumpThread.java`, `PumpReader.java` |
| Line reader: `Widget` (bindable action), `Completer`, `Highlighter`, `History`, `Parser`, `Expander`, `Editor`, kill ring, undo tree, `PrintAboveWriter` | `reader/src/main/java/org/jline/reader/*.java`; `impl/{KillRing,UndoTree,LineReaderImpl}.java` |
| Prompt kit: Checkbox/Choice/Confirm/List/Input prompts with builders | `prompt/src/main/java/org/jline/prompt/*.java` |

### 12.3 Architecture
- `Terminal` is an **object model of a terminal** (streams, attributes, size, signals, capabilities, mouse) — `AbstractTerminal` → `AbstractPosixTerminal`/`AbstractWindowsTerminal` → provider implementations (`terminal/impl/*`). `LineDisciplineTerminal`/`ExternalTerminal` implement a terminal *over streams* (used for SSH/telnet and tests) — the Terminal itself can be virtual.
- Concurrency: blocking reads via `NonBlockingReader` with timeout; a pump thread bridges blocking native input; signals delivered as callbacks on a signal/handler thread. No event loop; the line reader owns the read loop (like reedline).
- Rendering: `LineReaderImpl` → `Display.update` (line diff, cursor-relative) — not a cell buffer.

### 12.4 Split rationale and history
Native access is isolated behind the SPI so the core `terminal` jar has no native dependency; `jansi` replaced by own `ffm`/`jni` providers in JLine 4 (`TerminalBuilder.java:527`; comment "JLine 4 replaced Jansi..."). `terminal-ffm` vs `terminal-jni` coexist because FFM needs Java 22 `[inference]`. Providers tried in a fixed order with fallback to `exec` and finally `dumb` (`TerminalBuilder.java:56-66`).

### 12.5 Ideas / pitfalls
- **Provider SPI = the Windows story for Aclida**: one interface (`Pty`/`Terminal` primitives), one implementation per platform in separate crates (`aclida_terminal_posix`, `_windows`), selected by Alire configuration, with `exec`/`dumb` fallback.
- Key/escape → `KeyEvent` in `terminal/KeyParser.java`; `Signal` enum shared across OSes (Windows synthesises INT/TSTP from key events — `AbstractWindowsTerminal.java:656`).
- Pitfalls: 52k lines in one `terminal` module (graphics + keys + mouse + capabilities + impls); five termios mappings maintained by hand; Windows requires two parallel implementations (FFM and JNI) plus legacy ANSI writer.

---

## 13. lanterna (Java)

- `J/lanterna` (3.x), ~42.7k lines Java, single Maven module (`J/lanterna/pom.xml`; sources `src/main/java/com/googlecode/lanterna`). Layers: `terminal` → `screen` → `gui2` (16.3k lines) with `input` decoding.
- **Three explicit layers, each with its own abstraction**: `Terminal` (raw escape/IO; impls `ansi/UnixTerminal`, `ansi/UnixLikeTTYTerminal` using `stty`, `ansi/CygwinTerminal`, `ansi/TelnetTerminal`, `win32/WindowsTerminal`, `swing/*` and `virtual/*` emulator terminals), `Screen` (double buffer: `ScreenBuffer`, `TerminalScreen`, `VirtualScreen`), `gui2` (components, layouts, windows). Evidence: dir listings `terminal/{ansi,win32,swing,virtual}`, `screen/*.java`.
- **Screen refresh**: `Screen.RefreshType.{DELTA,COMPLETE}` — DELTA diffs back buffer against front, COMPLETE clears and redraws (`screen/Screen.java:243-263`; `TerminalScreen.java:134 refresh`).
- **Unix**: saves state with `stty -g` and restores (`UnixLikeTTYTerminal.java:46,113-118`); keystroke signals toggled via `keyStrokeSignalsEnabled` (`UnixLikeTerminal.java:90,148-188`) — i.e. shells out to `stty` rather than termios syscalls (no JNI). **Windows**: `win32/WindowsTerminal.java:57-63` sets `ENABLE_VIRTUAL_TERMINAL_PROCESSING`, `ENABLE_MOUSE_INPUT`, `ENABLE_WINDOW_INPUT` via JNA `Wincon`.
- **Input**: `InputDecoder` with `KeyDecodingProfile` pattern lists matched against the stream (`input/InputDecoder.java:33`; `KeyDecodingProfile.java:26-32`); polling with `Thread.sleep` for timeouts (`InputDecoder.java:136`).
- **gui2 threading**: `TextGUIThread` implementations: `SameTextGUIThread` (caller thread) vs `SeparateTextGUIThread`/`AsynchronousTextGUIThread` (dedicated thread) (`gui2/*Thread.java`) — a clean statement of the two concurrency options Aclida faces.
- Widgets: Button, CheckBox, ComboBox, ListBox, TextBox, Table, Tree, ProgressBar, SplitPanel, menus, dialogs; layouts: Linear, Grid, Border, Absolute (`gui2/*`). Retained-mode widget tree with `Interactable` focus model.
- Width: `TerminalTextUtils` CJK-aware helpers (`TerminalTextUtils.java:31,91`).
- Ideas: Terminal/Screen/GUI as three stacked, individually usable layers (matches a `terminal` / `cellbuf+diff` / `widgets` Aclida cut); virtual and Swing terminals for tests/headless; `RefreshType` explicit fallback. Pitfalls: `stty` subprocess dependency; Swing/AWT terminal and Telnet inside the core jar; sleep-polled input; widget tree with listener callbacks (heavy for SPARK).

---

## 14. Terminal.Gui (.NET) — `D=existing/tui-frameworks/dotnet/Terminal.Gui`

### 14.1 Identity
C#/.NET 10 (`D/Terminal.Gui/Terminal.Gui.csproj:19`) full-screen and inline TUI toolkit: retained-mode **view tree** (`ViewBase/`, `Views/`), layout (`ViewBase/Layout/{Pos*,Dim*}.cs`), drawing (`Drawing/`: Cell, Attribute, Scheme, LineCanvas, Gradient, Sixel, Kitty, Markdown), driver layer (`Drivers/`), app/main loop (`App/`), configuration (`Configuration/`). Companion package `Terminal.Gui.Interop.Spectre` renders Spectre `IRenderable`s inside views (`D/Terminal.Gui.Interop.Spectre/*.csproj:8,20`). Solution also has `Terminal.Gui.Analyzers.Internal`, `Tests`, `Tools`.

### 14.2 Driver / platform layer (the interesting part)
- `DriverRegistry` registers three drivers by platform: **Windows Console API driver** (native `ReadConsoleInputW`), **.NET cross-platform** (`System.Console`), and **pure ANSI driver** (keyboard/mouse/output through escape sequences; Win32NT, Unix, macOS) (`Drivers/DriverRegistry.cs:8-59,115-120`).
- Component factory per driver: `IComponentFactory` → `IInput<TInputRecord>`, `IInputProcessor`, `IOutput`, `IOutputBuffer`, `ISizeMonitor` (`Drivers/IComponentFactory.cs`, `Input/IInput.cs:60`, `Output/IOutput.cs:9`). Record types differ per driver (`WindowsConsole.InputRecord`, `ConsoleKeyInfo`, `char`) (`IInput.cs` remarks).
- Windows: `WindowsInput.cs:11,24,52,100,125` P/Invokes `ReadConsoleInputW`/`SetConsoleMode`, saves and restores original mode; `WindowsHelpers/NetWinVTConsole.cs:16,21` defines `ENABLE_VIRTUAL_TERMINAL_INPUT=512` and `…_PROCESSING=4`; `WindowsVTInputHelper/OutputHelper` enable VT when available. So **three Windows paths coexist** (legacy API, VT via .NET, pure ANSI).
- Unix: `UnixHelpers/{UnixRawModeHelper,UnixIOHelper,SuspendHelper}` — suspend = `killpg(SIGTSTP)` then reset driver on resume (`SuspendHelper.cs:10-26`; `IDriver.cs:24`).
- ANSI layer: `AnsiHandling/` has response parser with expectations and **request scheduler** for terminal queries (`AnsiRequestScheduler`, `AnsiStartupQuery`, `AnsiStartupGate`), keyboard/mouse parsers, kitty keyboard flags (`KittyKeyboardFlags.cs`, `KittyKeyboardPattern.cs`). Query/response matching is a first-class component.
- `PlatformDetection`, `TerminalEnvironment/`, `SizeDetectionMode`, `SizeMonitorImpl` — capability/size detection by env and queries.

### 14.3 Runtime and rendering
- **Two-thread model, documented in the interface**: an input thread runs `IInput.Run()` (peek/read/enqueue) into a shared `ConcurrentQueue`, and the main UI thread's `IInputProcessor.ProcessQueue()` converts to keys/mouse and raises events (`Drivers/Input/IInput.cs:8-58`; `ConsoleInputSource.cs:11-44` with `Task.Run(ReadLoop)`). `MainLoopCoordinator` starts the input task; `MainLoopSyncContext` marshals to the UI thread (`App/MainLoop/`). Timers and dispatch via `ApplicationImpl.Dispatch.cs`.
- Rendering: `Cell(Attribute, IsDirty, Grapheme)` record struct (`Drawing/Cell.cs:8-25`) in `OutputBufferImpl` with `OutputDirtyState`; `Utf8Buffer` for output; **dirty-cell buffer rendered to a backend `IOutput`** — a cell diff keyed by dirty flags rather than a prev/next compare. Inline mode (`IInlineOutput`, `ApplicationImpl.InlineOutput.cs`, `InlineResize`) provides non-alt-screen UIs.
- Layout: declarative `Pos`/`Dim` relative expressions (Center, Percent, Fill, Auto, AnchorEnd, Func, View-relative) resolved by view layout, not Cassowary (`ViewBase/Layout/*.cs` list).
- Width: `Wcwidth` NuGet port behind a lock (`Text/RuneExtensions.cs:3,10,119-132`); `GraphemeHelper` for clusters.

### 14.4 Ideas / pitfalls
- Per-platform `IComponentFactory` with a registry and **test input source** (`TestInputSource`, `ITestableInput`) gives deterministic TUI tests without a terminal — adopt the test source as a first-class driver.
- Typed `Pos`/`Dim` algebra is a pure expression tree (resolvable with a bounded recursion) — a simpler, provable alternative to Cassowary.
- Pitfalls: three Windows drivers and three record types multiply the matrix; ambient/static `Application` legacy (`App/Legacy`) coexisting with `IApplication` instances shows a migration scar; 87 MB repo with extensive docfx/specs.

---

## 15. spectre.console (.NET) — `S=existing/layout-frameworks/spectre.console/src`

### 15.1 Identity and split
C# styled-output library: `Spectre.Console` (42k lines), **`Spectre.Console.Ansi` (5.9k lines, standalone)**, `Spectre.Console.Testing`, source generator, `Extensions/` (`S/Spectre.Console.slnx`, directory listing). Targets net10/9/8 + netstandard2.0, AOT-compatible (`S/Spectre.Console.Ansi/*.csproj:4,7`; `S/Spectre.Console/*.csproj:4,7`). **`Spectre.Console` references `Spectre.Console.Ansi`** (`S/Spectre.Console/Spectre.Console.csproj:37`): the low layer (colours, styles, decorations, links, ANSI writer, markup parser, capability/colour-system detection) was **extracted into its own package** so it can be used without widgets (`Ansi/{AnsiWriter,AnsiMarkup,AnsiCapabilities,AnsiDetector,ColorSystemDetector,Style,Color,Link}.cs`).

### 15.2 Capabilities
| Capability | Evidence |
|---|---|
| `IRenderable { Measure(options, maxWidth); Render(options, maxWidth) → IEnumerable<Segment> }`: the **measure/render protocol** and `Segment` (text+style, line-break shapes) | `S/Spectre.Console/Rendering/IRenderable.cs:6-22`; `Segment.cs:7`; `SegmentLine*.cs`, `RenderPipeline.cs` |
| Widgets: Table, Grid, Columns, Rows, Panel, Tree, Rule, Calendar, BarChart/BreakdownChart, Canvas, Figlet, TextPath, Layout (splits with ratio), Markup, Paragraph, Padder, Align | `S/Spectre.Console/Widgets/**` |
| Live display, Status (spinner), **Progress** with columns and tasks | `S/Spectre.Console/Live/**`; `Live/Progress/{Progress,ProgressContext,ProgressTask,ProgressRenderer,Spinner}.cs` |
| Prompts: Text, Confirmation, Selection, MultiSelection, with validators and paging | `S/Spectre.Console/Prompts/*.cs` |
| Capability + CI enrichment: AppVeyor, Azure Pipelines, Bamboo, Bitbucket, Bitrise… set interactive/colour profile | `S/Spectre.Console/Enrichment/{ProfileEnricher,CI/*}.cs:5-11`; `InteractionDetector.cs:5-14` |
| `IExclusivityMode` serialises live renders and prompts | `Live/Progress/Progress.cs:125 RunExclusive` |
| Recording / export (`AnsiConsole.Recording`) and `Testing` console for snapshot tests | `AnsiConsole.Recording.cs`; `Spectre.Console.Testing` |
| Markup language `[bold red]text[/]` with highlighter | `Ansi/AnsiMarkup*.cs` |

### 15.3 Architecture
- **Segment pipeline**: widgets produce `Segment`s given `maxWidth`; the console encodes segments (`IAnsiConsoleEncoder`) honouring the colour system → pure, testable `string` output, no terminal needed. `Layout` splits regions by ratio/size (`Widgets/Layout/{Layout,LayoutSplitter,LayoutRender}.cs`), `IRatioResolvable`.
- **Concurrency for progress**: a dedicated `ProgressRefreshThread` that waits on `_stopped.WaitOne(refreshRate)` and calls `context.Refresh()` (`Live/Progress/ProgressRefreshThread.cs:3-45`); the whole live region runs inside `console.RunExclusive` so prompts/other output cannot interleave (`Progress.cs:125,140`). Contrast with indicatif (§3.4): one shared render thread for all tasks instead of per-bar tickers, and exclusivity instead of zombie lines.
- Non-TTY / CI: profile `Interactive`, ANSI and colour support are detected and can be overridden; widgets degrade to plain text in non-interactive mode `[inference]`.
- Width: `Wcwidth.Sources` (both csproj).

### 15.4 Ideas / pitfalls
- **`Measure` + `Render(maxWidth) → Segments`** is the cleanest layout contract in the slice (no mutable buffer): in Ada, `Render` returns a bounded segment vector; width distribution (Table column sizing) is pure integer math — SPARK Gold.
- Ansi-vs-widgets package split mirrors anstyle (§10): colours/writer/markup are a stable low layer.
- CI enrichers = data table of env vars → a capability-detection table that can live in `termicap`.
- Pitfalls: `Spectre.Console` is a 42k-line single package (widgets + prompts + live + charts); global static `AnsiConsole` facade encourages ambient state; markup strings are a runtime-parsed DSL.

---

## 16. notcurses (C) — `C=existing/tui-frameworks/c`

### 16.1 Identity
`C/notcurses` (SHA 5258798, `existing/tui-frameworks/MANIFEST.md`): "blingful" TUI library in C: z-ordered **planes** with per-cell EGC + 32-bit-RGB attributes, multimedia (images/video via sixel, kitty, blitters), widgets (menu, selector, reader, reel, plot, progbar, tabbed, tree in `src/lib/{menu,selector,reader,reel,plot,progbar,tabbed,tree}.c`). `src/lib` ≈ 17k lines in the core files: `notcurses.c` 3371, `in.c` 2936, `render.c` 1788, `termdesc.c` 1682, `blit.c` 1477, `sixel.c` 1793, `kitty.c` 1216, `direct.c` 1639 (direct mode = line-oriented, no full-screen).

### 16.2 Architecture and runtime
- **Retained planes with piles**: `ncplane` has origin relative to its pile; a **pile** owns a total z-order and a `crender` array (rows×cols) used at render time (`src/lib/internal.h:76-83,317-325`). Render = flatten pile → `crender` → **rasterize** minimal escape output; `notcurses_rasterize_inner(nc, pile, fbuf, &asu)` takes an "application-synchronized updates" flag, enabling mode 2026 only if the terminal confirmed it (`render.c:1272-1353`, stat `appsync_updates`). So: retained cell planes + frame diff + sync output.
- **Input**: a dedicated input thread (`pthread_create(... input_thread ...)` `in.c:2646`) fills a ring buffer under `ilock`; `in.c` implements an **escape-sequence trie/automaton** (`automaton.c`/`.h:14-16`, `triefunc` callbacks) that also parses *replies to terminal queries* (DA1, XTVERSION, XTSMGRAPHICS, kitty keyboard) on the same stream. Other threads: GPM mouse watcher (`gpm.c:51`), sixel worker pool (`sixel.c:1572`), fd planes (`fd.c:112`).
- **Capability detection = terminfo (ncurses `tinfo` is a required dependency, `CMakeLists.txt:105-109`) + active queries + heuristics**: sends XTVERSION `\e[>0q`, DA1 (every terminal answers, used as sentinel), XTSMGRAPHICS for sixel registers/geometry, and picks terminal-specific heuristics from the reply (`termdesc.c:339-359,406,432-435,476,973,1123-1246`; kitty keyboard support flag at `:1246`).
- Signals: handlers for WINCH/CONT/quit installed by default, opt-out via `NCOPTION_NO_WINCH_SIGHANDLER`, `NCOPTION_NO_QUIT_SIGHANDLERS`, plus `NO_ALTERNATE_SCREEN`, `PRESERVE_CURSOR` (`include/notcurses/notcurses.h:1000-1019`; `unixsig.c`).
- Windows: `src/lib/windows.c`, `compat/` shim `[inference: native Windows support is partial]`.
- Unicode: EGC storage pool (`egcpool.c`, 99 lines) segmenting with libunistring `uc_is_grapheme_break` and `wcwidth` (`egcpool.h:97-119`; the FIXME notes 16-bit `wchar_t` breakage).

### 16.3 Ideas / pitfalls
- **Query-then-trust** capability detection: send queries with DA1 as terminator, parse into a `termdesc` record, then gate features (sync output, kitty keys, sixel). A `termicap` consumer should expose the same record. 
- Escape/response trie in a single input state machine shared by keys, mouse and query replies; ring buffer between input thread and consumer.
- Pile/plane z-order + `crender` array: an Ada-friendly *static* compositor (all arrays sized rows×cols).
- Pitfalls: C with global-ish `notcurses*` state, mutexes, heavy `internal.h`; hard dependency on terminfo and libunistring; scope creep (video, plots, ffmpeg) makes it a poor template for layering, a good one for rendering performance.

---

## 17. linenoise (C)

- `C/linenoise` (antirez; 2380 lines in `linenoise.c`): minimal line editor. Layers: raw-mode, line editing, history, completion/hints, UTF-8 width.
- **Non-blocking state machine API**: `linenoiseEditStart/EditFeed/EditStop` plus `linenoiseHide/Show` (`linenoise.h:84-88`) so the host owns the event loop and feeds keys; async output is shown by hide → print → show (`linenoise.c:1435,1672` comments). This is the simplest "editor as a reducer you feed bytes" interface in the slice.
- Platform: `isUnsupportedTerm()` (TERM in a small list, e.g. dumb) falls back to non-TTY reads (`linenoise.c:556`, `linenoiseNoTTY:132`); raw mode = clear ECHO|ICANON|IEXTEN|ISIG, `VMIN=1,VTIME=0`, `tcsetattr(TCSAFLUSH)` (`:567-600`). Single-line and multi-line refresh paths (`refreshSingleLine`/`refreshMultiLine` `[memory]`) using an append buffer so one `write()` per refresh.
- Unicode: own UTF-8 decode, grapheme-ish combining handling (`utf8NextCharLen`/`utf8PrevCharLen` `:255-335`) and a width function (`utf8CharWidth` `:368`) — the table is embedded (≈100 lines).
- Ideas: the Edit* triple is the right shape for an Ada line editor usable from a task *or* a custom loop; one-write refresh buffer; hide/show for logs. Pitfalls: assumes valid UTF-8; no Windows (`#ifdef` absent) ; width tables hand-copied.

---

## 18. ncurses (C, `ncurses-snapshots`) — lessons only

`C/ncurses-snapshots` (Thomas Dickey snapshot, SHA 789942a): the reference implementation of the terminfo model.

| Lesson | Evidence |
|---|---|
| **Two-library split**: `tinfo` (capability DB + `tparm` + low-level I/O, usable without curses) vs `ncurses` (windows/screen). The libtinfo split exists so programs needing only capabilities don't link curses | `ncurses/tinfo/` (62 files: `read_entry.c` 982, `lib_tparm.c` 1426, `lib_setup.c` 1211, `db_iterator.c`), `ncurses/base`, `ncurses/tty` |
| **Capability model is data**: `include/Caps` master table generates names, codes, hash tables and parametrised-string metadata (`MKcaptab.*`, `MKnames.awk`) | `include/Caps`, `ncurses/tinfo/MKcaptab.sh`, `comp_hash.c` |
| **`tparm` = stack-machine interpreter** for parametrised strings (`%p1%d`, conditionals), with a fixed `STACKSIZE` | `tinfo/lib_tparm.c:123-126,289` — bounded interpreter, SPARK-suited |
| Database lookup by env (`TERMINFO`, `TERMINFO_DIRS`, `$HOME/.terminfo`) | `tinfo/db_iterator.c:121-187` |
| **Input decoding**: key sequences from terminfo `k*` caps inserted into a **trie** (`init_keytry.c`, 116 lines) and matched in `lib_getch.c` (782 lines); the **ESC ambiguity** is resolved by a timeout `ESCDELAY` (default **1000 ms**) | `base/lib_getch.c:54-85`; `tinfo/init_keytry.c` |
| Mouse handling is the largest input file (xterm/gpm/sysmouse drivers) | `base/lib_mouse.c` (2388) |
| **Screen update = per-line diff `TransformLine` + `PutRange`** with cursor-motion optimisation (`GoTo`), `doupdate` | `tty/tty_update.c:123-134,694,1115` (2308 lines) |
| Resize via SIGWINCH → `resizeterm` | `base/resizeterm.c:464-497` |
| Windows console driver shipped as `win32con` (separate driver behind `lib_driver.c`) | `ncurses/win32con`, `tinfo/lib_win32con.c`, `base/lib_driver.c` |
| Pitfalls: terminfo dependence is fragile on modern terminals (`TERM=xterm-256color` lies about truecolor/kitty), global `SCREEN`/`cur_term` state (`lib_cur_term.c`, `NCURSES_SP_*` reentrant variants), 1 s ESC delay default | files above |

Take-aways for Aclida: (1) keep **capability data/queries** separate from **screen model** (matches `termicap` vs `style`/UI split); (2) key-sequence trie + explicit timeout parameter (not a hidden global); (3) `tparm`-style bounded interpreters are provable; (4) do not rely on terminfo alone: combine env heuristics + DA1/XTVERSION queries as notcurses/termwiz do.

---

## 19. Cross-library synthesis

### 19.1 Common layering
```mermaid
graph TD
  A[L0 values: Style Color Effects Cell Rect, pure no_std] --> B[L1 policy: capability + colour choice, env and queries]
  A --> C[L2 text measure: width graphemes wrap truncate]
  B --> D[L3 terminal I/O backend: raw mode, size, signals, Windows VT]
  D --> E[L4 input decode: byte state machine to events]
  C --> F[L5 render model: segments or cell buffer plus diff]
  A --> F
  F --> D
  E --> G[L6 runtime: event loop, timers, resize]
  G --> H[L7 widgets and layout]
  F --> H
  C --> I[L7b line-mode: prompts, line editor, progress]
  D --> I
  E --> I
  J[off-path helpers: fuzzy matcher, text-area model, history, clipboard OSC52]
  J -.-> H
  J -.-> I
```
Every library in the slice has this shape; they differ in how many layers they keep in one crate: crossterm = L3+L4(+L1 partly), anstyle family = L0+L1+L2(strip)+L4 parser, ratatui = L0,L2,L5,L7 over a pluggable L3, termwiz = everything, jline3 = L1,L3,L4 + L5(line diff) + L7b, spectre = L0/L1 (own package) + L5 (segments) + L7 + L7b, notcurses = L1,L3,L4,L5,L7 in one C lib.

### 19.2 Ratatui's workspace split — recap of rationale
Stated reasons (`L/ratatui/ARCHITECTURE.md:9-10,105-126`): modularity, **compile time**, flexible dependencies, **API stability for third-party widget authors**. Resulting cut: `core` (types+traits, `no_std`-capable, most stable) ← `widgets`, one crate per backend; facade `ratatui` re-exports and carries features (`ratatui/Cargo.toml:30-41`). The split happened late (0.30, after a long monolith life; RFC #1388) and was driven by **ecosystem pressure** (widget libs such as `tui-textarea` had to chase ratatui and crossterm versions: `tui-textarea/Cargo.toml:21-32` carries 9 feature combos for backend/version pairs). For Alire the equivalent drivers are versioning and proof cost: a widget crate depending only on a stable `core` avoids reproving/rebuilding on unrelated changes.

### 19.3 Boundaries that proved stable vs those that moved
| Boundary | Evidence of stability | Evidence of churn |
|---|---|---|
| **Values (style/colour) vs policy vs mechanism** (anstyle/anstyle-query/anstream) | 20-crate family with integrations for 6 other libs, `no_std` core (`anstyle/src/lib.rs:47`); spectre extracted the same layer into `Spectre.Console.Ansi` (`Spectre.Console.csproj:37`) | none observed |
| **Terminal backend vs everything else** (crossterm; ratatui `Backend` trait; jline `TerminalProvider`; Terminal.Gui `IComponentFactory`) | all four independently chose a ~8–10 primitive seam; backends in separate crates/modules | termion backend broken on Windows (`ratatui/Cargo.toml:6-10`); jline has ffm+jni+exec+dumb; Terminal.Gui has 3 Windows drivers |
| **Pure matcher vs concurrent engine** (nucleo-matcher/nucleo) | matcher has zero thread deps (`matcher/Cargo.toml:12-19`) | — |
| **Capability detection vs screen model** (ncurses tinfo/curses, termicap, anstyle-query, console `TermFeatures`) | tinfo exists since the 90s | env sniffing duplicated in console (`utils.rs:15-18`), anstyle-query, termwiz caps, spectre `Ansi`, indicatif — nobody shares one |
| **Line editor vs full-screen** (reedline, jline reader, linenoise vs ratatui/lanterna) | all line editors own the loop and repaint a *region*, never a cell buffer | tui-textarea tries to be an editor inside a retained UI → backend-version matrix |
| **Progress vs terminal** (indicatif on console) | policy crate above substrate | multi-bar needs a draw-target abstraction (`TermLike`) bolted on later (FIXME `term_like.rs:22`) |
| **Layout inside widgets crate vs core** | ratatui moved layout *into core* (`ratatui-core/src/layout`) because widgets and apps both need it | termwiz layout is in optional `widgets` feature with cassowary (`Cargo.toml:47`) |
| **Monolith that later split** | ratatui (0.30), spectre (Ansi package), termwiz (WezTerm sub-crates) | counter-example: reedline, inquire, jline `terminal` grew to 50k lines un-split |

### 19.4 Granularity lessons (many small vs few large)
- Small crates (anstyle family, wezterm-*): good for *reuse across projects* and `no_std`, bad for contributors' mental load and release coordination (20 `release.toml` flows, version skew). They work because the **value types are tiny and almost never change**.
- Medium crates with a facade (ratatui): best fit when one team owns all layers; the facade hides split cost from users.
- Feature-flag matrices (tui-textarea: crossterm 0.25/0.28, termion 1.5/4.0, tui vs ratatui) are the failure mode of *not* having a stable core crate: Cargo features multiply; Alire has weaker feature support, so use crate boundaries instead.
- Do not split below the level at which the pieces are independently *useful or provable*: nucleo-matcher and anstyle-parse qualify; `ratatui-macros` (sugar) is optional and separate.

### 19.5 Concurrency patterns observed
| Pattern | Used by | Notes for Ada |
|---|---|---|
| **Caller-thread, synchronous render, rate-limited** | indicatif per-bar draw (`draw_target.rs:183`), ratatui `draw` | simplest; protected counter + caller draws |
| **One reader thread → queue → UI thread** | Terminal.Gui (`IInput.cs:8-58`), notcurses (`in.c:2646`), jline pump threads | maps to a task + protected queue |
| **Poll with timeout, single thread** | crossterm (`mio`/`WaitForMultipleObjects`), termwiz `poll_input`, console, dialoguer | works in SPARK Ravenscar-free code; timers as poll timeouts |
| **Self-pipe for SIGWINCH** | termwiz (`terminal/unix.rs:416`), crossterm `use-dev-tty` (`tty.rs:68`), signal-hook+mio | in Ada: protected-object signal handler + wake pipe |
| **Dedicated refresh thread with stop event** | spectre `ProgressRefreshThread` (`:43`), indicatif `Ticker` (Condvar), lanterna `SeparateTextGUIThread` | task with timed select/delay + stop flag |
| **Exclusivity lock over live region** | spectre `RunExclusive` (`Progress.cs:125`) | protected object / mutex around render + prompt |
| **External printer / channel** | reedline `ExternalPrinter` (`sync_channel`), `MultiProgress::println/suspend` | bounded protected queue drained by the owner of the terminal |
| **Matching engine on pool, UI ticks snapshot** | nucleo (`Injector`, `tick`, `Snapshot`) | task + double-buffered snapshot in a protected object |
| **Editor as reducer fed with bytes** | linenoise `EditFeed` | best SPARK-friendly shape |
| **Async adapter on top of blocking poll** | crossterm `EventStream` (`stream.rs`), tokio feature in indicatif | not needed for Ada; tasks suffice |

### 19.6 Rendering strategies
| Strategy | Libraries |
|---|---|
| Double cell buffer + diff → backend `draw(cells)` | ratatui (`buffer/diff.rs`), lanterna `Screen.DELTA` (`Screen.java:243-263`), notcurses `crender`, Terminal.Gui dirty-cell buffer |
| Change-list → encoder (terminfo or Windows API) | termwiz (`Terminal::render(&[Change])`) |
| Line diff (prefix/suffix) of a region | jline `Display`/`DiffHelper`, ncurses `TransformLine`, inquire `FrameRow` hash, reedline painter |
| Segment stream from `Measure/Render(width)` | spectre.console (`IRenderable`) |
| Relative cursor repaint of N lines | indicatif, dialoguer `TermThemeRenderer` |
| Synchronized output (2026) | notcurses (`render.c:1272-1353`), crossterm command pair (`terminal.rs:540-600`), jline (mentions); **ratatui core does not emit it** |
| Inline viewport + scrollback insertion | ratatui `Viewport::Inline` + `insert_before` (`inline.rs:109`), Terminal.Gui inline output (`ApplicationImpl.InlineOutput.cs`), reedline `ExternalPrinter` |

### 19.7 Platform layer summary
| Concern | How the slice does it |
|---|---|
| Unix raw mode | termios (`rustix`/`libc`) — crossterm, console, reedline; `stty` subprocess — lanterna, jline `exec` provider; FFM/JNI — jline |
| Windows | Console API + `ENABLE_VIRTUAL_TERMINAL_PROCESSING` when available, legacy attributes otherwise (crossterm `ansi_support.rs:5-17`; console `windows_term/mod.rs:133-146`; jline `NativeWinSysTerminal.java:150`; lanterna `WindowsTerminal.java:57`; Terminal.Gui `WindowsInput.cs`); `ReadConsoleInputW` for keys everywhere. **No library in the slice uses ConPTY for its own UI** (only as emulator hosts) — flag `[inference]`; **Ctrl-C/Z on Windows are synthesised from key events** (jline `AbstractWindowsTerminal.java:656-677`) |
| Signals | SIGWINCH universal; SIGTSTP/SIGCONT only in Terminal.Gui (`SuspendHelper.cs:10`), notcurses (`unixsig.c`), jline (`Signal.TSTP`); SIGINT handled by raw mode `ISIG` clearing + app handling |
| Non-TTY/CI/NO_COLOR/dumb | console (`CLICOLOR*`, `NO_COLOR`, `TERM=dumb`), anstyle-query, indicatif hidden target, dialoguer/inquire `NotATerminal`, spectre CI enrichers, jline `dumb` provider, linenoise `isUnsupportedTerm` |
| Capability detection | terminfo (ncurses, termwiz, notcurses, jline `InfoCmp`), env heuristics (console, anstyle), **active queries** (notcurses, termwiz `probed.rs`, Terminal.Gui `AnsiStartupQuery`, crossterm DA1/kitty flag query) |
| Kitty keyboard / bracketed paste / mouse / focus | crossterm (all four), reedline guards, Terminal.Gui, notcurses, jline |
| OSC 8, OSC 52, graphics | anstyle-hyperlink, crossterm hyperlink+`osc52`, jline (Kitty/iTerm2/Sixel), Terminal.Gui (Kitty/Sixel), notcurses (sixel/kitty/blitters) |

### 19.8 Unicode width/graphemes
Nobody owns the tables themselves except notcurses/lanterna/linenoise/jline (own `WCWidth` 906 lines). Rust: `unicode-width` + `unicode-segmentation` (ratatui-core, console, reedline, inquire); .NET: `Wcwidth.Sources` (Spectre, Terminal.Gui). Grapheme-cluster terminal mode 2027 only in jline (`TerminalBuilder.java:804-812`). Aclida already has `umwi`/`anystrings`; the lesson is that **width is a leaf crate used by L2, L5, L7b alike** and must not be duplicated.

### 19.9 Capability → libraries (table)
| Capability | Libraries providing it |
|---|---|
| Colour/style value types | anstyle, console, ratatui-core, spectre.Ansi, jline AttributedStyle, lanterna TextColor, termwiz |
| Env/CI colour policy | console, anstyle-query, spectre Enrichment, termwiz caps |
| Style-stripping/downgrading writer | anstream (+lossy), spectre encoder, console (`strip_ansi`) |
| VT/ANSI parser (output side) | anstyle-parse, termwiz, vt100 (indicatif test), wezterm-escape-parser |
| Input decoding state machine | crossterm `parse.rs`, termwiz `InputParser`, notcurses automaton, jline `KeyParser`, lanterna `InputDecoder`, ncurses trie, Terminal.Gui `AnsiKeyboardParser` |
| Raw mode / size / alt-screen | crossterm, termwiz, console (partial), jline, lanterna, notcurses, Terminal.Gui |
| Windows console driver | crossterm(+winapi), termwiz, console, jline (ffm/jni), lanterna, Terminal.Gui, ncurses `win32con` |
| Cell buffer + diff | ratatui-core, lanterna Screen, notcurses, Terminal.Gui, termwiz Surface |
| Constraint layout | ratatui (Cassowary/kasuari), termwiz widgets (cassowary), Terminal.Gui Pos/Dim, spectre Layout (ratio), lanterna layouts |
| Widgets (retained) | Terminal.Gui, lanterna gui2, notcurses |
| Widgets (immediate) | ratatui-widgets, tui-textarea |
| Renderable/segment protocol | spectre.console |
| Progress/spinners (multi) | indicatif, spectre Live/Progress, jline `Status` `[memory]` |
| Prompts (select/confirm/input/password) | dialoguer, inquire, spectre Prompts, jline prompt/console-ui |
| Line editor (history, completion, hints, highlight, menus, vi/emacs) | reedline, jline reader, linenoise, termwiz lineedit |
| Multi-line text area | tui-textarea, reedline (editor core), Terminal.Gui TextView `[memory]` |
| Fuzzy matching | nucleo, dialoguer/inquire (fuzzy-matcher dep), notcurses selector `[memory]` |
| Markdown rendering | Terminal.Gui `Drawing/Markdown` (dir listing); none else in slice |
| Clipboard OSC 52 | crossterm `osc52`, reedline (arboard native) |
| Graphics (kitty/sixel/iTerm2) | notcurses, jline, Terminal.Gui, termwiz image |
| Test harnesses | ratatui `TestBackend`/buffer asserts, indicatif `in_memory` (vt100), jline `LineDisciplineTerminal`, Terminal.Gui `TestInputSource`, spectre.Testing, reedline `test_screen.rs` |

### 19.10 Top insights for an Ada/SPARK suite
1. **Seam first**: every durable design isolates a small *terminal backend interface* (≈8–10 primitives) and a *pure core* above it; ship each platform implementation as a separate crate (jline providers, ratatui backends) and keep the stable `core` tiny.
2. **Value/policy/mechanism split in the style layer** (anstyle/anstream): one capability record (from `termicap`) drives an auto-downgrading writer; this beats scattering `NO_COLOR` checks (five copies in this slice).
3. **Provable cores exist and are small**: input byte-parser returning "need more", cell-buffer diff, token-bucket rate limiter, nucleo matcher (bounded arrays, u16 scores), prompt/editor reducers, `tparm`-style bounded interpreter, Pos/Dim or ratio solver. Render/IO shells stay `SPARK_Mode => Off`.
4. **Concurrency**: copy the *reader task → protected queue → owner of terminal*, *one render task with stop flag*, *exclusive region for live output*, and *external-printer queue* patterns; avoid per-bar threads (indicatif regret) and global mutable state (crossterm/console regret).
5. **Do not copy**: Cassowary for layout (heavy, needs a cache), global colour/state singletons, feature matrices for backend versions, and monolithic engine files.

<!-- slice complete -->
