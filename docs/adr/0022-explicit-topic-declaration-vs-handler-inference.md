# Explicit Topic Declaration vs. Inference from a Missing Handler

* Status: accepted
* Deciders: Project maintainers
* Date: 2026-09-24

## Context and Problem Statement

HELP-TOPICS (roadmap T3) introduces non-executable, help-only entries
("topics") to the command tree. An architectural hazard arises immediately:
today, a resolved command without an attached handler is not an error —
`Run` falls back to showing that command's help and returns success
(`Exec_No_Handler` branch in `Aclida.CLI.Commands.Root_Command`). Once
topics exist, that fallback becomes ambiguous. When `Run` reaches a command
with no handler, the framework cannot tell apart:

1. An **intentional topic** — the author wanted a help-only entry
   (`app tutorial` prints a free-form article).
2. A **bare group command** — an intentional grouping node with
   subcommands whose conventional bare invocation (`app remote`) shows
   help.
3. A **forgotten handler** — the author declared an executable command but
   never attached its handler; silent help-and-success hides an
   application bug.

Cobra resolves this by convention (a command with no `Run`/`RunE` is
implicitly help-only); Click resolves it by decoration topology
(`@group` vs `@command`). Aclida leans on compiler-checked explicitness
(ADR-0011's declared argument hierarchy, ADR-0015's ban on implicit
lookup): should topic status be **declared** by the application, or
**inferred** by the framework from the absence of a handler?

## Decision Drivers

* A silent no-op dispatch of a handler-less *executable-looking* command
  masks application bugs (the cost of pure inference).
* The "group command with subcommands, bare invocation shows help" idiom
  is established CLI practice and predates topics; breaking it would churn
  every existing application and hundreds of AUnit pins.
* SPARK and the Result pattern favour explicit, total dispatch decisions
  over behavioural inference at runtime.
* The dispatch bypass for topics must be unambiguous and cheap: no Help IR
  construction, no hooks, no middleware.
* Handler attachment is the execution engine's source of truth
  (`Exec.Attach_Handler`), not a field on `Command` — inference would need
  an execution-engine consultation (or a denormalised flag) on every
  dispatch path.

## Considered Options

* **Infer** topic status from a missing handler (Cobra-style: no handler
  ⇒ help-only).
* **Infer, scoped** — no handler ⇒ help-only, but error when the command
  is a leaf.
* **Infer from handler AND subcommands** — leaf without handler ⇒ error;
  node without handler ⇒ intentional group.
* **Declare** topics explicitly via a new `Mode_Topic` command mode
  (compiler-visible, mirrors `Mode_Direct`/`Mode_Hybrid`).

## Decision Outcome

Chosen option: "**Declare** topics explicitly via `Mode_Topic`", with the
existing group-command fallback preserved for *bare group invocations*
(`Mode /= Mode_Topic`, no handler, **has subcommands**) byte-identically.

* `Aclida.CLI.Command.Command_Mode` gains `Mode_Topic`, set only through
  the `Make_Topic` factory. A topic has no handler slot: all four
  handler-taking `Add_Subcommand` overloads and `Root_Command.Set_Handler`
  carry `Pre` aspects rejecting topic modes.
* Dispatch: resolution of a `Mode_Topic` command emits its
  `Long_Description` as raw text and returns `Exit_Success` at Step 6.2 of
  `Run` — before hooks, middleware, validation, and the Help IR builder.
  The built-in help subcommand routes `app help <topic>` through the same
  shared `Emit_Topic_Description` helper. A topic therefore never gets a
  usage line or an options table under any entry point.
* Diagnostic (Decision 4 default): when `Run` dispatches to an **execution
  leaf** — `Mode /= Mode_Topic`, no handler attached, no registered
  subcommands — `Run` emits a stderr diagnostic naming the resolved path,
  stating that no handler is attached, and advertising both remedies
  (`Add_Subcommand` with a handler / `Set_Handler`, or `Make_Topic` if a
  help-only entry was intended). It returns `Exit_Usage_Error`.

### Why not inference

* Inference makes "forgot the handler" and "meant a topic"
  indistinguishable — exactly the bug-masking failure decision 4 exists to
  prevent.
* Inference couples mode semantics to handler registration, which lives in
  the execution engine, not the command record; the declared mode is
  available on the `Command` value itself and is checked without engine
  access (help builder, completion engine, renderer all benefit).
* A declared mode is compiler-checkable (preconditions on handler
  attachment) and SPARK-provable; inference is a runtime policy.

### Scoping the diagnostic to execution leaves

The sibling failure mode — a bare group invocation (`app remote`) —
previously resolved through the same `Exec_No_Handler` branch and showed
help with `Exit_Success`. Flipping *every* handler-less command to an
error would break that idiom and existing applications. The diagnostic
therefore fires only when dispatch genuinely reaches an executable-looking
leaf with nothing to run. A group node without a handler keeps its
byte-identical legacy behaviour. This scoping is a dispatch-path property,
not intent inference: `Mode_Topic` remains the **only** explicit way to
make a no-handler command valid for direct invocation.

### Positive Consequences

* Topics are impossible to produce by accident; every topic dispatch is
  deterministic raw-text emission with no Help IR re-entry (the main risk
  this feature set out to avoid).
* The forgotten-handler bug class gets an actionable message instead of a
  silent no-op.
* No existing behaviour changes: topics are opt-in, and non-opt-in
  applications keep byte-identical output (group fallback preserved).

### Negative Consequences

* Applications that *wanted* implicit help-only leaves (Cobra style) must
  write `Make_Topic` instead of leaving the handler out.
* The bypass deliberately skips all hooks, including `On_Finalize` —
  diverging from the normal execution path's "fires on all paths"
  contract (FUNC-HOOK-006). This is intentional, not an oversight: a topic
  is not an execution.
* `Make_Topic`'s extra parameter makes the factory shape slightly wider
  than the other factories; positional parity is preserved by keeping
  `Description` second.
* The execution-leaf scoping means a command registered with subcommands
  never triggers the forgotten-handler diagnostic even when invoked with
  arguments that resolve no further — acceptable, since that resolution
  already errors as an unknown command.

## Links

* Implements: REQ-TOPIC-001..009 (lineage: `docs/requirements/02-functional/cli/help-topics.sdoc`;
  live: `requirements/llr/llr_13_help_topics.yaml`)
* Technical design: `docs/tech-specs/help-topics.md`
* Follows the structural pattern of: ADR-0011 (polymorphic argument
  hierarchy — declared, compiler-checked command metadata)
* Related to: ADR-0013 (root command entry point), ADR-0015 (ban on
  name/index lookups — the bypass uses the resolved command value, not
  name lookups)
* Roadmap: HELP-TOPICS (tier T3)
