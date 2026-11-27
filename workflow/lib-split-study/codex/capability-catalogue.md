# Consolidated capability catalogue

104 normalized capabilities; proposed ownership, not an implementation checklist claiming
completion. Archetypes: **A** AI harness, **P** package manager, **C** infrastructure,
**I** interactive tools. Listed archetypes are plausible consumers derived from
archetype-requirements.md; they do not mean every inspected app uses the capability.

**Proof:** G = Gold candidate with explicit functional properties and AoRTE;
G* = Gold algorithm over trusted Unicode/string contracts; S = Silver candidate for
bounded orchestration; O = Ada/FFI or existing unproved implementation; H = external
callback/provider boundary. Combined labels split the pure model from execution.
These are feasibility judgments, not results of running GNATprove. The present Umwi
width/segmentation adapter remains Off, and most string backends trust Off bodies
(`../anystring/docs/proof-boundaries.md:49`). Gold callers cannot establish upstream
Unicode correctness by assuming it. See aclida-source-notes.md for proof properties.

**Scope:** in = implement terminal/UI/plumbing; hook = implement a typed integration
interface, with domain engine external. No network, JSON/YAML/TOML engine or syntax
highlighter is included. An evidence key points to provider/source examples below;
examples establish the underlying mechanism, not exhaustive implementation of every
word in the proposed capability (e.g. a bounded queue is a design requirement beyond
an observed unbounded queue). BR means owner-required with limited corpus evidence.

| ID | Capability | Owner layer | Providers / evidence | Archetypes | Proof | Platform concern | Scope |
|---|---|---|---|---|---|---|---|
| C001 | Unicode width policy | render | anystrings Width / Umwi [U] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C002 | Grapheme segmentation | render | anystrings Width / Umwi [U] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C003 | Storage-to-grapheme index mapping | render | anystrings Width / Umwi [U] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C004 | Column-safe clipping | render | anystrings Width / Umwi [U] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C005 | Ellipsis truncation | render | anystrings Width / Umwi [U] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C006 | Paragraph wrapping | render | Aclida.Reflow [F] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C007 | Tab expansion | render | Aclida.Reflow [F] | A P C I | G* | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C008 | Styled spans and composition | render | Aclida.Style / anstyle [S] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C009 | Style inheritance and themes | render | Aclida.Style / anstyle [S] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C010 | Color downsampling | render | termicap / Crossterm [T] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C011 | Hyperlink spans | render | Aclida.Style hyperlinks [H] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C012 | Literal-text ANSI sanitization | render | Aclida.Style / anstyle [S] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C013 | Incremental ANSI tokenization | render | Aclida.Style / anstyle [S] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C014 | Cell surfaces and wide continuations | render | Charm cellbuf / Ratatui [B] | A P C I | G | Width policy, UTF-8/UTF-16 indices; no OS calls | in |
| C015 | Measurement before allocation | layout | Rich / Spectre renderables [L] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C016 | Rectangular split and stack | layout | Rich / Spectre renderables [L] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C017 | Fixed min max fill constraints | layout | Ratatui layout/widgets [N] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C018 | Padding alignment borders | layout | Rich / Spectre renderables [L] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C019 | Responsive table columns | layout | Ratatui layout/widgets [N] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C020 | Tree and nested panels | layout | Ratatui layout/widgets [N] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C021 | Overlays and clipping | layout | Textual compositor [V] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C022 | Subcell chart geometry | layout | btop drawing [W] | A P C I | G | Tiny/zero screens; wide glyphs and ASCII fallback | in |
| C023 | Per-stream capability snapshot | terminal | termicap / Crossterm [T] | A P C I | O / G policy | POSIX termios/poll vs Win32 modes/records/VT | in |
| C024 | Explicit protocol negotiation | terminal | termicap / Crossterm [T] | A P C I | G/O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C025 | Raw and cooked mode lease | terminal | prompt-toolkit session/suspension [J] | A P C I | G/O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C026 | Cursor and alternate-screen modes | terminal | termicap / Crossterm [T] | A P C I | G/O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C027 | Key and modifier decoding | terminal | Crossterm events / Windows records [K] | A P C I | G parser / O transport | POSIX termios/poll vs Win32 modes/records/VT | in |
| C028 | Bracketed paste events | terminal | Crossterm events / Windows records [K] | A P C I | G parser / O transport | POSIX termios/poll vs Win32 modes/records/VT | in |
| C029 | Pointer and wheel events | terminal | Crossterm events / Windows records [K] | A P C I | G parser / O transport | POSIX termios/poll vs Win32 modes/records/VT | in |
| C030 | Focus events | terminal | Crossterm events / Windows records [K] | A P C I | G parser / O transport | POSIX termios/poll vs Win32 modes/records/VT | in |
| C031 | Resize events | terminal | Crossterm events / Windows records [K] | A P C I | G/O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C032 | Escape ambiguity timeout | terminal | Inquire / Clack prompt state [I] | A P C I | G parser / O transport | POSIX termios/poll vs Win32 modes/records/VT | in |
| C033 | Probe-response demultiplexing | terminal | Bubble Tea query routing / termicap probes [Q] | A P C I | G parser / O transport | POSIX termios/poll vs Win32 modes/records/VT | in |
| C034 | Partial writes and UTF boundary chunks | terminal | OpenTUI sessions/output [O] | A P C I | G/O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C035 | Read cancellation and wakeup | terminal | termicap / Crossterm [T] | A P C I | G lifecycle / O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C036 | Mode restoration after partial setup | terminal | OpenTUI sessions/output [O] | A P C I | G lifecycle / O | POSIX termios/poll vs Win32 modes/records/VT | in |
| C037 | Single presentation owner | runtime | OpenTUI sessions/output [O] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C038 | Bounded producer event queue | runtime | Urwid loop / Textual workers [R] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C039 | Deterministic step with injected time | runtime | Urwid loop / Textual workers [R] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C040 | Timers and refresh throttling | runtime | Urwid loop / Textual workers [R] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C041 | Cancellation and joined shutdown | runtime | Urwid loop / Textual workers [R] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C042 | Focus and modal routing | runtime | Urwid loop / Textual workers [R] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C043 | Dirty region and frame diff | runtime | Textual compositor [V] | A P C I | G | Resize source, slow sinks, suspend differences | in |
| C044 | Repaint after external writes | runtime | Charm cellbuf / Ratatui [B] | A P C I | G | Resize source, slow sinks, suspend differences | in |
| C045 | Append-only presentation | runtime | pnpm11 live reporting [M] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C046 | Inline live region and scrollback commit | runtime | pnpm11 live reporting [M] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C047 | Fullscreen presentation | runtime | termicap / Crossterm [T] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C048 | Suspend resume terminal handoff | runtime | prompt-toolkit session/suspension [J] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C049 | Capture logs above live display | runtime | indicatif / Rich progress [P] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C050 | Frame backpressure and completion | runtime | OpenTUI sessions/output [O] | A P C I | G/S/O | Resize source, slow sinks, suspend differences | in |
| C051 | Event replay and quiescence | runtime | lazygit testing/runtime [Z] | A P C I | G | Resize source, slow sinks, suspend differences | in |
| C052 | Multiline editable buffer | editor | Reedline / prompt-toolkit Buffer [E] | A P I | G/H | CRLF, IME, grapheme/word units | in |
| C053 | Grapheme cursor and selection | editor | Codex editor [C] | A P I | G/H | CRLF, IME, grapheme/word units | in |
| C054 | Undo redo history | editor | Reedline / prompt-toolkit Buffer [E] | A P I | G/H | CRLF, IME, grapheme/word units | in |
| C055 | Word motion and keymap contexts | editor | Codex editor [C] | A P I | G/H | CRLF, IME, grapheme/word units | in |
| C056 | Paste normalization and atomic placeholders | editor | opencode input / pi editor [X] | A P I | G/H | CRLF, IME, grapheme/word units | in |
| C057 | Completion and suggestion provider | editor | Reedline / prompt-toolkit Buffer [E] | A P I | G/H | CRLF, IME, grapheme/word units | hook |
| C058 | Persistent history provider | editor | Reedline / prompt-toolkit Buffer [E] | A P I | G model / H/O | CRLF, IME, grapheme/word units | hook |
| C059 | IME-aware submit and cursor anchor | editor | opencode input / pi editor [X] | A P I | G model / H/O | CRLF, IME, grapheme/word units | in |
| C060 | Scrollable document viewport | widgets | Ratatui layout/widgets [N] | A C I | G | Width/glyph fallback; input richness varies | in |
| C061 | Selectable lists and fuzzy ranking | widgets/editor algorithm | Bubbles list / nucleo-matcher [MATCH] | A C I | G | Width/glyph fallback; input richness varies | in |
| C062 | Interactive tables and tree navigation | widgets | Ratatui layout/widgets [N] | A C I | G | Width/glyph fallback; input richness varies | in |
| C063 | Status footer and help bindings | widgets | Reedline / prompt-toolkit Buffer [E] | A C I | G | Width/glyph fallback; input richness varies | in |
| C064 | Mouse hit testing and selection | widgets | btop drawing [W] | A C I | G | Width/glyph fallback; input richness varies | in |
| C065 | Meters sparklines charts | widgets | btop drawing [W] | A C I | G | Width/glyph fallback; input richness varies | in |
| C066 | Searchable large-data virtual view | widgets | pi Markdown / diff views [Y] | A C I | G | Width/glyph fallback; input richness varies | in |
| C067 | Typed text and numeric questions | prompts | Inquire / Clack prompt state [I] | A P C I | G/H/O | TTY availability, echo restoration, accessibility | in |
| C068 | Confirmation choices | prompts | Inquire / Clack prompt state [I] | A P C I | G/H/O | TTY availability, echo restoration, accessibility | in |
| C069 | Single and multiple selection | prompts | Inquire / Clack prompt state [I] | A P C I | G/H/O | TTY availability, echo restoration, accessibility | in |
| C070 | Masked or no-echo secret input | prompts | Inquire / Clack prompt state [I] | A P C I | G model / O runner | TTY availability, echo restoration, accessibility | in |
| C071 | Validation pending error submit states | prompts | Inquire / Clack prompt state [I] | A P C I | G/H/O | TTY availability, echo restoration, accessibility | in |
| C072 | Form navigation and defaults | prompts | Inquire / Clack prompt state [I] | A P C I | G/H/O | TTY availability, echo restoration, accessibility | in |
| C073 | Typed cancellation and interruption | prompts | Inquire / Clack prompt state [I] | A P C I | G/H/O | TTY availability, echo restoration, accessibility | in |
| C074 | Accessible sequential prompt runner | prompts | Huh accessible input / Questionary form [ACCESS] | A P C I | G model / O runner | TTY availability, echo restoration, accessibility | in |
| C075 | Determinate counters and percentages | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C076 | Indeterminate spinner frames | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C077 | Multiple task IDs and ordering | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C078 | Rate ETA elapsed byte units | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C079 | Delayed display and refresh cap | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C080 | Final leave clear fail abandon | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C081 | Log and prompt handoff | progress | pnpm11 live reporting [M] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C082 | Hidden-mode textual summaries | progress | indicatif / Rich progress [P] | P C A | G/S/O | Non-TTY/CI, log coexistence, slow writes | in |
| C083 | Streaming Markdown source model | document | Textual Markdown stream / Glamour [D] | A C I | G/H | Resize, chunk boundaries, untrusted text | in |
| C084 | Pending fragment finish and revision | document | Codex source-preserving stream [A] | A C I | G/H | Resize, chunk boundaries, untrusted text | in |
| C085 | Width-keyed document reflow cache | document | pi Markdown / diff views [Y] | A C I | G/H | Resize, chunk boundaries, untrusted text | in |
| C086 | Code block highlighting hook | document | pi Markdown / diff views [Y] | A C I | G spans / H | Resize, chunk boundaries, untrusted text | hook |
| C087 | Unified diff presentation | document | pi Markdown / diff views [Y] | A C I | G/H | Resize, chunk boundaries, untrusted text | in |
| C088 | Large patch and transcript virtualization | document | pi Markdown / diff views [Y] | A C I | G/H | Resize, chunk boundaries, untrusted text | in |
| C089 | Output policy quiet CI force choices | app | gh IOStreams [G] | A P C I | G/S/O/H | Windows paths/process groups/ConPTY vs POSIX | in |
| C090 | Machine record sink and ordered drain | app | pi / omp print sinks [MACHINE] | A P C I | G ordering / O drain | Windows paths/process groups/ConPTY vs POSIX | in |
| C091 | Structured logging and severity routing | app | Charm log [LOG] | A P C I | G/S/O/H | Windows paths/process groups/ConPTY vs POSIX | in |
| C092 | Config precedence and environment binding | app | Binding brief / existing provider seams [BR] | A P C I | G policy / H/O | Windows paths/process groups/ConPTY vs POSIX | in |
| C093 | XDG and platform application paths | app | Binding brief / existing provider seams [BR] | A P C I | G policy / H/O | Windows paths/process groups/ConPTY vs POSIX | in |
| C094 | Translation request and locale hook | app/common vocabulary | Aclida translation request [TRANSLATE] | A P C I | G policy / H/O | Locale/plural policy and environment | hook |
| C095 | Pipe child process lifecycle | app | Gemini child PTY / Charm ConPTY [PC] | A P C I | G lifecycle / O | Windows paths/process groups/ConPTY vs POSIX | in |
| C096 | PTY ConPTY spawn resize interrupt | app | Gemini child PTY / Charm ConPTY [PC] | A P C I | G lifecycle / O | Windows paths/process groups/ConPTY vs POSIX | in |
| C097 | Pager external editor handoff | app | gh IOStreams [G] | A P C I | G lifecycle / O | Windows paths/process groups/ConPTY vs POSIX | in |
| C098 | Signals and process cancellation mapping | app | Gemini child PTY / Charm ConPTY [PC] | A P C I | G lifecycle / O | Windows paths/process groups/ConPTY vs POSIX | in |
| C099 | External network byte-stream hook | app | Binding brief / existing provider seams [BR] | A P C I | G policy / H/O | Windows paths/process groups/ConPTY vs POSIX | hook |
| C100 | External data-format codec hook | app | Binding brief / existing provider seams [BR] | A P C I | G policy / H/O | Windows paths/process groups/ConPTY vs POSIX | hook |
| C101 | Command schemas subcommands typed values | cli | Aclida command and execution surface [CLI] | A P C I | G/S/O | argv/env encodings and shell conventions | in |
| C102 | Diagnostics help and exit outcomes | cli | Aclida command and execution surface [CLI] | A P C I | G/S/O | argv/env encodings and shell conventions | in |
| C103 | Shell completion and command IR | cli | Aclida completion/IR surface [IR] | A P C I | G/S/O | argv/env encodings and shell conventions | in |
| C104 | Offline documentation generation | docgen | Aclida docgen executable [DOC] | A P C I | G transforms / O tool | Schema/encoding portability | in |

## Evidence keys

All paths are relative to the Aclida repository; `../` names sibling checkouts.
The five reader slices retain additional provider comparisons, observed API shapes,
platform limitations and packaging evidence. Aliases below are local evidence keys,
not an assertion that libraries are source-compatible or versions form a tested closure.

| Key | Provider/example | Source anchors |
|---|---|---|
| MATCH | Bubbles list and pure nucleo matcher | `existing/tui-frameworks/go/bubbles/list/list.go:294`; `existing/tui-frameworks/rust/nucleo/matcher/src/lib.rs:16` |
| ACCESS | Huh stream-based accessible input; sequential Questionary form | `existing/tui-frameworks/go/huh/field_input.go:431`; `existing/tui-frameworks/python/questionary/questionary/form.py:23` |
| MACHINE | Ordered automation output and drain | `existing/cli-apps/pi-mono/packages/coding-agent/src/modes/print-mode.ts:80`; `existing/cli-apps/oh-my-pi/packages/coding-agent/src/modes/print-mode.ts:126` |
| TRANSLATE | Neutral translation request and locale seam | `libs/cli/src/aclida-cli-i18n.ads:118`; `libs/cli/src/aclida-cli-i18n.ads:310` |
| U | anystrings Width / Umwi | `../anystring/src/strings/standard/standard_width.ads:111`; `../umwi/src/umwi.ads:225` |
| S | Aclida.Style / anstyle | `libs/style/src/aclida-style.ads:225`; `existing/tui-frameworks/rust/anstyle/crates/anstyle/src/lib.rs:47` |
| F | Aclida.Reflow | `libs/reflow/src/aclida-reflow.ads:193`; `libs/reflow/src/aclida-reflow.adb:72` |
| H | Aclida.Style hyperlinks | `libs/style/src/aclida-style.ads:650` |
| B | Charm cellbuf / Ratatui | `existing/tui-frameworks/go/x/cellbuf/buffer.go:60`; `existing/layout-frameworks/ratatui/ratatui-core/src/terminal/buffers.rs:97` |
| L | Rich / Spectre renderables | `existing/layout-frameworks/rich/rich/layout.py:319`; `existing/layout-frameworks/spectre.console/src/Spectre.Console/Rendering/IRenderable.cs:6` |
| N | Ratatui layout/widgets | `existing/layout-frameworks/ratatui/ratatui-core/src/layout/layout.rs:10`; `existing/layout-frameworks/ratatui/ratatui-widgets/src/lib.rs:34` |
| V | Textual compositor | `existing/tui-frameworks/python/textual/src/textual/_compositor.py:1096` |
| T | termicap / Crossterm | `../termicap/src/termicap-capabilities.ads:160`; `existing/tui-frameworks/rust/crossterm/src/event.rs:3` |
| K | Crossterm events / Windows records | `existing/tui-frameworks/rust/crossterm/src/event.rs:234`; `existing/tui-frameworks/rust/crossterm/src/event/source/windows.rs:19` |
| Q | Bubble Tea query routing / termicap probes | `existing/tui-frameworks/go/bubbletea/tty.go:178`; `../termicap/src/termicap-osc.ads:128` |
| O | OpenTUI sessions/output | `existing/tui-frameworks/ts/opentui/packages/core/src/renderer.ts:1401`; `existing/tui-frameworks/ts/opentui/packages/native/src/renderer-output.zig:94` |
| R | Urwid loop / Textual workers | `existing/tui-frameworks/python/urwid/urwid/event_loop/main_loop.py:128`; `existing/tui-frameworks/python/textual/src/textual/worker.py:284` |
| J | prompt-toolkit session/suspension | `existing/tui-frameworks/python/python-prompt-toolkit/src/prompt_toolkit/application/run_in_terminal.py:59` |
| E | Reedline / prompt-toolkit Buffer | `existing/tui-frameworks/rust/reedline/src/core_editor/line_buffer.rs:14`; `existing/tui-frameworks/python/python-prompt-toolkit/src/prompt_toolkit/buffer.py:196` |
| I | Inquire / Clack prompt state | `existing/tui-frameworks/rust/inquire/inquire/src/prompts/prompt.rs:118`; `existing/tui-frameworks/ts/clack/packages/core/src/prompts/prompt.ts:228` |
| P | indicatif / Rich progress | `existing/tui-frameworks/rust/indicatif/src/multi.rs:150`; `existing/layout-frameworks/rich/rich/progress.py:1061` |
| D | Textual Markdown stream / Glamour | `existing/tui-frameworks/python/textual/src/textual/widgets/_markdown.py:41`; `existing/tui-frameworks/go/glamour/glamour.go:245` |
| A | Codex source-preserving stream | `existing/cli-apps/codex/codex-rs/tui/src/streaming/controller.rs:590` |
| C | Codex editor | `existing/cli-apps/codex/codex-rs/tui/src/bottom_pane/textarea.rs:1` |
| X | opencode input / pi editor | `existing/cli-apps/opencode/packages/tui/src/component/prompt/index.tsx:1793`; `existing/cli-apps/pi-mono/packages/tui/src/components/editor.ts:31` |
| M | pnpm11 live reporting | `existing/cli-apps/pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:37` |
| Y | pi Markdown / diff views | `existing/cli-apps/pi-mono/packages/tui/src/components/markdown.ts:368`; `existing/cli-apps/opencode/packages/tui/src/component/patch-diff.tsx:37` |
| Z | lazygit testing/runtime | `existing/cli-apps/lazygit/pkg/gocui/tcell_driver.go:322`; `existing/cli-apps/lazygit/pkg/gocui/gui.go:360` |
| G | gh IOStreams | `existing/cli-apps/cli/pkg/iostreams/iostreams.go:182` |
| W | btop drawing | `existing/cli-apps/btop/src/btop_draw.cpp:398` |
| PC | Gemini child PTY / Charm ConPTY | `existing/cli-apps/gemini-cli/packages/core/src/services/shellExecutionService.ts:466`; `existing/tui-frameworks/go/x/conpty/conpty_windows.go:200` |
| LOG | Charm log | `existing/tui-frameworks/go/log/logger.go:25` |
| BR | Binding brief / existing provider seams | `workflow/lib-split-study/BRIEF.md:24`; `libs/cli/src/aclida-cli-value_providers.ads:311` |
| CLI | Aclida command and execution surface | `libs/cli/src/aclida-cli-command.ads:59`; `libs/cli/src/aclida-cli-execution.ads:1` |
| IR | Aclida completion/IR surface | `libs/cli/src/aclida-cli-command-serialization.ads:1`; `libs/cli/src/aclida-cli-completion.ads:1` |
| DOC | Aclida docgen executable | `libs/docgen/aclida_docgen.gpr:14` |

## Functional and boundary obligations

- C001–C014: distinguish storage offsets, code points, graphemes and cells. Validate
  cluster metadata before trusting bounds; sanitize external text separately from
  trusted terminal commands. A wide cell's continuation cannot outlive its leading cell.
- C015–C022: measurement precedes allocation; overflow/infeasible minima have explicit
  outcomes. Gold proves budget/clipping properties under a stated width model, not
  that a physical terminal/font renders that model identically.
- C023–C036: partial input always advances or waits with a bounded timeout/buffer.
  Detection stays with termicap; input parsing, mode changes and I/O ownership need
  session coordination. Restore once after partial setup and report failed restoration.
- C037–C051: one mutation/presentation owner; bounded admission and generation IDs;
  lossless keys/text deltas/records, coalescible resize/progress/latest snapshots.
  Full redraw after screen switch, write failure or external output invalidates history.
- C052–C074: edits preserve selection/undo invariants. Callbacks and persistence are
  narrow Off adapters. Masking is not a guarantee of secret zeroization: String_Type
  may copy/allocate; that policy requires an owner decision in open-questions.md.
- C075–C088: inject time, preserve final outcomes and source text. Streaming Markdown
  may revise earlier blocks; expose bounded work budgets and retained-source windows.
  Highlighting consumes/returns spans through a hook. Diff presentation does not imply
  a general patch-application or repository engine.
- C089–C104: config merge precedence is in scope, format codecs are not. XDG policy
  needs a Windows counterpart. Translation requests are in scope, a gettext/catalogue
  engine is a hook. Machine output receives already encoded complete records and keeps
  diagnostics on a separate sink. CLI handlers still use captured handles.

C091–C094 have weaker cross-app evidence than rendering and input: logging is evidenced
by Charm log, translation/config seams by Aclida, while platform paths are explicitly
brief-required and need detailed follow-up. Do not turn missing corpus coverage into
an implementation-absence claim.

## Explicit exclusions

Network/HTTP/SSH and domain authorization/tool protocols stay external to C099.
General JSON/YAML/TOML, jq and template engines stay external to C100. Syntax grammars
and highlighters stay external to C086. Audio/video/image codecs, system metrics, Git,
container clients and Kubernetes data models are not required by this proposal.
Terminal graphics/clipboard payload APIs can be optional protocol children later;
capability detection in termicap does not establish payload transport. They must not
block the text-first phased build. Markdown terminal document handling itself is in
scope; its supported grammar and parser strategy are an explicit decision.

