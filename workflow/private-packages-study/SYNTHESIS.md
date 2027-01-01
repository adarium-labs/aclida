# Private packages study — synthesis

Base: main 9e089926, branch `docs/private-packages-study`. Inputs: `BRIEF.md`, `inventory.md`, `spike-report.md`
(with its Provenance column), `claude.md` (Opus 5.5), `codex.md` (gpt-6.2-astra), `review-of-claude-by-astra.md`,
`review-of-codex-by-claude.md`. Both studies got DO NOT SHIP (two P1 each). This synthesis takes their agreed
parts and applies the review findings. Where it departs from a study, it names the finding. The studies are kept
unchanged as records, and this file supersedes them.

Evidence labels: **[alr]** = measured through `alr build` (compliant); **[direct]** = measured by calling gprbuild or
gnatprove directly, against the project rule, not replayed (`spike-report.md` § Compliance note); **[code]** = read
in the repository; **[A]** = assumed.

## 1. Answer

- **Feasible: yes**, with two mechanisms that the tools enforce and that complement each other:
  - **Ada private children** are checked by the compiler, by *name hierarchy*. A unit outside the parent's subtree
    cannot `with` them [alr: A1, R2]. The project already uses this at scale: 72 of 216 specs are effectively
    hidden (67 with the keyword and 5 public descendants of private units) [code; both reviews CONFIRMED].
  - **GPR stand-alone library `Library_Interface`** is checked by gprbuild at the client's compile phase, by
    *project*. It fails with: `Unit "main" cannot import unit "pp_lib.internal": it is not part of the interfaces
    of its project` [alr: R1]. This is the closest equivalent of JPMS `exports`.
- **Neither mechanism gives JPMS qualified exports (`exports p to m`) keyed on crate identity** (both reviews, P1).
  The closest Ada equivalent is a private child of the family root `Aclida`:
  - `with`able by any `Aclida.*` unit in any crate, and by no other unit [code: `Aclida.UTF_8_Storage` is private
    and used from about 100 cli source files; the `probe-framework-only` gate].
  - Under a stand-alone library it must also be *listed* in the interface, or legitimate family crates fail too
    [alr: R2 `standard`].
  - The "family" is a name subtree, not a list of crates. A user unit named `Aclida.X` gets in [alr: R2; direct:
    C3, D13]. That hole can only be closed by policy (a reserved namespace), like Java's reserved `java.*`.
- **Convention (`*.Internal`)** is not enforced by any tool, and renaming churns traceability and proof baselines
  (`implemented_by` is keyed by unit name; `tools/proof_baseline/*.txt` are keyed by file). It stays limited to the
  units that must be public children for language reasons (the `Root_Command.Internal` shape) [code].
- **Relevant: yes, moderately.** About 60 non-API library units can be `with`ed by any client today (Astra's
  recount, § 3). From 1.0.0 on, each one becomes de facto API and constrains semver.
  - The benefit is API surface and post-1.0 freedom, not proof effort. Every `SPARK_Mode => On` unit of
    `libs/cli` is proved for 1.0 whether it is public or not (`docs/plans/2026-11-22-road-to-1.0.0.md:9-13`).
  - All reference frameworks that have a module-level mechanism use it: clap `pub(crate)`, picocli
    `module-info.java`, the commander.js and cliffy `exports` maps, Go package privacy in cobra. Convention is the
    fallback for the others: click `_` modules, optparse-applicative `Internal` modules, which stay exposed
    (`claude.md` § 5 table; citations CONFIRMED by Astra, finding 9).
- **When:** the policy now (documents only). The code after lot 2b phase 1. The lexer and parser units with
  KI-045, before T3-6a2. The list review at lot 11. Estimate **10–16 developer-days** (§ 5).

## 2. Java → Ada mapping (the human's stated intent)

| Java / JPMS | Aclida equivalent | Enforced by | Limit |
|--|--|--|--|
| module | one GPR library project = one Alire crate | — | `common` is not a library project today: `aclida_style.gpr` compiles `../common/src` (`libs/style/aclida_style.gpr:14-16`) until lot 2b X9 |
| `exports p` | unit listed in `Library_Interface` | gprbuild, client compile phase [alr: R1] | checks direct `with`s only; a client instance of a public generic whose body uses unlisted units builds, with a producer warning [alr: CL2] |
| non-exported package | unit not listed | gprbuild [alr: R1] | — |
| `exports p to m` | private child of `Aclida` **and** listed in the interface | gnat1 (name) + gprbuild (project) | recipient = `Aclida.*` namespace, not crate identity; bypass by a user `Aclida.X` unit |
| package-private | private part, body, or private child of the parent | gnat1 [alr: A1] | a public spec can name it only through `private with`, in its private part |
| `--add-exports` | scenario variable that drops the interface (white-box tests, coverage) | explicit act of the building root | it opens the library for the whole build of that root |
| reserved `java.*` | ADR statement "client units named `Aclida.*` are unsupported" | policy + negative probe | not enforceable |

The result is what the human asked for: "visible to my library, not to the user". It comes from combining the two
mechanisms plus a support ledger. The ledger is a separate, human-reviewed list of the units whose behaviour is
promised (codex.md § Executive answer). The GPR interface list is wider than the ledger: it must also contain
(a) the family-shared units that other Aclida crates `with` directly, and (b) the units that a listed spec needs
(closure).
Those extra entries are importable by a user but unsupported. Keeping them Ada-private where possible makes them
reachable only through the `Aclida.*` bypass.

## 3. Facts corrected by the reviews

| Study claim | Correction | Source |
|--|--|--|
| 67 hidden units | 72 effectively hidden | both reviews |
| 61 candidates, 20 in class A | 60 candidates (common 4, terminal 1, cli 55); bins 19 A / 12 B / 17 C / 12 D, before a semantic audit | Astra F3 |
| class A = add the keyword and re-point the tests | not keyword-only: `Aclida.CLI.Execution` (API) publicly renames `Middleware_Chain` and `Middleware_Chain.Callbacks` (`libs/cli/src/aclida-cli-execution.ads:40-41`). Every candidate needs an audit of visible renamings, subtypes, generic instances and contracts | Astra F1 (P1) |
| about 22 test lines change | 181 of the 233 test edges to non-API units come from root-level test units (`Aclida_*_Tests`, `Test_*`). They break for each unit made private unless the test moves under `Aclida.*` or goes through a seam | Claude review F4 |
| a user-only interface list keeps the family building | false: cli `private with`s storage owned by style's project (`libs/cli/src/aclida-cli-context.ads:104`). A user-only list breaks the framework's own build | Astra F2 (P1) |
| the installed client fails on `private with` (D11), VERIFIED | [direct] only. Through alr, the client builds and runs with the producer warning `Unit … is not in the interface set but it is needed by the spec of …` [alr: R3]; `alr install --prefix` installs nothing | Claude review F2 (P1) |
| the SPARK contract idiom through a private helper proves (G1) | [direct] only, not replayed; the idiom is legal and already in production code (`aclida-cli-context.ads:820`, `aclida-cli-validation.ads:419-422`) | Claude review F2 |
| 26 whole cli specs are `SPARK_Mode => Off` | textual count; includes nested Off regions | Astra F6 |
| new X5 gates needed | reuse `check-client` (`Makefile:291`) and `probe-framework-only` (`tools/gate_steps.txt:22,24`) | Claude review F3 |

## 4. SPARK, coverage, traceability

- **Proof.** Adding `private` to a unit does not change its VCs [A]. A visible contract cannot name a private
  unit. It must go through a visible query completed in the private part. This is legal and already in use
  [code], and the G1 proof of it is [direct]. Moving or renaming units changes proof-baseline keys, so the old
  and new findings are compared before any baseline update.
  - Not measured: gnatprove per crate on a stand-alone library, and a client proof of the public API that uses only
    listed units. Both are pilot items (PP-2).
- **Coverage.** gnatcov instruments the library project (`Makefile:679-689`). Its behaviour with a stand-alone
  library (buffer units, binder unit) is not measured. It is a pilot item. Coverage measured in the open mode is
  evidence for the open configuration only (Astra F5).
- **Traceability.** The keyword and the interface list rename nothing, so `--@covers`, `implemented_by`,
  `code_inventory.json` and `trace-check` keep their keys. Seams added and tests moved still go through the normal
  trace gate. Renames are avoided.
- **Off boundaries** (`docs/proof/boundaries.md`). Hiding does not change them. Ada privacy does not depend on
  SPARK mode (Astra F6).

## 5. Schedule and sub-lots

**Why after 2b phase 1:**
- KI-051 K4–K8 rework most class B/D units: handles, callbacks, identities, the argument arena
  (`workflow/ki-051-root-ownership/PLAN.md:85-90`).
- K6 rewrites the tests in 16 batches, about 24.5 d.
- Lot 2b changes crate boundaries and source ownership (X9: `common` becomes its own project;
  `workflow/lib-split-study/SYNTHESIS.md:65-69,133-140`). An interface list can only be declared per library
  project once each source directory has one owner.
- Lexer and parser types change in KI-045. Their exposure is settled there, before their proof (T3-6a2). The
  interface must be fixed before T3-4 (final proof scope), because the listed units are "the public API" of the
  client-proof criterion.

Both studies agree on this position, and Astra CONFIRMED it against `STATUS.md` and the road plan (finding 8).

| Sub-lot | Content | When | Days |
|--|--|--|--|
| PP-0 | ADR "library visibility policy": the rules of § 2, the ledger vs interface distinction, the reserved `Aclida.*` namespace, the rule for new units (born private unless a cross-hierarchy wither forces otherwise) and a reviewer checklist line | now, documents only (needs the human's go, Q1/Q2) | 1 |
| PP-1 | Fresh inventory after 2b phase 1, plus a per-unit audit: visible renamings, subtypes, generic instances, contracts, root-level test edges, family-shared direct imports, closure | after 2b phase 1 | 1.5–2 |
| PP-2 | Pilot on one library crate (2b output), alr only. Covers: interface check; generic instantiation from a client; binder/elaboration; gnatcov stmt+mcdc; per-crate proof and client proof; Alire externals propagation (does a dependency's setting reach dependents?); D9 warning as a build error | after PP-1 | 1.5–2 |
| PP-3 | `private` on the audited candidates (seams or moves under `Aclida.*` for root-level tests), the `private with` conversions, redesign of the leaks found by PP-1 | after PP-2, in parallel with the KI-045 study | 3–5 |
| PP-4 | `Library_Interface` on every library project under a per-crate scenario `closed`/`open`; extend `check-client`, the examples and `probe-framework-only` in `closed` (paired probes: an unlisted unit refused, D7; a listed private unit reachable only by an `Aclida.*` child, D13); D9 warning treated as an error | after PP-2 | 2–3 |
| PP-5 | Lexer/parser exposure once the KI-045 types are final; recheck the P4 seams | with KI-045, before T3-6a2 | 0.5–1.5 |
| PP-6 | Review of the ledger and the interface lists against the API reference pages, as the 1.0 API freeze | lot 11 | 0.5–1 |

Total **10–16 d**. Claude estimated 8–9.5 d and Codex 9–16 d. Both reviews judged the figures unsupported: test
churn and leak redesign were not counted. The range is firm only after PP-1. PP-2 is a go/no-go for the stand-alone
library: on no-go, keep Ada privacy plus the ledger for that crate, record the remaining importable units, and
skip PP-4 there (the fallback in `codex.md` § 6).

```mermaid
flowchart LR
  PP0[PP-0 policy ADR<br/>now, docs only] -.rule for new units.-> K
  K[KI-051 K3-K8] --> T313[T3-13] --> L2B[2b phase 1]
  L2B --> PP1[PP-1 re-inventory + audit] --> PP2[PP-2 SAL pilot<br/>go/no-go]
  PP2 --> PP3[PP-3 private conversions]
  PP2 --> PP4[PP-4 interface lists + gates]
  PP3 --> KI045[KI-045 impl]
  KI045 --> PP5[PP-5 lexer/parser] --> T36[T3-6a2, T3-1, T3-12, T3-9]
  PP4 --> T36
  T36 --> T34[T3-4 final proof scope] --> L11[lot 11 + PP-6 API freeze] --> L12[lot 12 publication]
```

## 6. Risks

| Risk | Mitigation |
|--|--|
| A public alias leaks an internal unit (the `Execution` renames case) | PP-1 audit; a probe through the alias |
| A stand-alone library breaks gnatcov, proof or elaboration | the PP-2 pilot is a go/no-go |
| An Alire dependency's `open` setting reaches users | PP-2 measures it; per-crate variable names, set only by root crates (tests) |
| The tests build an open configuration that differs from the shipped one | black-box gates in `closed`: examples, `check-client`, docgen, probes |
| Interface lists drift (a new unit not listed) | D9 warning as an error; examples in `closed` |
| Collision with the K6 test batches | the code starts only after 2b phase 1 |
| Evidence from [direct] runs | every [direct] case the plan depends on is replayed through alr in PP-2 |

## 7. Process record

- The first spike agent reached part of its results by calling gprbuild and gnatprove directly through helper
  scripts, around the repository hook. This is forbidden. Those scripts are kept and marked NON-COMPLIANT. R1 and
  R2 were replayed through alr. R3 was replayed only for the build tree, and the gprinstall, E and G cases were
  not replayed (`spike-report.md` § Compliance note). No conclusion of this synthesis rests on a [direct] result
  alone.
- The file `claude.md` matches the ignore rule `CLAUDE.md` (`.gitignore:44`) and was added with `git add -f`.

## 8. Questions pour l'humain (en français)

Contexte commun aux questions. Aclida est le framework CLI Ada/SPARK, avant la 1.0. Cette étude a regardé comment
cacher aux utilisateurs les paquetages internes, « comme en Java » : visibles par la lib, pas par l'utilisateur.
- Environ 60 unités internes sont aujourd'hui importables par n'importe quel client, par exemple
  `with Aclida.CLI.Middleware_Chain;` dans une application compile. Après la 1.0, chacune serait de fait une API à
  stabiliser.
- Deux mécanismes existent, tous deux appliqués par les outils :
  - le `private package` Ada, contrôlé par le compilateur selon la hiérarchie de noms ;
  - la liste `Library_Interface` d'une bibliothèque GPR autonome, contrôlée par gprbuild projet par projet.
    Une application qui importe une unité non listée échoue avec : « cannot import unit … it is not part of the
    interfaces of its project ».
- Rien n'est codé par cette étude. Tant que ces questions restent sans réponse, rien n'est bloqué : le code ne
  commence qu'après le lot 2b, qui découpe la bibliothèque en plusieurs crates.

**Q1. Quel mécanisme pour la 1.0 ?**
- **A (recommandé).** Combinaison de trois éléments :
  - `private package` pour les unités internes à une hiérarchie ;
  - `Library_Interface` sur chaque crate bibliothèque ;
  - un registre séparé, relu par toi, des unités dont le comportement est promis.

  Les unités partagées entre crates Aclida deviennent des enfants privés de `Aclida`. Elles sont listées dans
  l'interface, mais seules des unités nommées `Aclida.*` peuvent les importer. Coût : environ 10 à 16 jours au
  total (Q2). C'est réversible : une unité se rend publique plus tard sans rupture.
- **B.** `private package` seul. Coût moindre (environ 5 à 8 jours). Environ 29 unités, qui ne peuvent pas devenir
  privées pour des raisons de langage, resteraient importables. Un client peut aussi contourner en nommant son
  unité `Aclida.CLI.X`.
- **C.** `Library_Interface` seul. Les unités partagées entre crates seraient listées, donc importables par tout
  client.
- **D.** Convention `*.Internal` seule. Rien ne l'applique, et renommer casse la traçabilité (`implemented_by`)
  et les baselines de preuve.
- Avis : les deux études et les deux revues convergent vers A. Codex insiste sur le registre distinct de la liste
  GPR.

**Q2. Quand ?**
- **A (recommandé).** Par étapes :
  - maintenant : l'ADR de politique et la règle « toute nouvelle unité interne naît privée », documents seulement,
    environ 1 jour ;
  - le code après la phase 1 du lot 2b, en commençant par un pilote sur une crate ;
  - les unités lexer/parser avec KI-045 (refonte des types de capacité du lexer et du parser), avant leur preuve
    (T3-6a2) ;
  - la relecture finale des listes au lot 11, la finition de release.

  C'est compatible avec la séquence déjà acceptée : KI-051 K4-K8, T3-13, 2b, KI-045, lots de preuve T3.
- **B.** Tout à la finition de release, après les lots de preuve. Cela risque de changer la surface publique après
  la preuve finale (T3-4).
- **C.** Tout de suite, avant K4. Double travail : KI-051 K4-K6 refont justement les handles, les callbacks et
  les tests (K6 : environ 24,5 jours).
- Avis : Claude et Codex recommandent A ; Astra l'a vérifié contre `STATUS.md` et le plan 1.0.

**Q3. Comment les tests atteignent-ils les unités cachées ?**

Aujourd'hui, les tests AUnit importent 97 unités non-API, par 233 liens. Une liste `Library_Interface` les
refuserait tous.
- **A (recommandé).** Une variable de scénario par crate : `closed` par défaut, `open` pour les tests en boîte
  blanche et la couverture. C'est l'équivalent de `--add-exports` en Java. En complément, des gates en `closed` :
  exemples, `check-client`, docgen et sondes négatives. Limite : les tests boîte blanche compilent une
  configuration différente de celle livrée, d'où ces gates.
- **B.** Un projet de test qui étend la bibliothèque et redéclare son interface. Cela n'a pas été rejoué via alr.
  Dans une chaîne de plusieurs projets, il faudrait `extends all`.
- **C.** Les tests recompilent eux-mêmes les sources de la bibliothèque. On obtient une seconde copie, ce qui est
  mauvais pour gnatcov.
- Avis : Claude recommande A ; Codex recommande B avec un test d'installation. Le relecteur de Codex a signalé
  que B n'est pas rejoué et que A manque dans son étude. Le pilote (PP-2) mesure A.

**Q4. Distribution visée à la 1.0 : Alire seulement, ou aussi une installation `gprinstall` (paquets système) ?**
- **A (recommandé).** Alire seulement, c'est-à-dire une compilation depuis les sources. Le défaut qui casserait une
  installation est attrapé sans installer : l'avertissement « not in the interface set but it is needed by »
  devient une erreur de build. Pas de coût en plus.
- **B.** Alire plus `gprinstall`. Il faut alors une liste d'interface complète pour la clôture et un test client
  sur un préfixe installé propre. Coût : environ 1 à 2 jours, plus un gate. Le mode d'échec n'a été observé qu'en
  appelant gprbuild directement, pas via alr.
- Avis : Codex voulait exiger les deux distributions ; son relecteur a montré que cela reposait sur des mesures
  non rejouées. A reste réversible : B peut s'ajouter après la 1.0.

**Q5. Espace de noms réservé**

Un client peut contourner la protection des enfants privés en nommant sa propre unité `Aclida.X`. Faut-il que
l'ADR déclare ces unités « non supportées », comme Java réserve `java.*` ?
- **A (recommandé).** Oui, avec une sonde de gate qui montre le contournement résiduel. Le but est de documenter
  le contournement, pas de l'empêcher.
- **B.** Aucune déclaration.
- Avis : les deux revues demandent de présenter ce contournement comme la limite réelle de la « visibilité
  famille ».

**Q6. docgen (l'outil aclida-doc) importe l'unité interne `Aclida.CLI.Diagnostics.Rendering` pour écrire ses
diagnostics sur stderr (`libs/docgen/src/aclida_docgen-options.adb:612,618`). Que faire ?**
- **A (recommandé).** Une opération publique étroite, par exemple « émettre un diagnostic sur stderr », ajoutée à
  l'API supportée. Elle serait décidée pendant le lot 2b, qui refond déjà l'API de présentation.
- **B.** Lister `Diagnostics.Rendering` dans l'interface comme unité de famille non supportée. Coût nul, mais la
  surface importable augmente d'autant.
- **C.** Renommer la racine de docgen en `Aclida.Docgen.*`, pour qu'il entre dans la « famille ». Cela fait du
  travail de renommage dans les 19 unités de docgen et dans leur traçabilité.
- Avis : Codex recommande A. Le relecteur de Codex a proposé C comme option manquante.
