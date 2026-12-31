# utf8-u7 — rapport de lot (brouillon)

Branche `feat/utf8-u7-closing`, base `main` = `6aeac540`. **Brouillon : la gate de clôture n'est pas encore lancée**
(§ 8, runs à compléter). Aucun push, aucun merge. Décision de merge et de push : humain (parent).

## 1. Résumé
- Clôture de la migration UTF-8 (ADR-0045) : `anystrings`, `uxstrings` et `vss_text` sortent du manifeste de `libs/cli`,
  de `tools/ci/siblings.txt` et de la clôture résolue des crates distribuées `libs/*` (contrôle dans
  `tools/ci/build_all_crates.sh`). `engine/ada_tracer` garde `vss_text` (O-2).
- Dépendances retirées : `anystrings` (`libs/cli/alire.toml`, `d4bbc712`), spikes `ki-051-ownership{,-2}` supprimés
  (`68d80725`, O-1). `docgen` déclare `aclida_terminal` (O-6).
- Code et docs : `String_Types` et les commentaires qui citaient anystrings, uxstrings ou vss sont réécrits (U7-2, U7-3).
  Le contrôle `scripts/check-string-types-text-io.sh` disparaît (O-7 / A1, `6ae87fc0`).
- Clôture des KI : KI-004 et KI-037 closes « obsolètes » (`854b8282`). KI-001 reste ouvert (O-10). KI-046 était déjà clos.
- ADR : amendement d'ADR-0046 (règle 4 et Annexe A, 69 sites de pragmas `Assertion_Policy` locaux), note datée d'ADR-0019,
  corrections d'ADR-0045 (A-1 à A-9) : approuvés en bloc (A-U7-4), appliqués en `d0c499e2`, `6a1eab4c`, `cfe9f403`.
- Page d'interop : `docs/guide/how-to/convert-text-at-the-boundary.md` et crate d'exemple `libs/common/examples/utf8_interop`
  (String Latin-1, Wide_Wide_String, Unbounded_String, UXStrings, VSS ; `Validate` pour les octets). Crate compilée et
  exécutée par l'étape e2e existante. Les dépendances `vss_text` 26.2.0 et `uxstrings` 0.9.2 n'existent que dans ce
  manifeste d'exemple (A-U7-1).
- Ratchet (U7-6) : preuve inchangée ; couverture 87,34 → 91,25 % committée (`a632c0b6`, A-U7-5) (§ 7).
- Clôture (§ 8) : closing complet VPS 25/26 RC 0 + pre-review avec dérogation MASKING (A-U7-6) RC 0 ; ci-local-fast VPS RC 0.
- Revues : 7 refus de revue (DNS) au total, sur U7-3 (2), U7-4 (1) et U7-5 (4) (§ 5) ; aucun sur U7-1, U7-2 ni U7-4b.
  Escalades Haiku → Sonnet → Opus limitées à U7-3 et U7-5.

## 2. Périmètre livré par sous-lot

| Sous-lot | Commits (plage et hashes clés) | Contenu | Codeur / revue |
|---|---|---|---|
| Lot 0 (état) | `1b850c37`, `3d536d25`, `f3fb404a`, `02484c1f` | État du lot, plan, correction de numérotation des règles, décisions O-1 à O-6 (positions écrites avant avis) | orchestrateur |
| U7-1 Manifestes | `d4bbc712`..`862848e2` (`d4bbc712`, `68d80725`, `03d12b8d`, `862848e2`) | `anystrings` retiré de `libs/cli`, `vss_text` retiré de `siblings.txt`, spikes supprimés, contrôle de clôture dans `build_all_crates.sh`, `aclida_terminal` déclaré par docgen | Haiku `2bef7087` ; revue Terra 6.1 `e5690b9c` SHIPS r1 |
| U7-2 Code résiduel | `4c7aef73`..`6ae87fc0` (`4c7aef73`, `5312724f`, `ca0ab45e`, `d19b8f43`, `64dd2d9f`, `7c193e13`, `5e5aed0f`, `6ae87fc0`) ; Q/A : `d8f2665c`, `438f3860`, `355627f0` | Commentaires `String_Types` et anystrings/uxstrings/vss réécrits ; branche morte de l'extracteur i18n retirée (O-3) ; script CI supprimé (O-7) ; fixture `check_client` corrigée (`862848e2`) | Haiku `46ef2570`, correctif Haiku `8d9f047c` ; revues Astra `99fab390` SHIPS r1, Terra 6.1 `803106fd` SHIPS r2 |
| U7-3 Docs actives | `ae9bc6a4`..`1e3b6501` (`ae9bc6a4`, `74e338ee`, `ef85dfbe`, `e0037a08`, `edb3685a`, `4a814461`, `35298f3a`, `65169448`, `1e3b6501`) | AGENTS, CONTRIBUTING, guide, STATUS, plan 1.0.0, lessons, `engine/workflow/tasks/*` ; B-ARITY-1 réécrit (`65169448`) | Haiku `37f89cbf`, correctif Haiku `6907a009`, Sonnet `a5e1ed91` ; revues Astra `628b1e39` DNS r1, Terra 6.1 `954e7f83` DNS r2, Astra `1e4947ae` SHIPS r3 |
| U7-4a Crate et how-to | `2b295c23`..`45cc7c70` (`2b295c23`, `3fe4af21`, `32c848ab`, `0f8dc867`, `2e33ae47`, `7f617b30`) | Crate `utf8_interop` (bbt), how-to, étape CI qui exécute le guide, comparateur README | Haiku `4c5d9a89`, correctif Haiku `a3e56bbd` ; revues Astra `8cbaccf5` DNS r1, Terra 6.1 `f9afb390` SHIPS r2 |
| U7-4b VSS et UXStrings | `9d69d705`, `62cb469f` | Conversions VSS et UXStrings dans le crate et le guide (A-U7-1) | Haiku `b9877ebc` ; revue Terra 6.1 `ab516a15` SHIPS |
| U7-5 Enregistrements | `854b8282`..`64ae3450` (`854b8282`, `5c15895c`, `4f5ec5ab`, `eb77ecf6`, `5ace0a2c`, `f2259c0c`, `c5e81ffa`, `224efb3e`, `875b1376`, `64ae3450`) | KI-004 et KI-037 clos ; ADR-0045 vérifié contre l'arbre ; ADR-0046 et brouillons d'amendement (4 cycles de revue) | Haiku `fb07d8ce`, correctif Haiku `aaa67b07` ; revues Astra `bc1f1706`, `7e1d1003`, `f1b717c1`, `4f92bb90` (DNS), `167cb2f3` SHIPS r5 ; Sonnet `676efbed`, `82903042` ; Opus `360fd031` |
| U7-5b Application des ADR | `d0c499e2`, `6a1eab4c`, `cfe9f403` ; enregistrements `d43326de`, `589d56cb` | ADR-0046 règle 4 et Annexe A, ADR-0045 A-1 à A-9, note ADR-0019 (A-U7-4) | Haiku `3a49187c` ; revue Astra `70b1e65e` SHIPS |
| U7-6 Ratchet | aucun commit de ratchet ; mesure consignée dans `589d56cb` | Mesure preuve et couverture (§ 7) | runner, tour |
| T1-T3 (clôture) | `5cbef973` (ADR-0045 § 4.1, ADR-0046 § 4(e) et N2), `74552af1` (STATUS, plan 1.0.0) | Corrections de wording et statuts « pending merge » | orchestrateur |

Les hashes de ce tableau sont vérifiés par `git cat-file -e` (§ 8, gate 2).

## 3. Décisions prises sans l'humain

Consensus orchestrateur + avis Codex aveugle. « Révisé » = la position initiale de l'orchestrateur a été corrigée
par l'avis Codex, la décision retenue est celle de l'avis.

| Réf. | Décision | Avis Codex | Accord ou révision |
|---|---|---|---|
| O-1 | `git rm` des spikes `ki-051-ownership{,-2}` ; KI-051 cite le dernier commit qui les contient | Astra `8a3c3af9` | accord |
| O-2 | `vss_text = "=26.2.0"` gardé dans `engine/ada_tracer/alire.toml:38` (le retirer laisserait VSS dans la solution du traceur, avec une dérive possible) | Astra `8a3c3af9` | **révisé** (position initiale : retirer) |
| O-3 | Retrait de la branche `String_Types.To_String_Type` de `i18n_extract-walk.adb` et de `.ads:20` ; les appels tombent dans `Not_Static` | Astra `8a3c3af9` | accord |
| O-4 | Contrôle de clôture **résolue** dans l'étape `build-all-crates` (`tools/ci/build_all_crates.sh`) ; pas de grep permanent (il frapperait les exemples d'interop) | Astra `8a3c3af9` | **révisé** (position initiale : script permanent sous `tools/ci/`) |
| O-5 | Documents historiques intacts (tech-specs, `.sdoc` de lignée, CHANGELOG passé, ADR superseded) | Astra `8a3c3af9` | accord |
| O-6 | docgen déclare `aclida_terminal` (dépendance, pin, `with` GPR) | Astra `8a3c3af9` | accord |
| O-7 | Suppression de `scripts/check-string-types-text-io.sh` et de son étape CI (Q1, réponse A1) | Terra 6.1 `36aa700d` | accord |
| O-8 | Preuve de l'extracteur i18n acceptée : `regen_pot.sh --check` RC 0 et aucun appel `String_Types` (Q2, réponse A2). Harnais de tests au backlog | Terra 6.1 `36aa700d` (même avis que O-7) | accord |
| O-9 | Un seul crate d'exemple, `libs/common/examples/utf8_interop`, tests bbt, comparateur README ; VSS et UXStrings dépendances de ce seul manifeste | Astra `b0c6185c` | **révisé** (position initiale : un crate sous `docs/guide/examples` ou `libs/cli/examples`, plus un second crate optionnel pour VSS et UXStrings) |
| O-10 | KI-001 reste ouvert : le motif déclencheur subsiste (tableau contrôlé de `Stored_String`, `aclida-cli-types-constrained-enumerations.adb:39`) et le contournement `-fno-tree-loop-vectorize` est actif (`aclida_cli.gpr:49`). Reproducteur GNAT 16 en backlog | Astra `bc1f1706` (revue U7-5 r1, recommandation Q3) | accord |

Autres décisions de planification (sans avis Codex, consignées) :
- R-U7-5 : après le quatrième refus de la revue U7-5, la table d'impact de retrait par (site, pragma) a été retirée
  des brouillons ; tout retrait de pragma devient un lot dédié avec sa propre analyse d'impact (N1 garde l'analyse des 4 sites `Pre => Ignore`).
- Revue P2 « retirer les recommandations des questions » (U7-5, r5) : rejetée. Règle du projet : chaque question humaine porte une recommandation.

## 4. Décisions humaines

| Réf. | Décision | Application |
|---|---|---|
| A-U7-1 | `vss_text` 26.2.0 et `uxstrings` 0.9.2 autorisés dans le seul manifeste `libs/common/examples/utf8_interop`, au titre de l'A4 ; les 7 crates `libs/*` restent hors clôture | `9d69d705` ; VSS compile sous GNAT 16, pas de repli |
| A-U7-2 | Ligne anystrings sans code (`To_UTF_8` / `From_UTF_8`, renvoi à la doc anystrings), exception à « chaque exemple compilé » | page d'interop, section anystrings (`convert-text-at-the-boundary.md:468-469`) |
| A-U7-3 | Amendement texte d'ADR-0045 : `Is_Well_Formed` établit le prédicat, `Validation.Validate` donne l'offset ; pas de nouvelle API | `6a1eab4c` (ADR-0045 A-1 à A-9) |
| A-U7-4 | Tout approuvé : ADR-0046 règle 4 et Annexe A (69 sites) ; note datée d'ADR-0019 ; ADR-0045 A-1 à A-9. Q-A1 garder `Ghost => Ignore` (40, extension A15) ; Q-A2 garder `Post`/`Assert`/`Loop_*`/`Refined_Post`/`Type_Invariant => Ignore` (33), lot ultérieur unité par unité ; Q-A3 garder `Pre => Ignore` (4) maintenant, lot « réduire » optionnel (backlog) ; Q-A4 retirer les 2 `Pre => Check` de test dans un lot ultérieur | `d0c499e2`, `6a1eab4c`, `cfe9f403` ; N2 réécrit en `5cbef973` |

Réponses de l'orchestrateur (pas humaines) : A1 (O-7) et A2 (O-8), dans `questions.md`.
Q3 (KI-001) : question de codeur tranchée par consensus orchestrateur + Codex (O-10), sans question humaine (statu quo, KI
laissé ouvert) ; listée ici conformément à la règle « consensus decides ».

## 5. Refus par tâche

| Tâche | Refus | Escalade et issue |
|---|---|---|
| U7-1 | 0 | — |
| U7-2 | 0 | — (un correctif r1 après revue SHIPS, sans refus) |
| U7-3 | 2 (Astra `628b1e39` DNS r1 ; Terra 6.1 `954e7f83` DNS r2) | Haiku → Sonnet `a5e1ed91` ; SHIPS Astra `1e4947ae` r3 |
| U7-4 (a et b) | 1 (Astra `8cbaccf5` DNS r1) | correctif Haiku `a3e56bbd` ; SHIPS Terra 6.1 `f9afb390` r2 |
| U7-5 | 4 (Astra `bc1f1706`, `7e1d1003`, `f1b717c1`, `4f92bb90`) | Haiku ×2 → Sonnet `676efbed`, `82903042` ×2 → Opus `360fd031` ; SHIPS Astra `167cb2f3` r5 |
| U7-5b | 0 | SHIPS Astra `70b1e65e` |

Total : 7 refus de revue (DNS), U7-3 (2), U7-4 (1), U7-5 (4). Les revues sans P0/P1 ne sont pas des refus (règle 21) ;
leurs P2 ont été corrigés sans bloquer.

## 6. Écarts au brief

- « Règles 47 à 50 » : elles n'existent dans aucun fichier du dépôt (U5e s'arrête à 46). Leurs équivalents réels sont les
  ajouts de `workflow/utf8-u5f/notes.md` l. 37-45, recopiés en `notes.md` règles m à o.
- Script `check_no_anystrings` : il n'a pas été promu en contrôle permanent sous `tools/` (O-4 révisé). Le contrôle de
  clôture vit dans `tools/ci/build_all_crates.sh` (`forbidden dependency`). `workflow/utf8-u5f/check_no_anystrings.sh` et
  `workflow/utf8-u6/grep-gate.sh` restent des preuves historiques.
- Tracer : `engine/ada_tracer` garde `vss_text` (O-2).
- `setsid` est refusé par l'allowlist lean-ctx : les gates sont lancés avec `flock /tmp/aclida-heavy.lock` et `env -u COLORFGBG`.
- `gmake build` n'applique pas `ACLIDA_CI_BUILD_SWITCHES` (`Makefile:232`, `alr build` sans `--`) : gprbuild tourne en `-j0`,
  OOM possible sur `gnat1`. Les builds locaux passent par `alr build -- -s -m -m2 -j2` sous flock.
- KI-001 laissé ouvert (O-10) ; la question Q3 n'a pas reçu de réponse humaine (§ 4).
- `CLAUDE.md` n'est pas dans le dépôt (`.gitignore:44`, overlay privé). Non modifié ; ses lignes périmées figurent en § 10.
- Le contrôle des liens relatifs n'a pas d'outil dans le dépôt : il est fait par un script ad hoc hors dépôt (§ 8, gate 3).
- « help layout » (mise en page de l'aide) : item de backlog donné par le brief du parent (2026-12-31), sans autre source
  dans les rapports U5e/U6/U5f/outillage ; repris tel quel au backlog.

## 7. Ratchet U7-6

- **Preuve** : inchangée. Run `282ba2d7` sur la tour, HEAD `45cc7c70`, gate RC 0 ; sorties : common 8, style 8, cli 65,
  autres 0 non prouvés, baselines inchangées. Aucune modification de `tools/proof_baseline/`.
- **Couverture** : 87,34 → 91,25 % ; 42 fichiers en baisse de violations (7 sortent de la base), aucune hausse ; dont
  `libs/docgen/src/aclida_docgen-errors.adb` 20 → 19. Candidat produit par `gmake coverage-baseline-update` (mode
  améliorations seules) sur le XML du run `282ba2d7`.
- **Décision humaine A-U7-5** : candidat committé tel quel, commit dédié `a632c0b6` `chore(coverage): ratchet the coverage
  baseline after U7`. `check-coverage` du closing VPS valide la nouvelle base (§ 8).

## 8. Gate de clôture

| Run | Hôte | SHA testé | Étape | Résultat |
|---|---|---|---|---|
| `f1704f371df04e8a9f0faed22b1b10e0` | pc-amd@pc-amd-wsl (tour) | `f294e4d9` | `closing` | abandonné : tour injoignable pendant `coverage` (ssh timeout), gate_rc 3, aucun RC d'étape ; réservation du slug restée sur la tour, rien supprimé |
| `73bd26ce4f6941758e380e776ce737fb` | heziode@paseo-agents (VPS) | `f294e4d95ef1` | `ci-local-fast` | RC 0 (4905 s) |
| `6b920af423664bca8d454292b06b3294` | heziode@paseo-agents (VPS) | `f294e4d95ef1` | `closing` (26 étapes) | 25 RC 0 (build ×4, build-all-crates, test-cli, test, check-client, 3 probes, e2e, prove froid, prove-diff ×7, flow, coverage, reqs, pot, dco) ; pre-review RC 2 = MASKING seul (`tools/coverage_baseline.json`, ratchet A-U7-5) |
| `d9f85cf04c1d4b589aa3c05b48774185` | heziode@paseo-agents (VPS) | `f0f35905bfc5` | `pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING` | RC 0 ; `waiver: … PRE_REVIEW_ALLOW=MASKING (human decision)` ; 7 catégories PASS |

Dérogation A-U7-6 (humain) : MASKING autorisé pour `f294e4d9` et toute tête qui n'en diffère que dans `workflow/`.
`f294e4d9..f0f35905` et la tête finale ne diffèrent de la tête testée que dans `workflow/utf8-u7/`.

Gates locaux du brouillon (à compléter avec les sorties) :
1. Texte de T1 et T2 : ancien texte absent (« lines 360-371 », « no decision taken here », « candidates for removal ») ; nouveau texte présent (« § 4.1, “Splitter grammar (A-U3w-1)” » une fois, « Follow-ups in later lots » une fois, « Q-A4 (A-U7-4, 2026-12-31) » une fois). Sortie collée dans le message final.
2. Hashes et ids d'agent cités : `git cat-file -e` et présence dans `notes.md` / `plan.md` / `questions.md`.
3. Liens relatifs des fichiers touchés : script ad hoc hors dépôt, RC à reporter.
4. `gmake pre-review BASE=main` après le dernier commit : RC à reporter.

## 9. Backlog

Chaque élément cite sa source. Un élément sans source citée n'a pas été vérifié.

**Lot 3b et KI-051** (avant K3)
- Lot 3b : branche `lot3b-ki-049-050-shortcuts` (HEAD `bc718530`), gelée. Rebase après U7, merge avant KI-051 K3
  (décision A7 ; `workflow/utf8-string-type/migration-plan.md:119,128,145,162`, `STATUS.md:157`).
- KI-051 K3 à K8 (`docs/known-issues.md:1225-1326`, `workflow/ki-051-root-ownership/PLAN.md`). K6 : supprimer
  l'identité `Aclida_UTF8_Test_Text.To_String_Type` et ses enveloppes (`workflow/utf8-u5f/report.md` § 7).
- Track 3 SPARK prep : `docs/plans/2026-10-31-track3-spark-prep.md`.
- Étude « collections non bornées » : `workflow/utf8-u5e/study-unbounded-collections.md` ; préférence de l'humain du
  2026-12-29 (collections non bornées avec `Pre`, pas de borne physique nouvelle).

**Docgen**
- Lot dédié « stockage sans `Unbounded_String` » (décision P-3 ; `libs/docgen/src` et 13 fichiers de tests) : `workflow/utf8-u6/report.md` § Backlog hors U7 et `workflow/utf8-u5f/report.md` § 7.
- `libs/docgen` compilé sans `-gnata` : réactiver les assertions, décision et mesure à faire (`workflow/utf8-u6/report.md`).
- `Error_Record` public (`Length > Max_Message` admis, garde de `Message_Image`) : type privé, ou prédicat/précondition. Changement de contrat public, décision humaine (`workflow/utf8-u6/report.md`, O-U6-5).
- AGENTS.md annonce 310 tests docgen ; compte mesuré 316 (`workflow/utf8-u6/report.md` § Backlog U7).
- Termicap (lib sœur, humain) : constructeurs sans `Unbounded` pour `Terminal_Identity` et `XTVERSION_Result` (`workflow/utf8-u5f/report.md` § 7).

**Outillage et CI**
- `tools/ci/ci_plan.sh:261` : un push ne compare que le dernier commit ; utiliser la plage before/after (`workflow/utf8-u7/notes.md`, journal U7-4a).
- Un push qui touche `libs/cli/src` sans PR ne lance pas `e2e` (même source).
- Allowlist lean-ctx : `tools/check_guide_outputs.sh` et les binaires d'exemple ne passent pas en direct (même source).
- `gmake build` n'applique pas `ACLIDA_CI_BUILD_SWITCHES` (`Makefile:232`).
- Harnais de tests de l'extracteur i18n : fixture d'un appel de conversion dans un site extrait (O-8).
- Contrôle général de frontière d'encodage : `scripts/check-no-ada-text-io.sh` ne couvre ni `Stream_IO` ni les appels natifs (O-7 et note ADR-0019).

**KI-001**
- Lot reproducteur GNAT 16.1 aarch64-Darwin : compilation release de l'unité avec et sans `-fno-tree-loop-vectorize`,
  réduction historique en témoin. Puis retrait du contournement `libs/cli/aclida_cli.gpr:49` (O-10).

**ADR-0046 (suites)**
- Q-A2 : `Post`/`Assert`/`Loop_*`/`Refined_Post`/`Type_Invariant => Ignore` (33 sites), unité par unité après mesure.
- Q-A3 : `Pre => Ignore` (4 sites), lot « réduire » optionnel.
- Q-A4 : retrait des 2 `Pre => Check` de `libs/cli/tests/src/aclida_concrete_conditions_effects_tests.adb:352,910` et rerun des tests `libs/cli`.

**Divers**
- Déclarations `Off` de `Arity` sans entrée de registre : `Natural_Image`, `Validate_Arity`, `Describe_Arity`, `Validate_Value_List`, `Parse_And_Validate` (antérieur à U7, `workflow/utf8-u7/notes.md`).
- Défaut de format B-CB-2 : `*Evidence*` collé (`workflow/utf8-u7/notes.md`).
- Mise en page de l'aide (« help layout ») : item du brief parent, à cadrer dans un lot dédié.
- Docs historiques (tech-specs, `.sdoc`, CHANGELOG) : intacts par décision O-5 ; pas de backlog, sauf une annotation éventuelle.

## 10. Mises à jour CLAUDE.md (parent, après merge)

Lecture seule de `/home/heziode/workspaces/aclida-next/CLAUDE.md` (180 lignes, gitignoré). Rien n'a été modifié.
Lignes périmées, numérotées, avec le texte actuel et le remplacement proposé.

| L. | Texte actuel (extrait) | Remplacement proposé |
|---|---|---|
| 18 | « String type: Always use `String_Type` from the `anystrings` library (`with String_Types; use String_Types;`). » | « String type: always `Aclida.UTF_8.UTF_8_String` (`libs/common`, ADR-0045). Never Ada `String` for stored data or `Ada.Strings.Unbounded.Unbounded_String`; `String` only for local conversion in a subprogram body. » |
| 38 | « … `anystrings` stays on `standard` until U7; … » | « … anystrings, uxstrings and vss_text left the closure in lot U7 (ADR-0045, `docs/plans/2026-11-22-road-to-1.0.0.md`). » |
| 83-86 | « - **Sibling checkouts** (path pins …): `anystring` (adarium-labs/anystring @ c5ca8f6 … SPARK length contracts on `String_Types`, UXS5, U+FFFD ingress … bytes under `standard`), `Code_Point_Length`), `umwi` (mosteo/umwi @ 20ffbd5, … » | Supprimer l'entrée `anystring` (quatre lignes, dont le début de L86). Garder la puce « Sibling checkouts » et l'entrée « `umwi` (mosteo/umwi @ 20ffbd5, dual LGPL-3.0-or-later OR Apache-2.0) ». Pin vérifié contre `tools/ci/siblings.txt`. |
| 89-90 | « … (abitofhelp/functional @ 9795914), `vss_text` (AdaCore/vss-text @ 7dd4c48, pinned by `anystring`). Never pin a shared dependency by `url` … » | Garder « (abitofhelp/functional @ 9795914). » et la phrase « Never pin … ». Supprimer l'entrée `vss_text` et « pinned by `anystring` ». |
| 111-112 | « `alr run` in `libs/cli/tests` fails … Exception until U4: `libs/reflow/tests` and `paragraph_demo` still pin a wide anystrings backend (decision A-U1-1). » | Garder la phrase « `alr run` … ». Supprimer « Exception until U4 … » : aucun site anystrings dans `libs/reflow`, `libs/cli`, `libs/style`, `libs/docgen`, `libs/aclida_terminal` (hors `obj/`, `bin/`). |
| 140 | « Tests live in `libs/cli/tests/src/` (3,004 AUnit tests at the U1 gate (2026-12-03)) » | « Tests live in `libs/cli/tests/src/` (3476 AUnit tests, U7-1 gate, 2026-12-31). Other crates: docgen 316, style 208, reflow 111, aclida_terminal 56, common 179. » |

Compte : 11 lignes périmées (L18, L38, L83-86, L89-90, L111-112, L140), regroupées en 6 blocs.

Vérifications :
- Mentions `wide`, `wide_wide`, `uxstring`, `vss`, `STRING_TYPE` dans `CLAUDE.md` : L85 (`UXS5`), L89 (`vss_text`), L112 (`wide anystrings backend`). Aucune mention de `STRING_TYPE`. Aucun backend `wide` ou `wide_wide` n'existe dans le code (`Wide_Wide_String` n'apparaît que comme type, `libs/common/src/aclida-utf_8-case_mapping.adb:91`).
- Pins : `umwi` 20ffbd5, `termicap` a5401a2, `functional` 9795914 concordent avec `tools/ci/siblings.txt`. `radix_literals` (tag v0.1.1, 7fcdeb1) n'est pas listé dans `CLAUDE.md` ; à ajouter si le parent le souhaite.
- Note de build : `CLAUDE.md` ne mentionne pas `ACLIDA_CI_BUILD_SWITCHES`. Ajout proposé (optionnel) : « `gmake build` n'applique pas `ACLIDA_CI_BUILD_SWITCHES` ; utiliser `alr build -- -s -m -m2 -j2` sous flock ».
- Hors chaîne de caractères : `CLAUDE.md` L10 omet `docgen` de la liste des crates ; à corriger avec le reste.

## 11. Mesures et compteurs
- Tests (gmake test, U7-1) : libs/cli 3476, docgen 316, style 208, reflow 111, aclida_terminal 56, common 179.
- Disques (U6, pour mémoire) : VPS 51 %, tour 14 %. Mesure U7 à compléter.
