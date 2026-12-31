# ADR-0046 amendment: DRAFT for human approval (U7-5, revision 3, 2026-12-31)

Status of this file: **draft, not applied.** `docs/adr/0046-assertion-policy-for-common-sources.md` is not edited.
Everything the ADR needs is in § 2: each edit names the file, quotes the current text, and gives the replacement, so
that an approved draft is applied mechanically. § 1, § 3 and § 4 are for the reviewer and are not inserted.

Revision 3 (review r2 fixes): the site inventory is now part of the inserted text (Appendix A, edit E4), and rule 4
authorizes by the entries of that table; the wrappers of the WTF-8 kernel are described with the run-time scope of
their preconditions; "proof and tests" is used in one sense everywhere; the ADR-0019 note lists every exemption of
the script.

## 1. Why an amendment is needed (not inserted)

ADR-0046 rule 1 forbids `-gnata` on a project whose binary embeds `libs/common/src`. It says nothing about the local
`pragma Assertion_Policy` of the units. On 2026-12-31 the tree has **69 such pragmas in 68 files**, all under `libs`
(none under `tools` or `engine`): 62 single-line pragmas and 7 multi-line ones (`pragma` on one line, the policy on the
next lines). They do not set `-gnata`: each switches check kinds off (`Ignore`) or on (`Check`) inside one unit.

Two recorded human decisions cover part of them: **A15** (`Ghost => Ignore` at the units concerned, 2026-12-06) and
**A-U5b-10** (`Ghost`, `Post`, `Loop_Invariant` for `Aclida.CLI.Value_Slices`, 2026-12-17). The other pragmas, and the
other kinds of some covered pragmas, have no recorded human decision, and rule 17 of `workflow/utf8-u5e/notes.md`
forbids a new `Assertion_Policy ... Ignore` without a new human question. The amendment writes this down in the ADR,
per site and kind, and lists what stays open.

Counts of Appendix A: 15 pragmas fully authorized (13 A15, 2 A-U5b-10), 5 authorized for `Ghost` only
(A15) with other kinds open, 49 wholly open (2 of them the test pragmas `Pre => Check`).

## 2. Edits to `docs/adr/0046-assertion-policy-for-common-sources.md`

Edit order is free except that E2 and E3 anchor on text that the other edits do not touch.

### E1. Date line

Current line (line 5):

```
* Date: 2026-12-12
```

Replacement:

```
* Date: 2026-12-12; amended 2026-12-31 (lot U7: local assertion policies, rule 4, Appendix A)
```

No `* Amended by:` line is added: no other ADR amends ADR-0046. ADR-0003 already names ADR-0046 as its amender
(`docs/adr/0003-spark-gold-target.md:6`).

### E2. Rule 4, inserted after rule 3 in `## Decision Outcome`

Anchor: the last line of rule 3 (line 81), exactly:

```
   effect on the test times.
```

Insert after it, preceded by one blank line:

```
4. **Local assertion policies are authorized by the entries of Appendix A.** A unit may carry a
   `pragma Assertion_Policy`, on one line or on several, that switches check kinds off (`Ignore`) or on (`Check`)
   for that unit. Such a pragma does not set `-gnata` and does not change rules 1 to 3. Rule 2 stays in force: a
   contract that a pragma switches off is discharged by proof and by tests, and not by run-time checks.

   a. **Appendix A is the authorization.** It lists every `pragma Assertion_Policy` of `libs`, `tools` and `engine`
      (69 pragmas in 68 files on 2026-12-31), the check kinds each one names, and for each kind either the human
      decision that authorizes it (column "Authorized") or "open" (column "Open"). A pair (pragma, kind) is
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

   c. **Open: no recorded human decision.** Every entry of the column "Open" of Appendix A is **not** authorized by
      this rule. Until the human decides, these pragmas stay as they are in the tree, and no lot adds to them. The
      parent arbitration of session 6 (`workflow/utf8-u3/notes.md`, lines 551-559) is not a human decision. The
      entries are of four groups, each decided apart from the others:
      * `Ghost` in the rows where it is open (ghost models and lemmas of the WTF-8, UTF-16 walk, OS ingress and
        proof-lemma units, and of the child unit `Aclida.CLI.Value_Slices.Lemmas`, which A-U5b-10 does not name);
      * `Post`, `Assert`, `Loop_Invariant`, `Loop_Variant`, `Refined_Post` and `Type_Invariant`, wherever open;
      * `Pre => Ignore` in four pragmas (note N1 of Appendix A);
      * `Pre => Check` in two test bodies (note N2 of Appendix A).

   d. **Consequence.** A check that an authorized entry switches off is not evaluated in the shipped binary. It is
      discharged by proof (GNATprove on the unit, `gmake prove`) and by the tests of the unit that exercise the
      contract. `gmake prove-diff` compares a run with the recorded `tools/proof_baseline/<crate>.txt` and reports
      the findings that are new; it does not alone establish that a check is discharged. The checks of the open
      entries are reported as open, not as accepted.
```

### E3. Negative consequence, appended in `### Negative Consequences`

Anchor: the last bullet of the section (line 95), exactly:

```
* A later change to a `common` contract needs a proof or a test that reaches the new case. Review must check this.
```

Insert after it:

```
* The checks that rule 4 switches off in the units of Appendix A are not evaluated in the shipped binary. They are
  discharged by proof and by tests, never by run-time checks. The entries of the column "Open" of Appendix A are
  decisions that the human has not taken; they are not accepted forms.
```

### E4. Appendix A, appended at the end of the file (after the last line of `## Links`)

Anchor: the last line of the file (line 128), exactly:

```
* Decision record: `workflow/utf8-b5/questions.md` (Q-B5-5).
```

Insert after it, preceded by one blank line (the code fence below is the content; do not insert the fence):

```
## Appendix A: local `pragma Assertion_Policy` sites (rule 4)

State of 2026-12-31: 69 pragmas in 68 files, all under `libs`. The pragma at the line given is `pragma
Assertion_Policy (...)`; "Kinds" are the check kinds it names; "Authorized" gives the decision per rule 4 (b);
"Open" lists the kinds with no recorded human decision (rule 4 (c)). Every kind in the column "Kinds" is `Ignore`,
except the two `Pre => Check` rows of the test bodies.

| Pragma | Kinds | Authorized | Open |
|---|---|---|---|
| `libs/cli/src/aclida-cli-value_slices-lemmas.adb:11` | Assert, Ghost | none | Assert, Ghost |
| `libs/cli/src/aclida-cli-value_slices-lemmas.ads:31` | Ghost | none | Ghost |
| `libs/cli/src/aclida-cli-value_slices.adb:13` | Ghost, Loop_Invariant | Ghost, Loop_Invariant (A-U5b-10) | none |
| `libs/cli/src/aclida-cli-value_slices.ads:41` | Ghost, Post | Ghost, Post (A-U5b-10) | none |
| `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352` | Pre | none | Pre (=> Check) |
| `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:910` | Pre | none | Pre (=> Check) |
| `libs/common/src/aclida-os_ingress_automaton.adb:11` | Ghost | none | Ghost |
| `libs/common/src/aclida-os_ingress_automaton.ads:41` | Ghost | none | Ghost |
| `libs/common/src/aclida-os_ingress_bounds.adb:63` | Ghost | none | Ghost |
| `libs/common/src/aclida-os_ingress_bounds.ads:92` | Ghost | none | Ghost |
| `libs/common/src/aclida-os_ingress_decoding.adb:14` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | Ghost (A15) | Assert, Loop_Invariant, Loop_Variant, Post |
| `libs/common/src/aclida-os_ingress_decoding.ads:44` | Ghost, Post | Ghost (A15) | Post |
| `libs/common/src/aclida-os_ingress_octets.adb:13` | Loop_Invariant | none | Loop_Invariant |
| `libs/common/src/aclida-os_ingress_octets.ads:28` | Post | none | Post |
| `libs/common/src/aclida-os_ingress_progress.adb:11` | Ghost | none | Ghost |
| `libs/common/src/aclida-os_ingress_progress.ads:26` | Ghost | none | Ghost |
| `libs/common/src/aclida-os_ingress_splitting.adb:21` | Assert, Ghost, Loop_Invariant, Loop_Variant, Refined_Post | none | Assert, Ghost, Loop_Invariant, Loop_Variant, Refined_Post |
| `libs/common/src/aclida-os_ingress_units.adb:11` | Loop_Invariant | none | Loop_Invariant |
| `libs/common/src/aclida-os_ingress_units.ads:26` | Post | none | Post |
| `libs/common/src/aclida-os_ingress_value.adb:11` | Ghost, Post, Type_Invariant | none | Ghost, Post, Type_Invariant |
| `libs/common/src/aclida-os_ingress_value.ads:42` | Ghost, Post, Type_Invariant | none | Ghost, Post, Type_Invariant |
| `libs/common/src/aclida-os_ingress_wire.adb:14` | Ghost, Post | none | Ghost, Post |
| `libs/common/src/aclida-os_ingress_wire.ads:29` | Ghost, Post | none | Ghost, Post |
| `libs/common/src/aclida-os_ingress_writer.adb:11` | Loop_Invariant | none | Loop_Invariant |
| `libs/common/src/aclida-utf_16_walk-model.adb:11` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_16_walk-model.ads:23` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_16_walk.adb:20` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre | none | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre |
| `libs/common/src/aclida-utf_16_walk.ads:33` | Ghost, Post | none | Ghost, Post |
| `libs/common/src/aclida-utf_16_walk_provenance.adb:14` | Ghost, Post | none | Ghost, Post |
| `libs/common/src/aclida-utf_16_walk_provenance.ads:26` | Ghost, Post | none | Ghost, Post |
| `libs/common/src/aclida-utf_8-case_mapping.adb:11` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | none | Assert, Ghost, Loop_Invariant, Loop_Variant, Post |
| `libs/common/src/aclida-utf_8-case_mapping.ads:38` | Ghost, Post | Ghost (A15) | Post |
| `libs/common/src/aclida-utf_8-simple_case.adb:13` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post | none | Assert, Ghost, Loop_Invariant, Loop_Variant, Post |
| `libs/common/src/aclida-utf_8-simple_case.ads:38` | Ghost, Post | none | Ghost, Post |
| `libs/common/src/aclida-utf_8-substitution.adb:19` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8-validation.adb:13` | Assert, Loop_Invariant, Loop_Variant | none | Assert, Loop_Invariant, Loop_Variant |
| `libs/common/src/aclida-utf_8_boundaries.adb:13` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_boundaries.ads:34` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded-properties.adb:14` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded-properties.ads:30` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded.adb:11` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoded.ads:30` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_decoding.adb:17` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre | Ghost (A15) | Assert, Loop_Invariant, Loop_Variant, Post, Pre |
| `libs/common/src/aclida-utf_8_decoding.ads:32` | Ghost, Post | Ghost (A15) | Post |
| `libs/common/src/aclida-utf_8_prefix_lemmas.adb:11` | Assert, Ghost | none | Assert, Ghost |
| `libs/common/src/aclida-utf_8_prefix_lemmas.ads:27` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_steps.adb:13` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_steps.ads:34` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk-lemmas.adb:11` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk-lemmas.ads:24` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk.adb:11` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_walk.ads:34` | Ghost | Ghost (A15) | none |
| `libs/common/src/aclida-utf_8_width_lemmas.adb:11` | Assert, Ghost | none | Assert, Ghost |
| `libs/common/src/aclida-utf_8_width_lemmas.ads:26` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_encode.adb:11` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_encode.ads:28` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19` | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre, Refined_Post | none | Assert, Ghost, Loop_Invariant, Loop_Variant, Post, Pre, Refined_Post |
| `libs/common/src/aclida-utf_8_wtf8_kernel.ads:32` | Ghost, Post, Pre | none | Ghost, Post, Pre |
| `libs/common/src/aclida-utf_8_wtf8_model.adb:14` | Assert, Ghost | none | Assert, Ghost |
| `libs/common/src/aclida-utf_8_wtf8_model.ads:32` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_predicate.adb:11` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_predicate.ads:28` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_steps.ads:30` | Post | none | Post |
| `libs/common/src/aclida-utf_8_wtf8_unique.adb:16` | Assert, Ghost | none | Assert, Ghost |
| `libs/common/src/aclida-utf_8_wtf8_unique.ads:28` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_valid.adb:13` | Assert, Ghost | none | Assert, Ghost |
| `libs/common/src/aclida-utf_8_wtf8_valid.ads:29` | Ghost | none | Ghost |
| `libs/common/src/aclida-utf_8_wtf8_validity.adb:15` | Assert, Ghost | none | Assert, Ghost |
| `libs/common/src/aclida-utf_8_wtf8_validity.ads:33` | Ghost | none | Ghost |

Totals: 15 pragmas with no open kind (13 A15, 2 A-U5b-10); 5 with `Ghost` authorized (A15) and other
kinds open; 49 with every kind open.

How to regenerate the list: a script reads every `.ads` and `.adb` under `libs`, `tools` and `engine` outside `obj`,
`alire`, `config` and `lib`, removes the comments, and matches `pragma Assertion_Policy ( ... ) ;` across lines.

**N1. `Pre => Ignore`.** Four pragmas carry it. For each, the preconditions that the policy disables are listed with
their conjuncts, split into ordinary conjuncts (executable code, no ghost entity) and ghost conjuncts (they name a
function declared `Ghost`). All four units have `SPARK_Mode`; every caller named is a SPARK On unit, so statically each
precondition is a proof obligation at its call sites. At run time, a precondition is evaluated only if the object was
compiled with assertions (`-gnata`; rule 1 keeps it out of the shipped binaries). The language checks that
`Assertion_Policy` does not control (index, range and overflow checks) stay in all cases.

* `aclida-utf_8_wtf8_kernel.ads:32`, the preconditions specified in that spec. `To_UTF_16` (line 38): `Pre =>
  Aclida.UTF_8.WTF_8.Is_WTF_8 (Raw)`, ordinary. `From_UTF_16` (line 48): `Pre => Units'Length <=
  Aclida.UTF_8_WTF8_Encode.MAX_UNITS`, ordinary. The three ghost lemmas (lines 61, 72, 86) have preconditions that
  name no ghost function. No ghost conjunct here. Callers: the public wrappers of `Aclida.UTF_8.WTF_8` (same
  preconditions, `aclida-utf_8-wtf_8.ads:54`, `:61`), `aclida-os_ingress_wire.adb:18` and `:29`,
  `aclida-utf_16_walk_provenance.adb:17`.
* `aclida-utf_8_wtf8_kernel.adb:19`, the two internal procedures of the body, each called once, from the loop of
  `To_UTF_16` (line 112) and of `From_UTF_16` (line 215). `Append_Step` (lines 45-50): ordinary `Offset <
  Raw'Length`, `Result'First = 1`; ghost `Result'Length = Count_From (Raw, 0)`, `Is_Aligned (Raw, Offset, Done)`,
  `Written_Match (Raw, Result, Done)`. `Append_Unit` (lines 134-143): ordinary `Units'Length <= MAX_UNITS`, `Index <
  Units'Length`, `Result'First = 1`, `Written <= Result'Length`; ghost `Octets_From (Units, Index) = Result'Length -
  Written`, `Prefix_Valid`, `Prefix_Decodes`, `Is_WTF_8_Prefix`, and the `Ends_With_High` implication.
* `aclida-utf_16_walk.adb:20`. `Lemma_Same_Octets` (line 84): a ghost lemma, `Units'Length <= MAX_UNITS and then Index
  <= Units'Length`. `Append_Scalar` (lines 148-154), called once, from the loop of `Text` (line 213): ordinary
  `Units'Length <= MAX_UNITS`, `Index < Units'Length`, `Result'First = 1`, `Written <= Result'Length`; ghost
  `Raw_From (Units, Index) = Result'Length - Written`, `Is_Well_Formed_Prefix (Result, Written)`.
* `aclida-utf_8_decoding.adb:17`. `Step_Written` (lines 41-49) and `Lemma_Step_Written` (lines 60-68): ghost
  subprograms. `Put_Step` (lines 88-96), not ghost, called once, from the loop of `Decode` (line 160): ordinary
  `S'Length <= MAX_LENGTH`, `Offset < S'Length`; ghost `Is_Boundary (S, Offset)`, `Is_Boundary (S, Offset + Step_Width
  (S, Offset))`, `Position = Out_At (S, Offset)`, `Out_At (...) = Position + Emit_Width (S, Offset)`, `Out_At (...) <=
  T'Length`, `Decodes_Up_To (S, T, Offset)`. `Decoded_Length` (line 112), not ghost, called once, from `Decode` (line
  140): `Pre => S'Length <= MAX_LENGTH`, **ordinary only**; the precondition of `Decode`
  (`aclida-utf_8_decoding.ads:39`, same bound) is not disabled by the pragma of the spec at line 32. The comment of
  lines 6-7 of the body ("its precondition states the ghost model only") holds for `Step_Written`, `Lemma_Step_Written`
  and for the ghost conjuncts of `Put_Step`, and not for `Decoded_Length` nor for the first two conjuncts of
  `Put_Step`.

The parent arbitration of `workflow/utf8-u3/notes.md` (lines 551-559) covered the pragma of `aclida-utf_8_decoding.adb`
by A15, which is not a human decision for `Pre`. Removing `Pre => Ignore` from a unit whose `Pre` has ghost conjuncts
while `Ghost => Ignore` stays needs a code change (see the scan in section 4 of the draft): an enabled contract may not
name an ignored ghost function. Only the ordinary conjuncts could be kept enabled, in a split of the precondition.

**N2. `Pre => Check` in two test bodies** (`libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352` and
`:910`). By the language rule (Ada RM 11.4.2), the policy that applies to a precondition is the one in force where the
aspect is specified; the combinators' preconditions are specified in the library unit, compiled in `libs/cli` with
`-gnata` (`libs/cli/aclida_cli.gpr:33` and `:36`). These two pragmas therefore do not change which checks run; the
test suites also set `-gnata` (`libs/cli/tests/common/aclida_cli_tests_common.gpr:21`). They are candidates for
removal. This reading was not tested by removing the pragmas.
```

### E5. Corrected citations in ADR-0046 (wording only, same amendment)

Each current text is on one line of the ADR; replace the quoted text by the replacement.

| # | Current text (verbatim) | Replacement |
|---|---|---|
| E5a | `` `libs/common/aclida_common.gpr`, which sets `-gnata` (line 32). `` | `` `libs/common/aclida_common.gpr`, which sets `-gnata` (line 33). `` |
| E5b | `` keeps its `-gnata` (line 32): it compiles `` | `` keeps its `-gnata` (line 33): it compiles `` |
| E5c | `` (`libs/common/src/aclida-utf_8.ads:104-115`) and the `Type_Invariant` `` | `` (`libs/common/src/aclida-utf_8.ads:114`) and the `Type_Invariant` `` |
| E5d | `` (`libs/common/src/aclida-utf_8_storage.ads:65-68`) rescan `` | `` (`libs/common/src/aclida-utf_8_storage.ads:64-67`) rescan `` |

## 3. Note for ADR-0019 (`docs/adr/0019-terminal-output-abstraction.md`)

Three edits, same approval.

### N19-1. Line 297, replace the sentence

Current text (verbatim, inside the bullet of line 297):

```
Adds `scripts/check-no-ada-text-io.sh` and `scripts/check-string-types-text-io.sh`, the CI grep rules referenced above. Both are wired into `.github/workflows/ci.yml`.
```

Replacement:

```
Adds `scripts/check-no-ada-text-io.sh`, the CI grep rule referenced above, wired into `.github/workflows/ci.yml`. It also added `scripts/check-string-types-text-io.sh`, removed on 2026-12-31 (amendment at the end of this record).
```

### N19-2. Lines 314 and 319, mark the October enforcement wording as superseded and correct the CI citation

The section `### Ada.Text_IO exception classes` of `## Amendment 2026-10-06` says that the ban has "exactly two
exception classes" and that "any other" reference fails. The script has three exemptions on 2026-12-31 (N19-3).
Two replacements, each of a fragment that occurs once in the ADR.

N19-2a. Line 314, current text (verbatim):

```
The ban on `Ada.Text_IO` in `libs/*/src` has exactly two exception classes.
```

Replacement:

```
On 2026-10-06 the ban on `Ada.Text_IO` in `libs/*/src` had two exception classes; that count is superseded by the amendment of 2026-12-31 at the end of this record, which lists the three exemptions of the script.
```

N19-2b. Line 319, the complete line, current text (verbatim):

```
Enforcement rule: `scripts/check-no-ada-text-io.sh` accepts class 1 by pattern (an `Ada.Text_IO.Float_IO` reference, and the `with Ada.Text_IO;` of a unit whose every other `Ada.Text_IO` reference is `Float_IO`) and class 2 by name (an allowlist holding `aclida_docgen-writer.adb` alone); any other `with Ada.Text_IO` or `Ada.Text_IO.` reference under `libs/*/src` fails the check. The script runs in CI (`.github/workflows/ci.yml:16`).
```

Replacement:

```
Enforcement rule: `scripts/check-no-ada-text-io.sh` accepts class 1 by pattern (an `Ada.Text_IO.Float_IO` reference, and the `with Ada.Text_IO;` of a unit whose every other `Ada.Text_IO` reference is `Float_IO`) and class 2 by name (an allowlist holding `aclida_docgen-writer.adb` alone). Any other `with Ada.Text_IO` or `Ada.Text_IO.` reference under `libs/*/src` fails the check, except the exemptions listed in the amendment of 2026-12-31 at the end of this record (that list supersedes the two classes above). The script runs in CI (`.github/workflows/ci.yml:290-291`).
```

### N19-3. Amendment note appended at the end of the file

```
## Amendment 2026-12-31

* The CI rule `scripts/check-string-types-text-io.sh` was removed in commit `6ae87fc0`, with its CI step. It restricted
  `String_Types.Text_IO` to the body of `Aclida.Terminal`; `String_Types` is removed by ADR-0045, so the check guarded
  nothing.
* `scripts/check-no-ada-text-io.sh` stays in CI (`.github/workflows/ci.yml:290-291`). It reports a line of a `.ads` or
  `.adb` file under `libs/*/src` that matches `with[[:space:]]+Ada\.Text_IO` or `Ada\.Text_IO\.`
  (`scripts/check-no-ada-text-io.sh:149`), so it also reports `Ada.Text_IO.Stream_IO`. It skips comment-only lines,
  and the paths that contain `/alire/cache/`, `/obj/`, `/lib/`, `/config/` or `/tests/` (lines 129-136).
* Its exemptions are three (lines 99-117, 144-186):
  1. the docgen writer `libs/docgen/src/aclida_docgen-writer.adb`, skipped as a whole file;
  2. the platform writer `libs/aclida_terminal/src/aclida-terminal-platform.adb`, where a line passes if it holds
     `Ada.Text_IO.Flush`, `.Standard_Output`, `.Standard_Error` or `.File_Type`, or is the plain
     `with Ada.Text_IO;`;
  3. the two files `libs/cli/src/aclida-cli-types-constrained-floats.adb` and
     `libs/cli/src/aclida-cli-types-constrained-fixed_point.adb`, where a line passes if it holds
     `Ada.Text_IO.Float_IO` or is the plain `with Ada.Text_IO;` (Float_IO image formatting).
* The script looks only for references to `Ada.Text_IO`. It does not look for other output calls. The native write of
  the terminal (`Write_All`, `libs/aclida_terminal/src/aclida-terminal-platform.adb:126-169`) names no `Ada.Text_IO`
  entity, so the script does not check it.
```

## 4. Questions for the human (not inserted; French, self-contained)

Contexte. Le pragma `pragma Assertion_Policy (X => Ignore)` demande au compilateur de ne pas générer les contrôles
d'exécution des aspects de type X (`Ghost`, `Pre`, `Post`, `Assert`, `Loop_Invariant`, …) dans l'unité qui le porte.
GNATprove continue de prouver ces aspects : seul l'exécution du binaire livré ne les évalue plus. Le dépôt compte
69 tels pragmas ; seuls A15 (`Ghost`, 2026-12-06) et A-U5b-10 (`Value_Slices`, 2026-12-17) sont des décisions humaines
enregistrées, et la règle 17 de `workflow/utf8-u5e/notes.md` interdit d'en ajouter sans question. L'amendement
d'ADR-0046 (rule 4, Appendix A) n'autorise que ces deux décisions. Il liste le reste comme « ouvert ». Il faut
décider de chaque groupe ci-dessous. Trois réponses possibles, toujours par couple (pragma, genre de contrôle) :
- *garder* : ajouter le couple à la colonne « Authorized » de l'Appendix A (aucun changement de code) ;
- *réduire* : changer le code pour que le contrôle puisse être actif (voir « Retirer exige du code » ci-dessous) ou
  réduire la portée du pragma ;
- *retirer* : supprimer **seulement l'association concernée** du pragma (par exemple `Post => Ignore`), pas le pragma
  entier ; le pragma n'est supprimé que lorsque sa dernière association part. Exemple : retirer `Post` de
  `aclida-os_ingress_decoding.ads:44` laisse `Ghost => Ignore` (autorisé par A15).

Sans réponse à une question : aucun pragma ne change, l'ADR est amendé avec les entrées « ouvert » telles quelles, et
aucun lot n'en ajoute.

Effet d'un retrait : la politique **englobante** s'applique de nouveau, c'est-à-dire celle des options de compilation du
projet qui compile l'unité. `libs/common/aclida_common.gpr:33` met `-gnata` (sans condition de mode de compilation) ;
`libs/cli/aclida_cli.gpr:33` et `:36` mettent `-gnata` dans les deux profils ; les projets de tests aussi
(`libs/cli/tests/common/aclida_cli_tests_common.gpr:21`) ; les projets `libs/style`, `libs/reflow` et
`libs/docgen` n'ont pas `-gnata` (recherche de `gnata` dans `libs/*/*.gpr`). Le coût d'exécution d'un retrait dépend
donc du build : dans un build `-gnata` le contrôle devient actif ; dans un build sans `-gnata` il reste désactivé (le
défaut de GNAT) et le retrait ne change rien. La règle 1 d'ADR-0046 interdit `-gnata` aux binaires livrés.

**Retirer exige du code.** Un contrat actif ne peut pas nommer une fonction `Ghost` dont la politique reste `Ignore`
(le contrat ne compilerait pas). Retirer un genre K d'un pragma qui garde `Ghost => Ignore` exige donc un changement de
code pour tout contrat de genre K de l'unité qui nomme une entité fantôme. Résultat du balayage (balayage par
script, non conservé dans le dépôt, heuristique : entités déclarées `Ghost` dans `libs/common/src` dont aucun homonyme n'est déclaré
sans `Ghost` dans une spécification ; contrats lus par expression régulière ; le décompte « contrats » compte aussi
l'association du pragma lui-même pour `Pre` et `Post`) :

| Pragma : genre | Entités fantômes nommées par un contrat de ce genre |
|---|---|
| `libs/cli/src/aclida-cli-value_slices.ads:41` : Post | Previous |
| `libs/common/src/aclida-os_ingress_decoding.adb:14` : Post | Is_Boundary, Out_At, Steps_To |
| `libs/common/src/aclida-os_ingress_decoding.adb:14` : Loop_Invariant | Is_Boundary, Steps_To |
| `libs/common/src/aclida-os_ingress_decoding.ads:44` : Post | Is_Boundary, Steps_To, Text_Before |
| `libs/common/src/aclida-os_ingress_splitting.adb:21` : Refined_Post | Args_From, Units_From |
| `libs/common/src/aclida-os_ingress_splitting.adb:21` : Loop_Invariant | Args_From, Progress, Units_From |
| `libs/common/src/aclida-os_ingress_wire.ads:29` : Post | Raw_Length |
| `libs/common/src/aclida-utf_16_walk.adb:20` : Pre | Is_Well_Formed_Prefix, Raw_From |
| `libs/common/src/aclida-utf_16_walk.adb:20` : Post | Is_Well_Formed_Prefix, Octets_From, Raw_From |
| `libs/common/src/aclida-utf_16_walk.adb:20` : Loop_Invariant | Is_Well_Formed_Prefix, Raw_From |
| `libs/common/src/aclida-utf_16_walk.ads:33` : Post | Octets_From, Raw_Length |
| `libs/common/src/aclida-utf_16_walk_provenance.ads:26` : Post | Raw_Length |
| `libs/common/src/aclida-utf_8-case_mapping.adb:11` : Loop_Invariant | Rest_Size |
| `libs/common/src/aclida-utf_8-case_mapping.ads:38` : Post | Rest_Size |
| `libs/common/src/aclida-utf_8-simple_case.adb:13` : Loop_Invariant | Prefix_Size |
| `libs/common/src/aclida-utf_8-simple_case.adb:13` : Assert | Prefix_Size |
| `libs/common/src/aclida-utf_8-simple_case.ads:38` : Post | Prefix_Size |
| `libs/common/src/aclida-utf_8_decoding.adb:17` : Pre | Decodes_Up_To, Is_Boundary, Out_At |
| `libs/common/src/aclida-utf_8_decoding.adb:17` : Post | Decodes_Up_To, Is_Boundary, Lemma_Step_Written, Out_At, Step_Written |
| `libs/common/src/aclida-utf_8_decoding.adb:17` : Loop_Invariant | Decodes_Up_To, Is_Boundary, Out_At |
| `libs/common/src/aclida-utf_8_decoding.ads:32` : Post | Decodes |
| `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19` : Pre | Count_From, Ends_With_High, Is_Aligned, Is_WTF_8_Prefix, Octets_From, Prefix_Decodes... |
| `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19` : Post | Ends_With_High, Is_Aligned, Is_WTF_8_Prefix, Octets_From, Prefix_Decodes, Prefix_Valid... |
| `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19` : Assert | Octets_From, Scalar_Unit, Scalar_Units |
| `libs/common/src/aclida-utf_8_wtf8_kernel.adb:19` : Loop_Invariant | Count_From, Ends_With_High, Is_Aligned, Is_WTF_8_Prefix, Octets_From, Prefix_Decodes... |
| `libs/common/src/aclida-utf_8_wtf8_kernel.ads:32` : Post | Decodes, Octets_From |
| `libs/common/src/aclida-utf_8_wtf8_model.adb:14` : Assert | Count_From, Scalar_Unit, Scalar_Units, Step_Unit, Step_Units, Unit_From |
| `libs/common/src/aclida-utf_8_wtf8_steps.ads:30` : Post | Is_High_Triplet, Is_Low_Triplet |
| `libs/common/src/aclida-utf_8_wtf8_unique.adb:16` : Assert | Count_From, Step_Unit, Step_Units |
| `libs/common/src/aclida-utf_8_wtf8_valid.adb:13` : Assert | Is_Accounted |
| `libs/common/src/aclida-utf_8_wtf8_validity.adb:15` : Assert | Ends_With_Atom, Is_Prefix_Of, Satisfies |

Tout couple (pragma, genre) absent de ce tableau peut être retiré sans changement de code (le balayage n'y a trouvé aucune
entité fantôme) ; son coût d'exécution reste à mesurer. Retirer `Ghost` lui-même compile et exécute les modèles
fantômes dans les builds `-gnata` ; il n'est pas couvert par le balayage et son coût n'est pas mesuré ici.

**Q1. `Ghost => Ignore` dans 40 pragmas (colonne « Open » de l'Appendix A).** Unités fantômes d'ingress OS, de
marche UTF-16, de WTF-8, de lemmes, et `Aclida.CLI.Value_Slices.Lemmas` (fichiers de `libs/common/src` et
`libs/cli/src` dont la colonne « Open » contient `Ghost`). Raison d'être : le code fantôme n'existe que pour la preuve et ne doit pas
s'exécuter.
- Garder (étendre A15 à ces unités) : coût nul à l'exécution, même justification que A15.
- Réduire : sans objet.
- Retirer : les modèles fantômes seraient compilés et exécutés ; coût et risque d'édition de liens non mesurés ici.
- Recommandation : garder.

**Q2. `Post`, `Assert`, `Loop_Invariant`, `Loop_Variant`, `Refined_Post`, `Type_Invariant => Ignore` dans 33 pragmas
(dont les 5 pragmas mixtes, où `Ghost` est déjà autorisé par A15)** (21 `Post`, 15 `Assert`, 11 `Loop_Invariant`, 8 `Loop_Variant`, 2 `Refined_Post`,
2 `Type_Invariant`). Raison d'être : les postconditions comparent des tampons entiers à leur valeur d'entrée (copie à
chaque appel), les invariants et assertions sont des aides à la preuve.
- Garder : binaire sans contrôle de ces contrats ; ils sont couverts par la preuve et les tests. Coût : une
  postcondition fausse n'est pas détectée à l'exécution.
- Réduire : garder `Ignore` pour `Loop_*` et `Assert` (aides à la preuve), mais évaluer `Post` à bas coût ; coût : un
  lot d'ingénierie par unité, avec une mesure.
- Retirer (association par association) : activer ces contrôles dans les builds `-gnata` ; coût de copie à chaque appel
  (ADR-0046, contexte), non mesuré ici ; pour les couples du tableau ci-dessus, le retrait exige d'abord un changement de
  code (le contrat nomme du code fantôme).
- Recommandation : garder `Loop_Invariant`, `Loop_Variant`, `Assert`, `Refined_Post` ; décider `Post` et
  `Type_Invariant` unité par unité.

**Q3. `Pre => Ignore` dans 4 pragmas.** Ce pragma désactive, dans l'unité, **toutes** les préconditions du corps (ou de
la spécification) : les conjoints fantômes comme les conjoints ordinaires, y compris la borne de longueur d'entrée de
`Decoded_Length`. Détail par pragma (les conjoints sont cités en note N1 de l'Appendix A ; tous les appelants sont des
unités `SPARK_Mode`, donc chaque précondition est une obligation de preuve à leurs sites d'appel) :

| Pragma | Sous-programmes dont la `Pre` est désactivée | Conjoints ordinaires | Conjoints fantômes |
|---|---|---|---|
| `aclida-utf_8_wtf8_kernel.ads:32` | `To_UTF_16` (38), `From_UTF_16` (48) ; lemmes fantômes (61, 72, 86) | `Is_WTF_8 (Raw)` ; `Units'Length <= MAX_UNITS` | aucun |
| `aclida-utf_8_wtf8_kernel.adb:19` | `Append_Step` (45-50), `Append_Unit` (134-143) | `Offset < Raw'Length`, `Result'First = 1` ; `Units'Length <= MAX_UNITS`, `Index < Units'Length`, `Result'First = 1`, `Written <= Result'Length` | `Count_From`, `Is_Aligned`, `Written_Match` ; `Octets_From`, `Prefix_Valid`, `Prefix_Decodes`, `Is_WTF_8_Prefix`, `Ends_With_High` |
| `aclida-utf_16_walk.adb:20` | `Lemma_Same_Octets` (84, lemme fantôme), `Append_Scalar` (148-154) | `Units'Length <= MAX_UNITS`, `Index < Units'Length`, `Result'First = 1`, `Written <= Result'Length` | `Raw_From`, `Is_Well_Formed_Prefix` |
| `aclida-utf_8_decoding.adb:17` | `Step_Written` (41-49) et `Lemma_Step_Written` (60-68), fantômes ; `Put_Step` (88-96) ; `Decoded_Length` (112) | `Put_Step` : `S'Length <= MAX_LENGTH`, `Offset < S'Length` ; `Decoded_Length` : `S'Length <= MAX_LENGTH` (seul conjoint) | `Put_Step` : `Is_Boundary` (2 fois), `Out_At` (3 fois), `Decodes_Up_To` |

Les appelants : le noyau WTF-8 est appelé par les enveloppes publiques de `Aclida.UTF_8.WTF_8` (qui déclarent les mêmes
`Pre`, `aclida-utf_8-wtf_8.ads:54` et `:61`), et directement par `aclida-os_ingress_wire.adb` (lignes 18 et 29) et
`aclida-utf_16_walk_provenance.adb` (ligne 17) ; `Append_Step`, `Append_Unit`, `Append_Scalar`, `Put_Step` et
`Decoded_Length` n'ont chacun qu'un appel, dans le corps de leur unité (`Decode` pour les deux derniers). Contrôle à
l'exécution sans le pragma : seulement dans les builds `-gnata` (voir ci-dessus) ; les contrôles de langage (index,
intervalle, débordement) ne dépendent pas de la politique et restent. Le commentaire du corps de
`aclida-utf_8_decoding.adb` (« la précondition ne dit que le modèle fantôme ») est vrai pour les lemmes et pour les
conjoints fantômes de `Put_Step`, faux pour `Decoded_Length` et pour les deux premiers conjoints de `Put_Step`.

- Garder (politique actuelle, pragma entier) : ces préconditions, ordinaires comprises, ne reposent que sur la preuve aux
  sites d'appel ; aucun changement de code ; coût d'exécution nul dans tous les builds ; réversible. Ajouter les quatre
  pragmas à la colonne « Authorized » pour `Pre`.
- Réduire : (a) garder `Pre => Ignore` seulement pour les sous-programmes dont la précondition mêle du fantôme, et
  rendre les conjoints ordinaires contrôlables : scinder chaque `Pre` mixte en une `Pre` ordinaire (activée) et un
  contrôle fantôme séparé (par exemple une assertion fantôme à l'appel), et sortir `Decoded_Length` du champ du pragma
  (le pragma est local à l'unité : pour exclure un sous-programme, il faut le déplacer dans une unité enfant sans
  pragma, ou borner la portée du pragma à un paquet imbriqué). Coût : un changement de code et une nouvelle preuve de
  l'unité (budget de pas, ADR-0003), un contrôle de borne de plus à chaque appel dans les builds `-gnata`, mesure à
  faire. (b) Cas à part `aclida-utf_8_decoding.adb` : seul `Decoded_Length` est purement ordinaire ; l'extraire coûte
  un petit changement de code.
- Retirer (`Pre => Ignore` ôté de l'unité, les autres associations restent) : la `Pre` redevient active dans les
  builds `-gnata`. Les contrats qui nomment du code fantôme (tableau de la section ci-dessus : `Pre` de
  `aclida-utf_8_wtf8_kernel.adb:19`, `aclida-utf_16_walk.adb:20`, `aclida-utf_8_decoding.adb:17`) ne compilent plus
  tant que `Ghost => Ignore` reste : il faut d'abord un changement de code comme en « Réduire », ou retirer aussi
  `Ghost`. Pour `aclida-utf_8_wtf8_kernel.ads:32`, aucun changement de code n'est nécessaire (aucun conjoint fantôme) ;
  coût d'exécution de `Is_WTF_8 (Raw)` (quantificateur sur toute la chaîne) non mesuré.
- Recommandation : garder pour `aclida-utf_8_wtf8_kernel.ads:32` seulement après mesure de `Is_WTF_8` ; pour les trois
  autres, garder les conjoints fantômes en `Ignore` (ils ne peuvent pas être activés sans code) et décider des conjoints
  ordinaires par un lot « réduire » ; en l'absence de réponse, le pragma entier reste en l'état dans l'arbre, marqué
  « ouvert » dans l'Appendix A.

**Q4. `Pre => Check` dans deux corps de tests** (`aclida_concrete_conditions_effects_tests.adb:352` et `:910`). Ces
pragmas n'ont probablement aucun effet (les contrôles sont générés dans l'unité de la bibliothèque, compilée avec
`-gnata`).
- Garder : sans coût, sans effet.
- Retirer : supprimer les deux lignes, puis relancer les tests.
- Recommandation : retirer (test à relancer).
