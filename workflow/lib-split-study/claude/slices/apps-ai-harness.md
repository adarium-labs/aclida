# Slice: apps-ai-harness — what AI coding harnesses really use from the terminal

Reader: Claude track, slice `apps-ai-harness`. Date 2026-11-21. Read-only study.
Apps: codex, opencode, pi-mono, oh-my-pi (omp), gemini-cli (all under `existing/cli-apps/`), Claude Code (`[memory]` only: no source).
Citation form: `<app>/<path>:<line>` relative to `existing/cli-apps/`. Criticality: **C** core, **I** important, **N** nice.
Reading was targeted (grep + windows), not exhaustive: a capability marked "absent" means not found by targeted search, not proven absent.

```mermaid
flowchart LR
  A[AI harness terminal side] --> B[Inline scrollback UI: codex, pi, omp, claude-code]
  A --> C[Full-screen alt-screen UI: opencode opentui]
  A --> D[React/ink tree: gemini-cli]
  A --> E[Headless: exec / -p / JSON stream]
```

---

## 1. codex

### 1.1 Identity
- Path `codex/codex-rs/tui` (Rust, ~110k lines in `tui/src/*.rs`). Entry `tui/src/main.rs`, `lib.rs`, terminal driver `tui/src/tui.rs` + `tui/src/tui/{alternate_screen,event_stream,frame_rate_limiter,job_control,keyboard_modes}.rs`.
- Terminal deps (workspace `codex/codex-rs/Cargo.toml`): `ratatui 0.30.2` :472, `crossterm 0.29` :398 (patched to an OpenAI fork :694), `arboard` (clipboard) :362, `ansi-to-tui` :360, `pulldown-cmark` :468, `syntect` (`tui/Cargo.toml:132`), `similar` :511, `textwrap` :544, `unicode-width/segmentation/linebreak/bidi` :573-577, `supports-color` :538, `vt100` :582, `portable-pty` :465, `nucleo` (fuzzy) :454, `image` :429, `tokio` :549, `windows-sys` :590, `tracing*`/`opentelemetry*` :457-564.
- Own sub-crates: `terminal-detection`, `utils/pty`, `file-search`, `exec` (headless), `ansi-escape`.

### 1.2 Capabilities really used
| Capability | Evidence | Crit | Notes |
|---|---|---|---|
| Inline viewport + terminal-native scrollback for finished history | `codex/codex-rs/tui/src/insert_history.rs:1-3,53` ("uses the terminal scrollback itself"), `tui.rs:1315-1320,1603-1646` (inline viewport + resize reflow) | C | Own `custom_terminal` (`src/custom_terminal.rs`) beside ratatui; history rows inserted above live viewport. |
| Alt-screen overlay (transcript pager) | `tui/src/tui/alternate_screen.rs:16` (mouse capture on alt), `tui.rs:1165 enter_alt_screen`, `pager_overlay.rs` | I | Alt-screen only for overlays; main UI stays inline. |
| Raw mode + bracketed paste + focus events | `tui.rs:258-278 set_modes` | C | Focus disabled on Windows :274-276. |
| Keyboard enhancement (kitty DISAMBIGUATE) | `tui.rs:268-271`, `tui/keyboard_modes.rs:236`; comment `tui.rs:265-267`: needed so modified Enter inserts newline | C | Graceful fallback on legacy Windows console. |
| Bracketed paste → `Event::Paste`; large paste collapsed to placeholder | `tui/event_stream.rs:304`; `bottom_pane/chat_composer.rs:498 LARGE_PASTE_CHAR_THRESHOLD=1000`, `:2020 "[Pasted Content N chars]"`; `bottom_pane/paste_burst.rs` | C | Also a paste-burst heuristic for terminals without bracketed paste. |
| Image paste / clipboard read | `tui/src/clipboard_paste.rs`, `attachment_files.rs`, `image_decode.rs` | I | `arboard` dependency. |
| Clipboard write: native → OSC 52 fallback, tmux/SSH/screen aware | `tui/src/clipboard_copy.rs:6-10` | I | |
| Hyperlinks OSC 8 with geometry-neutral emission | `tui/src/terminal_hyperlinks.rs:4,847` | I | Links applied at buffer/scrollback write time so escape bytes never affect width. |
| Desktop notifications OSC 9 / OSC 777, tmux-wrapped | `tui/src/notifications/osc.rs:1,65`, `notifications/mod.rs:111-132` | I | Per-terminal OSC9 support table. |
| Window title OSC with sanitisation | `tui/src/terminal_title.rs:3-12` | N | |
| Light/dark bg detect: OSC 10/11 probe | `tui/src/terminal_probe.rs:29,262`, `terminal_palette.rs:136 default_bg` | I | Shared deadline for both queries. |
| Truecolor/colour-level detect | `tui/src/main.rs:14,49`, `shimmer.rs:33`, `motion.rs:103` (`supports_color`) | C | Fallbacks for shimmer animation. |
| Themes / theme picker with live preview | `tui/src/theme_picker.rs`, `style.rs`, `color.rs` | I | |
| Streaming markdown → styled lines (pulldown-cmark events) | `tui/src/markdown_render.rs:3-19`, `markdown_stream.rs`, `streaming/{controller,commit_tick,chunking,table_holdback,code_fence}.rs` | C | Adaptive commit-tick chunking under queue pressure `streaming/chunking.rs:1-5`; tables held back until complete `table_holdback.rs`. |
| Syntax highlight in code fences and diffs | `tui/Cargo.toml:132`, `diff_render.rs:25,674` (parser state kept across lines within a hunk) | I | Highlighter = library in codex; for Aclida = **hook**. |
| Diff view (unified, highlighted) | `tui/src/diff_render.rs`, `diff_model.rs`, `get_git_diff.rs` | C | `similar` computes diffs. |
| Multi-line composer w/ history, edit undo, vim, attachments | `bottom_pane/chat_composer.rs` (5k+ lines), `chat_composer_history.rs`, `chat_composer/edit_history.rs`, `vim_search.rs` | C | Own textarea widget. |
| Slash-command popup | `bottom_pane/command_popup.rs` | C | |
| `@` file mention popup, fuzzy | `bottom_pane/file_search_popup.rs`, `mentions_v2/`, `file_search.rs`; fuzzy crate `codex-utils-fuzzy-match` (`tui/Cargo.toml:75`); `nucleo` workspace :454 | C | Async search crate `file-search`. |
| Approval/permission overlays | `bottom_pane/approval_overlay.rs`, `pending_thread_approvals.rs`, `mcp_server_elicitation.rs`, `request_user_input/` | C | Modal views via `bottom_pane_view.rs` trait. |
| List selection / multi-select pickers | `bottom_pane/list_selection_view.rs`, `multi_select_picker.rs` | I | |
| Status line, spinner/shimmer, effort indicator | `status_indicator_widget.rs`, `summary_shimmer.rs`, `bottom_pane/footer.rs`, `statusline_provider.rs` | C | |
| Exec/tool output cells streaming | `tui/src/exec_cell/`, `exec_command.rs`, `command_output.rs`, `tool_output.rs` | C | |
| External editor `$VISUAL`/`$EDITOR` | `tui/src/external_editor.rs:20,39` | I | |
| Suspend/resume Ctrl-Z | `tui/src/tui/job_control.rs:23,62,209`, `tui.rs:409` (termios restore after SIGCONT) | I | |
| Resize reflow of transcript from source | `tui.rs:685-692,1315-1320,1603-1697` | C | History is re-rendered from source on resize, not stored as wrapped lines. |
| Mouse (alt-screen) / text selection | `tui/alternate_screen.rs:16`, `text_selection.rs`; Windows SGR request `alternate_screen.rs:127` | N | |
| Images (Kitty/Sixel/iTerm placement) | `tui/src/transcript_image.rs:124-181`, `inline_visualization.rs` | N | Protocol detection `terminal_capabilities.rs`. |
| Alternate scroll `?1007h` | `tui.rs:279-282` | N | |
| tmux/Herdr/WezTerm/iTerm quirks | `tui/src/terminal_program_status.rs`, `iterm_session_status_tests.rs`, `clipboard_copy.rs:6-10` | I | Terminal-program detection is a first-class module. |
| Sub-process + PTY | `codex-rs/utils/pty/src/{pty,process,unix_io}.rs`, `win/mod.rs` (portable-pty + own Windows ConPTY) | C | Tool exec; vt100 parses child screen. |
| Config/home dir | `codex-rs/home` / `config` crates (`CODEX_HOME`) | I | Not XDG-pure. |
| Logging to file | `tracing-appender` `Cargo.toml:561`, otel :457-562 | I | |
| Signals / panic hook restore | `tui/src/tui_panic_tests.rs`, `tui/job_control.rs` | C | Terminal restored on panic (test exists). |
| i18n | none found (targeted) | – | |

### 1.3 Runtime / concurrency
`tokio` everywhere. Crossterm events via an async `event_stream.rs` with a **broadcast** draw channel (`tui/event_stream.rs:30,168`: each instance has its own draw subscription). Redraw requests are **clamped to 120 FPS** by `frame_rate_limiter.rs:4,12-13`. Model stream arrives from app-server (`app_server_session.rs`), chunked into the transcript by a commit tick (`streaming/commit_tick.rs`). Draw event vs `Resize` event are separate (`tui.rs:685`).

### 1.4 Non-TTY / CI / machine-readable
- Separate `codex-rs/exec` crate = headless. `--json` (alias `experimental-json`) → JSONL events: `exec/src/cli.rs:88-93`; human formatter `exec/src/event_processor_with_human_output.rs:406-407` checks `stdout/stderr is_terminal`; stdin-piped prompt handling `exec/src/lib.rs:2623-2626`.
- `supports_color::on(Stream::Stdout)` gating `tui/src/main.rs:49`.

### 1.5 UX patterns worth reproducing
1. Finished output goes to native scrollback, only the live region is redrawn (`insert_history.rs:1-3`).
2. Transcript stored as source, re-wrapped on resize (`tui.rs:1315-1320`).
3. Adaptive streaming commit (`streaming/chunking.rs:1-5`) and table hold-back until the table closes.
4. Large paste → `[Pasted Content N chars]` token (`chat_composer.rs:2020`).
5. Frame-rate limiter (`frame_rate_limiter.rs`).
6. Hyperlink/OSC bytes kept out of layout width (`terminal_hyperlinks.rs:4`).

### 1.6 Platform (Windows)
`ensure_virtual_terminal_processing`, `set_input_record_mode` (`tui.rs:259,263`), focus events off (`:274`), no kbd-enhancement stack (`alternate_screen.rs:183`), own ConPTY (`utils/pty/src/win/`), `windows-sandbox-rs` crate; `alternate_screen_windows_tests.rs`.

---

## 2. opencode

### 2.1 Identity
- Path `opencode/packages/{tui,cli,app,theme,ui}`; TypeScript on Bun, Effect, SolidJS. TUI = `opencode/packages/tui` (`tui/package.json:3`). CLI parser/commands = `cli/src/commands/commands.ts`.
- Terminal libs: `@opentui/core`, `@opentui/solid`, `@opentui/keymap` (`tui/package.json:62-64`), `solid-js` (:70). OpenTUI = Zig-core renderer exposing Solid components (`<markdown>`, `<code>`, `<textarea>`, `<scrollbox>`: `tui/src/routes/session/index.tsx:2240,1534`, `message-parts.tsx:123-134`, `form.tsx:889`). No Go TUI present in this checkout (older versions used Bubble Tea `[memory]`).
- Two TUI modes in one package: full-screen `tui/src/app.tsx` and an inline **split-footer** mode `tui/src/mini/` (scrollback append-only + live footer).

### 2.2 Capabilities really used
| Capability | Evidence | Crit | Notes |
|---|---|---|---|
| Renderer config: 60 fps, no auto Ctrl-C exit, kitty keyboard, mouse toggle | `opencode/packages/tui/src/app.tsx:252-263` (`targetFps: 60`, `useKittyKeyboard: {}`, `useMouse: config.mouse`, `externalOutputMode: "passthrough"`) | C | Renderer owned by OpenTUI (native). |
| Full-screen UI (sessions, dialogs, tabs) | `app.tsx`, `routes/session/`, `component/dialog-*.tsx` (≈30 dialogs) | C | |
| Inline split-footer mode: immutable scrollback + live footer | `tui/src/mini/footer.ts:3`, `mini/runtime.lifecycle.ts:1-10`, `mini/scrollback.surface.ts:1-4` | C | "opencode run"-style interactive; footer has prompt/permission/form/command/subagent views (`mini/footer.*.tsx`). |
| Streaming markdown + code | `routes/session/message-parts.tsx:121-134` (`markdownMode` rendered/raw `index.tsx:252`), `mini/scrollback.surface.ts:5-12` (MarkdownRenderable, CodeRenderable, TreeSitterClient) | C | Tree-sitter highlighting inside renderer; `parsers-config.ts`. |
| Mono (no-colour) markdown path | `mini/mono.ts` (`monoMarkdownRenderable`) | I | |
| Diff view / patch diff | `component/patch-diff.tsx`, `routes/session/permission.tsx:45-97`, `dialog-workspace-file-changes.tsx` | C | |
| Multi-line prompt, history, stash, frecency, attachments, @mention | `tui/src/prompt/{history,stash,frecency,mention,attachment,parse}.ts*`, `component/prompt/` | C | Extmark-styled paste tokens `component/prompt/index.tsx:337` (`extmark.paste`), serialised paste queue `:368-371`. |
| Command palette / slash | `component/command-palette.tsx`, `context/keymap.tsx` | C | |
| Permission dialogs | `routes/session/permission.tsx`, `mini/footer.permission.tsx`, `mini/permission.shared.ts`, `context/permission.tsx` | C | |
| Form / question prompts | `routes/session/form.tsx`, `mini/footer.form.tsx` | I | |
| Themes: dark/light, system palette derivation | `theme/index.ts:102 resolveTheme(theme, mode)`, `theme/system.ts:11-12` (from terminal default bg + 16-colour palette), `mini/runtime.lifecycle.ts:3` (theme from terminal palette) | C | |
| Spinners/shimmer/status | `component/{spinner,shimmer-text,one-cell-spinner,spinner-renderable}.tsx/ts` | I | |
| Clipboard (adapter), ctrl-y copy selection | `tui/src/clipboard.ts:22`, `app.tsx:260-262` | I | OSC 52 not found by targeted search. |
| External editor `$VISUAL`/`$EDITOR`, Windows `shell:true` | `tui/src/editor.ts:15-16,26` | I | |
| Suspend (not on Windows) | `app.tsx:218,392` (`terminalSuspend: process.platform !== "win32"`) | I | |
| Embedded terminal pane (persistent PTY over client) | `component/terminal-pane.tsx:2,28`, `context/session-terminals.tsx` | I | PTY frames via `@opencode/client`. |
| Notifications / attention sounds | `tui/src/attention.ts:28,129-146` (`triggerNotification(message,title)`), `attention-sounds.*.ts`, `audio.ts` | N | |
| Images in transcript | `mini/stream-v2.image.ts`, `component/dialog-image-preview.tsx`, `ImageRenderable` (`scrollback.surface.ts:8`) | N | |
| LaTeX / mermaid rendering | packages `latex`, `merman` (depend on `@opentui/core`) | N | |
| Keybinding config + chords | `tui/src/config/keybind.ts`, `@opentui/keymap` | I | |
| Mouse | `app.tsx:258`; `diff.*` keybinds "file tree is mouse-controlled" `config/keybind.ts:75-77` | I | |
| Plugin extension surface | `tui/src/plugin/`, `packages/plugin` (peer deps on `@opentui/*` `plugin/package.json:54-55`) | N | TUI is plugin-hosting. |
| Startup/exit splash and epilogue | `mini/splash.ts`, `context/epilogue.tsx` | N | |

### 2.3 Runtime / concurrency
Bun/JS single thread + Effect fibers; OpenTUI native renderer on 60 fps tick (`app.tsx:254`). Server/client split: TUI is an HTTP/SSE client (`context/event.ts:12-21 client.event.listen`), so model streaming, tool processes and permissions live in a server process; the TUI subscribes. Serialised paste queue via promise chain (`component/prompt/index.tsx:368`).

### 2.4 Non-TTY / machine-readable
`run --format default|json` (`cli/src/commands/commands.ts:195,451`); `stats --json` :380; TTY checks gate auth flows (`cli/src/commands/handlers/auth/login.ts:194,220`, `export.ts:18`). A `serve` / `acp` command exists (`handlers/serve.ts`, `acp.ts`) = machine protocols.

### 2.5 UX patterns
1. Dual presentation: same session data rendered in full-screen and in append-only scrollback + footer (`mini/footer.ts:3`).
2. Retained streaming surfaces: only entries still streaming are mutable; snapshot enters scrollback when done and after images load (`mini/scrollback.surface.ts:1-4`).
3. Theme derived from terminal palette at startup (`theme/system.ts:11`).
4. Rendered/raw markdown toggle (`routes/session/index.tsx:252`).
5. Exit splash/epilogue so the transcript's last lines resume session (`mini/runtime.lifecycle.ts:5-7`).

### 2.6 Windows
No `terminalSuspend` (`app.tsx:218`), `shell: true` for editor spawn (`editor.ts:26`); terminal I/O itself delegated to OpenTUI native.

---

## 3. pi-mono

### 3.1 Identity
- Path `pi-mono/packages/{tui,coding-agent,agent,ai}`; TypeScript, Node ≥22.19 (`tui/package.json:50-51`). Own TUI library `@earendil-works/pi-tui` ("Terminal User Interface library with differential rendering", `tui/package.json:2,4`); deps only `get-east-asian-width`, `marked`, `marked-cjk-friendly` (:54-57), dev `@xterm/headless`, `chalk` (:60-61). Native addon dir `tui/native/{darwin,linux,win32}` + `clipboard.h` (clipboard, native modifiers: `tui/src/native-platform.ts:56`, `native-modifiers.ts`).
- App: `coding-agent/src/modes/{interactive,print-mode.ts,json-event.ts,rpc}`; interactive UI `coding-agent/src/modes/interactive/{interactive-mode.ts,tui-renderer.ts,components/*}` (~55 components: selectors, diff, bash-execution, tool-execution, footer…).
- Two TUI back-ends in the lib: **main-screen/scrollback** `tui/src/tui-main-screen.ts:126` and **alt-screen** `tui/src/tui-alt-screen.ts:63-64` over a common `TuiBase` (`tui/src/tui.ts:477`).

### 3.2 Capabilities really used
| Capability | Evidence | Crit | Notes |
|---|---|---|---|
| Component model: `render(width) → string[]` + differential line diff | `pi-mono/packages/tui/src/tui.ts:2,477`; components `tui/src/components/{box,stack,h-stack,v-stack,text,scroll-view,select-list,settings-list,loader,image,input,editor,markdown}.ts`; `layout.ts`, `layout-node.ts` | C | Lines of ANSI strings, no cell grid. |
| Main-screen rendering into scrollback | `tui-main-screen.ts:126,281-288` (full redraw = `\x1b[2J\x1b[H\x1b[3J`) | C | Full clear incl. scrollback as fallback path. |
| Alt-screen mode with mouse wheel | `tui-alt-screen.ts:63-67` (`?1049h`, `?1000h?1002h?1004h?1006h`), `wheel-scroll.ts:1-14` (accelerator) | I | Fullscreen selectable; has in-alt search `alt-screen-search.ts`. |
| Synchronized output (DEC 2026) | `tui-alt-screen.ts:72-73`, `tui-main-screen.ts:285` | I | Anti-flicker. |
| Render throttle 16 ms | `tui/src/tui.ts:617 MIN_RENDER_INTERVAL_MS = 16` | C | `requestRender(force?)` :567. |
| Chunked writes | `tui-main-screen.ts:12 MAX_RENDER_WRITE_CHARS = 1 MiB` | N | |
| Bracketed paste | `tui/src/terminal.ts:220 (\x1b[?2004h)`, `stdin-buffer.ts:25-26` | C | Stdin buffer splits partial escape sequences. |
| Paste marker for big paste | `tui/src/components/editor.ts:32-35` (`[paste #N +L lines]` / `N chars`) | C | Same idea as codex. |
| Kitty keyboard protocol negotiation | `tui/src/terminal.ts:21 (\x1b[>…u \x1b[?u)`, `:25-31` (parse flags reply), `keys.ts` (1.5k lines), `isKeyRelease` `tui.ts:5` | C | Query-and-parse, then falls back. |
| Windows VT input | `terminal.ts:229,429-435` (`ENABLE_VIRTUAL_TERMINAL_INPUT 0x0200`), shift-enter workaround `:407` | C | via native addon. |
| Resize via SIGWINCH self-signal | `terminal.ts:50-57` (POSIX only :55) | I | |
| Multi-line editor: kill-ring, undo stack, word nav, autocomplete | `tui/src/components/editor.ts:356,373` (2.5k lines), `kill-ring.ts`, `undo-stack.ts`, `word-navigation.ts`, `autocomplete.ts:300 CombinedAutocompleteProvider` | C | Emacs-style bindings. |
| File autocomplete via `fd` subprocess (gitignore aware) | `tui/src/autocomplete.ts:145` | C | External tool dependency. |
| Fuzzy filter | `tui/src/fuzzy.ts:88,121` (`fuzzyMatch`, `fuzzyFilter`) | C | Own scorer. |
| Hardware-cursor placement marker for IME | `tui/src/tui.ts:189-194 CURSOR_MARKER` | I | Component emits marker at cursor. |
| Markdown (marked + CJK) | `tui/src/components/markdown.ts:1-2` (1.1k lines), `coding-agent/.../markdown-transform.ts`, `mermaid.ts`, `latex.ts` | C | Highlighter supplied by consumer theme `[memory]`. |
| Syntax highlight hook | consumer-supplied (coding-agent theme) | I | Hook, not built in. |
| Diff component | `coding-agent/src/modes/interactive/components/diff.ts` | C | |
| Bash/tool execution cells (streaming + truncation) | `components/bash-execution.ts`, `tool-execution.ts`, `visual-truncate.ts` | C | |
| Selectors (model, session, tree, settings, theme, oauth) | `components/*-selector.ts`, `select-list.ts` | C | |
| Image: kitty + iTerm2 protocols | `tui/src/terminal-image.ts:8 ImageProtocol`, `:30` (kitty id reuse), `tui-main-screen.ts:10-11` (kitty `\x1b_G`) | N | |
| OSC 8 hyperlinks (tmux forwarding probe) | `tui/src/terminal-image.ts:51,79`, `layout.ts:283` | I | |
| OSC 10/11/4 colour queries + colour-scheme report | `tui/src/terminal-colors.ts:13,38`, `tui.ts:8-12` (`parseTerminalColorSchemeReport`) | I | |
| OSC 133 prompt zones | `tui-main-screen.ts:8` | N | |
| Themes + OKLab colour maths | `tui/src/colors.ts`, `oklab.ts`, `coding-agent/.../interactive/theme` | I | |
| East-Asian width, grapheme width | `get-east-asian-width` (`tui/package.json:55`), `tui/src/utils.ts` (`visibleWidth`, `sliceByColumn`) | C | |
| Suspend (Ctrl-Z + external SIGTSTP) | `coding-agent/.../interactive-mode.ts:1090,1125` | I | |
| External editor | `coding-agent/.../interactive/external-editor.ts` | I | |
| Clipboard native | `tui/native/clipboard.h` | I | |
| Terminal program detection | `tui/src/program-status.ts`, `interactive/program-status-reporter.ts` | N | |
| Mouse regions | `tui/src/components/mouse-region.ts` | N | |

### 3.3 Runtime / concurrency
Node event loop single thread. Input: `StdinBuffer` splits raw bytes into sequences (`stdin-buffer.ts`); renders coalesced with ≥16 ms interval (`tui.ts:617`); agent events arrive as `AgentSessionEvent` callbacks. Tool processes via Node child_process. No frame-tick loop: render is **request-driven**.

### 3.4 Non-TTY / machine-readable
Mode resolution `coding-agent/src/main.ts:109-117`: `--mode rpc|json` explicit; `--print` or non-TTY stdin/stdout → print mode; else interactive. `Mode = "text"|"json"|"rpc"` (`cli/args.ts:11,96-99`). JSON stdout protocol `JsonAgentSessionEvent` (`modes/json-event.ts:15-18`). Stdout is **taken over** in non-interactive modes (`main.ts:697 shouldTakeOverStdout`). Piped stdin read only when not TTY (`main.ts:82-87`).

### 3.5 UX patterns
1. Pure-string component contract keeps lib tiny and testable (xterm-headless for tests: `tui/package.json:60`).
2. RPC mode = same agent core over JSON-lines (`modes/rpc`, `rpc-entry.ts`).
3. Stdout takeover so logs go to stderr (`modes/diagnostics-stderr.ts`).
4. Fullscreen *and* scrollback renderers behind one base class.

### 3.6 Windows
`terminal.ts:229,407,429-435` (VT input flag, shift-enter), native modules `tui/native/win32`, `pi-test.bat/.ps1`, SIGWINCH skipped `terminal.ts:55`.

---

## 4. oh-my-pi (omp)

### 4.1 Identity
- Path `oh-my-pi/`; fork of pi (`oh-my-pi/README.md:26,137`). TS (Bun) packages + Rust workspace: `packages/{tui,coding-agent,agent,ai,natives,utils,wire,…}`, `crates/{natives,shell,builtins,ast,diff,edit,vfs,xfs,voice,…}`. Rust exposed via `napi` 3 (`Cargo.toml:379-381`), `portable-pty 0.9` (:388), `syntect` (:424), `ignore` (:400), `tokio` (:291).
- TUI = `oh-my-pi/packages/tui` (`@oh-my-pi/pi-tui`, "differential rendering", `packages/tui/package.json:2,4`). `tui/src/tui.ts` = 4,884 lines (vs pi 1,678); `terminal-capabilities.ts` 1,603; `vim.ts` 1,372 (`VimState` :514); `windows-input-mode.ts` 467. `packages/tui/src` also hosts app chrome (`chat/`, `overlays/`, `prompt/`, `tools/`, `chrome/`).
- Coding-agent modes: `packages/coding-agent/src/modes/{interactive-mode.ts,print-mode.ts,rpc,acp}`.

### 4.2 Capabilities really used (delta over pi, plus omp-only)
| Capability | Evidence | Crit | Notes |
|---|---|---|---|
| Differential render with synchronized output and cursor-flash avoidance | `oh-my-pi/packages/tui/src/tui.ts:91-100` (hide-cursor ordering vs `?2026h`) | C | Per-terminal rendering bug workarounds live in the lib. |
| Frame-rate ceiling, user-configurable | `tui/src/frame-rate.ts:1-12` (default 30, range 1–120, keystroke frames exempt); `tui.ts:985` | C | Keystroke-latency exemption. |
| Event-loop watchdog / sampler | `tui/src/loop-watchdog.ts:1-8`, `loop-sampler.ts` | N | Render-stall diagnostics. |
| Capability probing: DA1 sentinel, DECRQM, per-multiplexer rules | `tui/src/terminal-capabilities.ts:270-307`, `tui/src/terminal.ts:1106` | C | Static defaults upgraded at runtime by probe. |
| Notifications: OSC 9/99/777, BEL, D-Bus fallback on Linux | `terminal-capabilities.ts:53,165`; `tui/src/desktop-notify.ts:1-12` | I | VTE terminals show no toast from BEL/OSC → D-Bus. |
| Rectangular fill optimisation (DECCARA) | `tui/src/deccara.ts:1-12` | N | Kitty perf micro-opt. |
| Glyph Protocol (APC) to ship PUA icons | `tui/src/glyph-protocol.ts:1-10` | N | |
| Images: Kitty graphics, Sixel, PNG conversion | `tui/src/{kitty-graphics,sixel,png-conversion,media}.ts` | I | |
| Mouse | `tui/src/mouse.ts`, `chrome/select-list-mouse-routing.ts` | I | |
| Vim mode in composer | `tui/src/vim.ts:514` | I | |
| Widget set: table, tree-view, tab-bar, progress-bar, sparkline, form, wizard-step, key-value-list, metric | `tui/src/components/*.ts` | I | Much broader than pi. |
| Composer: attachments, ordered pastes, autocomplete providers (emoji, GitHub ref, model mention, skills, internal URL) | `tui/src/prompt/{composer,ordered-pastes,emoji-autocomplete,github-ref-autocomplete,model-mention-autocomplete,skill-tokens}.ts`, `bracketed-paste.ts`, `stdin-buffer.ts` | C | |
| Approval / ask dialogs | `tui/src/overlays/{approval-dialog,ask-dialog,hook-selector}.ts` | C | |
| Diff chrome | `tui/src/chrome/diff.ts`; Rust `crates/diff` | C | |
| Streaming tool output panels | `tui/src/chrome/streaming-panel.ts`, `tools/streaming-output.ts`, `tools/bash-interactive.ts`, `terminal-output.ts` | C | |
| In-process bash + 58 builtins, no fork/exec | `README.md:205`, `crates/shell`, `crates/builtins`; PTY `crates/shell/src/bash/term.rs`, `sys/tty.rs` | I | Moves "sub-process" demand out of the UI lib. |
| Overlays: sessions, models, jobs, usage dashboard, transcript browser | `tui/src/overlays/*`, `chat/transcript-browser.ts` | I | App-level. |
| Windows input mode | `tui/src/windows-input-mode.ts` (467 lines), `terminal.ts:374-411` (never write `?1049` blindly; shared VT dispatcher), `terminal.ts:1140` | C | Windows console = recurring bug source. |
| tmux / multiplexer layer | `tui/src/{tmux,terminal-multiplexer,multiplexers}`, `ttyid.ts` | I | |
| XDG dirs | `packages/utils/src/dirs.ts:7-8` | I | Linux only. |
| Emergency terminal restore | `tui/src/terminal.ts:1106` | C | |

### 4.3 Runtime / concurrency
Bun event loop (single JS thread) + Rust natives on tokio via napi (`Cargo.toml:379` `tokio_rt`). Render scheduler with fps ceiling and keystroke fast-path (`frame-rate.ts`, `tui.ts:985`); watchdog probe ticks (`loop-watchdog.ts`). Heavy work (grep, glob, diff, shell, PTY) off the UI thread in Rust.

### 4.4 Non-TTY / machine-readable
`Mode = "text"|"json"|"rpc"|"acp"|"rpc-ui"` (`packages/coding-agent/src/cli/args.ts:26`); `print-mode.ts` with background-job wake (`args.ts:59`); capability probe returns null when not TTY (`terminal-capabilities.ts:492-494`).

### 4.5 UX patterns
1. Static capability table + runtime DECRQM/DA1 probe upgrade (`terminal-capabilities.ts:270-307`).
2. Keystroke frames bypass the frame-rate ceiling (`frame-rate.ts:3`).
3. Notification delivery chain with OS fallback (`desktop-notify.ts`).
4. In-process tools remove subprocess latency (`README.md:205`).
5. Safe terminal restore on every exit path (`terminal.ts:1106`).

### 4.6 Windows
`windows-input-mode.ts`, `terminal.ts:374-411,1140`; shell crate runs on Windows without WSL (`README.md:205`); `crates/shell/src/sys/tty.rs`.

---

## 5. gemini-cli

### 5.1 Identity
- Path `gemini-cli/packages/{cli,core,sdk,a2a-server,vscode-ide-companion}`; TypeScript/Node, **ink (React 19)** via a fork `npm:@jrichman/ink@6.6.9` (`packages/cli/package.json:52,61`). Other terminal deps: `ansi-escapes` :38, `chalk 4` :40, `clipboardy` :42, `highlight.js`+`lowlight` :51,56, `ink-gradient`, `ink-spinner` :53-54, `string-width` :64, `strip-ansi` :65, `shell-quote` :62; core: `@lydell/node-pty` (`core/package.json:99`), `@xterm/headless` (:54).
- TUI code `packages/cli/src/ui/{App,AppContainer}.tsx`, `ui/components` (~hundreds of files), `ui/hooks`, `ui/utils`, `ui/themes`; entry `cli/src/gemini.tsx`, `interactiveCli.tsx`; headless `cli/src/nonInteractiveCli.ts`.

### 5.2 Capabilities really used
| Capability | Evidence | Crit | Notes |
|---|---|---|---|
| React/ink tree render with options: alternateBuffer, terminalBuffer, incrementalRendering, renderProcess | `gemini-cli/packages/cli/src/interactiveCli.tsx:145-175` | C | Forked ink adds alt buffer + incremental render. Slow-render telemetry `:157-162`. |
| Alt-screen *optional*, off for screen readers | `interactiveCli.tsx:70-80` (`shouldEnterAlternateScreen(config, screenReader)`); `gemini.tsx:917` | C | Accessibility drives screen-mode choice. |
| `<Static>` history (append-only scrollback) in non-alt mode | `cli/src/ui/components/MainContent.tsx:7`, `hooks/useStaticHistoryStartIndex.ts` | C | Ink `Static` = finished items printed once. |
| Mouse only when alt buffer | `interactiveCli.tsx:78-80`, `ui/utils/mouse.ts`, `hooks/useMouse*.ts` | I | Reset string disables 1000/1002/1003/1006/2004 `terminalCapabilityManager.ts:31`. |
| Terminal capability manager: OSC 11 bg query + DA1 query, kitty, modifyOtherKeys, cleanup sequence | `cli/src/ui/utils/terminalCapabilityManager.ts:31,54,56`, `hooks/useKittyKeyboardProtocol.ts`, `hooks/useTerminalTheme.ts` | C | Detect light/dark theme. |
| Themes + semantic colours | `cli/src/ui/themes/{theme,theme-manager,semantic-tokens,color-utils}.ts`, `ui/semantic-colors.ts`, `themes/builtin` | C | |
| Markdown (own parser) + code colouriser + tables + latex→unicode | `cli/src/ui/utils/{MarkdownDisplay.tsx,InlineMarkdownRenderer.tsx,markdownParsingUtils.ts,CodeColorizer.tsx,TableRenderer.tsx,latexToUnicode.ts}` | C | highlight.js/lowlight (`package.json:51,56`); not streaming-incremental per se; relies on Static commit. |
| ANSI passthrough of tool output | `ui/components/AnsiOutput.tsx` | C | Shell output parsed by xterm-headless → styled cells `[memory-light]`. |
| Shell tool through PTY with live screen | `core/src/services/shellExecutionService.ts:16` (node-pty), `core/package.json:54,99`, `ui/hooks/shellReducer.ts`, `useShellInactivityStatus.ts` | C | |
| Multi-line input prompt, history, reverse search, vim mode | `ui/components/InputPrompt.tsx`, `hooks/{useInputHistory,useReverseSearchCompletion,vim}.ts` | C | |
| Completions: slash, @-file, shell, prompt | `hooks/{useSlashCompletion,useAtCompletion,useShellCompletion,useCommandCompletion,usePromptCompletion}.ts` | C | |
| Approval dialogs (tool confirm, folder trust, consent, ask-user) | `ui/ToolConfirmationFullFrame.test.tsx`, `components/{AskUserDialog,ConsentPrompt,FolderTrustDialog,ExitPlanModeDialog}.tsx` | C | |
| Clipboard: clipboardy + OSC 52 | `ui/utils/clipboardUtils.ts:175` (win32 branch), `ui/utils/commandUtils.ts:67 OSC52_HEADER` | I | Image clipboard paste per platform `clipboardUtils*.ts`. |
| Suspend | `hooks/useSuspend.ts` | I | |
| Focus tracking | `hooks/useFocus.ts` | N | |
| Resize: terminal size hook + cork timer | `hooks/useTerminalSize.ts`, `AppContainer.tsx:818 resizeCorkSafetyTimerRef` | I | |
| Spinners / loading indicator / gradient | `components/{CliSpinner,GeminiSpinner,LoadingIndicator}.tsx`, `ink-gradient` | I | |
| Checklist/todo, heatmap, footer, context usage | `components/{Checklist,HeatmapComponent,Footer,ContextUsageDisplay}.tsx` | N | App-level. |
| Terminal setup helper (configure IDE terminals' keybindings) | `ui/utils/terminalSetup.ts:154,204` | N | Windows/mac branches. |
| shpool workaround | `interactiveCli.tsx:140-145` | N | Real-world multiplexer quirk. |
| Screen reader mode | `interactiveCli.tsx:70-74,151` (`isScreenReaderEnabled`) | I | **Only app with explicit a11y mode.** |
| External editor | `components/EditorSettingsDialog.tsx`, `ui/editors` | I | |

### 5.3 Runtime / concurrency
Node single thread + React reconciler; optional **separate render process** (`renderProcess`, `interactiveCli.tsx:172-174`) and `terminalBuffer`. Model stream and tool results enter as React state; Ink schedules renders; `onRender` timing (:157). Shell/PTY child processes through node-pty, parsed with xterm-headless.

### 5.4 Non-TTY / machine-readable
`-p/--prompt` headless (`cli/src/config/config.ts:175`); `OutputFormat` text/json/stream-json (`config.ts:52`, `nonInteractiveCli.ts:124`), formatters `core/src/output/{json-formatter,stream-json-formatter}.ts`, event types `core/src/output/types.ts:16,40`; sanitisation differs per mode ("programmatic formats use lenient sanitisation", `commandUtils.ts:73`); stdin TTY checks `gemini.tsx:578,726`.

### 5.5 UX patterns
1. Alt-screen is an option, never forced; accessibility wins (`interactiveCli.tsx:70-74`).
2. Query terminal at startup (OSC 11 + DA1) then reset *everything* on exit with one reset string (`terminalCapabilityManager.ts:31`).
3. stream-json events for tooling (`stream-json-formatter.ts`).
4. Semantic colour tokens rather than raw colours (`themes/semantic-tokens.ts`).

### 5.6 Windows
`clipboardUtils.ts:175` + `clipboardUtils.windows.test.ts`, `terminalSetup.ts:204`, PowerShell parsing `hooks/powershellUiParsing.test.tsx`, node-pty prebuilds for Windows in core.

---

## 6. Claude Code — `[memory]` only (no source available)

All claims below are from public documentation / memory; none verified against code.
- Identity `[memory]`: TypeScript/Node (Bun-built binary), TUI built on a **ink fork** (React reconciler) with Yoga layout; inline rendering into terminal scrollback with live bottom region; fullscreen/alt-screen renderer added later as opt-in.
- Capabilities `[memory]`: truecolor + theme auto/dark/light/daltonized; syntax-highlighted diffs for edits; streaming markdown; multi-line prompt (Shift+Enter via kitty protocol or `/terminal-setup` to bind it); vim mode; `/` slash popup, `@` file mention fuzzy picker; `#`/`!` mode prefixes; permission prompts (allow once/always/deny) with diff preview; bracketed paste with large-paste placeholder (`[Pasted text #1 +N lines]`) and image paste (`[Image #1]`); Ctrl-G external editor; Ctrl-Z suspend; OSC 8 hyperlinks; terminal notifications/bell (iTerm2, kitty) and terminal title/progress OSC; status line command; background shell tasks; sub-agent progress tree.
- Non-interactive `[memory]`: `-p/--print`, `--output-format text|json|stream-json`, `--input-format stream-json`, `--include-partial-messages`; SDKs over the same JSONL protocol.
- Windows `[memory]`: native Windows build plus WSL; Shift+Enter via Alt+Enter/`\`+Enter.
Criticality assignments below treat Claude Code as same-shape as codex/pi (inline + scrollback), tagged `[m]`.

---

## 7. Consolidated matrix — capability × app (C core / I important / N nice / blank = not found)

Apps: cx=codex, oc=opencode, pi=pi-mono, omp=oh-my-pi, gm=gemini-cli, cc=Claude Code `[memory]`.

| Capability | cx | oc | pi | omp | gm | cc | Freq (of 6) |
|---|---|---|---|---|---|---|---|
| Truecolor/colour-level detect | C | C | C | C | C | C | 6 |
| Light/dark bg detect (OSC 11 / palette) | I | C | I | I | C | I | 6 |
| Themes | I | C | I | I | C | I | 6 |
| Streaming markdown render | C | C | C | C | C | C | 6 |
| Syntax-highlight (hook) | I | C | I | I | C | C | 6 |
| Tables in markdown | C | I | I | I | C | I | 6 |
| Diff rendering | C | C | C | C | I | C | 6 |
| Spinner / status line | C | I | I | I | I | C | 6 |
| Live region + finished history in scrollback | C | C (mini) | C | C | C (Static) | C | 6 |
| Full-screen alt-screen | I | C | I | I | I (opt) | N `[m]` | 6 (optional in 5) |
| Raw mode / key decoding | C | C | C | C | C | C | 6 |
| Kitty keyboard protocol | C | C | C | C | C | C `[m]` | 6 |
| Bracketed paste | C | C | C | C | C | C | 6 |
| Large-paste placeholder | C | C | C | C | I | C | 6 |
| Multi-line editor w/ history | C | C | C | C | C | C | 6 |
| Vim mode | I | – | – | I | I | I | 4 |
| Kill-ring / undo | I | I | C | C | I | I | 6 |
| Slash popup | C | C | C | C | C | C | 6 |
| @file mention fuzzy picker | C | C | C | C | C | C | 6 |
| Generic fuzzy matcher | C | I | C | C | I | I | 6 |
| Approval/permission dialogs | C | C | C | C | C | C | 6 |
| Select/multi-select list widget | I | C | C | C | I | C | 6 |
| Text-input / form widget | I | I | I | I | I | I | 6 |
| Mouse | N | I | N | I | I (alt only) | N | 6 (N–I) |
| Clipboard write (native/OSC 52) | I | I | I | I | I | I | 6 |
| Clipboard image read | I | I | I | I | I | I `[m]` | 6 |
| OSC 8 hyperlinks | I | – | I | I | – | I `[m]` | 4 |
| Images (kitty/sixel/iTerm) | N | N | N | I | – | N `[m]` | 5 |
| Notifications OSC 9/777/BEL | I | N | N | I | – | I `[m]` | 4 |
| Terminal title | N | – | – | N | – | N `[m]` | 3 |
| Resize handling | C | C | I | C | I | C | 6 |
| Suspend/resume (SIGTSTP) | I | I | I | I | I | I | 6 |
| External editor `$EDITOR` | I | I | I | I | I | I | 6 |
| Sub-process/PTY streaming | C | I | I | C | C | C | 6 |
| Sync output DEC 2026 | – | ? | I | C | – | – | 2–3 |
| Capability probe (DA1/DECRQM/XTVERSION) | I | – | I | C | C | – | 4 |
| Multiplexer (tmux/screen) quirks | I | – | I | C | N | I | 5 |
| Frame-rate limiter / render throttle | C | C | C | C | I | I | 6 |
| Unicode width / grapheme | C | C | C | C | C | C | 6 |
| Headless text mode (`exec`/`-p`) | C | C | C | C | C | C | 6 |
| JSON/JSONL event stream | C | C | C | C | C | C | 6 |
| RPC/serve protocol | I | C | C | C | I (a2a/acp) | I (SDK) | 6 |
| isatty gating / mode resolution | C | C | C | C | C | C | 6 |
| NO_COLOR / colour disable | I | I (mono md) | – | – | – | I | 3 |
| Screen-reader mode | – | – | – | – | C | – | 1 |
| Config / XDG / home dir | I | I | I | I (XDG on Linux) | I | I | 6 |
| Log to file | I | I | I | I | I | I | 6 |
| Panic/exit terminal restore | C | C | C | C | C | C | 6 |
| Windows VT/console mode handling | C | I | C | C | I | I | 6 |
| ConPTY | C | – | – | I | I | – | 3 |
| i18n | – | – | – | – | – | – | 0 (README translations only for opencode) |
| Tree-view, sparkline, progress-bar widgets | – | – | – | N | N | – | 2 |
| Pager overlay / transcript browser | I | I | I | I | I | I | 6 |

(cc column is `[memory]` throughout; "?" = not verified.)

## 8. AI-harness archetype summary

```mermaid
flowchart TB
  subgraph Always[Needed by 6/6]
    A1[raw-mode input + kitty keys + bracketed paste]
    A2[styled text + width + wrap]
    A3[streaming markdown + diff view]
    A4[multi-line editor + completion popups + fuzzy]
    A5[modal prompts: approval, select]
    A6[live region + scrollback commit]
    A7[sub-process + PTY streaming]
    A8[headless: JSONL events, TTY gating]
    A9[terminal restore on any exit]
  end
  subgraph Often[4-5 of 6]
    B1[OSC 8, OSC 52, notifications]
    B2[capability probing, tmux quirks]
    B3[images, mouse, alt-screen]
  end
  subgraph Rare[1-3 of 6]
    C1[sync output 2026, DECCARA, glyph proto]
    C2[screen-reader mode]
    C3[charts, tree, sparkline]
  end
```

Frequency list (top): everything in §7 with Freq 6 = harness core. Distinguishing observations:
1. **Two rendering families**: inline+scrollback (codex, pi, omp, cc, gemini non-alt, opencode mini) vs full-screen (opencode main, gemini alt). Every app but one supports an inline path; a library that only did alt-screen would fail 5/6.
2. **Immediate-mode cell grid** (codex/ratatui, opentui) vs **string-line components** (pi, omp, ink). Both work; the line model is simpler for scrollback commit and for SPARK (string arrays + width function).
3. Terminal quirks workarounds are pervasive and app-visible (omp `terminal-capabilities.ts` 1.6k lines; codex `terminal_program_status.rs`; gemini `shpool`): a capability database + probe is a core library asset, and that is `termicap`'s role.

## 9. Capabilities absent everywhere (or nearly)
- **i18n of UI strings**: none of the 5 source apps (opencode READMEs only). Low priority for harnesses.
- **Alt-screen-only design**: none; always optional.
- **Line-mode prompt libs** (clack/inquirer style): not used; every app hand-built composer + overlays — prompts are widgets inside the TUI, not stand-alone line prompts.
- **Pager** as external `less` pipe: none found; in-app overlays/transcript pagers instead.
- **Progress bars (multi)**: harnesses use spinners/status only; progress-bar widget only in omp.
- **Screen-reader mode**: only gemini-cli.
- **Sixel**: only codex (guarded, `transcript_image.rs:124`) and omp.
- Absence claims are limited to targeted search.

## 10. Library-provided vs app-level

| Must be library (reusable, many apps, testable/SPARK-able) | App-level |
|---|---|
| Raw mode, input decoding (CSI/SS3/kitty/mouse/paste), key model | Agent session logic, tool semantics, permission policy |
| Styled text model, colour downgrade, themes (semantic tokens), width/grapheme/wrap/truncate | Which theme, brand, splash, tips |
| Screen model + differential render + sync output + throttle with keystroke fast-path | Message/tool-cell widgets, status line content |
| Inline viewport + scrollback commit + resize re-render-from-source | Transcript data model |
| Editor core (buffer, cursor, undo, kill-ring, history, paste tokens, vim) | Slash/mention semantics, attachments |
| Popup/list/select/form widgets, fuzzy matcher | Mention providers (fd, git, LSP) |
| Markdown → styled lines (streaming-safe), diff renderer, **highlighter hook** | Highlight engine (syntect/tree-sitter) — out of scope, hook only |
| OSC 8/52/9/777/title/133, kitty/iTerm/sixel emit, terminal probe (DA1/DECRQM/OSC 10/11) | Notification policy |
| Process spawn + PTY (Unix pty, Windows ConPTY) + vt screen parser for child output | Tool orchestration |
| Signals: SIGWINCH/TSTP/CONT/INT, panic-safe terminal restore | — |
| TTY/CI/NO_COLOR gating helper | Mode selection flags (`-p`, `--json`) |
| Event-stream *encoding helpers* (JSONL writer) | Event schema (JSON data formats out of scope) |
| XDG/home/config path helpers, file logging | Config schema |

Insights for an Ada/SPARK suite:
1. **Line-oriented component model + pure differ is the sweet spot**: pi/omp prove a whole harness UI can sit on `render(width) -> lines` plus a diff and a 16–33 ms throttle (`pi tui.ts:617`, `omp frame-rate.ts`); that core is pure and SPARK-Gold-friendly, I/O boundary thin.
2. **Inline-with-scrollback + resize re-render from source is non-negotiable** (6/6) while alt-screen/mouse are optional; design the viewport layer first.
3. **Terminal knowledge is the long tail**: probes, multiplexer rules, Windows console modes, restore-on-exit and OSC families dominate the bug surface in every app; keep them in `termicap` + a small boundary layer, and put highlighter/JSON/HTTP behind hooks.

<!-- slice complete -->
