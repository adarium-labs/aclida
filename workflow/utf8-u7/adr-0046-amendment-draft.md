# ADR-0046 amendment: DRAFT for human approval (U7-5, revision 4, 2026-12-31)

Status of this file: **draft, not applied.** `docs/adr/0046-assertion-policy-for-common-sources.md` is not edited.
Everything the ADR needs is in § 2: each edit names the file, quotes the current text, and gives the replacement, so
that an approved draft is applied mechanically. § 1, § 3 and § 4 are for the reviewer and are not inserted.

Revision 3 (review r2 fixes): the site inventory is now part of the inserted text (Appendix A, edit E4), and rule 4
authorizes by the entries of that table; the wrappers of the WTF-8 kernel are described with the run-time scope of
their preconditions; "proof and tests" is used in one sense everywhere; the ADR-0019 note lists every exemption of
the script.

Revision 4 (review r4 fixes): note N1 gives one entry per subprogram whose precondition `Pre => Ignore` switches
off, with every conjunct, the declaration and Ghost policy of every ghost entity named, and the callers; § 4 no longer
holds a table of removal impact per (pragma, kind): a removal is a dedicated later lot that does its own impact
analysis.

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
  ordinary: `Raw'Length >= 6`; `Offset <= Raw'Length - 6`; and six octet tests through `Aclida.UTF_8.Octet_At`
  (`aclida-utf_8.ads:45`, not `Ghost`): the octet at `Offset` is `16#ED#`, at `Offset + 1` in `16#A0# .. 16#AF#`, at
  `Offset + 2` in `16#80# .. 16#BF#`, at `Offset + 3` is `16#ED#`, at `Offset + 4` in `16#B0# .. 16#BF#`, at
  `Offset + 5` in `16#80# .. 16#BF#`. No caller under `libs` (body: `aclida-utf_8_wtf8_kernel.adb:252`). Ghost policy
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

Contexte. Un `pragma Assertion_Policy (X => Ignore)` placé dans une unité demande au compilateur de ne pas générer les
contrôles d'exécution des aspects de genre X (`Ghost`, `Pre`, `Post`, `Assert`, `Loop_Invariant`, …) de cette unité.
GNATprove prouve toujours ces aspects ; seul le binaire ne les évalue plus. Le dépôt compte 69 tels pragmas dans
68 fichiers (Appendix A du brouillon). Deux décisions humaines seulement les couvrent : A15 (`Ghost => Ignore`,
2026-12-06) et A-U5b-10 (`Value_Slices`, 2026-12-17) ; la règle 17 de `workflow/utf8-u5e/notes.md` interdit d'en
ajouter sans question. L'amendement d'ADR-0046 (règle 4, Appendix A) n'autorise que ces deux décisions et marque le
reste « ouvert ». Chaque question ci-dessous porte sur un groupe d'entrées ouvertes, toujours par couple (pragma, genre
de contrôle). Trois réponses possibles :
- *garder* : ajouter le couple à la colonne « Authorized » de l'Appendix A. Aucun changement de code ni de preuve.
  Réversible : une décision ultérieure peut le retirer.
- *réduire* : restreindre ce que l'association désactive (par exemple, sortir un sous-programme de son champ, ou
  scinder un contrat). C'est un changement de code, fait par un lot dédié ultérieur, comme *retirer*.
- *retirer* : confier le couple à un **lot dédié ultérieur** (changement de code et nouvelle preuve), qui fait **sa
  propre analyse d'impact** avant de changer quoi que ce soit.

Règle de retrait, par couple (pragma, genre K) : on retire la seule association `K => …` ; le pragma n'est supprimé
qu'au retrait de sa dernière association. Le retrait rend au genre K, dans cette unité, la politique **englobante**,
celle des options du projet qui compile l'unité :
- sources de `libs/common/src` : `-gnata` (contrôles actifs) dans `libs/common/aclida_common.gpr:33`, projet que la
  suite de tests de `common` importe (`libs/common/tests/aclida_common_tests.gpr:1`) ; pas de `-gnata` (contrôles
  inactifs, défaut de GNAT) dans `libs/style/aclida_style.gpr`, qui compile les mêmes sources (`Source_Dirs`, lignes 14
  et 16) et fournit les objets de `common` du binaire `cli` (ADR-0046, contexte, lignes 13-16) ;
- sources de `libs/cli/src` : `-gnata` dans les deux profils de `libs/cli/aclida_cli.gpr` (lignes 33 et 36) ;
- les deux corps de tests : `-gnata` dans `libs/cli/tests/common/aclida_cli_tests_common.gpr:21`.

La règle 1 d'ADR-0046 interdit `-gnata` à tout projet dont le binaire livré embarque `libs/common/src`.

Ce brouillon **n'analyse pas** quels retraits exigent un changement de code ou de preuve, et n'affirme d'aucun couple
qu'il peut être retiré sans risque. Cette analyse est la première tâche du lot dédié. Deux faits la rendent
nécessaire : un contrat actif qui nomme une fonction fantôme ignorée ne compile pas (commentaire du dépôt,
`libs/common/src/aclida-utf_16_walk.adb:14-17`, non vérifié ici par une compilation) ; et la politique `Ghost` d'une fonction fantôme est celle du lieu de sa
déclaration, souvent une autre unité (note N1 ; SPARK RM 6.9, non vérifié ici par une compilation).

Sans réponse à une question : aucun pragma ne change, l'ADR est amendé avec les entrées « ouvert » telles quelles, et
aucun lot n'en ajoute.

**Q1. `Ghost => Ignore` dans 40 pragmas** (les lignes de l'Appendix A dont la colonne « Open » contient `Ghost` :
unités fantômes d'ingress OS, de marche UTF-16, de WTF-8, de lemmes, et `Aclida.CLI.Value_Slices.Lemmas`). Le code
fantôme (modèles, lemmes) n'existe que pour la preuve.
- Garder (étendre A15 à ces unités) : aucun changement ; le code fantôme n'est pas compilé dans le binaire ; même motif
  que A15 ; réversible.
- Retirer : lot dédié ; le code fantôme de l'unité serait compilé et, dans un build `-gnata`, exécuté ; coût non mesuré.
- Recommandation : garder.

**Q2. `Post`, `Assert`, `Loop_Invariant`, `Loop_Variant`, `Refined_Post`, `Type_Invariant => Ignore` dans 33
pragmas** (dont les 5 pragmas mixtes où `Ghost` est déjà autorisé par A15) : 21 `Post`, 15 `Assert`,
11 `Loop_Invariant`, 8 `Loop_Variant`, 2 `Refined_Post`, 2 `Type_Invariant`. Les invariants, variants et assertions
sont des aides à la preuve ; deux corps disent qu'évaluer leurs invariants rendrait la conversion quadratique
(`libs/common/src/aclida-utf_8_wtf8_kernel.adb:15-18`, `libs/common/src/aclida-utf_16_walk.adb:14-19`). Le coût des
autres n'est pas mesuré.
- Garder : aucun changement ; une violation de ces contrats n'est pas signalée à l'exécution ; ils restent couverts par
  la preuve et par les tests (règle 2) ; réversible.
- Réduire ou retirer : lot dédié par unité (par exemple, activer `Post` et garder `Loop_*` et `Assert` en `Ignore`),
  avec son analyse d'impact et une mesure du coût.
- Recommandation : garder `Loop_Invariant`, `Loop_Variant`, `Assert` et `Refined_Post` ; garder `Post` et
  `Type_Invariant` maintenant, et laisser un lot dédié en décider unité par unité, après mesure.

**Q3. `Pre => Ignore` dans 4 pragmas.** L'association désactive les préconditions spécifiées dans l'unité, conjoints
ordinaires (sans entité fantôme) compris. La note N1 de l'Appendix A donne chaque sous-programme, chaque conjoint, la
déclaration de chaque entité fantôme et chaque appel. Résumé :

| Pragma | Sous-programme (N1) | Fantôme | Appel exécutable | Conjoints ordinaires / fantômes |
|---|---|---|---|---|
| `aclida-utf_8_wtf8_kernel.ads:32` | K1 `To_UTF_16` | non | oui | 1 / 0 |
| `aclida-utf_8_wtf8_kernel.ads:32` | K2 `From_UTF_16` | non | oui | 1 / 0 |
| `aclida-utf_8_wtf8_kernel.ads:32` | K3 `Lemma_Round_Trip` | oui | aucun appel | 2 / 0 |
| `aclida-utf_8_wtf8_kernel.ads:32` | K4 `Lemma_To_UTF_16_Contract` | oui | aucun appel | 2 / 0 |
| `aclida-utf_8_wtf8_kernel.ads:32` | K5 `Lemma_Pair_Is_Not_WTF_8` | oui | aucun appel | 8 / 0 |
| `aclida-utf_8_wtf8_kernel.adb:19` | K6 `Append_Step` | non | oui | 2 / 3 |
| `aclida-utf_8_wtf8_kernel.adb:19` | K7 `Append_Unit` | non | oui | 4 / 5 |
| `aclida-utf_16_walk.adb:20` | W1 `Lemma_Same_Octets` | oui | non (appels fantômes) | 2 / 0 |
| `aclida-utf_16_walk.adb:20` | W2 `Append_Scalar` | non | oui | 4 / 2 |
| `aclida-utf_8_decoding.adb:17` | D1 `Step_Written` | oui | non (appels fantômes) | 4 / 4 |
| `aclida-utf_8_decoding.adb:17` | D2 `Lemma_Step_Written` | oui | non (appel dans une `Post` ignorée) | 4 / 4 |
| `aclida-utf_8_decoding.adb:17` | D3 `Put_Step` | non | oui | 2 / 6 |
| `aclida-utf_8_decoding.adb:17` | D4 `Decoded_Length` | non | oui | 1 / 0 |

Les préconditions des sous-programmes fantômes (K3, K4, K5, W1, D1, D2) ne sont pas évaluées tant que leur politique
`Ghost` est `Ignore`. L'association n'empêche donc une évaluation que pour K1, K2, K6, K7, W2, D3 et D4. Le commentaire
des lignes 15-16 de `aclida-utf_8_decoding.adb` (« sa précondition ne dit que le modèle fantôme ») est inexact pour
`Put_Step` (deux conjoints ordinaires) et ne nomme pas D1, D2 ni D4 ; ce brouillon ne le corrige pas (pas de code).

Les fonctions fantômes que nomment K6, K7, W2 et D3 sont **déclarées dans d'autres unités** et gardent la politique
`Ghost` de leur déclaration (SPARK RM 6.9, non vérifié ici par une compilation). Retirer `Ghost => Ignore` du pragma de l'unité de la précondition ne les rend donc pas
disponibles. Exemple : `Append_Unit` (K7) nomme `Octets_From`, déclarée fantôme dans
`libs/common/src/aclida-utf_8_wtf8_encode.ads:64-66`, sous `Ghost => Ignore` à la ligne 28 de ce fichier. Les
politiques de déclaration en jeu sont celles de `aclida-utf_8_wtf8_model.ads:32`, `aclida-utf_8_wtf8_validity.ads:33`
et `aclida-utf_8_wtf8_encode.ads:28` (K6, K7), `aclida-utf_16_walk-model.ads:23` et `aclida-utf_8_prefix_lemmas.ads:27`
(W2), `aclida-utf_8_boundaries.ads:34`, `aclida-utf_8_walk.ads:34` et `aclida-utf_8_decoded.ads:30` (D3 ; ces trois
dernières sont autorisées par A15).
- Garder (autoriser `Pre` pour les quatre pragmas) : aucun changement ; ces préconditions, conjoints ordinaires
  compris, ne reposent que sur la preuve à chaque appel (tous les appelants sont `SPARK_Mode`) ; coût d'exécution nul ;
  réversible.
- Réduire (lot dédié) : rendre contrôlables à l'exécution les conjoints ordinaires de K1, K2, K6, K7, W2, D3 et D4. Deux
  coûts distincts : (a) scinder chaque précondition mixte (K6, K7, W2, D3) et sortir les sous-programmes concernés du
  champ du pragma (le pragma vaut pour toute l'unité), puis prouver de nouveau l'unité ; (b) **en plus**, seulement si
  les conjoints fantômes doivent eux aussi être évalués : revoir les politiques de déclaration citées ci-dessus, dont
  trois relèvent d'A15, ce qui rouvrirait cette décision. Coûts non estimés ici.
- Retirer (lot dédié) : supprimer l'association `Pre => Ignore` d'un ou de plusieurs des quatre pragmas ; ce lot fait
  sa propre analyse d'impact (voir la règle de retrait ci-dessus).
- Recommandation : garder les quatre maintenant. Si des contrôles d'exécution des conjoints ordinaires sont voulus,
  ouvrir ensuite un lot dédié « réduire » limité au coût (a).

**Q4. `Pre => Check` dans deux corps de tests** (`libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352`
et `:910`). Selon la note N2 de l'Appendix A, ces pragmas ne changent pas les contrôles exécutés : la précondition est
contrôlée selon la politique du lieu où elle est spécifiée, une unité de `libs/cli` compilée avec `-gnata`. Cette
lecture n'a pas été vérifiée en retirant les pragmas.
- Garder : aucun changement ; aucun effet attendu.
- Retirer (lot dédié) : supprimer les deux lignes, puis relancer la suite de tests de `libs/cli`.
- Recommandation : retirer, dans un lot ultérieur qui relance les tests.
