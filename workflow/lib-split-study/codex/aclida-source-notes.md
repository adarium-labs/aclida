# Aclida-side source inspection notes

2026-11-21, Codex track. Supporting evidence, not the final split recommendation.
Read-only source study: no build, proof, commit, other worktree or Claude-track access.
Paths beginning `../` refer to sibling checkouts. Proof levels below distinguish intended
posture from verified evidence; no proof was rerun for this study.

## Current source facts

| Evidence | Observation | Architectural implication (inference) |
|---|---|---|
| `libs/cli/alire.toml:47` | CLI declares termicap, style and terminal dependencies (following anystrings and functional). | Parsing adoption currently brings terminal presentation dependencies. Whether this is harmful depends on the facade/core boundary. |
| `libs/style/aclida_style.gpr:8` | Style compiles `../common/src` into its own project. | A manifest-only dependency diagram misses shared source ownership; crate extraction needs a single owner for root/common Ada units. |
| `libs/common/src/aclida.ads:15` | Aclida root namespace is pure. | Preserve one canonical namespace owner across all new projects. |
| `libs/common/src/aclida-results.ads:26` | Generic Result wraps Functional.Result. | Reuse existing result semantics across I/O and cancellation boundaries. |
| `libs/aclida_terminal/src/aclida-terminal.ads:19` | Terminal_Buffer holds text and sorted non-overlapping style spans. | This is useful reusable presentation data, independent of terminal handles. |
| `libs/aclida_terminal/src/aclida-terminal.ads:69` | Standard-stream output is explicitly not task-safe; error/flush facts are shared package state. | Multiple progress producers require a single output owner, not just multiple Terminal handles. |
| `libs/aclida_terminal/src/aclida-terminal.ads:105` | Span offsets are documented as code-point indices. | Offset units require a precise public contract. |
| `libs/aclida_terminal/src/aclida-terminal.adb:213` | Styled computes span length using String_Types.Length; Concat shifts by Length at line 224. | Contract ambiguity: Length is backend storage length, not always code points. This is not an asserted runtime defect; rendering may consistently use storage units. |
| `../anystring/src/strings/standard/standard_string_operations.ads:19` | Standard backend Length/Element operate on UTF-8 bytes. | Bytes, storage units, code points, graphemes and terminal cells must be distinct coordinate domains. |
| `libs/aclida_terminal/src/aclida-terminal.ads:140` and `libs/aclida_terminal/src/aclida-terminal.adb:208` | Buffer is a public record; Plain directly stores supplied text. | The documented no-ANSI invariant is not enforced by opaque construction; future trusted input paths need validation/sanitization policy. |
| `libs/aclida_terminal/src/aclida-terminal.adb:314` | Display_Width returns Code_Point_Length. | Do not use it as terminal column geometry. |
| `libs/aclida_terminal/src/aclida-terminal.ads:235` | Help column layout is directed to Style.Visible_Width instead. | Current approximation is documented, not evidence that every layout path is broken. |
| `libs/aclida_terminal/src/aclida-terminal-platform.ads:34` | Platform seam is SPARK Off. | Keep resource operations behind small explicit contracts. |
| `libs/aclida_terminal/src/aclida_terminal_errno.c:26` | POSIX write and Windows CRT _write are used; Windows closed-pipe classification remains conservative. | Existing Windows support is not a full console/ConPTY backend. |
| `libs/style/src/aclida-style.ads:22` | Style includes builders, merging, SGR emission, hyperlinks, ANSI stripping and width. | Rendering models and terminal protocol processing are currently colocated. |
| `libs/style/src/aclida-style.ads:112` | Adaptive render can detect background; hyperlink capability confirmation can issue XTVERSION. | Do not call default detecting overloads from a deterministic layout/render loop. |
| `libs/style/src/aclida-style.adb:830` | Three-argument Render resolves background through cache/detection. | Explicit capabilities alone do not guarantee purity. |
| `libs/style/src/aclida-style.adb:879` | Four-argument Render accepts explicit Background and computes output. | A pure-path seam already exists; preserve it rather than claiming a full rewrite is necessary. |
| `libs/style/src/aclida-style.adb:1344` | Visible_Width strips ANSI, encodes UTF-8, calls Umwi.Count. | Width is a trusted Unicode boundary, distinct from scalar-width tables. |
| `libs/reflow/src/aclida-reflow.ads:10` | Reflow accepts ANSI-bearing String_Type and preserves escape sequences. | Its composition substrate differs from Terminal_Buffer's deferred spans. |
| `libs/reflow/src/aclida-reflow.adb:40` | Width uses Umwi.Clusters; legacy Count can raise on malformed UTF-8. | Malformed-input behavior and width configuration must be harmonized before shared layout. |
| `libs/reflow/src/aclida-reflow.adb:72` and `:731` | Cluster splitting and Break_Anywhere are implemented. | Header comments at ads lines 51–54 are stale; do not classify this capability as absent. |
| `libs/reflow/src/aclida-reflow.ads:56` | Style is a compile dependency but reflow documents no runtime Style calls in v1. | Manifest edges do not imply algorithm reuse. |
| `libs/layout/src/aclida-layout.ads:8` | Layout is an empty package. | Its feature set is planned, not implemented. |
| `libs/cli/src/aclida-cli-help-layout.ads:81` | CLI has local word-wrap/hanging-wrap/pad operations. | Consolidation may remove duplication, but only after comparing exact help semantics. |
| `libs/cli/src/aclida-cli-help-renderer.ads:32` | Override returns Terminal_Buffer then materializes against capabilities; default section path is a migration seam. | A new representation needs a staged migration of both default and override renderers. |
| `libs/cli/src/aclida-cli-help-renderer.ads:49` | Help render documents live counter and style/termicap cache effects. | Do not equate a SPARK-On spec with a pure functional renderer. |
| `libs/cli/src/aclida-cli-i18n.ads:118` | Existing translation requests distinguish simple, contextual and plural messages. | General interaction i18n should reuse the request vocabulary, not introduce a competing callback convention. |
| `libs/cli/src/aclida-cli-value_providers.ads:311` | Value provider Name/Lookup seam exists. | Config integration should retain a provider seam; format parsers remain outside scope. |
| `libs/docgen/aclida_docgen.gpr:23` | Docgen depends on CLI for its own command-line frontend (dogfooding). | Schema consumer independence and executable frontend dependencies are different concepts; this is not a reverse cli→docgen dependency. |

## Sibling boundary updates relative to older studies

| Evidence | Current fact / limitation |
|---|---|
| `../anystring/src/strings/standard/string_types-width.ads:7` | Optional Width child keeps width-specific surface separate from String_Types. |
| `../anystring/src/strings/standard/standard_width.ads:111` | Display width and grapheme count are available. |
| `../anystring/src/strings/standard/standard_width.ads:128` | Cluster element/slice/head/tail exist. |
| `../anystring/src/strings/standard/standard_width.ads:164` | Head_By_Width and Truncate_With_Ellipsis exist (the latter at line 172). |
| `../anystring/src/strings/standard/standard_width.ads:29` | Width implementation is SPARK Off through Umwi. Pure computation does not imply proved implementation. |
| `../anystring/docs/proof-boundaries.md:49` | Backend proof table distinguishes fully proved standard operations and trusted Off bodies elsewhere. This is published local evidence, not newly reproduced results. |
| `../umwi/src/umwi.ads:12` | Configuration includes ambiguous-width context and emoji-selector/modifier behavior. Pass an immutable configuration explicitly. |
| `../umwi/src/umwi.ads:225` | Public Next_Cluster exists, alongside Clusters at line 267. The old missing-iterator concern is obsolete. |
| `../termicap/src/termicap-capabilities.ads:160` | Detect/Get have Side_Effects; Get is per-stream cached. Cache captures override state when populated (line 167). |
| `../termicap/src/termicap-capabilities.ads:202` | Full snapshot adds keyboard/mouse/graphics/clipboard detection. Detection does not establish interactive event decoding or clipboard payload operations. |
| `../termicap/src/termicap-cell_width.ads:12` | Versioned scalar width table exists; it is not whole-grapheme segmentation. |
| `../termicap/src/termicap-osc.ads:128` | Probe_Session owns raw mode and resource lifetime; second concurrent Open fails. Future UI input ownership must coordinate with probes. |
| `../termicap/src/windows/termicap-win32_vt.ads:12` | Win32 console helpers enable VT and access console handles. |
| `../termicap/src/windows/termicap-win32_vt.ads:95` | ConPTY-aware detection gate exists; this is not a ConPTY subprocess-spawning API. |

## Material reviewed and status cautions

Read all seven library manifests and source AGENTS files where present; inspected the
CLI/style/common/docgen project files. Tier 4 was queried with the read-only canonical
`tools/roadmap.ts list --tier 4`: styled output and text reflow done, layout/prompts/
progress/capability integration pending. Source anchors for roadmap entries include
`existing/frameworks-analysis/roadmap.json:2075`, `:2143`, `:2161`, `:2215`, `:2233`, `:2328`.

The canonical old split is recorded at
`existing/frameworks-analysis/aclida_terminal_libs_spec.md:169`; it covers text rendering,
prompts and progress, not the whole expanded TUI/app-plumbing brief. Its historical
Unicode/API sections must not override current sibling code.
`existing/layout-frameworks-analysis/global_report.md:24` recommends measure→layout→render
and a structured substrate; treat it as prior analysis, not direct framework evidence.

Final recommendations remain pending the other four reader slices. No coverage counts,
proof success claims, performance claims or final crate boundaries are inferred here.

Follow-up inspection: `libs/aclida_terminal/src/aclida-terminal.adb:410` walks spans with
Length and Slice consistently in storage coordinates. Therefore the index mismatch
above is specifically a documentation/public-contract ambiguity; it does not establish
misrendering of buffers produced by Styled/Concat. External construction remains a
separate invariant-enforcement concern.

## Proof and migration constraints verified from current tooling

`STATUS.md:36` is more current than ADR-0003's historical state section: CLI has
zero legality errors and 130 unproved checks in the recorded baseline. This study
does not reproduce that baseline. `STATUS.md:91` makes proof completion a 1.0.0
condition and rejects nested Run. Do not use a terminal redesign as an excuse to
reopen CLI reentrancy or interrupt the in-flight proof lots.

`docs/adr/0003-spark-gold-target.md:35` scopes Silver to CLI and Gold to designated
units. The new study brief broadens the desired pure-core Gold posture, but that
is a design target, not an existing proof claim. A crate passing GNATprove can
still contain Off bodies: report analyzed scope and trusted contracts explicitly.

`tools/prove_lib.sh:18` enumerates seven crate names. `tools/prove.sh:78` maps
crate names to projects; `tools/prove.sh:532` hard-codes dependency-name mapping.
Any future rename/merge must migrate these registries, proof baseline paths and
cache identities together. `tools/prove.sh:326` derives sources from the current
crate path and deliberately excludes other crates' sources; shared-source
ownership therefore matters to trustworthy proof accounting.

Future capability feasibility should use the following distinctions:

| Kind | Feasible target | Required boundary / proof property |
|---|---|---|
| Geometry, allocation, clipping | Gold | Coordinates stay in bounds; allocation totals respect constraints or return explicit infeasibility. |
| Cell surfaces and diff plans | Gold | Wide-cell continuation invariants; applying a plan reconstructs target surface, under declared terminal semantics. |
| Incremental protocol decoding | Gold | Bounded accumulation, total progress on malformed input, explicit timeout events; decoded semantics only for supported protocols. |
| Editor and focus models | Gold | Cursor/selection are valid grapheme boundaries; updates preserve text/model invariants. |
| Reflow over premeasured clusters | Gold | Every non-overflow line respects budget and text/style spans remain valid; trusted width inputs are explicit. |
| Unicode segmentation/width adapter | Off today | Umwi/anystrings Width implementation is unproved; do not claim end-to-end Unicode correctness through it. Validate outputs before a Gold core consumes bounded width/index records. |
| Progress and scheduler models | Gold | Monotone counters where configured, bounded queue/cancellation state transitions; not OS scheduling fairness. |
| Task/protected-object transport | Silver candidate | Jorvik-compatible bounded queues and ownership; target supported subset separately from dynamic workers and FFI. |
| User callbacks | Off island | Generic/static core where practical; callback invocation cannot inherit a proof of arbitrary user behavior. |
| OS terminal, processes, PTY, signals | Off | Resource lifecycle state machine can be Gold; actual acquisition/read/write/restore remains trusted Ada/FFI. |
| Markdown/diff stream model | Gold in bounded stages | Partial token/block state and patch indices can be proved; the full standard grammar and unbounded transcripts are a separate cost question. |

All stored text must remain anystrings String_Type even in a bounded model;
bounding model capacities does not authorize replacing text with Standard.String.
Allocation failure, cancellation, EOF, closed reader and unsupported capability
need distinct Result/outcome cases; exceptions are not normal control flow.
