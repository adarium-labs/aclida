# help-extension-contract-v2 — notes

Feature slug: `help-extension-contract-v2`. Branch `track2/help-contract-v2`, created from
`track2/w2-integration` at `b1a3e88` (Track 2 W2 closed, full gate green). Human-scheduled
design episode (Track 2 decision A23, `git show
track2/w2-review:workflow/track2-review-campaign/questions.md`): runs BEFORE Track 2 W3 so that
W3's test audit targets the final API shape. Output: a tech-spec amendment + an ADR (status
Proposed). HUMAN GATE on the ADR before any implementation.

tech_spec_path: docs/tech-specs/help-extension-contract-v2.md

## Architecture task — done 2026-10-10 (awaiting the human gate)

Outputs (all documentation, no Ada written):

* `docs/tech-specs/help-extension-contract-v2.md` — the design (six decisions in §0, survey
  with file citations in §3, accessor surface with SPARK contracts in §5, seams / probes / test
  migration in §9, `help_demo` and docs migration in §10, open questions OQ1–OQ4 in §12).
* `docs/adr/0036-help-extension-pull-facade.md` — status proposed; indexed in
  `docs/adr/README.md`; reciprocal links added to ADR-0019 (`Extended by`) and ADR-0013
  (`Amended by`).
* `docs/tech-specs/help-pipeline-redesign.md` — amendment note (2026-10-10) pointing here.
* `docs/architecture/03-building-blocks.md` — Help block: v2 units in the tree and a
  "Planned (ADR-0036, proposed)" surface block.
* `docs/known-issues.md` — KI-040 status + design paragraph.
* `workflow/help-extension-contract-v2/questions.md` — the structural open questions
  (OQ1 emission, OQ2 Layout, OQ3 builder-temporaries scope, OQ4 8 KiB LLR) for the gate.

Oracle: `test -f docs/tech-specs/help-extension-contract-v2.md && gmake build` — build exit 0
on this tree (no Ada changed).

## Hand-over to the next tasks (once the gate approves)

* **Chain suggestion:** `llr` (decision notes on `llr_12_help.1` / `.3`, plus the OQ4 derived
  statement if accepted) → `plan` → `ads` → `test-generation` → `example` (`help_demo`) →
  `implementation` → `validate` → `review`. The `prove` task is optional: `libs/cli` is red
  (KI-039); the acceptance is "no new unproved check on the new units".
* **String handling changes:** yes — new `String_Type` accessors and a `Terminal_Buffer`
  return; the implementation gate must run `run-all-backends.sh` on all five backends (the
  compile probe size gate is per backend).
* **Files the `ads` task touches:** `libs/cli/src/aclida-cli-help.ads` (facade, `Renderer_Func`
  v2, IR to the private part), new `libs/cli/src/aclida-cli-help-list_layout.ads` (private
  child), `libs/cli/src/aclida-cli-help-layout.ads` (two primitives removed),
  `libs/cli/src/aclida-cli-help-renderer.ads` (`Render_Section`), `libs/cli/src/
  aclida-cli-commands-root_command.ads` (doc comment of `Set_Section_Renderer` only), and the
  two test-project seams `libs/cli/tests/src/aclida-cli-help-test_seam.ads` /
  `aclida-cli-help-builder-test_seam.ads` (fixtures, tech spec §9.1).
* **Test migration map:** tech spec §9.2 (file + line ranges in the current tree).
* **Probes:** tech spec §9.3 (nested-callback 8 MiB probe) and §9.4 (size gate + five new
  negative probes; `check_help_surface.sh` `run_negative` to accept a marker list).
* **Example:** `libs/cli/examples/help_demo/src/help_demo_scenarios.adb:201-262`, sketch in
  tech spec §10.1; no e2e golden covers `help_demo`.
* **Docs at implementation:** `docs/features.md` row 123 + migration note (outline in tech spec
  §10.2); KI-040 → fixed; arc42 "Planned" block → current; ADR-0036 → accepted.

## Findings for the record

* **Builder temporaries are never released** (static reading): `libs/cli/src/
  aclida-cli-help-builder.adb` allocates every section, group list, definition list, registry
  copy and command copy with `new` through local access types (`:690-706`, `:720-735`,
  `:838-890`, `:1614-1617`, `:1626-1637`, …), copies the designated object out, and
  instantiates no `Ada.Unchecked_Deallocation`. Roughly 2 × 754 KB per section per `--help`
  on `standard` (≈ 50 MB per render on `vss`). Not measured in this session (the session's
  shell blocks `leaks` and `time`); the one-line check is
  `leaks --atExit -- libs/cli/examples/help_demo/bin/help_demo` (binary built, seven renders).
  Routed to OQ3 (recommended: fix inside v2 by in-place construction, tech spec §5.10).
* **`aclida_reflow` is not a dependency of `aclida_cli`** (`libs/cli/alire.toml`); that is why
  `Help.Layout`'s `String_Type` primitives stay public (OQ2).
* **`Section_Custom` is never built** today (only the filler value of `Section_Order_Storage`),
  so every kind occurs at most once per document; the facade uses positions anyway (§4.2).
