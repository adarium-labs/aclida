# AI harness applications: source evidence for the library split

Study date: 2026-11-21. Slice: `apps-ai-harness`. Status: complete.

## Scope and evidence discipline

The study brief and corpus manifest were read in full before source exploration. Only the assigned Codex-track slice is written. No application code, other track, builds, proofs, commits, or other worktrees are involved.

All paths below are relative to `existing/cli-apps/`. A source citation such as `codex/codex-rs/tui/src/tui.rs:505-515` means the local reference checkout, not Aclida's implementation. Ranges identify inspected evidence windows. Evidence-index identifiers are shorthand for the exact paths and lines in that index. Source observations describe this snapshot; they are not claims about released versions or successful execution on every OS. Criticality and frequency are **analytical inferences**, not telemetry: **core** means essential to the indicated interaction; **support** means conditional or convenience; **hot** means streaming/input/render path, **turn** means normally once or several times per turn, **occasional** means mode transitions/setup/user actions.

The manifest lists all five assigned applications as present. Their pinned revisions are: Codex `1145028ae47e8119955323d38ce34122d418f951`; opencode `ba5bbef82c9fc27e033a12ca50657f4ec8d629da`; pi-mono `780bf31fcaeb252fa9b68df3964c735eae75bde3`; oh-my-pi `517aaf00c435bd8be15684a7991928a24a5f82a8`; gemini-cli `eecccfcd5aff25de5e78135ca20f7abe3f566955` (manifest evidence: `existing/tui-frameworks/MANIFEST.md:51-55`). All five have substantive implementation evidence below. No Claude Code source checkout or documentation was inspected. **Memory only, unverified:** Claude Code is another candidate for streaming conversations and approval-oriented interaction; it supplies no evidence or capability counts in this slice.

## Codex

### Actual stack, API shape, runtime, and separation

Codex's TUI directly uses Crossterm input/mode handling and Ratatui layout/text/backend abstractions, with an application-specific terminal wrapper rather than delegating the whole interaction to stock widgets (`codex/codex-rs/tui/src/tui.rs:1-109`; C1). The TUI crate explicitly enables Crossterm bracketed-paste/event-stream features and Ratatui dependencies (`codex/codex-rs/tui/Cargo.toml:85-103`). Its streaming presentation accepts source deltas, emits history cells on ticks, retains an unfinished live tail, and can repair scrollback after completion (C3). The UI event stream maps key, resize, paste, focus, and mouse input into application events (C2).

This is evidence for distinct event/mode, render/viewport, document, editor, and application-policy layers, **not** evidence that each must be a separate distributable crate. `StreamController::push`, `finalize`, `on_commit_tick_batch`, `set_width`, and `source_snapshot` expose a useful state-machine API shape (C3). Tokio broadcast/stream integration appears at the TUI boundary (`codex/codex-rs/tui/src/tui.rs:40-41`); a complete scheduling/thread-count audit was not performed.

| ID | Observed capability / UX | Importance and recurrence (inference) | Evidence |
|---|---|---|---|
| C01 | Refuse interactive initialization when either stdin or stdout lacks a terminal | core / startup | C1, lines 505-511 |
| C02 | Query cursor position, default colors, keyboard enhancement; tolerate failed probes | core / startup | C1, lines 526-599 |
| C03 | Normalized key events | core / hot | C2, lines 278-295 |
| C04 | Resize propagation and new screen size | core / occasional | C2, lines 297-302 |
| C05 | Bracketed paste becomes a separate event | core / occasional | C2, line 304 |
| C06 | Focus gained/lost and pointer events | support / hot when enabled | C2, lines 305-315 |
| C07 | Incremental Markdown source ingestion | core / hot | C3, lines 629-631 |
| C08 | Bounded batch of committed stream lines per tick | core / hot | C3, lines 647-658 |
| C09 | Preserve raw source and pending unterminated text | core / turn | C3, lines 633-644, 687-695 |
| C10 | Reflow earlier output when late reference definitions alter interpretation | core / turn | C3, lines 697-713 |
| C11 | Update stream width after resizing | core / occasional | C3, lines 602-606, 720-722 |
| C12 | Multiline editor with visual-row and grapheme-aware selection | core / hot | C4, lines 1-21 |
| C13 | Vim mode, keymap contexts, characterwise/linewise kill-buffer distinctions | support / hot | C4, lines 195-198, 323-425 |
| C14 | Queue approval requests; typed command/file/permission decisions | core for protected operations / turn | C5, lines 200-223, 347-379 |
| C15 | Explicit cancellation of current approval | core / occasional | C5, lines 522-545 |
| C16 | Diff line numbers, gutter signs, terminal-theme backgrounds, highlighter integration | core for reviewing edits / turn | C6, lines 1-33 |
| C17 | Alternative screen ownership and scrollback insertion are separate operations | core / turn | C1, lines 847-930, 1165-1282 |
| C18 | Async terminal handoff with restoration around external work | core for terminal borrowing / occasional | C1, lines 1022-1115 |
| C19 | JSONL processor is distinct from human-output processor | core in automation / every event | C7, lines 979-985; C7, lines 1-3 |
| C20 | Windows VT output console-mode enabling | core on Windows / startup | C1, lines 1713-1753 |

**Copy / pitfall (inference):** own a terminal session through a lifecycle object; keep source text separate from painted history. An append-only stream renderer cannot correctly handle late Markdown reference definitions. A width change must reach the active stream as well as finalized cells (C3). Approval widgets should return typed decisions while application code owns authorization semantics (C5).

## opencode

### Actual stack and runtime boundary

The snapshot uses `@opentui/core` rendering and `@opentui/solid` composition in the CLI timeline, and the TUI creates a `CliRenderer` with Kitty keyboard, mouse policy, target FPS, and scoped release (O1, O2). The CLI frontend entry is now under `packages/cli`, the interactive application under `packages/tui`; assuming the older `packages/opencode/src` layout would miss this source (`opencode/packages/cli/src/mini.ts:1-7,34-40`). Source-backed package separation here is client/CLI host versus TUI frontend, not just parser versus widgets.

The timeline has both a non-TTY line writer and an interactive split-footer renderer. It serializes writes, waits for renderer idleness, and releases signal handlers on close (O2). The full TUI uses Effect scoped acquire/release and Solid composition (O1; `opencode/packages/tui/src/app.tsx:250-305`). This supports a single owner of terminal state with asynchronous events and explicit resource finalization; native renderer internals and actual worker count were not audited.

| ID | Observed capability / UX | Importance and recurrence (inference) | Evidence |
|---|---|---|---|
| O01 | Configurable mouse, Kitty keyboard and rendering cadence | core / startup and hot | O1, lines 252-264 |
| O02 | Renderer reuse across handoff and scoped destruction | core / occasional | O1, lines 265-289 |
| O03 | Clipboard resource acquisition/disposal | support / occasional | O1, lines 293-298 |
| O04 | Static line output when either input or output is not a TTY | core / automation | O2, lines 119-159 |
| O05 | Split footer plus persistent terminal scrollback | core for timeline / hot | O2, lines 168-180, 191-204 |
| O06 | Capture external stdout while timeline owns terminal | core / concurrent output | O2, lines 175-179 |
| O07 | Signal cancellation and idempotent close that awaits active write | core / occasional | O2, lines 112-117, 141-148, 211-223 |
| O08 | Recover keyboard input from controlling terminal while stdin is piped | core for piped interactive input / startup | O3, lines 92-113; `opencode/packages/cli/src/mini.ts:34-40` |
| O09 | Multiline textarea with bounded height and autocomplete updates | core / hot | O4, lines 1770-1786 |
| O10 | Defer submit to let IME composition settle | core for affected input / submit | O4, lines 1793-1797 |
| O11 | Normalize CRLF and CR paste at boundary; suppress duplicate asynchronous default paste | core / paste | O4, lines 1799-1821 |
| O12 | Expand tracked paste placeholders when copying selected input | support / copy | O4, lines 1823-1836 |
| O13 | Persistent prompt history navigation and submission records | core / turn | O5, lines 366, 1036-1089, 1189, 1316 |
| O14 | Stream-aware Markdown/code nodes; source set before final streaming state | core / hot | O6, lines 111-139, 200-218 |
| O15 | Collapsible reasoning using pointer interaction | support / turn | O6, lines 44-98 |
| O16 | Approval once / always / reject, with reject-message stage | core for protected operations / turn | O7, lines 113-156, 232-256 |
| O17 | Machine event records include type/time/session and streamed text suffix | core / automation | O8, lines 368-371, 391-407 |
| O18 | Non-TTY human text avoids interactive block presentation | core / automation | O8, lines 408-412 |
| O19 | Diff hunk gutters align across sections; large added patches use virtual chunks | core for large edit review / turn | O9, lines 37-108 |

**Platform evidence:** input fallback uses `CONIN$` on Windows and `/dev/tty` elsewhere (O3); paste explicitly handles ConPTY/Windows Terminal CR behavior and empty image-only pastes (O4, lines 1805-1814). This verifies adaptation code, not Windows functional correctness. **Copy / pitfall (inference):** terminal device input and pipeline input must be independently selectable; a stable footer plus durable scrollback is a first-class presentation mode. Effect's resource discipline is more important to copy than its language-specific API.

## pi-mono

### Actual stack, API, and renderer modes

The agent imports its own `@earendil-works/pi-tui`: `ProcessTerminal`, `TuiAltScreen`, and `TuiMainScreen`. A composition root chooses regular or fullscreen presentation while sharing a terminal interface (P1). `Component` exposes `render(width)`, optional keyboard/mouse handlers, and invalidation (P2). The agent constructs container/editor/footer composition and subscribes to message/tool events (P5). The TUI schedules frames through next-tick callbacks and a render timer; user-triggered immediate rendering can preempt that timer (P3). This is substantive implementation evidence for an application-owned event loop rather than a requirement for one task per widget.

| ID | Observed capability / UX | Importance and recurrence (inference) | Evidence |
|---|---|---|---|
| P01 | Same application selects regular transcript or fullscreen renderer | core / startup | P1, lines 18-49 |
| P02 | Fullscreen transcript search, jump-to-latest, URL opening, wheel policy, copy selection | support / navigation | P1, lines 24-46 |
| P03 | Width-driven component rendering and explicit invalidation | core / hot | P2, lines 124-154 |
| P04 | Optional key-release delivery and focused viewport-key capture | support / hot | P2, lines 138-148 |
| P05 | Coalesce render requests; immediate input render preempts throttling | core / hot | P3, lines 1152-1209 |
| P06 | Synchronized output brackets full and differential paints | core / hot | P4, lines 282-307, 407-440, 464-572 |
| P07 | Streaming assistant component updates without replacing the whole conversation model | core / hot | P5, lines 3699-3718 |
| P08 | Tool widgets track arguments, partial result, final error/duration, expansion | core / tool event | P5, lines 3720-3747, 3797-3839 |
| P09 | Delay edit diff computation until tool arguments are complete | core for edit preview / turn | P5, lines 3778-3782 |
| P10 | Editor stores paste registry alongside undo snapshot and treats paste markers atomically | core / edit | P6, lines 31-54, 225-229 |
| P11 | Autocomplete provider and selectable autocomplete list | core / edit | P6, lines 328-334 |
| P12 | Markdown cache keyed by width/source blocks, with highlighter callback | core / hot; highlighter is hook | P7, lines 278, 368-452, 640-645 |
| P13 | Raw-mode save/restore responsibility and resize listener at terminal boundary | core / lifecycle | P8, lines 207-238; terminal stop state at P3, lines 1135-1140 |
| P14 | Buffer fragmented/batched input; negotiate Kitty with modifyOtherKeys fallback | core / input | P8, lines 240-305 |
| P15 | Windows VT input enabled after raw mode, preserving modifier sequences | core on Windows / startup | P8, lines 229-237 |
| P16 | JSON stream subscription waits for stdout backpressure | core / automation | P9, lines 80-95 |
| P17 | Text mode emits final assistant text; errors and truncated responses affect exit status | core / automation | P9, lines 145-164 |
| P18 | SIGTERM/SIGHUP disposal, repeated-signal escape, stdout flush on completion | core / shutdown | P9, lines 55-70, 172-179 |
| P19 | Stream process output through sanitization, bounded rolling memory, overflow file | core / tool output | P10, lines 48-113 |

**Notable API / pitfall (inference):** regular and fullscreen renderers can share document components without conflating shell scrollback with a viewport. A Markdown highlighter callback is directly compatible with the brief's syntax-highlighting exclusion (P7). Process output needs incremental decoding and incomplete-ANSI retention across chunk boundaries before sanitization (P10, lines 73-79,108-118). A request-render throttle is insufficient unless expensive per-event model work is also bounded; compare omp below.

## oh-my-pi (omp)

### Actual stack and source-backed boundaries

The application uses its own `@oh-my-pi/pi-tui` components, including the prompt editor, Markdown, and overlay modules (`oh-my-pi/packages/coding-agent/src/modes/interactive-mode.ts:14-15,314-321`; `oh-my-pi/packages/coding-agent/src/modes/controllers/command-controller.ts:18,55-66,307-308`). The TUI contains its own differential rendering/overlay machinery and terminal backend (M1, M2). Its reusable Composer constructs the TUI, defaults to ProcessTerminal, installs a frame provider, and configures a CustomEditor; the agent accepts an injected Composer or creates one and shares its UI/editor (`oh-my-pi/packages/tui/src/prompt/composer.ts:301-324`; `oh-my-pi/packages/coding-agent/src/modes/interactive-mode.ts:2317-2355`). These are source observations; similarity of names with pi-mono does not prove identical architecture or behavior.

The event controller coalesces cumulative assistant updates over 33 ms **before** rebuilding presentation state; it serializes dispatch and separately requests component rendering. It preserves every speech delta before coalescing and avoids double pacing when the terminal already paces native Markdown (M3). This is an application/runtime policy boundary above the render cadence. The print mode independently serializes stdout and waits during shutdown (M4).

| ID | Observed capability / UX | Importance and recurrence (inference) | Evidence |
|---|---|---|---|
| M01 | Custom differential paint and overlays with scoped pointer reporting | core / hot | M1, lines 90-111, 154-188, 477-517 |
| M02 | Fullscreen overlays borrow alternate screen without replacing history | support / navigation | M1, lines 154-161, 509-517 |
| M03 | Coalesce cumulative model snapshots before costly handler work | core / hot | M3, lines 365-388 |
| M04 | Serialize async event dispatch | core / hot | M3, lines 378-382 |
| M05 | Keep speech delivery lossless while coalescing visual snapshots | support / hot; speech engine outside scope | M3, lines 371-387 |
| M06 | Component-specific render invalidation and smooth-stream extension policy | core / hot | M3, lines 420-435 |
| M07 | Tool previews can arrive before their component; retain pending preview | core / tool event | M3, lines 448-454 |
| M08 | Markdown command reports and keyboard-shortcut/tool inventory panels | support / command | M5, lines 307-308, 974-996 |
| M09 | Serialized JSON/text stdout waits on each write callback | core / automation | M4, lines 126-152 |
| M10 | Dispose session before draining final machine events | core / shutdown | M4, lines 161-179 |
| M11 | Independent stderr queue handles drain/error/close | core / diagnostics | M4, lines 237-260 |
| M12 | Emergency terminal restore independent of ordinary backend lifetime | core / failure | M2, lines 382-421 |
| M13 | ConPTY writes bounded in encoded UTF-8 bytes | core on affected Windows terminals / paint | M2, lines 130-182 |
| M14 | Chunking prefers row boundaries and preserves non-BMP characters | core on affected Windows terminals / large paint | M2, lines 160-175, 188-200 |
| M15 | Composer configures IME-safe cursor, terminal cursor, autocomplete and scrollback resize | core / startup and edit | M6, lines 311-324 |
| M16 | PTY input and pipe input differ in Enter encoding; pipe writes await drain | core / process input | M7, lines 752-761 |
| M17 | Windows PTY interrupt is Ctrl-C input; other signals kill PTY; non-Windows uses process-tree signals | core / process cancellation | M7, lines 763-771 |
| M18 | Parse grouped edit-tool output into per-file unified diff nodes for native presentation | support / edit preview; native host is hook | M8, lines 120-160 |

**Platform caveat:** the ConPTY threshold and named host symptoms in source comments are upstream observations, not measurements reproduced by this study. The inspected implementation sets a 16 KiB cap and checks UTF-8 byte length; treating character count as the transport bound would invalidate that policy (M2). **Copy / pitfall (inference):** output framing, write completion, and failure restoration belong below widgets. Speech/native-terminal semantics should enter through hooks, not become mandatory dependencies of a common editor or reflow crate.

## Gemini CLI

### Actual stack and lifecycle

Gemini starts Ink with React providers for input, pointer, terminal, scroll, overflow, session statistics, and Vim mode; it installs a cached width function and its own console capture (G1). The interactive entry sets explicit policies for alternate buffer, incremental rendering, mouse, synchronized output, optional render process, and screen readers (G1). Thus "uses Ink" does not eliminate application-level terminal policy. The shell execution service imports `@lydell/node-pty` and `@xterm/headless` and can fall back to ordinary child processes (G5). This is a separate subprocess-terminal concern from painting Gemini's own interface.

| ID | Observed capability / UX | Importance and recurrence (inference) | Evidence |
|---|---|---|---|
| G01 | Cached display-width function installed into renderer | core / hot | G1, lines 68-69 |
| G02 | Screen-reader policy avoids alternate buffer | core for accessibility / startup | G1, lines 70-78 |
| G03 | Mouse events enabled only with alternate buffer, with cleanup | support / lifecycle | G1, lines 78-84 |
| G04 | Capture console messages into application feedback | core for coherent output / runtime | G1, lines 94-100 |
| G05 | Windows disables synchronized output except under tmux | core platform policy / startup | G1, lines 102-104 |
| G06 | Key matcher configuration and Kitty keyboard negotiation | core / input | G1, lines 86-89, 109-116 |
| G07 | Scroll and overflow providers separate viewport concerns | core / navigation | G1, lines 117-133 |
| G08 | Instrument slow frames; choose incremental / render-process policies | support / hot | G1, lines 159-175 |
| G09 | Line-wrap policy takes ambiguous-width characters into account | core / layout | G1, lines 180-189 |
| G10 | Markdown includes fenced code and tables, not just ANSI text | core / response | G2, lines 68-99, 125-161 |
| G11 | Confirmation can show diffs and return once/always/save/cancel/editor outcomes | core for protected edits / turn | G3, lines 11,169,288-323 |
| G12 | Structured text buffer supports undo/redo and paste placeholders | core / edit | G4, lines 40-51,1558-1592,2466-2498 |
| G13 | Unicode word boundaries use Intl.Segmenter and script-aware navigation | core for multilingual editing / hot | G4, lines 74-107,139-227,370 |
| G14 | PTY execution accepts cwd, stream callback, cancellation and terminal config | core / subprocess | G5, lines 466-493 |
| G15 | Fall back from unavailable/failing PTY to child_process | core / subprocess | G5, lines 483-508 |
| G16 | Bound captured command output by retaining tail | core / subprocess output | G5, lines 511-538 |
| G17 | Separate text / JSON / stream-JSON output formats | core / automation | G6, lines 124-125,394-398; G7, lines 271-276 |
| G18 | Human warnings/errors/cancellation use stderr | core / automation | G6, lines 110-118,152-171,461-462,497-498 |
| G19 | Strip ANSI from model text by default; raw-output settings explicitly bypass that | core / automation | G6, lines 382-398 |

**Platform details:** shell service contains Windows ConPTY codepage handling and lifecycle workarounds for delayed PTY exit and resize (`gemini-cli/packages/core/src/services/shellExecutionService.ts:107-119,175-191`). These comments and implementation locations establish platform-specific branches, not a full validation of their correctness. **Copy / pitfall (inference):** accessibility changes presentation mode and line-wrap behavior; it cannot be reduced to a color theme. Running a child terminal with VT semantics may require terminal emulation even when the host UI uses a higher-level widget library (G5, imports at lines 16,25).

## Cross-application capability and split implications

The tables above deliberately separate small capabilities (95 application-local entries; duplicates are intentional) so the consolidated catalogue can normalize them instead of retaining broad items such as "TUI support". The following are **recommendations/inferences derived from the cited application evidence**, not observations of current Aclida coverage.

1. **Pure text/document core:** source text, styled spans, display widths, grapheme boundaries, reflow, Markdown document state, table layout, diff presentation, safe truncation. Preserve source separately from rendered rows. Evidence: C07-C11, C16, P10-P12, G09-G13. Syntax highlighting remains a callback (P12); general JSON serialization is outside scope although safe transport framing is inside.
2. **Editor state:** multiline text, undo/redo, atomic paste attachments, selection, keymap contexts, history/completion interfaces. Keep application slash-command meaning and authorization decisions above it. Evidence: C12-C15, O09-O16, P10-P11, G11-G13.
3. **Terminal I/O boundary:** terminal-device ownership, raw mode, query/reply routing, keyboard protocol negotiation, pointer/focus/resize, mode restoration, OS console bindings and bounded writes. Capability detection should remain behind fixed `termicap`; runtime negotiation and session lifetime require more than detection. Evidence: C01-C06/C20, O03/O07-O11, P13-P15, M12-M14, G02-G06.
4. **Render/runtime layer:** regular scrollback, split-footer and alternate-screen modes; compositing, dirty tracking, throttled frames, synchronized writes, viewport/scroll state, focus/overlay routing. Evidence: C17, O05-O06, P01-P06, M01-M04, G07-G08. Do not force full-screen mode on every interactive app.
5. **Application plumbing:** ordered output sinks with backpressure, human/machine channel separation, cancellation/exit status, resource finalization, subprocess pipe/PTY control. Evidence: C18-C19, O04/O07/O17-O18, P16-P19, M09-M11, G14-G18. The JSON encoding is an external adapter; the invariant "one complete record, ordered and drained before exit" is reusable infrastructure.
6. **Higher-level reusable components:** choice/confirmation forms, scrolling document viewer, search/completion picker, status/footer, collapsible process output, diff viewer. Evidence: C14-C16, O05/O13-O16, P02/P08, G10-G12. Approval policy and agent tool protocols remain application-owned; they are not terminal-library responsibilities.

```mermaid
flowchart TD
    App[Harness policy and tool protocols] --> Widgets[Editors prompts document viewers]
    App --> Plumbing[Output sinks cancellation subprocess orchestration]
    Widgets --> Documents[Text models Markdown diff presentation]
    Widgets --> Runtime[Event routing focus render scheduling]
    Documents --> Pure[Width reflow layout styled spans]
    Runtime --> Pure
    Runtime --> Terminal[Terminal session and OS boundary]
    Plumbing --> Terminal
    Terminal --> Detection[termicap detection]
    Documents -.-> Highlight[External highlighting hook]
    Plumbing -.-> Formats[External JSON encoder adapter]
```

This diagram describes dependency direction, not a final crate count. **Granularity inference:** pi's shared terminal interface across two renderers (P1), opencode's CLI/TUI separation (O1-O3), and Gemini's separate shell service (G5) favor independently usable lower layers. They do not establish that splitting every widget into an Alire crate is cost-effective. A credible alternative is a single optional interaction crate containing runtime plus widgets over pure text/layout crates, with a separate OS/process boundary. The final track synthesis must weigh release/proof cost; these applications alone do not settle it.

### SPARK and concurrency posture (proposals)

Pure editor transforms, undo state, stream-document state, key/escape parsers, width/layout arithmetic, focus transitions, and render-diff models are candidates for SPARK Gold/AoRTE. Boundary contracts must bound text, rows, event queues, pending escape sequences, write buffers, and history; copying an unbounded JS array or transcript into Ada would not establish boundedness. Codecs, filesystem/session persistence, native console/PTY calls and callbacks are boundary Ada with documented `SPARK_Mode => Off`. This is feasibility analysis, not proof evidence.

Use a single owner for terminal state and deterministic event dispatch. Protected queues can connect Ada producer tasks for child output, timers, or blocking OS input to that owner. Pure scheduling and coalescing policy should be testable independently of OS tasks. Do not coalesce ordered text deltas or machine records as though they were cumulative snapshots: omp's snapshot coalescer explicitly depends on cumulative-message semantics (M3); Codex's delta API and pi's output backpressure expose different contracts (C3, P9). Tasking versus a single-thread backend is an implementation choice at the runtime/I/O seam, not a property each widget should decide.

### Platform and safety requirements exposed by the corpus

| Concern | Concrete requirement inferred from evidence |
|---|---|
| Linux/macOS controlling terminal | Separate `/dev/tty` interaction from piped stdin; recover dimensions and state on resume (O3, P8:225-227). |
| Windows input | Support `CONIN$`, preserve VT modifier input after raw-mode changes, normalize pasted CR/CRLF (O3, P8:229-237, O4:1805-1808). |
| Windows output | Enable console VT processing and bound large paints in UTF-8 bytes (C1:1713-1753, M2:130-182). |
| Windows subprocesses | Treat ConPTY exit, resize and codepage as independent lifecycle concerns (G5:107-119,175-191). |
| Multiplexers / capabilities | Query failures need defaults; synchronization policy can vary by Windows/tmux; capabilities are not just OS names (C1:536-558, G1:102-104). |
| Untrusted terminal output | Decode across chunks and sanitize tool output before displaying; preserve trusted renderer control sequences separately (P10:73-113). |
| Pipes / CI | Provide terminal-free output path and machine transport; do not infer all CI behavior solely from `isTTY` (C7, O2, O8, P9, M4, G6). Explicit `CI` environment precedence was not verified. |
| Accessibility | Offer a presentation policy that avoids harmful alternate-buffer wrapping and pointer assumptions (G1:70-84). |

## Evidence index

Every index entry points to a source file inspected via line windows, structure extraction, or bounded content search. The line intervals are locators for the claims above, not a statement that the whole repository was audited.

| Key | Repository/path:lines |
|---|---|
| C1 | `codex/codex-rs/tui/src/tui.rs:1-109,505-628,847-930,1022-1115,1165-1282,1713-1758` |
| C2 | `codex/codex-rs/tui/src/tui/event_stream.rs:278-315` |
| C3 | `codex/codex-rs/tui/src/streaming/controller.rs:590-740` |
| C4 | `codex/codex-rs/tui/src/bottom_pane/textarea.rs:1-21,195-198,323-425` |
| C5 | `codex/codex-rs/tui/src/bottom_pane/approval_overlay.rs:200-223,347-379,522-545` |
| C6 | `codex/codex-rs/tui/src/diff_render.rs:1-33` |
| C7 | `codex/codex-rs/exec/src/lib.rs:1-3,979-985` |
| O1 | `opencode/packages/tui/src/app.tsx:250-305` |
| O2 | `opencode/packages/cli/src/ui/timeline.tsx:110-243` |
| O3 | `opencode/packages/cli/src/mini-host.ts:88-126` |
| O4 | `opencode/packages/tui/src/component/prompt/index.tsx:1760-1840` |
| O5 | `opencode/packages/tui/src/component/prompt/index.tsx:366,1036-1089,1189,1316` |
| O6 | `opencode/packages/tui/src/routes/session/message-parts.tsx:44-139,200-218` |
| O7 | `opencode/packages/tui/src/routes/session/permission.tsx:113-156,232-256` |
| O8 | `opencode/packages/cli/src/run/noninteractive.ts:361-412` |
| O9 | `opencode/packages/tui/src/component/patch-diff.tsx:37-108` |
| P1 | `pi-mono/packages/coding-agent/src/modes/interactive/tui-renderer.ts:1-49` |
| P2 | `pi-mono/packages/tui/src/tui.ts:124-154` |
| P3 | `pi-mono/packages/tui/src/tui.ts:1135-1211` |
| P4 | `pi-mono/packages/tui/src/tui-main-screen.ts:250-307,407-440,464-572` |
| P5 | `pi-mono/packages/coding-agent/src/modes/interactive/interactive-mode.ts:687-740,3690-3850` |
| P6 | `pi-mono/packages/tui/src/components/editor.ts:31-54,225-229,328-334` |
| P7 | `pi-mono/packages/tui/src/components/markdown.ts:264-278,368-452,640-645` |
| P8 | `pi-mono/packages/tui/src/terminal.ts:207-310` |
| P9 | `pi-mono/packages/coding-agent/src/modes/print-mode.ts:34-181` |
| P10 | `pi-mono/packages/coding-agent/src/core/bash-executor.ts:48-125` |
| M1 | `oh-my-pi/packages/tui/src/tui.ts:90-111,154-188,477-517` |
| M2 | `oh-my-pi/packages/tui/src/terminal.ts:130-200,382-421` |
| M3 | `oh-my-pi/packages/coding-agent/src/modes/controllers/event-controller.ts:365-470` |
| M4 | `oh-my-pi/packages/coding-agent/src/modes/print-mode.ts:126-260` |
| M5 | `oh-my-pi/packages/coding-agent/src/modes/controllers/command-controller.ts:307-308,974-996` |
| M6 | `oh-my-pi/packages/tui/src/prompt/composer.ts:301-324` |
| M7 | `oh-my-pi/packages/coding-agent/src/daemon/units.ts:741-773` |
| M8 | `oh-my-pi/packages/tui/src/tools/ast-edit.ts:120-160` |
| G1 | `gemini-cli/packages/cli/src/interactiveCli.tsx:8,60-189` |
| G2 | `gemini-cli/packages/cli/src/ui/utils/MarkdownDisplay.tsx:68-161` |
| G3 | `gemini-cli/packages/cli/src/ui/components/messages/ToolConfirmationMessage.tsx:11,169,288-323` |
| G4 | `gemini-cli/packages/cli/src/ui/components/shared/text-buffer.ts:40-51,74-227,370,1558-1592,2466-2498` |
| G5 | `gemini-cli/packages/core/src/services/shellExecutionService.ts:9-25,107-119,175-191,466-538` |
| G6 | `gemini-cli/packages/cli/src/nonInteractiveCli.ts:110-125,152-171,382-398,461-462,497-498` |
| G7 | `gemini-cli/packages/cli/src/config/config.ts:271-276` |

## Completion

Complete: five of five assigned application clones inspected in substantive source. The slice contains 95 application-local capability entries (20 Codex, 19 opencode, 19 pi-mono, 18 omp, 19 Gemini), source evidence index, frequency/criticality judgments, runtime and package boundaries, Windows cases, pitfalls, and inferred split/SPARK/concurrency guidance. All five have UI/rendering, editing/prompts, headless output, runtime/lifetime, and Windows adaptation coverage. Process handling is strongest for pi, omp and Gemini; Codex evidence here covers terminal handoff rather than its full PTY implementation, and opencode evidence covers device input and frontend lifecycle rather than server-side process execution. Omp's full approval workflow and pi's permission-policy semantics were not exhaustively traced; neither is claimed absent.

Limitations: no execution, benchmark or OS test; exact transitive dependency versions, complete thread topology, config/XDG precedence, localization, every subprocess implementation, and CI environment precedence are unverified. Current Aclida coverage was deliberately left to the assigned assessment slice; this file offers derived requirements rather than claiming implementation gaps in Aclida. Claude Code supplies memory-only context and no source-backed conclusions. No claim of feature absence is inferred from a failed or bounded search. No absent assigned clone remains unaccounted for.

<!-- slice complete -->
