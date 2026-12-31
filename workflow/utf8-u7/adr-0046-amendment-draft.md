# ADR-0046 amendment — DRAFT (U7-5, 2026-12-31)

Status of this file: **draft, not applied.** `docs/adr/0046-assertion-policy-for-common-sources.md` is not edited. The parent approves the text before it lands (orchestrator brief, U7-5 T4).

## 1. Why an amendment is needed

ADR-0046 Decision Outcome rule 1 forbids `-gnata` on a project whose binary embeds `libs/common/src`. It says nothing about the local `pragma Assertion_Policy` that 62 units carry. Those pragmas do not set `-gnata`; they switch individual checks off or on inside one unit. The tree has four forms, and only two of them have a recorded decision. The rule 17 of the U5e brief (`workflow/utf8-u5e/notes.md`) already forbids a new `Assertion_Policy … Ignore` without a new human question. This amendment writes the accepted forms into the ADR so that the rule can be checked.

## 2. Amendment text (to insert in ADR-0046)

Header, after the `* Date:` line of ADR-0046 (the record is amended in place, per `docs/adr/README.md` § Links):

```
* Date: 2026-12-12; amended 2026-12-31 (lot U7: local assertion policies, rule 4)
```

Add the reciprocal header line only if a later ADR amends ADR-0046; none does today. ADR-0003 already carries `* Amended by: ADR-0046` (l.6).

New rule, appended to `## Decision Outcome` after rule 3:

```
4. **Local assertion policies.** A unit may carry `pragma Assertion_Policy` to switch one check kind off or on for that unit
   only. This rule is the list of accepted forms; it does not change rules 1 to 3. The forms in the tree on 2026-12-31 are:

   a. `Ghost => Ignore`, alone or with `Assert`, `Loop_Invariant`, `Post` or `Type_Invariant` set to `Ignore`. The unit's
      contracts name ghost models or proof-only lemmas, which must not run. Accepted by human answer A15 (2026-12-06,
      `workflow/utf8-u3/questions.md`). `Aclida.CLI.Value_Slices` (`Ghost`, `Post`, `Loop_Invariant`) is accepted by
      human answer A-U5b-10 (2026-12-17, `workflow/utf8-u5b/questions.md`).
   b. `Post => Ignore`, `Loop_Invariant => Ignore`, `Loop_Variant => Ignore` or `Assert => Ignore` on a SPARK On unit whose
      postconditions compare whole buffers, or whose checks are proved and not evaluated (the OS ingress units, the WTF-8
      steps, the UTF-8 validator). The units are listed in § 3; each needs the same human decision recorded before the
      next lot adds one.
   c. `Pre => Check` in the body of a test subprogram. It turns on the precondition checks of the callee for one null-child
      test (T9, `aclida_concrete_conditions_effects_tests.adb`). Test-only: no shipped binary carries it.

   A `Post`, `Loop_Invariant` or `Assert` set to `Ignore` means the run-time check is not evaluated in the shipped binary. Its
   discharge is by proof or by tests, as rule 2 says. A new form, or a new unit under form (b), needs a human decision
   recorded in the lot's questions file before it lands (rule 17 of the U5e brief).
```

Consequence paragraph (added to `### Negative Consequences`):

```
* The run-time checks switched off by rule 4 (a) and (b) are not evaluated in the shipped binary. They are discharged by proof
  (`gmake prove-diff`) or by the tests named in the unit's contract.
```

## 3. Exhaustive site list (62 sites, `grep -rn 'pragma Assertion_Policy' --include=*.ad[sb] libs tools engine`, excluding `obj/` and `.venv`)

Grouped by policy form (the four forms of rule 4). Counts per form, then the raw grep.

| Form (rule 4) | Policy line | Sites |
|---|---|---|
| a | `Ghost => Ignore` | 32 |
| a | `Ghost => Ignore, Assert => Ignore` | 7 |
| a | `Ghost => Ignore, Post => Ignore` | 10 |
| a | `Ghost => Ignore, Post => Ignore, Type_Invariant => Ignore` | 2 |
| a | `Ghost => Ignore, Loop_Invariant => Ignore` | 1 |
| a | `Ghost => Ignore, Pre => Ignore, Post => Ignore` | 1 |
| b | `Loop_Invariant => Ignore` | 3 |
| b | `Post => Ignore` | 3 |
| b | `Assert => Ignore, Loop_Invariant => Ignore, Loop_Variant => Ignore` | 1 |
| c | `Pre => Check` (tests only) | 2 |

Total 62 (32+7+10+2+1+1+3+3+1+2). The grep counts in the brief said 62. Raw list (file:line: policy):

```
libs/common/src/aclida-os_ingress_progress.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_wtf8_valid.ads:29:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_16_walk-model.ads:23:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_units.adb:11:   pragma Assertion_Policy (Loop_Invariant => Ignore);
libs/common/src/aclida-os_ingress_writer.adb:11:   pragma Assertion_Policy (Loop_Invariant => Ignore);
libs/common/src/aclida-utf_8_wtf8_kernel.ads:32:   pragma Assertion_Policy (Ghost => Ignore, Pre => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_wtf8_unique.adb:16:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/common/src/aclida-utf_8_wtf8_predicate.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_wtf8_encode.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_wtf8_steps.ads:30:   pragma Assertion_Policy (Post => Ignore);
libs/common/src/aclida-utf_8_width_lemmas.adb:11:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/common/src/aclida-utf_8_walk.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8-validation.adb:13:   pragma Assertion_Policy (Assert => Ignore, Loop_Invariant => Ignore, Loop_Variant => Ignore);
libs/common/src/aclida-utf_8_steps.ads:34:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_decoded.ads:30:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_decoding.ads:44:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-os_ingress_value.ads:42:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore, Type_Invariant => Ignore);
libs/common/src/aclida-utf_8_decoded-properties.ads:30:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_prefix_lemmas.ads:27:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_16_walk_provenance.adb:14:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_walk-lemmas.ads:24:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_automaton.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_wtf8_validity.adb:15:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/common/src/aclida-os_ingress_wire.ads:29:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-os_ingress_bounds.ads:92:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_wtf8_model.adb:14:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/common/src/aclida-utf_8_boundaries.adb:13:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_octets.adb:13:   pragma Assertion_Policy (Loop_Invariant => Ignore);
libs/common/src/aclida-utf_8_width_lemmas.ads:26:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_decoded.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_steps.adb:13:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_walk.ads:34:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8-simple_case.ads:38:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_prefix_lemmas.adb:11:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/common/src/aclida-utf_8_decoded-properties.adb:14:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_value.adb:11:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore, Type_Invariant => Ignore);
libs/common/src/aclida-os_ingress_octets.ads:28:   pragma Assertion_Policy (Post => Ignore);
libs/common/src/aclida-utf_8_wtf8_model.ads:32:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_bounds.adb:63:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_boundaries.ads:34:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_wire.adb:14:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_decoding.ads:32:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_wtf8_validity.ads:33:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_automaton.ads:41:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_walk-lemmas.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_16_walk_provenance.ads:26:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_16_walk-model.adb:11:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8_wtf8_valid.adb:13:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/common/src/aclida-os_ingress_progress.ads:26:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8-substitution.adb:19:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-os_ingress_units.ads:26:   pragma Assertion_Policy (Post => Ignore);
libs/common/src/aclida-utf_8_wtf8_encode.ads:28:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_8-case_mapping.ads:38:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_wtf8_predicate.ads:28:   pragma Assertion_Policy (Ghost => Ignore);
libs/common/src/aclida-utf_16_walk.ads:33:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/common/src/aclida-utf_8_wtf8_unique.ads:28:   pragma Assertion_Policy (Ghost => Ignore);
libs/cli/src/aclida-cli-value_slices-lemmas.adb:11:   pragma Assertion_Policy (Ghost => Ignore, Assert => Ignore);
libs/cli/src/aclida-cli-value_slices.ads:41:   pragma Assertion_Policy (Ghost => Ignore, Post => Ignore);
libs/cli/src/aclida-cli-value_slices-lemmas.ads:31:   pragma Assertion_Policy (Ghost => Ignore);
libs/cli/src/aclida-cli-value_slices.adb:13:   pragma Assertion_Policy (Ghost => Ignore, Loop_Invariant => Ignore);
libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352:      pragma Assertion_Policy (Pre => Check);
libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:910:      pragma Assertion_Policy (Pre => Check);
```

## 4. Rationale per group

* **Group a (`Ghost => Ignore`, with the optional `Post`, `Assert`, `Loop_Invariant`, `Type_Invariant`, `Pre` set to `Ignore`).** Ghost code (ghost models, lemmas, ghost functions named in contracts) exists for GNATprove. It must not run, so the policy is local to the unit that declares the ghost. The rule was given by A15 (2026-12-06, `workflow/utf8-u3/questions.md`): `Ghost => Ignore`, limited to the units concerned. The Terra review r1 raised "Ghost => Ignore in production" as a P1; it was refuted (`workflow/utf8-u3/notes.md`, A14 r1), because each site is a ghost-only declaration. `Aclida.CLI.Value_Slices` (`Ghost`, `Post`, `Loop_Invariant`) is accepted by A-U5b-10 (2026-12-17).
* **Group b (`Post`, `Loop_Invariant`, `Loop_Variant`, `Assert` set to `Ignore`, on SPARK On units).** The postconditions of the OS ingress and WTF-8 units compare whole buffers with their value on entry; evaluating them would copy the buffer on every call (`libs/common/src/aclida-utf_8_wtf8_steps.ads:28-30`: "Put's postcondition compares the buffer with its value on entry; it is proved, not evaluated, so that no call copies the whole buffer"; `aclida-os_ingress_units.ads:25-26` says the same for the unit comparisons). The loop invariants and asserts are proof aids: GNATprove checks them and the run-time code does not run them (`libs/common/src/aclida-utf_8-validation.adb:11-13`). Note: the B5 cost of ADR-0046 comes from the `Dynamic_Predicate` and `Type_Invariant` on text, not from these postconditions; group b does not address it.
* **Group c (`Pre => Check`, tests only).** Two test subprograms of `aclida_concrete_conditions_effects_tests.adb` (T9, lines 352 and 910) need the precondition of a combinator to be checked when it is called with a null child. The pragma sits in the test body, so the check is on in the test binary only. No shipped unit carries it.

Open point for the parent: rule 1 of ADR-0046 is about project switches; the local pragmas were never covered by a written rule until this draft. Rule 4 closes that gap. The decision on whether form (b) should be narrowed to the buffer-comparing postconditions only is left to the parent (not decided here).

## 5. Corrections to ADR-0046's own citations (wording only, same amendment)

* `libs/common/aclida_common.gpr:32` is line **33** (`"-gnata"`, `--  Assertions enabled`).
* `libs/cli/aclida_cli.gpr` sets `-gnata` at lines 33 and 36 (not cited by ADR-0046; cli keeps its switches, rule 3, which is correct).
* The predicate of `UTF_8_String` cited as `libs/common/src/aclida-utf_8.ads:104-115` is `aclida-utf_8.ads:114` (single line, `Dynamic_Predicate`).
* `libs/style/aclida_style.gpr` has no `-gnata` (rule 1 holds); `Source_Dirs` include `../common/src` at lines 14 and 16 (true).

---

# ADR-0019 dated note — DRAFT (U7-5, 2026-12-31)

Target: `docs/adr/0019-terminal-output-abstraction.md`, the sentence at line 297 ("Adds `scripts/check-no-ada-text-io.sh` and `scripts/check-string-types-text-io.sh`, the CI grep rules referenced above. Both are wired into `.github/workflows/ci.yml`."). **Not applied.** Proposed note (append as a dated note at the end of the ADR, or below the line 297 bullet, per the ADR's amendment style):

> **Dated note (2026-12-31, lot U7).** The CI rule `scripts/check-string-types-text-io.sh` named in this section was removed in commit `6ae87fc0`: it restricted `String_Types.Text_IO` to the `Aclida.Terminal` body, and the `String_Types` package is removed by ADR-0045, so the check guarded nothing. Its CI step went with it. `scripts/check-no-ada-text-io.sh` remains in CI (`.github/workflows/ci.yml:291`); it covers `with Ada.Text_IO` and `Ada.Text_IO.` references under `libs/*/src` only, so it does not guard the whole encoding boundary: it does not cover `Ada.Text_IO.Stream_IO` or the native writes of the terminal (`Write_All` in `libs/aclida_terminal/src/aclida-terminal-platform.adb`).
