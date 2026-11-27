# Go reader slice

## Evidence conventions and scope

Read-only source inspection on 2026-11-21. Paths below are repository-relative; `G/` abbreviates `existing/tui-frameworks/go/`, and `L/` abbreviates `existing/layout-frameworks/lipgloss/`. These prefixes are part of the evidence index, not upstream paths. Recommendations and split rationales explicitly labelled **inference** are this reader's conclusions, not maintainer testimony. No remembered features are treated as evidence. Manifest revisions are recorded in `existing/tui-frameworks/MANIFEST.md:8`; Lipgloss is the pre-existing symlink described in `existing/tui-frameworks/MANIFEST.md:71` (revision not independently pinned here).

## Bubble Tea

- **Capabilities/API/layers:** `Model` is the application protocol, `Cmd func() Msg` the effect boundary, `Program.Run` the host; views are structured `View` values rather than merely strings (`G/bubbletea/tea.go:53`, `:76`, `:84`, `:412`, `:1058`). Terminal release/restore and application printing are explicit host operations (`G/bubbletea/tea.go:1505`, `:1541`, `:1570`).
- **Runtime:** a central event loop processes the model, commands run in goroutines, and rendering has its own ticker goroutine (`G/bubbletea/tea.go:748`, `:793`, `:1592`). The source explicitly notes commands cannot necessarily be cancelled and may leak goroutines during shutdown (`G/bubbletea/tea.go:766`).
- **Split/platform:** independently versioned v2 module (`G/bubbletea/go.mod:1`); Windows tty, termios, and signals have separate compilation units (`G/bubbletea/tty_windows.go:1`, `G/bubbletea/termios_windows.go:1`, `G/bubbletea/signals_windows.go:1`). Exact Windows console semantics remain unverified.
- **Inference—copy/pitfall/rationale:** separate a deterministic model protocol from terminal lifetime and asynchronous effects. This is a useful proof boundary. Do not copy an uncancellable effect contract into Ada task shutdown; require cancellation/lifetime ownership. A distinct runtime crate allows widgets to share one host without embedding OS ownership.

## Bubbles

- **Capabilities/API/layers:** sampled multiline editor has a model, configurable styles, insertion/value and cursor/scroll APIs (`G/bubbles/textarea/textarea.go:277`, `:487`, `:526`, `:534`, `:649`, `:679`, `:690`). Progress supports colour callbacks, width, spring animation, percentage updates and `Init/Update/View` (`G/bubbles/progress/progress.go:22`, `:151`, `:162`, `:256`, `:264`, `:305`, `:329`).
- **Split/runtime/platform:** one independently versioned widget module depends on Bubble Tea and Lipgloss (`G/bubbles/go.mod:1`, `:6`, `:7`); sampled widgets expose commands through their model update protocol (`G/bubbles/progress/progress.go:264`). No independent OS loop or Windows implementation was established by this sample.
- **Inference—copy/pitfall/rationale:** reusable widgets should consume events and emit effects under a shared runtime. Separate editor state from clipboard/terminal effects. A single widget crate avoids one release per widget; its cost is a broad dependency surface. Full widget inventory and platform behaviour are unverified.

## Huh

- **Capabilities/API:** `Form` and `Field` abstractions compose fields; sampled input, text, selection, multiselection, confirmation and file picking implement update/view and accessible execution (`G/huh/form.go:67`, `:143`; `G/huh/field_input.go:275`, `:431`; `G/huh/field_text.go:419`; `G/huh/field_select.go:760`; `G/huh/field_multiselect.go:739`; `G/huh/field_confirm.go:304`; `G/huh/field_filepicker.go:318`). Layout implementations include columns, stack and grid (`G/huh/layout.go:67`, `:94`, `:148`).
- **Layers/runtime/split/platform:** form offers both model integration and `RunWithContext`; separate module depends on Bubble Tea and Lipgloss (`G/huh/form.go:558`, `:706`; `G/huh/go.mod:1`, `:7`, `:8`). Accessible input accepts reader/writer streams (`G/huh/field_input.go:431`). Direct Windows behaviour was not verified.
- **Inference—copy/pitfall/rationale:** forms deserve orchestration above widgets, including validation/navigation and a stream-based accessible route. Keep standalone execution and embedded model use compatible; avoid nested competing terminal owners. Separate packaging is justified by optional form policy above generic widgets.

## Glamour

- **Capabilities/API/layers:** `TermRenderer` wraps Goldmark; functional options configure wrapping, table wrapping, hyperlinks, emoji and a Chroma formatter (`G/glamour/glamour.go:34`, `:68`, `:173`, `:183`, `:210`, `:218`, `:225`). It exposes byte/string rendering and reader/writer/close methods (`G/glamour/glamour.go:245`, `:256`, `:266`, `:277`, `:283`).
- **Split/runtime/platform:** independent module depends on Lipgloss (`G/glamour/go.mod:1`, `:6`). The inspected rendering entry points do not establish a UI event runtime or Windows backend. Incremental streaming Markdown correctness is **unverified**; writer interfaces alone do not prove it.
- **Inference—copy/pitfall/rationale:** make Markdown rendering optional above styled text/layout; expose a code-block highlighting hook because highlighting is outside Aclida scope. Do not confuse buffered rendering with stable partial-document rendering needed by AI harnesses.

## Gum

- **Capabilities/API/layers:** executable shell-facing composition layer: `main` parses a `Gum` command object with Kong and executes it; interruption, kill/timeout and explicit exit errors map to process statuses (`G/gum/main.go:45`, `:46`, `:75`, `:76`, `:80`, `:83`). Join is exposed as a shell interface to Lipgloss composition (`G/gum/gum.go:104`).
- **Split/runtime/platform:** independent executable module (`G/gum/go.mod:1`), importing Bubble Tea and Lipgloss in its entry point (`G/gum/main.go:10`, `:12`). No separate runtime/platform backend was established; detailed command implementations and Windows shell semantics remain unverified.
- **Inference—copy/pitfall/rationale:** keep a shell utility frontend separate from reusable prompt/runtime libraries. Preserve typed cancellation outcomes through CLI exit mapping; shell integration is application policy, not a reason to put terminal runtime beneath argument parsing.

## Log

- **Capabilities/API/layers:** `Logger.Log(level,msg,keyvals...)` supports structured fields, caller and timestamp reporting, formatter selection and styles (`G/log/logger.go:25`, `:32`, `:38`, `:40`, `:43`, `:46`, `:55`). A colour-profile writer is the sink (`G/log/logger.go:26`).
- **Runtime/split/platform:** logger has mutex and atomic state and performs synchronous handling from `Log` (`G/log/logger.go:28`, `:56`, `:61`, `:80`); separate module (`G/log/go.mod:1`). Native Windows handling and complete formatter output were not inspected.
- **Inference—copy/pitfall/rationale:** optional logging belongs above output policy, independent of CLI parsing. Serialize sink access, but route logs through the active UI owner to avoid corrupting redraws; logger locking alone does not establish coordinated terminal ownership.

## Harmonica

- **Capabilities/API/layers/runtime:** numeric spring simulation provides explicit time-step construction and an update from position/velocity/equilibrium to new values; projectile has a separate update API (`G/harmonica/spring.go:67`, `:104`, `:132`, `:216`; `G/harmonica/projectile.go:75`). Separate module (`G/harmonica/go.mod:1`).
- **Platform:** no terminal/platform API was established in these sampled numerical functions; cross-platform floating-point identity and stability bounds were not verified.
- **Inference—copy/pitfall/rationale:** separate animation mathematics from timers and rendering. This is a small optional pure unit suitable for proof, provided numeric preconditions and approximation limits are explicit. Independent packaging prevents animation from pulling in the UI host.

## Termenv

- **Capabilities/API/platform:** `Style` is a distinct abstraction; Windows `Output.ColorProfile` inspects OS version, and VT enable/restore operations get/set console modes (`G/termenv/style.go:24`; `G/termenv/termenv_windows.go:14`, `:23`, `:63`, `:70`, `:77`, `:87`, `:100`). Unix and other target implementations are build-separated (`G/termenv/termenv_unix.go:1`, `G/termenv/termenv_other.go:1`).
- **Split/runtime:** standalone module (`G/termenv/go.mod:1`); no event-loop contract established by the inspected API.
- **Inference—copy/pitfall/rationale:** capability policy and console-mode mutation must remain distinct operations. For Aclida, retain termicap as detection authority and put mutable console sessions in the OS layer; do not duplicate detection in every style/output crate. Windows mode restoration needs scoped lifetime handling.

## Tcell

- **Capabilities/API/layers:** `Screen` abstracts physical/emulated displays with Init/Fini and logical fill operations whose visibility is deferred until Show/Sync (`G/tcell/screen.go:24`, `:27`, `:29`, `:32`, `:38`). Platform backends include Windows, Unix and browser wasm (`G/tcell/tscreen_win.go:15`, `G/tcell/tscreen_unix.go:15`, `G/tcell/wscreen.go:15`). Linux console mouse has a start operation (`G/tcell/gpm_linux.go:171`).
- **Split/runtime:** independently versioned v3 module (`G/tcell/go.mod:1`); detailed backend goroutine lifecycle, diff algorithm and Windows console calls remain unverified.
- **Inference—copy/pitfall/rationale:** a screen interface should isolate buffered cell state from actual presentation and OS acquisition. Distinguish headless/simulated backends for testing. A portable abstraction does not eliminate platform-specific resource/error behaviour.

## Tview

- **Capabilities/API/layers:** application coordinates root primitive, focus, input/mouse capture, paste, drawing and suspension; forms expose a FormItem interface (`G/tview/application.go:78`, `:85`, `:161`, `:178`, `:254`, `:642`, `:808`, `:839`; `G/tview/form.go:22`). Application is explicitly optional for widgets (`G/tview/application.go:60`).
- **Runtime/split/platform:** application owns event/update queues and an input goroutine, and offers QueueUpdate/QueueUpdateDraw (`G/tview/application.go:52`, `:109`, `:327`, `:916`, `:925`). Separate module imports **tcell/v2**, whereas this corpus's tcell checkout is **v3** (`G/tview/go.mod:1`; `G/tview/application.go:8`; `G/tcell/go.mod:1`). Windows is therefore an indirect boundary, not validated by combining these checkouts.
- **Inference—copy/pitfall/rationale:** retained widgets and an application coordinator are a credible alternative to reducer models; updates from background tasks need an explicit UI queue. Avoid treating independently cloned versions as a tested dependency closure.

## Lipgloss

- **Capabilities/API/layers:** `Style.Render` turns styled content into strings; Canvas offers cells, composition, screen drawing and string rendering (`L/style.go:142`, `:268`; `L/canvas.go:17`, `:57`, `:62`, `:72`, `:81`, `:86`).
- **Split/runtime/platform:** standalone v2 module (`L/go.mod:1`); legacy Windows ANSI activation has an explicit platform helper (`L/ansi_windows.go:1`, `:15`). No application event loop was established in these sampled interfaces.
- **Inference—copy/pitfall/rationale:** styled strings and cell drawing should share width/style semantics while retaining explicit conversion boundaries. Aclida's style/layout separation is useful only if cell composition can reuse those semantics without circular dependencies. Static layout is not an interactive widget runtime.

## Charm x collection

- **Capabilities/API/layers:** source-level samples cover ANSI parser configuration (`G/x/ansi/parser.go:19`, `:59`, `:68`, `:76`), grapheme cells and buffers with resize/rectangular fill (`G/x/cellbuf/buffer.go:60`, `:189`, `:266`, `:293`), and Windows ConPTY create/read/write/resize/spawn (`G/x/conpty/conpty_windows.go:19`, `:55`, `:164`, `:171`, `:178`, `:200`).
- **Split:** multiple module manifests rather than a single x module: terminal, input, ANSI, cellbuf, VT, PTY and ConPTY are separately addressable (`G/x/term/go.mod:1`, `G/x/input/go.mod:1`, `G/x/ansi/go.mod:1`, `G/x/cellbuf/go.mod:1`, `G/x/vt/go.mod:1`, `G/x/xpty/go.mod:1`, `G/x/conpty/go.mod:1`). Additional module directories discovered include colors, windows, termios, editor, wcwidth, vcr, vttest, mosaic, pony, powernap, errors, etag, gitignore, nerdfont, json, sshkey and exp utilities; their substantive behaviour is **unverified**, not inferred from names.
- **Runtime/platform:** ConPTY owns OS resources with Close and pipe handles (`G/x/conpty/conpty_windows.go:125`, `:144`, `:154`); no collection-wide runtime contract was established.
- **Inference—copy/pitfall/rationale:** this collection demonstrates reusable low-level boundaries beneath high-level products, but not that every module warrants an Alire crate. Keep ANSI parsing/cell models in proof-friendly pure units; isolate PTY handles/process launch in Ada OS units. Prefer a few release units with internal packages over copying every experimental module. Network/SSH and generic JSON remain outside Aclida scope.

## Synthesis for the track lead (inference)

Use three distinct concepts: reusable pure terminal/text models; one terminal-session/runtime owner with platform drivers; widgets/forms/renderers above it. Keep logging and shell frontend policy optional. Compare reducer-style updates with retained widgets on ergonomics, but share event and rendering foundations. Ada tasks can supply input/effects while one UI task owns model mutation; protected queues supply the explicit cross-task update boundary. Gold proof candidates are parsing, layout, cells, state transitions and bounded queues; OS sessions, process launch and terminal restoration are narrow Ada boundaries. These are design deductions from the evidence above, not claims of SPARK verification in the Go libraries.

## Compact evidence index

| Concern | Primary source anchors |
|---|---|
| Runtime/effect lifetime | `G/bubbletea/tea.go:748`, `:766`, `:793`, `:1592` |
| Widget/editor/progress | `G/bubbles/textarea/textarea.go:277`; `G/bubbles/progress/progress.go:264` |
| Forms/accessibility | `G/huh/form.go:143`; `G/huh/field_input.go:431` |
| Markdown/highlight hook | `G/glamour/glamour.go:68`, `:225`, `:283` |
| CLI frontend/logging | `G/gum/main.go:75`; `G/log/logger.go:55` |
| Numerical animation | `G/harmonica/spring.go:216` |
| Windows console/PTY | `G/termenv/termenv_windows.go:100`; `G/x/conpty/conpty_windows.go:200` |
| Portable screen/application | `G/tcell/screen.go:27`; `G/tview/application.go:916` |
| Style/canvas/parser/cells | `L/style.go:268`; `L/canvas.go:72`; `G/x/ansi/parser.go:19`; `G/x/cellbuf/buffer.go:189` |

## Lead's follow-up source inspection

Additional source inspection after the initial reader finished, to deepen platform and
widget coverage. These are static observations, not execution results.

- **Bubble Tea Windows:** `G/bubbletea/tty_windows.go:13` saves input state and enters
  raw mode; line 30 enables `ENABLE_VIRTUAL_TERMINAL_INPUT`; lines 38 and 48 save output
  state and enable VT processing plus `DISABLE_NEWLINE_AUTO_RETURN`. Shared restoration
  calls `term.Restore` on input/output (`G/bubbletea/tty.go:44`). Windows has no SIGWINCH
  listener (`G/bubbletea/signals_windows.go:6`), so a portable resize abstraction must
  distinguish detection mechanisms rather than model everything as a POSIX signal.
  Input cancellation/resource shutdown has its own lifecycle (`G/bubbletea/tty.go:120`,
  `:151`), and query replies are drained separately (`:178`). **Inference:** coordinate
  active capability queries with the application's one input owner.
- **Bubbles expanded inventory:** reusable list filtering and asynchronous SetItems
  (`G/bubbles/list/list.go:294`, `:407`, `:858`); table model Update/View
  (`G/bubbles/table/table.go:202`, `:251`); file-picker Init/Update/View
  (`G/bubbles/filepicker/filepicker.go:251`, `:256`, `:378`); spinner update/view
  (`G/bubbles/spinner/spinner.go:131`, `:160`); paginator update/view
  (`G/bubbles/paginator/paginator.go:163`, `:178`); key-binding construction and help
  (`G/bubbles/key/key.go:54`, `G/bubbles/help/help.go:108`). These establish sampled
  interactive models, not just static layout helpers.
- **Line input and scrollback:** textinput exposes masked/no-echo modes
  (`G/bubbles/textinput/textinput.go:31`), suggestions (`:291`) and event update
  (`:572`). Viewport accepts content/lines, goes to bottom, handles mouse-wheel input
  and renders (`G/bubbles/viewport/viewport.go:223`, `:230`, `:588`, `:693`, `:725`).
  **Inference:** reusable editor and viewport state need not imply a second event loop.
- **Dependency cost:** Bubbles' single module brings runtime, style, clipboard,
  animation, width/segmentation and fuzzy matching dependencies
  (`G/bubbles/go.mod:5`). This supports grouping widgets as one release unit but also
  exposes the adoption cost of coupling every widget to all optional services.

## Completion

All assigned corpus entries accounted for: bubbletea, bubbles, huh, glamour, gum, log, x, harmonica, termenv, tcell, tview, and Lipgloss. None was absent. This is a source-sampled architectural slice, not an exhaustive feature audit: x ancillary modules and full widget inventories are explicitly unverified; Windows execution, rendering performance, Unicode correctness, streaming Markdown semantics and end-to-end dependency compatibility were not tested. No builds, proofs, commits, pushes, other worktrees or other-track reads were performed. Only this slice was written.

<!-- slice complete -->
