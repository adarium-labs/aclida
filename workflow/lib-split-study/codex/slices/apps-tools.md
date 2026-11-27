# Apps and tools: source-backed reader slice

Status: complete; coverage and limitations are recorded in the Completion section.

## Scope and evidence conventions

Read `workflow/lib-split-study/BRIEF.md` and `existing/tui-frameworks/MANIFEST.md` in full before research. Assigned repositories: cargo, uv, pnpm, docker-cli, cli (GitHub CLI), kubectl, k9s, lazygit, fzf, btop. All ten are present and substantive implementation source has been inspected for each. No Claude-track material was read. This file is the only study output owned by this reader.

Source citations use `repo/path:line`; `repo` expands to `existing/cli-apps/<repo>`. Ranges identify inspected spans. Evidence is for the pinned local corpus, not a claim about today's upstream release. Revision provenance is the manifest's application table (`existing/tui-frameworks/MANIFEST.md:51` onward); hashes are reproduced in the evidence index below. Frequency and criticality are **reader inference**, based on where a capability occurs in the application workflow, not measured telemetry. Runtime behavior was not executed. “Unverified” is not evidence of absence.

Classification for synthesis: **in** = terminal/UI/plumbing capability; **hook** = integration boundary whose domain implementation remains external; **out** = domain engine or general serialization. SPARK recommendations below are **design inference**, not proof results.

## 1. Cargo

The actual terminal abstraction is a dedicated `cargo-util-terminal` crate: `Shell` owns output streams, verbosity and the progress-line clearing flag; it uses anstream, anstyle and annotate_snippets, with hyperlink export (`cargo/crates/cargo-util-terminal/src/shell.rs:5-25`). This is a line-mode shell, not a full-screen widget runtime. Construction probes stdout and stderr separately for Unicode, stderr TTY state and terminal progress integration (`shell.rs:47-63`). Buffer-backed construction strips formatting, making the same output API usable in tests (`shell.rs:70-76`).

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Styled status with verbosity filtering | `cargo/crates/cargo-util-terminal/src/shell.rs:79-96` | Repeated build/fetch status; high |
| Coordinate ordinary stdout/stderr writes with an active progress line | `cargo/crates/cargo-util-terminal/src/shell.rs:140-160` | Every interleaving warning/status; high |
| Independent stream capability detection | `cargo/crates/cargo-util-terminal/src/shell.rs:47-63` | Every invocation; high for pipelines |
| File hyperlinks with fallback | `cargo/crates/cargo-util-terminal/src/shell.rs:350-365` | Diagnostics/navigation; medium |
| Progress enable/disable override and terminal-width fallback | `cargo/src/util/progress.rs:52-93` | Long-running operations; high |
| Delayed first draw and update throttling | `cargo/src/util/progress.rs:116-139` | Every progress update; high performance relevance |
| Unicode-width-aware progress formatting | `cargo/src/util/progress.rs:8-10,78-87` | Rendering; high correctness relevance |
| Structured newline output, tolerate a closed downstream pipe | `cargo/crates/cargo-util-terminal/src/shell.rs:436-440` | Machine consumers; high |
| Terminal task/progress protocol capability | `cargo/crates/cargo-util-terminal/src/shell.rs:647-649` | Optional integration; medium |

Non-TTY/CI: progress capability is rejected for quiet mode, `TERM=dumb` and CI (`cargo/crates/cargo-util-terminal/src/shell.rs:369-380`); progress state also needs a width, obtained from explicit config or stderr (`cargo/src/util/progress.rs:70-93`). These are separate policy and device questions. `print_json` serializes through serde_json, writes to stdout and intentionally ignores the write error (`cargo/crates/cargo-util-terminal/src/shell.rs:436-440`). Serialization itself is out of Aclida's scope; a machine-output sink and stream coordination are in scope.

Platform evidence: Unix width uses `ioctl(TIOCGWINSZ)`; line erase uses CSI K (`cargo/crates/cargo-util-terminal/src/shell.rs:652-677`). Windows first queries the stderr console handle, then tries `CONOUT$`; the fallback returns a **guessed**, conservatively capped width for mintty/MSYS/Cygwin, and erases by writing blanks plus carriage return (`cargo/crates/cargo-util-terminal/src/shell.rs:698-748`). Distinguishing known, guessed and absent dimensions is a useful API idea. Capability quirks include disabling hyperlinks for iTerm.app (`cargo/crates/cargo-util-terminal/src/shell.rs:634-644`). ConPTY creation was not established.

Architecture/split inference: keep progress state and formatted diagnostics above a stream/session adapter. Cargo demonstrates why progress cannot be an independent writer unaware of logging. Its public `Progress` has `tick`, `tick_now`, `disable`, and Drop/clear lifecycle semantics (`cargo/src/util/progress.rs:12-28,97-104,107-155`). Pure throttle/format state is a SPARK candidate; environment/device detection stays at the I/O boundary. The comments specify a 500 ms initial delay and 100 ms update interval (`progress.rs:123-134`); these are inspected source comments, not measured timings.

## 2. uv

uv composes indicatif for progress, console for terminal input, owo-colors for styling and anstream for print routing (`uv/crates/uv-command-support/src/progress.rs:4-9`; `uv/crates/uv-console/src/lib.rs:1`; `uv/crates/uv-command-support/src/printer.rs:1-2`). Its app-facing `Printer` distinguishes Silent, Quiet, Default, Verbose and NoProgress (`printer.rs:4-15`), rather than conflating all suppression into a boolean.

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Multiple concurrent download/build/checkout indicators | `uv/crates/uv-command-support/src/progress.rs:15-35` | Package operations; high |
| Shared progress state with IDs and synchronized mutation | `uv/crates/uv-command-support/src/progress.rs:32-35,62-72,138-164` | Every worker update; high |
| Determinate bar versus indeterminate task | `uv/crates/uv-command-support/src/progress.rs:38-47` | Transfer/build distinction; high |
| Ordered groups and padded names | `uv/crates/uv-command-support/src/progress.rs:62-84,150-163` | Multi-operation rendering; medium |
| Human byte units and transfer totals | `uv/crates/uv-command-support/src/progress.rs:230-250` | Downloads/uploads; high |
| Preserve textual build completion when live bars are hidden | `uv/crates/uv-command-support/src/progress.rs:155-187` | CI/log output; high |
| Raw-key confirmation with default and post-answer summary | `uv/crates/uv-console/src/lib.rs:23-102` | Occasional prompts; high when invoked |
| Secret line entry | `uv/crates/uv-console/src/lib.rs:108-117` | Authentication; high when invoked |
| Editable text input with backspace, arrows, word movement and wrapping | `uv/crates/uv-console/src/lib.rs:139-331` | Occasional prompts; medium/high |

Non-TTY/machine policy: `Printer::suppresses_progress` hides bars for quiet, silent, verbose and no-progress modes; verbose suppression explicitly avoids debug-log interleaving. The target is hidden or stderr (`uv/crates/uv-command-support/src/printer.rs:33-54`). “Important” output survives Quiet, while Silent suppresses it (`printer.rs:57-95`). Hidden multiprogress becomes selected textual start/finish messages, with large known transfers reported above 1 MiB (`uv/crates/uv-command-support/src/progress.rs:155-187,239-265`). Exact indicatif non-TTY auto-detection is delegated to that dependency and not re-audited here; explicit CI detection in uv remains unverified.

Machine output has a concrete command implementation: `pip list` creates typed rows for JSON, serializes the array and writes through `stdout_important`; human columns are another match arm (`uv/crates/uv-pip-commands/src/list.rs:182-218`). A Quiet policy can therefore preserve the command result while suppressing status. JSON serialization remains external to Aclida.

Platform/plumbing: Ctrl-C in the confirmation prompt restores cursor visibility and chooses Windows status `0xC000013A` versus Unix 130 (`uv/crates/uv-console/src/lib.rs:52-73`). Child execution documents why interactive Unix SIGINT should not be blindly forwarded twice, while non-interactive direct signals require forwarding (`uv/crates/uv-command-support/src/child.rs:97-127`). This is source-comment evidence pending full Unix handler audit. The non-Unix branch actually installs a Tokio Ctrl-C handler that consumes events while awaiting the child; its Windows comment assumes the console also delivers Ctrl-C to the child (`uv/crates/uv-command-support/src/child.rs:365-371`). External exit codes outside u8 are preserved through process exit; Unix signal mapping begins separately (`child.rs:374-394`). Windows console internals and ConPTY use were not verified.

Architecture/split inference: reporter callbacks (`on_build_start/complete`, `on_request_start/progress`) map domain activity to UI IDs, leaving domain work external (`uv/crates/uv-command-support/src/progress.rs:138-190,268-280`). The `Arc<Mutex<BarState>>` is direct evidence for concurrent producer support, not a requirement to make rendering concurrent. For Ada, protected progress state plus one rendering owner is credible. Numeric state, grouping and rate calculations can be pure; terminal writes and blocking secure input cannot. The custom input implementation mixes width measurement and character counts (`uv/crates/uv-console/src/lib.rs:145-205`): treat it as a caution to separate grapheme editing from cell positioning, not as a verified Unicode model.

## 3. pnpm

This corpus contains **two implementation trees**. Do not report TypeScript dependencies as the implementation of every Rust CLI path. The inspected Rust checkbox uses console and owo-colors (`pnpm/pnpm/crates/cli/src/checkbox_prompt.rs:8-21`); the inspected `pnpm11` reporter uses RxJS streams and ansi-diff (`pnpm/pnpm11/cli/default-reporter/src/index.ts:1-9`; `pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:1-5`). Rust also has dedicated `reporter` and `default-reporter` crates, selected by CLI reporter routing (`pnpm/pnpm/crates/cli/src/cli_args/reporter.rs:5-20,153-159`), and its own frame differ (`pnpm/pnpm/crates/default-reporter/src/diff.rs:22-57`).

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Log events transformed into nested output streams | `pnpm/pnpm11/cli/default-reporter/src/index.ts:87-132` | Install reporting; high |
| Per-project concurrent progress with reused/resolved/fetched/imported counts | `pnpm/pnpm11/cli/default-reporter/src/reporterForClient/reportProgress.ts:8-18,83-109` | Workspace installs; high |
| Configurable progress throttling and final inclusive completion | `pnpm/pnpm11/cli/default-reporter/src/reporterForClient/reportProgress.ts:61-80` | Every update; high |
| Live frame diffing and stream-width bounds | `pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:37-86` | Interactive installs; high |
| Pause redraws during prompts; invalidate stale frame afterward | `pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:89-97` | UI ownership transitions; critical |
| Commit overflow to scrollback before cursor-relative redraw | `pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:103-132` | Large workspaces; high |
| Explicit append-only output renderer | `pnpm/pnpm11/cli/default-reporter/src/index.ts:40-47,70-84` | CI/pipes; high |
| Selectable default/NDJSON/silent/append-only reporters | `pnpm/pnpm11/pnpm/src/reporter/index.ts:8-52` | Every invocation policy; high |
| Typed checkbox choices, nonselectable group separators and descriptions | `pnpm/pnpm/crates/cli/src/checkbox_prompt.rs:24-39` | Interactive commands; high when invoked |
| Prompt viewport, required selection, cancellation result | `pnpm/pnpm/crates/cli/src/checkbox_prompt.rs:60-107,134-148` | Large choice sets; high |
| Rust report sink synchronized around event handling and prompt state | `pnpm/pnpm/crates/default-reporter/src/lib.rs:252-262,283-318` | Every concurrent report; critical |
| Rust owned frame diff with reset after external writers | `pnpm/pnpm/crates/default-reporter/src/diff.rs:22-73` | Live output and handoff; critical |

Non-TTY/CI is explicit in `pnpm11`: a configured reporter wins; otherwise CI or non-TTY stdout selects append-only (`pnpm/pnpm11/pnpm/src/main.ts:315-318`). Default live reporting throttles at 200 ms, append-only at 1000 ms; NDJSON calls `writeToConsole` (`pnpm/pnpm11/pnpm/src/reporter/index.ts:20-50`). These constants are source configuration, not benchmark results. Rust independently chooses append-only for non-TTY or forced mode, with 1 s versus 200 ms throttle and a fallback size (`pnpm/pnpm/crates/default-reporter/src/lib.rs:321-338`). CLI routing selects DefaultReporter, NdjsonReporter or SilentReporter; the NDJSON destination is documented as stderr (`pnpm/pnpm/crates/cli/src/cli_args/reporter.rs:29-45,153-159`). Its sink can route human logs/progress to stderr for machine-readable stdout commands (`pnpm/pnpm/crates/default-reporter/src/lib.rs:138-143,225-229`). Explicit Rust CI detection was not established. The Rust checkbox implementation actually tries stdout then stderr terminals and errors if neither exists; it restores cursor visibility after interaction (`pnpm/pnpm/crates/cli/src/checkbox_prompt.rs:149-180`).

UX/pitfall: the differ must track terminal dimensions, committed scrollback and active prompt ownership (`pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:16-30`). Its output resets the cursor column, applies a diff, and erases trailing content because external prompts can change cursor state (`liveOutput.ts:103-119`). A progress library needs a log/prompt handoff protocol and bounded live region, not just bar glyphs.

Architecture/split inference: pure event aggregation and frame/scrollback accounting belong below domain reporters but above OS stream I/O. RxJS is one implementation of the event pipeline, not a dependency recommendation for Ada. Rust's `Diff::update_into` appends terminal transformations to a caller-owned buffer, and documents why true terminal width rather than content width must drive wrap accounting (`pnpm/pnpm/crates/default-reporter/src/diff.rs:22-57`): this is a particularly useful pure/I/O separation. A single `write_all` is intended to limit interleaving (`pnpm/pnpm/crates/default-reporter/src/lib.rs:285-290`); **inference/caution:** this is not a general OS guarantee of atomic terminal transactions against unrelated writers. The console/wasm conditional import shows an existing platform seam (`pnpm/pnpm/crates/cli/src/checkbox_prompt.rs:8-17`), while the TypeScript renderer deliberately uses LF even on Windows (`pnpm/pnpm11/cli/default-reporter/src/constants.ts:1-3`). Native Windows terminal behavior remains dependency-mediated and unverified here.

## 4. Docker CLI

Docker's inspected UI is stream- and formatter-oriented: custom formatter plus tabwriter/text-template (`docker-cli/cli/command/formatter/formatter.go:6-25`) and Moby terminal APIs for interactive sessions (`docker-cli/cli/streams/in.go:54-62`; `cli/streams/out.go:49-60`). Progress presentation is delegated through a TTY-aware JSON-message display wrapper (`docker-cli/internal/jsonstream/display.go:46-64`). JSON messages are an input protocol to a renderer, not evidence that the resulting user output is raw JSON.

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Table/raw/pretty/JSON/custom template selection | `docker-cli/cli/command/formatter/formatter.go:17-38,46-78` | Listing commands; high |
| Per-stream raw-mode setup/restore | `docker-cli/cli/command/container/hijack.go:204-213` | Interactive exec/attach; critical |
| Concurrent input/output with cancellation and detach completion | `docker-cli/cli/command/container/hijack.go:57-92` | Interactive sessions; critical |
| Restore terminal once despite racing completion paths | `docker-cli/cli/command/container/hijack.go:95-128` | Session lifecycle; critical |
| TTY combined output versus non-TTY stdout/stderr demultiplexing | `docker-cli/cli/command/container/hijack.go:134-153` | Session I/O; critical |
| Initial resize with retry and subsequent resize updates | `docker-cli/cli/command/container/tty.go:57-105` | Every attached terminal; high |
| Independent progress lines by operation ID | `docker-cli/vendor/github.com/moby/moby/client/pkg/jsonmessage/jsonmessage.go:251-286` | Layer transfers; high |
| Width-aware progress, byte counts, optional ETA | `docker-cli/vendor/github.com/moby/moby/client/pkg/jsonmessage/jsonmessage.go:80-111,161-165` | Transfer rendering; high |

Non-TTY: progress updates with counts are suppressed instead of emitting cursor commands (`docker-cli/vendor/github.com/moby/moby/client/pkg/jsonmessage/jsonmessage.go:143-169`); formatter's JSON key maps to `{{json .}}` (`cli/command/formatter/formatter.go:48-58`). Terminal-sensitive examples include copy progress suppression and rejection of interactive login without terminal input (`cli/command/container/cp.go:70-72,150`; `cli/command/registry/login.go:230-238`). These call sites were located by source search; their whole commands were not audited. Separate CI-specific detection remains unverified.

Platform: Windows resize monitoring polls every 250 ms; other systems subscribe to SIGWINCH (`docker-cli/cli/command/container/tty.go:79-104`). The input restore function explicitly notes a Darwin close blocking problem (`cli/command/container/hijack.go:211-218`). Session cancellation and cleanup must account for OS behavior; there is no evidence here that “ANSI output support” solves process/session portability. No ConPTY implementation was verified.

Architecture/split inference: generic terminal size events and raw-mode leases should not depend on container clients. The app translates terminal size into remote resize API calls (`docker-cli/cli/command/container/tty.go:20-54`). Keep remote transport outside Aclida, with resize/event/byte-stream hooks inside. Deterministic detach-sequence parsing and progress line allocation are SPARK candidates; copying, polling, signal registration and handle restoration are Ada I/O boundaries.

## 5. GitHub CLI (`cli`)

`IOStreams` centralizes stream TTY policy, pager lifecycle, prompt permission and progress (`cli/pkg/iostreams/iostreams.go:182-281,300-358`). Progress uses briandowns/spinner at 120 ms on stderr (`cli/pkg/iostreams/iostreams.go:330-340`). A source-inspected huh prompter constructs forms with explicit input/output and a base16 theme, converts huh cancellation to survey's interrupt sentinel, and uses password echo mode (`cli/internal/prompter/huh_prompter.go:8-36,142-161`). Construction selects experimental huh first, accessible huh second, and otherwise Survey through go-gh (`cli/internal/prompter/prompter.go:55-80`). Accessible forms explicitly use `WithAccessible(true)` (`prompter.go:90-95`). This is an implemented accessibility path, not a manifest inference.

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Force-TTY policy plus Cygwin-aware stdout check | `cli/pkg/iostreams/iostreams.go:182-191` | Invocation policy; high |
| Prompt gating on input/output TTY plus never-prompt policy | `cli/pkg/iostreams/iostreams.go:276-281` | Script reliability; critical |
| External pager with shell-tokenized command and environment defaults | `cli/pkg/iostreams/iostreams.go:217-262` | Long human output; high |
| Pager stdin close and child wait | `cli/pkg/iostreams/iostreams.go:265-273` | Cleanup; high |
| Labelled spinner and text-only replacement | `cli/pkg/iostreams/iostreams.go:304-358` | Waiting operations; high |
| Input, select, multiselect and searchable multiselect forms | `cli/internal/prompter/huh_prompter.go:41-138`; `cli/internal/prompter/multi_select_with_search.go:12-14,56` | Occasional workflows; high when invoked |
| JSON field selection, jq and template output flags | `cli/pkg/cmdutil/json_flags.go:26-51` | Automation; critical |
| Pager/progress used in actual command paths | `cli/pkg/cmd/agent-task/list/list.go:81-101`; `cli/pkg/cmd/cache/list/list.go:103-114` | Cross-cutting command UX; high |
| Accessible prompt backend independent of prompt API | `cli/internal/prompter/prompter.go:17-52,55-95` | Accessibility mode; critical for affected users |

Non-TTY: pager startup is a no-op without stdout TTY; `CanPrompt` requires stdin and stdout TTY (`cli/pkg/iostreams/iostreams.go:217-219,276-281`). Default construction enables progress only when stdout and stderr are both TTYs (`cli/pkg/iostreams/iostreams.go:546-551`). Textual progress is a separate configurable path (`iostreams.go:309-315,343-358`); explicit CI selection remains unverified. Structured formatting is explicit rather than scraping tables (`cli/pkg/cmdutil/json_flags.go:44-51`). The Exporter interface exposes Fields/Write; implementation encodes data and dispatches to jq or a terminal-width-aware template (`cli/pkg/cmdutil/json_flags.go:198-200,225-244`). JSON/jq/template engines are out of scope, exporter hooks and consistent mode policy are in scope.

Platform: Windows alternate-screen capability is inferred from truecolor/VT processing (`cli/pkg/iostreams/console_windows.go:1-8`), while stdout terminal handling accommodates Cygwin (`cli/pkg/iostreams/iostreams.go:190-191`). System construction wraps each output in go-colorable when needed, translating ANSI to console syscalls while retaining the original descriptor (`cli/pkg/iostreams/iostreams.go:511-544`). The app therefore distinguishes writer identity from terminal descriptor identity. Native dependency implementation and ConPTY were not audited.

Architecture/split inference: the stream policy object is reusable app infrastructure, while forms and spinners are replaceable consumers. Its huh-to-survey cancellation conversion is evidence that cancellation should have one stable, backend-independent result type (`cli/internal/prompter/huh_prompter.go:29-36`). Pager/process execution should be optional plumbing, not baked into layout or color types.

## 6. kubectl

The inspected terminal layer uses Moby term and Kubernetes interrupt handling for safe raw execution, terminal resize queues and detachment (`kubectl/pkg/util/term/term.go:34-55,76-119`). The human printer is a Kubernetes table printer with independently selectable headers, namespace, labels and wide columns (`kubectl/pkg/cmd/get/humanreadable_flags.go:68-96`). Cobra command bindings are visible in the get command (`kubectl/pkg/cmd/get/get.go:161-184`).

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Typed human table options, wide/no-header modes | `kubectl/pkg/cmd/get/humanreadable_flags.go:68-100` | Every get/list; high |
| Watch and watch-only modes | `kubectl/pkg/cmd/get/get.go:183-184,614-642` | Operational observation; high |
| Event-envelope output versus bare object output | `kubectl/pkg/cmd/get/get.go:675-680,702-710` | Machine watch consumers; high |
| Flush each watch result without requiring screen ownership | `kubectl/pkg/cmd/get/get.go:666-683,692-713` | Streaming output; critical |
| Safe raw/non-raw state save and termination cleanup | `kubectl/pkg/util/term/term.go:70-106` | exec/attach; critical |
| Controlling-terminal fallback when input is not a file | `kubectl/pkg/util/term/term.go:76-87` | Embedded/redirection scenarios; high |
| Terminal-size queue decoupled from remote API types | `kubectl/pkg/util/term/resize.go:26-40,64-82` | exec/attach; high |
| Detach escape proxy | `kubectl/pkg/util/term/term.go:113-120` | Interactive sessions; high |

Non-TTY: `TTY.Safe` invokes the callback directly if no terminal exists, and `MonitorSize` returns nil if output is not a terminal (`kubectl/pkg/util/term/term.go:76-88`; `kubectl/pkg/util/term/resize.go:64-70`). Watch output explicitly flushes tabwriter output instead of assuming a redraw-capable terminal (`kubectl/pkg/cmd/get/get.go:666-710`). Get composes JSON/YAML, name-only, custom-column, human and template printers, selecting via flags (`kubectl/pkg/cmd/get/get_flags.go:31-41,67-74,79-118`). Serialization engines are out of Aclida scope; printer selection and sink routing are hooks. CI-specific mode logic was not established.

Platform: resizeevents uses a `!windows` build constraint and SIGWINCH registration (`kubectl/pkg/util/term/resizeevents.go:1,29-37`). Windows uses a goroutine, checks a stop channel, compares current and previous dimensions and polls every 250 ms (`kubectl/pkg/util/term/resizeevents_windows.go:25-58`). This establishes two implementations of the same neutral size-event service, though no runtime parity test was run. Application portability examples include Windows-aware editor line endings (`kubectl/pkg/cmd/edit/edit.go:102`); complete editor implementation and ConPTY creation unverified.

Architecture/split inference: the source explicitly says terminal-related packages should not depend on API clients and vice versa (`kubectl/pkg/util/term/resize.go:26-36`). This is strong evidence for a neutral terminal-size record and queue interface. A streaming watch table is distinct from a full-screen table widget: both can share column layout but need different lifecycles.

## 7. k9s

k9s uses **derailed forks** of tview and tcell, not merely their upstream package names (`k9s/go.mod:12-13`; `internal/tchart/component.go:7-8`). The app embeds `tview.Application`, owns pages, key actions, style configuration and a command buffer (`k9s/internal/ui/app.go:19-48`). Init binds keys, connects model/style listeners, sets a full-screen root and configures mouse (`app.go:55-61`).

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Page-based full-screen application and command prompt | `k9s/internal/ui/app.go:19-48` | Continuous interactive use; critical |
| Mouse enable policy | `k9s/internal/ui/app.go:55-61` | Every application run; medium/high |
| Queue UI mutations/redraw from asynchronous producers | `k9s/internal/ui/app.go:64-81` | Resource/log refresh; critical |
| Forms and modal confirmation/deletion/error/prompt dialogs | `k9s/internal/ui/dialog/confirm.go:16-58,70-95`; `internal/ui/dialog/delete.go:31-76`; `internal/ui/dialog/prompt.go:17-44` | Operational actions; critical |
| Log text escaped before tview interpretation | `k9s/internal/dao/pod.go:476-492,519` | Every untrusted log line; critical |
| Chart component with series colors and keyboard focus | `k9s/internal/tchart/component.go:12-35,65-76,90-95` | Dashboard views; high |
| Suspend screen for foreground commands, halt/resume app activity | `k9s/internal/view/exec.go:100-122` | Shell/editor handoff; critical |
| Configurable editor command and argument parsing | `k9s/internal/view/exec.go:125-149` | Resource editing; high |
| Selectable table, fixed header, filtering buffer and sortable columns | `k9s/internal/ui/table.go:64-75,256-266,300-309` | Main resource browser; critical |
| Follow log tail while preserving horizontal scroll, and save current text | `k9s/internal/view/log.go:349-375,421-428` | Log troubleshooting; high |

Non-TTY/machine: inspected code is an interactive UI; no general machine-output or CI fallback contract has been verified. `headless` must **not** be classified as non-TTY: it controls whether header rows are laid out (`k9s/internal/view/app.go:166-179`; `internal/ui/app.go:123-127`). The presence of JSON marshaling in patch operations does not establish a machine-output mode (`k9s/internal/dao/patch.go:50-62`).

Platform: shell recipes include POSIX bash/sh and Windows PowerShell/cmd (`k9s/internal/view/exec.go:37-39`), but these do not verify the host terminal backend. Release configuration includes Windows (`k9s/.goreleaser.yml:63-65`); this is packaging evidence only. Native console/ConPTY behavior remains delegated/unverified.

Architecture/split inference: data refresh can be concurrent while UI mutations are serialized through QueueUpdate. Here wrappers start goroutines before queueing (`k9s/internal/ui/app.go:65-81`): Ada should specify bounded queuing/backpressure rather than copy unbounded producer spawning. Rendering markup needs literal-text ingress so log strings cannot accidentally become style directives. Focus, pages, modals and command routing belong to the widget/runtime layer; Kubernetes resource semantics remain out of scope.

## 8. lazygit

The terminal framework is an in-tree gocui fork using tcell v3 (`lazygit/pkg/gocui/gui.go:15`; `pkg/gocui/tcell_driver.go:58-80`). Its ordinary backend opens a device TTY, wraps it for color-scheme queries and constructs a terminfo screen; it registers rune fallback mappings (`tcell_driver.go:58-90`). This is substantive implementation, not a dependency-only deduction.

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Layout manager invoked during redraw | `lazygit/pkg/gocui/gui.go:1100-1131` | UI frames; critical |
| Event-polling goroutine feeding one process loop | `lazygit/pkg/gocui/gui.go:1134-1169` | Continuous; critical |
| Focus, paste and dynamically enabled mouse events | `lazygit/pkg/gocui/gui.go:1150-1162` | Input; high |
| UI callback queue and batched remaining events before flush | `lazygit/pkg/gocui/gui.go:1180-1230` | Background refresh/input bursts; high |
| Content-only flush optimization | `lazygit/pkg/gocui/gui.go:1220-1230` | High-volume content refresh; high |
| Foreground/background task identity and idle observability | `lazygit/pkg/gocui/gui.go:360-414,1183-1215` | Testing/busy guards; high |
| Replayable key/resize/mouse/focus/paste input | `lazygit/pkg/gocui/tcell_driver.go:322-348` | Deterministic UI testing; high |
| Mouse wheel, button transitions and gesture modifier snapshot | `lazygit/pkg/gocui/tcell_driver.go:373-405` | Interaction; high |
| Subprocess handoff for diff tools | `lazygit/pkg/gui/controllers/commits_files_controller.go:451-454`; `pkg/gui/controllers/files_controller.go:1357-1364` | Editing/review; high |
| Screen suspend | `lazygit/pkg/gocui/gui.go:2198-2213` | Handoff; critical |

Non-TTY/machine: gocui provides a simulated terminal through `vt.NewMockTerm` and a terminfo screen, selected by `NewGuiOpts.Headless` (`lazygit/pkg/gocui/tcell_driver.go:94-100`; `lazygit/pkg/gocui/gui.go:277-285`). That is testing infrastructure, not proof of a user-facing JSON/CI mode. App entry does have explicit early-exit paths for version, YAML default configuration, config directory and log tailing (`lazygit/pkg/app/entry_point.go:105-134`). A machine-readable Git-status interface and a general CI fallback remain unverified. Default screen backend opens a device TTY (`lazygit/pkg/gocui/tcell_driver.go:61-73`).

Platform: a Windows-specific helper calls `GetConsoleScreenBufferInfo` and computes visible window dimensions (`lazygit/pkg/gocui/gui_windows.go:40-52`), but **the inspected constructor uses `screen.Size()` on Windows**, reserving the bespoke helper for other non-headless runs (`lazygit/pkg/gocui/gui.go:277-298`). Do not count the mere presence of a platform helper as proof it is active. Construction selects the same tcell-init routine for non-headless runs; dependency-level native Windows behavior remains unverified. Screen event translation covers resize and key text (`lazygit/pkg/gocui/tcell_driver.go:351-371`).

Subprocess handoff has an explicit application implementation: it serializes subprocesses with a mutex, suspends, runs, resumes, restores direct stdin/stdout/stderr ownership, then optionally waits for Enter before returning (`lazygit/pkg/gui/gui.go:1105-1147`). gocui Resume schedules a full redraw and reports invalid lifecycle transitions (`lazygit/pkg/gocui/gui.go:2198-2238`). **Inference:** session leases should invalidate their rendered frame on resume and flush or account for leftover input deliberately.

Architecture/split inference: the task manager and replay protocol are useful optional testing/diagnostics facilities. A runtime should offer deterministic event injection and observable quiescence without putting Git operations in the UI core. Pure event translation, gesture state and batching can be SPARK; terminal polling and worker execution need narrow Ada boundaries. gocui's application-specific fork also warns against expecting one fixed widget collection to cover advanced apps: expose custom view/render/event interfaces.

## 9. fzf

fzf has a custom lightweight renderer and a tcell alternative (`fzf/src/tui/light_unix.go:1-38`; `src/tui/tcell.go:1-11`). The Windows lightweight implementation directly manages console modes and handles (`fzf/src/tui/light_windows.go:18-40,51-76`). This is a useful counterexample to treating every TUI as a large widget framework.

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Interactive UI optional around the matching engine | `fzf/src/core.go:181-197,260-289` | All modes; critical |
| Concurrent ingestion and matching with configurable workers | `fzf/src/core.go:199-211,250-258` | Large input sets; critical |
| NUL-input option passed into reader | `fzf/src/core.go:204-206,289` | Filename-safe pipelines; high |
| Noninteractive streaming filter prints matches directly | `fzf/src/core.go:260-289` | Shell/automation use; critical |
| Independent controlling-terminal input/output | `fzf/src/tui/light_unix.go:46-74` | Piped candidate input; critical |
| Save/restore raw mode and query terminal size | `fzf/src/tui/light_unix.go:37-39,77-94` | Every interactive session; critical |
| Timed capability-response reads, including EINTR handling | `fzf/src/tui/light_unix.go:97-125` | Startup queries; high |
| Synchronized output frame with autowrap/cursor control | `fzf/src/tui/light.go:141-152` | Every frame; high |
| Bracketed paste and SGR mouse parsing | `fzf/src/tui/light.go:785-791,1180-1255,1282-1300` | Input; high |
| Scrollable preview and preview scrollbar | `fzf/src/terminal.go:4699-4747,5268-5275` | Optional preview workflows; high |
| Grapheme-cluster processing in ANSI line wrapping | `fzf/src/terminal.go:4997-5024` | Unicode previews; high correctness relevance |
| Foreground subprocess handoff with TTY reopening and forced redraw | `fzf/src/terminal.go:5806-5856` | Bound actions/editor integration; critical |
| Preview command output capture and separate reader/render scheduling | `fzf/src/terminal.go:6495-6535` | Preview refresh; high |

Non-TTY/machine: filter mode does not construct `Terminal`; it uses a printer callback for query and matched records (`fzf/src/core.go:186-197,260-289`). Interactive mode can read candidates through a separate reader while terminal input comes from a TTY (`fzf/src/core.go:199-211`; `fzf/src/tui/light_unix.go:46-74`). Therefore “stdin is piped” must not categorically disable interaction. `--print0` replaces the printer callback with output plus NUL, while `--no-print0` uses newline (`fzf/src/options.go:3058-3062`). Explicit CI detection and JSON output are unverified; NUL records already provide a concrete machine-output contract.

Platform: Windows tests VT enablement and restores the previous mode after probing (`fzf/src/tui/light_windows.go:24-40`); it opens `CONOUT$` and `CONIN$`, saves both mode words, restores them on close and reads bytes through a goroutine because nonblocking syscalls differ (`light_windows.go:51-113`). Resume/execute handling reapplies VT input and comments on PSReadLine resetting console mode (`light_windows.go:108-122`). Unix terminal-query waits use select with timeout/EINTR (`light_unix.go:97-125`). These are platform-specific lifecycle obligations, not just color-depth detection. No ConPTY creation was established.

Architecture/split inference: keep fuzzy matching as a pure optional service separate from terminal input/rendering; asynchronous candidate feeds and preview providers should be hooks. fzf's filter path proves a matcher can be useful with no screen at all. Capability query replies need timeouts and input demultiplexing. Foreground execution reopens TTY streams when normal output is piped, pauses/resumes the renderer and forces a redraw (`fzf/src/terminal.go:5821-5856`). Preview output capture is pipe-based with a separate output-reading goroutine and rendering schedule (`fzf/src/terminal.go:6510-6535`); it is not evidence that every embedded preview requires a PTY. Full-screen/partial-height selection and detailed key-editing behavior were not exhaustively audited.

## 10. btop

btop's terminal UI is custom C++ with direct POSIX termios/ioctl and explicit ANSI screen sequences (`btop/src/btop_tools.cpp:62-108,150-179`). Drawing includes its own text editor, boxes, meters and graph generation rather than evidence of a curses widget dependency (`btop/src/btop_draw.cpp:179-294,398-450`). This statement concerns the inspected rendering path, not an exhaustive dependency absence claim.

| Capability actually used | Source evidence | Frequency / criticality inference |
|---|---|---|
| Noncanonical, no-echo input with saved termios | `btop/src/btop_tools.cpp:65-87,150-165` | Every interactive run; critical |
| Alternate screen, cursor hiding, configurable mouse | `btop/src/btop_tools.cpp:168-179` | Session lifecycle; critical |
| Window-size detection with /dev/tty fallback | `btop/src/btop_tools.cpp:91-108` | Resize/rendering; high |
| Dynamic minimum size from active panels | `btop/src/btop_tools.cpp:119-147` | Responsive layout; high |
| Mouse hit regions attached to drawn controls | `btop/src/btop_draw.cpp:628-637,1845-1860` | Dashboard actions; high |
| Scroll/page/process selection mapping | `btop/src/btop_draw.cpp:1627-1693` | Process panel; high |
| Meters and compact time-series graphs with braille packing | `btop/src/btop_draw.cpp:398-450` | Repeated metric frames; critical |
| Terminal-compatible box/glyph alternatives | `btop/src/btop_draw.cpp:279-294` | Low-capability terminals; high |
| Suspend/resume and crash restoration | `btop/src/btop.cpp:263-312` | Exceptional lifecycle paths; critical |
| Worker thread plus explicit signal mask/creation | `btop/src/btop.cpp:1050-1067` | Collection/render scheduling; high |
| Synchronized frame output and inactive-background overlay composition | `btop/src/btop.cpp:719-724` | Dashboard/modal rendering; high |

Non-TTY/CI: normal UI startup rejects missing terminal with a clear error (`btop/src/btop.cpp:1004-1007`). This is legitimate behavior for a dashboard, not a failed append-only implementation. Help/version/default-config are separate CLI paths (`btop/src/btop_cli.cpp:54-73,201-206,249-264`). Machine metric export/JSON was not established. Avoid using JSON absence as a global claim.

Platforms: the inspected build selects collectors for macOS, FreeBSD/MidnightBSD, OpenBSD, NetBSD and Linux and errors for other systems (`btop/CMakeLists.txt:69-84`). Thus this checkout's inspected CMake path is **not** Windows support evidence. macOS locale fallback differs from the non-Apple UTF-8 requirement (`btop/src/btop.cpp:971-997`). Terminal restoration occurs before SIGSTOP and is reinitialized on SIGCONT (`btop.cpp:263-273`). The CMake collector split is a model for keeping OS-specific data acquisition external to rendering, but system metrics are out of Aclida's scope.

Architecture/split inference: graph geometry, numeric scaling, panel layout, hit testing and text editing are pure-core candidates. Terminal mode changes, signal handling and worker scheduling remain boundaries. btop's direct drawing makes a custom canvas/primitive API essential even if Aclida also ships standard widgets. Its approach does not justify requiring every Ada TUI to use multiple threads.

## Cross-application implications for the library split

These are **design inferences** from the cited implementations, not claims about Aclida's current coverage.

1. **One terminal session owner shared by line and screen modes.** Cargo coordinates progress with ordinary writes; pnpm pauses diffs for prompts; Docker restores raw streams once; k9s suspends for subprocesses. Build an explicit acquire/suspend/resume/restore protocol below progress/prompts/widgets. Evidence: Cargo `shell.rs:140-160`; pnpm `liveOutput.ts:89-97`; Docker `hijack.go:95-112`; k9s `exec.go:113-122` (full paths above).
2. **Policy is independent of detection.** Quiet/verbose/no-progress, CI, force-TTY and prompt permission differ. Carry stream capabilities and selected output policy separately. Evidence: Cargo `shell.rs:369-380`; uv `printer.rs:20-54`; pnpm `main.ts:315-318`; gh `iostreams.go:182-191,276-281`.
3. **Rendering has at least three targets.** Append-only records, a bounded live region in the normal screen, and a full-screen cell surface need different lifetimes; they can share text measurement, style and layout. Evidence: pnpm reporter `index.ts:40-47`; liveOutput `:103-132`; k9s `ui/app.go:55-61`; btop `btop_tools.cpp:168-179`.
4. **A single rendering owner can serve concurrent work.** uv synchronizes multiple producers; lazygit processes queued events then flushes; k9s queues mutations. Ada tasks/protected objects are useful at producers/queues, while deterministic model transitions and frame generation can remain SPARK. Evidence: uv `progress.rs:28-35`; lazygit `gui.go:1180-1230`; k9s `ui/app.go:64-81`.
5. **Process/terminal handoff belongs in plumbing.** Neutral size records and events should feed a transport/process hook. Network clients, Git and Kubernetes semantics do not belong in terminal libraries. Evidence: kubectl `resize.go:26-40`; Docker `tty.go:20-54`; k9s `exec.go:100-149`.
6. **Machine output is a first-class route, not stripped human output.** Cargo and Docker have explicit JSON emitters, gh has exporter flags, pnpm has NDJSON, fzf has filter printer callbacks. Keep sink/format negotiation and record boundaries in scope, general JSON/YAML/jq/template implementations out. Evidence: Cargo `shell.rs:436-440`; Docker `formatter.go:17-25`; gh `json_flags.go:44-51`; pnpm reporter `index.ts:48-50`; fzf `core.go:260-289`.
7. **Windows needs a separate boundary implementation and tests.** fzf explicitly owns console mode words and byte-reader lifecycle; Docker and kubectl use polling instead of SIGWINCH; Cargo distinguishes known and guessed console dimensions. ConPTY remains a required study gap, not a capability proven by these applications. Evidence: `fzf/src/tui/light_windows.go:51-122`; `docker-cli/cli/command/container/tty.go:79-104`; `kubectl/pkg/util/term/resizeevents_windows.go:25-58`; `cargo/crates/cargo-util-terminal/src/shell.rs:698-735`. lazygit's bespoke Windows size helper is present but bypassed by the inspected constructor (`lazygit/pkg/gocui/gui.go:290-298`).
8. **Deterministic testing interfaces are a product capability for library users.** Writable-buffer shells, simulated terminals, event replay and idle detection enable UI testing without physical terminals. Evidence: Cargo `shell.rs:70-76`; lazygit `tcell_driver.go:94-100,322-348`; `gui.go:360-414`.

Potential organization (conceptual, not a final crate-name recommendation):

```mermaid
flowchart BT
  OS[OS terminal and process adapters] --> Session[Session ownership and stream policy]
  Pure[Pure text style measurement layout input models] --> Line[Line rendering progress prompts]
  Pure --> Screen[Cell rendering and widgets]
  Session --> Line
  Session --> Screen
  Events[Event queues clocks cancellation] --> Line
  Events --> Screen
  Session --> Hooks[Pager editor remote stream hooks]
```

The graph shows conceptual consumption, not proof of a particular dependency graph in any reference repo. Keep OS adapters small and `SPARK_Mode => Off`; event models, viewport state, sequence parsers, render diffs, progress calculations and geometry are candidates for Gold. No reference app's language/runtime behavior establishes that an equivalent Ada implementation is proven.

## Evidence index and provenance

All paths below are rooted at `existing/cli-apps/`. Source ranges cited in the sections are the primary evidence. Dependency manifests and release configuration are supplementary, not substitutes for source.

| Repo | Manifest-pinned revision | Primary implementation anchors inspected |
|---|---|---|
| cargo | `ae8f06eb41b8c4a534d0f280f1b9d287f45ead73` | `crates/cargo-util-terminal/src/shell.rs:5`, `src/util/progress.rs:12` |
| uv | `ac154af9cfce6c0d8558fe683084831962f29d97` | `crates/uv-command-support/src/printer.rs:4`, `crates/uv-command-support/src/progress.rs:20`, `crates/uv-command-support/src/child.rs:97`, `crates/uv-console/src/lib.rs:23`, `crates/uv-pip-commands/src/list.rs:182` |
| pnpm | `fa3c44b2c30d06cf4e711dc530d0efd84e2419fe` | `pnpm11/cli/default-reporter/src/index.ts:16`, `pnpm11/cli/default-reporter/src/liveOutput.ts:37`, `pnpm11/cli/default-reporter/src/reporterForClient/reportProgress.ts:27`, `pnpm/crates/cli/src/checkbox_prompt.rs:24`, `pnpm11/pnpm/src/reporter/index.ts:16`, `pnpm/crates/default-reporter/src/lib.rs:252`, `pnpm/crates/default-reporter/src/diff.rs:22` |
| docker-cli | `01a20278d3603af41da9a1b62c0d942d67066672` | `cli/command/container/hijack.go:61`, `tty.go:80`, `cli/command/formatter/formatter.go:17`, `vendor/github.com/moby/moby/client/pkg/jsonmessage/jsonmessage.go:146` |
| cli | `de06af2c2ea536d5722fda35dc2001565f9b9f64` | `pkg/iostreams/iostreams.go:182`, `console_windows.go:5`, `internal/prompter/huh_prompter.go:22`, `pkg/cmdutil/json_flags.go:26` |
| kubectl | `42c02a9ec899ff118c8014a659a56c2549988657` | `pkg/util/term/term.go:76`, `resize.go:26`, `resizeevents.go:29`, `pkg/cmd/get/get.go:614`, `humanreadable_flags.go:68` |
| k9s | `c732946a6da348ad1b4fdabd6b9bd0f8cd2d3804` | `internal/ui/app.go:34`, `internal/view/exec.go:100`, `internal/tchart/component.go:25`, `internal/dao/pod.go:476` |
| lazygit | `54cc6af1d77b5a6cec3dc9ad0b203afdb4ad3451` | `pkg/gocui/gui.go:1136`, `tcell_driver.go:58`, `gui_windows.go:45`, `pkg/gui/controllers/commits_files_controller.go:451` |
| fzf | `bf4869b7fa7748d973eeb414da4dde0d7fe4cd3c` | `src/core.go:181`, `src/tui/light_unix.go:37`, `light_windows.go:24`, `light.go:141`, `src/terminal.go:4997` |
| btop | `5d03929a45e0720a4c8e2d189360ff1eb9ce1731` | `src/btop_tools.cpp:65`, `src/btop.cpp:263`, `src/btop_draw.cpp:398`, `src/btop_cli.cpp:54`, `CMakeLists.txt:69` |

## Completion

**Complete: all 10 assigned repositories received substantive source inspection. No assigned corpus entry is absent.** Each application section records actual terminal libraries/implementation, capability-level source anchors, inferred frequency/criticality, runtime and split implications, non-TTY/machine-output handling, and platform evidence or explicit uncertainty. The tables supply granular extraction material for the consolidated 60–120-entry catalogue; repeated capabilities across apps should be deduplicated during synthesis, not counted as distinct requirements.

Coverage distinctions that must survive synthesis:

- pnpm's Rust reporter and `pnpm11` TypeScript reporter are separately evidenced; TypeScript CI selection is not asserted for Rust.
- gh's experimental and accessible huh backends are distinguished from its ordinary Survey fallback.
- k9s headless hides UI chrome; lazygit headless selects a simulated terminal. Neither establishes a general user-facing machine-output fallback.
- btop's normal UI explicitly requires a TTY; its inspected CMake platform selection does not support Windows. fzf's pipe-friendly interactive mode and terminal-free filter mode are separate use cases.
- Cargo's and gh's JSON sinks, uv's JSON list command, Docker's JSON formatter, kubectl's printer negotiation, pnpm's NDJSON routing and fzf's NUL printer are concrete machine-output evidence. General serializer/query engines remain out of scope.

**Limitations:** source-only review; no builds, proof runs, benchmarks, runtime tests, commits, pushes or other worktrees. Revision hashes are manifest provenance rather than independently revalidated Git heads. Targeted searches were sometimes capped and are not evidence of global absence. Dependencies beneath application call sites were not exhaustively audited. Windows console/session handling is source-established where cited, but runtime parity and ConPTY creation remain unverified. Explicit CI detection is established for Cargo and pnpm11, not automatically for the other apps. No complete noninteractive contract is claimed for k9s or lazygit's main TUI. Process-tree termination, preview cancellation, all input edge cases, locale/i18n, configuration/XDG paths and logging APIs were not exhaustively inventoried. Syntax-highlighter, domain serialization and network implementations are not recommended for inclusion; renderer/preview/export interfaces can accept external implementations.

**SPARK/scope interpretation:** pure models, geometry, wrapping, frame diffs, input decoding, progress throttles, choice state and hit testing are candidate Gold layers; OS terminal modes, streams, signal delivery, child processes and synchronization adapters are narrow Ada boundaries. This is an architectural inference from the evidence, not a proof claim. The app evidence supports shared primitives and extension interfaces; it does not by itself settle final Alire crate count or prove the current Aclida split deficient. That comparison belongs to the track synthesis.

Only `workflow/lib-split-study/codex/slices/apps-tools.md` was written. The blind-track restriction was maintained and no delegation was used.

<!-- slice complete -->
