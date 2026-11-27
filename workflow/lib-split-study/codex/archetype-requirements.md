# Archetype requirements derived from application source

2026-11-21. Codex blind track. Read with the five `slices/*.md` evidence indices and
`capability-catalogue.md`. These are proposed requirements, not measured usage telemetry.
**Critical** means the indicated workflow cannot work reliably without the capability;
**high** means normally needed; **conditional** means needed only when that mode is used.
Frequency describes invocation, input/frame, operation or shutdown, not market adoption.
All application paths below start at `existing/cli-apps/`.

## A — AI harness

The five inspected harnesses are Codex, opencode, pi-mono, oh-my-pi and Gemini CLI.
Their implementations differ, but each separates interactive presentation from an
automation route. Claude Code is memory-only context, excluded from evidence counts.

| Requirement | Frequency / criticality | Source evidence |
|---|---|---|
| Preserve streamed source, unfinished fragments and finalization; support revisions rather than only appending painted lines | Every response / critical | `codex/codex-rs/tui/src/streaming/controller.rs:629`; late-reference repair at `:697` |
| Feed width changes into active documents and cache by source/width | Resize and streaming / high | `codex/codex-rs/tui/src/streaming/controller.rs:720`; `pi-mono/packages/tui/src/components/markdown.ts:368` |
| Multiline grapheme-aware editing, selection, undo, history and completion | Every user turn / critical | `codex/codex-rs/tui/src/bottom_pane/textarea.rs:1`; `pi-mono/packages/tui/src/components/editor.ts:225`; `opencode/packages/tui/src/component/prompt/index.tsx:1036` |
| Normalize paste separately from keys and avoid premature IME submission | Paste/submit / critical for affected users | `opencode/packages/tui/src/component/prompt/index.tsx:1793` |
| Queue typed approval questions and present diffs; application retains authorization policy | Protected tool operations / critical | `codex/codex-rs/tui/src/bottom_pane/approval_overlay.rs:200`; `gemini-cli/packages/cli/src/ui/components/messages/ToolConfirmationMessage.tsx:288` |
| Main-screen transcript, live footer and alternate-screen views share components but have distinct lifetimes | Frames/navigation / high | `pi-mono/packages/coding-agent/src/modes/interactive/tui-renderer.ts:18`; `opencode/packages/cli/src/ui/timeline.tsx:168` |
| Batch snapshots before expensive view work; preserve ordered deltas and records losslessly | Streaming / critical | `oh-my-pi/packages/coding-agent/src/modes/controllers/event-controller.ts:365` |
| Own terminal input, queries, modes and suspend/resume around external work | Startup/handoff/shutdown / critical | `codex/codex-rs/tui/src/tui.rs:1022`; `pi-mono/packages/tui/src/terminal.ts:207` |
| Separate human text from machine records and drain writes before shutdown | Automation / critical | `pi-mono/packages/coding-agent/src/modes/print-mode.ts:80`; `oh-my-pi/packages/coding-agent/src/modes/print-mode.ts:126` |
| Pipe/PTY child output needs bounded storage, sanitization and cancellation | Tool execution / critical | `pi-mono/packages/coding-agent/src/core/bash-executor.ts:48`; `gemini-cli/packages/core/src/services/shellExecutionService.ts:466` |

Actual stacks: Codex uses Crossterm/Ratatui (`codex/codex-rs/tui/src/tui.rs:1`);
opencode uses OpenTUI/Solid (`opencode/packages/tui/src/app.tsx:250`); pi and omp
use their own component runtimes (`pi-mono/packages/tui/src/tui.ts:124`,
`oh-my-pi/packages/tui/src/prompt/composer.ts:301`); Gemini uses Ink with extra
application terminal policies (`gemini-cli/packages/cli/src/interactiveCli.tsx:60`).
This variation argues for custom view/driver interfaces rather than one compulsory
declarative UI model. Syntax highlighting is a hook, not an included engine.

## P — package manager

Cargo, uv and pnpm provide the direct evidence. Alire is a target archetype from the
brief; its implementation was not part of the assigned app corpus.

| Requirement | Frequency / criticality | Source evidence |
|---|---|---|
| Concurrent task IDs, groups, determinate/indeterminate states and byte totals | Fetch/build operations / high | `uv/crates/uv-command-support/src/progress.rs:15`; `pnpm/pnpm11/cli/default-reporter/src/reporterForClient/reportProgress.ts:83` |
| One live area coordinates logs, prompts and progress; prompt suspension invalidates stale frame | Interleaved output / critical | `cargo/crates/cargo-util-terminal/src/shell.rs:140`; `pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:89` |
| Delay first draw, cap refresh frequency, always retain final operation outcomes | Updates/completion / high | `cargo/src/util/progress.rs:116`; `uv/crates/uv-command-support/src/progress.rs:155` |
| Keep quiet, silent, verbose and no-progress separate; verbose logs can disable bars | Invocation / high | `uv/crates/uv-command-support/src/printer.rs:4` |
| CI/redirected output selects stable append-only or machine output without cursor controls | Automation / critical | `cargo/crates/cargo-util-terminal/src/shell.rs:369`; `pnpm/pnpm11/pnpm/src/main.ts:315` |
| Typed prompts, cancellation, secret input and an explicit never-prompt policy | Conditional / critical when invoked | `uv/crates/uv-console/src/lib.rs:23`; `:108`; `pnpm/pnpm/crates/cli/src/checkbox_prompt.rs:60` |

Actual stacks include Cargo's cargo-util-terminal/anstream/anstyle
(`cargo/crates/cargo-util-terminal/src/shell.rs:5`), uv's indicatif/console
(`uv/crates/uv-command-support/src/progress.rs:4`) and pnpm11's RxJS/ansi-diff
(`pnpm/pnpm11/cli/default-reporter/src/index.ts:1`). pnpm also contains a distinct
Rust implementation; do not apply the TS reporter's CI policy to that implementation.
Multi-progress is a coordinated output service, not a task execution engine.

## C — container and infrastructure tool

Docker, kubectl and gh cover line-mode operations; k9s covers dashboard operation.

| Requirement | Frequency / criticality | Source evidence |
|---|---|---|
| Deep command trees, typed options, help and explicit format selection | Invocation / critical | `kubectl/pkg/cmd/get/get.go:161`; `cli/pkg/cmdutil/json_flags.go:26` |
| Responsive static/watch tables share column geometry but not full-screen lifecycle | List/watch / high | `kubectl/pkg/cmd/get/humanreadable_flags.go:68`; `kubectl/pkg/cmd/get/get.go:666` |
| Emit and flush watch results without requiring raw mode | Every watch update / critical | `kubectl/pkg/cmd/get/get.go:692` |
| Raw terminal attachment, resize forwarding, detach parsing and once-only restoration | Exec/attach / critical | `docker-cli/cli/command/container/hijack.go:57`; `docker-cli/cli/command/container/tty.go:57`; `kubectl/pkg/util/term/term.go:70` |
| Paginated human output and explicit machine exporters | Long listing/automation / high | `cli/pkg/iostreams/iostreams.go:217`; `docker-cli/cli/command/formatter/formatter.go:46` |
| Pages, focus, modal forms, queued refresh and charts | Dashboard frames/actions / critical for k9s | `k9s/internal/ui/app.go:19`; `:64`; `k9s/internal/tchart/component.go:12` |
| Suspend the UI for a foreground editor/shell and repaint on return | Operational handoff / critical | `k9s/internal/view/exec.go:100` |

Actual stacks: Docker and kubectl use Moby terminal abstractions
(`docker-cli/cli/streams/in.go:54`, `kubectl/pkg/util/term/term.go:34`);
k9s uses derailed forks of tview/tcell (`k9s/go.mod:12`); gh centralizes
TTY/pager/progress policy in IOStreams (`cli/pkg/iostreams/iostreams.go:182`).
Network transports, container APIs and Kubernetes objects are external. Aclida
supplies neutral byte streams, dimensions and cancellation hooks.

## I — interactive tools

Lazygit, fzf and btop establish the requirements; gum supplies a shell-oriented
frontend example in the Go library slice.

| Requirement | Frequency / criticality | Source evidence |
|---|---|---|
| Cell/canvas drawing, panel geometry, clipped views and fast diff/full repaint | Every frame / critical | `lazygit/pkg/gocui/gui.go:1100`; `btop/src/btop_draw.cpp:398` |
| Keys, paste, mouse gestures, focus and resize routed to one mutation owner | Every event / critical | `lazygit/pkg/gocui/gui.go:1134`; `lazygit/pkg/gocui/tcell_driver.go:322` |
| Fuzzy ranking and streamed candidates independent of terminal ownership | Candidate refresh / critical for finder | `fzf/src/core.go:181`; `:199`; `:260` |
| Candidate input pipe and controlling-terminal interaction are independent | Pipelined interactive use / critical | `fzf/src/tui/light_unix.go:46` |
| Preview panes, scrollbars, grapheme wrapping and external commands | Conditional / high | `fzf/src/terminal.go:4699`; `:4997`; `lazygit/pkg/gui/controllers/commits_files_controller.go:451` |
| Replayable events, simulated screen and observable idle state | Testing / high | `lazygit/pkg/gocui/tcell_driver.go:94`; `:322`; `lazygit/pkg/gocui/gui.go:360` |

Lazygit has an in-tree gocui fork over tcell (`lazygit/pkg/gocui/gui.go:15`);
fzf has custom and tcell renderer paths (`fzf/src/tui/light_unix.go:1`,
`fzf/src/tui/tcell.go:1`); btop draws directly through POSIX terminal code
(`btop/src/btop_tools.cpp:62`). A required stock widget hierarchy would exclude
credible custom renderers. System metrics and Git engines remain outside Aclida.

## Shared requirements and limits

All four archetypes need safe stored text, independently selected stream policy,
reliable restoration and an injectable output/test path. They do not all need every
widget, a full-screen host or a process launcher. A dashboard may legitimately reject
non-TTY startup (`btop/src/btop.cpp:1004`); fzf instead has a terminal-free filter mode
(`fzf/src/core.go:260`). k9s's headless option hides chrome and lazygit's simulated
terminal is test infrastructure; neither establishes a machine-output contract.

Windows requires native mode preservation, input-record or VT decoding, resize
polling/events and byte/UTF-16-safe output. Source examples include
`fzf/src/tui/light_windows.go:51`, `kubectl/pkg/util/term/resizeevents_windows.go:25`,
and `oh-my-pi/packages/tui/src/terminal.ts:130`. These are source evidence, not platform
test results. The inspected btop build does not establish Windows support
(`btop/CMakeLists.txt:69`). Aclida's own Windows target remains binding.

Config/XDG, full logging APIs and i18n are explicit brief requirements with weaker
app-corpus coverage. They remain catalogue entries, marked brief-required rather
than falsely attributed to all apps. No execution, benchmark or proof was performed.
