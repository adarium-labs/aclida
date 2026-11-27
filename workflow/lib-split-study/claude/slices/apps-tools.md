# Slice: apps-tools — terminal/UI capabilities really used by package managers, infra tools and interactive TUIs

Reader: Claude track, slice `apps-tools`. Corpus: `existing/cli-apps/{cargo,uv,pnpm,docker-cli,cli,kubectl,k9s,lazygit,fzf,btop}`.
Evidence format: path relative to `existing/cli-apps/`. Items marked `[memory]` come from prior knowledge, not from the clones.
Criticality: **core** (app unusable/obviously degraded without it), **important**, **nice**.
Method note: targeted greps and reads of the UI layer of each app, not a full audit; "absent" means "not found by targeted search".

---

## Part 1 — Package managers

### 1. cargo (Rust)

**Identity.** `cargo/` — Rust workspace. Archetype: package manager (build + resolve + fetch).
Terminal deps (`cargo/Cargo.toml`): `anstream` 21, `anstyle` 22, `anstyle-hyperlink` 23, `anstyle-progress` 24 (OSC 9;4 taskbar/terminal progress), `supports-hyperlinks` 108, `unicode-width` 123, `annotate-snippets` 20 (diagnostic rendering), `clap`+`clap_complete` 43-44, `opener` 80, `tracing`+`tracing-subscriber`+`tracing-chrome` 118-120, `windows-sys` 127, `libc` 74. No TUI crate, no prompt crate.
**UI layer.** Extracted crate `cargo/crates/cargo-util-terminal/src/{shell.rs (752 l), style.rs}`; progress bar in `cargo/src/util/progress.rs` (700 l); job scheduler `cargo/src/compiler/job_queue/{mod,job,job_state}.rs`; JSON messages `cargo/src/util/machine_message.rs`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Status verbs right-aligned ("Compiling", "Finished") | `crates/cargo-util-terminal/src/shell.rs:165-192` (`status`, `status_with_color`, `HEADER` style) | core | Header word + message; `transient_status` (line 172) for lines that get overwritten |
| Verbosity Quiet/Normal/Verbose | `shell.rs:574` enum `Verbosity`; `verbose(callback)` shell.rs:195 lazily formats only in verbose | core | Callback-based lazy message = zero-cost when off |
| warn/error/note with severity styles | `shell.rs:217-231` | core | Distinct styles per severity (`style.rs`) |
| Color choice auto/always/never | `shell.rs:249` `set_color_choice`; enum `ColorChoice` shell.rs:582 | core | Writes through `anstream` which strips ANSI when not a tty |
| Unicode vs ASCII fallback | `shell.rs:297` `err_unicode`; `shell.rs:630-631` `supports_unicode` = `!is_terminal || supports_unicode()` | important | Progress ellipsis `…` vs `...` at `progress.rs:391` |
| OSC 8 hyperlinks | `shell.rs:330-365` (`out_hyperlink`, `err_file_hyperlink`); detection `shell.rs:634-644` | nice | Enabled only if stream colour is AlwaysAnsi; iTerm2 explicitly disabled (shell.rs:639) |
| OSC 9;4 terminal progress (taskbar) | `shell.rs:647-649` `supports_term_integration`; `progress.rs:85,199,247,306` | nice | Emitted alongside the text bar; removed on clear |
| Terminal width detection with 3 states | `shell.rs:540-561` `TtyWidth::{NoTty, Known, Guess}` | core | `Known` forwarded to rustc `--diagnostic-width`; `Guess` only for progress |
| Single-line progress bar (cur/max + msg) | `progress.rs:116-150` `tick`, `tick_now`; bar built char-by-char `progress.rs:353-390` | core | Drawn with `\r`, no cursor movement library at all (`progress.rs:278-298`) |
| Throttled redraw | `progress.rs:90` `Throttle::new()`, `135` `throttle.allowed()` | core | Time-based; first update delayed to avoid flicker on short builds |
| Clear progress before printing a log line | `progress.rs:188-192` `clear`; `shell.rs` `needs_clear` flag (`progress.rs:289-298`) | core | Log lines and the live line interleave by "clear-then-print-then-redraw" |
| Truncation with ellipsis, wide-char aware | `progress.rs:388-400` (`UnicodeWidthChar`) | important | Message trimmed to `max_width - bar - 15` |
| Machine output `--message-format json` | `src/util/command_prelude.rs:399, 751-790` (`MessageFormat::{Human,Short,Json{..}}`); `shell.rs:436` `print_json` | core | JSON lines on stdout, human text on stderr: the stdout/stderr split is the contract |
| Diagnostic rendering with source snippets | `Cargo.toml:20` `annotate-snippets` ; `shell.rs:456` `DEFAULT_TERM_WIDTH` | important | Library-level: spans, labels, colours |
| Subprocess spawn + captured output replay | `src/compiler/job_queue/mod.rs` (header doc, lines 1-110) | core | Output of each job buffered and replayed through the shell |
| Concurrency token (jobserver) | `job_queue/mod.rs:12-60, 126` | n/a UI | Not a terminal feature; worth noting that UI is on the main thread |
| Open URL/browser | `Cargo.toml:80` `opener` | nice | |
| Verbosity from env/config `CARGO_TERM_*` [memory] | n/a | important | `term.color/progress/hyperlinks/unicode` config keys |
| Prompts, pager, TUI, mouse, fuzzy | absent | — | cargo has no interactive input beyond `cargo login` token read [memory] |

**Runtime/concurrency.** Worker threads run rustc; they push `Message`s into a shared `Queue` (`job_queue/mod.rs:75-111`, struct `DrainState` with `messages: Arc<Queue<Message>>` at `:178` and `progress: Progress` at `:188`). **Only the main thread draws.** The drain loop dequeues messages, prints status lines via `Shell`, and calls `progress.tick()`. There is no async runtime and no redraw timer: the throttle is evaluated at each message. Consequence for a library: a progress widget needs an *owner-thread draw* contract plus a cheap `update_allowed()` predicate (`progress.rs:163`).

**Non-TTY / CI.** `shell.rs:369-380` `progress_supported`: off when Quiet, `TERM=dumb`, or `cargo_util::is_ci()`; `is_ci` = `CI` or `TF_BUILD` env set (`crates/cargo-util/src/lib.rs:25-27`). `TtyWidth::NoTty` → `progress_max_width()` is `None` → `Progress` has no state and prints nothing (`progress.rs:72-78`). Colour: `anstream` strips when not a tty. `supports_unicode` returns true for non-tty (`shell.rs:631`) — pipes keep Unicode.

**UX patterns worth reproducing.** (1) Right-aligned status verb column (`shell.rs:165`). (2) `TtyWidth` three-state instead of `Option<usize>` (`shell.rs:540`). (3) Lazy verbose callback. (4) `--message-format` with `json-diagnostic-rendered-ansi` variant (`command_prelude.rs:751-790`) so JSON consumers may still receive pre-coloured human text. (5) Progress shows only after a delay and clears itself on drop (`progress.rs:23`).

**Platform.** `shell.rs:681-702` `#[cfg(windows)]` uses `GetConsoleScreenBufferInfo` for width (`windows-sys`); VT enabling is delegated to `anstream` (`wincon` feature, uv shows the same in `uv/Cargo.toml:119`). `windows.manifest.xml` at repo root.

---

### 2. uv (Rust)

**Identity.** `uv/` — Rust workspace, Python package manager. Archetype: package manager.
Terminal deps (`uv/Cargo.toml`): `indicatif` 205 (unicode-width), `console` 164, `anstream` 119 (auto, wincon), `owo-colors` 221, `terminal_size` 319, `textwrap` 320, `ctrlc` 167, `tracing`/`tracing-subscriber`/`tracing-tree`/`tracing-durations-export` 349-359, `unicode-width` 360, `windows` 368, `clap` 151. No TUI crate.
**UI layer.** `uv/crates/uv-console/src/lib.rs` (371 l; prompts), `uv/crates/uv-command-support/src/{printer.rs (137 l), progress.rs (416 l)}`, per-domain reporters `uv/crates/uv-{install,resolve,project,publish,audit}-*/src/reporters.rs`, `uv/crates/uv-python-discovery/src/reporter.rs`, warnings `uv/crates/uv-warnings/src/lib.rs`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Output mode enum Silent/Quiet/Default/Verbose/NoProgress | `crates/uv-command-support/src/printer.rs:5-15`; `target()` `:48-52` returns `ProgressDrawTarget::hidden()` vs `stderr()` | core | One value controls stdout enabled (`:59-62`), progress target, and verbosity |
| Multi-bar progress via indicatif `MultiProgress` | `uv-command-support/src/progress.rs:6,33,117,195-255` | core | Bars inserted at computed positions (sorted by size) `progress.rs:203-228` |
| Bytes bars with binary units | template `{msg:N.dim} {bar:30.green/black.dim} {binary_bytes:>7}/{binary_total_bytes:7}` `progress.rs:214,231` | core | Message column width recomputed on every insert (`max_len`) |
| Spinner + message + count | `uv-install-operations/src/reporters.rs:21` `{spinner:.white} {msg:.dim} ({pos}/{len})`; `:90` `{bar:20} [{pos}/{len}] {wide_msg:.dim}` | core | Spinner for unknown total; bar when length known |
| Indeterminate row ("name ....") | `progress.rs:255` | important | |
| Percent bar `{prefix} [{bar:20}] {percent}%` | `crates/uv/src/commands/reporters.rs:19, 48` | important | |
| Hidden-target fallback prints a plain line | `progress.rs:238-262` (`multi_progress.is_hidden()` → `writeln!(stderr, "Downloading name (1.2 MiB)")` for files > 1 MiB) | core | Graceful degradation is *explicit content*, not just "nothing" |
| Prompts: confirm, password, username, input | `uv-console/src/lib.rs:8-137`; own slim reimplementation of `dialoguer::Confirm` (doc comment `:6`) | important | Key-by-key loop on `console::Term`; styled `? msg [y/n] › yes` |
| Human readable bytes | `uv-console/src/lib.rs:302` | core | |
| Colour: NO_COLOR > FORCE_COLOR > CLICOLOR_FORCE, `--color` | `crates/uv-static/src/env_vars.rs:1004-1018`; `crates/uv/src/lib.rs:138,570` `anstream::ColorChoice::write_global` | core | Global colour switch set once |
| `UV_NO_PROGRESS` | `uv-static/src/env_vars.rs:455` | important | |
| Warnings once / with error chain | `uv-warnings/src/lib.rs:126,147` macros `warn_user_once!`, `warn_user_once_with_chain!` | important | Dedup of repeated warnings |
| `--output-format` (cache size, audit) | `uv-cli/src/lib.rs:47,762` | important | json/text per command, not global |
| tracing-based verbosity (-v/-vv) | `uv/Cargo.toml:349-359` | important | Debug logs separate from UX output |
| Tables | not found; uv prints plain aligned lines | — | |
| Pager, full-screen TUI, mouse, fuzzy | absent | — | |

**Runtime/concurrency.** tokio async [memory]; each reporter implements a trait callback (e.g. `install::Reporter::on_progress`); bar state is behind a `Mutex` (`progress.rs:198` `state.lock().unwrap()`). indicatif owns the redraw (own rate-limited draw target, `ProgressDrawTarget::stderr()`) [memory]. **Logs interleave with live bars through indicatif's `MultiProgress::println`/suspend [memory]**, not custom code.

**Non-TTY/CI.** indicatif's `stderr()` target auto-hides when stderr is not a tty [memory]; uv additionally has `Printer::NoProgress`. When hidden, large-download lines are printed plainly (`progress.rs:238-262`) — the test hook `HAS_UV_INTERNAL__TEST_NO_CLI_PROGRESS` (`:241`) shows that this is tested separately.

**Patterns.** (1) Reporters per domain + single `Printer` handle. (2) Bytes-bar column alignment recomputed as names arrive. (3) Hand-rolled minimal prompt instead of pulling dialoguer (same concern an Ada library has: keep prompts small). (4) Warn-once dedup.

**Platform.** `anstream` feature `wincon` (`Cargo.toml:119`); `windows` crate 368; `ctrlc` 167 for SIGINT/console ctrl events.

---

### 3. pnpm (TypeScript + in-progress Rust port)

**Identity.** `pnpm/` — monorepo; legacy TS tree `pnpm/pnpm11/`, Rust port `pnpm/pnpm/crates/*` (many crates incl. `default-reporter`, `reporter`, `ffi-terminal`, `ffi-signal`, `ffi-process`). Archetype: package manager. UI layer reviewed in the TS tree (`pnpm/pnpm11/cli/default-reporter/`).
Terminal deps (`pnpm11/cli/default-reporter/package.json`): `ansi-diff` 49, `boxen` 50, `chalk` 51, `cli-truncate` 52, `pretty-bytes` 54, `pretty-ms` 55, `rxjs` 57, `stacktracey` 59, `string-length` 60.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Reporter selection default / append-only / ndjson / silent | `pnpm11/pnpm/src/reporter/index.ts:8,20-52`; selector `pnpm11/pnpm/src/main.ts:315-320` (`config.ci || !isTTY → append-only`) | core | Four renderers over one log-event stream |
| Structured log event stream (ndjson) | `reporter/index.ts:48` case `'ndjson'`; `core-loggers` package | core | **Reporter is decoupled from core: core emits typed events, reporters render** |
| Live region = differential redraw of a multi-line frame | `default-reporter/src/liveOutput.ts:1-40` (`ansi-diff`, `ERASE_TO_END_OF_DISPLAY \x1b[0J`) | core | Frame diff, resize detection (`differWidth`), overflow commit to scrollback (`committedLines`) |
| Pause live region while a prompt owns the terminal | `liveOutput.ts:28` `promptActive` | important | Prompt/live-region arbitration |
| Width = columns-2, min 1 | `default-reporter/src/index.ts:28-32` | important | Guards zero width |
| Throttled progress (resolved/fetched counters) | `reporterForClient/reportProgress.ts:9-71` (`throttle` operator injectable) | core | |
| Per-package diff summary (+/-) | `reporterForClient/pkgsDiff.ts`, `reportSummary.ts` | important | Coloured +++/--- bars [memory] |
| Lifecycle script output prefixed per package | `reporterForClient/reportLifecycleScripts.ts` | important | Concurrent subprocess logs line-prefixed and live-tailed |
| Colour always/never → `FORCE_COLOR` env | `pnpm11/pnpm/src/main.ts:282-290` | core | Admitted fragile: comment says "already late" (`:289`) — set colour *before* any styling |
| Truncation with ANSI-aware width | `cli-truncate`, `string-length` deps (`package.json:52,60`) | core | |
| Boxen box for update notices | `package.json:50`, `reporterForClient/reportUpdateCheck.ts` | nice | |
| Interactive prompts (enquirer) for `update -i`, publish OTP | `pnpm11/releasing/commands/src/publish/utils/shared-context.ts`; `registry-access/commands/src/common.ts` | important | Multi-select list with filtering [memory] |
| Error rendering with stack/hints | `default-reporter/src/reportError.ts` | important | |
| Pretty duration/bytes | `package.json:54,55` | core | |

**Runtime.** Rx observable pipeline: log stream → per-topic observables → `mergeOutputs.ts` → string frames → `renderLiveOutput`. Single-threaded Node event loop; progress throttling via Rx operator. Resize handled by comparing stored width each frame (`liveOutput.ts:19`).

**Non-TTY/CI.** `main.ts:318` is the clearest rule found in the slice: **append-only reporter if `ci` config or stdout not a TTY**, else live. Append-only prints each event as a line (`index.ts:40-42` `printAppendOnlyOutput`). `silent` when loglevel silent (`main.ts:316`).

**Patterns.** (1) Event bus + pluggable renderers (human live / append-only / ndjson / silent). (2) Live frame diffing with scrollback overflow commit. (3) Prompt pauses redraw.

**Platform.** Rust port has `ffi-terminal`, `ffi-signal`, `ffi-process` crates (`pnpm/pnpm/crates/`) — an isolated FFI/OS boundary layer, parallel to the SPARK_Mode Off boundary idea.

## Part 2 — Container / infra tools

### 4. docker-cli (Go)

**Identity.** `docker-cli/` — Go, cobra. Archetype: container/infra tool. Terminal deps (`docker-cli/vendor.mod`): `moby/term` 45 (raw mode, winsize), `golang.org/x/term` 66, `mattn/go-runewidth` 34, `docker/go-units` 26 (human sizes), `spf13/cobra` 52, `spf13/pflag` 53. **No colour library and no TUI library** (grep of vendor.mod found none; colour is not a docker CLI concern beyond what the daemon streams).
**UI layer.** `cli/streams/{in,out,stream}.go` (typed In/Out with `IsTerminal`), `cli/command/formatter/` (Go-template + table), forked `cli/command/formatter/tabwriter/`, `internal/jsonstream/display.go` (progress), `cli/command/container/{tty,attach,hijack,stats}.go`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Typed stream abstraction with tty flag, raw mode, restore | `cli/streams/in.go:49-81` (`IsTerminal`, `SetRawTerminal`, `RestoreTerminal`, `SetIsTerminal` for tests); `cli/streams/out.go:44-73` | core | Streams are injected, so tests flip tty on/off (`telemetry_utils_test.go:139`) |
| `--format` Go templates, `table`/`json`/`raw`/`pretty` keys | `cli/command/formatter/formatter.go:17-25, 46-62, 85` | core | `table` prefix = header row + template columns; `json` = `{{json .}}`; `DefaultQuietFormat = {{.ID}}` (`-q`) |
| Elastic tab stops table alignment (own fork) | `cli/command/formatter/tabwriter/tabwriter.go:5-16` ("elastic tabstops", fork of Go text/tabwriter) | core | Fork made ANSI/width-aware-ish; the std lib one is frozen |
| Human sizes | `cli/command/formatter/buildcache.go:12,148` `units.HumanSizeWithPrecision` | core | |
| Streaming JSON-message progress (pull/push/build/load) | `internal/jsonstream/display.go:46-64` wraps `jsonmessage.DisplayJSONMessagesStream(reader, stream, fd, isTerminal, aux)`; used `cli/command/image/{pull:113,load:100,build,push,import}.go` | core | **Server sends progress as JSON events; client renders per-layer lines using cursor-up/clear when tty, plain lines when not** |
| Watch/refresh full-screen-ish view (`docker stats`) | `cli/command/container/stats.go:286-348`: frame built into `frameBuf`, `\033[H` home, `\033[K` per-line clear, `\033[H\033[J` clear screen, single write per tick to avoid flicker; ticker loop `:318` | core | No alt-screen; repaint-in-place with home+erase-line |
| Attach to container: raw tty passthrough, detach keys | `cli/command/container/attach.go:22,67,73-77,101` (`--detach-keys`, config default `DetachKeys`) | core | Key sequence matcher on a raw stdin stream |
| Terminal resize propagation | `cli/command/container/tty.go:79-98` `MonitorTtySize` (SIGWINCH on Unix `:98`, polling on Windows `:82`) | core | Initial resize after attach (`attach.go:185-187`) |
| Signal proxying to container | `attach.go:113-116` `ForwardAllSignals` | core | Ctrl-C forwarded as container signal when not tty |
| Plugins as external executables | `cli-plugins/manager`, `cli-plugins/plugin`, `cli-plugins/hooks` | important | Hooks print post-command hints; `DOCKER_CLI_HINTS` env (`cli/command/cli.go:190`) |
| Telemetry of tty-ness | `cli/command/telemetry_utils.go:107-109` | nice | Shows the 3 stream tty bits are first-class facts |
| Prompts | confirmation only (`docker system prune`) [memory]; no select/multiselect | important | |
| Pager, colour, spinners, hyperlinks | absent | — | |

**Runtime.** Synchronous cobra command; goroutines for streaming (attach copies stdin→conn, conn→stdout, resize watcher, signal forwarder). `docker stats` uses a ticker plus a goroutine collecting per-container stats into a snapshot (`stats.go:318 snapshot()`); rendering is single goroutine.

**Non-TTY.** `jsonmessage` gets `isTerminal` (`display.go:64`): off → one line per event, no cursor control. `stats --no-stream` avoids repaint [memory]. Format templates make pipelines first-class (`--format '{{.ID}}'`).

**Patterns.** (1) `--format` with Go template as the *universal* machine interface (no `--json` flag at all for ps: `json` key). (2) Server-driven progress events: the client is a pure renderer. (3) Single-write frame to avoid flicker (`stats.go:292`). (4) Injected typed streams.

**Platform.** `streams/out.go:52` Windows: raw mode disables LF→CRLF translation; `tty.go:82` Windows resize polled (no SIGWINCH); `cli/command/image/build/context_windows.go`.

---

### 5. gh — GitHub CLI (`existing/cli-apps/cli`) (Go)

**Identity.** `cli/` — Go (cobra), GitHub CLI. Archetype: infra tool / API client. Terminal deps (`cli/go.mod`): `charm.land/bubbletea/v2` 9, `charm.land/glamour/v2` 10 (markdown rendering), `charm.land/huh/v2` 11 (forms), `charm.land/lipgloss/v2` 12, `AlecAivazis/survey/v2` 13 (legacy prompts), `briandowns/spinner` 17, `charmbracelet/x/ansi` 20, `cli/go-gh/v2` 21 (jq, templates, tableprinter, term), `mattn/go-colorable` 41, `mattn/go-isatty` 42, `mgutz/ansi` 43, `golang.org/x/term` 60, indirect `colorprofile`, `ultraviolet`, `x/termios`, `x/windows` 79-86. **The only app in the slice using the charm stack.**
**UI layer.** `cli/pkg/iostreams/{iostreams.go (656 l), color.go, console.go, console_windows.go, epipe_*.go, untrusted.go}`, `cli/internal/prompter/{prompter.go, huh_prompter.go, multi_select_with_search.go}`, `cli/internal/tableprinter/table_printer.go`, `cli/pkg/cmdutil/json_flags.go`, `cli/pkg/markdown`, `cli/pkg/jsoncolor`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Central IOStreams object (in/out/err, tty bits, colour, pager, spinner, width) | `pkg/iostreams/iostreams.go:71,101-199,426` | core | Everything below hangs off this one injected struct |
| Colour enabled / 256 / truecolor / labels / theme | `iostreams.go:101-158`; `ColorScheme()` `:434`; accessible colours `:467` | core | `colorOverride` for tests; `TerminalTheme()` light/dark `:145` |
| tty detection incl. `GH_FORCE_TTY`, Cygwin | `iostreams.go:182-192` (`IsStdoutTTY`, `isCygwinTerminal`) | core | Windows Git-Bash/mintty pty handled |
| Pager with `$PAGER`/`GH_PAGER`, only if stdout is tty | `iostreams.go:209-265` (`StartPager`: skips if empty, `cat`, or !tty; strips `PAGER=` from child env to avoid recursion) | core | Pager is a *subprocess* fed by pipe |
| Spinner / progress indicator on stderr | `iostreams.go:300-376`: `spinner.CharSets[11]`, 120 ms, cyan, writer `ErrOut` `:332-334` | core | Disable via `SetSpinnerDisabled`; **degrades to textual "Working…" line** `:304-316, 343-350` |
| Never-prompt rule | `iostreams.go:276-286` `CanPrompt` = !neverPrompt && stdin tty && stdout tty | core | Prompts auto-disabled in scripts; env `GH_PROMPT_DISABLED` [memory] |
| Prompter interface: Select, MultiSelect, MultiSelectWithSearch, Input, Password, Confirm, ConfirmDeletion, MarkdownEditor | `internal/prompter/prompter.go:20-52` | core | Interface so tests and **accessible** implementation swap in (`accessiblePrompter` `:83`; `SetAccessiblePrompterEnabled` `iostreams.go:475`) |
| Searchable multiselect with async search callback | `prompter.go:24-32` (`searchFunc(query) MultiSelectSearchResult`) | important | Type-to-search against remote API |
| External editor for markdown | `prompter.go:49-52, 55` `New(editorCmd, io)` | important | `GH_EDITOR`/`EDITOR` |
| Alternate screen buffer for TUI-like views | `iostreams.go:381-412` writes `\x1b[?1049h`; restores on SIGINT (`signal.Notify` `:391`); gated `:553` by tty + capability (`hasAlternateScreenBuffer` `console_windows.go:5`) | important | Used for `gh run view --watch` style refresh [memory] |
| Table printer: headers upper-cased, colour header, truncation to width, TTY-vs-pipe different output | `internal/tableprinter/table_printer.go:19-23, 47-85` (`New(ios, headers)`, `maxWidth = ios.TerminalWidth()` else 80 `:48-51`, `WithTruncate`) | core | TTY: aligned padded columns; non-TTY: tab-separated raw rows [memory, from go-gh tableprinter] |
| Relative time field | `table_printer.go:26` `AddTimeField` | nice | |
| JSON export + `--jq` + `--template` | `pkg/cmdutil/json_flags.go:26-51, 124-125` (`AddJSONFlags(cmd, &exporter, fields)`; imports go-gh `jq` and `template` pkgs 16-17) | core | **`--json fields`** validates field names against a declared list (`jsonfieldstest`) |
| Colourised JSON | `pkg/jsoncolor` | important | Only when stdout tty |
| Markdown rendering in terminal | `charm.land/glamour/v2` (go.mod:10), `pkg/markdown` | important | Used for issue/PR bodies |
| Terminal width default | `iostreams.go:426-433` (fallback `DefaultWidth`) | core | |
| Untrusted-content sanitisation | `pkg/iostreams/untrusted.go`, `iostreams.go:495` `SetContentSanitization` | important | **Strip control/ANSI sequences from server-provided text** before printing (security) |
| EPIPE handling | `pkg/iostreams/epipe_other.go`, `epipe_windows.go` | important | Quietly exit on broken pipe (`gh … | head`) |
| Huh/bubbletea forms | `internal/prompter/huh_prompter.go` | important | Rich prompts in tty; survey legacy fallback |
| Hyperlinks, mouse, fuzzy list | not found | — | |

**Runtime.** Synchronous commands; spinner runs in its own goroutine guarded by `progressIndicatorMu` (`iostreams.go:343-350`); alt-screen restore watches a signal channel in a goroutine (`:391-394`). bubbletea/huh own their loops only for the duration of a prompt.

**Non-TTY/CI.** Layered switches: stdout tty bit → colour, pager, table mode, spinner; stdin+stdout tty → prompts (`CanPrompt` `:276`); `neverPrompt`; spinner disabled → textual line; width fallback. Test hooks `SetStdoutTTY` etc. (`:162-199`) show that these bits are explicit parameters.

**Patterns.** (1) *One IOStreams object* — the thing an Ada `Terminal_Context` must be. (2) Output mode switches per stream, never global. (3) Prompter as interface with accessible variant. (4) Sanitise untrusted text. (5) Table printer that knows tty vs pipe. (6) jq/template integrated as `--jq/--template` (extension hooks, library out of scope).

**Platform.** `console_windows.go` (VT enabling, alt-screen capability), `epipe_windows.go`, Cygwin tty check (`iostreams.go:190`).

---

### 6. kubectl (Go)

**Identity.** `kubectl/` — Go (cobra), module `k8s.io/kubectl` (`go.mod:3`). Archetype: infra tool. Terminal deps (`go.mod`): `liggitt/tabwriter` 19, `moby/term` 22, `exponent-io/jsonpath` 13, `fatih/camelcase` 14, `sigs.k8s.io/yaml` 49, `kyaml` 46, `Azure/go-ansiterm` 53 (indirect, Windows VT), `cobra/pflag` 26-27. **No colour, no spinner, no prompt library.** Printers live in `k8s.io/cli-runtime` (not in this clone) — the clone shows only configuration of them.
**UI layer.** `kubectl/pkg/cmd/get/{get.go, get_flags.go, humanreadable_flags.go, customcolumn.go, table_printer.go, sorter.go}`, `pkg/cmd/exec/exec.go`, `pkg/cmd/logs/logs.go`, `pkg/cmd/util/editor/`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| `-o` output: json, yaml, name, wide, go-template, go-template-file, jsonpath, jsonpath-file, custom-columns, custom-columns-file | `pkg/cmd/get/get_flags.go:79-94, 134`; `humanreadable_flags.go:63` (`wide`) | core | Single `PrintFlags` struct picks a `ResourcePrinter` |
| Server-side table + client column rendering | `humanreadable_flags.go:88-92` `printers.NewTablePrinter(PrintOptions{Wide, …})`; `get.go:218` `--no-headers` | core | Table comes from server as column definitions + cells |
| Custom columns / sort-by | `get/customcolumn.go:29,168` (liggitt/tabwriter), `get/sorter.go` | important | Tabwriter that handles trailing/ANSI-free alignment; type-checked `*tabwriter.Writer` reuse |
| Watch mode | `get.go:182-184` `--watch`, `--watch-only`, `--output-watch-events` | core | List then stream events; each event printed as additional table rows (no screen repaint) |
| Streaming logs, multi-source | `pkg/cmd/logs/logs.go:134-146, 196-210` (`--follow`, `--max-log-requests` default 5, `--prefix`) | core | Concurrent followers with per-line source prefix |
| Exec/attach/port-forward: raw tty + size queue | `pkg/cmd/exec/exec.go:137-160, 196, 289` `SetupTTY` (moby/term `TTY`), `TerminalSizeQueue` | core | Same trio as docker: raw mode, resize, signal |
| Editor launch (`KUBE_EDITOR`/`EDITOR`, default vi, Windows notepad) | `pkg/cmd/util/editor/editor.go:31-45`; `launcher_windows.go`, `crlf/` | important | Temp-file round trip for `kubectl edit`; CRLF-preserving writer for Windows |
| Plugins = executables `kubectl-foo` on `PATH` | `pkg/cmd/plugin.go:108-175` | important | Env `KUBECTL_PATH` passed down |
| Completion, help topics, version | `pkg/cmd/completion`, `options` | important | |
| Colour, progress bars, spinners, prompts, pager | absent | — | Notable: a deep CLI with **zero** decoration |

**Runtime.** Goroutine per log stream, merged to a single writer; client-go informer/watch for `--watch`. No redraw.

**Non-TTY.** Output is identical piped or not (no tty gating found in `get/`). This is why `-o json|jsonpath|custom-columns` carry the weight.

**Patterns.** (1) A *printer interface* selected by `-o` — a table of formats to renderers. (2) Declarative table: server sends column definitions, client only aligns. (3) `--no-headers`, `-o name` for scriptability. (4) `kubectl edit` round-trip through `$EDITOR`.

**Platform.** `go-ansiterm` (indirect, go.mod:53) for Windows VT; `launcher_windows.go`; `editor/crlf`.

## Part 3 — Interactive tools

### 7. k9s (Go, tview/tcell)

**Identity.** `k9s/` — Go TUI dashboard for Kubernetes. Archetype: container/infra TUI dashboard. Deps (`k9s/go.mod`): `derailed/tview` 13 and `derailed/tcell/v2` 12 (forks), `atotto/clipboard` 10, `sahilm/fuzzy` 28, `fsnotify` 15, `go-runewidth` 24, `rivo/uniseg` 318, `fvbommel/sortorder` 16 (natural sort), `mattn/go-colorable` 23, indirect `lipgloss` 131.
**UI layer.** `k9s/internal/ui/` (app.go 296 l, table.go 742 l, key.go, prompt.go, menu.go, crumbs.go, flash.go, pages.go, tree.go, dialog/, splash.go), `k9s/internal/view/` (≈ one file per resource, app.go 821 l, exec.go), `k9s/internal/config/` (hotkey.go, plugin.go, styles.go, k9s.go), `k9s/skins/*.yaml`, `k9s/plugins/*.yaml`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Full-screen app on widget toolkit with page stack | `internal/ui/app.go:36` `tview.NewApplication()`; `:61` `SetRoot(a.Main, true).EnableMouse(cfg)`; `internal/ui/pages.go` | core | Pages = stack of views; esc pops |
| Mouse optional | `internal/ui/app.go:61` `EnableMouse(a.Config.K9s.UI.EnableMouse)` | important | Off by default, config-gated |
| Thread-safe redraw: queue UI mutations | `internal/ui/app.go:74-80` `QueueUpdateDraw`; used 8× in `internal/view/app.go:122,435,556,578,642,655` | core | Background goroutines never touch widgets directly |
| Sortable, filterable resource table with selection, wide/plain columns | `internal/ui/table.go:42-110` (`sortCol`, `toggleSortCol`, `manualSort`); `internal/model1/table_data.go` | core | Natural sort via `sortorder` |
| `/` filter prompt, `:` command prompt, fuzzy | `internal/ui/prompt.go:157,304` (filters control chars from input); `internal/dao/log_items.go` + `model1/table_data.go` use `sahilm/fuzzy` | core | Command prompt with autocomplete + history [memory] |
| Hotkeys + key action tables per view; user-defined hotkeys | `internal/ui/key.go:13-40` (extra key constants, names `?`, `/`, `space`); `internal/ui/action.go`; `internal/config/hotkey.go:18-20` `hotKeys:` YAML | core | Key→action map per view; menu bar is generated from the action map (`ui/menu.go`) |
| Skins/themes in YAML (named colour anchors) | `skins/dracula.yaml:1-24` (anchors, `k9s.body.fgColor`…); loader `internal/config/styles.go` | important | Per-context skin possible [memory] |
| Plugins = external command bound to key, with scopes and `dangerous` flag | `plugins/argocd.yaml:1-30`; `internal/config/plugin.go` | important | Shell-outs with env variables ($CONTEXT, $NAME…) |
| Suspend TUI to run subprocess (edit, shell, exec) | `internal/view/exec.go:108-121` `a.Halt(); defer a.Resume(); a.Suspend(func(){ execute(...) })` | core | Tear down screen, run child on real tty, restore |
| External editor | `internal/view/exec.go:123` `edit(a, opts)` | important | |
| Auto-refresh with configurable rate; cancellable model | `internal/config/k9s.go:41` `refreshRate`; `internal/view/browser.go:261` `context.WithCancel`, `:277` `refresh()`; `ticker`/goroutine `:181` | core | Model updates via informers [memory], view throttled by rate |
| Clipboard | `go.mod:10` atotto/clipboard; `internal/view/clipboard.go` | nice | |
| Crumbs, flash messages (transient status), splash, dialogs | `internal/ui/{crumbs,flash,splash}.go`, `ui/dialog/` | important | Flash = timed status bar message |
| Read-only mode / dangerous action gating | `internal/config/k9s.go:44` `readOnly` | important | App-level policy |
| fsnotify config hot reload | `go.mod:15` | nice | |
| Unicode width | `go.mod:24,318` | core | |
| Colour profiles/NO_COLOR | not found | — | skins give truecolor hex, no degradation path found |

**Runtime.** tview single UI goroutine + `QueueUpdateDraw` from workers; per-view model with its own cancel context and refresh ticker; `Halt()/Resume()` around suspension; Ctrl-C bound as a normal key action (`internal/view/app.go:264` `tcell.KeyCtrlC → quitCmd`) because the terminal is raw.

**Non-TTY.** None beyond a CLI sub-mode; k9s is TTY-only (the dashboard).
**Platform.** tcell handles Windows console; k9s ships Windows builds [memory]. Plugin examples use PowerShell (`plugins/argo-rollouts-powershell.yaml`).

**Patterns.** (1) UI-thread discipline via queued closures. (2) Per-view `action map → menu` single source for help line + dispatch. (3) Skin files with named palette anchors. (4) Suspend/Resume for child processes. (5) Dangerous actions gated by read-only.

---

### 8. lazygit (Go, own gocui fork over tcell)

**Identity.** `lazygit/` — Go git TUI. Deps (`lazygit/go.mod`): `gdamore/tcell/v3` 19, `creack/pty` 18, `sahilm/fuzzy` 33, `ozeidan/fuzzy-patricia` 46, `atotto/clipboard` 14, `xo/terminfo` 42, `samber/lo` 34, `spf13/afero` 38; own `pkg/gocui` (forked gocui) and `pkg/theme`.
**UI layer.** `lazygit/pkg/gocui/{gui.go, tcell_driver.go, view.go?, keybinding.go, task_manager.go, text_area.go, scrollbar.go, escape.go, color_scheme.go}`, `lazygit/pkg/gui/{context/, controllers/, filetree/, status/}`, config `pkg/config/user_config.go`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Layout engine: named rectangles with `SetView(name,x0,y0,x1,y1)`, z-order ops | `pkg/gocui/gui.go:452-550` (`SetView`, `SetViewBeneath`, `SetViewOnTop`, `SetViewOnBottom`) | core | Immediate-mode layout: a `layout` callback recomputes every frame |
| Frame/title/subtitle/list-footer/scrollbar drawing | `gui.go:1334-1600` (`drawFrameEdges`, `drawTitle`, `drawSubtitle`, `drawListFooter`), `scrollbar.go` | core | |
| Colour modes: 256 / truecolor | `gui.go:52-66` (`Output256`, `OutputTrue`) | core | |
| Mouse, bracketed paste, focus events | `gui.go:1151-1162` (`EnablePaste`, `EnableMouse` toggled when `g.Mouse` changes, `EnableFocus`); click bindings `gui.go:729` `SetViewClickBinding`; tests `double_click_test.go`, `modified_click_test.go` | core | Double-click, modifier-click supported |
| Event queue with UI thread; background-safe update calls | `gui.go:906-928` (`Update`, `UpdateBackground`, `UpdateContentOnly`); queue + doorbell `gui.go:829-882`; poll goroutine `gui.go:1136-1148` | core | Content-only updates skip layout (render perf) |
| Render-on-demand tasks, lazy loading of big output | `pkg/gocui/task_manager.go`, `task.go` | core | View content produced by cancellable tasks |
| Suspend/resume for external programs; SIGCONT handler | `gui.go:1611-1613` ("screen must not be touched while suspended"); `pkg/gui/controllers.go:108` `SuspendResume` helper; `pkg/gui/gui.go:1022` `InstallResumeSignalHandler` | core | |
| PTY for subprocess output (so git sees a tty, colour/pager works) | `pkg/commands/oscommands/cmd_obj_runner.go:261-264, 297` (`ShouldUsePty`, `getCmdHandlerPty`) | core | Child output parsed incl. ANSI by `gocui/escape.go` |
| ANSI escape interpretation into cells | `pkg/gocui/escape.go`, `escape_test.go` | core | Required to show coloured `git diff` / pager output |
| Pager integration (external diff renderer e.g. delta) | `pkg/config/user_config.go:312, 385-403` (`delta --dark --paging=never`) | important | Pager output captured through pty and rendered inside a view |
| Fuzzy filtering of lists | `pkg/gui/context/filtered_list.go:73-101`; `pkg/gui/filetree/file_filter.go:25` | core | `fuzzy.Source` adapter over typed list |
| Text area (multi-line input) | `pkg/gocui/text_area.go` | important | Commit message editor |
| Themes: dark/light, active/inactive border colours, selected line bg | `pkg/config/user_config.go:138-150, 240-255` (`Theme`, `DarkTheme`, `LightTheme`) | important | Light/dark selected from terminal background query |
| User keybinding config | `pkg/config/keybinding.go`; `gocui/keybinding.go` | core | Every action rebindable; cheatsheet generated (`pkg/cheatsheet`) |
| Nerd-font icons with version switch | `user_config.go:176-180` | nice | |
| Clipboard | `go.mod:14`; `pkg/gui/controllers/main_view_controller.go:504` | nice | Copies *plain text* of selection (strips decorations) |
| i18n | `pkg/i18n/english.go` (+ other langs) | important | |
| Custom commands | `user_config.go:30` | important | |
| Windows | `pkg/gocui/gui_windows.go:5-45` (`getTermWindowSize`); `config/file_lock_windows.go`; `config_windows.go` | important | |

**Runtime/concurrency.** Poll goroutine `pollEvent()` → `gEvents` channel (`gui.go:1136-1148`); main loop drains events, user closures (`Update`) and renders; background workers use `UpdateBackground`; render tasks cancellable (`task_manager.go`). `status_manager` claims/release "render loop" for animated statuses (`pkg/gui/status/status_manager.go:24`).
**Non-TTY.** TTY only; `lazygit` refuses to start without a tty [memory]. Child git commands run with/without pty depending on need.
**Patterns.** (1) Update-closure queue with three priorities (full / background / content-only). (2) PTY + ANSI parser to embed other programs' output. (3) Context stack (focus contexts) with per-context keybindings + controllers. (4) Config schema is generated (`pkg/jsonschema`).

---

### 9. fzf (Go, own renderer)

**Identity.** `fzf/` — Go fuzzy finder. Deps (`fzf/go.mod:1-13`): `gdamore/tcell/v2` (only for Windows/`-tags tcell`), `charlievieth/fastwalk` (parallel dir walk), `junegunn/go-shellwords`, `mattn/go-isatty`, `rivo/uniseg`, `golang.org/x/sys`, `golang.org/x/term`. **Two renderers behind one interface:** `src/tui/light.go` (1880 l, own ANSI renderer, default on Unix) and `src/tui/tcell.go` (1183 l; build tag `tcell || windows`, `tcell.go:1`), `src/tui/tui.go` (1527 l; `NewFullscreenRenderer` `tui.go:938`; `NewLightRenderer` `light.go:221`).
**Core files.** `src/terminal.go` (8966 l: UI state machine, preview, actions), `src/algo/algo.go` (1341 l matcher), `src/matcher.go`, `src/pattern.go`, `src/reader.go`, `src/core.go`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Inline (non-fullscreen) TUI: `--height` renders below the cursor without alt-screen | `src/options.go:69-75` (`--height=[~][-]HEIGHT[%]`, `--min-height`); `light.go:221` `NewLightRenderer(..., fullscreen bool, maxHeightFunc)` | core | The distinguishing capability: partial-screen app that restores terminal on exit (`clearOnExit` param) |
| Fuzzy matcher (V2 DP with bonuses; V1 fast path; exact/prefix/suffix/equal) | `src/algo/algo.go:50-125` (design comments: boundary/camelCase/consecutive bonuses, gap penalty); SIMD helpers `indexbyte2_amd64.s`, `indexbyte2_arm64.s`, `SIMD.md` | core | Perf is a first-class concern |
| Parallel matching across partitions | `src/matcher.go:44-73` (`partitions = runtime.NumCPU()`, per-partition `slab`) | core | Slab allocators avoid GC churn |
| Streaming input + incremental re-search | `src/core.go:18-19` (Reader→EvtReadNew→Matcher; Terminal→EvtSearchNew→Matcher), `:86` `eventBox`, `:210` `go reader.ReadSource`, `:360` `go matcher.Loop()` | core | Results shown while input still arrives |
| Result cache, merger of per-partition sorted results | `src/cache.go`, `src/merger.go`, `src/chunklist.go` | core | |
| Layout options: default/reverse/reverse-list, border styles + labels, margin/padding | `src/options.go:84-91` (`--layout`, `--border[=STYLE]`, `--border-label[-pos]`) | important | |
| Preview window (runs a command, ANSI rendered, scrollable, position/size/toggle) | `options.go:171` `--preview-label-pos`; `src/terminal.go` (preview), `src/ansi.go` | core | Subprocess output → ANSI parser → cells |
| Key actions / bindings / `--bind` DSL with events (`reload`, `execute`, `become`, `change`) | `src/actiontype_string.go`, `terminal.go`, `functions.go` | core | Declarative key→action-list; actions can spawn processes, reload source |
| Theme: dark/light/none + per-element colour spec, 256-colour defaults | `options.go:1426-1430` (`Dark256`, `Light256`); `tui.go` `ColorTheme` | core | `--color` string DSL |
| NO_COLOR | `src/options.go:726-728` → `tui.NoColorTheme`; `--no-color`/`+c` `:2910` | core | |
| Mouse (on by default, `--no-mouse`) | `options.go:2908`; `NewLightRenderer(..., mouse bool,...)` | important | |
| Multi-select, history file, query/`--filter` non-interactive mode | `src/history.go`; `core.go` `opts.Filter` (`:206 … opts.Filter == nil`) | core | `--filter` = same matcher, no TUI, prints matches |
| Tmux/zellij popup integration | `src/tmux.go`, `src/zellij.go`, `options.go:2692` `--tmux`/`--popup` | nice | Spawns itself inside a multiplexer popup |
| Shell integration scripts (key bindings, completion) | `shell/` dir; `install` | important | Bash/zsh/fish snippets |
| Directory walker | `go.mod:5` `fastwalk`; `src/reader.go` walker opts (`core.go:210`) | important | Default source when stdin is a tty |
| Reading from `/dev/tty` while stdin is a pipe | `light.go:221` `ttyin *os.File`; `src/tui/ttyname_unix.go`, `ttyname_windows.go` | core | stdin carries data; keyboard comes from the controlling tty |
| Unicode width, ANSI-aware width/truncate, tabstop | `go.mod` uniseg; `options.go` tabstop; `tui.go`/`terminal.go` | core | |
| Env/opts: `FZF_DEFAULT_OPTS`, `FZF_DEFAULT_OPTS_FILE` | `src/options.go:244-245` | important | Config by environment |
| HTTP listen/control server (`--listen`) | `src/server.go` | nice (out of scope) | |

**Runtime/concurrency.** goroutines: reader, matcher loop (spawns per-partition workers), terminal UI loop, preview runners; coordination via a typed `EventBox` (`core.go:86`) — events are *coalesced* (latest wins), not queued. Terminal renderer is single-threaded.
**Non-TTY.** `--filter` bypasses TUI entirely (`core.go:206`); `NO_COLOR` honoured (`options.go:726`). stdin-as-data + `/dev/tty` for keys (`light.go:221`).
**Platform.** Windows: `light_windows.go:19-20` sets `ENABLE_VIRTUAL_TERMINAL_INPUT|PROCESSED_INPUT|EXTENDED_FLAGS` and `ENABLE_VIRTUAL_TERMINAL_PROCESSING|PROCESSED_OUTPUT|DISABLE_NEWLINE_AUTO_RETURN`; `ttyname_windows.go`, `proxy_windows.go`, `winpty.go`, `terminal_windows.go`; tcell renderer is *required* on Windows (`tcell.go:1` build tag).

**Patterns.** (1) Matching core is pure and separable (algo package has no terminal knowledge). (2) Inline mode. (3) Event coalescing. (4) `--bind` mini-language. (5) Two renderers = same logic, different I/O back end (a good fit for an Ada abstract renderer: VT writer vs Windows console).

---

### 10. btop (C++ 23, hand-drawn VT)

**Identity.** `btop/` — C++ resource monitor, CMake (`btop/CMakeLists.txt:25` `CMAKE_CXX_STANDARD 23`, `:160` `Threads`). **No TUI library** (no ncurses): everything is raw escape strings. Platforms: `src/linux`, `src/osx`, `src/freebsd`, `src/netbsd`, `src/openbsd` collectors; **no Windows tree** (`ls src`).
**UI layer.** `src/btop_tools.{hpp,cpp}` (terminal, `Fx`, `Mv`, `Term`; 756 l), `src/btop_draw.{hpp,cpp}` (2551 l: `Draw::`, `Graph`, `Meter`, `Symbols::`), `src/btop_input.cpp` (649 l), `src/btop_theme.cpp` (473 l), `src/btop_menu.cpp`, `src/btop.cpp` (1189 l main loop + signals), `themes/*.theme`.

| Capability | Evidence | Crit. | Notes |
|---|---|---|---|
| Alt-screen, cursor hide/show, clear variants as string constants | `src/btop_tools.hpp:129-150` (`alt_screen`, `normal_screen`, `hide_cursor`, `clear*`) | core | |
| Mouse reporting (1002/1015/1006) + direct-move mode | `src/btop_tools.cpp:751-752` (`?1002h?1015h?1006h`); parsing `src/btop_input.cpp:131-144` (click/drag/release) | important | Mouse regions registered in `mouse_mappings` (`btop_input.cpp:88`) |
| Synchronized output (BSU/ESU) to remove tearing | `btop_tools.hpp` `sync_start`, `sync_end` | important | Whole frame wrapped |
| Raw mode via termios save/restore | `btop_tools.cpp:68-84, 154, 178` | core | |
| Terminal size via atomics, refreshed on SIGWINCH | `btop_tools.hpp:131-132` `atomic<int> width/height`; `btop.cpp:131` resize handler | core | |
| Signal set: INT, TSTP (stop threads, restore tty), CONT (re-init, force resize), WINCH, USR1/USR2 | `btop.cpp:263-317` | core | Full suspend/resume protocol |
| Graph widget: braille / block / tty symbol sets; two series per cell | `btop_draw.hpp:33-62 (Symbols)`, `:104-114 class Graph` ("two representations … two values for each braille character") | core | Rolling time-series with colour gradients |
| Meter widget (bar with gradient) | `btop_draw.hpp:90` `class Meter` | core | |
| Theme files with hex colours, truecolor → 256 fallback | `themes/*.theme`; `btop_theme.cpp:49,155-173` (`rgbs`, `truecolor_to_256`, `hex_to_color`) | core | `-l/--low-color` forces 256 (`btop_cli.cpp:86`) |
| Box layout from config with minimal size computation | `btop_tools.hpp:158` `Term::get_min_size(boxes)`; `btop_draw.cpp` | core | "terminal too small" handling |
| UTF locale detection, forced override | `btop.cpp:944-992`; `--force-utf` `btop_cli.cpp:82` | important | Falls back to ASCII/tty symbols if no UTF |
| Menu/overlay boxes, option editing | `src/btop_menu.cpp` | important | |
| Collector threads vs UI | `btop.cpp:22-29,112-122` (`atomic` flags: `resized`, `quitting`, `should_sleep`, `_runner_started`, `thread_exception`) | core | Separate "runner" thread produces frame strings; main thread owns input and signals |
| Input with timeout via `pselect` and signal mask | `btop_input.cpp:95-109` | core | The loop sleeps in `pselect` so signals/timeouts wake it |
| Key config / vim keys | `btop_input.cpp`, config `btop_config.cpp` | important | |
| Logging | `src/btop_log.*` | nice | |

**Runtime/concurrency.** Main thread: `pselect` on stdin with timeout = update interval; a runner thread collects data and builds draw strings (`Runner` in `btop.cpp`), handing them back with atomics; frame written in one `write` under sync-output. Resizes handled by flag + forced redraw.
**Non-TTY.** `Term::init()` "Check for a valid tty" (`btop_tools.hpp:154`) — exits if not a tty. No machine-readable mode.
**Patterns.** (1) Build the whole frame as a single string and emit once with BSU/ESU. (2) Widgets (Graph, Meter) are pure functions from data + width to strings → a natural SPARK candidate. (3) Theme = flat key→hex file, fallback chain truecolor→256→none. (4) Min-size computation before drawing.
**Platform.** POSIX only; no Windows in this clone (directory listing of `src/`).

---

## Part 4 — Synthesis

### (a) Consolidated capability × app  (C = core, I = important, N = nice, blank = not found)

| Capability | cargo | uv | pnpm | docker | gh | kubectl | k9s | lazygit | fzf | btop |
|---|---|---|---|---|---|---|---|---|---|---|
| Colour output (ANSI styles) | C | C | C | | C | | C | C | C | C |
| Colour choice flag auto/always/never | C | C | C | | I | | | | I (`--no-color`) | I (`--low-color`) |
| NO_COLOR / FORCE_COLOR env | C | C | C | | I [memory] | | | | C | |
| Colour depth fallback (tc/256/none) | | | | | C | | | C | C | C |
| Themes / skins | | | | | I | | I | I | C | C |
| Status verbs (right-aligned) | C | | | | | | | | | |
| Tables / column alignment | | | | C | C | C | C | | | |
| Templated/structured output (json/yaml/jsonpath/template) | C | I | C(ndjson) | C | C | C | | | | |
| Progress bar single | C | C | C | | | | | | | |
| Multi-bar concurrent progress | | C | | C (jsonmessage) | | | | | | |
| Spinner | | C | | | C | | | | | |
| Bytes/ETA/rate formatting | | C | I | C | | | | | | I |
| Logs interleaved with live region | C | C | C | | | | | | | |
| Differential/frame redraw of live region | | C (indicatif) | C | C (stats) | | | C | C | C | C |
| Prompts: confirm | | C | | I | C | | C (dialog) | C | | |
| Prompts: select / multiselect | | | I | | C | | | C | C | |
| Prompts: text / password | | C | | | C | | C | C | | |
| Searchable multi-select | | | | | I | | | | C | |
| Full-screen / alt-screen | | | | | I | | C | C | I (opt) | C |
| Inline (non-alt) partial-screen TUI | | | C | I | | | | | C | |
| Panels / layout engine | | | | | | | C | C | I | C |
| Scrolling lists / tables selectable | | | | | | | C | C | C | |
| Fuzzy matching | | | | | I (search) | | C | C | C | |
| Mouse | | | | | | | I | C | I | I |
| Keybinding config | | | | | | | C | C | C | I |
| Resize handling | I | I | C | C | I | C | C | C | C | C |
| Suspend / resume (job control) | | | | | I | | C | C | I | C |
| Subprocess spawn | C | I | C | C | C | C | C | C | C | |
| PTY / raw-tty passthrough | | | | C | | C | | C | | |
| Streaming output | C | C | C | C | | C | C | C | C | |
| Pager ($PAGER) | | | | | C | | | I | | |
| External editor | | | | | I | I | I | I | | |
| Watch / refresh mode | | | | C | I | C | C | C | | C |
| OSC 8 hyperlinks | N | | | | | | | | | |
| OSC 9;4 terminal progress | N | | | | | | | | | |
| Clipboard | | | | | | | N | N | | |
| Terminal width detection | C | C | C | | C | | C | C | C | C |
| Truncation with ellipsis / ANSI-aware | C | C | C | | C | | | | C | |
| Unicode width / graphemes | C | C | C | | | | C | C | C | C |
| ASCII fallback for unicode | I | | | | | | | | | I |
| i18n | | | | | | | | I | | |
| Config / XDG paths | I | I | I | I | I | I | C | C | I | C |
| Logging/verbosity levels | C | C | C | | I | I | I | I | | N |
| Signals (INT/WINCH/…) | I | I | | C | I | I | C | C | I | C |
| Exit codes | C | C | C | C | C | C | | | C | |
| Sanitise untrusted text | | | I | | C | | I | | | |
| Plugins (external executables) | I | | | I | I | I | I | I | | |
| Windows-specific console code | C | C | I | C | C | C | I | C | C | (none) |
| Non-TTY degradation (explicit) | C | C | C | C | C | C | n/a | n/a | C (`--filter`) | n/a |

### (b) Per-archetype summary

**Package managers (cargo, uv, pnpm) — 3/3 unless noted.**
Needed (3/3): colour + colour-choice flag + NO_COLOR/CI env handling; width detection; ellipsis truncation; logs interleaved with a live region; a throttled progress renderer; machine-readable output (json lines / ndjson); **explicit non-TTY/CI degradation** (all three have a rule: cargo `shell.rs:369-380`, uv `Printer::NoProgress` + hidden target fallback line `progress.rs:238-262`, pnpm `main.ts:318`); subprocess spawning with prefix/replay; verbosity levels.
Common (2/3): multi-bar/concurrent display (uv, pnpm-live), bytes formatting (uv, pnpm), ASCII fallback (cargo; uv via indicatif), prompts (uv confirm/password; pnpm enquirer).
Single-app: OSC 8 + OSC 9;4 (cargo), diagnostic snippets (cargo), boxen notices (pnpm), `ansi-diff` live frame (pnpm).
*Shape:* a **reporter/event-bus** + **renderer chosen by stream capability**; the UI is driven from one thread.

**Container / infra tools (docker, gh, kubectl, k9s).**
Needed (3–4/4): tables with alignment (all but k9s which has its own widget); templated/structured output (docker, gh, kubectl); raw tty + resize + signal forwarding (docker, kubectl; k9s via suspend); watch/refresh (all four); streaming output; subprocess/editor (gh, kubectl, k9s, docker-less); plugin = external executable (4/4); Windows console handling (4/4).
Common (2/4): prompts (gh, k9s), pager (gh), spinner (gh), colour (gh, k9s).
Distinctive: kubectl proves a *deep* CLI works with **zero** decoration; docker proves progress can be *protocol* (JSON events) rather than library code; gh is the one that needs a full *IOStreams* object with prompter, pager, spinner, tty bits, sanitisation; k9s needs the full-screen toolkit (page stack, tables, filter prompt, skins, suspend).
*Shape:* output **format selector** (`-o`/`--format`/`--json --jq`) + table printer + tty-aware stream object; TUI dashboard is a separate heavier layer used by only one app of four.

**Interactive tools (lazygit, fzf, btop; k9s partially).**
Needed (3/3): raw mode, resize, ANSI-aware width, themes with colour-depth fallback, event loop with background-safe update, key dispatch, signals incl. suspend/resume, Windows or explicit non-support, performance (fzf SIMD+parallel; btop single-write frames + sync output; lazygit content-only updates).
Common (2/3): mouse (lazygit C, fzf I, btop I), fuzzy (lazygit, fzf), keybinding config (lazygit, fzf `--bind`), PTY/subprocess (lazygit PTY, fzf preview/execute), alt-screen (lazygit, btop; fzf optional inline).
Single: inline partial-screen mode and `/dev/tty` input while stdin is data (fzf), braille graphs (btop), embed another program's output via PTY+ANSI parser (lazygit).
*Shape:* a **render loop on one thread**, producers on other threads feeding via queue/atomics; renderer abstraction with ≥2 back ends (fzf light/tcell).

### (c) Capabilities absent in all ten apps (by targeted search)

- Rich text widgets of the AI-harness kind (streaming markdown, syntax highlighting) — only gh uses glamour (go.mod:10) for static markdown.
- Rich multi-line *line editor* with history/completion library (readline-style) — none uses one in this slice; fzf's query line and lazygit's `text_area.go` are bespoke.
- Tree view as a general widget — only k9s `ui/tree.go` and lazygit `filetree/` (domain-specific); no app uses a generic tree printer for CLI output.
- Terminal image protocols (sixel/kitty), OSC 52 clipboard — not found (clipboard via `atotto/clipboard` shell-out).
- Text wrapping as a shared service in these apps (only uv's `textwrap` dep `Cargo.toml:320`, kubectl none).
- Accessibility modes other than gh's (`accessiblePrompter` `iostreams.go:475`).
- Declared "forms" (multi-field wizard) outside gh/huh.
- i18n beyond lazygit.

### (d) Library must provide vs app-level concern

| Provide in the library (≥ 2 apps depend on it, or it is hard to get right) | Evidence of need |
|---|---|
| Stream capability record: tty bit per stream (in/out/err), colour level, unicode, width (3-state known/guess/none), hyperlinks, CI flag — injectable for tests | cargo `shell.rs:540`; gh `iostreams.go:101-199`; docker `streams/*.go` |
| Style/colour model with depth degradation + NO_COLOR/FORCE_COLOR/CLICOLOR_FORCE semantics | uv env_vars.rs:1004-1018; fzf options.go:726; btop theme 155-173 |
| Width-aware text: unicode width, ANSI-skipping width, truncate with ellipsis, wrap | cargo progress.rs:388; pnpm cli-truncate/string-length; fzf/k9s uniseg |
| Table renderer with tty/non-tty modes and truncation | gh table_printer.go; docker tabwriter fork; kubectl liggitt/tabwriter |
| Live region + log interleaving (clear-print-redraw), throttle, multi-line frame diff | cargo progress.rs; uv MultiProgress; pnpm liveOutput.ts |
| Progress model (bars, spinner, bytes/ETA) + *non-TTY fallback rendering* | uv progress.rs:238-262; gh spinner fallback iostreams.go:304-316 |
| Prompt set (confirm, select, multi, text, password) + accessible/non-interactive variant + "can prompt" predicate | gh prompter.go, iostreams.go:276; uv-console |
| Raw mode, alt-screen, mouse, bracketed paste, sync-output, resize, suspend/resume as a *terminal session guard* that restores on every exit path | btop signals 263-317; lazygit; gh alt-screen restore on SIGINT |
| Input parser (keys, mouse SGR, paste, focus) | btop_input.cpp:131; gocui; fzf light.go |
| UI event loop with thread-safe "post closure" | k9s `QueueUpdateDraw`; lazygit `Update*`; pnpm Rx |
| Widget primitives with pure layout/draw (list, table, graph, meter, box, scrollbar, text area) | k9s, lazygit, btop |
| Fuzzy matcher (pure, SPARK-friendly) with bonus scoring and position output | fzf algo.go; lazygit/k9s depend on `sahilm/fuzzy` |
| Subprocess spawn with PTY option and output capture; pager and editor launch helpers | lazygit cmd_obj_runner:261; gh StartPager; kubectl editor.go |
| Keymap table (action ↔ key, user override, generated help) | k9s key.go/menu.go; lazygit keybinding; fzf `--bind` |
| Theme loader (flat key → colour) | k9s skins; btop themes; lazygit Theme |
| Signal helpers (INT, WINCH, TSTP/CONT, EPIPE-quiet) | docker tty.go:98; btop; gh epipe |
| Windows console enablement (VT in/out, size, CRLF) | fzf light_windows.go:19-20; docker streams/out.go:52; cargo shell.rs:681 |
| Untrusted-text sanitiser (strip control sequences) | gh untrusted.go; k9s prompt.go:157 |
| Human formatting: bytes, durations, relative time | uv, pnpm, docker, gh |

| App-level concern (do *not* put in the library) | Why |
|---|---|
| What the events/status verbs are (Compiling, Fetching …), event schema and ndjson fields | pnpm core-loggers / cargo machine_message are domain |
| Choosing which `--format`/`-o` keys exist; template/jq/jsonpath engines | Out of scope (data formats); library offers a *format selector hook* + writer |
| Server/protocol-driven progress decoding (docker jsonmessage) | Library offers progress sink API only |
| Resource-specific tables/columns, git views, process collectors | Domain |
| Plugin discovery (`PATH` executables) | Plumbing, trivial; maybe a process helper |
| Config schema (user_config.go) | Library gives XDG path resolution + layered env/file lookup only |
| Telemetry, update checks | Out |
| Fuzzy *sources* (what to match) | Library offers `Match(pattern, text) → score, positions` |

### Mermaid — how the three archetypes layer on shared capabilities

```mermaid
flowchart TB
  subgraph Plumbing[Plumbing: stream caps, env, signals, subprocess/PTY, XDG, logging]
    P1[Stream capability record]
    P2[Signals and job control]
    P3[Process and PTY]
  end
  subgraph Text[Text and style: colour depth, width, wrap, truncate, tables, human formats]
    T1[Style model]
    T2[Width and wrap]
    T3[Table printer]
  end
  subgraph Line[Line mode: live region, progress, spinner, prompts, pager, editor]
    L1[Live region and throttle]
    L2[Progress model plus non-TTY fallback]
    L3[Prompts]
  end
  subgraph Full[Full screen: raw mode, alt screen, input parser, mouse, event loop, widgets, layout, keymaps, themes]
    F1[Terminal session guard]
    F2[Input parser]
    F3[Event loop and widgets]
    F4[Fuzzy matcher]
  end
  PM[Package managers] --> Line
  PM --> Text
  INFRA[Infra CLIs] --> Text
  INFRA --> Line
  INFRA --> P3
  TUI[Interactive TUIs] --> Full
  TUI --> P3
  Line --> Text
  Full --> Text
  Text --> Plumbing
  Line --> Plumbing
  Full --> Plumbing
```

### Top observations for an Ada/SPARK suite

1. **Non-TTY degradation is an explicit, tested contract in every non-TUI app** (cargo `shell.rs:369`, uv `progress.rs:238`, pnpm `main.ts:318`, gh `iostreams.go:304-316`, docker `display.go:64`). A progress API must therefore take a *capability record* and offer a plain-line rendering mode by design, not as an afterthought. This is pure-core, SPARK-friendly logic.
2. **Reporter/renderer separation** (pnpm event stream → default/append-only/ndjson/silent; docker server JSON → renderer; cargo `--message-format`): domain code emits typed events, a renderer chosen by the stream capability record prints them. Maps well to Ada interfaces (`I_` prefix) with a pure state-machine renderer and a thin I/O boundary.
3. **Everything interactive needs a single-thread UI owner with a post-closure/queue entry point** (k9s `QueueUpdateDraw`, lazygit `Update*`, btop atomics + runner thread, fzf event box with coalescing). In Ada, a protected object queue feeding a single task (or the main task) is the natural fit; the pure layers (layout, diff, input parser, fuzzy matcher, width/wrap, table layout, bar/graph/meter drawing) are the SPARK Gold candidates, while raw mode, Windows console, signals and PTY are the documented `SPARK_Mode => Off` boundary (pnpm Rust port isolates the same layer in `ffi-terminal/ffi-signal/ffi-process` crates).
4. kubectl and docker show that for infra CLIs the *format-selector + table printer + injected stream* is far more used than any decoration; gh shows the integrated bundle (IOStreams) users expect; only k9s of the four needs the full-screen toolkit.
5. Sanitising untrusted text before printing (gh `untrusted.go`) and quiet EPIPE exit (gh `epipe_*`) are small security/robustness features absent from most framework designs.

### Caveats on evidence

- Claims tagged `[memory]` were not confirmed in the clone (notably: uv indicatif tty auto-hide, cargo `CARGO_TERM_*`, gh `GH_PROMPT_DISABLED`, docker prune confirmation, lazygit tty refusal, k9s skins per context).
- pnpm: UI inspected in the legacy TS tree `pnpm/pnpm11`; the Rust port `pnpm/pnpm/crates` was only listed, not read.
- kubectl printers are in `k8s.io/cli-runtime` (not cloned); only their configuration was read.
- btop `Runner` internals and `sync_start` call sites were not traced; only declarations were read.
- Line numbers are from targeted reads at the clone's SHAs (`existing/tui-frameworks/MANIFEST.md`).

<!-- slice complete -->

