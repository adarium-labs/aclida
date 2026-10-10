## Q1 [architecture] — Emission form of the v2 custom-renderer callback (tech spec §12 OQ1)
Three structurally different signatures were weighed; the tech spec is written for (b).
(a) `function (Document : Help_Document; Section : Section_Index) return String_Type` —
smallest diff from v1, but ambiguous about ANSI (a styled renderer must splice escapes via the
legacy `Aclida.Style.Render`, breaking wide backends) and it forces a SECOND signature change
when the default renderer migrates to spans (ADR-0019).
(b) `… return Aclida.Terminal.Terminal_Buffer` — styled and ANSI-free by construction, survives
the ADR-0019 migration unchanged, one `Plain (…)` for plain-text renderers; interim limitation:
`Render_Section` returns an unstyled buffer until the renderer migration lands.
(c) `procedure (Document; Section; Sink : aliased in out Aclida.Terminal.Terminal)` — zero
output copies, same shape as the injected-sink `Run`, but it is ADR-0019's rejected Option C:
the output stops being a value (`Generate_Help return String_Type` needs an internal Capture
sink whose colour resolution differs), no post-processing, capture-only tests, and a callback
cannot create a scratch sink (`Terminal (<>)`, `Open` has side effects).
Recommendation: (b).

A1: (b) — `Terminal_Buffer` return (human, 2026-10-10).

## Q2 [architecture] — Fate of `Aclida.CLI.Help.Layout` (tech spec §12 OQ2)
(a) split: `Help.Layout` stays public with its `String_Type` primitives (`Percent_Of`,
`Word_Wrap`, `Hanging_Wrap`, `Wrap_Lines`, `Pad_Right`); `Measure_Definition_Width` and
`Render_Definition_List` move to a new PRIVATE child `Aclida.CLI.Help.List_Layout` that only the
renderer body and the test seam can `with`. No new dependency.
(b) `Help.Layout` becomes a private child entirely — applications lose the in-crate wrapping
helpers unless `aclida_reflow` is added to `aclida_cli` (needs an ADR); every layout test goes
through a seam.
(c) keep the lists public and pass them by `access constant` — explicit by-reference, but an
application can still declare a 47 KB–1.9 MB `Definition_List` / `Group_List`, which is the
state A23 set out to make impossible.
Recommendation: (a).

A2: (a) — split: string primitives public, list primitives in the private child `Help.List_Layout` (human, 2026-10-10).

## Q3 [architecture] — Scope of the builder-temporaries finding (tech spec §5.10, §12 OQ3)
`Help.Builder` allocates every section / group list / definition list / registry copy with
`new` through local access types and never frees them (no `Unchecked_Deallocation` in the unit);
≈ 20 MB leaked per `--help` on `standard`, ≈ 50 MB on `vss` (static reading; `leaks` could not
be run from this session — one-line check in notes.md).
(a) fix inside v2 by constructing sections IN PLACE in the heap IR (`Section_Vectors.Reference`),
which removes the temporaries and the last internal by-value `Help_Section` passing at once;
(b) a separate small remediation line before v2 (explicit `Free` per temporary + live-counter
tests), later deleted by (a);
(c) record as KI-041 and fix post-release.
Recommendation: (a).

A3: (a) — fix inside v2: construct sections in place in the heap IR, no builder temporaries (human, 2026-10-10).

## Q4 [architecture] — A derived LLR for the 8 KiB bound (tech spec §12 OQ4)
Add one derived statement under `hlr_4_cli_help.2`, verification `test` (the positive compile
probe): "The framework shall not pass or return, through any public help extension contract,
an object larger than 8 KiB on any supported string backend; the help document shall be
reachable from an extension only through its owning handle." Gives the probe a `--@covers`
target and records the threshold as a requirement. Alternative: keep it a tech-spec/test
property only (nothing for the trace gate to tie the probe to).
Recommendation: yes, add it (the `llr` task would author it after the gate).

A4: yes — add the derived LLR under `hlr_4_cli_help.2`; ADR-0036 approved for implementation with A1-A4 (human design gate, 2026-10-10).

## Q5 [orchestrator] — LLR gate and the observable for llr_12_help.29
The llr task (`202847c`) added llr_12_help.21-.29 and amended .1, .3, .4-.7, .14-.16, .20 and
llr_17_env.19/.20. Approve? And how does a test observe llr_12_help.29 (no builder temporary
outlives the build): (a) a live-allocation counter in the builder, exposed only through the
test-project seam (Live_Help_Documents / Live_Merged_Lists pattern); (b) `leaks --atExit` in
validate (macOS only).

A5: statements approved (human LLR gate, 2026-10-10); llr_12_help.29 observable = (a) builder
live-allocation counter, exposed only through the test-project seam.

## Q6 [test-generation] — Trace wiring of the compile probes (blueprint P10) is infeasible
The tracer indexes every source of the probe project; `help_surface_negative_seam.adb` `with`s
the test-project-only `Help.Test_Seam`, so `TRACE_ONLY_TEST_CRATES := …/probe_help_surface`
aborts `gmake trace-check`; and probe mains are not `Test_*` routines, so their `--@covers`
would never become TEST nodes. The Makefile was not touched. llr_12_help.28 is mapped to the
AUnit test `Test_Layout_Public_Primitives_Only`; the seven negative compile probes
(`check_help_surface.sh`, run by `run-all-backends.sh` on every backend since A24) remain the
stronger evidence. Options: ratify; change .28 to `static_check`; waiver; split the probe into
its own indexable crate.

A6 (orchestrator ruling, 2026-10-10 — the human may override): RATIFY. llr_12_help.28 stays
`verification: test`, traced by `Test_Layout_Public_Primitives_Only`; its privacy half is
enforced mechanically by the negative compile probes in the five-backend gate (A24). Blueprint
P10 superseded; no Makefile change.
