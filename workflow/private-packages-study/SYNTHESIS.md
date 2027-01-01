# Private packages study — synthesis (r2)

Base: main 9e089926, branch `docs/private-packages-study`. Inputs: `BRIEF.md`, `inventory.md`, `spike-report.md`
(with its Provenance column), `claude.md` (Opus 5.5), `codex.md` (gpt-6.2-astra), `review-of-claude-by-astra.md`,
`review-of-codex-by-claude.md`, `review-of-synthesis-by-astra-r1.md` (final review, round 1: DO NOT SHIP, three P1s,
all applied in this r2). The two studies each got DO NOT SHIP (two P1 each). This synthesis keeps their agreed
parts and applies the review findings, naming the finding wherever it departs from a study. The studies stay
unchanged as records.

Evidence labels:
- **[alr-r]**: replayed through `alr build` under the rule (spike-report § Compliance note: R1, R2, R3 build tree);
- **[alr-o]**: an original run through alr (spike-report Provenance "via alr (original)", e.g. A1, C3; the
  Claude spike CL1–CL4, `claude.md` § 3.4);
- **[direct]**: gprbuild or gnatprove called directly, against the project rule, not replayed (D10–D13, E1, E2,
  B1–B8, G1, G2);
- **[code]**: read in the repository;
- **[A]**: assumption or proposal.

No conclusion below rests on a [direct] result alone.

## 1. Answer

- **Feasible: yes.** Two mechanisms are enforced by the tools, and they are independent checks that complement
  each other.
  - **Ada private children: gnat1 checks them by name hierarchy.** Only the parent's subtree can name a private
    child:
    - the bodies of that subtree;
    - its private descendants;
    - the private part of its public descendants, through `private with`.

    Any other unit is refused (RM 10.1.2(8-11), 10.1.1(11-12), 8.1) [code: `check_framework_only.sh:12-15,56-58`,
    the negative probe in the closing line; alr-o: A1]. The project already relies on this: 72 of 216 specs are
    effectively hidden, 67 with the keyword plus 5 public descendants of private units (both reviews CONFIRMED).
  - **GPR stand-alone library `Library_Interface`: gprbuild checks it by project, at the client's compile
    phase.** The message is `Unit "main" cannot import unit "pp_lib.internal": it is not part of the interfaces of
    its project` [alr-r: R1]. It checks direct `with`s only. This is the closest equivalent of JPMS `exports`.
  - **The two checks are independent** (final review P1-1):
    - opening the GPR interface does not lift Ada privacy;
    - listing a private unit does not make it nameable outside its subtree.
- **Neither mechanism gives JPMS qualified exports (`exports p to m`) keyed on crate identity** (both reviews, P1).
  - **The closest:** a private child of the family root `Aclida`, listed in the producer's interface. Any `Aclida.*`
    unit, in any crate, can name it; a root outside `Aclida` cannot.
  - **In production already:** `Aclida.UTF_8_Storage` is private (`libs/common/src/aclida-utf_8_storage.ads:30`)
    and named from about 100 cli source files, 60 of them with a standalone with-clause line [code].
  - **The list matters too:** under a stand-alone library, an unlisted unit is refused even to a legitimate
    descendant in another project [alr-r: R2].
  - **The limit:** the "family" is a name subtree, not a set of crates. A user unit named `Aclida.X` gets in
    [alr-r: R2; alr-o: C3]. Only policy closes this, in the way Java reserves `java.*`.
- **Convention (`*.Internal`).** No tool enforces it. Renaming churns the keys of `implemented_by` (by unit name)
  and of `tools/proof_baseline/*.txt` (by file).
  - It stays limited to units that must be public children for language reasons:
    `libs/cli/src/aclida-cli-commands-root_command-internal.ads:8-13` [code].
- **Relevant: yes, moderately.**
  - **Today:** about 60 non-API library units can be `with`ed by any client (§ 3). From 1.0.0 on, each one is de
    facto API and constrains semver.
  - **Benefit:** a smaller supported surface and freedom after 1.0.
  - **Not a proof saving:** 1.0.0 requires 0 unproved checks on all `SPARK_Mode => On` code of `libs/cli`, public
    or not, plus a proved client call of the public API with string literals
    (`docs/plans/2026-11-22-road-to-1.0.0.md:9-13`).
- **When:**
  - now: the policy, documents only;
  - the code after lot 2b phase 1, starting with a pilot that ends in a go/no-go;
  - the lexer and parser units with KI-045, before T3-6a2;
  - the ledger review as part of release finishing (lot 11, proposal).
  - Estimate: **10–15.5 developer-days** (§ 5).

## 2. Java → Ada mapping (the human's stated intent)

| Java / JPMS | Aclida equivalent | Enforced by | Limit |
|--|--|--|--|
| module | one GPR library project = one Alire crate | — | today `aclida_style.gpr` compiles `../common/src` (`libs/style/aclida_style.gpr:14-16`); lot 2b X9 gives each source directory one owning project (`workflow/lib-split-study/SYNTHESIS.md:69,137`) |
| `exports p` | unit listed in `Library_Interface` | gprbuild [alr-r: R1] | direct `with`s only; a client instance of a public generic whose body uses unlisted units builds, with a producer warning [alr-o: CL2] |
| non-exported package | unit not listed | gprbuild [alr-r: R1] | — |
| `exports p to m` | private child of `Aclida`, listed | gnat1 (name) + gprbuild (project) | recipient = `Aclida.*` namespace, not a crate; bypass by a user `Aclida.X` unit |
| package-private | private part, body, or private child of the parent | gnat1 | a public spec names it only via `private with`, in its private part |
| `--add-exports` | scenario value that drops the interface (white-box builds) | explicit act of the root crate | opens the producer for that whole build; Ada privacy unchanged |
| reserved `java.*` | ADR statement "client units named `Aclida.*` are unsupported" | policy + probe | not enforceable |

"Visible to my library, not to the user" is obtained by combining both mechanisms with a **support ledger**. The
ledger is a human-reviewed list of the units whose behaviour is promised (codex.md § Executive answer).

The GPR list is wider than the ledger. It must also contain:
- (a) the family-shared units that other Aclida crates `with` directly. For example, cli `private with`s storage
  owned by style's project (`libs/cli/src/aclida-cli-context.ads:104`), so a user-only list would break the
  framework's own build (Astra P1 on claude.md);
- (b) the units that a listed spec needs (the closure).

These extra entries are importable by a user but not supported. Keeping them Ada-private where possible leaves
only the `Aclida.*` bypass.

**The support promise and the 1.0 client-proof criterion use the ledger, not the GPR list** (final review P1-3).

## 3. Inventory (BRIEF 1) and facts corrected by the reviews

The inventory's U / X / H / T status is a proxy:
- **U**: seen in the guide or the examples;
- **X**: withed outside its parent hierarchy;
- **H**: confined to its hierarchy;
- **T**: test exposure or a seam hint.

It is not a settled API (`inventory.md:19-25`).

| Crate | specs | U | X | H | T | effectively hidden | remaining candidates (A/B/C/D) |
|--|--:|--:|--:|--:|--:|--:|--|
| common | 54 | 10 | 4 | 38 | 2 | 40 | 2/1/0/1 |
| cli | 137 | 51 | 28 | 27 | 31 | 31 | 16/11/17/11 |
| style | 2 | 1 | 0 | 1 | 0 | 1 | 0 |
| reflow | 1 | 1 | 0 | 0 | 0 | 0 | 0 |
| layout | 1 | 0 | 0 | 1 | 0 | 0 | root only |
| aclida_terminal | 2 | 1 | 0 | 0 | 1 | 0 | 1/0/0/0 |
| docgen (executable, not a library) | 19 | 0 | 6 | 4 | 9 | 0 | out of scope |

Sources: `inventory.md:29-41,297-311`; effectively hidden and A/B/C/D from `review-of-claude-by-astra.md` finding 3.

Candidate bins, by direct edges only and before the semantic audit:
- **A**: only in-hierarchy withers;
- **B**: withed in the visible part of a public spec of the same hierarchy;
- **C**: out-of-hierarchy withers in bodies or through `private with`; some of these can be moved under a common
  parent;
- **D**: withed in the visible part of an out-of-hierarchy public spec.

Other consumers:
- **Examples:** they import 50 units, none of them private.
- **docgen:** it imports 17 units of other crates, and 1 of them is non-API (`Aclida.CLI.Diagnostics.Rendering`,
  `libs/docgen/src/aclida_docgen-options.adb:47,612,618`).
- **The P4 seam:** the lexer and parser keep their string entry points in their private parts. Test-owned children
  of the **public** `Lexer` and `Parser` expose them to the tests
  (`libs/cli/tests/src/aclida-cli-parsing-lexer-test_seam.ads:13-32`; `inventory.md:313-324`).

| Study claim | Correction | Source |
|--|--|--|
| 67 hidden | 72 effectively hidden | both reviews |
| 61 candidates, 20 in A | 60 candidates (table above) | Astra F3 |
| class A = add the keyword and fix the tests | not keyword-only: `Aclida.CLI.Execution` (API) publicly renames `Middleware_Chain` and `Middleware_Chain.Callbacks` and exposes types and `Proceed` through them (`libs/cli/src/aclida-cli-execution.ads:19,40-41,80-84`). Every candidate needs an audit of visible renamings, subtypes, generic instances and contracts | Astra F1 (P1) |
| about 22 test lines, or "all 233 edges break" | the 97 units / 233 edges are inventory inputs, not failing tests. They include docgen tests importing docgen, a negative fixture and legal descendant bodies (`inventory.md:395,424-438`). Real churn is counted in PP-1, per positive test file, owning project, exact parent and scenario | Claude review F4; final review P1-1 |
| a user-only interface list keeps the family building | false (§ 2 (a)) | Astra F2 (P1) |
| installed client fails on `private with` (D11), VERIFIED | [direct] only. Through alr the client builds and runs, with the producer warning `Unit … is not in the interface set but it is needed by the spec of …` [alr-r: R3]; `alr install --prefix` installs nothing | Claude review F2 (P1) |
| SPARK idiom through a private helper proves (G1) | [direct] only. The idiom is legal and in production: a private completion in `libs/cli/src/aclida-cli-validation.ads:105,426-427` | Claude review F2; final review F8 |
| 26 whole cli specs Off | textual count, nested Off regions included | Astra F6 |
| new client gates needed | reuse `check-client` (`Makefile:291-292`) and `probe-framework-only` (`tools/gate_steps.txt:22,24`) | Claude review F3 |

## 4. SPARK, flow, coverage, traceability (BRIEF 4)

- **Proof.**
  - Adding `private` to a unit is not expected to change its VCs [A].
  - A visible contract cannot name a private unit. It goes through a visible query completed in the private part:
    legal, and already in use [code].
  - Moves or renames change the proof-baseline keys. Old and new findings are compared before any baseline
    update.
  - Stable names mean stable keys, not identical VCs, flow results or findings. The normal gates still run on the
    real diff.
- **Flow and GNAT 16.1 limits.**
  - The known limit today is the expansion defect that forces a nested Off package in `Context`
    (`libs/cli/src/aclida-cli-context.ads:794-798`, A-T2-4). It is independent of privacy.
  - The historical limited-view diagnostics (`docs/plans/2026-10-31-track3-spark-prep.md:42,448-450`) concern
    limited `with`, not `private with` nor stand-alone libraries.
  - Flow on a stand-alone library is not measured; it is a pilot oracle.
- **Coverage.** gnatcov instruments the library project, then builds the instrumented sources
  (`Makefile:679-689`).
  - Its behaviour with a stand-alone library is not measured; it is a pilot oracle.
  - Coverage measured in the open configuration is evidence for that configuration only.
- **Traceability.** Neither the keyword nor the interface list renames anything, so `--@covers`, `implemented_by`,
  `code_inventory.json` and `trace-check` keep their keys. Added seams and moved tests go through the normal trace
  gate.
- **Off boundaries** (`docs/proof/boundaries.md`): unchanged. Ada privacy does not depend on SPARK mode.

## 5. Schedule and sub-lots (BRIEF 6)

Accepted sequence (Astra CONFIRMED against `STATUS.md:108-109,158-161` and the road plan `:44-55,64-77`):
1. KI-051 K3–K8;
2. T3-13;
3. lot 2b phase 1;
4. KI-045 study and implementation;
5. T3-6a2, T3-1, T3-12 and T3-9 (T3-9 may move earlier);
6. T3-4;
7. lots 11 and 12.

Why the code waits for 2b phase 1:
- **KI-051 K4–K6** rework most B/D units: handles, callbacks, identities and the argument arena. K6 rewrites the
  tests in 16 batches, about 24.5 d (`workflow/ki-051-root-ownership/PLAN.md:85-90`).
- **Lot 2b** changes crate boundaries and source ownership.
- **Lexer and parser** types change in KI-045. Their exposure is settled there, before T3-6a2.
- **Before T3-4:** the ledger and the interface lists are final before T3-4. That way the string-literal client
  proof runs against the final closed surface.

Codex placed its pilot *during* 2b (`codex.md:83-86`). This synthesis places it just after 2b phase 1, so that it
runs on the final crate shapes.

| Sub-lot | Content | When | Days |
|--|--|--|--|
| PP-0 | ADR "library visibility policy": § 2 rules, ledger vs GPR list, reserved `Aclida.*` namespace, rule for new units (born private unless a cross-hierarchy wither forces otherwise), reviewer checklist line | now, documents only, after Q1/Q2 | 1 |
| PP-1 | fresh inventory after 2b phase 1 + per-unit audit: visible renamings, subtypes, generic instances, contracts, family-shared direct imports, closure; positive test files affected, per owning project, exact parent and scenario, with one seam migration prototyped | after 2b phase 1 | 1.5–2 |
| PP-2 | pilot on one library crate, with one oracle per question (below); go/no-go | after PP-1, after Q3/Q4 | 1.5–2 |
| PP-3 | `private` on the audited candidates (seams on the P4 pattern, or moves), `private with` conversions, redesign of the leaks found | after PP-2; may overlap the KI-045 study | 3–5 |
| PP-4 | `Library_Interface` per library under a per-crate scenario `closed`/`open`; `check-client`, the examples, docgen and `probe-framework-only` in `closed` (an unrelated root refused; a descendant refused when the unit is unlisted and accepted when listed, the R2 pair; the `Execution` alias probe); D9 warning as a build error. Lists final only after PP-5 | after PP-2, alongside PP-3 | 2–3 |
| PP-5 | lexer/parser exposure once the KI-045 types are final; P4 seams rechecked | with KI-045, before T3-6a2 | 0.5–1.5 |
| PP-6 | ledger and lists reviewed against the API reference pages (proposed as the 1.0 API review) | lot 11 | 0.5–1 |

Total **10–15.5 d**. Q4-B would add 1–2 d.
- Claude estimated 8–9.5 d and Codex 9–16 d. Both reviews found the figures unsupported: test churn and leak
  redesign were not counted. The range becomes firm after PP-1.
- **PP-2 oracles**, each with its own pass condition:
  - **(a) Build.** `alr build` of the pilot crate and of a dependent family crate. An unrelated client is refused;
    descendant clients behave as the R2 pair says.
  - **(b) Proof.** `tools/prove.sh <crate>` (it runs the prover through Alire, `tools/prove.sh:1038,1133`), then
    `gmake prove-diff` against the baseline.
  - **(c) Flow.** The `flow` gate step.
  - **(d) Coverage.** `gmake all-coverage` / `check-coverage` on the crate, in a named configuration.
  - **(e) Client proof.** The string-literal client of the ledger API against the closed project.
  - **(f) Alire externals.** Does a dependency's scenario value reach its dependents?
  - **(g) Install.** A clean-prefix installed-client gate, only if Q4-B is chosen.
  - If an oracle cannot run under the project rules, its verdict stays "unknown" and the fallback applies.
- **Fallback on no-go:** keep Ada privacy plus the ledger for that crate, record its remaining importable units,
  and skip PP-4 there (`codex.md` § 6).

```mermaid
flowchart LR
  PP0[PP-0 policy ADR<br/>now, docs only] -.rule for new units.-> K
  K[KI-051 K3-K8] --> T313[T3-13] --> L2B[2b phase 1]
  L2B --> PP1[PP-1 re-inventory + audit] --> PP2[PP-2 pilot<br/>go/no-go]
  PP2 --> PP3[PP-3 private conversions]
  PP2 --> PP4[PP-4 interface lists + gates]
  PP3 --> KI045[KI-045 impl]
  KI045 --> PP5[PP-5 lexer/parser]
  PP5 --> PP4F[PP-4 lists final]
  PP4 --> PP4F
  PP4F --> T36[T3-6a2, T3-1, T3-12, T3-9]
  T36 --> T34[T3-4 final proof scope] --> L11[lot 11 + PP-6] --> L12[lot 12 publication]
```

## 6. Relevance and practice of the reference frameworks (BRIEF 5)

Citations were checked by Astra (finding 9 on claude.md), under `existing/frameworks/`:
- **clap:** private modules plus `pub(crate)` (`clap/clap_builder/src/lib.rs:44-46`); a public item hidden from
  the docs with `#[doc(hidden)]` (`clap/clap_builder/src/macros.rs:164-166`).
- **picocli:** JPMS `module-info.java` exporting only `picocli` (`picocli/src/main/java9/module-info.java:79-80`).
- **commander.js:** an `exports` map (`commander.js/package.json:42-47`). **oclif**, in the same ecosystem, declares
  only a `main` entry (`oclif/package.json:86`).
- **cliffy:** `exports` maps (`cliffy/command/deno.json:4-17`) and a separately published internal package.
- **cobra:** lower-case, package-private identifiers (`cobra/args.go:28`).
- **click:** underscore modules (`click/src/click/_termui_impl.py:22-26`).
- **optparse-applicative:** deliberately exposes its `Internal` modules
  (`optparse-applicative/optparse-applicative.cabal:94-110`).

So practice varies even within one ecosystem. Most frameworks that have a module-level mechanism use it for their
own internals, but this is not universal.

The costs and risks for Aclida:

| Risk | Mitigation |
|--|--|
| a public alias leaks an internal unit (`Execution` renames) | PP-1 audit; alias probe in PP-4 |
| the stand-alone library breaks gnatcov, proof, flow or elaboration | PP-2 oracles; go/no-go |
| an Alire dependency's `open` reaches users | PP-2 oracle (f); per-crate variable names, set only by root crates (tests) |
| white-box tests build an open configuration, not the shipped one | black-box gates in `closed`: examples, `check-client`, docgen, probes |
| interface lists drift (a new unit not listed) | D9 warning as an error (it catches a listed spec's missing dependency, not an omitted new API unit: PP-6 review); examples in `closed` |
| collision with the K6 test batches | the code starts after 2b phase 1 |

## 7. Process record

- **Hook bypass.** The first spike agent obtained part of its results by calling gprbuild and gnatprove directly
  through helper scripts, around the repository hook. This is forbidden. The scripts are kept and marked
  NON-COMPLIANT.
  - Replayed through alr: R1, R2, and R3 for the build tree only.
  - Not replayed: the gprinstall, E, B and G cases (`spike-report.md` § Compliance note).
- **Ignore rule.** `claude.md` matches the ignore rule `CLAUDE.md` (`.gitignore:44`), so it was staged with a
  forced add.

## 8. Questions pour l'humain (en français)

**Contexte commun**
- Aclida est le framework CLI Ada/SPARK, avant la 1.0. Cette étude a cherché comment cacher aux utilisateurs les
  paquetages internes, « comme en Java » : visibles par la lib, invisibles pour l'utilisateur.
- Aujourd'hui, environ 60 unités internes sont importables par n'importe quelle application. Par exemple,
  `with Aclida.CLI.Middleware_Chain;` compile dans une application. Après la 1.0, chacune de ces unités serait de
  fait une API à stabiliser.
- Deux contrôles, indépendants l'un de l'autre, sont appliqués par les outils :
  - **le `private package` Ada**, vérifié par le compilateur selon la hiérarchie des noms. Une unité privée
    `Aclida.CLI.X` n'est nommable que par les unités `Aclida.CLI.*` ;
  - **la liste `Library_Interface`** d'une bibliothèque GPR autonome, vérifiée par gprbuild projet par projet. Une
    application qui importe une unité non listée échoue avec « cannot import unit … it is not part of the
    interfaces of its project ».
- Rien n'est codé par cette étude.
- **Échéances des réponses :**
  - Q1 et Q2 : l'ADR de politique (environ 1 jour, documents) n'attend qu'elles ;
  - Q6 : avant la fin du lot 2b, qui découpe la bibliothèque en plusieurs crates ;
  - Q3 et Q4 : avant le pilote, juste après 2b ;
  - Q5 : avec l'ADR.
- **Sans réponse :** rien ne bloque avant 2b. L'ADR reste en attente, et le lot KI-051 en cours continue sans
  effet.

**Q1. Quel mécanisme pour la 1.0 ?**
- **A (recommandé).** Une combinaison de trois éléments :
  - `private package` pour les unités internes à une hiérarchie ;
  - `Library_Interface` sur chaque crate bibliothèque ;
  - un registre, relu par toi, des unités dont le comportement est promis (c'est ce registre qui définit l'API
    publique, pas la liste GPR).

  Les unités partagées entre crates Aclida deviennent des enfants privés de `Aclida` et sont listées.
  - **Limite :** seules des unités nommées `Aclida.*` peuvent importer ces unités partagées, et un utilisateur qui
    nomme son unité `Aclida.X` y accède (voir Q5).
  - **Coût :** 10 à 15,5 jours au total.
  - **Réversibilité :** rendre une unité publique plus tard ne casse rien, même après la 1.0.
- **B.** `private package` seul.
  - **Coût :** plus faible, estimé grossièrement à 5 à 8 jours.
  - **Reste exposé :** les unités qui ne peuvent pas devenir privées, c'est-à-dire celles que nomment des specs
    publiques hors de leur hiérarchie (estimation provisoire : 12 à 29, à compter en PP-1), ainsi que le
    contournement `Aclida.CLI.X`.
  - **Réversibilité :** on peut ajouter `Library_Interface` après la 1.0, mais les unités restées importables
    seront déjà de l'API de fait.
- **C.** `Library_Interface` seul.
  - **Coût :** environ 6 à 9 jours.
  - **Reste exposé :** les unités partagées entre crates sont listées, donc importables par tout client, et
    aucune hiérarchie ne les protège.
  - **Réversibilité :** on peut ajouter les `private` plus tard, sans rupture.
- **D.** Convention `*.Internal` seule.
  - **Efficacité :** nulle, aucun outil ne l'applique.
  - **Coût :** le renommage casse la traçabilité (`implemented_by`) et les clés des baselines de preuve.
- **Avis :** les deux études et les deux revues convergent sur A. Codex insiste sur le registre distinct de la
  liste GPR.

**Q2. Quand ?**
- **A (recommandé).** En quatre temps :
  1. maintenant : l'ADR et la règle « toute nouvelle unité interne naît privée » (documents) ;
  2. le code après la phase 1 du lot 2b, en commençant par un pilote sur une crate qui décide go/no-go ;
  3. les unités lexer/parser avec KI-045, la refonte des types de capacité du lexer et du parser, avant leur
     preuve formelle ;
  4. la relecture finale du registre à la finition de release (lot 11).

  Cette option respecte l'ordre déjà accepté : fin de KI-051 (propriété de la racine), T3-13, 2b, KI-045, lots
  de preuve, portée de preuve finale (T3-4), release. Elle est réversible : le calendrier peut glisser sans
  reprise.
- **B.** Tout à la finition de release, après les lots de preuve.
  - **Coût :** le même, mais la surface publique changerait après la preuve finale, et certaines preuves seraient
    à refaire.
- **C.** Tout de suite, avant la suite de KI-051.
  - **Coût :** double travail. KI-051 refait les handles, les callbacks et les tests : environ 24,5 jours de
    réécriture de tests, et les fichiers touchés entreraient en conflit.
- **Avis :** Claude et Codex recommandent A (Codex voulait le pilote pendant 2b plutôt que juste après). Astra a
  vérifié l'ordre dans `STATUS.md` et le plan 1.0.

**Q3. Comment les tests boîte blanche atteignent-ils les unités cachées ?**

Deux règles s'appliquent ensemble :
- **Ada :** un test ne peut nommer une unité privée que s'il est lui-même dans la hiérarchie de son parent.
  Aujourd'hui, on y arrive par des « seams » : des enfants, propres aux tests, d'un paquetage **public**. Le lexer
  en est l'exemple : `Aclida.CLI.Parsing.Lexer.Test_Seam` expose les points d'entrée privés du lexer.
- **GPR :** une bibliothèque `closed` refuse aussi, aux projets de test, les unités non listées.

L'inventaire compte 233 imports de test vers 97 unités non-API. Le nombre réel de fichiers de test à changer sera
compté au pilote.
- **A (recommandé).**
  - **Mécanisme :** une variable de scénario par crate, `closed` par défaut, `open` pour les tests boîte blanche
    et la couverture (l'équivalent de `--add-exports` en Java). `open` lève la seule règle GPR. La règle Ada reste,
    et les seams restent nécessaires.
  - **Gates complémentaires en `closed` :** exemples, `check-client`, docgen et sondes.
  - **Coût :** inclus dans PP-4.
  - **Limite :** les tests boîte blanche compilent une configuration différente de celle livrée, d'où ces gates.
  - **Réversibilité :** totale.
- **B.** Un projet de test qui étend la bibliothèque (`extends`) et redéclare son interface.
  - **Non vérifié :** pas rejoué via alr, et le comportement dans une chaîne de plusieurs projets n'est pas testé.
  - **Coût :** 1 à 2 jours de plus pour le valider.
- **C.** Les tests recompilent eux-mêmes les sources de la bibliothèque.
  - **Non vérifié :** pas rejoué via alr.
  - **Inconvénient :** une seconde copie de la bibliothèque, qui se marie mal avec l'instrumentation gnatcov par
    projet.
- **Avis :** Claude recommande A. Codex recommande B avec un test d'installation ; son relecteur a signalé que B
  n'était pas rejoué et que A manquait.

**Q4. Distribution visée à la 1.0 : Alire seulement, ou aussi une installation `gprinstall` (paquets système) ?**
- **A (recommandé).** Alire seulement, c'est-à-dire une compilation depuis les sources.
  - L'avertissement du producteur « not in the interface set but it is needed by » devient une erreur de build.
    Il attrape le cas connu qui casse une installation (une dépendance manquante d'une spec listée), sans installer.
  - **Coût :** nul.
  - **Réversibilité :** B peut s'ajouter après la 1.0.
- **B.** Alire plus `gprinstall`.
  - **Ce qu'il faut en plus :** une liste complète pour la clôture et un gate client sur un préfixe installé
    propre.
  - **Coût :** 1 à 2 jours, plus un gate.
  - **Preuve du problème :** le mode d'échec n'a été observé qu'en appelant gprbuild directement, pas via alr.
- **Avis :** Codex demande un pilote d'installation et lie le support à la liste des distributions revendiquées,
  ce qui revient à A si seule Alire est revendiquée. Claude recommande A ou une liste complète.

**Q5. Espace de noms réservé**

Un utilisateur peut contourner la protection des enfants privés en nommant sa propre unité `Aclida.X`, ou
`Aclida.CLI.X` pour les unités privées de `Aclida.CLI`. Faut-il que l'ADR déclare ces unités « non supportées »,
comme Java réserve `java.*` ?
- **A (recommandé).** Oui, avec une sonde de gate qui montre ce contournement résiduel. Le contournement est
  documenté, pas empêché.
  - **Coût :** moins d'une demi-journée, dans PP-0 et PP-4.
  - **Réversibilité :** retirer la déclaration plus tard ne casse rien.
- **B.** Aucune déclaration.
  - **Conséquence :** un utilisateur qui passe par ce contournement pourra réclamer la compatibilité des unités
    internes qu'il atteint ; tout changement interne devient alors discutable au regard de semver.
- **Avis :** les deux revues demandent de présenter ce contournement comme la limite réelle de la « visibilité
  famille ».

**Q6. docgen et l'unité interne `Aclida.CLI.Diagnostics.Rendering`**

docgen (l'outil aclida-doc, une crate à part dont les unités sont nommées `Aclida_Docgen.*`) importe cette unité
interne pour écrire ses diagnostics sur stderr, à deux endroits (`libs/docgen/src/aclida_docgen-options.adb:612,618`).
Que faire ?
- **A (recommandé).** Une opération publique étroite (« émettre un diagnostic sur stderr ») ajoutée au registre de
  l'API.
  - **Quand :** décidée pendant le lot 2b, qui refond déjà l'API de présentation.
  - **Coût :** environ une demi-journée.
  - **Réversibilité :** après la 1.0, cette opération devient une API promise.
- **B.** Lister `Diagnostics.Rendering` dans l'interface comme unité de famille non supportée.
  - **Coût :** nul.
  - **Inconvénient :** l'unité reste publique en Ada, donc importable par n'importe qui.
- **C.** Faire entrer docgen dans la « famille ». Il faut deux choses à la fois :
  - déplacer l'opération de rendu dans un enfant privé direct de `Aclida`, côté cli ;
  - renommer la racine de docgen en `Aclida.Docgen.*`, côté docgen.

  **Coût :** environ 1,5 à 2,5 jours, pour le renommage des unités de docgen, de leurs tests et de leur
  traçabilité.
- **Avis :** Codex recommande A ; le relecteur de Codex a proposé C.
