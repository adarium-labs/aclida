# Owner decisions and open questions

Recommendations are study conclusions, not approvals. The binding brief already
settles Windows, anystrings, allowed dependencies, tasking permission and the broad
CLI/TUI/plumbing scope; those are not reopened here. No implementation is blocked
merely to ask these now: this file records decisions for the later design review.

## Top five

| ID | Decision / options | Recommendation | Why / affected capabilities |
|---|---|---|---|
| Q1 | Release granularity: recommended 13 units; keep current small rendering crates plus one interaction crate; many microcrates | Adopt the 13-unit target with common, render, layout, terminal, runtime, editor, widgets, prompts, progress, document, app, cli, docgen | Independent editor/progress adoption and shared rendering semantics justify these seams. Internal Ada children isolate proofs without one Alire version per algorithm. C001–C104; proposed-split alternatives compare costs. |
| Q2 | When to extract CLI presentation: during active Track 3; after current lots reconcile; defer indefinitely | Finish/reconcile active lots, snapshot evidence, then migrate one presentation seam at a time | Avoid destabilizing current proof work. CLI→pure render target requires real API changes, not deleting dependencies while Terminal types remain public. C101–C103. |
| Q3 | Terminal/probe ownership: startup-only probes; coordinated suspension for re-probe; transport integration with termicap | Startup preflight plus explicit suspended re-probe first; design runtime reply routing later | Existing termicap Probe_Session owns raw mode. Never allow hidden Render probes to race the UI reader. This needs a supported upstream seam before integrated probing can be promised. C023–C036. |
| Q4 | Markdown and retained transcript contract: full grammar/revision support; limited streaming subset; external parser-only hook | Preserve source and support revisable block state; explicitly specify initial grammar and bounded source/cache budgets before coding | Late references can revise old output; fixed append-only painting is inadequate. Select a staged native parser or adapter after a grammar/proof-cost spike. Syntax highlighting stays a hook. C083–C088. |
| Q5 | Windows floor/fallback: modern VT/ConPTY baseline with plain fallback; broad legacy Win32 parity; VT-only rejection | Modern supported Windows/VT/ConPTY first, native input/encoding/mode handling, documented plain/Unsupported fallback on legacy consoles | Windows is mandatory, but legacy console parity is a separate scope commitment. Define exact OS/version floor and required CI devices before driver implementation. C023–C036, C095–C098. |

## Further decisions

| ID | Decision / options | Recommendation | Consequence and evidence gap |
|---|---|---|---|
| Q6 | Width authority: anystrings Width/Umwi cluster policy; scalar termicap widths; duplicate local algorithms | Reuse anystrings Width and an explicit immutable policy; termicap scalar tables are not a grapheme substitute | Specify ambiguous width, emoji selectors, malformed ingress and index units. Gold algorithms remain conditional on trusted Unicode contracts; end-to-end Unicode proof is separate work. |
| Q7 | Capacity model: unbounded heap everywhere; fixed global limits; configurable bounded windows plus external history storage | Configurable bounded event/frame/editor windows, Result on admission failure, paged transcript/history adapters | Need default budgets and recovery UX. Ordered deltas must not be coalesced as snapshots. Callback/persistence engines stay outside pure model. |
| Q8 | Secret-input guarantee: masking only; best-effort scrub; strict zeroization | Promise no echo/history/logging first; decide a separate best-effort/strict memory policy explicitly | anystrings storage can copy and allocate; masking does not establish zeroization. A strict storage guarantee may conflict with uniform String_Type and needs an owner-level resolution, not a silent alternate string type. |
| Q9 | Editor keymap/API scope: basic editing; Emacs/Vim parity; arbitrary plugin keymap DSL | Initial explicit action/keymap model with basic/Emacs-oriented bindings, extensible action tables; stage Vim separately | Multiline Unicode, selection, completion and undo are core; full modal parity is a substantial optional contract. IME-safe submit/cursor behavior needs platform tests. |
| Q10 | Process terminal embedding: opaque byte-stream handoff; bounded VT emulator; full emulator/media | Pipe/PTY lifecycle and terminal handoff first; add an optional bounded VT screen model only for embedded-child workflows | ConPTY spawning is in scope. A terminal emulator is a distinct capability from hosting a child; full graphics/media emulation has no justification for the initial stack. |
| Q11 | Config/logging/i18n engines: integrated format/catalogue engines; typed providers and sinks | Neutral precedence/path/message/log records with external format/catalogue encoders | Corpus evidence is thinner here. Specify XDG vs Windows known-folder policy, config source order and locale/plural callback contracts; reuse current CLI request vocabulary. No new parser dependencies without ADR. |
| Q12 | Public callback ergonomics: arbitrary closures everywhere; generic/static providers; mixed | Static/generic core where practical, captured typed handles and narrow Off callback invocation | Do not claim arbitrary callbacks are proved. Avoid forcing a public global registry or runtime name/index lookup into CLI handlers. |
| Q13 | Scheduling: caller-only event loop; mandatory task host; selectable one-owner host with optional workers | Deterministic Step plus default one-owner host and optional bounded task adapters | Decide precise queue saturation and cancellation/join contracts. Tasking permission does not establish fairness or deadlock freedom. No per-widget tasks. |
| Q14 | Packaging/version policy: independent releases immediately; aligned family versions; monorepo meta-package only | Initially aligned compatible versions with direct subset dependencies; optional virtual meta-package | Audit common source ownership and string-backend configuration. Local path pins currently block publication (STATUS.md:38). Measure closure cost before further splits. |
| Q15 | Accessibility scope: theme changes; explicit sequential transcript mode; full assistive-technology integration | Explicit readable append-only/sequential prompts, reduced animation and configurable input/output, then test with users | Gemini avoids alternate buffer for screen-reader policy; Huh exposes accessible paths. These source patterns do not prove accessibility compliance. |

## Research and verification still needed

- No performance measurements or Windows/macOS executions were performed. Source
  inspection cannot choose numeric frame budgets, transcript limits or prove parity.
- Validate the proposed dependency closure against actual Alire/GPR ownership in an
  implementation spike; this study deliberately did not build or create manifests.
- Determine which functional properties merit initial Gold proofs, including exact
  analyzed scopes and trusted anystrings/Umwi contracts. No blanket Gold claim.
- Audit app-path/config/i18n requirements beyond the source-sampled corpus before
  committing precise precedence or locale semantics. They are binding scope even
  when not established by these app slices.
- The blind Claude track and later cross-review may expose alternatives; no Claude
  material was consulted. Cross-review is explicitly later work, not silently folded
  into this recommendation.

All five reader outputs are complete. Four initial readers and their replacements
were interrupted by two externally reported daemon SIGTERMs; persisted high-reader
sessions resumed and delivered. No unresolved reader failure remains.
