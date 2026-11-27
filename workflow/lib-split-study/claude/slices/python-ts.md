# Slice `python-ts` — Python + TypeScript TUI/CLI libraries (Claude track)

Reader: Sonnet 5.5. Repo-relative citations under `existing/`. `[memory]` = not verified in the clone.
Budget note: textual/opentui/clack are large; only entry points, manifests and key modules were read.

Libraries covered: rich, textual, prompt_toolkit, ink, opentui, clack, typer, urwid, questionary, Inquirer.js, enquirer, chalk, ora, listr2, blessed-contrib.

---

## 1. rich (`existing/layout-frameworks/rich`, Python)

### 1.1 Identity
Python, "rich text and beautiful formatting in the terminal". Single package `rich/`, ~15.6k lines in the core files. Layers: capability detection, styling+color, text measure/wrap, layout, rendering, markdown rendering, progress+spinners, logging, syntax-highlight hook (pygments). Deps: `pygments`, `markdown-it-py`, `typing-extensions` (`pyproject.toml:29-45`).

### 1.2 Capability inventory
| Capability | Where |
|---|---|
| Renderable protocol `__rich_console__(console, options) -> Iterable[Renderable \| Segment]` | `rich/console.py:257-266`; `RenderResult` `:272` |
| Cast protocol `__rich__` (lazy conversion) | `rich/console.py:247-254` |
| Segment = (text, style, control) NamedTuple, the final IR | `rich/segment.py:61-78` |
| Segment ops: split_cells, split_lines, crop/pad to shape, align, simplify, divide | `rich/segment.py:108,247,307,354,426,462-520,551,630` |
| Control codes as Segments (ControlType enum, move/clear/alt-screen/title/cursor) | `rich/segment.py:32`; `rich/control.py:48-166` |
| ConsoleOptions (min/max width, height, encoding, legacy_windows) passed down the render tree | `rich/console.py:113`; `options` `:995+` |
| Measurement (min,max width) protocol `__rich_measure__` | `rich/measure.py:11-125` |
| Cell width: single-cell fast set + per-Unicode-version tables, lru_cache | `rich/cells.py:15-47,81,98,161(split_graphemes),299,326`; tables `rich/_unicode_data/` (23 files, `unicode10-0-0.py` ...; loader `__init__.py:59`) |
| Table with column width solver (ratio_distribute/ratio_reduce) | `rich/table.py:153,523-621`; `rich/_ratio.py:75` |
| Layout (tree of splits, rows/columns, ratio) | `rich/layout.py:142,80(Splitter),32` |
| Live region (refresh thread, nested lives, redirect stdout/stderr) | `rich/live.py:22-41,111-145,195-205`; `live_render.py:13-86` (cursor up/erase positioning) |
| Render hooks (log-above-live) | `RenderHook.process_renderables` `rich/console.py:544`; `push_render_hook` used `live.py:~125` |
| Progress with pluggable columns, tasks, thread-safe | `rich/progress.py:507(ProgressColumn),936(Task),1061(Progress),1168`; `_TrackThread` `:64` |
| Markdown via markdown-it-py, code blocks delegate to Syntax | `rich/markdown.py:21,186,481-523` |
| Syntax: pygments lexer/theme → Style; pluggable `SyntaxTheme` | `rich/syntax.py:24-40,127-168` |
| Logging handler, traceback, pretty, tree, panel, rule, columns, status/spinner | `rich/logging.py`, `traceback.py`, `pretty.py`, `tree.py`, `status.py`, `spinner.py` (+`_spinners.py` 482 lines of data) |
| ANSI → Text decoder | `rich/ansi.py` (241 lines) |
| Prompt (line-mode) | `rich/prompt.py` (uses `input()`; no line editor) |
| Capture/record/export (HTML/SVG/text), Jupyter, pager | `rich/console.py:310(Capture)`; `_export_format.py`; `jupyter.py`; `pager.py` |

### 1.3 API shape
Immediate mode + retained "renderable" objects. `console.print(obj)`; any object with `__rich_console__` is a node; renderables yield Segments or nested renderables (lazy generator tree, `rich/console.py:272`). Live = re-render renderable at N Hz. No input, no event loop.

```mermaid
flowchart LR
  R[Renderable tree] -- __rich_console__ yields --> S[Segment stream]
  S -- Console._render_buffer --> A[ANSI string]
  A --> F[file.write]
  O[ConsoleOptions: width/height/encoding] --> R
  M[__rich_measure__] --> R
```

### 1.4 Architecture
- Runtime: purely synchronous; thread-safety via `threading.local` buffers (`ConsoleThreadLocals`, `console.py:536,745-781`) and RLock (`_lock`). `Live` owns a `_RefreshThread` (`live.py:22-38`) that calls `refresh()` under `live._lock`.
- Rendering strategy: **line/region redraw, no diff**. `LiveRender.position_cursor` emits cursor-up + erase for the previous height (`live_render.py:51-72`), then re-prints the whole renderable. No synchronized-output (mode 2026): grep for `2026` in console.py finds nothing [grep 2026-11-21]. Alt-screen supported (`console.py:1201-1219`, `live.py` screen mode).
- Log-above-live: Live registers itself as a `RenderHook`; `console.print` while live goes through the hook, which inserts the printed renderables above the live render (`live.py:278-300`).
- Stdout/stderr redirection while live (`live.py:195-212`) via `FileProxy` (`file_proxy.py`).
- Output chunking: writes split at 32 KiB/4 for a Windows bug (`console.py:2085-2100`, cites bpo-37871).

### 1.5 Package split
One monolithic distribution; layering is by module convention. Textual depends on rich (`textual` pyproject, see §2). Rationale inferred [inference]: rich is output-only, textual adds the input/runtime; sharing Segment/Style/Console means one rendering IR serves both.

### 1.6 Platform layer
- TTY detection ladder: `force_terminal` → idle → jupyter → `TTY_COMPATIBLE` 0/1 → `FORCE_COLOR` (empty ⇒ off) → `isatty()` catching ValueError (`console.py:~930-985`).
- `NO_COLOR` (`console.py:728`), `TTY_INTERACTIVE` (`:731`), `COLORTERM`/`TERM` color-system heuristics (`:805-808`), dumb terminal `TERM in (dumb, unknown)` (`:986-988`), `COLUMNS`/`LINES` env override (`:685-689,1030`), `os.get_terminal_size` (`:1024`), Jupyter defaults (`:64-65,660-670`).
- Windows: `get_windows_console_features()` calls GetConsoleMode, checks `ENABLE_VIRTUAL_TERMINAL_PROCESSING`, truecolor if build ≥ 15063 (`rich/_windows.py:30-60`, `_win32_console.py:24`); legacy consoles go through a direct Win32 renderer that interprets segments instead of emitting ANSI (`console.py:~2065-2080`, `_windows_renderer.py:7`, `_win32_console.py` 661 lines).
- Hyperlinks: OSC 8 via `Style.link` (`style.py:80`). No mouse/kitty/bracketed-paste/OSC52 (output-only).

### 1.7 Unicode
`cells.py` (352 lines): fast path single-cell range set; slow path via versioned tables with lru_cache 4096; grapheme splitting at `:161`; version selectable via `unicode_version="auto"` (`:47`). Newer rich includes ZWJ/grapheme-aware widths [memory: tables generated from Unicode data].

### 1.8 Ideas to copy
- **Segment as the single IR** (text+style+control codes) with pure ops (split_cells, crop, pad, simplify) — excellent SPARK Gold candidate: all total functions over bounded vectors.
- **Measurement(min,max)** two-pass protocol before layout; `ratio_distribute` / `ratio_reduce` integer solvers (pure arithmetic, provable).
- **ConsoleOptions threaded through render** = immutable value record; makes width-dependent render deterministic and testable.
- **RenderHook** for log-above-live, instead of ad-hoc coordination.
- Capture/record to produce goldens: renders to Segments, compare as data.
- Syntax: `SyntaxTheme` + pygments lexer boundary = precisely the "highlighter hook" Aclida should expose (token stream → Style), not implement.

### 1.9 Pitfalls
- Full re-render, no diff; heavy Live regions flicker on slow terminals [inference; no 2026 sync].
- Prompt is `input()`-based; no editing (that is why Python ecosystem has prompt_toolkit).
- Legacy-Windows path duplicates the renderer (interpret segments) — a second backend to maintain.
- Dynamic `__rich_console__` protocol relies on duck typing; not expressible 1:1 in Ada (use tagged `Renderable` interface).

---

## 2. textual (`existing/tui-frameworks/python/textual`, Python)

### 2.1 Identity
Python, full-screen/inline TUI application framework (v8.2.8, `pyproject.toml:3`). Layers: terminal I/O drivers, input parsing, event runtime, CSS styling, layout, compositor+render, widgets, command palette, fuzzy match, workers. Depends on `rich>=14.2` (Segment/Style/Console as render IR), `markdown-it-py`, `platformdirs`, `pygments` (`pyproject.toml:49-76`).

### 2.2 Capability inventory
| Capability | Where |
|---|---|
| Driver ABC + 5 drivers: Linux, Linux-inline, Windows, Web, Headless | `src/textual/drivers/{linux_driver,linux_inline_driver,windows_driver,web_driver,headless_driver}.py`; selection `app.py:1573-1607,3318-3337` |
| Dedicated writer thread (decouples render from blocking tty writes) | `drivers/_writer_thread.py:12-65` |
| Raw mode via termios, VMIN=1, restore on exit | `drivers/linux_driver.py:257-278` |
| SIGWINCH, SIGTSTP/SIGCONT suspend/resume handlers | `linux_driver.py:74-82,250` |
| Windows console: input-record structs (KEY_EVENT_RECORD, MOUSE_EVENT_RECORD), ENABLE_* flags, ENABLE_VIRTUAL_TERMINAL_INPUT/PROCESSING | `drivers/win32.py:23-81`; `windows_driver.py:16-141` (event thread) |
| Mouse (any-event 1003 + SGR 1006), bracketed paste 2004, focus 1004, alt screen 1049 | `linux_driver.py:135-137,154,253,283` |
| Kitty keyboard protocol negotiation | `linux_driver.py:29,286-` ; `_keyboard_protocol.py` |
| Synchronized output: DECRQM probe `?2026$p`, then wrap frames in SYNC_START/END only when supported and not inline | `linux_driver.py:323`; `app.py:4581-4592` |
| OSC 52 clipboard write | `app.py:1770-1786` |
| Escape-sequence table + parser state machine (generator-based `Parser[Message]`) | `_ansi_sequences.py` (454 lines), `_parser.py` (126), `_xterm_parser.py:62-468` (mouse regex `:63`, paste `:152-270`) |
| CSS-like stylesheet: tokenizer → parse → Stylesheet with specificity, scalars/transitions/animations | `css/tokenizer.py:211`, `css/parse.py:452`, `css/stylesheet.py:142,372`, `css/scalar_animation.py`, `css/transition.py` |
| Reactive attributes (watchers, computed, validate) | `reactive.py:125-` |
| Layout engines (vertical/horizontal/grid/dock) + arrange/resolve of fr/%/auto sizes | `layouts/`, `_arrange.py:253`, `_resolve.py:347`, `_layout_resolve.py` |
| **Compositor**: reflow → map of widget→region, clipping, z-order; produces `LayoutUpdate`/`ChopsUpdate`/`InlineUpdate` | `_compositor.py:282,365,1096-1248`; update classes `:59-166` |
| Strip = immutable line of Segments with crop/divide/cell-length cache | `strip.py:69,499,518,576,708` |
| Widgets (~60: Input, TextArea, DataTable, Tree, Markdown, Log, ...), screens, modals | `widgets/`, `screen.py`, `widget.py` (4956 lines) |
| Workers (thread/async), timers, animator | `worker.py`, `worker_manager.py`, `timer.py`, `_animator.py:590` |
| Fuzzy matching, command palette | `fuzzy.py`, `command.py` |
| Test pilot + SVG snapshot (pytest-textual-snapshot) | `pilot.py`; `pyproject.toml:118` |
| Spatial hit-testing map | `_spatial_map.py`; `Compositor.get_widget_at` `_compositor.py:829` |

### 2.3 API shape
Retained-mode widget tree (DOM, `dom.py` 1944 lines) with CSS selectors, `compose()` yields widgets, `on_*`/`@on` handlers by message type, reactive attributes trigger re-render. Class `App(Generic[ReturnType], DOMNode)` (`app.py:296`, `run()` `:2308`, `run_async` `:2220`). Declarative, closest to web.

### 2.4 Architecture
```mermaid
flowchart TB
  subgraph Driver[Driver per platform]
    IN[input reader / event thread] --> P[XTermParser]
    W[WriterThread]
  end
  P -- events.Key/Mouse/Paste/Resize --> MP[MessagePump asyncio.Queue per node]
  MP --> H[handlers / reactive / timers / workers]
  H --> L[Layout: arrange+resolve]
  L --> C[Compositor: regions, clipping]
  C -- Strip/Segments --> R[ChopsUpdate / LayoutUpdate]
  R --> W
```
- Concurrency: **asyncio single loop**, one `MessagePump` per DOM node with own `asyncio.Queue` (`message_pump.py:115,156,349,562-707`); dispatch finds `on_<message>` methods up the MRO (`:743`). `call_later`, `set_timer`, `set_interval` (`:378-490`). Blocking I/O in threads: Linux input via selectors thread, Windows via `_event_thread` (`windows_driver.py:38`), writer thread (`_writer_thread.py`), thread workers (`worker.py`).
- Rendering: widgets render to `Strip`s (cached in `_styles_cache.py`, 523 lines); compositor computes dirty regions and emits **partial updates** (`ChopsUpdate` = per-line fragments with absolute `move_to`), not whole-frame diff against previous screen; sync-output wraps frames (`app.py:4590`). Inline driver (`linux_inline_driver.py`, 325 lines) renders in scrollback region without alt screen.
- Reuses rich for Style/Segment/cell width (`_cells.py` imports `rich.cells`), so Unicode width is delegated.

### 2.5 Package split
Single repo, single dist `textual`; `textual-dev` (devtools) and `pytest-textual-snapshot` split out as separate dists (`pyproject.toml:115-118`). `textual` → `rich` direction one-way. Author-stated rationale not located; [inference] rich was the stable output layer, textual added runtime; a few modules were duplicated/replaced in textual over time (own `content.py`, `visual.py`, `style.py` alongside rich's — textual 8.x moves away from raw rich renderables [inference from file names `content.py`, `visual.py`, `strip.py`]).

### 2.6 Platform layer
Per-platform driver chosen at startup (`app.py:1573-1607`); Headless driver for tests (66 lines) and Web driver (serves the app over websocket, `web_driver.py`). Everything platform-specific is behind `Driver.start_application_mode/disable_input/write` (`driver.py`). Suspend/resume handled in driver (`linux_driver.py:68-82,211-222` NOP tcsetattr trick to re-assert tty after SIGCONT). Ctrl+C is a binding, not a signal (`app.py:463`).

### 2.7 Unicode
Delegates to `rich.cells` (`_cells.py:10-12`); no tables in textual itself.

### 2.8 Ideas to copy
- **Driver trait with 3+ implementations** (posix, windows, headless-for-tests): headless driver is key for provable/testable cores.
- **Parser as pure state machine over a byte/char stream** emitting typed events (`Parser.feed` → `Iterable[Message]`, `_xterm_parser.py:80`): SPARK Gold candidate; ESC-timeout handled outside via feed of `""`.
- **Capability probe at runtime** (DECRQM 2026 ⇒ enable) rather than env heuristics.
- Writer thread separate from the event loop ⇒ Ada protected object queue + writer task.
- Compositor producing *updates as data* (spans) → pure, testable.
- CSS-like theming is a large investment: tokenizer+parser+specificity ≈ the whole `css/` dir; candidate for a late, optional crate.

### 2.9 Pitfalls
- `app.py` 5040 and `widget.py` 4956 lines: god classes.
- Message pump per node ⇒ many queues; subtle ordering/await bugs [inference].
- No full-frame diff: relies on dirty regions, so correctness of invalidation is the risk.
- Mouse mode 1003 (any-event) is chatty.

---


## 3. prompt_toolkit (`existing/tui-frameworks/python/python-prompt-toolkit`, Python)

### 3.1 Identity
v3.0.53 (`pyproject.toml:3`), one runtime dep `wcwidth` (`pyproject.toml:24`). Readline replacement that scales to full-screen apps. Layers: input parsing, output backends, renderer with screen diff, layout, line editor/buffer, key bindings, event-loop integration, widgets, line-mode prompts, progress bar. Paths below relative to `existing/tui-frameworks/python/python-prompt-toolkit/src/prompt_toolkit/`.

### 3.2 Capability inventory
| Capability | Where |
|---|---|
| `Input` ABC + factory: Win32Input / Vt100Input / pipe inputs (tests) | `input/base.py`, `input/defaults.py:16-60`, `input/win32.py` (907 lines), `input/vt100.py`, `input/posix_pipe.py`, `input/win32_pipe.py` |
| **Vt100Parser**: generator state machine, prefix-of-longer-match cache, `feed`/`flush` | `input/vt100_parser.py:42,70,123,193,231` |
| Escape sequence → Keys table | `input/ansi_escape_sequences.py` (344 lines), `keys.py` |
| Typeahead buffer | `input/typeahead.py` |
| `Output` ABC: Vt100_Output, Win32Output (console API), Windows10_Output (VT), ConEmuOutput (proxy), PlainTextOutput | `output/base.py`, `output/vt100.py` (761), `output/win32.py` (685), `output/windows10.py:28-133`, `output/conemu.py:21-65`, `output/plain_text.py`; selection `output/defaults.py:42-106` |
| Output API: alt screen, mouse, bracketed paste, title, cursor shape, autowrap, CPR | `output/vt100.py:525-717` |
| Color depth: `NO_COLOR`, `PROMPT_TOOLKIT_COLOR_DEPTH` | `output/color_depth.py:39-64` |
| **Renderer + screen diff**: previous `Screen` vs new, minimal cursor moves | `renderer.py:40-60` (`_output_screen_diff`), `Renderer` `:330`; `layout/screen.py:21(Char),151(Screen)` |
| CPR probe, 2 s timeout, UNKNOWN/SUPPORTED/NOT_SUPPORTED | `renderer.py:322-341,469-498` |
| Layout: HSplit/VSplit/FloatContainer/Window/Conditional/Dynamic, Dimension | `layout/containers.py:83,192,235,473,736,1386,2597,2675`; `layout/dimension.py` |
| `Buffer` (undo, completion, history, validation) and immutable `Document` | `buffer.py:156`, `document.py:79` |
| Key bindings, `KeyProcessor` (chords, vi/emacs) | `key_binding/key_processor.py:71,425`, `key_binding/bindings/`, `vi_state.py`, `emacs_state.py` |
| Completion, auto-suggest, history, validation, clipboard, search | `completion/`, `auto_suggest.py`, `history.py`, `validation.py`, `clipboard/`, `search.py` |
| Lexer hook (Pygments bridge) = highlighter extension point | `lexers/pygments.py:36-72` |
| `PromptSession`, `prompt()`, dialogs, choice, progress bar | `shortcuts/prompt.py:228,880,1400`, `shortcuts/dialogs.py`, `shortcuts/choice_input.py`, `shortcuts/progress_bar/` |
| `patch_stdout`, `run_in_terminal` | `patch_stdout.py`; `application/run_in_terminal.py` (imported `application.py:86`) |
| Application run loop, `invalidate`, `min_redraw_interval`, SIGWINCH/SIGTSTP | `application/application.py:97-98,118,199,439-490,616-638` |
| wcwidth + per-char cache | `utils.py:15,126-172` |

### 3.3 API shape
`prompt("> ")` one-shot line mode (`shortcuts/prompt.py:880`) and `Application(layout=Layout(HSplit([...])), key_bindings=...)` full screen. Retained container tree; containers write into a `Screen` of `Char` cells.

### 3.4 Architecture
```mermaid
flowchart LR
  I[Input Vt100/Win32] --> VP[Vt100Parser feed/flush]
  VP --> KP[KeyProcessor]
  KP --> A[Application]
  A -- invalidate throttled --> L[Layout writes Screen]
  L --> R[Renderer diff prev/next Screen]
  R --> O[Output Vt100/Win32/Win10/ConEmu/Plain]
```
- Runtime: asyncio (`application.py:3`, `run_async :616`); `eventloop/inputhook.py` for GUI loops; Windows reads in a separate mechanism (`eventloop/win32.py`).
- Rendering: **cell-grid double buffer + diff**, the only explicit prev/next diff in this slice. Inline (non full-screen) prompts use CPR to learn the absolute cursor row (`renderer.py:469`). No mode 2026 (grep hit only Pygments "syntax synchronization", `lexers/pygments.py:4`).

### 3.5 Package split
Single dist; internal layering input/output → renderer → layout/buffer/key_binding → application → shortcuts. Extras (ptpython) are separate projects [memory]. Rationale: inferred, one library serving readline-style and full-screen with a shared renderer.

### 3.6 Platform layer
Best Windows story in the slice: legacy console API, Win10 VT (`windows10.py:25-55,111-128`), ConEmu proxy. Non-tty stdin handled in `input/defaults.py:36-57`. Bracketed paste, mouse, cursor shape in `output/vt100.py:553-672`. No kitty keyboard / OSC 52 found in files read.

### 3.7 Unicode
Third-party `wcwidth`, cached per string (`utils.py:126-172`); no grapheme clustering.

### 3.8 Ideas to copy
- `I_Input` / `I_Output` with Plain + pipe implementations (tests, non-TTY).
- Vt100Parser as table-driven state machine with prefix cache; SPARK Gold candidate.
- `_output_screen_diff(prev, next, size) → bytes`: pure, best provable render core.
- Redraw throttle; CPR capability state machine.
- `patch_stdout` / `run_in_terminal` patterns (log while editing; subprocess from TUI).
- Immutable `Document` + mutable `Buffer` split → provable line-editor core.
- Lexer ABC as highlighter hook.

### 3.9 Pitfalls
Big files (containers 2767, buffer 2030, application 1631 lines); Output backends diverge (needs ConEmu hack); lagging wcwidth.

---


## 4. ink (`existing/tui-frameworks/ts/ink`, TypeScript)

### 4.1 Identity
v8.0.0 (`package.json:3`). React renderer for CLIs: custom `react-reconciler` host + Yoga flexbox. Layers: line-mode live rendering, layout, text measure/wrap, input parsing, component runtime (hooks), scrollback handling. Used by Claude Code, Gemini CLI and other AI harnesses [memory]. Deps: `react-reconciler`, `yoga-layout ~3.2.1`, `string-width`, `wrap-ansi`, `cli-truncate`, `slice-ansi`, `@alcalzone/ansi-tokenize`, `ansi-escapes`, `is-in-ci`, `patch-console`, `es-toolkit` throttle (`package.json:46-68`, `src/ink.tsx:3-9`). `src/` ≈ 7.9k lines.

### 4.2 Capability inventory
| Capability | Where |
|---|---|
| React reconciler host config; `resetAfterCommit` triggers Yoga layout then render | `src/reconciler.ts:2,275-284,556` |
| DOM nodes each owning a Yoga node (created when attached) | `src/dom.ts:1,10,100-109` |
| Style props → Yoga (flex, margin, padding, gap, border, overflow) | `src/styles.ts` (785 lines), `render-border.ts`, `render-background.ts` |
| Render node tree → virtual `Output` (2D char/ANSI grid with clip, string-width cache) | `src/render-node-to-output.ts`, `src/output.ts:1,156,222,246` |
| Text wrap/truncate ANSI-aware | `src/wrap-text.ts`, `measure-text.ts:1,26` (widest-line), `ansi-tokenizer.ts` (511) |
| **`<Static>`**: output committed once above the live area (scrollback) | `src/components/Static.tsx`; handling `src/ink.tsx:284-303,440-457` |
| Frame writer: erase previous N lines + write (log-update), incremental line diff option | `src/log-update.ts` (409), `src/line-update.ts`, `ink.tsx:207 incrementalRendering` |
| Synchronized output BSU/ESU `?2026h/l` | `src/write-synchronized.ts:3-4`; used `ink.tsx:20` |
| Throttled render (`maxFps`) | `ink.tsx:3,206,264,292` |
| Alternate screen option, debug mode | `ink.tsx:200,257,272` |
| Non-interactive mode: CI (`is-in-ci`) or non-TTY ⇒ no erase/cursor/sync/resize/kitty, only final frame at unmount | `ink.tsx:228-236` |
| `patchConsole` to route console.log above the live region | `ink.tsx:9,202` |
| Input parser: paste bracket `200~/201~`, control-run splitting | `src/input-parser.ts:2-5,216,278`; `parse-keypress.ts` (574) |
| Kitty keyboard flags (progressive enhancement) | `src/kitty-keyboard.ts:1-19` |
| Hooks: useInput, usePaste, useFocus/useFocusManager, useCursor, useWindowSize, useAnimation, useApp, useStdin/out/err | `src/hooks/*` |
| Screen-reader mode | `hooks/use-is-screen-reader-enabled.ts`, `components/AccessibilityContext.ts` |
| `renderToString` (static render for tests/pipes) | `src/render-to-string.ts` (197) |
| Cursor positioning for IME (`useCursor`) | `src/cursor-helpers.ts`, `ink.tsx:119` comment |

### 4.3 API shape
Component model: `render(<App/>)`; `<Box flexDirection>`/`<Text color>`/`<Static items>` JSX; state via React hooks; keyboard via `useInput`. Retained virtual tree (React) re-rendered on state change; output is a **string frame** for a *line region*, not a cell screen (unless alternateScreen).

### 4.4 Architecture
```mermaid
flowchart LR
  R[React state change] --> RC[Reconciler commit]
  RC --> Y[Yoga computeLayout]
  Y --> O[renderNodeToOutput -> Output grid]
  O --> S[frame string + staticOutput]
  S --> T[throttle maxFps]
  T --> LU[log-update: erase N lines + write, BSU/ESU]
  STDIN[stdin raw] --> IP[input-parser] --> H[useInput / usePaste]
```
- Runtime: Node/Bun single event loop; React scheduler; stdin raw mode via `useStdin`; resize via `resized` handler (`ink.tsx:316`).
- Rendering: whole-frame string, **line-diff** in incremental mode; previous-frame height tracked to erase; frames that exactly fill the viewport cause desync (comment `ink.tsx:42,119`) — a documented hard case.
- Scrollback: Static items are emitted once and never redrawn; on alt-screen/debug they are accumulated and replayed on full clears (`ink.tsx:284-286,446`); suspend/resume buffers static output (`:302,451-457`). Exactly the pattern AI harnesses use for transcript history.

### 4.5 Package split
One package; deliberately thin: delegates width, wrap, truncate, ANSI tokenizing, colors (chalk), cursor, CI detection to sindresorhus micro-packages (`package.json:46-68`). Ecosystem packages (ink-text-input, ink-spinner, …) are external [memory]. Rationale: Node micro-module culture [inference].

### 4.6 Platform layer
No Windows-specific code in src; relies on Node tty + VT [inference from absence; not grepped exhaustively]. Env: `is-in-ci`, `stdout.isTTY` (`ink.tsx:228-236,534`). Kitty keyboard, bracketed paste, sync output, alt screen. Colors via chalk (§12). No mouse in the files listed (no mouse parser file).

### 4.7 Unicode
`string-width` (npm) + cache (`output.ts:222`), `widest-line`; ANSI tokenization via `@alcalzone/ansi-tokenize`.

### 4.8 Ideas to copy
- **Static/scrollback split**: "committed history" vs "live region" as first-class concepts; replay rules for alt-screen.
- Non-interactive degradation table (which features turn off) as a single explicit mode.
- Layout (Yoga) → Output grid → frame string pipeline; our layout can be pure SPARK, with a flexbox subset.
- `renderToString` for deterministic tests.
- Throttle + BSU/ESU wrapping.
### 4.9 Pitfalls
- Frames taller than the viewport and terminal resize desync the cursor-relative erase (`ink.tsx:42,119`).
- React dependency cost; reconciler/Yoga WASM size [inference].
- Needs `patchConsole` hack to keep stray logs from corrupting the live region.

---

## 5. opentui (`existing/tui-frameworks/ts/opentui`, Zig + TypeScript)

### 5.1 Identity
Monorepo (bun), `@opentui/core` v0.9.7 (`packages/core/package.json:2,12`). Native Zig core (`packages/native/src/*.zig`, ~36.8k lines) with TS bindings via FFI; framework bindings React/Solid; used by opencode [memory]. Layers: terminal I/O + capability, input parser, cell buffer + diff renderer, text buffer/editor, markdown, images, layout (Yoga), widgets (Renderables), keymap.

### 5.2 Package split (rationale central here)
| Package | Role | Evidence |
|---|---|---|
| `packages/native` | Zig core: terminal, renderer, buffer, utf8/grapheme, input parser, text-buffer/edit-buffer/editor-view, markdown, image/video/audio, yoga bridge | `native/src/*.zig`, `build.zig` |
| `packages/core` | TS API: Renderable tree, renderer, keybinding, parsers, tree-sitter highlighting, clipboard | `core/src/Renderable.ts`, `renderer.ts`, `lib/`, deps `core/package.json:72-76` |
| `packages/react`, `solid` | UI framework bindings over core | `react/package.json` ("React renderer … using OpenTUI core") |
| `packages/keymap` | "Standalone keymap package" | `keymap/package.json` |
| `packages/ssh` | "Serve OpenTUI apps over SSH" | `ssh/package.json` |
| `packages/three`, `qrcode`, `web`, `rust` | 3D renderer, QR renderable, web target, Rust binding | package.json descriptions |
Direction: framework bindings → core (TS) → native (Zig, FFI ABI files `context-*-abi.zig`). Rationale: performance (cell diff, unicode, text editing in native) with TS ergonomics [inference]; AGENTS.md rule "Do not interchange byte lengths, code points, graphemes, and terminal display-cell widths" (`AGENTS.md:10`) shows the unicode-unit discipline.

### 5.3 Capability inventory
| Capability | Where |
|---|---|
| Double cell buffer `currentRenderBuffer`/`nextRenderBuffer`, diff to terminal | `native/src/renderer.zig:324-325,527-528,716-729`; `buffer.zig` (4060), `renderer-output.zig` |
| Terminal state + capability negotiation: kitty keyboard/graphics, DECRQM 2026 sync (`auto` mode drops sync for remote endpoints that did not report it), OSC 66 width probe, XTVERSION | `native/src/terminal.zig:15-21,62-73,203-262` |
| Windows branch: `builtin.os.tag == .windows`, kernel32 `FlushConsoleInputBuffer`, Windows Terminal detection | `terminal.zig:441,607,2010-2013`; `windows-msvc-shim.c` |
| Input parser in Zig with documented grammar/state table, bounded `Sink`, paste state | `native/src/input-parser.zig` (1474 lines; header `:4`, `Sink :127-156`); TS side `core/src/lib/stdin-parser-native.ts`, conformance JSON `stdin-parser.conformance.json` |
| Text buffer (rope), edit buffer, editor view (multi-line editor, marks, highlight layers) | `native/src/rope.zig`, `text-buffer*.zig`, `edit-buffer.zig`, `editor-view.zig` (991), `highlight-layers.zig` |
| Markdown renderer incl. inline + tables (native!) | `native/src/markdown.zig` (4797), `markdown-inline.zig`, `markdown-tables.zig` |
| Images (kitty graphics), video, audio | `image.zig`, `kitty-transport.zig`, `terminal-image.zig`, `video.zig`, `audio.zig` |
| Embedded terminal (ghostty-vt) | `native/src/embedded-terminal/`, `ghostty-vt.zig` |
| Split scrollback region | `native/src/split-scrollback.zig` |
| Yoga layout bridge | `yoga-bridge.cpp`, `yoga.zig`, `core/src/yoga.ts` |
| OSC 8 links, clipboard (OSC 52/host) | `link.zig`, `clipboard/`, `core/src/lib/clipboard.ts` |
| Unicode: `WidthMethod` enum (wcwidth / unicode…), east-asian width via `uucode`, grapheme module | `utf8.zig:6-7,389,497,510`, `grapheme.zig` (680) |
| Native scene/session/span-feed objects with explicit ownership | `scene.zig`, `session.zig`, `native-span-feed.zig` (1119) |
| TestRenderer for automated debugging | `AGENTS.md` (Verification), `core/src/testing.ts` |

### 5.4 API shape
Retained `Renderable` tree (`core/src/Renderable.ts`) + native cell buffer; components Box/Text/Input/Textarea/ScrollBox/Markdown etc. [memory for names]; frameworks bind via reconciler (React/Solid). Declarative via React/Solid or imperative constructors.

### 5.5 Architecture & runtime
Cell-buffer double-buffer diff in Zig, synchronized output when negotiated, kitty/OSC probes at start with replies matched by ordering after the 2026 query (`terminal.zig:241`). Runtime: JS event loop calls into native via FFI; native has threads (`ThreadingFailed` `renderer.zig:55`) and a stdout writer (`stdout-writer.zig`). Input parser sits **in the native layer** with a bounded sink — an AoRTE-minded design.

### 5.6 Ideas to copy
- Splitting a **pure, bounded native core** (parser, buffer diff, text buffer, grapheme width) from a thin language API: matches the Ada plan (SPARK core, boundary in Ada).
- Documented parser grammar + conformance JSON shared by implementations; golden-driven parser tests.
- `WidthMethod` as explicit parameter (wcwidth vs grapheme-aware), plus runtime probe of terminal width behavior (OSC 66).
- Capability negotiation state machine with ordered replies, `auto/on/off` sync policy per remote/local.
- Rope-based text buffer + editor view separated from rendering — for the multi-line editor of AI harnesses.
- Separate keymap package (reusable by non-TUI).
### 5.7 Pitfalls
- Huge native surface (36k Zig lines; 4–5k-line files `markdown.zig`, `buffer.zig`) and bundled vendors (ffmpeg, lcms2) — scope creep beyond TUI (video/audio/3D).
- FFI ABI generated files (`native-abi.generated.ts`) must stay in sync; AGENTS.md insists on explicit native ownership/cleanup — source of lifetime bugs.
- Bun/Node dual-runtime seams (`AGENTS.md`).

---


## 6. clack (`existing/tui-frameworks/ts/clack`, TypeScript)

### 6.1 Identity
pnpm workspace (`pnpm-workspace.yaml`) with two packages: `@clack/core` 1.6.0 (headless prompt engine) and `@clack/prompts` 1.9.0 (styled prompts, spinner, log, task-log, progress bar). Layers: line-mode prompts, spinners/progress, raw-mode key handling. Paths relative to `existing/tui-frameworks/ts/clack/packages/`.

### 6.2 Package split (the rationale case)
| Package | Contains | Evidence |
|---|---|---|
| `core` | `Prompt` base class + state machine (`initial/active/submit/cancel/error`), one class per prompt kind with **no styling** (text, select, multi-select, confirm, password, date, autocomplete, multi-line, path…), `CANCEL_SYMBOL`/`isCancel`, `setRawMode`, `diffLines`, settings/keybinding aliases, validation (standard-schema) | `core/src/prompts/*.ts` (11 files), `core/src/prompts/prompt.ts:49,55,148-196,281-320`, `core/src/utils/index.ts:16-35`, `utils/settings.ts`, `standard-schema.ts` |
| `prompts` | Visual layer: symbols with unicode/ASCII fallback, step bars, `spinner` (setInterval frames, SIGINT/SIGTERM/exit cleanup, CI mode), `task-log`, `progress-bar`, `log`, `note`, `box`, `group` flow | `prompts/src/common.ts:7-22`, `spinner.ts:40-109,145-156`, `task-log.ts`, `progress-bar.ts` |
Dependency direction: `prompts → core`; both use `sisteransi` (escape codes), `fast-string-width`, `fast-wrap-ansi` (`core/package.json:57-61`, `prompts/package.json:57-62`). **Rationale (inferred from code)**: `core` takes a `render` callback (`prompt.ts:49,76`) so the state machine + input handling are reusable with any theme; `prompts` is just the theme+composition. Users can build custom prompts on core (public export) [memory: README says so].

### 6.3 Capability inventory
| Capability | Where |
|---|---|
| Prompt lifecycle: promise-based; `readline.createInterface`, raw mode on/off, cursor hide/show, cancel resolves `CANCEL_SYMBOL` | `core/src/prompts/prompt.ts:148-199` |
| Frame render: wrap to columns, erase previous lines (`cursor.move(-999, -lines)`), diff lines | `prompt.ts:305-325`; `diffLines` import `:10` |
| Key actions mapping (`isActionKey`: cancel/submit/up/down…) with user-overridable aliases | `prompt.ts:281`; `core/src/utils/settings.ts` |
| Unicode/ASCII symbol fallback, CI detect (`CI=true`), TTY check | `prompts/src/common.ts:5-22` |
| Spinner: frames/delay, timer indicator, cleans up on SIGINT/SIGTERM/uncaught, newline-only output in CI | `prompts/src/spinner.ts:16-109,145-160` |
| Multi-line editor prompt, date prompt, path, autocomplete | `core/src/prompts/multi-line.ts`, `date.ts`, `path.ts` (prompts), `autocomplete.ts` |

### 6.4 API shape / architecture
`const name = await text({message}); if (isCancel(name)) {cancel(); process.exit(0)}`. Immediate, linear "flow", one prompt active at a time. Concurrency: Node event loop + `readline` keypress events; spinner is a `setInterval`. Rendering: **redraw whole prompt frame in place** (erase N lines, write). No layout engine.

### 6.5 Platform layer
Relies on Node `readline`/tty; `isUnicodeSupported` (Windows terminal heuristics) [npm pkg]; no direct Windows API. CI → plain output.

### 6.6 Ideas / pitfalls
- Copy: **headless prompt state machines separate from theme** (`core` vs `prompts`); `Cancel` as a distinct result type, not an exception; ASCII fallback table for every glyph; spinner signal-safe cleanup; multi-line editor in line mode.
- Pitfall: raw-mode + `readline` coupling hides editing logic in Node internals (cursor via `rl.cursor`, `prompt.ts:219`), not portable/provable; each prompt re-implements frame diffing minimalistically.

---

## 7. typer (`existing/tui-frameworks/python/typer`, Python)

### 7.1 Identity
CLI parser built on click (type-hint driven) with **optional rich** for help/errors/tracebacks. Layers: CLI parsing (not our scope), help/error rendering delegation, shell completion. Deps: `pydantic`, `shellingham`, `rich>=13.8`, `annotated-doc`, `colorama` on Windows (`pyproject.toml:35-40`). Files: `typer/main.py` (1789), `core.py` (1329), `rich_utils.py` (758), `params.py`, `models.py`, `completion.py`.

### 7.2 How it delegates to rich (relevant for Aclida `cli` ↔ `style`)
| Concern | Mechanism | Evidence |
|---|---|---|
| Single seam module | all rich usage confined to `typer/rich_utils.py`; lint rule bans direct `rich` imports elsewhere and bans module-level import of `typer.rich_utils` | `pyproject.toml:171-172,206-209`; `main.py:71-74` imports lazily |
| Optional | `HAS_RICH = parse_boolean_env_var(TYPER_USE_RICH, default=True)`; code falls back to click's plain formatter | `core.py:35-37,351,381,540` |
| Console factory with theme (named styles `option`, `switch`, `types`, `usage`), highlighters, forced color/terminal/width from config | `rich_utils.py:108-160` (`_get_rich_console`) |
| Help = panels (Options, Commands, custom `rich_help_panel`) built from click objects | `rich_utils.py:354,460,536`; `core.py:425-434` |
| Errors: `rich_format_error(click_exc)` prints to stderr console; special-cased no-args-is-help | `rich_utils.py:678-715` |
| Markup mode per command (`rich_markup_mode`: None/markdown/rich) | `core.py:311,537-540` |
| Traceback rendering via rich | `rich_utils.py:743`; `main.py:71-74` |
**Conclusion**: the parser core is renderer-agnostic; the renderer is injected at format time through one adapter module and can be disabled. Parser exposes data (params, help text, panels), the adapter turns it into styled output. For Aclida: `cli` should produce a **help/error model** and `style`-aware rendering should live in an adapter (a separate crate or a child package), instead of `cli` → `style`.

### 7.3 Other
Concurrency: none. Platform: relies on click+rich; `colorama` on Windows. Unicode: via rich. Pitfall: pydantic dependency heavy; env-var switches (`TYPER_USE_RICH`, force terminal) proliferate. Idea: completion via `shellingham` shell detection (`completion.py`).

---

## 8. urwid (`existing/tui-frameworks/python/urwid`, Python)

### 8.1 Identity
Old (2004, `_posix_raw_display.py:2` copyright Ian Ward) retained-mode widget TUI. Layers: display backends, event loops, canvas, widgets, text layout. Package `urwid/`: `display/`, `event_loop/`, `canvas/`, `widget/`, `ansi_parser/`, `vterm.py`, `text_layout.py`, `str_util.py`.

### 8.2 Capability inventory
| Capability | Where |
|---|---|
| Display backends: raw posix, raw win32, curses, web, websocket, html_fragment, lcd | `display/_posix_raw_display.py` (679), `_win32_raw_display.py` (568), `curses.py`, `web.py`, `websocket.py`, `html_fragment.py`; shared `_raw_display_base/{_input,_screen,_modes,_detection,_attributes}.py` |
| Pluggable event loops: select, asyncio, glib, tornado, trio, guarded | `event_loop/{select_loop,asyncio_loop,glib_loop,tornado_loop,trio_loop,guarded_loop}.py`; `EventLoop` ABC `abstract_loop.py:57`; `MainLoop` `main_loop.py:198` |
| Signals: SIGWINCH handler, SIGTSTP handling, in-band resize (DEC 2048), alternate-scroll, gpm mouse | `_posix_raw_display.py:132-160,206-228` |
| Canvas model (immutable, cached, composite) | `canvas/{_base,_cache,_composite,_text}.py`, `canvas/term/` |
| Embedded terminal emulator widget | `vterm.py`, `widget/terminal_output.py`, `canvas/term` |
| Widget library (~45 files: Edit, ListBox, Pile, Columns, Overlay, Frame, Table, Tabs, Spinner, ProgressBar, BarGraph, BigText…) | `widget/*.py` |
| Text layout / wrap | `text_layout.py` |
| Char width via `wcwidth` | `str_util.py:31` |

### 8.3 Ideas / pitfalls
- Copy: **EventLoop ABC with several implementations** — in Ada: a small `I_Event_Loop` (fd-poll + timers + alarm) with a select/poll implementation and a protected-object task variant; **Canvas as immutable, cacheable, composable** (render only changed widgets); terminal-emulator widget as late-stage extra.
- Pitfall: widget "box/flow/fixed" sizing trichotomy is complex; deprecation churn (`str_util.py:50-61` deprecating `get_char_width` in favor of `wcwidth`).

---

## 9. questionary (`existing/tui-frameworks/python/questionary`, Python)

`questionary/` = prompts (`prompts/{text,password,confirm,select,rawselect,checkbox,autocomplete,path,press_any_key_to_continue}.py`), `form.py` (compose several), `question.py` (ask wrapper), `styles.py`. **Entire package is a thin layer over prompt_toolkit** (`pyproject.toml:43`: `prompt_toolkit >=2.0,<4.0`): each prompt builds a PTK `Application`/`PromptSession` with key bindings and styles. Layer: line-mode prompts. Split rationale: the author does not implement terminal I/O, key parsing or rendering at all [inference]. Lesson: with a complete line-editor/application layer underneath (PTK), prompts become ~100-line components; for Aclida a `prompts` crate should sit on a `line editor` + `tui-core` rather than its own raw-mode code. Pitfall: tied to PTK's major versions (range `>=2,<4`).

---

## 10. Inquirer.js (`existing/tui-frameworks/ts/Inquirer.js`, TypeScript)

Monorepo (lerna/turbo/yarn). `@inquirer/core` 12.1.0 is a **hook-based prompt runtime** (`packages/core/src/lib/{create-prompt,hook-engine,use-state,use-effect,use-memo,use-ref,use-keypress,use-prefix,screen-manager,theme,make-theme,key,errors,Separator}.ts`) — React-like hooks for prompts; each prompt is its own package: `input`, `select`, `checkbox`, `confirm`, `password`, `editor`, `expand`, `number`, `rawlist`, `search`, plus `prompts` bundle, legacy `inquirer` 14.3.0 aggregate, `ansi`, `figures`, `i18n`, `testing`, `external-editor`, `type` (`packages/` listing). Deps of core: `@inquirer/ansi`, `figures`, `type`, `cli-width`, `fast-wrap-ansi`, `mute-stream`, `signal-exit` (`core/package.json:75-83`).
- ScreenManager: tracks previous frame height, `eraseLines(height)` + `cursorUp/Down`, handles bottom content (`screen-manager.ts:13-91`) = same "erase N lines, rewrite" strategy as ink/clack.
- Split rationale (inferred from layout): the **finest granularity of the slice** — one npm package per prompt so users install only what they use and so prompts can version independently; core stays tiny. Rewrite from monolithic `inquirer` (v8, a single package) into modular `@inquirer/*` [memory: v9+ rewrite].
- Copy: **testing package** (`packages/testing`) driving prompts with simulated key input; `i18n` as separate package; hook model for local prompt state; `signal-exit` for cleanup.
- Pitfall: hooks reimplement React semantics in a non-React setting; many micro-packages increase release overhead.

---

## 11. enquirer (`existing/tui-frameworks/ts/enquirer`, JavaScript)

v2.4.1 (`package.json:4`), deps only `ansi-colors`, `strip-ansi` (`:29-32`). `lib/prompt.js` (497 lines) base class, `keypress.js` (245) own key parser, `render.js`, `state.js`, `theme.js`, `ansi.js`, 19 prompt types (`lib/prompts/{input,text,select,multiselect,autocomplete,form,survey,scale,sort,snippet,quiz,toggle,numeral,password,list,basicauth,invisible,editable,confirm}.js`). Class-inheritance model (Prompt → ArrayPrompt → Select/…). Richer prompt zoo (form, snippet, survey, sort, scale) than inquirer/clack — useful as *feature list* for a forms crate. Pitfall: unmaintained-ish, no TS source, own keypress (245 lines) is simplistic.

---

## 12. chalk (`existing/tui-frameworks/ts/chalk`, JavaScript)

v6.0.1 (`package.json:3`). Source = `source/index.js` (259 lines), `utilities.js`, vendored `ansi-styles` and `supports-color`. Layer: styling + color capability detection.
- Detection ladder (`source/vendor/supports-color/index.js`): `FORCE_COLOR` (`false`/`true`/empty/0-3, `:33-55,95`), Azure `TF_BUILD`+`AGENT_NAME` (`:102`), `CI` with named providers (GitHub Actions, CircleCI → truecolor; Travis, GitLab, … → basic) (`:130-135`), `COLORTERM=truecolor` (`:146`), `TERM_PROGRAM` + version (iTerm 3+ etc., `:162`), plus TERM suffix tests [memory for rest]. Isolated, table-like → ideal to compare with `termicap` (the owner's crate already covers this).
- API: chainable builder `chalk.red.bold('x')`, level 0–3; downgrade of truecolor → 256 → 16 by arithmetic (ansi-styles) [memory].
- Idea: **pure functions string→string with color-level parameter**; tiny, zero logic besides detection. Pitfall: global mutable `level`; env sniffing duplicates what each lib re-implements (every lib in the slice has its own CI/TTY logic: clack `common.ts:8`, ink `is-in-ci`, ora `is-interactive`) → argument for one shared capability crate (`termicap` exists).

---

## 13. ora (`existing/tui-frameworks/ts/ora`, JavaScript)

879-line `index.js`. Spinner class. Deps: chalk, `cli-cursor`, `cli-spinners` (data of ~80 spinners), `is-interactive`, `is-unicode-supported`, `log-symbols`, `stdin-discarder`, `string-width` (`package.json:41-50`). Features: `isEnabled` defaults to `isInteractive({stream})` (`index.js:163-164`), `hideCursor`, `discardStdin` (stops stdin echo corrupting the spinner), `_linesToClear` bookkeeping for multi-line text with string-width/grapheme segmentation (`:99,125`), console-integration example `example-console-integration.js`. Rendering: interval timer, erase previous lines, rewrite. Non-interactive → no animation, final status line only.
Idea: spinner = **frames data + interval + clear-lines bookkeeping**; non-TTY degrade to single lines; stdin discarding while animating (Ada: put terminal in no-echo during spinner). Pitfall: single spinner; not concurrent-safe (listr2 solves that).

---

## 14. listr2 (`existing/tui-frameworks/ts/listr2`, TypeScript)

Workspace: `listr2` 11.4.1 (task runner), `manager` 4.3.4, `prompt-adapter-enquirer` 4.4.4, `prompt-adapter-inquirer` 4.3.4 (`packages/*/package.json`). Core `packages/listr2/src/{listr.ts,lib/{task,task-wrapper,event-manager,listr-event-manager,listr-task-event-manager}.ts,renderer/{default,simple,verbose,silent,test}}`.
- **Renderer strategy pattern**: `default` (animated live tree), `simple` (line log), `verbose` (CI), `silent`, `test`; `fallbackRenderer: 'simple'` plus `fallbackRendererCondition` and `silentRendererCondition` (`listr.ts:61,119-122`) → automatic CI/non-TTY degrade chosen at construction.
- Task model: tree of tasks with concurrency, subtasks, rollback, retry, skip, per-task output bars; event manager decouples execution from rendering (`lib/*event-manager.ts`).
- Prompts via adapters (enquirer/inquirer) split into their own packages so listr2 has no prompt dependency; prompts pause/redirect the renderer [memory].
- Idea (for package-manager archetype): **model (tasks, state, events) ⟂ renderer (default/simple/verbose/silent)** with the same event stream; pure state model is SPARK-friendly; renderers are I/O.
- Pitfall: default renderer repaints the full tree on a timer (log-update style); heavy with 100s of concurrent tasks [inference].

---

## 15. blessed-contrib (`existing/layout-frameworks/blessed-contrib`, JavaScript)

v4.11.0 (`package.json:3`): dashboard widgets **on top of blessed** (not part of this repo; `blessed` is a peer dependency [memory]). `lib/widget/{canvas,charts/{bar,line,stacked-bar},donut,gauge,gauge-list,lcd,log,map,markdown,picture,sparkline,table,tree}.js`, `lib/layout/` (grid, carousel). `Canvas` extends blessed `Box` and uses a **drawille** braille-dot canvas (`lib/widget/canvas.js:1-25`, dep `drawille-canvas-blessed-contrib`). Markdown via `marked` + `marked-terminal` (deps). Layer: widgets (charts) + grid layout.
Ideas: **braille/half-block sub-cell canvas** (2×4 dots per cell) for sparklines/charts — a pure raster→cell mapping, SPARK-friendly, in a separate optional `charts` crate; grid layout of 12×12 cells for dashboards (k9s/htop-like archetype). Pitfall: blessed unmaintained; dependency staleness (`chalk ^1.1`, `lodash`), tied to blessed's retained widget model.

---

## 16. Cross-library synthesis

### 16.1 Common layering
```mermaid
flowchart TB
  subgraph L0[Platform]
    T[tty raw mode / signals / console API / VT enable]
  end
  subgraph L1[Capability]
    C[env + probe: color depth, 2026, kitty, width]
  end
  subgraph L2[Codec]
    IP[input parser state machine]
    OP[escape-sequence writers]
  end
  subgraph L3[Text]
    W[cell width / graphemes / wrap / truncate]
    ST[style + color model]
  end
  subgraph L4[Render]
    SEG[segments / cell buffer]
    DIFF[diff or line-erase]
    LAY[layout]
  end
  subgraph L5[Runtime]
    EV[event loop / message pump / timers]
  end
  subgraph L6[Widgets & interaction]
    ED[line editor]
    PR[prompts]
    PG[spinners / progress]
    WD[widgets / charts]
  end
  L0 --> L1 --> L2 --> L3 --> L4 --> L5 --> L6
```
All 15 libraries fit this; each library covers a contiguous slice (chalk: L1+L3; rich: L1,L3,L4 w/o input; prompt_toolkit: L0–L6 except nothing of CLI parsing; clack/inquirer: L0 thin + L5 (readline) + L6 prompts).

### 16.2 Recurring package boundaries
| Boundary | Examples (evidence) | Stable / merged / split |
|---|---|---|
| Output/styling lib vs interactive runtime | rich → textual (`textual pyproject:51`), chalk → ora/ink | **Stable**: Python and TS both kept output-only libs separate from runtimes |
| Headless prompt engine vs themed prompts | clack `core`/`prompts` (§6.2); Inquirer `core` + per-prompt packages (§10); listr2 core + prompt adapters (§14) | **Converging pattern**, recent rewrites split; the earlier monoliths (inquirer v8, enquirer §11) are monolithic |
| Prompts on top of a general line-editor/TUI | questionary → prompt_toolkit (§9); prompts inside PTK `shortcuts/` (§3) | Prompt lib is thin when a runtime exists |
| Native core + language API + framework bindings | opentui native/core/react/solid (§5.2) | New (2025–26) trend: perf-critical pure code in a native core |
| Parser vs renderer | typer → `rich_utils` seam (§7.2) | Optional adapter, env switch |
| Platform backends behind one interface | textual drivers (5), PTK Input/Output (Win32/VT/ConEmu/Plain), urwid raw displays + event loops | Always an ABC with ≥3 impls incl. a test/headless one |
| Model ⟂ renderer for task lists | listr2 renderers (default/simple/verbose/silent) | Stable |
Textual vs rich: textual keeps depending on rich for Style/Segment/width yet grows its own `content.py/visual.py/strip.py` [inference from file names] — shows that an output IR good for printing is not always the right IR for retained UI; plan the Segment/Strip abstraction to serve both from the start.

### 16.3 Rendering strategies compared
| Lib | Strategy | Sync 2026 |
|---|---|---|
| rich | re-render region, cursor-up erase, no diff | no |
| textual | dirty-region partial updates (`ChopsUpdate`) | yes, probed (DECRQM) |
| prompt_toolkit | double-buffer Screen diff | no |
| ink | line frame, erase-N, incremental line diff | yes (BSU/ESU) |
| opentui | double cell buffer diff (Zig) | yes, negotiated, policy auto/on/off |
| clack / inquirer / ora / listr2 | erase-N lines & rewrite | no |
| urwid | canvas cache, curses-like diff [memory] | no |

### 16.4 Concurrency patterns
| Lib | Model |
|---|---|
| rich | sync + refresh thread + RLock + thread-local buffers |
| textual | asyncio, one queue per node, writer thread, reader threads |
| prompt_toolkit | asyncio; input via loop reader; inputhook for GUI |
| urwid | pluggable loops (select/asyncio/glib/tornado/trio) |
| ink, clack, inquirer, ora, listr2 | Node event loop; timers via setInterval |
| opentui | JS loop + native threads/stdout writer |
For Ada: layers 0–4 single-threaded and pure; one **writer task** (protected queue → blocking tty write, as textual `_writer_thread.py`) and one **input task**/poll; a protected "event queue" to the app; spinner/progress refresh as a timer task. A single-thread poll loop (select + timers) works for everything except blocking Windows console reads, which need a helper task.

### 16.5 Platform handling summary
Best Windows treatments: prompt_toolkit (3 backends), textual (event thread + `win32.py` structs), rich (legacy renderer), opentui (kernel32 calls in Zig). Signals: SIGWINCH + SIGTSTP/SIGCONT only in urwid/textual/PTK; TS libs lean on Node (`signal-exit`, process.on). Non-TTY/CI: ink table of what turns off, listr2 fallback renderer, clack CI newline spinner, ora isEnabled. Env conventions: `NO_COLOR` (rich, PTK), `FORCE_COLOR` (rich, chalk), `TTY_COMPATIBLE` (rich), `CI` (clack, ink, chalk). Kitty keyboard: textual, ink, opentui only. OSC 52: textual (`app.py:1786`), opentui. OSC 8: rich `Style.link`, opentui `link.zig`.

### 16.6 Capability → libs
| Capability | Libraries |
|---|---|
| Color depth detection / downgrade | chalk, rich (`console.py:805`), PTK (`color_depth.py`), opentui (`terminal.zig`) |
| TTY/CI/NO_COLOR/FORCE_COLOR fallback | rich, chalk, ink, clack, ora, listr2, PTK |
| Cell width / graphemes | rich (`cells.py`), opentui (`utf8.zig`, `grapheme.zig`), PTK (wcwidth), urwid (wcwidth), ink/ora/clack (string-width) |
| Wrap/truncate ANSI-aware | rich, ink (wrap-ansi), clack/inquirer (fast-wrap-ansi) |
| Segment / styled-span IR | rich, textual (Strip), ink (Output), opentui (buffer), urwid (Canvas) |
| Layout engine | rich (Layout/Table), textual (CSS+layouts), PTK (containers), ink (Yoga), opentui (Yoga), urwid (widgets), blessed-contrib (grid) |
| Cell buffer + diff | PTK, opentui, textual (regions) |
| Line-region redraw | rich Live, ink, clack, inquirer, ora, listr2 |
| Input parser (VT/xterm) | textual, PTK, ink, opentui, enquirer(own keypress) |
| Windows console input/output | PTK, textual, rich, urwid, opentui |
| Mouse / bracketed paste / focus | textual, PTK, opentui, ink (paste only) |
| Kitty keyboard | textual, ink, opentui |
| Synchronized output 2026 | textual, ink, opentui |
| Event runtime / message pump | textual, PTK Application, urwid MainLoop, ink (React) |
| Line editor / multi-line text | PTK Buffer/Document, opentui edit-buffer/editor-view, clack multi-line |
| Prompts (select, confirm, text, …) | clack, inquirer, enquirer, questionary, PTK shortcuts, rich prompt, textual widgets |
| Fuzzy matching | textual `fuzzy.py`, PTK `completion/fuzzy_completer.py` |
| Spinners / progress | rich, ora, clack, listr2, PTK progress_bar, urwid, textual |
| Task tree/concurrent progress | listr2, rich Progress |
| Markdown rendering | rich, textual, opentui (native), blessed-contrib |
| Syntax highlight hook | rich (pygments), PTK lexers, opentui (tree-sitter), textual |
| Log above live region | rich RenderHook, PTK patch_stdout, ink patchConsole |
| Subprocess suspend/resume | PTK run_in_terminal, textual driver suspend |
| Test harness (headless) | textual pilot+snapshots, PTK pipe input, opentui TestRenderer, inquirer testing, ink renderToString |
| Parser→styled help | typer (rich_utils) |
| Charts/sparklines | blessed-contrib (drawille) |
| Accessibility/screen reader | ink |
| Remote/web target | textual web driver, urwid web, opentui ssh |

### 16.7 Top insights for an Ada/SPARK suite
1. **Pure-core / boundary split matches the strongest designs**: opentui's bounded native core (parser, cell diff, text buffer, width) and PTK's `_output_screen_diff`, `Vt100Parser`, `Document` are exactly the SPARK Gold targets; platform backends (Input/Output/Driver with Plain/Headless variants) are the `SPARK_Mode => Off` boundary.
2. **Keep three things separate and shared**: capability detection (every lib re-implements CI/TTY/color sniffing — use `termicap` once), a Segment/Strip IR (rich→textual shows it must serve both print and retained UI), and renderers as strategies (listr2, rich Live) selected by capability; typer shows the parser should emit a model and not depend on the renderer.
3. **Granularity precedent**: clack (2 packages: headless core + themed prompts) and listr2 (core + adapters) are the sweet spot; Inquirer's one-package-per-prompt and rich's single package are the extremes. For Alire/SPARK proof cost, cut crates on proof/dependency seams (pure core vs I/O), not per widget.

<!-- slice complete -->
