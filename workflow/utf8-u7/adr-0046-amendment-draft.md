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

**N1. `Pre => Ignore`.** Four pragmas carry it: `aclida-utf_8_wtf8_kernel.ads:32`, `aclida-utf_8_wtf8_kernel.adb:19`,
`aclida-utf_16_walk.adb:20` and `aclida-utf_8_decoding.adb:17`. The spec of the WTF-8 kernel states "The
preconditions are checked by the public functions" (`aclida-utf_8_wtf8_kernel.ads`, lines 21-23). The public
functions declare the same preconditions as the kernel: `To_UTF_16` has `Pre => Is_WTF_8 (Raw)`
(`aclida-utf_8-wtf_8.ads:54`; kernel `aclida-utf_8_wtf8_kernel.ads:38`), and `From_UTF_16` has
`Pre => Units'Length <= Natural'Last / 3` (`aclida-utf_8-wtf_8.ads:61`; kernel `aclida-utf_8_wtf8_kernel.ads:48`,
bound `MAX_UNITS` at `aclida-utf_8_wtf8_encode.ads:31`). Scope of these checks: statically, each is a proof
obligation at every SPARK On call site. At run time, a precondition is evaluated only if the object of the called
subprogram was compiled with assertions. The objects of `libs/common/src` that the binaries of `style`, `reflow` and
`cli` embed are compiled without `-gnata` (rule 1), so there the wrappers evaluate nothing; the project
`libs/common/aclida_common.gpr` sets `-gnata` (line 33). The kernel also has direct callers that bypass the public
functions (`aclida-os_ingress_wire.adb:18` and `:29`, `aclida-utf_16_walk_provenance.adb:17`); for them the kernel
precondition rests on the proof at the call site alone. For `aclida-utf_8_decoding.adb`, the comment at lines 15-16
says that `Put_Step` is internal and that its precondition states the ghost model only; the parent arbitration of
`workflow/utf8-u3/notes.md` (lines 551-559) covered that pragma by A15, which is not a human decision for `Pre`.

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

### N19-2. Line 319, correct the citation of the CI step

Current text (verbatim):

```
The script runs in CI (`.github/workflows/ci.yml:16`).
```

Replacement:

```
The script runs in CI (`.github/workflows/ci.yml:290-291`).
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
décider de chaque groupe ci-dessous (garder = ajouter à la colonne « Authorized » ; réduire = changer le code ;
retirer = supprimer le pragma).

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
- Retirer : activer ces contrôles ; coût de copie à chaque appel (ADR-0046, contexte), non mesuré ici.
- Recommandation : garder `Loop_Invariant`, `Loop_Variant`, `Assert`, `Refined_Post` ; décider `Post` et
  `Type_Invariant` unité par unité.

**Q3. `Pre => Ignore` dans 4 pragmas** (`aclida-utf_8_wtf8_kernel.ads:32`, `aclida-utf_8_wtf8_kernel.adb:19`,
`aclida-utf_16_walk.adb:20`, `aclida-utf_8_decoding.adb:17`). Raison d'être : le noyau WTF-8 déclare que ses
préconditions sont vérifiées par les fonctions publiques ; mais ces fonctions ne les évaluent qu'avec `-gnata`, ce
que les binaires livrés n'ont pas, et le noyau a des appelants directs (`aclida-os_ingress_wire.adb`,
`aclida-utf_16_walk_provenance.adb`) pour lesquels seule la preuve vaut.
- Garder : accepter que ces préconditions ne reposent que sur la preuve aux sites d'appel SPARK On.
- Réduire : limiter le pragma aux sous-programmes internes (`Put_Step`) et laisser `Pre` actif ailleurs ; coût : refaire
  la preuve de l'unité et mesurer.
- Retirer : activer `Pre` ; coût de vérification à l'exécution, non mesuré.
- Recommandation : garder pour `aclida-utf_8_decoding.adb` (précondition ghost seule), décider les trois autres après
  mesure.

**Q4. `Pre => Check` dans deux corps de tests** (`aclida_concrete_conditions_effects_tests.adb:352` et `:910`). Ces
pragmas n'ont probablement aucun effet (les contrôles sont générés dans l'unité de la bibliothèque, compilée avec
`-gnata`).
- Garder : sans coût, sans effet.
- Retirer : supprimer les deux lignes, puis relancer les tests.
- Recommandation : retirer (test à relancer).
