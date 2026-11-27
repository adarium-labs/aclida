# Review of the Codex track — library-split study (Opus, adversarial)

2026-11-21. Independent review of `workflow/lib-split-study/codex/` (5 synthesis docs,
source notes, 5 slices). The Claude track and `review-of-claude-by-terra.md` were not
read. Read-only: no build, proof, commit or worktree access. ~70 cited anchors were
opened (table at the end). SPARK judgements use GNATprove/SPARK RM knowledge and are
flagged PLAUSIBLE where they were not demonstrated on this code.

## Verdict: **SOUND WITH FIXES**

Evidence discipline is unusually good: 65 of 70 spot-check rows are confirmed, and most of
the rest are loose line pointers (one wording error). The three seams the study
builds on are real and well argued: pure models vs OS drivers, escape bytes kept
out of the text model, and one presentation owner. The study gives Windows real
weight (VT, console records, UTF-16, ConPTY), keeps trust boundaries honest
(G* / Off adapters, "no blanket Gold") and scopes hooks correctly (network,
formats, highlighting). Three issues need fixing before the owner adopts it. The
migration plan conflicts with the 1.0.0 gate. The SPARK tasking posture ignores
the partition-wide profile constraint. The Gold claims over `String_Type` content
are not expressible with today's anystrings contracts. Several dependency edges
also contradict the proposal's own adoption rationale.

Counts: **P0 0 · P1 2 · P2 7 · P3 6**.

## Findings

| ID | P | Status | Diff. | Finding | Evidence | Recommended fix |
|---|---|---|---|---|---|---|
| R1 | P1 | CONFIRMED | M | **"Track 3 freeze then staged migration" is inconsistent with the 1.0.0 gate.** 1.0.0 ships when `libs/cli` is proved. The plan freezes CLI APIs during Track 3, but phase 1 already moves `Terminal_Buffer` into `aclida_render`, and CLI exposes that type: help overrides return it, and `Root_Command` takes `Aclida.Terminal.Terminal` handles. The CLI presentation extraction then lands in phase 7. So either 1.0.0 freezes the old style/terminal API and phases 1–7 become a post-1.0 semver-major break, or 1.0.0 waits for 8 phases. "Pre-release breakage is allowed" is only true before 1.0.0. The plan never says which. | `STATUS.md:91`; `proposed-split.md:97`, `:222-227`, `:232`, `:240-242`, `:247`, `:253`; `libs/cli/src/aclida-cli-help-renderer.ads:32`; `libs/cli/src/aclida-cli-commands-root_command.ads:1857-1858` | Add an explicit owner question: "Is the CLI presentation contract part of the 1.0.0 API?" Recommended: before the CLI API freeze, make one small Track 3 lot that swaps CLI public presentation types for a render-owned `Styled_Text` (phase 1 subset) and drops terminal-handle parameters. Alternative: keep the `Aclida.Terminal.Terminal_Buffer` name stable via a subtype or rename into render. Either way, state where 1.0.0 falls among the 9 phases. |
| R2 | P1 | PLAUSIBLE | M | **The SPARK tasking posture leaves out the profile constraint.** SPARK analyses tasks and protected objects only under the Ravenscar/Jorvik profile. That profile is a configuration pragma with partition-wide restrictions: library-level static tasks, no task hierarchy or allocators, no `select`/abort. The proposal wants a per-session `Host.Run`, "joins owned tasks", stop/restart with generation IDs, and opt-in workers. That lifecycle sits outside the SPARK tasking subset. A library that imposes Jorvik would also constrain every application in the partition (e.g. a cargo-like app that uses `select`). "Silver candidate bounded queue shell" hides this. | `proposed-split.md:26`, `:158-163`, `:178-181`, `:183`; `aclida-source-notes.md` (Task/protected transport row) | Make the queue a sequential SPARK data structure (Gold or Silver) owned by the Step core. Put tasks and protected wrappers in Off driver children by default. Offer an optional Jorvik adapter child only to apps that opt into the profile. Run a 1-day spike: gnatprove plus gnatbind on a mixed-profile partition, before phase 4. Record the result as an ADR. |
| R3 | P2 | CONFIRMED | M | **The Gold functional claims over `String_Type` content cannot be stated yet.** anystrings contracts are length-only (`Post => Length (...) = ...`), with no ghost content model. Under uxstring, `String_Type` is a private wrapper with Off bodies. So "undo restores text", "wrap preserves content", "cursor on grapheme boundary" and the Markdown block invariants cannot be written as contracts over stored `String_Type`. The catalogue nonetheless labels editor and document rows G and ~57 rows Gold overall. | `../anystring/src/strings/uxstring/string_types.ads:53-121`; `capability-catalogue.md:5-12`, C052–C056, C083–C088; `proposed-split.md:27`, `:32` | Ask the owner for one of two options. (a) A ghost content model in anystrings (owner crate): a sequence of code points, with `Slice`/`&` postconditions. (b) Gold cores that run on bounded code-point/cluster index records extracted at the trusted boundary, with `String_Type` only as storage. Until then, relabel these rows "AoRTE + structural (length/index) properties". |
| R4 | P2 | CONFIRMED | S | **The mandatory `widgets → document` edge contradicts the proposal's own rationale.** The proposal says an ordinary user "should not acquire a Markdown grammar". Yet every dashboard, finder or list user (k9s/lazygit/fzf/btop archetype) gets the Markdown parser and transcript cache through widgets. | `proposed-split.md:46-48`, `:68` | Reverse the edge. Document provides its viewer by implementing widgets' view contract (`document → widgets`, optional), or widgets keeps only a generic viewport. Publish a per-archetype closure table to prove each archetype's dependency set is minimal. |
| R5 | P2 | CONFIRMED | M | **`aclida_app` is a grab-bag (logging, config, paths, i18n, process/PTY/ConPTY, pager) with a mandatory `app → runtime` edge.** A user who only needs paths, process or config gets runtime, terminal drivers and termicap. Config precedence is also split: C092 goes to app while CLI keeps value providers and env binding, with no CLI→app edge. That makes two precedence engines. | `proposed-split.md:34`, `:81`, `:98-103`; `capability-catalogue.md:117-118`; `libs/cli/src/aclida-cli-value_providers.ads:311` | Split into `aclida_platform` (paths, pipe/PTY/ConPTY, signals; common only) and a thin runtime-side log/live adapter. Keep one precedence engine: CLI's provider seam. App/platform only supplies providers, such as an XDG file source. |
| R6 | P2 | CONFIRMED | S | **Signal and re-detection ownership is not assigned.** termicap already installs a SIGWINCH handler (a library-level protected singleton plus a self-pipe). The proposal adds "signal adapters" in the terminal/app drivers. With dynamic `Ada.Interrupts` attachment, the second attachment replaces the first, so one of them silently stops receiving signals. Also, termicap's own guidance is to re-`Detect` after SIGWINCH, and plain `Detect` (not only `Detect_Full`) writes a DA1 query. That races the UI reader. The study covers `Probe_Session` raw ownership but misses both points. | `../termicap/src/termicap-sigwinch.ads` (header, `pragma SPARK_Mode (Off)`); `../termicap/src/posix/termicap-sigwinch.adb:105`; `../termicap/src/termicap-capabilities.ads:158-161`; `proposed-split.md:193`, `:198-205` | Make the terminal session the sole consumer of `Termicap.Sigwinch` (or of one signal multiplexer). During a lease, allow only `Termicap.Dimensions` and forbid `Get`/`Detect`. On Windows, take resize from console input records. Add this as an invariant of C031/C033. |
| R7 | P2 | CONFIRMED | S | **The "pure" render crate depends on termicap.** termicap brings C/termios bodies, win32ada on Windows, protected caches and a process-wide `Override_Mode`. It is not proved: its manifest says "not yet verified end-to-end", and `prove.sh` never proves external crates. Today's style API also defaults a parameter to `Termicap.Capabilities.Get`, which is detection hidden in a default expression. The proposal says imports "must not call detection" but gives no mechanism. | `proposed-split.md:85`, `:89-91`; `libs/style/src/aclida-style.adb:830-835`; `../termicap/alire.toml` (long-description, Architecture notes); `tools/prove.sh:528-531` | Render defines its own capability value record (colour level, hyperlinks, Unicode level, background), and terminal maps the termicap snapshot into it. Pure downsampling either goes behind that seam or is accepted as a documented trusted import. Add a lint or review rule: no default parameter in render/layout specs may call a function with `Side_Effects`. |
| R8 | P2 | CONFIRMED | S | **Catalogue gaps that the study's own slices or corpus evidence.** (a) Synchronized output (DEC 2026): the slices mark it "core/hot" and "every frame/high", but it has no catalogue row. (b) OSC 52 clipboard copy, used by harnesses (codex `clipboard_copy.rs`, opencode), is deferred. (c) Terminal restore on abnormal termination (panic hooks in codex and ratatui). C036 covers only partial setup. Ada needs unhandled-exception/`Last_Chance_Handler`, SIGINT/SIGTERM and SIGTSTP/SIGCONT job-control restore. (d) OSC 9;4 taskbar progress (cargo). (e) Window title and notification sequences for harnesses. | `slices/apps-ai-harness.md:91`, `:151`; `slices/apps-tools.md:209`; `existing/cli-apps/codex/codex-rs/tui/src/lib.rs:1206`; `existing/layout-frameworks/ratatui/ratatui/src/init.rs:568`; `existing/cli-apps/cargo/crates/cargo-util-terminal/src/shell.rs:647`; `capability-catalogue.md:61`, `:214-216` | Add rows C105–C109 with owners. Synchronized output goes to runtime with a terminal capability flag. Clipboard write goes to a terminal protocol child, as a hook for read. Abnormal-exit restore goes to terminal, with signal and job control coordinated per R6. Taskbar progress goes to progress. Title and notify go to terminal. |
| R9 | P2 | CONFIRMED | S | **The current-split assessment misses version constraints that the path pins hide.** anystrings is constrained to `~0.1.0` in common, style, reflow and terminal, but `~0.3.0` in cli and layout. umwi is `~0.1.0` in style, reflow and terminal, while anystrings itself needs `~0.2`. Without pins these constraints cannot all be satisfied. This bears directly on Q14 ("aligned versions") and on publication. | `libs/{common,style,reflow,aclida_terminal}/alire.toml:11`; `libs/cli/alire.toml:43`; `libs/layout/alire.toml:11`; `libs/{style,reflow,aclida_terminal}/alire.toml` (umwi rows); `../anystring/alire.toml:19` | Add it to phase 0 hygiene and to Q14. Unify constraints before any crate is created or renamed. |
| R10 | P3 | CONFIRMED | M | **Catalogue columns are filled per family, not per row, and several evidence keys are wrong.** Every row in a family carries the same archetype, proof and platform values (e.g. the downsampling and hyperlink rows say "UTF-8/UTF-16 indices; no OS calls"; all runtime rows say "A P C I"). Wrong evidence keys: C047 full-screen → termicap (termicap does no presentation); C063 status footer → line buffer; C012 sanitization → anstyle (stripping is anstream); C064 hit testing → btop drawing. This weakens the archetype-driven granularity argument. | `capability-catalogue.md:37`, `:72`, `:88`, `:89`, rows C001–C051 | Regenerate the archetype and evidence columns per row from `archetype-requirements.md`. Then recompute which crates each archetype needs. |
| R11 | P3 | CONFIRMED | S | **termicap's existing SPARK-On reply parsers are not reused.** termicap already parses OSC, DA1, DECRPM, XTVERSION and keyboard-protocol replies with pure SPARK children. The proposed terminal "protocol codecs" and probe-reply demultiplexing (C033) would re-implement them. The deliverables never mention `osc-parsing`. | `../termicap/src/termicap-osc-parsing.ads:41`; `../termicap/src/termicap-keyboard.ads:279`; `proposed-split.md:25` | Name termicap's parsers as the decoding authority for probe replies. The terminal crate owns only routing and the input-event codecs that termicap lacks. |
| R12 | P3 | CONFIRMED | S | **The graph and the text disagree.** "What moves" has CLI help reusing render and layout, but the graph has no `cli → layout` edge. `aclida_common` holds the Key/Paste/Resize/Focus events and the translation vocabulary, so CLI and docgen inherit the input-event vocabulary. That makes common the "dumping ground" the proposal says it must not be, and moving the i18n types touches CLI during the freeze. | `proposed-split.md:22`, `:61-63`, `:101`, `:226` | Move the event vocabulary into a pure child of terminal, or into a tiny `aclida_input_model` package if the editor must not see drivers. Keep i18n in CLI until a second consumer exists (YAGNI). Fix the graph. |
| R13 | P3 | CONFIRMED | S | **The rejected alternatives cover only the two extremes and the status quo.** The closest competitor is never evaluated: about 8–9 units, with render and layout merged, prompts and progress as one "line interaction" crate, and app split into platform and plumbing. The study admits the granularity is not measured. | `proposed-split.md:141-154` | Add that alternative, plus a per-archetype closure and proof-scope table for each option. |
| R14 | P3 | CONFIRMED | S | **The startup preflight probe policy is too broad.** Active probes (`Get_Full`) take about 6 s in the worst case. Probing before every UI acquisition penalises package-manager and CI runs. The recommendation should say that append-only and non-TTY lifetimes never actively probe. | `../termicap/alire.toml` (two API tiers paragraph); `proposed-split.md:200`; `open-questions.md` Q3 | Make active probes opt-in per presentation lifetime: full-screen and live-region only, with a timeout budget. |
| R15 | P3 | PLAUSIBLE | S | **The phase gates need Linux, macOS and Windows runs (phases 3, 4, 7).** With a private repository and a fixed Actions budget, macOS and Windows minutes are multiplied. Gate feasibility is not costed. Minor wording error: the meta-package is a regular crate (`depends-on aclida_cli`), not "virtual". | `proposed-split.md:4`, `:249-253`; `meta/aclida/alire.toml` | Plan local or self-hosted Windows/macOS runners, or `act`-style rehearsals, per gate. Correct the meta-package wording. |

### Coverage and framing (summary)

- **Archetypes:** the AI harness, package manager, infra and interactive archetypes
  are all backed by real source anchors. Claude Code is excluded honestly. Alire is
  marked as a target without corpus evidence. Gaps are listed in R8.
- **Out-of-scope hooks:** correct. Network (C099), formats (C100) and highlighting
  (C086) are hooks. Markdown stays in scope as an explicit grammar decision (Q4).
  That is acceptable but costly; see R3.
- **SPARK per layer:** posture is right in spirit (Gold core, Off drivers, honest
  trust tables). R2 and R3 are where the Gold/Silver labels outrun what is provable.
- **Windows:** well covered (proposed-split.md:190-214). Missing: the binding
  strategy (C shim as in `aclida_terminal_errno.c`, or the win32ada that termicap
  already pulls in), under the dependency policy. Add that line to Q5.
- **String_Type:** respected everywhere. Q8 correctly flags the zeroization
  tension instead of quietly switching to a different string type.
- **Concurrency:** one owner, bounded typed queues, lossless vs coalescible events,
  no lock held across I/O, a caller-driven Step mode. This is correct as a design
  and well evidenced (k9s, lazygit, Terminal.Gui). Its SPARK labelling is wrong (R2).
- **Terminal ownership:** single raw/input owner and probe preflight are correct.
  SIGWINCH and plain `Detect` are missed (R6).
- **YAGNI:** "target, not 13 empty crates" and "publish only verified surfaces" are
  the right guard rails. The remaining over-coupling is R4, R5 and R12.

## Claim spot-check (70 anchors)

| # | Claim (where cited) | Anchor | Verdict |
|---|---|---|---|
| 1 | CLI depends on termicap, style, terminal | `libs/cli/alire.toml:47` | CONFIRMED (47–49) |
| 2 | Style compiles `../common/src` | `libs/style/aclida_style.gpr:8` | CONFIRMED |
| 3 | Terminal_Buffer = text + sorted spans | `libs/aclida_terminal/src/aclida-terminal.ads:19` | CONFIRMED |
| 4 | Std-stream I/O not task-safe, shared error/flush state | `aclida-terminal.ads:69` | CONFIRMED |
| 5 | Span offsets documented as code points | `aclida-terminal.ads:105` | CONFIRMED (106) |
| 6 | Styled/Concat use `Length` (storage units) | `aclida-terminal.adb:213`, `:224` | CONFIRMED |
| 7 | Standard backend `Length` is bytes | `../anystring/.../standard_string_operations.ads:19` | CONFIRMED (20–21) |
| 8 | Walk uses storage-unit `Slice` consistently, so the problem is the contract, not misrendering | `aclida-terminal.adb:410` | CONFIRMED |
| 9 | Public record; Plain stores text unchecked | `aclida-terminal.ads:140`, `.adb:208` | CONFIRMED |
| 10 | Display_Width = Code_Point_Length | `aclida-terminal.adb:314` | CONFIRMED |
| 11 | POSIX write / Windows `_write`, conservative EPIPE | `aclida_terminal_errno.c:26` | CONFIRMED |
| 12 | Style lazy theme detection + XTVERSION | `libs/style/src/aclida-style.ads:112` | CONFIRMED |
| 13 | 3-arg Render resolves background via cache (default `Caps := Get`) | `aclida-style.adb:830` | CONFIRMED |
| 14 | 4-arg Render with explicit background (pure seam) | `aclida-style.adb:879` | CONFIRMED |
| 15 | Visible_Width = strip + UTF-8 + Umwi.Count | `aclida-style.adb:1344` | CONFIRMED |
| 16 | Reflow takes ANSI-bearing text | `libs/reflow/src/aclida-reflow.ads:10` | CONFIRMED |
| 17 | Reflow→Style is a compile-only version edge | `aclida-reflow.ads:56` | CONFIRMED ("prevents version skew with aclida_layout") |
| 18 | Clusters used; legacy Count raises | `aclida-reflow.adb:40` | CONFIRMED |
| 19 | Cluster split / Break_Anywhere implemented | `aclida-reflow.adb:72`, `:731` | CONFIRMED |
| 20 | Layout package empty | `libs/layout/src/aclida-layout.ads:8` | CONFIRMED |
| 21 | Help override → Terminal_Buffer materialised with `Get` | `aclida-cli-help-renderer.ads:32` | CONFIRMED |
| 22 | Help render has live counter + cache Side_Effects | `aclida-cli-help-renderer.ads:49` | CONFIRMED |
| 23 | Root_Command exposes Terminal types | `aclida-cli-commands-root_command.ads:111` | CONFIRMED (params at 1857–1858) |
| 24 | Docgen→CLI dogfooding, one-way | `libs/docgen/aclida_docgen.gpr:23` | CONFIRMED |
| 25 | Help Word_Wrap local | `aclida-cli-help-layout.ads:81` | CONFIRMED |
| 26 | Translation request kinds | `aclida-cli-i18n.ads:118` | CONFIRMED |
| 27 | Value provider Name/Lookup seam | `aclida-cli-value_providers.ads:311` | CONFIRMED |
| 28 | Probe_Session owns raw mode; second Open fails | `../termicap/src/termicap-osc.ads:128` | CONFIRMED (135–136, 150–151) |
| 29 | Detect/Get Side_Effects; Get cached per stream, captures override | `termicap-capabilities.ads:160`, `:167` | CONFIRMED (understated: plain Detect writes DA1, see R6) |
| 30 | Full snapshot adds kbd/mouse/graphics/clipboard detection | `termicap-capabilities.ads:202` | CONFIRMED |
| 31 | Win32 VT helpers | `termicap-win32_vt.ads:12` | CONFIRMED |
| 32 | ConPTY-aware gate, not a spawn API | `termicap-win32_vt.ads:95` | CONFIRMED |
| 33 | Scalar cell-width tables, not graphemes | `termicap-cell_width.ads:12` | CONFIRMED |
| 34 | Optional Width child | `../anystring/.../string_types-width.ads:7` | CONFIRMED |
| 35 | Width impl SPARK Off via Umwi | `standard_width.ads:29` | CONFIRMED |
| 36 | Display_Width / Cluster_Element / Head_By_Width / Truncate_With_Ellipsis | `standard_width.ads:111`, `:128`, `:164`, `:172` | CONFIRMED |
| 37 | Backend proof table (std proved, wide Off bodies) | `../anystring/docs/proof-boundaries.md:49` | CONFIRMED |
| 38 | Umwi Configuration (ambiguous/emoji) | `../umwi/src/umwi.ads:12` | CONFIRMED |
| 39 | Next_Cluster and Clusters exist | `umwi.ads:225`, `:267` | CONFIRMED |
| 40 | 0 legality / 130 unproved | `STATUS.md:36` | CONFIRMED (36–37) |
| 41 | Path pins block publication | `STATUS.md:38` | CONFIRMED |
| 42 | 1.0.0 = CLI proved; nested Run rejected | `STATUS.md:91` | CONFIRMED |
| 43 | Seven-crate proof registry | `tools/prove_lib.sh:18` | CONFIRMED |
| 44 | Crate→project map hard-coded | `tools/prove.sh:78` | CONFIRMED |
| 45 | Dependency names "hard-coded" | `tools/prove.sh:532` | PLAUSIBLE (grep of `with "aclida_*.gpr"`: pattern-coded, not a table) |
| 46 | Proof sources limited to own crate | `tools/prove.sh:326` | CONFIRMED |
| 47 | ADR-0003 Silver blanket / Gold designated | `docs/adr/0003-spark-gold-target.md:35` | CONFIRMED |
| 48 | Roadmap Tier 4 entries | `existing/frameworks-analysis/roadmap.json:1984`, `:2075`, `:2143`, `:2215`, `:2328` | CONFIRMED |
| 49 | Old canonical split | `existing/frameworks-analysis/aclida_terminal_libs_spec.md:169` | CONFIRMED (§3.1 dependency rules) |
| 50 | Prior layout report: measure→layout→render | `existing/layout-frameworks-analysis/global_report.md:24` | CONFIRMED |
| 51 | Ratatui facade/core/widgets/backends | `existing/layout-frameworks/ratatui/Cargo.toml:54` | CONFIRMED |
| 52 | ratatui-widgets modularised in 0.30 | `ratatui-widgets/src/lib.rs:74` | CONFIRMED |
| 53 | Buffer diff to backend | `ratatui-core/src/terminal/buffers.rs:76` | CONFIRMED |
| 54 | anstyle style-value crate | `.../anstyle/crates/anstyle/src/lib.rs:47` | PLAUSIBLE (anchor lands on cfg attributes; split real) |
| 55 | anstream stream adaptation | `.../anstream/src/auto.rs:62` | CONFIRMED |
| 56 | nucleo matcher vs engine | `nucleo/matcher/src/lib.rs:16`; `nucleo/src/lib.rs:29` | PLAUSIBLE (engine anchor is Arc/AtomicBool imports) |
| 57 | prompt-toolkit Buffer / in_terminal suspension | `buffer.py:196`; `application/run_in_terminal.py:59` | CONFIRMED |
| 58 | Rich Live / indicatif MultiProgress single owner | `rich/live.py:111`; `indicatif/src/multi.rs:150` | CONFIRMED |
| 59 | JLine native/terminal/reader modules | `jline3/pom.xml:54` | CONFIRMED |
| 60 | Charm x ConPTY separate module; New/Spawn | `x/conpty/go.mod:1`; `conpty_windows.go:55`, `:200` | CONFIRMED |
| 61 | k9s QueueUpdate / lazygit processEvent / Terminal.Gui input task | `k9s/internal/ui/app.go:64`; `lazygit/pkg/gocui/gui.go:1180`; `MainLoopCoordinator.cs:61` | CONFIRMED |
| 62 | Cargo erases live line before output; pnpm prompt tracking | `cargo-util-terminal/src/shell.rs:140`; `liveOutput.ts:89` | CONFIRMED |
| 63 | Cargo uses anstream/anstyle | `cargo-util-terminal/src/shell.rs:5` | PLAUSIBLE (imports at 7–8) |
| 64 | Gemini PTY with fallback | `shellExecutionService.ts:483` | CONFIRMED |
| 65 | Codex stream push / late-reference scrollback repair | `codex-rs/tui/src/streaming/controller.rs:629`, `:697` | CONFIRMED |
| 66 | Codex terminal handoff restore | `codex-rs/tui/src/tui.rs:1022` | CONFIRMED |
| 67 | **Three presentation lifetimes** (main vs alt composition; inline renderer) | `pi-mono/.../tui-renderer.ts:18`; `opencode/.../timeline.tsx:168` | CONFIRMED (pi explicit; opencode anchor PLAUSIBLE alone) |
| 68 | omp snapshot coalescing; btop rejects non-TTY; fzf filter mode / own tty; kubectl watch; uv printer modes; Bubble Tea query drain; crossterm Windows surrogates; gh TTY override | `event-controller.ts:365`; `btop.cpp:1004`; `fzf/src/core.go:260`; `light_unix.go:46`; `get.go:692`; `printer.rs:4`; `bubbletea/tty.go:178`; `crossterm/.../windows.rs:19`; `iostreams.go:182` | CONFIRMED (all 9) |
| 69 | Random slice anchors: indicatif deps, Terminal.Gui Dialog, reedline manifest, moby jsonmessage progress, lazygit diff tool | `rust-and-others.md`, `apps-tools.md` samples | CONFIRMED (5/5) |
| 70 | "existing **virtual** `aclida` meta-package" | `proposed-split.md:4`; `meta/aclida/alire.toml` | REFUTED (regular crate, `depends-on aclida_cli`) |

Totals (rows): 65 CONFIRMED, 4 PLAUSIBLE (loose line
anchors), 1 REFUTED (wording). No claim that drives the split was refuted. One was
understated: the termicap side effects (R6).
