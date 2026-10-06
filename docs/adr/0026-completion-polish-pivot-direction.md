# Completion Engine Polish with Deferred Pivot-Format Consumer

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-09-26
* Extends: ADR-0014 (completion engine polish)

## Context and Problem Statement

SHELL-COMP-POLISH (roadmap tier T3) covers seven approved requirements
(FUNC-SHELL-012 .. 018) that refine the existing in-process Ada completion
engine: golden-output determinism per backend (012), the pinned Fish
`value<TAB>description` contract (013), exclusion of already-used
non-repeatable options (014), inherited-option context resolution for nested
chains (015), XDG/path-correct install guidance (016), and two testability
seams (017, 018).

A parallel, longer-range question sits on top of this slice: the 
**replace-later direction**. Two prior ADRs established a pivot-consumer
philosophy for declarative documents derived from the command model:

* **ADR-0023** fixed a hidden `__dump-registry` subcommand that emits a single
  lossless JSON document in the OpenCLI + Aclida superset schema
  (`"opencli": "0.1"`, `"schema": "aclida-1"`), with Aclida-only facets under
  `x-aclida-*` keys.
* **ADR-0024** ruled that man/markdown renderers are **external schema-only
  tools** that parse the dump as their sole runtime input, never importing
  `Aclida.CLI.*`.

Shell completion is a candidate for the same treatment: instead of the
in-process engine generating candidates, an external consumer (for example a
**carapace-spec** reader) could read the `__dump-registry` document and serve
completions. The scope decision (option C) is: **polish the existing Ada engine
now**, and record the migration path to an external consumer as future work.

## Decision Drivers

* The seven approved requirements are finish-quality work on a working engine;
  they deliver value immediately regardless of any future pivot.
* FUNC-SHELL-012/013 require byte-stable golden output from `Format_Output` /
  `Generate_Script` — these are self-contained engine guarantees, not consumer
  concerns.
* FUNC-SHELL-014/015 depend on *runtime* command-line context (the current
  words, the resolved chain) that the dump alone does not capture; an
  external consumer would still need a callback channel back into the binary
  for the already-used/inherited logic. The in-process engine is the natural
  home for that today.
* No approved requirement mandates building a carapace-spec / pivot-format
  consumer; the replacement is its own future item.
* The "external schema-only tool" precedent (ADR-0024) is compelling for
  declarative renderers (man/markdown), but completion is *interactive* and
  callback-driven, so the analogy only partially transfers.
* DOC-PIVOT-OPENCLI is not yet converged; upstream `spectreconsole/open-cli`
  decisions will govern whether a completion-spec dialect is published.
  Building the consumer before that converges risks rework. Hence
  `status=pending`.
* Pre-release reality: no external users; keeping the public completion API
  stable now avoids churn while the engine still evolves.

## Considered Options

* **Option A — build the external pivot-format/carapace-spec consumer now**
  (instead of polishing the in-process engine). Rejected: no requirement
  demands it; DOC-PIVOT is unconverged; the callback/context pieces (014/015)
  still need the engine.
* **Option B — polish the engine and build the consumer in the same slice.**
  Rejected: doubles the slice for zero gating benefit; the consumer is a
  discrete future item.
* **Option C — polish the in-process Ada engine now, record the external
  consumer as pending future work** (chosen).

## Decision Outcome

Chosen option: **option C** — polish the existing in-process Ada completion
engine for FUNC-SHELL-012..018 (this SHELL-COMP-POLISH slice), and **do not**
build a pivot-format / carapace-spec consumer in this feature. The migration
path to an external consumer is recorded as future work, gated on
DOC-PIVOT-OPENCLI converging.

1. **In-process engine is the delivered completion path.** `Generate_Completions`,
   `Format_Output`, `Generate_Script`, and the built-in `completion` /
   `__complete` subcommands implement the seven requirements directly, with no
   dependency on the `__dump-registry` document.
2. **The external-consumer direction is recorded, not built.** A future feature
   may read the ADR-0023 dump via an external schema-only tool (per ADR-0024's
   philosophy) to drive completions — e.g. a carapace-spec reader. It is
   tracked as its own future item with `status=pending`, and will be re-opened
   only when DOC-PIVOT-OPENCLI publishes a completion-relevant dialect.
3. **Public completion API stays stable enough for a future external
   consumer.** `Generate_Completions`, `Get_Option_Completions`,
   `Format_Output`, `Generate_Script`, and the shell-backend interface remain
   the stable seams. The already-used and inherited capabilities (014/015) are
   preferred to live engine-side so a future consumer can reuse the same
   logic or wrap it.
4. **No new requirement introduces the carapace consumer.** The replacement is
   deliberately **not** folded into FUNC-SHELL-012..018; it remains a separate
   roadmap item.

## Consequences

### Positive

* Seven approved requirements shipped now on a proven engine, with zero pivot
  risk.
* Golden determinism, repeatability exclusion, inherited-option resolution,
  XDG guidance, and the test seams are provided immediately.
* The public completion API staying stable means a future external consumer
  can slot in without a rewrite of the shell-facing contract.
* No premature coupling to an unconverged OpenCLI paper spec.

### Negative

* The pivot-format consumer is not built; completion remains in-process for the
  foreseeable future (acceptable — it is the interactive, callback-driven part
  of the system).
* If DOC-PIVOT later favours a carapace-spec consumer, the in-process engine
  work is a parallel path, not a replacement — a small amount of future
  extraction effort to make an external consumer read the same context.

## Links

* Implements: FUNC-SHELL-012 .. FUNC-SHELL-018 (lineage: `docs/requirements/02-functional/cli/shell.sdoc` (live: `requirements/llr/llr_20_shell.yaml`)).
* [ADR-0023](0023-pivot-first-command-ir-export.md) — the `__dump-registry` superset JSON an external consumer would read.
* [ADR-0024](0024-renderers-as-external-schema-only-tools.md) — the "external schema-only tool" philosophy the future consumer follows.
* [ADR-0014](0014-shell-completion-architecture.md) — the runtime-callback completion architecture being polished.
* Roadmap: SHELL-COMP-POLISH (this slice); future external consumer gated on DOC-PIVOT-OPENCLI.
* Tech-spec: `docs/tech-specs/shell-completion-polish.md`.
