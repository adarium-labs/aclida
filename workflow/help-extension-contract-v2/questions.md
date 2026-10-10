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

## Q7 [implementation] — Frozen tests cannot run / contradict LLRs (implementation gate RED)

The implementation bodies are written and the library builds on the default and
release profiles, but `gmake test` cannot pass because the frozen test suite
(commit `8c78936`, unchanged by implementation) has runtime defects that its
`-gnatc`-only oracle could not catch:

1. `libs/cli/tests/src/aclida_help_facade_tests.adb:74` and `:84` —
   `Last_Sub_Id : Cmd.Command_Id := 0;` / `Nested_Sub_Id : Cmd.Command_Id := 0;`.
   `Cmd.Command_Id` is `range 1 .. Max_Commands` (`aclida-cli-command.ads:113`),
   so the package body fails elaboration with `CONSTRAINT_ERROR … range check
   failed`. `gmake test` aborts before any test runs.
2. `libs/cli/tests/src/aclida_help_stack_probe_tests.adb:87` —
   `Sub_Id : Cmd.Command_Id := 0;`, same defect.
3. `aclida_help_facade_tests.adb:284` — the fixture calls
   `Root.Add_Exit_Code (R, 3, …)`; `3` is a reserved framework exit code, so the
   caller-proved `Pre` at `aclida-cli-commands-root_command.ads:1365` fails at
   run time (`Ada.Assertions.Assertion_Error`), failing every test that builds
   `Make_Facade_Root` (28 of them).
4. `aclida_help_facade_tests.adb:556` (`Test_Free_Text_Queries`) asserts
   `not Help.Is_Wrapped_On_Render (Doc, Epil)`, but llr_12_help.15 says the
   epilogue *is* wrapped and the existing
   `aclida_help_layout_tests.adb:478 Test_Epilogue_Wrapped_Line_By_Line`
   requires wrapping. The two tests contradict; the implementation follows the
   LLR.
5. `Test_Overflow_Group_Exposed` second half adds `Max_Entries_Per_Section + 1`
   (= 129) options to one category to overflow its entry list, but
   `Root.Add_Option`'s `Pre => Has_Declaration_Capacity` bounds a root to
   `MAX_DECLARATIONS = 64`; the 65th call raises `Assertion_Error` before the
   group can overflow. The test is infeasible with the current configuration.

Measured with temporary local initialiser/exit-code patches (reverted, not
committed): 2052/2054 tests pass; the two residuals are exactly items 4 and 5.

**Ask:** fix the frozen tests (legal `Command_Id` default, non-reserved exit
code, epilogue expectation, entry-overflow fixture) in a follow-up
test-generation pass, then re-run the implementation oracle. No implementation
change can satisfy items 1–3 and 5, and item 4 is an LLR conflict.

## Q8 [implementation] — llr_12_help.27 is violated on `vss` at the maximum configuration (frozen probe)

`libs/cli/tests/scripts/check_help_surface.sh vss` renders now (the builder
works on vss) but the positive probe fails its own 8 KiB assertion:

```
rendered_bytes=  91
Help_Document=  8
Definition_Entry=  944
Annotation=  96
Annotation_List=  776
Annotation_List_32=  3080
Example_Entry=  160
Example_Vector=  2568
Example_Vector_64=  10248
FAIL size Example_Vector_64
Terminal_Buffer=  112
Definition_Entry_Worst=  3248
```

`Example_Vector (64)'Size/8 = 10,248 > 8,192`.  Two `String_Type` in
`Example_Entry` cost 160 bytes on `vss`; 64 of them plus vector overhead exceed
the bound the A4 derived statement (llr_12_help.27) and the blueprint §4.1
impose.  `standard`/`wide_string`/`wide_wide_string` report 368-byte
`Definition_Entry` and pass; `uxstring` reports 464 and passes.  The shipped
build uses `Max_Examples = 16` (2,568 B on vss), so the shipped contract is
under the bound — only the probe's maximum-configuration measurement fails.

**Ask:** either (a) narrow llr_12_help.27 / the probe to the shipped
configuration, (b) reduce `Max_Examples_last` on vss, or (c) exclude the
example vector from the 8 KiB claim.  The frozen types/config cannot be changed
by the implementation task, so the vss size gate cannot be made green here.

A7 (orchestrator ruling, 2026-10-10 — the human may override): items 1-5 are test-generation
defects, not implementation or LLR issues. Fix them in a test-generation follow-up (TG2):
legal `Command_Id` initial values (no `:= 0` on `Cmd.Command_Id`), a non-reserved exit code
in the facade fixture, the epilogue expectation aligned on llr_12_help.15 (wrapped), and the
entry-overflow half of `Test_Overflow_Group_Exposed` driven through the builder routing
fixture (`Help.Builder.Test_Seam.Route_Entry`) instead of 129 root options. Lesson for the
workflow: the test-generation oracle (`-gnatc` only) cannot catch elaboration-time defects.

A8 (human, 2026-10-10): option (c) — `Root_Command.Get_Examples` (by-value `Example_Vector`)
is replaced by `Root_Command.Example_Count (Root, Id) return Natural` and
`Root_Command.Example_At (Root, Id, Position) return Example_Entry`; `Example_Vector` /
`Example_Vectors` / `Help.Example_Count (Example_Vector)` leave the public surface. LLRs
amended inline by the orchestrator: llr_12_help.18 (examples read back one at a time) and
llr_12_help.27 (`Example_Vector` removed from the nameable list, stated as not nameable);
`gmake validate-reqs` 0 errors.

## Q9 [orchestrator] — validate: two red steps (`.pot` stale, `gmake report`)
`regen_pot.sh --check` was red (only `#:` references moved by the prove / format commits; no
msgid change) → regenerated by the orchestrator (`dcc9985`), `--check` up to date.
`gmake report` exits 2: gnatcov's instrumented build of `aclida-cli-execution` fails with a
SPARK early-call-region error (`aclida-cli-execution.ads:128`, `Handler_Count` called during
the elaboration of `Execution` via `Create_Engine`). Red already at `2d0fe04` (= `b1a3e88`
sources); the unit was last changed by W2-RA `9627924` and W2-RI `5038ce5` / `f521992`; this
feature only reformatted it (`e2ce275`). `gmake report` was not part of the W2 integration gate.

A9 (orchestrator ruling, 2026-10-10 — the human may override): validate is accepted for this
feature with the `gmake report` exception, which is NOT owned by the feature; it is carried as
Track 2 item W2-COV (fix the elaboration-order issue so the gnatcov build of `libs/cli`
compiles; add `gmake report` to the integration gate) to be done on `track2/w2-integration`
after this feature merges, before W3.

## Q10 [orchestrator] — merge decision after review SHIPS (2 P2)
A10 (human, 2026-10-10): fix both P2 first (F1 tech-spec text, F2 stronger Render_Section
default-format test), re-run gmake test + run-all-backends, quick Terra check, then merge
--no-ff into track2/w2-integration with the full gate; then W2-COV.
Done: `3319ef2` (F1 spec §4.1 / §9.4 aligned on A8; F2 test asserts the default Options slice
and its absence from a long-flag-only configured root — green, no library change); orchestrator
re-run: gmake test 0 failures, trace-check 0 errors.
