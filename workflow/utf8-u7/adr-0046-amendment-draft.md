# ADR-0046 amendment — DRAFT (U7-5 review fix, 2026-12-31)

Status of this file: **draft, not applied.** `docs/adr/0046-assertion-policy-for-common-sources.md` is not edited. The parent approves the text before it lands (orchestrator brief, U7-5 T4).

Revision 2026-12-31 (U7-5 review F1, F2): rule 4 is now authorized per site; the 2 test pragmas are described by their real effect; the site count is corrected (69, not 62); the ADR-0019 note no longer claims that the Text_IO script misses `Ada.Text_IO.Stream_IO`.

## 1. Why an amendment is needed

ADR-0046 Decision Outcome rule 1 forbids `-gnata` on a project whose binary embeds `libs/common/src`. It says nothing about the local `pragma Assertion_Policy` of the units. The tree has **69 such sites in 68 files** (§ 3): 62 single-line pragmas (`grep -rn 'pragma Assertion_Policy'` finds these) and 7 multi-line ones (`pragma` on one line, `Assertion_Policy (...)` on the next, which that grep misses). These pragmas do not set `-gnata`. They switch check kinds off or on inside one unit.

Only two recorded human decisions cover them: **A15** (`Ghost => Ignore` at the units concerned, 2026-12-06) and **A-U5b-10** (the policy of `Aclida.CLI.Value_Slices`, 2026-12-17). The other sites have no recorded human decision. U5e rule 17 (`workflow/utf8-u5e/notes.md`, l. 80) forbids a new `Assertion_Policy … Ignore` without a new human question. This amendment writes the authorization down site by site and lists the open sites, so that the parent can take them to the human.

## 2. Amendment text (to insert in ADR-0046)

Header, after the `* Date:` line of ADR-0046 (the record is amended in place, per `docs/adr/README.md` § Links):

```
* Date: 2026-12-12; amended 2026-12-31 (lot U7: local assertion policies, rule 4)
```

Add the reciprocal header line only if a later ADR amends ADR-0046; none does today. ADR-0003 already carries `* Amended by: ADR-0046` (l.6).

New rule, appended to `## Decision Outcome` after rule 3:

```
4. **Local assertion policies, authorized site by site.** A unit may carry a `pragma Assertion_Policy`, single-line or
   multi-line, to switch check kinds off or on for that unit only. Rules 1 to 3 are unchanged. Rule 2 stays in force as
   written: "The capacity contracts of `style` and `reflow` (lot B5) are discharged by proof, at the SPARK On callers, and
   by tests that compare exact lengths. They are not discharged by run-time checks." Rule 4 does not weaken it.

   a. **Authorization is per site.** A pragma line is authorized only if § 3 lists it with status `A15` (for its `Ghost`
      kind only; the other kinds of a row marked `A15 (Ghost) + OPEN` are open) or `A-U5b-10`, and only for the check kinds
      that the decision names. Any other pragma line, any other unit, and any other check kind is
      not authorized by this rule. A new unit, a new site or a new suppressed check kind needs a new human decision,
      recorded in the lot's questions file before it lands (rule 17 of `workflow/utf8-u5e/notes.md`).

   b. **Authorized by a recorded human decision.**
      * `Ghost => Ignore`, and nothing else, at the sites marked `A15` or `A15 (Ghost) + OPEN` in § 3 (17 units of `libs/common/src`, the list of
        `workflow/utf8-u3/ready-to-merge.md` § 2, plus the precedent `aclida-utf_8-case_mapping.ads:38`). Human answer A15
        (2026-12-06, `workflow/utf8-u3/questions.md` l. 797): "oui, `Assertion_Policy (Ghost => Ignore)` limité aux unités
        concernées".
      * `Ghost` and `Post` in `libs/cli/src/aclida-cli-value_slices.ads:41`, and `Ghost` and `Loop_Invariant` in
        `libs/cli/src/aclida-cli-value_slices.adb:13`, for the unit `Aclida.CLI.Value_Slices` only. Human answer A-U5b-10
        (2026-12-17, `workflow/utf8-u5b/questions.md` l. 518). The `Assert => Ignore` of the child units
        `aclida-cli-value_slices-lemmas.adb:11` is not in that answer: it is open (c).

   c. **Open: no recorded human decision.** The sites marked `OPEN` in § 3 are **not** authorized by this amendment. The
      record holds no human answer for them. The parent arbitration of session 6 (`workflow/utf8-u3/notes.md` l. 551-559,
      `workflow/utf8-u3/ready-to-merge.md` § 2, "à reconfirmer") is not a human answer. Until the human answers, these
      sites stay as they are in the tree, and no lot adds to them. They are:
      * every site that switches `Post`, `Assert`, `Loop_Invariant`, `Loop_Variant`, `Refined_Post` or `Type_Invariant`,
        alone or with `Ghost` (the `A15 (Ghost) + OPEN` rows of § 3 keep their `Ghost` under (b) and their other kinds here);
      * every `Ghost` site not in the A15 list (the WTF-8, UTF-16 walk, OS ingress and proof-lemma units, and the child
        units `Aclida.CLI.Value_Slices.Lemmas`, which A-U5b-10 does not name);
      * **`Pre => Ignore`**: `aclida-utf_8_wtf8_kernel.ads:32`, `aclida-utf_8_wtf8_kernel.adb:19`,
        `aclida-utf_16_walk.adb:20`, `aclida-utf_8_decoding.adb:17`. Rationale for the WTF-8 kernel (to be read with the
        caveat below): its spec says "The preconditions are checked by the public functions" (`aclida-utf_8_wtf8_kernel.ads`
        l. 21-23). This holds for the public face: `Aclida.UTF_8.WTF_8.To_UTF_16` declares `Pre => Is_WTF_8 (Raw)`
        (`aclida-utf_8-wtf_8.ads:54`, the same as the kernel), and `From_UTF_16` declares the same bound as the kernel,
        `Units'Length <= MAX_UNITS` = `Natural'Last / 3` (`aclida-utf_8-wtf_8.ads:61`, `aclida-utf_8_wtf8_encode.ads:31`).
        Caveat: the kernel has direct callers that bypass the public face (`aclida-os_ingress_wire.adb:18,29`,
        `aclida-utf_16_walk_provenance.adb:17`). For them the kernel precondition is not checked at run time; it rests on
        the proof at their call sites. The parent asks the human whether that is accepted.
      * **`Pre => Check` in two test bodies** (`libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352` and
        `:910`, T9). Real effect: an `Assertion_Policy` pragma sets the policy for the declarations of its own declarative
        region, here the test procedure. The precondition checks of the combinators are generated in the body of the
        combinator's unit (ADR-0046 Context, second fact), which is compiled in `libs/cli` under `-gnata`
        (`libs/cli/aclida_cli.gpr:33,36`). So these two pragmas do not switch those checks. The checks run because of the
        `-gnata` of the library build, and the test suites also carry `-gnata`
        (`libs/cli/tests/common/aclida_cli_tests_common.gpr:21`). The pragmas are candidates for removal; the parent decides.

   d. **Consequence.** The run-time checks switched off by the sites of (b) are not evaluated in the shipped binary. They
      are discharged by proof (`gmake prove-diff`) and by the tests named in the unit's contract, as rule 2 says. The sites
      of (c) are reported as open, not as accepted.
```

Consequence paragraph (added to `### Negative Consequences`):

```
* The run-time checks switched off by rule 4 (b) are not evaluated in the shipped binary. They are discharged by proof
  (`gmake prove-diff`) or by the tests named in the unit's contract. The sites of rule 4 (c) are open decisions, not
  accepted forms.
```

## 3. Site list (69 sites, generated 2026-12-31)

Method: a script (python3, run with `-I`) reads every `libs/**/*.ad[sb]` outside `obj/`, `alire/` and `config/`, and lists each `pragma Assertion_Policy` (single-line or multi-line) with the kinds it switches off. The status applies § 2 (b) and (c): `A15` = `Ghost` only at a site of the A15 list; `A-U5b-10` = the Value_Slices answer; `A15 (Ghost) + OPEN (...)` = the `Ghost` part is authorized and the other kinds are open; `OPEN` = no recorded human decision. The two `Pre => Check` lines of the test bodies are `OPEN` too (§ 2 (c), test pragmas).

Counts: 13 `A15`, 5 `A15 (Ghost) + OPEN`, 2 `A-U5b-10`, 49 `OPEN` (2 of them test pragmas).

```
libs/cli/src/aclida-cli-value_slices-lemmas.adb:11 | Assert, Ghost | OPEN
libs/cli/src/aclida-cli-value_slices-lemmas.ads:31 | Ghost | OPEN
libs/cli/src/aclida-cli-value_slices.adb:13 | Ghost, Loop_Invariant | A-U5b-10
libs/cli/src/aclida-cli-value_slices.ads:41 | Ghost, Post | A-U5b-10
libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352 | Pre (Check) | OPEN (test)
libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:910 | Pre (Check) | OPEN (test)
libs/common/src/aclida-os_ingress_automaton.adb:11 | Ghost | OPEN
libs/common/src/aclida-os_ingress_automaton.ads:41 | Ghost | OPEN
libs/common/src/aclida-os_ingress_bounds.adb:63 | Ghost | OPEN
libs/common/src/aclida-os_ingress_bounds.ads:92 | Ghost | OPEN
libs/common/src/aclida-os_ingress_decoding.adb:14 | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | A15 (Ghost) + OPEN (Assert, Loop_Invariant, Loop_Variant, Post)
libs/common/src/aclida-os_ingress_decoding.ads:44 | Ghost, Post | A15 (Ghost) + OPEN (Post)
libs/common/src/aclida-os_ingress_octets.adb:13 | Loop_Invariant | OPEN
libs/common/src/aclida-os_ingress_octets.ads:28 | Post | OPEN
libs/common/src/aclida-os_ingress_progress.adb:11 | Ghost | OPEN
libs/common/src/aclida-os_ingress_progress.ads:26 | Ghost | OPEN
libs/common/src/aclida-os_ingress_splitting.adb:21 | Assert, Ghost, Loop_Invariant, Loop_Variant, Refined_Post | OPEN
libs/common/src/aclida-os_ingress_units.adb:11 | Loop_Invariant | OPEN
libs/common/src/aclida-os_ingress_units.ads:26 | Post | OPEN
libs/common/src/aclida-os_ingress_value.adb:11 | Ghost, Post, Type_Invariant | OPEN
libs/common/src/aclida-os_ingress_value.ads:42 | Ghost, Post, Type_Invariant | OPEN
libs/common/src/aclida-os_ingress_wire.adb:14 | Ghost, Post | OPEN
libs/common/src/aclida-os_ingress_wire.ads:29 | Ghost, Post | OPEN
libs/common/src/aclida-os_ingress_writer.adb:11 | Loop_Invariant | OPEN
libs/common/src/aclida-utf_16_walk-model.adb:11 | Ghost | OPEN
libs/common/src/aclida-utf_16_walk-model.ads:23 | Ghost | OPEN
libs/common/src/aclida-utf_16_walk.adb:20 | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre | OPEN
libs/common/src/aclida-utf_16_walk.ads:33 | Ghost, Post | OPEN
libs/common/src/aclida-utf_16_walk_provenance.adb:14 | Ghost, Post | OPEN
libs/common/src/aclida-utf_16_walk_provenance.ads:26 | Ghost, Post | OPEN
libs/common/src/aclida-utf_8-case_mapping.adb:11 | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | OPEN
libs/common/src/aclida-utf_8-case_mapping.ads:38 | Ghost, Post | A15 (Ghost) + OPEN (Post)
libs/common/src/aclida-utf_8-simple_case.adb:13 | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | OPEN
libs/common/src/aclida-utf_8-simple_case.ads:38 | Ghost, Post | OPEN
libs/common/src/aclida-utf_8-substitution.adb:19 | Ghost | A15
libs/common/src/aclida-utf_8-validation.adb:13 | Assert, Loop_Invariant, Loop_Variant | OPEN
libs/common/src/aclida-utf_8_boundaries.adb:13 | Ghost | A15
libs/common/src/aclida-utf_8_boundaries.ads:34 | Ghost | A15
libs/common/src/aclida-utf_8_decoded-properties.adb:14 | Ghost | A15
libs/common/src/aclida-utf_8_decoded-properties.ads:30 | Ghost | A15
libs/common/src/aclida-utf_8_decoded.adb:11 | Ghost | A15
libs/common/src/aclida-utf_8_decoded.ads:30 | Ghost | A15
libs/common/src/aclida-utf_8_decoding.adb:17 | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre | A15 (Ghost) + OPEN (Assert, Loop_Invariant, Loop_Variant, Post, Pre)
libs/common/src/aclida-utf_8_decoding.ads:32 | Ghost, Post | A15 (Ghost) + OPEN (Post)
libs/common/src/aclida-utf_8_prefix_lemmas.adb:11 | Assert, Ghost | OPEN
libs/common/src/aclida-utf_8_prefix_lemmas.ads:27 | Ghost | OPEN
libs/common/src/aclida-utf_8_steps.adb:13 | Ghost | A15
libs/common/src/aclida-utf_8_steps.ads:34 | Ghost | A15
libs/common/src/aclida-utf_8_walk-lemmas.adb:11 | Ghost | A15
libs/common/src/aclida-utf_8_walk-lemmas.ads:24 | Ghost | A15
libs/common/src/aclida-utf_8_walk.adb:11 | Ghost | A15
libs/common/src/aclida-utf_8_walk.ads:34 | Ghost | A15
libs/common/src/aclida-utf_8_width_lemmas.adb:11 | Assert, Ghost | OPEN
libs/common/src/aclida-utf_8_width_lemmas.ads:26 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_encode.adb:11 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_encode.ads:28 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_kernel.adb:19 | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre, Refined_Post | OPEN
libs/common/src/aclida-utf_8_wtf8_kernel.ads:32 | Ghost, Post, Pre | OPEN
libs/common/src/aclida-utf_8_wtf8_model.adb:14 | Assert, Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_model.ads:32 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_predicate.adb:11 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_predicate.ads:28 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_steps.ads:30 | Post | OPEN
libs/common/src/aclida-utf_8_wtf8_unique.adb:16 | Assert, Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_unique.ads:28 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_valid.adb:13 | Assert, Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_valid.ads:29 | Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_validity.adb:15 | Assert, Ghost | OPEN
libs/common/src/aclida-utf_8_wtf8_validity.ads:33 | Ghost | OPEN
```

## 4. Rationale per group

* **Ghost (`A15`, `A-U5b-10`).** Ghost code (ghost models, lemmas, ghost functions named in contracts) exists for GNATprove. It must not run, so the policy is local to the unit that declares it. A15 (2026-12-06, `workflow/utf8-u3/questions.md` l. 797) is the human rule: `Ghost => Ignore`, limited to the units concerned, with `aclida-utf_8-case_mapping.ads:38` as precedent. The Terra review r1 that called "Ghost => Ignore in production" a P1 was refuted (`workflow/utf8-u3/notes.md`, A14 r1), because each site is a ghost-only declaration. A-U5b-10 (2026-12-17) accepts `Ghost`, `Post` and `Loop_Invariant` for `Aclida.CLI.Value_Slices` alone.
* **Post, Loop_Invariant, Loop_Variant, Assert (open, § 2 (c)).** The postconditions of the OS ingress and WTF-8 units compare whole buffers with their value on entry, and evaluating them would copy the buffer on every call (`libs/common/src/aclida-utf_8_wtf8_steps.ads:28-30`: "Put's postcondition compares the buffer with its value on entry; it is proved, not evaluated, so that no call copies the whole buffer"; `libs/common/src/aclida-os_ingress_units.ads:25-26`). The loop invariants and asserts are proof aids (`libs/common/src/aclida-utf_8-validation.adb:11-13`). This is a rationale for the human's decision. It is not an authorization. The B5 cost of ADR-0046 comes from the `Dynamic_Predicate` and the `Type_Invariant` on text, not from these postconditions; this group does not address it.
* **Pre => Ignore (open, § 2 (c)).** Rationale and caveat in § 2 (c).
* **Test pragmas `Pre => Check` (open, § 2 (c)).** Real effect in § 2 (c).

Open point for the parent: rule 1 of ADR-0046 is about project switches; the local pragmas had no written rule until this draft. Rule 4 closes that gap for the sites with a decision and leaves the others open. Whether the open sites are accepted, narrowed or removed is the human's decision, not made here.

## 5. Corrections to ADR-0046's own citations (wording only, same amendment)

* `libs/common/aclida_common.gpr:32` is line **33** (`"-gnata"`, `--  Assertions enabled`).
* `libs/cli/aclida_cli.gpr` sets `-gnata` at lines 33 and 36 (not cited by ADR-0046; cli keeps its switches, rule 3, which is correct).
* The predicate of `UTF_8_String` cited as `libs/common/src/aclida-utf_8.ads:104-115` is `aclida-utf_8.ads:114` (single line, `Dynamic_Predicate`).
* `libs/style/aclida_style.gpr` has no `-gnata` (rule 1 holds); `Source_Dirs` include `../common/src` at lines 14 and 16 (true).

---

# ADR-0019 dated note — DRAFT (U7-5 review fix, 2026-12-31)

Target: `docs/adr/0019-terminal-output-abstraction.md`, the sentence at line 297 ("Adds `scripts/check-no-ada-text-io.sh` and `scripts/check-string-types-text-io.sh`, the CI grep rules referenced above. Both are wired into `.github/workflows/ci.yml`."). **Not applied.** Proposed note (append as a dated note at the end of the ADR, or below the line 297 bullet, per the ADR's amendment style):

> **Dated note (2026-12-31, lot U7).** The CI rule `scripts/check-string-types-text-io.sh` named in this section was removed in commit `6ae87fc0`. It restricted `String_Types.Text_IO` to the `Aclida.Terminal` body; the `String_Types` package is removed by ADR-0045, so the check guarded nothing. Its CI step went with it. `scripts/check-no-ada-text-io.sh` remains in CI (`.github/workflows/ci.yml:290-291`). Its pattern is `with[[:space:]]+Ada\.Text_IO` and `Ada\.Text_IO\.` (`scripts/check-no-ada-text-io.sh:149`), so it does match `Ada.Text_IO.Stream_IO`. Its scope is `libs/*/src`, with two exemptions: the docgen writer (whole file) and the platform writer `libs/aclida_terminal/src/aclida-terminal-platform.adb`, which may `with Ada.Text_IO` only to flush and to use the standard streams (`scripts/check-no-ada-text-io.sh:104-110`). The script bans Ada.Text_IO references; it does not look for native output calls. The native write of the terminal (`Write_All`, `libs/aclida_terminal/src/aclida-terminal-platform.adb:126-169`, one C call per write) names no Ada.Text_IO entity, so it is outside what the script checks, and it is not a gap in the script's pattern.
