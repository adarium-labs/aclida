# Assessment of the current split

The current split is a credible static-output foundation, but does not cover the
expanded CLI/TUI/interaction goal. Its largest problem is the absence of shared
session/runtime/editor/document boundaries, not the number of crates. This conclusion
maps the 104 catalogue entries to inspected source; it does not claim that planned
features are implemented or that every unspecified function is absent.

## Coverage by capability family

| Catalogue | Current owner/evidence | Assessment |
|---|---|---|
| C001–C007 width, graphemes, reflow | Style.Visible_Width and Reflow; sibling String_Types.Width | Substantial existing algorithms. Several competing measurement/configuration paths need one contract. |
| C008–C013 styles/protocol text | Style builders, SGR, hyperlinks, Strip_Ansi; Terminal_Buffer | Useful foundation with two composition representations: encoded strings and deferred spans. |
| C014 cell surface | Terminal_Buffer is text/spans, not rectangular cells | A cell surface with wide-cell invariants is an additional abstraction, not a rename of Terminal_Buffer. |
| C015–C022 layout | Empty Aclida.Layout; private help layout in CLI | Generic layout remains planned; help has useful local algorithms requiring semantic comparison before reuse. |
| C023 capability facts | termicap Get/Detect and existing terminal snapshots | Available; do not rebuild detection. Negotiation/cache effects need explicit session ownership. |
| C024–C036 interactive terminal | termicap probes and output Platform seam cover parts | Detection/probe sessions are not a general input/runtime backend. Raw leases, event parsing, query routing and cancellation need design. |
| C037–C051 runtime | Terminal output/capture, CLI execution machine | CLI execution lifecycle is not a TUI event/render runtime. No general session-coordinated live region or cell-diff host was established by this inspection. |
| C052–C074 editor/widgets/prompts | Future companion prompts in old spec/roadmap | Expanded editor, widget and embedded prompt model requirements lack a defined crate boundary in the old split. |
| C075–C082 progress | Planned progress/spinner/multi-progress | Reasonable companion concept, but requires shared log/prompt/session ownership beneath it. |
| C083–C088 documents | Docgen renders offline docs; CLI help IR exists | Neither is the streaming Markdown/diff/transcript model used by harnesses. Keep those distinct. |
| C089–C100 app plumbing | Terminal sinks, CLI env/value providers/i18n/callback seams | Partial reusable foundations; no coherent cross-library process/PTY/config/path/logging contract was established. |
| C101–C104 CLI/docs | CLI and docgen | Substantial implemented surface; preserve captured handles, command IR and one-way docgen consumption. |

Primary anchors: `libs/style/src/aclida-style.ads:225`, `:650`, `:728`, `:740`;
`libs/reflow/src/aclida-reflow.ads:193`, `:326`;
`libs/layout/src/aclida-layout.ads:8`;
`libs/aclida_terminal/src/aclida-terminal.ads:140`, `:326`, `:369`;
`libs/cli/src/aclida-cli-help-layout.ads:81`;
`libs/cli/src/aclida-cli-value_providers.ads:311`;
`libs/cli/src/aclida-cli-i18n.ads:118`.
Detailed own-source observations and sibling updates are in `aclida-source-notes.md`.

## Top five findings

1. **A terminal session is missing as the coordinating abstraction.** The existing
   output API explicitly requires external serialization because shared error/flush
   state is not task-safe (`libs/aclida_terminal/src/aclida-terminal.ads:69`). Concurrent
   progress producers, logging, prompts and query replies cannot safely own separate
   cursor writers. Cargo and pnpm solve this coordination explicitly
   (`existing/cli-apps/cargo/crates/cargo-util-terminal/src/shell.rs:140`;
   `existing/cli-apps/pnpm/pnpm11/cli/default-reporter/src/liveOutput.ts:89`).
2. **Pure presentation data and detecting/I/O operations are interleaved.** Terminal
   stores styled data and opens/writes sinks in the same package; style rendering can
   populate a background cache or issue XTVERSION
   (`libs/aclida_terminal/src/aclida-terminal.ads:19`, `:61`;
   `libs/style/src/aclida-style.ads:112`). An explicit-background pure Render overload
   already exists (`libs/style/src/aclida-style.adb:879`), so extraction is feasible.
3. **Unicode contracts are fragmented and some design premises are obsolete.** Terminal
   Display_Width counts code points (`libs/aclida_terminal/src/aclida-terminal.adb:314`),
   Style uses Umwi.Count (`libs/style/src/aclida-style.adb:1344`), and Reflow uses cluster
   iteration (`libs/reflow/src/aclida-reflow.adb:40`). anystrings now supplies cluster
   slicing and column truncation (`../anystring/src/strings/standard/standard_width.ads:128`,
   `:164`). Adopt those seams rather than reimplement the old missing-iterator proposal.
4. **The old roadmap/spec addresses output companions, not the new product envelope.**
   Tier 4 lists prompts, width integration, progress and layout, but no editor/runtime/
   streaming-document/process stack (`existing/frameworks-analysis/roadmap.json:1984`,
   `:2143`, `:2215`, `:2328`). This is scope expansion requiring new requirements,
   not proof that prior implementation violated its own narrower specification.
5. **Crate/project ownership and proof accounting need a migration of their own.**
   Style compiles common source directly (`libs/style/aclida_style.gpr:8`); proof
   tooling enumerates crate identities (`tools/prove_lib.sh:18`, `tools/prove.sh:78`,
   `:532`). More crates without one owner per Ada unit would worsen the problem.

## Dependency direction and API coupling

Current CLI declares style, terminal and termicap dependencies
(`libs/cli/alire.toml:47`). This direction is not inherently an architectural error:
a user-facing command runner needs presentation. The difficulty is that a parser-only
consumer and pure help transformation inherit presentation types and side-effecting
defaults. Root_Command exposes Terminal types (`libs/cli/src/aclida-cli-commands-root_command.ads:111`),
and help override results are materialized into strings against capabilities
(`libs/cli/src/aclida-cli-help-renderer.ads:32`). The proposed target is CLI→pure render
models; the application host wires execution results to terminal/runtime adapters.
That is a deliberate public API migration, not a harmless manifest cleanup.

Reflow's manifest dependency on style does not mean it shares the style parser at
runtime; the spec documents no Style calls (`libs/reflow/src/aclida-reflow.ads:56`),
and reflow maintains its own nested ANSI machinery (`libs/reflow/src/aclida-reflow.adb:12`).
The proposed render crate should consolidate protocol text semantics internally.

Docgen's CLI dependency is legitimate dogfooding: its own frontend uses CLI, while
the document engine consumes the schema (`libs/docgen/aclida_docgen.gpr:23`). Keep
cli→docgen forbidden. Offline schema JSON support already in docgen is not a mandate
to ship a general JSON library for all future app services.

## Contract and platform risks

Terminal span documentation calls offsets code points, but constructors and the walk
use backend storage units consistently (`libs/aclida_terminal/src/aclida-terminal.ads:105`;
`libs/aclida_terminal/src/aclida-terminal.adb:213`, `:410`). This is a public contract
ambiguity, not an established misrendering defect. Public record construction and
Plain's direct assignment also make the no-ANSI invariant caller-dependent
(`libs/aclida_terminal/src/aclida-terminal.ads:140`;
`libs/aclida_terminal/src/aclida-terminal.adb:208`). A future validated private model
should distinguish literal input, attributed text and trusted terminal commands.

Existing Windows output uses CRT _write, with explicitly incomplete closed-pipe
classification (`libs/aclida_terminal/src/aclida_terminal_errno.c:26`). termicap has
Win32 VT helpers and raw probe lifetime (`../termicap/src/windows/termicap-win32_vt.ads:12`;
`../termicap/src/termicap-osc.ads:128`). These are assets to coordinate, not proof of a
complete Win32 input/ConPTY runtime. Scalar Termicap.Cell_Width tables
(`../termicap/src/termicap-cell_width.ads:12`) do not replace grapheme-aware Umwi.

## SPARK posture and Track 3

The current recorded state is zero CLI legality errors and 130 unproved checks
(`STATUS.md:36`), not the historical hundreds of legality failures in old architecture
text. No checks were rerun. ADR-0003's ladder is Silver blanket/Gold designated units;
the study brief's pure-core Gold ambition must be scoped into future contracts.
An empty layout or Off body passing the proof command does not mean its intended
capability is functionally proved. Sibling string/width contracts remain explicit
trust boundaries (`../anystring/docs/proof-boundaries.md:49`).

Do not move files or change CLI APIs during active Track 3 lots. Record the accepted
design first; finish/reconcile those lots, then migrate one seam at a time with new
proof scopes and trace evidence. `STATUS.md:91` requires proof work for 1.0.0 and
rejects nested Run; this study does not reopen that decision.
