# Assertion Policy for the Common Sources: No `-gnata` on a Project Whose Binary Ships `common/src`

* Status: accepted
* Deciders: the human maintainer (decision Q-B5-5, option 1, lot B5, 2026-12-12; see `workflow/utf8-b5/questions.md`)
* Date: 2026-12-12; amended 2026-12-31 (lot U7: local assertion policies, rule 4, Appendix A)
* Amends: ADR-0003 (run-time assertions of the common and style sources; the verification ladder is unchanged)
* Constrained by: ADR-0003 (AoRTE by proof, no `pragma Assume`), ADR-0045 (the predicate of `UTF_8_String` and the
  type invariant of `Stored_String`)

## Context and Problem Statement

`libs/common` has its own project, `libs/common/aclida_common.gpr`, which sets `-gnata` (line 33).
The `style` project also compiles the same sources: its `Source_Dirs` include `../common/src`
(`libs/style/aclida_style.gpr:14,16`). `reflow`, `cli` and their test suites receive the common units through
the `style` project. `style` no longer sets `-gnata` (commit d54c5175), and `-gnata` does not reach the objects
that `style` builds from common. So the common units linked into the `cli` binary run without assertions.

Turning `-gnata` on for `style` was measured on the VPS (lot B5, 2026-12-11 and 12):

* the `cli` suite goes from 8-10 s to 105-126 s, and one timing test turns red;
* the `reflow` suite goes from 76-79 s to more than 300 s.

A `pragma Assertion_Policy` placed in the body and in the spec of `Aclida.Style` (`Dynamic_Predicate`, then `Pre`/`Post`
set to `Ignore`) changed nothing: the suite still took about 105 s. The costly checks are generated in the units of
`common`, not in `Aclida.Style`.

The cause is the cost of the contracts on text. The `Dynamic_Predicate` of `UTF_8_String`
(`libs/common/src/aclida-utf_8.ads:114`) and the `Type_Invariant` of `Stored_String`
(`libs/common/src/aclida-utf_8_storage.ads:64-67`) rescan the whole text at each `Append`. Building a text
of n octets then costs O(n²) run-time checks.

A measured fact bears on the per-file route (B5 measurements, 2026-12-12): per-file switches without `-gnata` for
`aclida-utf_8.adb` failed at link, on the ghost symbol `Lemma_Concatenation`.

A second fact shapes the choice. A `-gnata` in a test project alone checks neither the `Pre` nor the `Post` of a
library unit: GNAT generates these checks in the body of the called unit, so the switch must be set on the project
that compiles that body.

## Decision Drivers

* The build and test times of `cli` and `reflow` must stay in the range of the baseline.
* No hidden run-time check of quadratic cost on text.
* AoRTE is established by proof, not by run-time checks (ADR-0003).
* One switch set per project. A project must not carry a switch that some of its units silently miss.
* Pre-release: no compatibility constraint on the build switches.

## Considered Options

The options are those of the human decision Q-B5-5 (`workflow/utf8-b5/questions.md`, 2026-12-12).

* **Option 1, chosen: return to the state of `main`.** Remove `-gnata` from the 4 style/reflow GPR files
  (`libs/style/aclida_style.gpr`, `libs/style/tests/aclida_style_tests.gpr`, `libs/reflow/aclida_reflow.gpr`,
  `libs/reflow/tests/aclida_reflow_tests.gpr`). The B5 contracts of `style` and `reflow` are no longer checked at run
  time. They remain verified by the tests that assert the exact lengths (`Bytes = Length`) and by proof at the SPARK On
  call sites. Write an ADR (amending ADR-0003) that records the effective policy (`common` without assertions in the
  binary, never `-gnata` on a project that compiles `common` for the delivered binaries) and opens a later lot for a
  measured assertion target.
  * Pro: low cost, reversible, restores the baseline test times, no new risk.
  * Con: the B5 contracts are not checked at run time.
* **Option 2, rejected: enable assertions only for `aclida-style.adb` and `aclida-reflow.adb`** (per-file switches in
  the GPR files).
  * Pro: the B5 contracts would be checked at run time in the two bodies.
  * Con: not measured; risk of a link failure on the ghost code of `common`; cost of one measurement plus a fix, which
    may fail.
* **Option 3, rejected: keep `-gnata` and make the checks of `common` linear** (`Append` without rescanning).
  * Pro: the checks stay enabled and their cost becomes linear.
  * Con: touches `common` and the verification policy; a separate lot, high cost.

## Decision Outcome

Chosen option: **Option 1**, because it is the only option that keeps the test times and does not add a
quadratic run-time cost, and because it states the gap openly instead of hiding it.

1. **No project whose binary embeds the objects of `libs/common/src` built for it sets `-gnata`.** This covers `style`,
   and `reflow` and `cli` through `style`. `libs/common/aclida_common.gpr` keeps its `-gnata` (line 33): it compiles
   `common/src` (`Source_Dirs`, lines 15-17), but that switch does not reach the objects that `style` embeds.
2. **The capacity contracts of `style` and `reflow` (lot B5) are discharged by proof**, at the SPARK On callers, and by
   **tests that compare exact lengths**. They are not discharged by run-time checks.
3. **`cli`, `common` (in its own project) and `aclida_terminal` keep their current switches.** `common` keeps
   `-gnata` in its own project. `aclida_terminal` does not compile `common`, and its `-gnata` was measured to have no
   effect on the test times.

4. **Local assertion policies are authorized by the entries of Appendix A.** A unit may carry a
   `pragma Assertion_Policy`, on one line or on several, that switches check kinds off (`Ignore`) or on (`Check`)
   for that unit. Such a pragma does not set `-gnata` and does not change rules 1 to 3. Rule 2 stays in force: a
   contract that a pragma switches off is discharged by proof and by tests, and not by run-time checks.

   a. **Appendix A is the authorization.** It lists every `pragma Assertion_Policy` of `libs`, `tools` and `engine`
      (69 pragmas in 68 files on 2026-12-31), the check kinds each one names, and for each kind the human decision that authorizes it (column "Authorized"; column "Open" is "none" on every row after A-U7-4). A pair (pragma, kind) is
      authorized only if it is in the column "Authorized" of its row. A pragma is identified by its file and its
      content; the line number of Appendix A is the line of the word `pragma` on 2026-12-31, and a line that moves
      needs no decision. Any pragma that is not in Appendix A, any kind that a listed pragma gains, and any unit that
      gains a pragma needs a new human decision, recorded in the questions file of the lot before it lands.

   b. **Authorized by a recorded human decision.**
      * `Ghost => Ignore`, and no other kind, in the rows marked A15 of Appendix A. Decision A15 (2026-12-06,
        `workflow/utf8-u3/questions.md`, line 797): "**oui**, `pragma Assertion_Policy (Ghost => Ignore)` limité aux
        unités concernées (précédent aclida-utf_8-case_mapping.ads:38), sans toucher Global_Configuration_Pragmas".
        The rows are the 17 pragmas that lot U3 added and are listed in `workflow/utf8-u3/ready-to-merge.md` § 2,
        plus the precedent that the decision names, `aclida-utf_8-case_mapping.ads:38`.
      * `Ghost`, `Post` and `Loop_Invariant` in the two pragmas of `Aclida.CLI.Value_Slices`
        (`libs/cli/src/aclida-cli-value_slices.ads` and `.adb`), and in no other unit. Decision A-U5b-10
        (2026-12-17, `workflow/utf8-u5b/questions.md`, line 518): "La politique d'assertions locale de `Value_Slices`
        est acceptée : `Ghost`, `Post` et `Loop_Invariant => Ignore` dans cette unité seulement."

   c. **Decision A-U7-4 (2026-12-31).** The human decided, for the entries that had no recorded decision, to keep
      them as they are in the tree (`workflow/utf8-u7/questions.md`, entry A-U7-4, answers Q-A1 to Q-A4). The rows of
      Appendix A give the kinds that A-U7-4 authorizes, in four groups:
      * `Ghost` in the rows where it was open: 40 pragmas, ghost models and lemmas of the WTF-8, UTF-16 walk, OS ingress
        and proof-lemma units, and of the child unit `Aclida.CLI.Value_Slices.Lemmas` (Q-A1, an extension of A15);
      * `Post`, `Assert`, `Loop_Invariant`, `Loop_Variant`, `Refined_Post` and `Type_Invariant`, wherever they were open:
        33 pragmas, kept as `Ignore` (Q-A2);
      * `Pre => Ignore` in the four pragmas of note N1 of Appendix A (Q-A3);
      * `Pre => Check` in the two test bodies of note N2 of Appendix A (Q-A4; the two pragmas are removed in a later lot).
      The parent arbitration of session 6 (`workflow/utf8-u3/notes.md`, lines 551-559) is not a human decision and is
      not relied on here.

   d. **Consequence.** A check that an authorized entry switches off is not evaluated in the shipped binary. It is
      discharged by proof (GNATprove on the unit, `gmake prove`) and by the tests of the unit that exercise the
      contract. `gmake prove-diff` compares a run with the recorded `tools/proof_baseline/<crate>.txt` and reports
      the findings that are new; it does not alone establish that a check is discharged. The entries that A-U7-4 authorizes are not, by that decision alone, reported as discharged.
   e. **Follow-ups in later lots.** (1) Q-A2: for each unit that sets `Post`, `Assert`,
      `Loop_Invariant`, `Loop_Variant`, `Refined_Post` or `Type_Invariant` to `Ignore`, a dedicated lot measures the cost
      and decides unit by unit. (2) Q-A3: an optional dedicated lot "reduce" may make the ordinary conjuncts of the four
      `Pre => Ignore` pragmas checked at run time (note N1). (3) Q-A4: a later lot removes the two `Pre => Check`
      pragmas of note N2 and reruns the test suite of `libs/cli`. Each such lot does its own impact analysis before it
      changes a pragma (rule 4 (a)).

### Positive Consequences

* The build and test times return to the baseline of the `cli` and `reflow` suites.
* No quadratic run-time check is added to the text operations.
* The policy is one rule, which a reviewer can check on a project file.

### Negative Consequences

* **The contracts of `common` and `style` are not checked at run time in the shipped binary.** A violated `Pre` or
  `Post` in these units is not reported at run time. This is a visible debt. It is not covered by `pragma Assume`,
  by `Annotate`, or by suppressed checks. It is covered only by proof and by tests, as ADR-0003 requires.
* The contracts on the text units that are not SPARK On (for example callers outside the proof) rely on tests alone.
* A later change to a `common` contract needs a proof or a test that reaches the new case. Review must check this.

* The checks that rule 4 switches off in the units of Appendix A are not evaluated in the shipped binary. They are
  discharged by proof and by tests, never by run-time checks. The entries of Appendix A are authorized by the decisions they name (rule 4 (b) and (c)); they are not discharged by this amendment.

### Follow-up

A later lot defines a **measured assertion target** for the common sources. Two candidates: a dedicated verification
build that enables the checks, or run-time checks of linear cost inside `common`. Its cost and its risks are measured
before it is accepted. Until that lot is accepted, this ADR is the reference for the policy.

## Pros and Cons of the Options

### Option 1, chosen: remove `-gnata` from the `style` and `reflow` project files

* Good, because the `cli` and `reflow` suites keep their baseline times.
* Good, because no quadratic check is added to the text operations.
* Good, because the policy is a one-line rule on the project files.
* Bad, because the contracts of `common` and `style` are not checked at run time in the shipped binary.

### Option 2, rejected: per-file assertions for `aclida-style.adb` and `aclida-reflow.adb`

* Good, because it would check the contracts of `style` and `reflow` at run time, without a switch on the whole project.
* Bad, because it was not measured.
* Bad, because its risk is a link failure on the ghost code of `common`. The inverse variant failed at link.

### Option 3, rejected: keep `-gnata` and make the `common` controls linear

* Good, because it would check the contracts at run time without a quadratic cost.
* Bad, because it touches `common` and the verification policy. It is a separate lot with a high cost.

## Links

* [ADR-0003](0003-spark-gold-target.md): the verification ladder (AoRTE by proof, no `pragma Assume`).
* [ADR-0045](0045-utf8-string-type.md): the predicate of `UTF_8_String` and the invariant of
  `Stored_String`, the cause of the measured cost.
* Decision record: `workflow/utf8-b5/questions.md` (Q-B5-5).

## Appendix A: local `pragma Assertion_Policy` sites (rule 4)

State of 2026-12-31: 69 pragmas in 68 files, all under `libs`. The pragma at the line given is `pragma
Assertion_Policy (...)`; "Kinds" are the check kinds it names; "Authorized" gives the decision per rule 4 (b) and (c);
"Open" lists the kinds with no recorded human decision (rule 4 (c)). Every kind in the column "Kinds" is `Ignore`,
except the two `Pre => Check` rows of the test bodies.

| Pragma | Kinds | Authorized | Open |
|---|---|---|---|
| `libs/cli/src/aclida-cli-value_slices-lemmas.adb:11` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/cli/src/aclida-cli-value_slices-lemmas.ads:31` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/cli/src/aclida-cli-value_slices.adb:13` | Ghost, Loop_Invariant | Ghost, Loop_Invariant (A-U5b-10) | none |
| `libs/cli/src/aclida-cli-value_slices.ads:41` | Ghost, Post | Ghost, Post (A-U5b-10) | none |
| `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352` | Pre | Pre (=> Check) — Authorized — A-U7-4 (2026-12-31, Q-A4) | none |
| `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:910` | Pre | Pre (=> Check) — Authorized — A-U7-4 (2026-12-31, Q-A4) | none |
| `libs/common/src/aclida-os_ingress_automaton.adb:11` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-os_ingress_automaton.ads:41` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-os_ingress_bounds.adb:63` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-os_ingress_bounds.ads:92` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-os_ingress_decoding.adb:14` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | Ghost (A15); Assert, Loop_Invariant, Loop_Variant, Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-os_ingress_decoding.ads:44` | Ghost, Post | Ghost (A15); Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-os_ingress_octets.adb:13` | Loop_Invariant | Loop_Invariant — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-os_ingress_octets.ads:28` | Post | Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-os_ingress_progress.adb:11` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-os_ingress_progress.ads:26` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-os_ingress_splitting.adb:21` | Assert, Ghost, Loop_Invariant, Loop_Variant, Refined_Post | Assert, Ghost, Loop_Invariant, Loop_Variant, Refined_Post — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-os_ingress_units.adb:11` | Loop_Invariant | Loop_Invariant — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-os_ingress_units.ads:26` | Post | Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-os_ingress_value.adb:11` | Ghost, Post, Type_Invariant | Ghost, Post, Type_Invariant — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-os_ingress_value.ads:42` | Ghost, Post, Type_Invariant | Ghost, Post, Type_Invariant — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-os_ingress_wire.adb:14` | Ghost, Post | Ghost, Post — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-os_ingress_wire.ads:29` | Ghost, Post | Ghost, Post — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-os_ingress_writer.adb:11` | Loop_Invariant | Loop_Invariant — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-utf_16_walk-model.adb:11` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_16_walk-model.ads:23` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_16_walk.adb:20` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1/Q-A3) | none |
| `libs/common/src/aclida-utf_16_walk.ads:33` | Ghost, Post | Ghost, Post — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-utf_16_walk_provenance.adb:14` | Ghost, Post | Ghost, Post — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-utf_16_walk_provenance.ads:26` | Ghost, Post | Ghost, Post — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-utf_8-case_mapping.adb:11` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | Assert, Ghost, Loop_Invariant, Loop_Variant, Post — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8-case_mapping.ads:38` | Ghost, Post | Ghost (A15); Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-utf_8-simple_case.adb:13` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | Assert, Ghost, Loop_Invariant, Loop_Variant, Post — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8-simple_case.ads:38` | Ghost, Post | Ghost, Post — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2) | none |
| `libs/common/src/aclida-utf_8-substitution.adb:19` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8-validation.adb:13` | Assert, Loop_Invariant, Loop_Variant | Assert, Loop_Invariant, Loop_Variant — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-utf_8_boundaries.adb:13` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_boundaries.ads:34` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded-properties.adb:14` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded-properties.ads:30` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded.adb:11` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded.ads:30` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoding.adb:17` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre | Ghost (A15); Assert, Loop_Invariant, Loop_Variant, Post, Pre — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A3) | none |
| `libs/common/src/aclida-utf_8_decoding.ads:32` | Ghost, Post | Ghost (A15); Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-utf_8_prefix_lemmas.adb:11` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8_prefix_lemmas.ads:27` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_steps.adb:13` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_steps.ads:34` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk-lemmas.adb:11` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk-lemmas.ads:24` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk.adb:11` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk.ads:34` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_width_lemmas.adb:11` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8_width_lemmas.ads:26` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_encode.adb:11` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_encode.ads:28` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre, Refined_Post | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre, Refined_Post — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1/Q-A3) | none |
| `libs/common/src/aclida-utf_8_wtf8_kernel.ads:32` | Ghost, Post, Pre | Ghost, Post, Pre — Authorized — A-U7-4 (2026-12-31, Q-A1/Q-A2/Q-A3) | none |
| `libs/common/src/aclida-utf_8_wtf8_model.adb:14` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_model.ads:32` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_predicate.adb:11` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_predicate.ads:28` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_steps.ads:30` | Post | Post — Authorized — A-U7-4 (2026-12-31, Q-A2) | none |
| `libs/common/src/aclida-utf_8_wtf8_unique.adb:16` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_unique.ads:28` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_valid.adb:13` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_valid.ads:29` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_validity.adb:15` | Assert, Ghost | Assert, Ghost — Authorized — A-U7-4 (2026-12-31, Q-A2/Q-A1) | none |
| `libs/common/src/aclida-utf_8_wtf8_validity.ads:33` | Ghost | Ghost — Authorized — A-U7-4 (2026-12-31, Q-A1) | none |

Totals before A-U7-4 (2026-12-31): 15 pragmas with no open kind (13 A15, 2 A-U5b-10); 5 with `Ghost` authorized (A15) and other kinds open; 49 with every kind open. A-U7-4 (2026-12-31) authorizes every open kind of those 54 pragmas, so no row has an open kind after it.

How to regenerate the list: a script reads every `.ads` and `.adb` under `libs`, `tools` and `engine` outside `obj`,
`alire`, `config` and `lib`, removes the comments, and matches `pragma Assertion_Policy ( ... ) ;` across lines.

**N1. `Pre => Ignore`.** Four pragmas carry it. Each entry below is one subprogram whose precondition is specified
in the unit of the pragma; together they are every `Pre` aspect of the four files on 2026-12-31. A conjunct is
*ordinary* when it names no ghost entity, and *ghost-model* when it names at least one entity declared `Ghost`; the
declaration of each ghost entity, and the pragma that sets its Ghost policy, are cited. Two language facts are used.
A ghost subprogram whose Ghost policy is `Ignore` is removed from the program with every call to it, so its
precondition is never evaluated, whatever the `Pre` policy. A call inside a `Post` or a `Refined_Post` is evaluated
only where the policy of that aspect is `Check`. An "executable caller" is a call from ordinary code. The bodies of all
the callers listed carry `with SPARK_Mode`, so each precondition is a proof obligation at each of its calls.

Pragma `libs/common/src/aclida-utf_8_wtf8_kernel.ads:32` (`Ghost`, `Pre`, `Post`):

* K1. `To_UTF_16` (`aclida-utf_8_wtf8_kernel.ads:35-38`), not ghost. One conjunct, ordinary:
  `Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw)` (`aclida-utf_8-wtf_8.ads:33-49`, an expression function without `Ghost`, in a
  unit with no `Assertion_Policy`; it calls `Is_Covered` and `Octet_At`, `aclida-utf_8.ads:103` and `:45`, neither
  `Ghost`). Executable caller: `aclida-utf_8-wtf_8.adb:25`, the body of the public `To_UTF_16`, whose own `Pre` is
  the same (`aclida-utf_8-wtf_8.ads:54`). Assertion caller: the `Refined_Post` of the public `To_UTF_16`
  (`aclida-utf_8-wtf_8.adb:22`; that file has no local pragma). Calls never evaluated: `aclida-utf_8_wtf8_kernel.adb:220`
  (a ghost constant), `:236`, `:238`, `:245` and `:247` (bodies of ghost lemmas), and the `Post` aspects of
  `aclida-utf_8_wtf8_kernel.ads:53`, `:63` and `:75-78` (ignored by this pragma).
* K2. `From_UTF_16` (`aclida-utf_8_wtf8_kernel.ads:45-48`), not ghost. One conjunct, ordinary:
  `Units'Length <= Aclida.UTF_8_WTF8_Encode.MAX_UNITS` (a constant, `aclida-utf_8_wtf8_encode.ads:31`,
  `Natural'Last / 3`). Executable callers: `aclida-utf_8-wtf_8.adb:29`, the body of the public `From_UTF_16`, whose
  `Pre` `Units'Length <= Natural'Last / 3` (`aclida-utf_8-wtf_8.ads:61`) is the same bound; and
  `aclida-os_ingress_wire.adb:18` and `:29`, which call the kernel directly. Calls never evaluated:
  `aclida-utf_16_walk_provenance.adb:17`, in the body of the ghost procedure `Lemma_Raw_Length`
  (`aclida-utf_16_walk_provenance.ads:30-32`, Ghost policy `Ignore` at `:26`), and its `Post` (`:35`);
  `aclida-utf_8_wtf8_kernel.adb:237` and `:246` (bodies of ghost lemmas); the `Post` aspects of
  `aclida-utf_8_wtf8_kernel.ads:63` and `:78`.
* K3. `Lemma_Round_Trip` (`aclida-utf_8_wtf8_kernel.ads:57-61`), ghost procedure. Two conjuncts, both ordinary:
  `Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw)`; `Raw'Length <= Aclida.UTF_8_WTF8_Encode.MAX_UNITS`. No caller under `libs`
  (the only other occurrence of the name is its body, `aclida-utf_8_wtf8_kernel.adb:235`). Its Ghost policy is
  `Ignore` (this pragma).
* K4. `Lemma_To_UTF_16_Contract` (`aclida-utf_8_wtf8_kernel.ads:68-72`), ghost procedure. Two conjuncts, both
  ordinary: `Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw)`; `Units'Length <= Aclida.UTF_8_WTF8_Encode.MAX_UNITS`. No caller under
  `libs` (body: `aclida-utf_8_wtf8_kernel.adb:244`). Ghost policy `Ignore` (this pragma).
* K5. `Lemma_Pair_Is_Not_WTF_8` (`aclida-utf_8_wtf8_kernel.ads:82-94`), ghost procedure. Eight conjuncts, all
  ordinary: `Raw'Length >= 6`; `Offset <= Raw'Length - 6`; and six octet tests, quoted verbatim from the precondition (`aclida-utf_8_wtf8_kernel.ads:89-94`; `Aclida.UTF_8.Octet_At` as in `aclida-utf_8.ads:45`, not `Ghost`): `Aclida.UTF_8.Octet_At (Raw, Offset) = 16#ED#`; `Aclida.UTF_8.Octet_At (Raw, Offset + 1) in 16#A0# .. 16#AF#`; `Aclida.UTF_8.Octet_At (Raw, Offset + 2) in 16#80# .. 16#BF#`; `Aclida.UTF_8.Octet_At (Raw, Offset + 3) = 16#ED#`; `Aclida.UTF_8.Octet_At (Raw, Offset + 4) in 16#B0# .. 16#BF#`; `Aclida.UTF_8.Octet_At (Raw, Offset + 5) in 16#80# .. 16#BF#`. No caller under `libs` (body: `aclida-utf_8_wtf8_kernel.adb:252`). Ghost policy
  `Ignore` (this pragma).

Pragma `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19`:

* K6. `Append_Step` (`aclida-utf_8_wtf8_kernel.adb:42-50`), not ghost. Five conjuncts. Ordinary: `Offset < Raw'Length`;
  `Result'First = 1`. Ghost-model: `Result'Length = Count_From (Raw, 0)`; `Is_Aligned (Raw, Offset, Done)`;
  `Written_Match (Raw, Result, Done)` (`Count_From`, `Is_Aligned`, `Written_Match`: `aclida-utf_8_wtf8_model.ads:54-56`,
  `:114-115`, `:139-140`, each `Ghost`; Ghost policy `Ignore` at `aclida-utf_8_wtf8_model.ads:32`). Executable caller:
  the loop of `To_UTF_16`, `aclida-utf_8_wtf8_kernel.adb:112` (its only call).
* K7. `Append_Unit` (`aclida-utf_8_wtf8_kernel.adb:131-143`), not ghost. Nine conjuncts. Ordinary:
  `Units'Length <= MAX_UNITS` (`aclida-utf_8_wtf8_encode.ads:31`); `Index < Units'Length`; `Result'First = 1`;
  `Written <= Result'Length`. Ghost-model: `Octets_From (Units, Index) = Result'Length - Written`
  (`aclida-utf_8_wtf8_encode.ads:64-66`, `Ghost`; Ghost policy `Ignore` at `aclida-utf_8_wtf8_encode.ads:28`);
  `Prefix_Valid (Result, Written)` and `Prefix_Decodes (Result, Written, Units, Index)`
  (`aclida-utf_8_wtf8_model.ads:187-188` and `:192-193`, `Ghost`; policy at `aclida-utf_8_wtf8_model.ads:32`);
  `Is_WTF_8_Prefix (Result, Written)` (`aclida-utf_8_wtf8_validity.ads:36-37`, `Ghost`; Ghost policy `Ignore` at
  `aclida-utf_8_wtf8_validity.ads:33`); and the implication
  `(if Ends_With_High (Result, Written) then Unit_At (Units, Index) not in 16#DC00# .. 16#DFFF#)`, whose condition is
  ghost (`Ends_With_High`, `aclida-utf_8_wtf8_validity.ads:41-42`, `Ghost`) and whose consequence is ordinary
  (`Unit_At`, `aclida-utf_8_wtf8_encode.ads:34-36`, not `Ghost`). Executable caller: the loop of `From_UTF_16`,
  `aclida-utf_8_wtf8_kernel.adb:215` (its only call).

Pragma `libs/common/src/aclida-utf_16_walk.adb:20`:

* W1. `Lemma_Same_Octets` (`aclida-utf_16_walk.adb:80-86`), ghost procedure. Two conjuncts, both ordinary:
  `Units'Length <= MAX_UNITS` (`aclida-utf_16_walk.ads:36`); `Index <= Units'Length`. Callers, all in ghost code:
  itself (`aclida-utf_16_walk.adb:107`) and `Lemma_Raw_Length_Is_Encoded` (`aclida-utf_16_walk.adb:113`; a ghost
  procedure, `aclida-utf_16_walk.ads:106-108`), which `Lemma_Raw_Length` calls (`aclida-utf_16_walk_provenance.adb:19`,
  ghost, see K2). Ghost policy `Ignore` (this pragma).
* W2. `Append_Scalar` (`aclida-utf_16_walk.adb:144-154`), not ghost. Six conjuncts. Ordinary:
  `Units'Length <= MAX_UNITS`; `Index < Units'Length`; `Result'First = 1`; `Written <= Result'Length`. Ghost-model:
  `Raw_From (Units, Index) = Result'Length - Written` (`aclida-utf_16_walk-model.ads:26-28`, `Ghost`; Ghost policy
  `Ignore` at `aclida-utf_16_walk-model.ads:23`); `Is_Well_Formed_Prefix (Result, Written)`
  (`aclida-utf_8_prefix_lemmas.ads:30-31`, `Ghost`; Ghost policy `Ignore` at `aclida-utf_8_prefix_lemmas.ads:27`).
  Executable caller: the loop of `Text`, `aclida-utf_16_walk.adb:213` (its only call).

Pragma `libs/common/src/aclida-utf_8_decoding.adb:17`. The ghost entities that its preconditions name are
`Is_Boundary` (`aclida-utf_8_boundaries.ads:40-41`; Ghost policy `Ignore` at `aclida-utf_8_boundaries.ads:34`),
`Out_At` (`aclida-utf_8_walk.ads:54-56`; `aclida-utf_8_walk.ads:34`) and `Decodes_Up_To`
(`aclida-utf_8_decoded.ads:39-41`; `aclida-utf_8_decoded.ads:30`). `MAX_LENGTH` (`aclida-utf_8_walk.ads:41`),
`Step_Width` (`aclida-utf_8_steps.ads:54`) and `Emit_Width` (`aclida-utf_8_steps.ads:62`) are not `Ghost`.

* D1. `Step_Written` (`aclida-utf_8_decoding.adb:34-49`), ghost function. Eight conjuncts (lines 42-49). Ordinary:
  `S'Length <= MAX_LENGTH`; `Offset < S'Length`; `New_T'First = Old_T'First`; `New_T'Length = Old_T'Length`.
  Ghost-model: `Is_Boundary (S, Offset)`; `Is_Boundary (S, Offset + Step_Width (S, Offset))`;
  `Out_At (S, Offset + Step_Width (S, Offset)) = Out_At (S, Offset) + Emit_Width (S, Offset)`;
  `Out_At (S, Offset + Step_Width (S, Offset)) <= New_T'Length`. Callers, both in ghost code: the `Post` (`:70`) and
  the body (`:75`) of `Lemma_Step_Written`. Ghost policy `Ignore` (this pragma).
* D2. `Lemma_Step_Written` (`aclida-utf_8_decoding.adb:56-68`), ghost function. The same eight conjuncts as D1
  (lines 61-68): four ordinary, four ghost-model. Caller: the `Post` of `Put_Step` (`:97`), ignored by this pragma.
  Ghost policy `Ignore` (this pragma).
* D3. `Put_Step` (`aclida-utf_8_decoding.adb:85-96`), not ghost. Eight conjuncts. Ordinary: `S'Length <= MAX_LENGTH`;
  `Offset < S'Length`. Ghost-model: `Is_Boundary (S, Offset)`; `Is_Boundary (S, Offset + Step_Width (S, Offset))`;
  `Position = Out_At (S, Offset)`; `Out_At (S, Offset + Step_Width (S, Offset)) = Position + Emit_Width (S, Offset)`;
  `Out_At (S, Offset + Step_Width (S, Offset)) <= T'Length`; `Decodes_Up_To (S, T, Offset)`. Executable caller: the
  loop of `Decode`, `aclida-utf_8_decoding.adb:160` (its only call).
* D4. `Decoded_Length` (`aclida-utf_8_decoding.adb:109-112`), not ghost. One conjunct, ordinary:
  `S'Length <= MAX_LENGTH`. Executable caller: `Decode`, `aclida-utf_8_decoding.adb:140` (its only call). The
  precondition of `Decode` itself (`aclida-utf_8_decoding.ads:39`, the same bound) is specified in the spec, whose
  pragma (`aclida-utf_8_decoding.ads:32`) names `Ghost` and `Post` only.
* The comment of lines 15-16 of this body ("Put_Step is internal: its precondition states the ghost model only, so it
  is not executed either") is inexact: the precondition of `Put_Step` has two ordinary conjuncts (D3), and the pragma
  also switches off the preconditions of D1, D2 and D4, which the comment does not name. This amendment does not
  change the comment.

Summary. `Pre => Ignore` stops a run-time evaluation only for the non-ghost subprograms with an executable caller:
K1, K2, K6, K7, W2, D3 and D4. K1, K2 and D4 have ordinary conjuncts only; K6, K7, W2 and D3 have both kinds. The
preconditions of the ghost subprograms K3, K4, K5, W1, D1 and D2 are not evaluated while their Ghost policy is
`Ignore`. Every ghost entity named by a ghost-model conjunct of K6, K7, W2 or D3 is declared in another unit, whose own
pragma sets its Ghost policy (cited above); for `aclida-utf_8_boundaries.ads:34`, `aclida-utf_8_walk.ads:34` and
`aclida-utf_8_decoded.ads:30` that `Ghost => Ignore` is authorized by A15. This note does not analyse what a change of
these policies would need; that analysis belongs to the lot that proposes the change.

**N2. `Pre => Check` in two test bodies** (`libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352` and
`:910`). By the language rule (Ada RM 11.4.2), the policy that applies to a precondition is the one in force where the
aspect is specified; the combinators' preconditions are specified in the library unit, compiled in `libs/cli` with
`-gnata` (`libs/cli/aclida_cli.gpr:33` and `:36`). These two pragmas therefore do not change which checks run; the
test suites also set `-gnata` (`libs/cli/tests/common/aclida_cli_tests_common.gpr:21`). Q-A4 (A-U7-4, 2026-12-31)
schedules their removal and a rerun of the `libs/cli` test suite in a later lot, which does the impact analysis. This
reading was not tested by removing the pragmas.
