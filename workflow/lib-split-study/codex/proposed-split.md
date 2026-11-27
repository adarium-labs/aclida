# Proposed Aclida library split

Recommend **13 release units: 12 libraries and the docgen tool**, plus the existing
virtual `aclida` convenience meta-package. External `termicap` stays fixed. This is
a target architecture, not an instruction to create thirteen empty crates now.
Implement in dependency order and publish only useful, verified surfaces.

The capability catalogue and app evidence justify three independently selectable
presentation lifetimes: append-only output, a live region in the main screen, and
full-screen interaction. They share styled text, geometry and session ownership.
They must not each invent their own input loop or stdout hooks.

## Release units and public surface sketch

Names below are Alire crate names. Ada unit names remain hierarchical and sources
flat within each crate. API sketches describe operations/types, not locked contracts.
All stored text and textual API payloads use anystrings String_Type. Pure packages
must not hide detection, wall-clock reads, terminal handles or global mutable caches.

| Crate | Responsibility / catalogue | Public surface sketch | Proof and concurrency |
|---|---|---|---|
| `aclida_common` | Minimal shared namespace, Results, errors, coordinate/event vocabulary | Result variants; distinct Storage_Offset/Grapheme_Index/Cell_Position; normalized Key/Paste/Resize/Focus events | Gold value operations; no tasks, no I/O, no dumping ground for policies |
| `aclida_render` | Styles, attributed text, Unicode adapter, reflow, cell surfaces; C001–C014 | Private Styled_Text; validated span builders; Width_Policy; Wrap/Clip; Surface; pure Encode with explicit capabilities/background | Gold algorithms, trusted Off Unicode/string adapter; stateless or explicit cache context |
| `aclida_layout` | Geometry and static renderable composition; C015–C022 | Measure, Allocate, Paint; Rect/Constraints; Stack/Grid/Panel/Table; explicit Overflow outcome | Gold sizing/clipping/paint plans; no terminal/session ownership |
| `aclida_terminal` | Device sessions, protocol codecs and OS terminal drivers; C023–C036 | limited Session; Acquire/Restore; capabilities; Feed_Bytes/Decode_Record; Write/Flush results; negotiation requests | Gold bounded parsers/lifecycle models; small Off POSIX/Win32 drivers; optional blocking worker, no app scheduler |
| `aclida_runtime` | Event routing and presentation coordination for line/fullscreen; C037–C051 | Step(State, Event, Time) → actions; Host.Run; bounded Queue; Main_Screen/Alt_Screen/Append_Only; Suspend/Resume; Present/Invalidate | Gold routing/diff/scheduling models; Silver candidate bounded queue shell; Off blocking I/O/worker launch |
| `aclida_editor` | Reusable editing model; C052–C059 and fuzzy algorithm used by C061 | Document, Selection, Edit, Undo, Step; completion/history provider interfaces; pure Match/Rank | Gold transforms and ranking; trusted grapheme metadata; Off callbacks/persistence adapters; no autonomous loop |
| `aclida_widgets` | Optional interactive views; C060–C066 | Viewport, List, Table_View, Tree_View, Charts, Focus_Target; event→state and measure/paint contracts | Gold state/geometry; explicit view state; no task per widget |
| `aclida_prompts` | Typed questions/forms and accessible runners; C067–C074 | Question(State, Value_Type), Form, Answer/Cancelled/Interrupted/Failed; embedded Step and blocking Ask(Session) | Gold transitions; Off validation callback invocation/runner edge; borrows host session |
| `aclida_progress` | Event-fed bars/spinners/task groups; C075–C082 | Task_Id; Start/Advance/Finish; Snapshot; Render_Columns; attach to live region or append-only reporter | Gold arithmetic/throttle/finish policy; protected producer admission optional; one host draws |
| `aclida_document` | Streaming terminal documents; C083–C088 | Markdown_Stream.Feed/Finish/Revise; source/block model; Diff_View; width cache; highlighter hook | Gold bounded parser/state/indices as staged targets; Off external highlighter calls; no syntax engine dependency |
| `aclida_app` | CLI/TUI application plumbing; C089–C100 | Output_Policy; Logger; Config_Sources; App_Paths; Translation_Request; Process/Pipe/PTY; Pager/Editor; cancellation scopes | Gold policy/lifecycle models; Off filesystem/process/signals/codec callbacks; workers opt-in |
| `aclida_cli` | Argument/command definition, parsing, dispatch, help/diagnostics/IR; C101–C103 | Existing captured handles; Parse/Execute result; Help_Document→Styled_Text; completion/IR interfaces | Preserve Track 3 ladder and proven units; callback/argv/environment boundary islands; no TUI scheduler dependency |
| `aclida_docgen` | Offline schema-based doc tool; C104 | Existing `aclida-doc` executable and schema consumer | Pure document transforms where feasible; Off tool I/O; CLI used for its own frontend |

`aclida_render` merges today's style/reflow **release units**, not all their packages.
Keep children for Style, Text, Width, Reflow, Cells and Encoding, each with separate
proof scopes. This merge is justified by shared attributed-text and ANSI-ingress
semantics and the current artificial Reflow→Style version edge
(`libs/reflow/src/aclida-reflow.ads:56`). It trades a slightly larger static dependency
for one consistent representation. If a measured minimal adopter later demonstrates
significant closure cost, split style values from render in a subsequent ADR; do not
create that extra version boundary speculatively.

The editor remains separate because REPLs, prompts and harnesses need editing without
a widget collection or full-screen runtime. Document rendering remains separate
because an ordinary parser/progress user should not acquire a Markdown grammar or
transcript cache. Progress and prompts remain separate adoption units because package
managers can use one without the other. Widget models never own an OS session.

## Dependency graph

Arrows mean consumer → required dependency. Standard Ada/allowed owner dependencies
are omitted where repetitive. Common and anystrings underlie every textual unit.
The graph is the target mandatory closure, not the current manifests.

```mermaid
flowchart TD
  meta[aclida virtual meta-package] --> cli[aclida_cli]
  meta --> widgets[aclida_widgets]
  meta --> prompts[aclida_prompts]
  meta --> progress[aclida_progress]
  meta --> app[aclida_app]
  docgen[aclida_docgen] --> cli
  cli --> render[aclida_render]
  cli --> common[aclida_common]
  widgets --> editor[aclida_editor]
  widgets --> document[aclida_document]
  widgets --> layout[aclida_layout]
  widgets --> runtime[aclida_runtime]
  prompts --> editor
  prompts --> layout
  prompts --> runtime
  progress --> layout
  progress --> runtime
  document --> layout
  editor --> render
  layout --> render
  runtime --> layout
  runtime --> terminal[aclida_terminal]
  app --> runtime
  app --> common
  terminal --> render
  terminal --> termicap[termicap external fixed]
  render --> termicap
  render --> anystrings[anystrings]
  render --> common
  anystrings -. optional Width child .-> umwi[umwi trusted Unicode provider]
```

Render's termicap dependency is for existing public color/capability types and pure
downsampling; importing those types must not call detection. terminal performs
snapshot/negotiation. CLI→terminal/style disappears from its public presentation
contracts; CLI→render is intentional. Application mains compose CLI execution with
app/runtime output, including the convenience runner formerly embedded in CLI.
Do not add CLI→app→runtime just to preserve a convenience Run signature. A final
API review must decide the exact replacement; pre-release breakage is allowed.

`aclida_app` does not depend on `aclida_cli`: it is useful to embedded TUIs too.
Its CLI integration is wiring in application examples, or a generic adapter without
a concrete CLI dependency. Translation request vocabulary belongs in common;
CLI/app implement their own call sites over the same request contract. Config
providers remain neutral; command-specific source precedence still belongs to CLI.

## Evidence and granularity rationale

This recommendation follows observed reuse boundaries, not identical package counts:

- Ratatui already splits facade/core/widgets/backends in this corpus
  (`existing/layout-frameworks/ratatui/Cargo.toml:54`); its widgets explain direct
  adoption versus facade use (`ratatui-widgets/src/lib.rs:74`, relative to that root).
- Anstyle separates style values, parser and stream adaptation
  (`existing/tui-frameworks/rust/anstyle/crates/anstyle/src/lib.rs:47`;
  `crates/anstream/src/auto.rs:62`, relative to that root). We preserve these internal
  effect boundaries without copying every interoperability crate.
- Nucleo separates a reusable matcher from background scheduling
  (`existing/tui-frameworks/rust/nucleo/matcher/src/lib.rs:16`;
  `existing/tui-frameworks/rust/nucleo/src/lib.rs:29`). Put ranking in editor's pure
  children and scheduling in the host, avoiding a dedicated tiny matcher crate now.
- Prompt-toolkit separates Buffer, I/O and application/session interfaces internally
  (`existing/tui-frameworks/python/python-prompt-toolkit/src/prompt_toolkit/buffer.py:196`;
  `application/run_in_terminal.py:59`, relative to its src/prompt_toolkit root).
- Rich Live and indicatif coordinate many tasks above one output owner
  (`existing/layout-frameworks/rich/rich/live.py:111`;
  `existing/tui-frameworks/rust/indicatif/src/multi.rs:150`). This supports progress
  models over a reusable live-region host.
- JLine separates native providers, reader and tooling
  (`existing/tui-frameworks/java/jline3/pom.xml:54`); Charm x has several low-level
  modules (`existing/tui-frameworks/go/x/conpty/go.mod:1`). The useful Ada lesson is
  reusable OS/model seams, not one crate per source directory.

Alire/GPR costs are concrete in this repository: one manifest/project/configuration
per release unit, per-backend object layouts, path pins, dependency version ranges,
and named proof registries (`libs/cli/alire.toml:47`,
`libs/reflow/aclida_reflow.gpr:13`, `tools/prove_lib.sh:18`). No build-time benchmark
was performed; claims of quantitative speedup would be unsupported. Align versions
for tightly coupled first-party crates initially. Prove by unit and dependency
contract; independent version numbers do not make proof boundaries independent.
The meta-package is convenience only and must not force all consumers into its closure.

### Credible alternatives

| Alternative | Why credible | Why it loses here |
|---|---|---|
| Keep style/reflow/layout and add one `aclida_interaction` holding runtime, editor, prompts, progress and widgets; separate app plumbing | Textual, Urwid and prompt-toolkit show cohesive distributions with internal seams; fewer Alire releases | A prompt/REPL adopter would acquire a broad interactive stack; independent editor and progress use is strongly evidenced. Pure/driver proof scoping is possible internally, but adoption and maintenance boundaries remain too broad. |
| Charm/anstyle-style microcrates for styles, spans, ANSI parser, widths, cells, diffs, timers, each widget, matcher and OS backend | Maximum subset adoption; clear component APIs | Too many version/pin/project/proof-registry seams before interfaces stabilize; Windows and event/model contracts remain tightly coupled. No measured Ada adoption cost justifies dozens of release units. |
| Retain all existing releases and only add missing crates | Least immediate movement; respects current contracts | Preserves encoded-string versus deferred-span duplication and hidden effects in a foundational style API. A staged migration can preserve current work without making current release boundaries permanent. |

The recommended 13 units are a medium-granularity starting point. Runtime and terminal
stay separate because a device/codec service is useful without an app scheduler.
App combines logging/config/process/path services as child packages initially; if
process/PTY consumers demonstrate an independent adoption need, extract that child
as a release unit after its contract stabilizes. This is a documented reconsideration
trigger, not a claim that thirteen is intrinsically optimal.

## Concurrency and ownership model

Default: one owner task mutates UI state and presents frames. Producers may be Ada
tasks for blocking input, process reads, worker computations or timers. They submit
bounded typed events through protected queues. The deterministic Step core accepts
event/time values and returns typed actions; it never starts tasks or calls arbitrary
closures. Widgets do not spawn workers. A caller-driven polling/Step adapter is
supported so an embedded single-thread loop need not launch a UI task.

Compare the alternatives explicitly: a purely single-thread host has simple ordering
and deterministic tests, but a blocking OS call or large ranking job can stall input.
An all-task widget system overlaps work but creates lock ordering, cancellation and
terminal ownership complexity. The recommended one-owner/optional-workers model
matches k9s/lazygit's queued updates and Terminal.Gui's input worker
(`existing/cli-apps/k9s/internal/ui/app.go:64`;
`existing/cli-apps/lazygit/pkg/gocui/gui.go:1180`;
`existing/tui-frameworks/dotnet/Terminal.Gui/Terminal.Gui/App/MainLoop/MainLoopCoordinator.cs:61`).
It is an architectural choice, not a measured performance result.

Queue contracts distinguish ordered keys/text deltas/machine records from replaceable
progress/resize/latest snapshots. Bound admission, pending input, document work per
step, output frames and retained history. Saturation returns an explicit outcome;
never silently drop submit/cancel events. Shutdown cancels producers, wakes blocking
readers, joins owned tasks and restores once. Do not hold a protected lock across
callbacks, I/O, OS waits or nested terminal borrowing. Jorvik-compatible bounded
transport is a Silver candidate, not an automatic proof of deadlock freedom/fairness.

Headless tests inject time/events/capabilities and capture action plans. Generation
IDs invalidate stale queue events, frames and handles after stop/restart/suspend.
After a failed or external write, repaint instead of diffing against an assumed
physical display (`existing/layout-frameworks/ratatui/ratatui-core/src/terminal/buffers.rs:76`).

## Platform abstraction and termicap coordination

Use compile-time-selected POSIX and Windows driver children under terminal/app,
sharing public neutral records and Results. Avoid Win32/termios types in public
model APIs. Linux/macOS need mode save/restore, controlling-terminal access,
readiness/wakeup, signal adapters and child process groups. Windows needs saved
input/output mode words, VT enablement, native console-record fallback, surrogate
decoding, visible-window dimensions, cancelable reads, UTF-8 pipes versus UTF-16
console output, and ConPTY process creation/resize/close/interrupt semantics.

Detection remains termicap's responsibility. Its probe session currently acquires
raw ownership and rejects concurrent opens (`../termicap/src/termicap-osc.ads:128`).
Initially run active probes before UI acquisition, cache the snapshot, and prohibit
lazy detecting Render overloads during interaction. Later runtime probes require a
coordinated suspension/probe transaction or a supported reply-transport seam; do not
start a competing reader. The fixed termicap constraint means this study does not
assume an unimplemented upstream API. If no compatible seam is available, preflight
and explicit re-probe during suspension remain the supported policy.

Modern VT is the preferred backend. Legacy Windows can use plain line output and
typed Unsupported for unsupported interactive protocols; precise minimum Windows/
legacy compatibility remains an owner decision. This is a fallback contract, not
permission to omit Windows. ConPTY is a child pseudoconsole, distinct from detecting
a terminal that happens to be hosted under ConPTY. Charm provides direct creation/
spawn evidence (`existing/tui-frameworks/go/x/conpty/conpty_windows.go:55`, `:200`);
Gemini demonstrates separate process fallback
(`existing/cli-apps/gemini-cli/packages/core/src/services/shellExecutionService.ts:483`).

## What moves from today

| Today | Target migration |
|---|---|
| Common compiled through style project | One explicit common project owner; every Ada unit has one owner; audit all project Source_Dirs before moving |
| Style builders/encoding + hidden detection | Models/explicit-context encoding → render; probe/cache orchestration → terminal session |
| Reflow ANSI strings and parser | Reflow child in render; add attributed-text path, retain only explicit legacy/raw ANSI ingress until callers migrate |
| Terminal_Buffer/spans/combinators | Validated private Styled_Text in render; document offset units and validate literal ingress |
| Terminal Open/Capture/Emit/Platform | Device/sink functionality stays terminal; frame/live-region scheduling → runtime |
| Layout skeleton and old box specification | Replace design with measure/allocate/paint over render substrate before implementation |
| CLI private help wrapping and rendering | First compare semantics; then reuse render/layout through explicit adapters; keep command/help IR ownership in CLI |
| CLI runtime output convenience | Application host composition; CLI returns typed execution/presentation outcomes without terminal handle types |
| CLI translation/value-provider vocabulary | Share neutral request/provider vocabulary where useful; keep command-specific behavior in CLI |
| Docgen | Preserve independent executable/schema consumer; CLI dependency remains frontend dogfooding |
| Planned prompts/progress | Implement over shared session/runtime contracts, never independent stdout/raw-mode owners |

Breaking API changes are permitted, but proof evidence and requirement lineage must
move with units. No compatibility shim/deprecation cycle is required. Keep current
code stable until the architecture is accepted and active work reconciled.

## Track 3 impact and phased build order

No implementation or proof changes were made by this study. The current record is
0 CLI legality errors/130 unproved checks (`STATUS.md:36`); that is recorded evidence,
not a fresh measurement. Freeze file moves, captured-handle contracts and CLI proof
scope while current Track 3 lots finish. Avoid both redesigning those lots mid-flight
and treating their current physical boundaries as permanent.

| Phase | Deliverable and dependencies | Gate before the next phase (future work) |
|---|---|---|
| 0 | Owner resolves top questions; ADR/requirements capability mapping; coordinate exact Track 3 integration point | Approved scope/API decisions and a snapshot of proof/trace evidence; no human signoff forged by agents |
| 1 | Common ownership, render models, one width/index policy, explicit-context encoding; migrate style/reflow and Terminal_Buffer | Same observable output on five string backends; span/cluster invariants; analyzed proof scope with explicit trusted boundaries |
| 2 | Measure/allocate/paint layout and cell surfaces; no live runtime yet | Static help/table/panel examples at tiny sizes and Unicode cases; Gold budget/clipping properties for selected core |
| 3 | Terminal drivers, bounded event codecs, session/restore/query coordination, deterministic fake driver | Linux/macOS/Windows lifecycle and malformed-input tests; failure injection for partial setup, writes and cancellation |
| 4 | Runtime append-only/inline/fullscreen, queue/backpressure, frame diff and handoff; app basic sink/log policy | Concurrent producer/log/prompt scenario, external handoff invalidation, deterministic replay, no task leaks |
| 5 | Progress + editor + prompts; lightweight package-manager archetype | Multi-progress with logs/prompts plus headless policy; Unicode multiline edits, cancellation and secret-input policy |
| 6 | Documents + widgets; harness transcript/diff prototype and dashboard/finder examples | Streaming revisions/resize, bounded retained source, custom canvas and accessible modes; highlighting through external hook |
| 7 | App config/paths/i18n/process/pager/PTY; CLI presentation extraction after Track 3 handover | ConPTY and POSIX process lifecycle tests, machine-output backpressure, captured-handle regression/proof/trace comparison |
| 8 | Final API/packaging/documentation consolidation and optional meta-package | Full selected workflow verification, backend/platform matrix, audited proof-debt/trust inventory, human release decision |

Basic app sink policy may land in phase 4; full process/path services are phase 7.
Phases are dependency constraints, not fixed calendar estimates. Do not start a
terminal-layout implementation from the old box-only design. Do not require a full
harness before validating a package-manager progress path. After movement update
proof crate registries, baselines/cache identities, trace implemented_by paths, test
projects, examples, manifests and the canonical roadmap through its tooling. Rerun
appropriate gates only during authorized implementation, not during this study.
