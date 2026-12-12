# Assertion Policy for the Common Sources: No `-gnata` on a Project That Compiles `common/src`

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

The cause is the cost of the contracts on text. The `Dynamic_Predicate` of `UTF_8_String`
(`libs/common/src/aclida-utf_8.ads:104-115`) and the `Type_Invariant` of `Stored_String`
(`libs/common/src/aclida-utf_8_storage.ads:65-68`) rescan the whole text at each `Append`. Building a text
of n octets then costs O(n²) run-time checks.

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

* **Option 1: no `-gnata` on the projects that compile `common/src`.** The capacity contracts of `style` and
  `reflow` are verified by proof at SPARK On callers and by tests that compare exact lengths.
* **Option 2: `-gnata` on `style` and `reflow`.** Checks every contract of the common units, at a quadratic cost.
* **Option 3: per-file switches.** `-gnata` on the common units only, through `Switches` attributes.
* **Option 4: a local `Assertion_Policy` pragma.** `pragma Assertion_Policy (Check)` in the units.

## Decision Outcome

Chosen option: **Option 1**, because it is the only option that keeps the test times and does not add a
quadratic run-time cost, and because it states the gap openly instead of hiding it.

1. **No project that compiles the sources of `libs/common/src` sets `-gnata`.** This covers `style`, and `reflow` and
   `cli` through `style`.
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

### Option 1: no `-gnata` on the projects that compile `common/src`

* Good, because the `cli` and `reflow` suites keep their baseline times.
* Good, because no quadratic check is added to the text operations.
* Good, because the policy is a one-line rule on the project files.
* Bad, because the contracts of `common` and `style` are not checked at run time in the shipped binary.

### Option 2: `-gnata` on `style` and `reflow`

* Good, because every contract of the common units is checked at run time.
* Bad, because the cost is O(n²) per `Append`: the `cli` suite goes from 8-10 s to 105-126 s, and `reflow` goes past
  300 s.
* Bad, because a timing test fails on the VPS.

### Option 3: per-file switches

* Good, because the switch would apply to the common units only.
* Bad, because the link of the ghost code of `common` fails with per-file switches. The rejected attempt is the reason
  for this option being refused.

### Option 4: a local `Assertion_Policy` pragma

* Good, because the policy is written in the source.
* Bad, because the pragma has no effect on the units of `common`: it does not change the checks that GNAT generates
  in the callee body of those units.

## Links

* [ADR-0003](0003-spark-gold-target.md): the verification ladder (AoRTE by proof, no `pragma Assume`).
* [ADR-0045](0045-utf8-string-type.md): the predicate of `UTF_8_String` and the invariant of
  `Stored_String`, the cause of the measured cost.
* Decision record: `workflow/utf8-b5/questions.md` (Q-B5-5).
