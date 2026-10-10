# help-extension-contract-v2 — notes

Feature slug: `help-extension-contract-v2`. Branch `track2/help-contract-v2`, created from
`track2/w2-integration` at `b1a3e88` (Track 2 W2 closed, full gate green). Human-scheduled
design episode (Track 2 decision A23, `git show
track2/w2-review:workflow/track2-review-campaign/questions.md`): runs BEFORE Track 2 W3 so that
W3's test audit targets the final API shape. Output: a tech-spec amendment + an ADR (status
Proposed). HUMAN GATE on the ADR before any implementation.

## Problem

The help custom-renderer extension contract passes large objects by value:
`Aclida.CLI.Help.Renderer_Func` takes `Section : Help_Section` and `Help.Layout` takes
`Definition_List` values. Measured sizes (public-API probe, W2-RL3 re-review):
`Help_Section` / `Group_List` 754,624 B (standard, wide_string, wide_wide_string), 951,776 B
(uxstring), 1,936,448 B (vss); `Definition_List` 47,112 B (standard) … 120,840 B (vss).
By-reference passing of these by-copy types is GNAT behavior, not an Ada guarantee. Recorded as
KI-040 in `docs/known-issues.md`. The project is AoRTE by design (no run-time error by
construction; callers prove contracts) — a stack-sized object in a public extension contract is
the last open instance after Track 2 W2 removed every other one.

Current state after W2 (read the code, not only this note): `Help_Document` is a small
`limited private` owning handle (`Is_Built`, `Free`; Builder allocates; Renderer has
`Pre => Is_Built`); the IR record and `Section_Vector` are in the private part of
`Aclida.CLI.Help`; test seams are child units compiled from `libs/cli/tests/src`;
`Root_Command.Generate_Help_Core` heap-allocates and releases on every path; compile probes
`libs/cli/tests/scripts/check_help_surface.sh` run in `run-all-backends.sh`; 8 MiB stack probes
(`aclida_help_stack_probe_tests.adb`). History: `workflow/track2-review-campaign/W2-RL-report.md`
(W2-RL … RL4) and `W2-RC-report.md` (overflow policy, `Is_Overflow`).

## Direction chosen by the human (to design, not to re-litigate)

Option B — pull facade à la picocli: the custom-renderer callback receives the
`Help_Document` handle + a `Section_Kind` (or section identity) and PULLS content through
SPARK traversal-function accessors (counts, indexed / cursor reads, small records); no copy
ever exceeds ~8 KB. Optionally composed with streaming emission into an
`aliased in out Aclida.Terminal.Terminal` sink (the pattern of the injected-sink `Run` overload,
FUNC-CMD-022; `Terminal_Buffer` is already the styled-ready path) instead of returning a
`String_Type`. Pre-release: breaking the extension contract is free (migration note in
`docs/features.md`).

Evidence base (human cross-framework survey, to be confirmed / cited in the tech spec's survey
section from `/Users/heziode/workspaces/Ada/aclida-next/existing/frameworks/` — read-only, NOT
in this worktree): none of clap, cobra, click, picocli, optparse-applicative passes a full
section by value to an extension; the two converging patterns are facade-over-live-model
(picocli `Help` / `IHelpSectionRenderer` receiving the `Help` object) and incremental emission
(click `HelpFormatter.write_*`, clap `StyledStr` builder, cobra templates).

Root causes to address or explicitly bound (for the record): inline bounded formal vectors
nested in value records (32768 `Annotations` inline-encoded); discriminated records paying the
heaviest variant; the backend ×16 factor (vss) multiplying through nesting; by-value contracts;
shipped test seams (fixed in W2-RL3).

## Design questions the tech spec must settle (beyond the task's six decisions)

- The accessor surface: which queries (section kind / title / description, group count, group
  title, entry count, entry columns, annotations, free text, examples, …), each returning at
  most ~8 KB, proof-friendly (SPARK `Pre` on indices / `Is_Built`, `Post` where useful).
- Handle lifetime inside a callback: the callback must not be able to free / rebuild the
  document it is reading (limited handle passed `in`? a separate read-only view type?).
- Emission: `String_Type` return vs streaming into a `Terminal` sink; styled output, width,
  capability gating (ADR-0019), interaction with `Help.Layout` (whose by-value
  `Definition_List` API is also in KI-040 scope: public or internal after v2?).
- The fate of `Help_Section` as a public type (removed from the public surface? kept as a small
  descriptor?), and of `Group_List` / `Definition_List`.
- Migration of the `help_demo` example's custom renderer
  (`libs/cli/examples/help_demo/src/help_demo_scenarios.adb`, `Ascii_Box_Description_Renderer`)
  and of the tests.
- Stack-probe strategy for nested callbacks (8 MiB, every backend) and the compile-probe update
  (`check_help_surface.sh`).
- Whether any IR size reduction (heap-backed or smaller inline capacities) is also needed, or
  whether the facade makes the internal sizes irrelevant to applications.

LLRs to read: `requirements/llr/llr_12_help.yaml` (help pipeline, custom sections), and any LLR
whose `implemented_by` names `Aclida.CLI.Help*`. ADRs to read: help-related (grep `docs/adr`
for Help / renderer / section), ADR-0019 (terminal output), ADR-0013 (Run / injected sinks).
Tech specs: `docs/tech-specs/help-pipeline-redesign.md` (the spec to amend),
`help-styles-defaults.md`, `help-topics.md`.

tech_spec_path: docs/tech-specs/help-pipeline-redesign.md (amendment; or a new
docs/tech-specs/help-extension-contract-v2.md that the amendment points to — architect's choice)
