# Review of `workflow/private-packages-study/codex.md`

Reviewer: Claude (Opus 5.5), independent, read-only. Base: worktree `private-packages-study`, branch
`docs/private-packages-study` @ 0be2e704. `claude.md` was not read.

## Verdict: **DO NOT SHIP**

Two P1 findings, both fixable in the text without new builds:
1. The study misses the qualified-export answer that the repo already uses.
2. It rests its headline on the non-replayed installed-client results D10–D13 and labels them VERIFIED.

Most other factual claims check out. The rest of the findings (P2/P3) are about evidence quality and cost.

## Findings

### F1 — P1 — Qualified exports: the study misses an Ada equivalent that is already in production — REFUTED (claim by omission)

- **Claim.** §3 "Neither tested mechanism names a recipient project". The common → CLI case is only hedged, ASSUMED:
  "ancestry may already admit it".
- **Evidence.**
  - A private child of the shared root `Aclida` is visible to the bodies (and private parts) of every `Aclida.*`
    unit, whatever crate the unit lives in. It is invisible to an application root (RM 10.1.2(8/2)). GNAT enforces
    this across crates and does not check projects (spike-report Notes §1; A1, C1 via alr).
  - The repo already relies on this at scale:
    - 35 of common's 54 specs are `private package Aclida.*` (inventory:37).
    - `Aclida.UTF_8_Storage` is private, yet it is withed by 100 `libs/cli/src` files (`grep -rl`) and by 65
      other-crate edges (inventory:92).
    - The gate `probe-framework-only` checks the same rule for `Aclida.CLI.Recording` and `Translator_Failure`
      ("cannot be named by a unit outside Aclida.CLI (a hook, an application, a test)",
      `libs/cli/tests/scripts/check_framework_only.sh:13-15`; `tools/gate_steps.txt:24`, in the `closing` preset,
      line 44).
  - So `exports p to m` does have an Ada analogue, with the recipient `m` being a name subtree rather than a named
    module ("family = `Aclida.*`").
    - Its limit is C3/R2: a user can declare an `Aclida.X` child and get in.
    - Under a stand-alone library (SAL), the family member still needs the unit listed in `Library_Interface`
      (D7, R2 `standard`).
    - The closest combination to JPMS is therefore "SAL interface lists the unit + the unit is a private child of
      `Aclida`". Only `Aclida.*` units can then name it: family crates, plus deliberate bypassers.
  - docgen sits outside that family only because its root is `Aclida_Docgen` (`libs/docgen/aclida_docgen.gpr:4`).
    Renaming it to `Aclida.Docgen.*` is a real option for the `Diagnostics.Rendering` edge
    (`aclida_docgen-options.adb:47,612,618`). The study does not consider it.
- **Fix.**
  - State this mapping explicitly in §3, as VERIFIED from the code above, and add a row to the table.
  - Add "docgen under `Aclida.*` + family-private rendering helper" as an option in Q2.
  - State the bypass (C3) as the limit.

### F2 — P1 — The headline relies on non-replayed, non-compliant evidence; Alire's source-based consumption is not weighed — CONFIRMED (over-claim)

- **Claim.** Executive answer: "VERIFIED. The most consequential experiment is the installed client …" [S D7–D13]. §3
  says D9 "could conceal an unusable installation". Sub-lot 2b: "clean-prefix installed consumer … Reject a pilot that
  succeeds only in the checkout". Q4 middle option: "usable installed and source consumers for every claimed
  distribution".
- **Evidence.**
  - D10–D13 are "via gprbuild direct (not replayed)" (spike-report table rows D10–D13; Compliance note).
  - R3 via `alr build`, source consumption with a path pin: a client of `Api2` (`private with Pp_Lib.Hidden`, Hidden
    not in the interface) builds, links and runs, with only the D9 warning.
  - `alr install --prefix` installed nothing, so D11 "cannot be demonstrated via alr" (spike-report § R3).
  - G1 (the SPARK result used in §4) is "gnatprove direct (not replayed)".
  - Aclida's stated distribution is Alire crates (AGENTS.md § Overview: "multi-crate Alire workspace").
  - D7 and the R2 `standard` run are replayed via alr, so they really are VERIFIED. D11/D13 are not.
- **Fix.**
  - Relabel D10–D13 and G1 as "observed outside the alr rule, not replayed".
  - Make the "most consequential" experiment D7/R1/R2/R3.
  - Keep the installed-prefix case conditional: it only matters if a gprinstall or distro package is a claimed
    distribution.
  - Add the one signal alr does give: fail a gate on the D9 warning "is not in the interface set" (grep, or
    warnings-as-errors in the library build). That catches the D11 cause without any installation.
  - Reword Q4 to name the distributions that are actually planned.

### F3 — P2 — The proposed X5 extensions duplicate gates that already exist — CONFIRMED

- **Claim.** During 2b, "Extend X5 with a normal Alire consumer, a forbidden import, and a clean-prefix installed
  consumer" (2–3 d).
- **Evidence.**
  - `gmake check-client` already builds "a fresh `alr init` client against aclida_cli" (`Makefile:291-292`, closing
    preset).
  - `probe-framework-only` already holds negative compile probes with exact markers
    (`check_framework_only.sh:5-15,35-40`).
  - Both are in `tools/gate_steps.txt:22,24,44`. The study does not mention either.
- **Fix.** Reuse both: add SAL-mode probes and a `private with` closure probe to them. Lower the sub-lot estimate to
  match.

### F4 — P2 — Test churn is not counted; the 3–5 d "apply private children" figure is not derived — CONFIRMED

- **Evidence.**
  - Parsing inventory Appendix A: 181 of the 233 test edges to non-U units come from root-level test units
    (`Aclida_*_Tests`, `Test_*`, not children of `Aclida`, e.g. `libs/cli/tests/src/aclida_value_vectors_tests.ads`).
  - Those 181 edges go to 67 units that are not yet private. Making any of those units private makes its edges illegal
    (RM 10.1.2(8/2)), unless each test moves under `Aclida.*` or goes through a seam.
  - A cli SAL rejects all 233 edges (D7).
  - The study sums to 9–16 d (1–2 + 2–3 + 3–5 + 1–3 + 2–3 = 9–16, the arithmetic is correct). But no per-unit
    candidate list or edge count backs the 3–5 d.
- **Fix.**
  - Count the candidates: the non-private H/T units, 71 + 43 − 67 = 47 before review.
  - Count the root-level test edges per candidate.
  - Derive the sub-lot cost from those counts, or mark the figure ASSUMED with its drivers.

### F5 — P2 — The two-view test arrangement rests on unreplayed E1 and ignores the scenario-variable route — CONFIRMED

- **Evidence.**
  - E1 and E2 are "gprbuild direct (not replayed)".
  - E1 is a single project. In Aclida's test closure, other projects that import `aclida_cli` or `aclida_common`
    would have to import the extension as well (`extends all`); this is untested.
  - The spike library itself selects its mode with a scenario variable (`spikes/private-packages/pp_lib/pp_lib.gpr:7-30`,
    `PP_STANDALONE`), and R1/R2 switched it through alr. Applied to Aclida, a cli/common scenario (set by the test
    crate through Alire `[gpr-set-externals]`) would give a white-box view with no `extends`. The cost is that the
    tests build a differently configured library.
- **Fix.** Add the scenario-variable option to Q3 with its trade-off (tested objects ≠ shipped configuration). Make
  an alr-replayed multi-project `extends` case an acceptance item of the pilot.

### F6 — P2 — SAL side effects on Aclida's shape are not analysed — CONFIRMED (gap)

- **Evidence.** pp_lib is trivial (`pp_lib/src`: 5 units, no generics, no elaboration-order-sensitive state). Aclida
  ships public generics that clients instantiate:
  - `Types.Constrained.*`, and their `.Internal` generic children (inventory § 5).
  - Under a SAL, a client's instance compiles the generic body in the client. Every unit that body withs must then
    pass the interface check, so the "supported list ≠ GPR interface" gap can grow considerably.

  Nothing covers three further points:
  - SAL library elaboration (`Library_Auto_Init`, static vs relocatable).
  - gnatcov instrumentation of a SAL (buffer units).
  - GNATprove `--no-subprojects` on a SAL (ADR-0003:96).

  The `claude/g_lib` generic spike exists (`spikes/private-packages/claude/run.sh`), but spike-report.md does not
  record its result, so I could not verify it.
- **Fix.** Make these four items explicit acceptance criteria of the 2b pilot: generic instance from the client,
  elaboration, gnatcov stmt+mcdc run, per-crate proof.

### F7 — P2 — The questions for the human are not self-contained — CONFIRMED

- **Evidence.**
  - Q1 uses "closure-only entries", which is not defined.
  - Q2 says "its existing rendering package" without naming `Aclida.CLI.Diagnostics.Rendering` or the two
    `Emit_On_Stderr` calls.
  - Q3 and Q4 use "SAL", "2b" and "claimed distribution" without expansion.
  - No option carries a cost or consequence.
  - Q2 lacks the F1 option.
  - (Per the brief, the French version belongs to the synthesis, so English here is fine.)
- **Fix.** Rewrite each question to stand alone: name the units, spell out "stand-alone library (GPR
  `Library_Interface`)", "lot 2b = library split", and give each option's cost and effect.

### F8 — P3 — The effective privacy count is not quantified — CONFIRMED (qualitatively right, incomplete)

- **Evidence.**
  - Computing the private ancestors over `libs/*/src/*.ads` gives 67 explicit units + 5 inherited = **72**:
    - the three `Aclida.UTF_8.Vendored_SPARKlib.Unicode*` units;
    - `Aclida.UTF_8_Decoded.Properties` (parent `aclida-utf_8_decoded.ads:27`);
    - `Aclida.UTF_8_Walk.Lemmas`, which the study does not name (inventory:94, labelled X).
  - Three of common's four X units are in fact private (inventory:83,87,94), so common's real external exposure is 1
    X, not 4.
- **Fix.** Give the number 72 and correct common's exposure.

### F9 — P3 — Reference frameworks: cliffy's `internal/` is not cited — CONFIRMED

- **Evidence.**
  - `existing/frameworks/cliffy/internal/` exists. It is the only local reference with an `internal/` boundary.
  - The Cobra point is handled correctly: there is no `internal/` directory, and `site/content/active_help.md:15` is
    only a sample listing.
  - commander.js and oclif are not surveyed.
- **Fix.** Add cliffy, and either add commander.js/oclif in one line or say they were not checked.

### F10 — P3 — RM citations are too coarse — CONFIRMED

- **Fix.** Cite the specific paragraphs:
  - RM 10.1.2(8/2) for which units may name a private child;
  - RM 10.1.1(12) for private descendants (B7/B8);
  - RM 8.2 for the scope of a `private with` (B2/B4/B5).

## Claims checked and CONFIRMED (evidence)

- **Inventory counts.** Codex's §1 table matches inventory:297-311, including the 67 explicit `private package` units
  and the 216 specs (my recount: 216 / 67).
- **Test and consumer edges.**
  - 233 test edges to 97 units, 15 seams, 16 seam test files (inventory § 4.1, 4.4).
  - Examples: 50 units, 15 of them absent from the guide (§ 4.3).
  - docgen: 17 units, 16 of them U (§ 4.2).
- **docgen's production use** of `Aclida.CLI.Diagnostics.Rendering`: `aclida_docgen-options.adb:47` (with) and
  `:612,618` (`Emit_On_Stderr`). docgen is an executable (`aclida_docgen.gpr:15` `Main`).
- **P4 seam.**
  - `aclida-cli-parsing-lexer.ads:171` (`private`) and `:197`.
  - `aclida-cli-parsing-parser.ads:357,360`.
  - `tests/src/aclida-cli-parsing-lexer-test_seam.ads:19,27`.
  - C2/C3 via alr.
- **Root_Command.Internal.** Header at `aclida-cli-commands-root_command-internal.ads:8-13` (KI-037, Help.Builder).
- **GPR results.** D1–D7 and D9 behave as stated. D2, D7 and D9 are replayed; D3/D4/D6 come from alr original runs.
  The diagnostic text matches R1/R2.
- **SPARK spike file.** `pp_spark/src/pp_lib-api2.ads:1-10` is as described: the visible predicate is completed in
  the private part. G1's *numbers* are not replayed (see F2).
- **Proof and trace citations.**
  - `docs/proof/boundaries.md:93` (User_Code) and `:105-111` (B-VAL-2, output globals).
  - ADR-0003:40-45 and :96.
  - `Makefile:72,471,727`; `requirements/README.md:32,132`.
- **Schedule.**
  - STATUS.md:157-161 order: KI-051 K3–K8 → T3-13 → 2b → KI-045 → T3-6a2/T3-1/T3-12/T3-9/T3-4.
  - KI-051 PLAN:85-90 (K4…K8 table).
  - road-to-1.0.0:47-52,65-75.
  - SYNTHESIS:65-69 (X5, X9) and :135-147.
  - Codex's placement (ledger during K4–K8, decision during 2b, cut after 2b, parser/lexer after KI-045, before
    T3-6a2) is consistent with those plans.
- **Framework citations.**
  - clap `command.rs:1043-1048` (`#[doc(hidden)] write_help`) and `:1144` (`pub(crate) render_usage_`).
  - click `core.py:54,73`.
  - cobra `command.go:674`.
  - picocli `CommandLine.java:2216,3667`.
  - optparse `.cabal:94,99,110`.
- **"Supported API list separate from the GPR interface".** Sound, and backed by D8/D9/R3: the interface must carry
  the closure of units named in private parts. F6 strengthens it (generic bodies).
- **Proof work does not shrink.** "Public stability obligations can shrink while implementation proof obligations
  stay constant" is correct and consistent with ADR-0003 (Silver blanket).
- **No-Dependence.** `No_Dependence` is unsuitable as an export policy (H1/H2 via alr).
