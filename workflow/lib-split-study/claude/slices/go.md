# Slice `go` — Go TUI stack (charm suite, tcell/tview, lipgloss)

Reader: Claude track, slice `go`. Read-only study; evidence = clones under `existing/`.

**Citation convention.** `G/` = `existing/tui-frameworks/go/`, `L/` = `existing/layout-frameworks/lipgloss/`.
Every `G/…:N` / `L/…:N` is a repo-relative file:line I read. `[memory]` = not verifiable in the clones.
**Not in the clones:** `charmbracelet/ultraviolet` (`uv`) and `colorprofile` — both are imported everywhere
(`G/bubbletea/go.mod:8-9`) but absent from the corpus. Facts about them come only from how the clones *use* them (flagged `[inferred]`).

**Repos covered:** bubbletea, bubbles, huh, glamour, gum, log, x (all 24 sub-modules), harmonica, termenv, tcell, tview, lipgloss. None skipped.

---

## 0. Orientation: the charm module graph

All versions below are from the `go.mod` of each clone (v2 generation, vanity path `charm.land/*`).

```mermaid
graph TD
  gum --> huh
  gum --> bubbles
  gum --> glamour
  gum --> log
  gum --> bubbletea
  huh --> bubbles
  huh --> bubbletea
  bubbles --> bubbletea
  bubbles --> lipgloss
  bubbles --> harmonica
  huh --> lipgloss
  glamour --> lipgloss
  log --> lipgloss
  bubbletea --> uv[ultraviolet - cell screen, renderer, input reader]
  bubbletea --> cp[colorprofile]
  bubbletea --> xterm[x/term + x/termios + x/windows]
  bubbletea --> xansi[x/ansi]
  lipgloss --> uv
  lipgloss --> cp
  lipgloss --> xansi
  lipgloss --> xterm
  uv --> xansi
  xansi --> dw[clipperhouse/displaywidth + uax29]
```

Evidence: `G/bubbletea/go.mod:6-25`, `G/bubbles/go.mod:5-30`, `G/huh/go.mod:5-32`, `G/glamour/go.mod:5-32`,
`G/gum/go.mod:5-44`, `G/log/go.mod:5-26`, `L/go.mod:9-25`. Shape: **strict layering, one-way, no cycles**;
`lipgloss` (styling/layout) sits *below* `bubbletea` in no direction — they are siblings both on `x/ansi`+`uv`;
`bubbles` is the first module that needs both.

---

## 1. bubbletea (v2) — event runtime, MVU

### 1.1 Identity
- `G/bubbletea`, Go, module `charm.land/bubbletea/v2` (`go.mod:1`), go 1.26.
- Purpose: Elm-architecture TUI runtime (`README.md:20`: "high-performance cell-based renderer, built-in color downsampling").
- Layers: **event runtime**, rendering+diff (delegated to `uv`), input parsing (delegated), terminal setup, signal handling, sub-process hand-over.

### 1.2 Capability inventory
| Capability | Where |
|---|---|
| `Model{Init,Update,View}` MVU contract | `tea.go:53-67` |
| `Msg = uv.Event` (input events are the same type as app messages) | `tea.go:50` |
| Declarative `View` struct: content, AltScreen, MouseMode, ReportFocus, bracketed-paste, cursor, window title, progress bar, keyboard enhancements | `tea.go:84-296`; guide `UPGRADE_GUIDE_V2.md:39-60,286-333` |
| `Cmd func() Msg` (async effect = goroutine returning one message) | `tea.go:412`; run at `tea.go:750-790` |
| `Batch`/`Sequence` composition | `tea.go:959-1010` |
| Cell-buffer renderer ("cursed renderer") | `cursed_renderer.go:18-34`, `uv.TerminalRenderer`/`uv.ScreenBuffer` |
| Synchronized output (2026) + Unicode core (2027) probed at start | `tea.go:1039,1225-1231`; used `cursed_renderer.go:589-625` |
| Alt-screen / mouse (cell motion, all motion, SGR) / focus / bracketed paste toggles diffed per frame | `cursed_renderer.go:147-158,404-439` |
| Scrollback printing above the view (`Println/Printf` → `insertAbove`) | `renderer.go:68-103`, `cursed_renderer.go:817` |
| Sub-process hand-over (`Exec`/`ExecProcess`, release/restore terminal) | `exec.go:10-100`, `tea.go:1505-1565` |
| Suspend (SIGTSTP to process group, SIGCONT) | `tty_unix.go:39-44`, `tea.go:601-615`, `tty.go:15` |
| Terminal capability/colour queries as commands (XTVERSION, terminfo cap, OSC 10/11/12) | `xterm.go:21`, `termcap.go:31`, `color.go:14-32` |
| Colour profile detect + downsample | `tea.go:1196-1204` (`colorprofile.Detect`) |
| Clipboard OSC 52 | `clipboard.go` [file present; not read] |
| Panic recovery restoring terminal | `tea.go:1133-1141,1448-1500` |
| No-renderer / no-input modes (non-TTY, piping) | `nil_renderer.go:10-54`, `tea.go:1108-1126,1170` |
| `/dev/tty` fallback when stdin is piped | `tea.go:1112-1125`, `tty.go:295` |

### 1.3 API shape
Program = `tea.NewProgram(model, opts...).Run()` (`tea.go:632,1058`). User code: a struct implementing `Init/Update/View`,
`Update` pattern-matches `Msg` (KeyPressMsg, WindowSizeMsg, custom). **Retained model state, immediate-mode view string**: `View()`
returns a styled string in a `View` struct, re-rendered after every `Update` (`tea.go:62-65`). **MVU**, no widget tree. v2 moved all
terminal-feature toggles from options/commands into `View` fields — "declarative views" (`UPGRADE_GUIDE_V2.md:39-60`).

### 1.4 Architecture & concurrency
```mermaid
sequenceDiagram
  participant In as input goroutine (uv.TerminalReader)
  participant Sig as signal goroutines
  participant Cmd as Cmd goroutines (1 per Cmd)
  participant Loop as eventLoop (single owner of Model)
  participant R as renderer goroutine (ticker)
  In->>Loop: p.msgs <- Event
  Sig->>Loop: Quit/Interrupt/Resize msg
  Cmd->>Loop: p.Send(msg)
  Loop->>Loop: model.Update(msg)
  Loop->>R: render(model.View()) (stores frame) + wake
  R->>R: tick @ fps: flushFrame() diff+write
```
- **One goroutine owns the model** (`eventLoop`, `tea.go:793`). Everything else talks to it through channels: `p.msgs`, `p.errs`, `cmds chan Cmd` (`tea.go:1103`).
- Each `Cmd` runs in its own goroutine and is never joined: "Don't wait on these goroutines… not possible to cancel them so we'll have to leak the goroutine until Cmd returns" (`tea.go:765-770`). Pitfall for Ada (tasks cannot leak).
- Handlers (signals, resize, commands, input) are registered into `channelHandlers` (RWMutex, `tea.go:417-419`) and joined at shutdown; context + `sync.Once` for teardown (`tea.go:1095,1105`).
- **Renderer**: separate goroutine with a ticker at `fps`; it *parks* the ticker after ~½ s of idle frames and wakes via `rendererWake` (`tea.go:1592-1660`). `flushFrame` recovers renderer panics so terminal is still restored (`tea.go:1661-1678`).
- **Rendering strategy**: view string → `uv.NewStyledString` → draw into a `uv.ScreenBuffer` → `uv.TerminalRenderer` emits a diff (`cursed_renderer.go:325-331`, `[inferred]` from field types `:21-22`). Wrapped in mode-2026 when supported, otherwise cursor hide/show to limit flicker (`:589-612`). `Run` options `useHardTabs/useBackspace/mapNl` feed cursor-movement optimisation (`tea.go:1189-1190`, `termios_unix.go:11`).
- **Input**: `uv.NewCancelReader` + `uv.NewTerminalReader(reader, $TERM)` in a read loop goroutine (`tty.go:84-103`); events translated by `translateInputEvent` (`input.go:8`). A separate drain pass swallows query replies (waits for DA1 as sentinel) when handing terminal to a sub-process (`tty.go:178-235`).
- **Resize**: SIGWINCH goroutine on Unix (`signals_unix.go:15-17`); on Windows the stub is empty (`signals_windows.go:7-8`) and `checkResize` polls (`tty.go:272`). `[inferred]`.
- **Signals**: SIGINT/SIGTERM → `InterruptMsg`/`QuitMsg` into the loop; subscription kept alive until `Run` returns so a second signal cannot kill the process before terminal restore (`tea.go:695-733`). In raw mode ^C is a key, not a signal (`tea.go:686-692`).
- **Testing**: `x/exp/teatest` drives a model against a fake term (`G/x/exp/teatest/teatest.go:33-236`).

### 1.5 Package split
Single module; platform split by file suffix (`tty_unix.go`, `tty_windows.go`, `signals_*.go`, `termios_*.go`). **Everything terminal-generic was pushed out** of the module: parsing/rendering to `uv`, sequences to `x/ansi`, raw mode to `x/term`, colour to `colorprofile` (`go.mod:8-14`). Rationale (author-stated): v2 guide "the new renderer handles optimization automatically" (`UPGRADE_GUIDE_V2.md:298`), `Msg = uv.Event` unifies input type. Why split is `[inferred]`: let non-bubbletea programs (lipgloss, vt, wish servers) share the low layer.

### 1.6 Platform
- Windows: `tty_windows.go:13-64` own console input init; `OpenTTY` opens `CONIN$/CONOUT$` (`tea.go:1117-1119`); `suspendProcess` is a no-op (`tty_windows.go:64`); keyboard via Win32 input records parsed in `x/input` (`G/x/input/driver_windows.go:84-254`).
- Unix: termios via `x/term`; `/dev/tty` reopen; SIGWINCH/SIGTSTP/SIGCONT as above.
- Capability: **no terminfo for output** — env heuristics (`shouldQuerySynchronizedOutput(environ)`, `tea.go:1039`) + DECRQM queries 2026/2027 (`tea.go:1229`) + DA1 sentinel (`tty.go:221`); optional XTVERSION/termcap/OSC queries as commands.
- Kitty keyboard: `KeyboardEnhancements` in `View` (`tea.go:255`), reset on screen switch because main/alt have separate registries (`cursed_renderer.go:75-85,597-600`).
- Mouse: modes 1002/1003 + SGR 1006 (`cursed_renderer.go:153-158`). Bracketed paste, focus: on by default / `ReportFocus` field.

### 1.7 Unicode width
Not in bubbletea: `Method` (WcWidth vs GraphemeWidth) lives in `x/ansi`; mode 2027 is requested to let the terminal agree (`tea.go:1229`, `cursed_renderer.go:112`).

### 1.8 Ideas to copy (Ada)
1. **`View` as a value** that declares terminal modes; runtime diffs mode set between frames (`cursed_renderer.go:404-439`) — a pure function `Modes_Delta(Old, New) → byte sequence` is a perfect SPARK unit.
2. **Single owner of state + message queue**: map to one Ada task + protected queue (Jorvik).
3. **Park the render ticker when idle** (`tea.go:1592-1660`) — a timed entry with idle counter.
4. **Release/restore terminal for sub-process** as explicit state machine (`tea.go:1505-1565`).
5. **No-op renderer / no-input program** to make the same model run in CI (`nil_renderer.go`).
6. Sentinel via DA1 to drain unanswered queries (`tty.go:178-235`).

### 1.9 Pitfalls
- v1→v2 broke almost every API (imperative commands → `View` fields; ~40 rows removed in `UPGRADE_GUIDE_V2.md:286-333`).
- Leaked Cmd goroutines, `p.Send` blocks before start (`tea.go:1305`), many shutdown-ordering fixes visible in names (`quit_lifecycle_test.go`, `shutdown_input_test.go`, `tty_drain_test.go`).
- Comment admits a workaround that "breaks many things" for non-TTY (`tea.go:1182-1188`, `mapNl`).
- `Msg` is `any`-like (`uv.Event`): no exhaustiveness checking.

---

## 2. charmbracelet/x — the low-level monorepo (key evidence)

`G/x` is a **multi-module repo**: every sub-directory has its own `go.mod` (module list below), `README.md:1` + `Taskfile.yaml`. Versions are independent (e.g. `x/term v0.2.2`, `x/ansi v0.11.9`, `x/termios v0.1.1`, `x/windows v0.2.2` in `G/bubbletea/go.mod`). Only `go` toolchain directive differs per module (1.24–1.26) — modules evolve separately.

| Module | LOC (top-level .go) | Layer | Purpose & evidence | Depends on |
|---|---:|---|---|---|
| `ansi` | 12.2k (+ subpkgs) | sequences + parser + measure | ECMA-48 sequences, 7-bit C1, BEL-terminated OSC (`ansi/doc.go:1-6`); DEC state machine as byte table (`ansi/parser/transition_table.go:3-14`, `DecodeSequence` `ansi/parser_decode.go:70`); `Truncate/Cut/Wrap/Hardwrap/Strip/StringWidth` (`truncate.go:15-62`, `wrap.go:21,276`, `width.go:11,66`); modes incl. 2004/2026/2027/1004/1006 (`mode.go:501-633`); OSC 8 (`hyperlink.go:13`), OSC 52 (`clipboard.go:20`), OSC 9 notify (`notification.go:16`), OSC 7 cwd (`cwd.go:18`), title (`title.go:30`), progress (`progress.go`), kitty/sixel/iTerm2 graphics (`graphics.go:24,52`, subdirs `kitty/ sixel/ iterm2/`), XTVERSION/DA/OSC 11 requests (`ctrl.go:21`, `background.go:147`), SGR `Style` builder (`style.go:18`) | `displaywidth`, `runewidth` |
| `input` | 6.0k | input parsing | byte stream → events: CSI/SS3/OSC/DCS/APC/UTF-8/control (`input/parse.go:120-960`), Key/Mouse/Paste/Focus/DA1/termcap/kitty events (`key.go:307`, `mouse.go:46-176`, `paste.go`, `focus.go`, `da1.go`, `kitty.go:14-33`), terminfo key table (`terminfo.go:9-57`), Win32 input-record state machine (`driver.go:22`, `driver_windows.go:84-254`), cancellable reader (`cancelreader_*.go`) | `ansi`, `windows` |
| `cellbuf` | 5.1k | cell buffer + diff screen | `Buffer` of `Line []*Cell` with insert/delete line/cell, fill, resize (`buffer.go:189-448`); `Screen` with relative cursor-move optimiser using tabs/backspace (`screen.go:24-258`), hash-map line matching for hard scroll (`hashmap.go`, `hardscroll.go`), pen/style/link (`pen.go`, `style.go`, `link.go`), wrap/tabstops | `ansi` |
| `vt` | 6.3k | terminal emulator | full VT emulator: parser handlers CSI/OSC/DCS/ESC (`csi*.go`, `osc.go`, `dcs.go`, `esc.go`), `Emulator` with `Write/Read/SendKeys/Paste/Resize/Scrollback` (`emulator.go:19-500`), damage tracking `Touched()` (`:127`, `damage.go`), `SafeEmulator` mutex wrapper (`safe_emulator.go:11-33`). Uses `uv.Cell/Screen` types (`emulator.go:127-175`) | `ansi`, `uv` |
| `term` | 0.5k | raw mode / size / isatty | `IsTerminal, MakeRaw, GetState/SetState/Restore, GetSize, ReadPassword` (`term/term.go:11-49`), per-OS impl (`term_unix.go:14-79`, `term_windows.go:16-63`, plan9 stub) | `termios`/`x/sys` |
| `termios` | 0.5k | Unix termios syscalls | `GetTermios/SetTermios/Get|SetWinsize` (`termios/termios.go:15-30`), bsd/darwin/linux/solaris files | `x/sys` |
| `windows` | 0.5k | Win32 types & syscalls | generated syscall wrappers (`windows/zsyscall_windows.go`, `types.go`) for console input records | `x/sys` |
| `conpty` | 0.6k | Windows ConPTY | pseudoconsole session (`conpty/doc.go:1-4`), `exec_windows.go` | `windows` |
| `xpty` | 0.5k | PTY abstraction | one `Pty` interface over Unix PTY and ConPTY (`xpty/xpty.go:1-4,69`); `WaitProcess` (`:84`) | `conpty` |
| `colors` | 37 | palette | tiny colour constants (`colors/colors.go`) | — |
| `wcwidth` | 22 | width | thin shim (`wcwidth/wcwidth.go`) — superseded by `ansi.StringWidth` `[inferred]` | `runewidth` |
| `editor` | 287 | $EDITOR launch | open file in external editor, returns `tea.ExecCommand`-compatible cmd (`editor/editor.go:1-10`) | — |
| `pony` | 8.0k | declarative layout (experimental) | XML-like markup + Go templates → `uv` cells; flex, box, scrollview, button (`pony/doc.go:1-25`); **self-described "primarily AI-generated… EXPERIMENTAL"** | `uv`, bubbletea |
| `mosaic` | 0.5k | image→unicode | half-block image renderer (`mosaic/mosaic.go:1`) | stdlib |
| `nerdfont` | 0.7k | glyph capability | detect Nerd Font via env + installed fonts, fallback glyph (`nerdfont/nerdfont.go:1-10`) | — |
| `vcr` | 0.2k | test util | HTTP record/replay (`vcr/doc.go:1-3`) — out of scope | go-vcr |
| `vttest` | 0.6k | test util | terminal snapshot testing on top of `vt` (`vttest/vttest.go`) | `vt` |
| `sshkey`, `etag`, `json`, `errors`, `gitignore`, `powernap` | small | **non-terminal** | grab-bag: SSH keys, etag, JSON, error join (`errors/join.go`), gitignore matcher, LSP client (`powernap`) | — |
| `exp/{golden,teatest,toner,charmtone,higherorder,open,strings,slice,ordered,maps}` | 0.1–0.6k each | experimental helpers | golden-file test (`exp/golden`), bubbletea harness (`exp/teatest/teatest.go:120-236`), colour palette (`exp/charmtone`), generics helpers | varies |

### 2.1 What this says about charm's split
- **Granularity = ~1 module per OS/concern**, even for 22-LOC packages (`wcwidth`, `colors`): the cost of a module is a `go.mod`; Go module graph + MVS makes tiny modules cheap. (Inference; no author statement found in `README.md`.)
- **Platform syscalls are isolated in 4 dedicated modules** (`termios`, `windows`, `conpty`, `xpty`) so the pure modules (`ansi`, `input`'s parser) don't pull `x/sys`... except `input` which does depend on `windows` for the Win32 record type (`input/driver_windows.go`).
- **Evolution evidence**: `cellbuf` (go 1.25.0) and `input` (go 1.25.0) still exist, but `bubbletea`, `lipgloss`, and `vt` depend on **`ultraviolet`** for screen buffer/renderer/reader (`G/bubbletea/go.mod:9`, `tea.go:50`, `cursed_renderer.go:21-22`, `G/x/vt/emulator.go:127`). `[inferred]` `uv` is the successor that absorbed `cellbuf` + `input` + a diff renderer; the x copies are legacy/prototype. `[memory]` the charm blog describes uv as "the engine under Bubble Tea v2".
- **Parser as data**: DEC transition table is a 4096-byte array indexed `state<<8|byte` (`transition_table.go:3-14`) — directly portable to an Ada constant array and provable (bounds, total function).
- **Everything separately testable**: `vt`+`vttest` (emulator as test oracle), `exp/golden`, `teatest`.

---

## 3. lipgloss (v2) — styling + layout

### 3.1 Identity
`L` (`existing/layout-frameworks/lipgloss`), module `charm.land/lipgloss/v2` (`go.mod:1`). Layers: styling+colour, text measure/wrap, layout (join/place), compositing, plus sub-packages `table`, `list`, `tree`, `compat`.

### 3.2 Capability inventory
| Capability | Where |
|---|---|
| `Style` as plain **value type** (props bitmask) with `Render(...)` | `style.go:94,137-142,268` |
| Colours: `Color(string)` hex/ANSI, `RGBColor`, `ANSIColor`, `NoColor` | `color.go:52-161` |
| Adaptive: `LightDark(isDark)`, `Complete(profile)` helpers (no global state) | `color.go:174-265` |
| Colour ops: Alpha, Darken, Lighten, Complementary; gradients (`blending.go`) | `color.go:292-345` |
| Background-colour detection by OSC 11 query | `query.go:20-70`, `terminal.go:25-63` |
| Borders (`borders.go`), padding/margin/align (`align.go`), `Width/Height/Size` | `size.go:15-36` |
| `JoinHorizontal/JoinVertical(pos,…)`, `Place*` with fractional `Position` | `join.go:28,116`, `position.go:19-90` |
| Wrapping & truncation delegated to `ansi.Wrap`; style-preserving wrap via `ansi.Parser` handler | `wrap.go:14-71` |
| `Canvas` (cell grid) + `Layer`/`Compositor` with x/y/z and **hit-testing** | `canvas.go:17-86`, `layer.go:13-323` (`Hit` `:289`) |
| Output writers that downsample colour per profile (`Println/Fprint…`) | `writer.go:26-152` |
| Table (auto-resize), List, Tree sub-packages | `table/table.go:312-379`, `table/resizing.go`, `list/`, `tree/` |
| Windows VT enable | `ansi_windows.go:13-30` |

### 3.2b API shape
Fluent builder: `NewStyle().Foreground(..).Padding(..).Border(..).Render(s)` → returns a styled *string*; layout combinators work on strings (`JoinHorizontal(pos, a, b)`). **Immediate mode, string-in/string-out**, plus a v2 canvas/layer path that draws into `uv.Screen` (`canvas.go:81`, `layer.go:153`).

### 3.3 Architecture
- v1 had a `Renderer` object per style + global default; **v2 removed it entirely**: "Style is a plain value type. There is no renderer. Color downsampling is handled at the output layer" (`UPGRADE_GUIDE_V2.md` "Renderer Removal"). Detection moved to `colorprofile.Detect` + writers.
- `compat` package keeps v1-style global adaptive colours for migration (`compat/doc.go`, Quick Start in guide).
- Concurrency: none (pure functions); only `BackgroundColor(in,out)` does I/O (`query.go:34`).

### 3.5 Split
One module + four packages; deps: `x/ansi`, `uv`, `colorprofile`, `x/term`, `displaywidth`, `uniseg` (`go.mod:9-16`). `table`, `list`, `tree` are *sub-packages of lipgloss* (not separate modules), while `bubbles/list|table|tree` are components (see §4) — **two layers of "table"**: static render (lipgloss) vs interactive (bubbles).

### 3.8 Ideas
- **Style = value + pure Render** ⇒ ideal SPARK target (no hidden state); colour profile applied at output boundary, not inside style.
- `LightDark`/`Complete` as plain functions of an explicit input (profile, is_dark) — avoids global state.
- Fractional `Position` for alignment; hit-testing compositor for mouse.

### 3.9 Pitfalls
- v1's global renderer & adaptive colour implicit I/O were the main pain, hence v2 breaking change (guide ToC §4-§6).
- String-typed layout loses structure: re-measures ANSI strings repeatedly (`size.go`, `wrap.go`) — cost the cell canvas was introduced to avoid `[inferred]`.

---

## 4. bubbles — widget components for bubbletea

- `G/bubbles`, `charm.land/bubbles/v2` (`go.mod:1`). Layer: widgets (MVU sub-models).
- Components + LOC (non-test): textarea 6.3k, list 2.0k, viewport 1.9k, table 1.6k, textinput 1.5k, filepicker 0.7k, timer 0.6k, progress 0.6k, paginator 0.4k, help 0.4k, stopwatch 0.3k, cursor 0.3k, spinner 0.3k, key 0.2k, `tree/` (counts via `ls`/`wc` this session).
- **API shape**: each is `Model` + `Update(msg) (Model, Cmd)` + `View() string` (`spinner/spinner.go:131,160`, `textinput/textinput.go:572,676`) — *composable by embedding*: parent forwards messages. Timers/blink/spinner ticks are `Cmd`s (sleep goroutines).
- `key.Binding` keymap abstraction (`key/`) drives help (`help/`).
- Text measure: `rivo/uniseg` + `go-runewidth` directly (`textarea/textarea.go:24`, `go.mod:14-15`) — not via `x/ansi` ⇒ **width logic duplicated** across modules.
- textarea has memoization cache (`internal/memoization`, `textarea.go:281`) and `internal/runeutil` sanitiser (`:17`).
- Fuzzy: `sahilm/fuzzy` for list filtering (`go.mod:16`).
- Animation: `harmonica` springs (`go.mod:10`; §9).
- Idea: **widgets are plain state machines** (state + msg → state + effect list) — pure core, trivially provable; I/O only in `Cmd`s.
- Pitfall: `textarea` is 6k LOC single package (soft-wrap, cursor, history) — a line-editor core deserves its own crate.

## 5. huh — forms / prompts

- `G/huh`, `charm.land/huh/v2`. Layer: line-mode/form prompts on top of bubbles+bubbletea; **fields are bubbles models**.
- Types: `Form`, `Group`, `Field` interface (`form.go:67,143`; `group.go:19`); fields Input/Text/Select/MultiSelect/Confirm/Note/FilePicker (`field_*.go`, constructors e.g. `field_select.go:66` generic `Select[T comparable]`); `validate.go`, `theme.go`, `keymap.go`, dynamic fields via `eval.go`/`accessor.go`; `spinner/` sub-package.
- **Accessible mode** (screen-reader friendly, no TUI) flag in Form (`form.go:81-82`); timeout unsupported there (`form.go:60`).
- Runs inside `tea.Program`; also depends on `x/xpty` (tests/PTY) (`go.mod:14`).
- Copy: **one model, two renderers** (rich TUI vs plain accessible line-mode) — direct fit for non-TTY/CI. Pitfall: forms hard-wired to bubbletea; line-mode has to emulate it.

## 6. glamour — markdown → ANSI

- `G/glamour`, `charm.land/glamour/v2`. Layer: markdown rendering. Parser **goldmark** (+emoji), highlighting **chroma** (`go.mod:7-13`) — external; Aclida: highlighter hook only.
- API: `Render(in, style)`, `NewTermRenderer(opts…)` with `WithStandardStyle/WithStylePath/WithBaseURL/WithEnvironmentConfig` (`glamour.go:43-129`).
- Architecture: AST walk with `ansi/` element tree: `blockelement`, `codeblock`, `table`, `link`, `listitem`, `margin`, block stack (`glamour/ansi/*.go`); styles as JSON (`styles/`). Depends on lipgloss + `x/ansi` for width/wrap.
- Streaming? Not seen; whole-document render (`RenderBytes` `glamour.go:57`). **Gap for AI-harness streaming markdown** `[inferred]`.
- Copy: style sheet as data (JSON theme) separate from element renderers; margin/indent stack.

## 7. gum — shell-script front-end

- `G/gum`, `charm.land/gum/v2`: CLI of subcommands `choose confirm file filter format input join log pager spin style table write` (dir listing), each a thin bubbles/huh wrapper. Uses `x/xpty` to run the `spin` command's child in a PTY (`gum/spin/pty.go:7-16`), `sahilm/fuzzy` for `filter` (`filter/command.go:21,76`), `x/editor`, `roff` for man pages (`go.mod:16,20`).
- Lesson: a prompts library becomes a **CLI toolbox** — each prompt must be reachable non-interactively with stdout = result, stderr = UI.

## 8. log — leveled styled logger

- `G/log`, `charm.land/log/v2`. Layer: logging. Text/JSON/logfmt formatters (`text.go`, `json.go`, `logfmt.go`), levels (`level.go`), styles via lipgloss (`styles.go`), `colorprofile` to strip colour when not a TTY (`go.mod:7`), slog handler compat (`json.go:17,71`, `logger_121.go`), std-log bridge (`stdlog.go`).
- Copy: logger takes **an `io.Writer`** and decides colour from profile of that writer; same record, different formatter.

## 9. harmonica — spring/projectile animation

- `G/harmonica`, `github.com/charmbracelet/harmonica`, go 1.16, zero deps (`go.mod`). `NewSpring(dt, angularFreq, damping)` precomputed coefficients; `Update(pos,vel,target)` pure (`spring.go:132,216`), `FPS(n)` helper (`:67`), `projectile.go`.
- **Pure numeric function** — float math; SPARK would need fixed-point/range types. Candidate for animations of spinners/progress.

## 10. termenv — predecessor of colour/profile layer

- `G/termenv`, `github.com/muesli/termenv` (muesli, not charmbracelet; go 1.17; deps colorful, isatty, uniseg: `go.mod:7-9`). Layer: capability detection + styling + screen control.
- Profile = Ascii/ANSI/ANSI256/TrueColor (`profile.go:11-22`); env: `NO_COLOR`, `CLICOLOR`, `CLICOLOR_FORCE` rules (`termenv.go:64-67`); OSC 10/11 queries with 5 s timeout (`termenv_unix.go:17,150-214`); `Output` object wraps a writer (`output.go`), `Style`, hyperlink/notification/screen modules, template helpers.
- **Superseded**: `Output` is marked `Deprecated: Use *os.File` / `Writer()` (`output.go:14,184`); its jobs now live in `colorprofile` (profile detect), `x/ansi` (sequences), lipgloss v2 `BackgroundColor` (`L/query.go:34`). Boundary evolution: **one lib that did detect+style+screen got split three ways**, and the global/`Output` object became explicit parameters.

## 11. tcell (v3) — retained cell screen, event queue

- `G/tcell`, `github.com/gdamore/tcell/v3`, go 1.26 (`go.mod:1-6`). Layers: terminal backend + input parse + cell screen + diff. Deps only `displaywidth`, `uax29`, `go-colorful`, `encoding` (`go.mod:6-14`) — **self-contained**, no x/ansi.
- API: `Screen` interface (`screen.go:27`), `NewScreen` (`:280`), `Put/Get` cells, `Show()` flushes diff (`tscreen.go:1083`), `CellBuffer` with per-cell **dirty bits** (`cell.go:52`, `tscreen.go:894-979`). Events via exposed channel `EventQ` (v3, `CHANGESv3.md` "Events").
- Tty abstraction: `Tty` interface with `/dev/tty`, stdio, Windows console (`tty.go:19-32`, `tty/tty_win.go`, `tty_unix.go`, `tty_wasm.go`, plan9) — **cleanest backend abstraction in the slice**; plus `vt/` mock backend (`vt/backend.go`, `vt/mock.go`) and `SimulationScreen` for tests.
- Concurrency: `mainLoop` + `inputLoop` goroutines, channels `eventQ(128)`, `keyQ(10)`, `resizeQ`, `stopQ` (`tscreen.go:249-282,416,493-494,1470,1510`).
- Platform: v3 **removed terminfo entirely** — "has not kept up with 24-bit color, mouse modes, bracketed paste…"; collapses to few terminal classes (`CHANGESv3.md` "Terminfo Removed"). Kitty keyboard probe/enable `\x1b[?u`, `\x1b[=31u` (`tscreen.go:203-206`), Win32 keyboard, xterm keyboard (`:331`). Mouse, paste, focus events (`mouse.go`, `paste.go`, `focus.go`); GPM on Linux (`gpm_linux.go`).
- Unicode: `internal/widthutil`, grapheme-aware `Put` (v3: "improve support for multi-rune grapheme clusters", `CHANGESv3.md`), `eastasian.go`.
- Rendering: retained cell buffer, dirty-cell diff on `Show()`, no mode 2026 found (grep) — flicker mitigation only by diff.
- Pitfall/regret: v2→v3 breaking (SetCell/SetContents removed, events API, termbox compat removed — `CHANGESv3.md`); terminfo (once core design) dropped as "inferior".
- Copy: `Screen`+`Tty` interfaces with mock; dirty bit per cell; terminal "classes" instead of terminfo.

## 12. tview — widget tree on tcell

- `G/tview`, `github.com/rivo/tview`, depends tcell v2.8.1 + uniseg + runewidth (`go.mod:7-10`). Layer: retained widgets.
- `Primitive` interface: `Draw(screen)`, `GetRect/SetRect`, `InputHandler`, `Focus`, `HasFocus` (`primitive.go`); base `Box` (`box.go:16`); widgets: Flex, Grid, Pages, Form, List, Table, TextView, TextArea, TreeView, DropDown, InputField, Modal, Image (`ls tview`).
- Runtime: `Application.Run` (`application.go:276`) with goroutine polling `screen.PollEvent()` (`:327-340`), `events` and **`updates chan queuedUpdate`**; other goroutines mutate UI only via `QueueUpdate/QueueUpdateDraw` (`:916-925`) — mutex-free single UI thread; `Suspend(f)` for subprocess (`:642`); `SetInputCapture` global hook (`:161`).
- **tview vs bubbletea**: tview = retained mutable widget tree, imperative setters, focus chain, each widget draws into cells; bubbletea = immutable-ish model + `View` string re-derived each update, no focus tree (user routes msgs). tview offers rich widgets cheaply but state mutation is ad-hoc; bubbletea gives testability/purity. For SPARK: MVU `Update` is a pure function (provable); widget tree needs either object graph (Ada tagged types) or arena + indices.
- Pitfall: tied to tcell v2 (v3 break); no Windows-native mouse subtleties solved at tview level.

---

## 13. Cross-library synthesis

### 13.1 Common layering
```mermaid
graph TD
  A[0 OS tty: raw mode, size, signals, ConPTY/PTY] --> B[1 capability: env profile, DA1/DECRQM/XTVERSION/OSC11]
  A --> C[2 input: byte parser to events]
  B --> D[3 sequences + SGR + measure/wrap]
  D --> E[4 cell buffer + diff renderer]
  E --> F[5 styling + layout: Style, Join, Place, Layers]
  C --> G[6 runtime: MVU loop, cmds, timers]
  E --> G
  F --> H[7 widgets: bubbles / tview primitives]
  G --> H
  H --> I[8 prompts/forms: huh]
  H --> J[9 apps: gum]
  F --> K[logging, markdown, tables]
```

### 13.2 Boundaries: stable vs moved
| Boundary | Observation | Evidence |
|---|---|---|
| sequences (`x/ansi`) vs everything | **Stable**, depended on by every module | all `go.mod` |
| OS syscalls isolated (`termios`, `windows`, `conpty`, `xpty`, `term`) | **Stable**, small | `x/*` dirs |
| termenv → colorprofile + x/ansi + lipgloss | **Split**, `Output` object deprecated | `termenv/output.go:14,184` |
| lipgloss v1 Renderer → v2 value `Style` + writers | **Merged/removed** a stateful object | guide "Renderer Removal" |
| cellbuf + input → uv (`[inferred]`) | **Merged into a new module** | `bubbletea/go.mod:9`, `vt/emulator.go:127` |
| tcell terminfo → hard-coded classes | **Simplified** | `CHANGESv3.md` |
| bubbletea options/cmds → `View` fields | **Moved into model output** | guide |
| width logic | **Not consolidated**: `x/ansi`, `bubbles`, `tcell/internal/widthutil`, `lipgloss` each import a width lib | go.mod files |

### 13.3 Concurrency patterns
| Lib | Model |
|---|---|
| bubbletea | 1 loop goroutine owns model; goroutine per Cmd; renderer goroutine w/ ticker; input goroutine; signal goroutines; context cancel + Once |
| tcell | main+input goroutines, buffered event channel exposed in v3 |
| tview | single UI goroutine, `QueueUpdate` for foreign goroutines |
| vt | `SafeEmulator` mutex wrapper vs plain `Emulator` |
| lipgloss/ansi/glamour/log | no concurrency; pure functions |
Ada mapping: protected object queue + one UI task; input task; renderer task with timed idle; pure layers need no tasks.

### 13.4 Capability → libs
| Capability | Provided by |
|---|---|
| raw mode / size / isatty | x/term, x/termios, x/windows, tcell/tty |
| PTY / ConPTY | x/xpty, x/conpty |
| capability detect (env + queries) | colorprofile `[memory]`, termenv, bubbletea queries, lipgloss query |
| ANSI sequences, OSC 8/52/9/7, graphics | x/ansi |
| ANSI parser state machine | x/ansi/parser, x/ansi `Parser`, x/vt |
| input → events (kbd/mouse/paste/focus, kitty, win32) | x/input, uv `[inferred]`, tcell |
| width/grapheme measure, wrap, truncate | x/ansi, tcell, lipgloss |
| cell buffer + diff | x/cellbuf, uv, tcell |
| sync output 2026 | bubbletea (`cursed_renderer.go:589`) |
| terminal emulator | x/vt (+vttest) |
| style/colour/layout/compose | lipgloss |
| event runtime | bubbletea, tview.Application, tcell loops |
| widgets | bubbles, tview, pony |
| prompts/forms | huh, gum |
| markdown | glamour |
| logging | log |
| animation | harmonica |
| fuzzy | sahilm/fuzzy (external) used by bubbles list, gum filter |
| test harness | x/exp/teatest, x/exp/golden, x/vttest, tcell SimulationScreen |
| `$EDITOR` | x/editor |
| image | x/mosaic, ansi kitty/sixel/iterm2 |

### 13.5 Top ideas for an Ada/SPARK suite
1. **Pure core candidates**: ANSI/DEC transition-table parser (`transition_table.go:3-14`), input event decoder, `Modes_Delta`, cell-buffer diff, width/wrap/truncate, Style render, layout Join/Place, MVU `Update`.
2. **Declarative `View` with terminal modes** diffed per frame.
3. **Isolate OS** in tiny crates (term/termios/windows/conpty) with explicit `SPARK_Mode => Off`; keep a `Tty` interface + mock (tcell).
4. **No global state**: lipgloss v2 and termenv deprecation show explicit profile/writer parameters win.
5. Share **one width implementation**; charm's duplication is a regret.
6. Granularity: charm shows tiny crates work when versioning is cheap; Alire per-crate proof/versioning argues for ~8–12 crates, not 25.

<!-- slice complete -->
