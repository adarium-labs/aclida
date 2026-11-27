# Capability catalogue — Claude track

Status: 2026-11-21. Consolidates the five slices (`slices/*.md`) and
[`archetype-requirements.md`](archetype-requirements.md). One row per capability; evidence for each provider is in
the slice named in the **Src** column (`go`, `rs` = rust-and-others, `py` = python-ts, `ai` = apps-ai-harness,
`ap` = apps-tools), with the slice's `file:line` citations.

## Legend

**Layer** (bottom-up):

| Code | Layer | Nature |
|---|---|---|
| L0 | OS boundary: tty handles, raw/cooked, console modes, size, signals, process/PTY | I/O, platform-specific |
| L1 | Capability detection: env policy, isatty, colour level, terminal identity, active probes | mostly I/O + pure classifiers (termicap) |
| L2 | Codecs: escape-sequence encoders, input/VT decoders | pure |
| L3 | Text core: width, graphemes, wrap, truncate, sanitise | pure |
| L4 | Style model: colours, attributes, themes, downgrade | pure |
| L5 | Document IR + static composition: spans/lines, boxes, tables, trees, columns | pure |
| L6 | Screen rendering: cell/line buffers, diff, viewports, live region, write path | pure core + thin writer |
| L7 | Runtime: terminal session, event queue, timers, scheduling, producers | tasking + I/O |
| L8 | Interaction components: editor core, prompts, progress, fuzzy, widgets, layout solver, keymaps | pure models + renderers |
| L9 | Rich text: markdown, diff view, highlighter hook, logging formatter | pure |
| LP | Application plumbing: config/XDG, log sinks, i18n, env, structured output, human formatting | mixed |

**Archetypes**: H = AI harness, P = package manager, I = infra tool, T = interactive TUI. Letter = needed;
**bold** = core (C) for that archetype.

**SPARK**: **G** pure, bounded → Gold/AoRTE target; **S** pure but needs heap/containers or float → Silver
(AoRTE) target; **B** OS/I/O boundary → Ada, `SPARK_Mode => Off`, documented; **H** hook (no implementation).

**Class**: In = Aclida implements; Hook = Aclida defines the interface only; Out = out of scope (brief).

**Today**: what exists in the Aclida ecosystem now — `tc` termicap, `st` aclida_style, `rf` aclida_reflow,
`at` aclida_terminal, `cli` aclida_cli, `cm` aclida_common, `dg` aclida_docgen, `uw` umwi, `as` anystrings;
`–` = nothing.

## L0 — OS boundary

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C01 | isatty per stream (stdin/out/err), `/dev/tty` / `CONIN$` fallback when stdin is data | x/term, crossterm, bubbletea (go, rs) | **H P I T** | B | Win: console handle vs pipe, MSYS/Cygwin named pipes | In | tc (`Termicap.TTY`) |
| C02 | Raw / cooked mode with saved state, idempotent enter/leave | x/term+termios, crossterm, termwiz, PTK (go, rs, py) | **H** P I **T** | B | termios vs `SetConsoleMode`; macOS tty poll quirk (console) | In | tc private (`Termicap.OSC` probe only) |
| C03 | Windows VT output enable (`ENABLE_VIRTUAL_TERMINAL_PROCESSING`) + legacy fallback | crossterm, anstyle-wincon, rich, lipgloss (rs, py, go) | **H P I T** | B | Win 10 build ≥ 10586; legacy conhost | In | tc (`win32_vt`) |
| C04 | Windows VT input (`ENABLE_VIRTUAL_TERMINAL_INPUT`) or input-record decoding | x/input, pi, omp, Terminal.Gui (go, ai) | **H** T | B | input records vs VT bytes, Shift+Enter quirks | In | – |
| C05 | Terminal size query | all backends | **H P I T** | B | `TIOCGWINSZ` / `GetConsoleScreenBufferInfo` | In | tc (`Dimensions`) |
| C06 | Resize notification (SIGWINCH self-pipe; Windows buffer-size events / polling) | crossterm, termwiz, tcell, bubbletea (rs, go) | **H** I **T** | B | no SIGWINCH on Windows | In | tc (`Sigwinch`, POSIX) |
| C07 | Signal handling: SIGINT/SIGTERM → events in raw mode, SIGTSTP/SIGCONT suspend-resume, SIGPIPE/EPIPE quiet | bubbletea, codex job_control, btop (go, ai, ap) | **H P I T** | B | Windows: Ctrl-C/Ctrl-Break handler, no suspend | In | at (EPIPE only) |
| C08 | Non-blocking / cancellable input read with timeout, multiplexed with a wake-up | crossterm mio/self-pipe, x/input cancelreader, crossterm Windows `WaitForMultipleObjects` (rs, go) | **H** I **T** | B | Win console read blocks → helper task | In | – |
| C09 | Sub-process spawn with pipes, env, cwd, exit status | all apps (ai, ap) | **H P I T** | B | `CreateProcess` vs fork/exec | In (L0 helper) | – (GNAT.OS_Lib only) |
| C10 | PTY / ConPTY session for children (+ resize forwarding) | x/xpty+conpty, codex utils/pty, omp (go, ai) | **H** I T | B | ConPTY ≥ Win10 1809 | In | – |
| C11 | Terminal hand-over to child (release/restore modes, drain pending replies) | bubbletea Exec, tview Suspend, codex (go, ai) | **H** I **T** | B | — | In | – |
| C12 | `$EDITOR`/`$VISUAL` and `$PAGER` launch helpers | x/editor, gh, kubectl, codex (go, ap, ai) | H I T | B | Windows `shell:true` | In | – |
| C13 | Panic/exception-safe terminal restore (controlled guard) | bubbletea, codex, omp, btop (go, ai, ap) | **H P I T** | B (controlled type) | — | In | tc (probe session only) |

## L1 — Capability detection (termicap is the fixed owner)

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C14 | Colour level (none/16/256/truecolor) with env cascade `NO_COLOR`, `FORCE_COLOR`, `CLICOLOR(_FORCE)`, `COLORTERM`, `TERM=dumb`, CI | termenv/colorprofile, anstyle-query, rich, chalk, console (go, rs, py) | **H P I T** | S (pure classifier over captured env) | Windows build number → truecolor | In | tc (`Color`, `Override`) |
| C15 | `--color` override wiring (`auto/always/never`) | colorchoice, cargo, uv (rs, ap) | **P** I | G | — | In | tc (`Override_Mode`) + cli (flag) |
| C16 | Unicode support level / ASCII glyph fallback decision | clack `isUnicodeSupported`, console emoji, cargo (py, rs, ap) | H **P** I | S | Windows legacy code pages | In | tc (`Unicode`) |
| C17 | Terminal identity (program, multiplexer, version via XTVERSION) | omp, codex `terminal_program_status`, tcell classes (ai, go) | **H** T | S + B | tmux/screen passthrough | In | tc (`Terminal_Id`, `XTVERSION`) |
| C18 | Active probes: DA1 sentinel, DECRQM (2026, 2027, 1004, 2004), kitty `?u`, OSC 10/11 colours | bubbletea, crossterm, omp, opentui, textual (go, rs, ai, py) | **H** T | parsers G; session B | probes must not run in background jobs | In | tc (`DA1`, `DECRPM`, `Color.Bg_Query`, `Keyboard`, `Mouse`) — **blocking session only** |
| C19 | Asynchronous probing inside a running event loop (replies decoded by the input parser) | bubbletea queries-as-commands, opentui ordered replies (go, py) | **H** T | G (reply matching state machine) | — | In | – (gap: F7) |
| C20 | Light/dark background classification | lipgloss `LightDark`, codex, opencode (go, ai) | **H** T | G | `COLORFGBG` fallback | In | tc (Gold classifier) + st (cache) |
| C21 | Hyperlink (OSC 8), clipboard (OSC 52), graphics (sixel/kitty) support classification | anstyle-hyperlink, codex, x/ansi (rs, ai, go) | H T | S | tmux forwarding | In | tc (`Hyperlinks`, `Clipboard`, `Graphics`) |
| C22 | Width-method agreement (wcwidth vs grapheme, mode 2027 / OSC 66 probe) | x/ansi `Method`, bubbletea 2027, opentui `WidthMethod` (go, py) | H T | G | terminals disagree on emoji width | In | – |
| C23 | Stream capability record injectable for tests (tty bits, colour, width known/guess/none, CI) | gh IOStreams, cargo Shell, docker streams (ap) | **H P I T** | G (record) | — | In | partial: tc record + at `Open` snapshot |
| C24 | Terminfo database parsing | ncurses, termwiz, x/input key table (rs, go) | T (legacy) | S | tcell v3 dropped terminfo as obsolete (go § 11) | In (termicap only) | tc (`Terminfo`) |

## L2 — Codecs

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C25 | SGR encoder (attributes, 16/256/RGB fg/bg, underline colour/style) | x/ansi, crossterm, anstyle, chalk (go, rs, py) | **H P I T** | G | — | In | st (`Prefix_For`/`Suffix_For`) |
| C26 | Cursor / erase / scroll / alt-screen / mode set-reset encoders | x/ansi, crossterm `Command` (go, rs) | **H** P I **T** | G | legacy console needs API calls instead | In | – |
| C27 | OSC encoders: 8 hyperlink, 52 clipboard, 9/777 notify, 0/2 title, 7 cwd, 9;4 progress, 133 prompt zones | x/ansi, anstyle-hyperlink/-progress, codex (go, rs, ai) | H P T | G | tmux DCS wrapping | In | st (OSC 8 only) |
| C28 | Graphics encoders (kitty, sixel, iTerm2) | x/ansi, omp, notcurses (go, ai, rs) | H T | S | — | In (late) | – |
| C29 | Input decoder: bytes → Key/Mouse/Paste/Focus/Resize/Reply events (CSI, SS3, kitty CSI-u, SGR mouse, UTF-8, lone ESC disambiguation by timeout) | crossterm `parse_event`, x/input, PTK Vt100Parser, ink, opentui (rs, go, py) | **H** P I **T** | **G** (state machine; "need more bytes" result) | Windows input records → same event type | In | – |
| C30 | Key model (key code, modifiers, press/repeat/release, text) | crossterm, x/input, textual (rs, go, py) | **H** P I **T** | G | — | In | – |
| C31 | Terminal-reply decoder (DA1, DECRPM, OSC 10/11, XTVERSION, kitty flags, CPR) | x/input, crossterm, termicap parsers (go, rs) | **H** T | G | — | In | tc pure parsers (`OSC.Parsing`, `DA1`, `DECRPM`) |
| C32 | VT/ANSI stream parser (Paul Williams state machine, transition table) | x/ansi/parser, anstyle-parse, vte (go, rs) | **H** P I T | **G** | — | In | st (`Strip_Ansi`, tolerant) |
| C33 | ANSI → styled spans (ingest child/tool output) | rich `ansi.py`, ansi-to-tui (codex), anstream (py, ai, rs) | **H** P I T | G | — | In | – |
| C34 | Terminal emulator screen model for child output (vt100) | x/vt, codex vt100, gemini xterm-headless (go, ai) | **H** I T | S | — | In (late) | – |
| C35 | Untrusted-text sanitiser (strip control sequences, keep printable) | gh `untrusted.go`, k9s (ap) | **H** I | G | — | In | partial: st `Strip_Ansi` |

## L3 — Text core

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C36 | Code-point display width (UAX #11, Unicode version selectable) | x/ansi, unicode-width, rich `cells.py`, termicap (all) | **H P I T** | **G** (tables + binary search) | ambiguous-width context | In | **3 copies**: uw, tc `Cell_Width` (Gold), as `String_Types.Width` |
| C37 | Grapheme cluster segmentation (UAX #29, ZWJ, VS16) | uniseg/uax29, unicode-segmentation, opentui (go, rs, py) | **H P I T** | S→G | — | In | uw (not SPARK) |
| C38 | String width (cluster-aware, ANSI-free) | all | **H P I T** | G | — | In | st `Visible_Width`, at `Display_Width` (code-point approx) |
| C39 | Greedy word wrap with indent, long-word policy, tab expansion | x/ansi Wrap, textwrap, rich, ratatui reflow (go, rs, py) | **H P I** T | G | — | In | rf `Wrap`/`Fill` (ANSI-in-string), cli `Word_Wrap` (dup) |
| C40 | UAX #14 line breaking | codex unicode-linebreak (ai) | H | S | CJK | In (late) | – |
| C41 | Truncate to columns with (styled) ellipsis, cluster-safe; middle truncation | x/ansi Truncate, cargo, cli-truncate (go, ap) | **H P I T** | G | — | In | rf `Truncate` |
| C42 | Slice by column range (cut), pad/align to width | x/ansi Cut, rich Segment ops, pi `sliceByColumn` (go, py, ai) | **H** I **T** | G | — | In | – |
| C43 | Indent / dedent | textwrap, rich (rs, py) | P I | G | — | In | rf |
| C44 | Bidi handling | codex unicode-bidi (ai) | N | S | — | Out (note) | – |

## L4 — Style model

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C45 | Style value (fg, bg, attributes, underline colour, link) — immutable, mergeable | lipgloss v2, anstyle, ratatui `Style`, rich (go, rs, py) | **H P I T** | **G** | — | In | st `Style_Type` (no SPARK) |
| C46 | Colour value model (ANSI16 / 256 / RGB / default) + downsampling | anstyle-lossy, colorprofile, termicap (rs, go) | **H P I T** | G | — | In | tc `Downsampling` (Gold) |
| C47 | Adaptive colour (light/dark pair) resolved from an explicit background value | lipgloss `LightDark`, st (go) | H T | G (if mode is a parameter) | — | In | st (resolved through a hidden global cache) |
| C48 | Themes: semantic tokens → styles, loadable from data | glamour styles, k9s skins, btop, opencode themes (go, ap, ai) | **H** I **T** | S | — | In (model) / Hook (file format) | – |
| C49 | Colour maths (blend, lighten, gradients, OKLab) | lipgloss `blending.go`, omp oklab (go, ai) | H T | S (float/fixed) | — | In (late) | – |
| C50 | Capability-aware write boundary ("AutoStream": pass / downgrade / strip at emit) | anstream, lipgloss v2 writers, colorprofile (rs, go) | **H P I T** | G core + B writer | legacy console conversion | In | at `Emit` (partial) |

## L5 — Document IR and static composition

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C51 | Styled span/line/text IR (text + style runs, no ANSI in text) | rich Segment, ratatui Span/Line/Text, textual Strip (py, rs) | **H P I T** | **G/S** | — | In | at `Terminal_Buffer` (spans) — incompatible with rf/st string model |
| C52 | Renderable protocol: measure (min/max) then render at width | rich `__rich_measure__`, layout review (py) | H P **I** T | S | — | In | – |
| C53 | Boxes: padding, margin, borders (styles + ASCII fallback), alignment | lipgloss, rich Panel, spectre (go, py, rs) | H P I | G | — | In | – (`aclida_layout` empty) |
| C54 | Join horizontal/vertical, place in area | lipgloss join/place (go) | H I T | G | — | In | – |
| C55 | Static table: column width solver (ratio distribute/reduce, min/max), wrap/truncate cells, tty vs plain | rich `table.py` + `_ratio.py`, lipgloss table, gh/kubectl printers (py, go, ap) | H P **I** | G (integer solver) | — | In | – |
| C56 | Definition list / two-column help layout | cli help (Aclida), clap (frameworks) | P **I** | G | — | In | cli private (`Help.List_Layout`) |
| C57 | Tree printer | lipgloss tree, rich tree (go, py) | P I | G | — | In | – |
| C58 | Columns / grid flow | rich columns (py) | I | G | — | In | – |
| C59 | Rule / separator, status-verb line (right-aligned verb) | rich rule, cargo status (py, ap) | **P** I | G | — | In | – |
| C60 | Export: plain text / HTML / SVG capture for goldens | rich Capture/export (py) | P I | S | — | In (text) / Out (HTML/SVG) | at Capture sink |

## L6 — Screen rendering

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C61 | Cell buffer (grapheme + width + style per cell, continuation cells) | ratatui Buffer, x/cellbuf, tcell, opentui (rs, go, py) | **H** I **T** | **G** (bounded array) | — | In | – |
| C62 | Buffer diff → minimal update ops (cursor-move optimisation, skip wide-char tails) | ratatui `diff.rs`, PTK `_output_screen_diff`, x/cellbuf screen (rs, py, go) | **H** I **T** | **G** | — | In | – |
| C63 | Line-oriented differ (frame of lines, erase-N / rewrite changed lines) | pi/omp, ink log-update, inquire frame renderer, clack `diffLines` (ai, py, rs) | **H P** I T | G | wrapped-line height errors | In | – |
| C64 | Inline viewport: reserved bottom region, insert-before / commit to scrollback | ratatui `Viewport::Inline` + `insert_before`, codex, ink `<Static>`, bubbletea Println (rs, ai, py, go) | **H** P T | G (bookkeeping) | terminals that scroll unexpectedly (reedline painter) | In | – |
| C65 | Live region with logs above (clear → print → redraw), zombie lines | indicatif MultiProgress, rich Live + RenderHook, cargo (rs, py, ap) | **H P** I | G | — | In | – |
| C66 | Full-screen (alt-screen) viewport, resize reflow | all TUI libs | H I **T** | G | Windows alt-buffer quirks (omp) | In | – |
| C67 | Synchronized output (DEC 2026) wrapping, with probe-based enable | bubbletea, crossterm, ink, opentui, textual (go, rs, py) | H **T** | G | not in tmux < 3.4 | In | – |
| C68 | Frame scheduler: fps cap, idle parking, keystroke fast path, coalescing | codex 120 fps, pi 16 ms, omp configurable, bubbletea ticker (ai, go) | **H** I **T** | G (pure decision) + B (timer) | — | In | – |
| C69 | Declarative terminal modes per frame, diffed (mouse, paste, focus, cursor, kitty flags, title) | bubbletea v2 `View` + `cursed_renderer` (go) | **H** **T** | **G** | separate kitty stacks main/alt | In | – |
| C70 | Write path: single buffered write per frame, chunking, error/EPIPE handling | btop, omp 1 MiB chunks, rich 32 KiB Windows chunks (ap, ai, py) | **H P I T** | B | Windows console write size bug | In | at `Platform.Write_All` |
| C71 | Hit-testing / layers (z-order compositor) for mouse | lipgloss Canvas/Layer, textual compositor (go, py) | H T | G | — | In (late) | – |
| C72 | Headless / test backend (in-memory screen, golden snapshot) | ratatui TestBackend, tcell Simulation, teatest, indicatif in_memory, x/vttest (rs, go) | **H P I T** | G | — | In | at Capture (text only) |
| C73 | Legacy Windows console renderer (API calls instead of VT) | rich `_windows_renderer`, crossterm `execute_winapi`, anstyle-wincon (py, rs) | P I | B | pre-Win10 | **Out** (recommend: VT-only, Win10+) | – |

## L7 — Runtime

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C74 | Terminal session guard (enter/leave modes as one controlled object; nested suspend) | reedline terminal_extensions, bubbletea, codex (rs, go, ai) | **H** I **T** | B (controlled) + G (mode set) | — | In | – |
| C75 | Event queue: single owner of app state; producers post messages from any task | bubbletea eventLoop, tview QueueUpdate, k9s, textual message pump (go, ap, py) | **H** I **T** | S (Jorvik protected queue) | — | In | – |
| C76 | Timers / ticks (spinner, cursor blink, animation, watch refresh) | bubbletea Cmd tick, indicatif ticker (go, rs) | **H** P I **T** | S | — | In | – |
| C77 | Effect model: async command → message (no leaked tasks; cancellable) | bubbletea Cmd (leaks goroutines), nucleo injector/notify (go, rs) | **H** **T** | S | Ada tasks cannot leak: pool needed | In | – |
| C78 | MVU program (Init/Update/View) on top of queue + renderer | bubbletea, ink (React), textual (go, py) | H **T** | G (Update pure) | — | In | – |
| C79 | Retained widget tree with focus chain | tview, Terminal.Gui, textual, urwid (go, rs, py) | T | S | — | In (via MVU composition; see proposed-split) | – |
| C80 | Caller-driven mode (no runtime task): draw on demand, rate-limited | indicatif, clack, dialoguer (rs, py) | **P** I | G | — | In | – |
| C81 | Log-while-editing / external printer (print above prompt from another task) | reedline ExternalPrinter, PTK `patch_stdout` (rs, py) | **H** P | S | — | In | – |

## L8 — Interaction components

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C82 | Text buffer model: lines, grapheme cursor, selection, undo/redo edit records, kill-ring | reedline core_editor, PTK Document/Buffer, tui-textarea, opentui edit-buffer (rs, py) | **H** I T | **G/S** | — | In | – |
| C83 | Single-line editor (readline): emacs keys, history, completion menu, hints, validation | reedline, linenoise, jline3, PTK (rs, py) | **H** P I T | S | — | In | – |
| C84 | Multi-line editor widget (soft wrap, scroll, large-paste tokens, vim mode) | codex composer, pi editor, bubbles textarea, reedline vi (ai, go, rs) | **H** T | S | IME cursor placement | In | – |
| C85 | Line-editor extension hooks: Completer, Hinter, Highlighter, Validator, History store | reedline traits, PTK (rs, py) | **H** P I | H | — | Hook | – |
| C86 | History persistence (file) | reedline, PTK (rs, py) | H I | B | — | In (file) / Hook (SQLite) | – |
| C87 | Prompt state machines: confirm, text, password (masked), select, multi-select, number, path | clack core, inquire `Prompt` trait, huh fields, dialoguer (py, rs, go) | H **P** **I** | **G** (reducer `(State, Key) → State`) | — | In | – |
| C88 | Prompt outcomes as a result type: Answer / Cancelled / Interrupted / Not_A_TTY | inquire `error.rs`, clack `CANCEL_SYMBOL` (rs, py) | H P **I** | G | — | In | – |
| C89 | Prompt themes (render separate from state) + accessible plain variant | dialoguer Theme, huh accessible, gh accessiblePrompter (rs, go, ap) | H P **I** | S | screen readers | In | – |
| C90 | Forms / wizard (groups of fields, validation, conditional) | huh, Inquirer, opencode forms (go, py, ai) | H I | S | — | In | – |
| C91 | Progress model: position/length, rate & ETA estimator, multi-task | indicatif state, rich Progress (rs, py) | H **P** I | S (fixed-point) | — | In | – |
| C92 | Progress/spinner rendering with templates, frames, ASCII fallback, non-TTY fallback lines | indicatif style, clack spinner, ora, listr2 renderers (rs, py) | H **P** I | G | — | In | – |
| C93 | Fuzzy matcher: fzf-compatible scoring, match positions, bounded scratch | nucleo-matcher, fzf algo (rs, ap) | **H** I **T** | **G** | — | In | cli `Damerau_Levenshtein` (different purpose) |
| C94 | Concurrent fuzzy engine (incremental results, snapshot) | nucleo engine (rs) | H T | S | — | In (late) | – |
| C95 | Keymap: action ↔ key bindings, chords, user override, help generation | bubbles key + help, fzf `--bind`, opentui keymap (go, ap, py) | **H** I **T** | G | — | In | – |
| C96 | Constraint layout solver (length / percentage / ratio / min / max / fill, flex spacing) | ratatui (Cassowary), lipgloss, Yoga in ink/opentui (rs, go, py) | H I **T** | **G** if deterministic integer solver; Cassowary = S | — | In | – |
| C97 | Widgets: list, table (selectable), scroll view/viewport, tabs, dialog/modal, text view, gauge, paginator, help bar, file picker | bubbles, ratatui-widgets, tview (go, rs) | **H** I **T** | G (render) / S (state) | — | In | – |
| C98 | Charts: sparkline, bar, braille canvas, meters | ratatui-widgets, btop, blessed-contrib (rs, ap, py) | T | S | braille glyph support | In (late) | – |
| C99 | Mouse routing (hit-test → widget), drag, wheel | lipgloss layers, tview, textual (go, py) | H I **T** | G | — | In | – |
| C100 | Animation easing (springs) | harmonica (go) | N | S (float) | — | Out (app-level) | – |

## L9 — Rich text

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C101 | Markdown (CommonMark subset) → styled lines; headings, lists, code fences, quotes, links, tables | glamour, rich markdown, pi, gemini (go, py, ai) | **H** I | S | — | In | dg (Markdown *output* for docs, other direction) |
| C102 | Streaming / incremental markdown (commit finished blocks, hold back open tables/fences) | codex `markdown_stream`, `table_holdback` (ai) | **H** | S | — | In | – |
| C103 | Syntax highlighter hook: token stream → theme styles | rich SyntaxTheme, reedline Highlighter, glamour→chroma (py, rs, go) | **H** I | H | — | **Hook** (engine Out) | – |
| C104 | Diff view (unified / side-by-side, intra-line highlight) | codex `diff_render`, omp, opencode (ai) | **H** T | S | — | In (render); diff algorithm In (Myers, small) | – |
| C105 | Logger formatter (levels, key/values, styled vs JSON/logfmt) | charm log, rich logging (go, py) | H **P** I T | S | — | In (formatter) | – |
| C106 | Error/diagnostic snippet rendering (source span, carets) | cargo diagnostics, Aclida diagnostics (ap) | **P** I | G | — | In | cli `Diagnostics.Rendering` (parser-specific) |

## LP — Application plumbing

| ID | Capability | Reference providers (Src) | Arch | SPARK | Platform concerns | Class | Today |
|---|---|---|---|---|---|---|---|
| C107 | CLI parsing, sub-commands, help, completion scripts, exit codes | clap, cobra (frameworks), typer (py) | **H P I T** | S | — | In | **cli** |
| C108 | Help/error *model* separable from rendering (renderer adapter optional) | typer `rich_utils` seam (py) | P I | G | — | In | cli renders directly via st/at (F5) |
| C109 | Config/data/cache/state dirs (XDG, `%APPDATA%`, `~/Library`) | omp dirs, lazygit, k9s (ai, ap) | **H P I T** | B | per-OS conventions | In | – |
| C110 | Layered config lookup (env > file > defaults) — schema app-level | k9s, gh (ap) | H P I T | S | — | In (lookup) / Out (formats) | cli `Environment` (env only) |
| C111 | Log sinks (stderr, rotating file) + verbosity levels | codex tracing-appender, cargo (ai, ap) | **H P** I T | B | — | In | – |
| C112 | Structured output writer seam (JSON-lines/ndjson event writer, `--format` selector) | codex exec `--json`, pnpm, kubectl `-o` (ai, ap) | **H P I** | H | — | **Hook** (encoders Out) | cli IR JSON dump (own) |
| C113 | i18n message catalogue + translate-at-render | lazygit (ap); Aclida cli i18n | N | S | gettext `.po` | In | cli `I18n` (parser-bound) |
| C114 | Human formatting: bytes, durations, rates, relative time, counts | indicatif format, uv, docker (rs, ap) | H **P** I | G | — | In | – |
| C115 | Env-var access with lossless decoding | anystrings `String_Types.Environment` | all | B | Windows UTF-16 env | In | as |
| C116 | Desktop notification fallback (D-Bus, OS toast) | omp `desktop-notify` (ai) | N | B | — | Out | – |
| C117 | Network/HTTP/SSH, JSON/YAML/TOML codecs, syntax-highlight engines | (brief) | — | — | — | **Out** | – |

## Summary statistics

| Layer | Rows | In | Hook | Out | In rows with some provider today | In rows with no provider |
|---|---:|---:|---:|---:|---:|---:|
| L0 | 13 | 13 | 0 | 0 | 8 | 5 |
| L1 | 11 | 11 | 0 | 0 | 10 | 1 |
| L2 | 11 | 11 | 0 | 0 | 5 | 6 |
| L3 | 9 | 8 | 0 | 1 | 6 | 2 |
| L4 | 6 | 6 | 0 | 0 | 4 | 2 |
| L5 | 10 | 10 | 0 | 0 | 4 | 6 |
| L6 | 13 | 12 | 0 | 1 | 2 | 10 |
| L7 | 8 | 8 | 0 | 0 | 0 | 8 |
| L8 | 19 | 17 | 1 | 1 | 0 | 17 |
| L9 | 6 | 5 | 1 | 0 | 1 | 4 |
| LP | 11 | 8 | 1 | 2 | 5 | 3 |
| **Total** | **117** | **109** | **3** | **5** | **45** | **64** |

"Some provider" includes misplaced or wrong-model providers (e.g. wrap in `cli`, ANSI-in-string reflow); see
`current-split-assessment.md` § 3. Counts computed from the tables above.

SPARK posture of the 109 "In" rows (first letter of the SPARK column): **G** 57 (pure, bounded), **S** 32,
**B** 19 (I/O boundary), 1 mixed (C18: parsers G, probe session B). About half of the suite can target Gold; the
boundary is concentrated in L0, the session guard, the write path and the plumbing bodies.
