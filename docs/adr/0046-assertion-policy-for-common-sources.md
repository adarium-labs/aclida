# Assertion Policy for the Common Sources: No `-gnata` on a Project Whose Binary Ships `common/src`

* Status: accepted
* Deciders: the human maintainer (decision Q-B5-5, option 1, lot B5, 2026-12-12; see `workflow/utf8-b5/questions.md`)
* Date: 2026-12-12
* Amends: ADR-0003 (run-time assertions of the common and style sources; the verification ladder is unchanged)
* Constrained by: ADR-0003 (AoRTE by proof, no `pragma Assume`), ADR-0045 (the predicate of `UTF_8_String` and the
  type invariant of `Stored_String`)

## Context and Problem Statement

`libs/common` has its own project, `libs/common/aclida_common.gpr`, which sets `-gnata` (line 32).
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
(`libs/common/src/aclida-utf_8.ads:104-115`) and the `Type_Invariant` of `Stored_String`
(`libs/common/src/aclida-utf_8_storage.ads:65-68`) rescan the whole text at each `Append`. Building a text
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
   and `reflow` and `cli` through `style`. `libs/common/aclida_common.gpr` keeps its `-gnata` (line 32): it compiles
   `common/src` (`Source_Dirs`, lines 15-17), but that switch does not reach the objects that `style` embeds.
2. **The capacity contracts of `style` and `reflow` (lot B5) are discharged by proof**, at the SPARK On callers, and by
   **tests that compare exact lengths**. They are not discharged by run-time checks.
3. **`cli`, `common` (in its own project) and `aclida_terminal` keep their current switches.** `common` keeps
   `-gnata` in its own project. `aclida_terminal` does not compile `common`, and its `-gnata` was measured to have no
   effect on the test times.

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
