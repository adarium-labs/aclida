# Ouvrir les sources d'Aclida avant 1.0.0 ? — étude (piste Claude)

2026-11-27, `main` = `origin/main` = `a35e62d7` (vérifié : `git rev-list --count origin/main..main` = 0).
Lecture seule. Légende : **[V]** vérifié dans le dépôt / via `gh` / `alr` ; **[I]** inféré ou estimé ;
**[W]** source web (liens en fin de document).

## Résumé exécutif (10 lignes)

1. Le dépôt est **privé** [V] ; il est techniquement propre à publier : aucun secret dans l'arbre ni dans l'historique (1 862 commits), aucun fichier > 1 Mo, `existing/` jamais commité, licence Apache-2.0 WITH LLVM-exception cohérente sur les 56 `alire.toml` du dépôt.
2. Trois points de nettoyage légers avant bascule : `CONTRIBUTING.md` obsolète, `NOTICE.md` qui omet le code MIT vendorisé de `tools/ste_lint/`, et 10 fichiers Ada de `libs/` sans en-tête SPDX.
3. Le point le plus sensible est l'historique : 107 commits portent une adresse e-mail personnelle et 5 le nom civil complet. Le réécrire casserait plus de 220 références de SHA dans `docs/`, STATUS et CHANGELOG. C'est une décision du propriétaire.
4. Un externe **peut** compiler depuis un clone : les six siblings sont publics et `tools/ci/checkout-siblings.sh` les place. En revanche, la publication dans l'index Alire est impossible aujourd'hui : `anystrings` et `radix_literals` n'y sont pas, `umwi` 0.2.0 non plus, et les contraintes de version se contredisent.
5. Recommandation : **dépôt public « work in progress », sans tag ni pré-release**. Issues et Discussions ouvertes, PR réglées sur « Collaborators only » (réglage GitHub disponible depuis février 2026 [W]), signalement privé de vulnérabilités activé, `SECURITY.md` ajouté.
6. Ne pas taguer `1.0.0-alpha.N` maintenant. SemVer le permet (alpha < 1.0.0, donc compatible avec « pas de 0.1.0 »). Mais le tag ne serait installable par personne, les crates sont en `0.1.0-dev`, et l'API publique va encore casser (T3-13, KI-045, lib-split D1).
7. Bénéfice immédiat : runners standard gratuits. Le quota de 2 000 min/mois et le coût d'environ 370 min par matrice disparaissent, ce qui débloque le cron nocturne prévu dans `ci.yml:159-164`, ainsi que la protection de branche et les rulesets (refusés aujourd'hui avec un 403 « Upgrade to GitHub Pro or make this repository public »).
8. Vue macro vers 1.0.0 : les 12 lots du plan donnent environ 40 à 80 jours-homme [I]. Mais le critère « `Off` réduits à l'inévitable » n'est pas chiffré, et c'est le risque dominant : sur 74,9 k lignes de `libs/cli/src`, seuls 26 fichiers sur 177 sont `SPARK_Mode => On`, 64 portent un `Off` et 58 n'ont aucune annotation, dont `root_command`. Le registre `docs/proof/boundaries.md` ne compte que 9 frontières.
9. Si D1 = A (le contrat de présentation de la CLI fait partie de 1.0.0), il faut ajouter un lot L de plusieurs semaines [I], à placer **avant** les lots de preuve. Total réaliste : **3 à 6 mois** de travail focalisé [I].
10. Le chemin critique calendaire n'est pas la preuve mais l'index Alire, qui dépend de relectures externes (un mainteneur tiers pour `umwi`). Préparez-le dès maintenant, en parallèle.

---

## 1. Vue macro jusqu'à 1.0.0

Critère de release [V] : `docs/plans/2026-11-22-road-to-1.0.0.md:9-12` exige 0 check non prouvé sur tout le code
`SPARK_Mode => On` de `libs/cli`, et des frontières `Off` réduites à l'inévitable (I/O, appels au code utilisateur), chacune
justifiée dans `docs/proof/boundaries.md`. Pas de 0.1.0 (`STATUS.md:5-6`). Les classes de coût viennent du plan
(`road-to-1.0.0.md:34`) : S ≤ 1 j, M 1–3 j, L > 3 j. Pour totaliser, je compte L = 4–10 j [I].

### 1.1 Correction (comportement)

| Lot | Contenu | Taille | Dépend de | Bloque 1.0.0 ? |
|---|---|---|---|---|
| 1b D-i + D-m | Implication pilotée par la polarité dans les diagnostics de contraintes, plus le défaut de capacité d'implication (`road-to-1.0.0.md:41`, design `workflow/track2-p7e/d-i-polarity-design.md`) | **3,5–6 j** (plan), 3 sous-lots | — | oui (décidé le 2026-11-26) |
| D-n | U+FFFD doublement encodé dans le diagnostic `internal-error` (`workflow/track2-p7e/study.md:69`, piste `root_command.adb` ~125 → `diagnostics-rendering.adb` ~503/607) | S [I] | à faire avec 1b ou un lot « chaînes » | oui [I] (défaut visible, tous backends) |
| 3 Case follow-up | Politique de dérivation des noms de variables d'environnement (`straße` → `STRASSE`), tests non-ASCII, `Lowered` de la complétion (`road-to-1.0.0.md:43`) | S | — | oui (comportement utilisateur) |
| KI-047 limite 1 | Égalités de saturation dans l'ordre d'enregistrement | — | — | non (acceptée, `docs/known-issues.md:1063`) |
| KI-041 | Sur-rédaction des valeurs sensibles | — | — | non (« open, accepted for safety ») |

### 1.2 Capacités (KI-045)

| Lot | Taille | Dépend de | Bloque ? |
|---|---|---|---|
| 4 Étude KI-045 : capacités dérivées de la taille de l'entrée (Q8) et conflit ADR-0040:132 / T3-3 | S | — | oui : doit précéder les preuves du parseur et du lexer |
| 5 Implémentation KI-045 | L | 4 | oui : change les types du parseur et du lexer, à prouver une seule fois |

### 1.3 Preuve (Track 3), chiffrée

Baselines [V] (`tools/proof_baseline/*.txt`, deux lignes d'en-tête `#` chacune) :

| Crate | Non prouvés | Répartition |
|---|---|---|
| cli | **127** | parser.adb 46 + .ads 9, lexer.adb 27 + .ads 4 (**86 = lot T3-6a2**), command.adb 27 + .ads 2, command-options.adb 6, spark-containers-parameter_checks.ads 6 (**41 = lot T3-1**) |
| common | **26** | conversion.adb 22, errors.adb 2, string_vectors.adb 2 |
| style | **26** | **les mêmes 26 checks** : `style.txt` liste les fichiers de `common/src` parce que `style` compile `../common/src` (SYNTHESIS F6). Il y a donc 26 checks uniques et non 52 [V]. |
| reflow, terminal, docgen, layout | 0 | baseline vide |

Aucun `pragma Assume`, aucun `Annotate (GNATprove, Assume)` et aucune exemption `Xcov` dans `libs/*/src` [V].

**Point d'alerte : la surface `Off`** [V pour les comptes, I pour l'implication]
- Dans `libs/cli/src`, 177 fichiers : 26 contiennent `SPARK_Mode => On`, 64 contiennent `SPARK_Mode => Off` (135
  occurrences) et 58 n'ont **aucune** annotation. Il n'existe pas de pragma de configuration global (`aclida_cli.gpr`
  n'en a pas). Ces 58 fichiers, dont `aclida-cli-commands-root_command.ad[sb]` (le plus gros fichier, 193 Ko),
  ne sont donc pas analysés.
- En lignes : fichiers contenant On ≈ 12,7 k, fichiers seulement Off ≈ 25,6 k, fichiers sans annotation ≈ 27,7 k,
  sur 74,9 k au total.
- `docs/proof/boundaries.md` ne recense que **9** frontières (B-CB-1/2/3, B-VAL-1/2, B-I18N-1, B-OCC-1, B-ARITY-1,
  B-SLICE-1). Sa règle dit pourtant : « An Off unit with no entry is a review failure » (`boundaries.md:9-13`).
- Conséquence [I] : « 0 unproved » sur le périmètre actuel ne vaut **pas** « `libs/cli` formellement prouvée ». La
  seconde moitié du critère (réduire les `Off` à l'inévitable et justifier chacun) est le plus gros poste non chiffré.
  T3-4 est chiffré **M** (`track3-spark-prep.md:570-590`), mais ce chiffrage ne couvre que la plomberie de l'agrégat,
  pas ce portage.

| Lot | Taille (plan) | Bloque ? |
|---|---|---|
| 2 T3-13 : validateurs prouvables, traduction au rendu (Q12). Change un contrat public. | L | oui |
| 6 T3-6a2 : parseur et lexer (86 checks) | M/L | oui |
| 7 T3-1 : reste de `cli` (41 checks) | M | oui |
| 8 T3-12 : génériques numériques contraints sous SPARK | L | oui (élargit le périmètre) |
| 9 T3-9 : `common` (26 uniques) | M | oui pour la clôture, mais indépendant et parallélisable |
| 10 T3-4 : périmètre final, agrégat `meta/aclida`, baseline | M (plan), **L+ réaliste avec la réduction des Off** [I] | oui : c'est le critère |
| Réduction et justification des `Off` (64 fichiers Off et 58 non annotés à trier) | non chiffré ; **2 à 6 semaines** [I] | oui, par définition du critère |

### 1.4 Dette de couverture

`tools/coverage_baseline.json` [V] : stmt+mcdc **87,34 %**, 29 633 lignes pertinentes, 2 925 violations non exemptées.
Fichiers les plus chargés : `aclida_docgen-json_reader.adb` 318, `root_command.adb` **207**,
`constrained-floats.adb` 163, `fixed_point` 150, `modular` 150, `aclida-style.adb` 144, `reflow.adb` 121,
`help-renderer.adb` 113.
- Le plan **n'en fait pas** un critère de 1.0.0 : seul le cliquet compte (« never moves to hide a gap »,
  `road-to-1.0.0.md:58`).
- `CLAUDE.md` affiche une cible de « >95% ». Écart : environ 7,7 points, soit à peu près 2 300 lignes [I].
- Décision propriétaire : soit 95 % devient un critère de 1.0.0 (+ M/L), soit cela reste une cible de qualité continue.
  Je recommande la seconde option, en ne traitant que la dette *atteignable* de `root_command.adb` signalée dans
  `STATUS.md:30-32`.

### 1.5 Lib-split : impact de D1

`workflow/lib-split-study/SYNTHESIS.md:153` : la décision D1 est en attente.
- **D1 = A** : un lot dédié bascule les types publics de la CLI vers `text`/writer `terminal` avant 1.0.0 (phase 1 du
  plan, `SYNTHESIS.md:137-138`). Il crée des crates (`text`, `vt`), retravaille `terminal` et migre
  `style`/`reflow`/`Terminal_Buffer`. Taille **L, probablement 2 à 4 semaines** [I], et il précède idéalement T3-6a2
  et T3-1 pour ne pas prouver deux fois des signatures publiques [I]. La correction X9 (versions unifiées, `style`
  arrête de compiler `common/src`, `SYNTHESIS.md:69`) est de toute façon requise **et** sert la publication.
- **D1 = B** : rien avant 1.0.0, découpage en 2.0.0.
- D2 à D7 concernent le futur périmètre interactif/TUI et ne bloquent pas 1.0.0.

### 1.6 Documentation et guide

- Lot 11 : FG-4 ciblé (Q6), P8 (référence des limites), P9 (« Known limitations » dans les notes de version et le
  `README.md`), CHANGELOG. Taille S/M.
- Déjà présent [V] : un guide Diátaxis (`docs/guide/{tutorials,how-to,reference,explanation}`), arc42
  (`docs/architecture/01…06`), 45 ADR, et `docs/guide/how-to/use-aclida-in-a-crate.md`, qui documente
  `checkout-siblings.sh`.
- `CHANGELOG.md` n'a qu'une section `[Unreleased]` dont les premières entrées sont génériques (« Initial project
  structure », etc.). Il faudra la réécrire pour 1.0.0 (S).

### 1.7 Ingénierie de release (lot 12 ; Q11 « human only »)

État de l'index Alire local (`alr search`, index local, date non vérifiée) [V] :

| Dépendance | Index | Besoin d'Aclida | Écart |
|---|---|---|---|
| anystrings (à vous) | **absent** | 0.3.0-dev @ 914f551 ; `cli` demande `~0.3.0`, `common`/`style` demandent `~0.1.0` | publier, puis unifier les contraintes |
| radix_literals (à vous) | **absent** | v0.1.1 | publier |
| termicap (à vous) | 1.0.0 | pin @ 2883ec6 (contrats SPARK, KI-039) | sortir 1.0.x/1.1.0 contenant 2883ec6 [I] |
| umwi (mosteo, **tiers**) | 0.1.0 | sibling 0.2.0 @ 9b9bd64 ; `style`/`reflow`/`terminal` demandent `~0.1.0` | release 0.2.0 côté upstream, **hors de votre contrôle** |
| functional | 4.1.1 | ^4.0.0 @ 9795914 | vérifier que 4.1.x contient 9795914 [I] |
| vss_text | 26.2.0 | @ 7dd4c48 (pin via anystrings) | à aligner avec la release d'anystrings |
| vaton, distance | présents | — | OK |

À faire aussi :
- Remplacer les `[[pins]] path` par des versions ; harmoniser `0.1.0-dev` vers `1.0.0` sur 56 manifestes.
- Publier 7 à 8 crates Aclida dans l'ordre topologique (`common` → `style`/`reflow`/`terminal` → `cli` → `docgen` →
  meta), puis poser le tag 1.0.0 et lancer le premier run CI public (FG-8).
- `gnatprove`/`sparklib` sont dans les `depends-on` des bibliothèques (`libs/cli/alire.toml:45-46`). Chaque
  utilisateur tirerait gnatprove : à basculer en dépendance de test ou de preuve avant soumission [I].
- Taille : M de travail, mais un **calendrier long**, puisque chaque PR alire-index attend une relecture humaine
  [I]. C'est le vrai chemin critique calendaire.

### 1.8 Juridique

- Licence [V] : `LICENSE` contient Apache-2.0 suivi des LLVM Exceptions (218 lignes). Les 56 `alire.toml` déclarent
  `Apache-2.0 WITH LLVM-exception`, sauf `engine/ada_tracer` (`Apache-2.0 OR CC-BY-4.0`, vendorisé, couvert par
  `NOTICE.md`). Le dépôt GitHub affiche « Apache License 2.0 » : la détection automatique ne voit pas l'exception,
  ce qui est cosmétique.
- En-têtes [V] : 709 fichiers `.ads`/`.adb` sur 745 portent le SPDX et « Copyright (c) 2025|2026 Aclida
  Contributors ». Il en manque **10 dans `libs/`** : `cli/src/aclida-cli-shortcuts.adb`,
  `cli/src/aclida-cli-types-constrained-booleans.adb`, `cli/src/aclida-defaults.adb`,
  `cli/tests/src/aclida_unified_defaults_tests.adb`, 4 tests de `aclida_terminal`, et
  `examples/command-shortcuts/src/shortcut_app.ads` et `examples/ls_like/src/ls_like.adb`. S'y ajoutent 12 fichiers
  dans `engine/ada_tracer` (vendorisé) et 13 dans `spikes/`.
- Le titulaire « Aclida Contributors » n'est pas une entité juridique. Sans CLA, le droit de relicencier
  appartient à chaque contributeur (voir § 3).
- Code tiers [V] : `tools/ste_lint/` (4 fichiers) est sous **MIT, « Copyright (c) 2026 AminBlg »** et
  **absent de `NOTICE.md`**. À ajouter (S). GNAT Foundry: Intersection est correctement attribué (`NOTICE.md`).
  Aucune trace de code copié depuis `existing/frameworks/` : pas d'en-tête MIT, BSD, GPL ou MPL ailleurs [V].
- Siblings [V] : le dépôt local `anystring` (à vous) **n'a pas de fichier LICENSE** à la racine. `umwi` est sous
  **LGPL-3.0-or-later** et n'a pas non plus de LICENSE à la racine de la copie locale.
- Une dépendance LGPL-3.0 liée statiquement dans un binaire Ada impose au distributeur de permettre la
  ré-édition des liens. Cela contredit l'esprit de la LLVM-exception affichée [I]. Décision propriétaire :
  accepter et documenter, demander une exception à l'amont, ou remplacer `umwi`. C'est non bloquant pour la
  visibilité publique, mais **à trancher avant 1.0.0**.

### 1.9 Ordonnancement critique et total

Chemin critique (séquentiel) :
1b + D-n → T3-13 → case → étude KI-045 → impl. KI-045 → [lot D1-A si retenu] → T3-6a2 → T3-1 → T3-12 →
T3-4 + réduction des `Off` → lot 11 → lot 12.

Hors chemin critique, à lancer en parallèle dès maintenant :
- T3-9 ;
- X9 (unifier les versions, découpler `style` de `common/src`) ;
- publication d'`anystrings`, de `radix_literals` et d'un termicap à jour dans l'index ;
- demande d'une release `umwi` 0.2.0 à l'amont ;
- décision sur la licence d'`umwi` ;
- en-têtes et NOTICE.

| Bloc | Estimation [I] |
|---|---|
| Lots 1b → 11 tels que chiffrés par le plan | ~35–70 j |
| Réduction et justification des `Off` (non chiffrée) | +10–30 j |
| D1 = A | +10–20 j |
| Publication (lot 12) | ~5–10 j de travail, plusieurs semaines de calendrier |
| **Total** | **~55–130 j-h, soit 3 à 6 mois** de travail focalisé |

---

## 2. Ouvrir maintenant : audit de préparation

| Sujet | Constat | Verdict |
|---|---|---|
| Licence | `LICENSE` Apache-2.0 + LLVM-exception, cohérente dans 56 manifestes ; `NOTICE.md` pour le vendoring Foundry [V] | ✅ (ajouter ste_lint à NOTICE) |
| En-têtes | 709/745 ; 10 manquants dans `libs/` [V] | ⚠ S |
| Secrets, arbre | Recherche de clés privées, `ghp_`, `github_pat_`, `AKIA`, `sk-ant-`, `xox[bp]-` : **0**. Les « password »/« secret » trouvés sont des données de test (`s3cr3t`, `sample.env` avec `DB_PASS=hunter2` en exemple) [V] | ✅ |
| Secrets, historique | Mêmes motifs via `git log --all -G` : **0**. Chemins jamais supprimés de suspects : aucun `.env` réel, clé ou credential ; `.apm/Memory` (58 fichiers) et un ancien `libs/anystrings` vendorisé (votre code) existent dans l'historique [V] | ✅ |
| Hôte interne | Le remote `fj` pointe vers une forge personnelle (dans `.git/config`, non suivi). Le domaine personnel apparaît **0 fois** dans les fichiers suivis [V] | ✅ |
| E-mails, arbre | `contact@adarium.dev` (21), deux adresses `@adacore.com` (fichiers vendorisés Foundry), le reste en `example.*` [V] | ✅ |
| E-mails, historique | **107 commits** avec une adresse personnelle (domaine perso) ; 5 commits avec le nom civil complet ; le reste en noreply GitHub [V] | ⚠ décision propriétaire (§ 4) |
| Chemins perso | `<home>` dans 55 fichiers (48 sous `workflow/track2-review-campaign`) ; `<home>` dans 5 [V] | ℹ révèle un nom d'utilisateur déjà public (le pseudo). **Mis à jour 2026-11-27 :** décision humaine de tout nettoyer dans HEAD (62 fichiers, branche `chore/open-source-prep`, `791506b6`) ; l'historique reste inchangé |
| Taille | Pack 19,7 Mo ; aucun blob > 1 Mo dans tout l'historique ; plus gros fichier suivi : `workflow/.../inventory.json`, 214 Ko [V] | ✅ |
| `existing/` | Ignoré (`.gitignore:40`), **0** fichier suivi ou ayant été suivi [V] | ✅ |
| Références vers des fichiers locaux | 67 fichiers suivis citent `existing/…` ; `tools/roadmap.ts` lit `existing/frameworks-analysis/roadmap.json`, absent du dépôt [V] | ⚠ un visiteur verra des liens morts ; STATUS.md fait office de roadmap |
| Outillage IA suivi | `.claude/` 38 fichiers (agents, commandes, hooks Alire et protection des tests), `.opencode/` 28, `.codex/` 12, `.serena/` 3, `engine/` 162 (Foundry vendorisé + workflow), `workflow/` 270 (19 études), plus `AGENTS.md` et `docs/AGENTS.md`. Le tout révèle des noms de modèles, Paseo, des campagnes de revue multi-agents et des décisions humaines datées [V]. `CLAUDE.md` est **ignoré** (`.gitignore:42`) et jamais commité [V]. `.omo/` et `libs/cli/.claude/` ne sont ni suivis ni ignorés [V] | ℹ **garder** (§ 3) ; ignorer `.omo/` et `libs/cli/.claude/` |
| README | Bon pour un premier visiteur : statut pré-release explicite (`README.md:13-14`), fonctionnalités, quick start, Mermaid, crates [V]. Manques : l'étape `checkout-siblings.sh` (le quick start `alr with … --use=` échoue sans les siblings à côté), un lien vers le plan 1.0.0, un avertissement « API instable » | ⚠ S |
| CONTRIBUTING | **Obsolète** [V] : `alr run aclida_tests` (faux, cf. `CLAUDE.md` : « Too many candidates »), « 80-character line limit » (le standard est 120), pas de DCO/CLA, pas de mention des siblings ni de la règle `String_Type` | ⚠ réécrire (S) |
| SECURITY / CODE_OF_CONDUCT | **absents** [V] | ⚠ S |
| `.github/` | `ci.yml` déclenché sur `pull_request` (**pas** `pull_request_target`) ; `permissions: contents: read` (`:170-171`) ; seul secret utilisé : `GITHUB_TOKEN` (`:249`) ; les PR sont forcées sur `ubuntu-latest`, jamais sur un runner self-hosted (`:248`, commentaire `:84-88`). Pas de templates d'issue ou de PR [V] | ✅ sûr pour des PR de forks ; templates à ajouter |
| Construire depuis un clone | Possible [V] : les 6 siblings sont sur des remotes HTTPS publics (`tools/ci/siblings.txt`) et `tools/ci/checkout-siblings.sh` les clone au commit épinglé, à côté du checkout, en vérifiant le HEAD. Documenté dans `docs/guide/tutorials/01-getting-started.md:48` et `how-to/use-aclida-in-a-crate.md:41`. Contrainte : GNAT 15.1.2/16 et Alire 2.1.1 (`ci.yml:41-52`) | ✅ (à remonter dans le README) |
| Réglages GitHub actuels | `visibility: PRIVATE`, issues ON, projects ON, wiki OFF, discussions OFF, pas de `securityPolicyUrl` ; protection de branche et rulesets → 403 (exigent un dépôt public ou Pro) [V] | à régler à la bascule |

---

## 3. Options

Faits GitHub [W] :
- Depuis février 2026, un dépôt peut **désactiver les PR** (Settings > Features) ou les restreindre à
  **« Collaborators only »**.
- Depuis juin 2026, la création d'issues peut aussi être réservée aux collaborateurs.
- Le changelog se contredit sur la visibilité de l'onglet PR une fois désactivé : à vérifier sur votre dépôt.

Points de connaissance générale, non revérifiés [I] :
- Les *interaction limits* sont temporaires (24 h à 6 mois).
- Le *private vulnerability reporting* s'active par dépôt.
- Les dépôts publics ont des minutes gratuites sur les runners standard.

| Option | Pour | Contre |
|---|---|---|
| **(a) Rester privé** | Zéro exposition ; aucune attente de support | Pas de regard extérieur (le but) ; quota de 2 000 min avec environ 370 min par matrice ; pas de protection de branche ; le calendrier d'index Alire ne démarre pas (un dépôt d'index exige des sources publiques [I]) |
| **(b) Public, issues + PR ouvertes** | Regard maximal ; CI gratuite ; les PR de forks sont déjà sûres (`pull_request`, token en lecture) | Les PR arrivent sur une base qui va encore casser (T3-13, KI-045, D1) ; coût de revue pour un mainteneur seul ; sans DCO ni CLA, chaque contribution fusionnée fige le droit de relicencier (Apache §5 « inbound = outbound ») ; afflux de PR générées par IA, motif même du réglage de février 2026 [W] |
| **(c) Public, issues ouvertes, PR « Collaborators only » ; PR externes rouvertes plus tard après décision DCO/CLA** | Regard extérieur via les issues et Discussions ; aucune revue de code entrant ; garde la liberté de licence ; réversible en un clic | Les contributeurs doivent passer par une issue ou un patch ; signal un peu « fermé » (à expliquer dans CONTRIBUTING) |
| **(d) Public + pré-release GitHub (`1.0.0-alpha.1`)** | Point de repère daté ; SemVer valide (`1.0.0-alpha.1 < 1.0.0`, compatible avec « pas de 0.1.0 ») | Non installable (siblings hors index, crates en `0.1.0-dev`, pins en `path`) ; promet une stabilité que T3-13, KI-045 et D1 vont casser ; crée une attente de support ; un tag est quasi irrévocable une fois cloné ou mis en cache. Un tag `0.x` contredirait la décision « pas de 0.1.0 » |
| **(e) Public en lecture seule (issues et PR off, Discussions on)** | Exposition minimale du temps du mainteneur | Les Discussions ne sont pas un traqueur : les retours d'anomalies se perdent ; donne une image de projet abandonné |

**Recommandation : (c)**, avec des issues ouvertes à tous et non réservées aux collaborateurs (c'est précisément le
« regard extérieur » recherché), Discussions ON, PR « Collaborators only », **pas de tag**.

Points associés :
- **Contribution** : différer DCO ou CLA jusqu'à la réouverture des PR. Si la liberté de relicencier compte (par
  exemple une offre commerciale ou de certification DO-178C/EN 50128 autour du noyau prouvé [I]), il faut un **CLA**
  (ou une cession) ; un DCO ne suffit pas. Sinon, DCO plus Apache §5 suffit.
- **Sécurité** : activer le private vulnerability reporting et ajouter `SECURITY.md` (« pré-1.0, corrections sur
  `main` uniquement »).
- **Protection** : ruleset sur `main` (pas de force-push, pas de suppression, statut CI requis sur les PR). Le push
  direct du propriétaire reste possible, ce qui colle au workflow `ff-merge` local.
- **Actions** : passer le cron du lundi à `0 4 * * *`, comme le prévoit `ci.yml:159-164`. Garder
  `ACLIDA_RUNNER_LABELS` non défini ou réservé aux pushes ; ne jamais introduire `pull_request_target`.
- **Outillage IA** : le **garder** public. Il porte la traçabilité (études, décisions humaines datées, revues
  croisées), dans l'esprit DO-178C du projet, et c'est un différenciateur. Ajouter une phrase dans le README
  (« ce dépôt est développé avec un workflow multi-agents ; `workflow/` contient les études et revues ») plutôt
  que d'élaguer. Les élaguer n'effacerait pas l'historique.
- **Index Alire** : rendre le dépôt public est un préalable, pas un problème. Publier d'abord les siblings à vous,
  en parallèle du travail de preuve.

---

## 4. Checklist pour l'option (c)

**[P]** = décision du propriétaire, **[A]** = action exécutable par un agent après accord.

Avant la bascule :
1. **[P]** Historique : accepter l'adresse personnelle des 107 commits et le nom civil des 5 commits, ou réécrire
   (`git filter-repo --mailmap`). Ma recommandation : **accepter**. La réécriture change tous les SHA, casse plus de
   220 références dans `docs/`, STATUS et CHANGELOG, ainsi que les pins de review, et oblige à re-pousser le remote
   `fj`. Un `.mailmap` n'agit que sur l'affichage local, pas sur GitHub.
2. **[P]** Licence d'`umwi` (LGPL-3.0-or-later) avec la LLVM-exception : documenter maintenant, trancher avant
   1.0.0.
3. **[A]** `NOTICE.md` : ajouter `tools/ste_lint/` (MIT, AminBlg).
4. **[A]** En-têtes SPDX et copyright sur les 10 fichiers de `libs/` listés au § 1.8.
5. **[A]** `.gitignore` : `.omo/`, `libs/cli/.claude/`.
6. **[A]** Réécrire `CONTRIBUTING.md` : construction avec `checkout-siblings.sh`, binaire de test par backend,
   120 colonnes, `String_Type`, Conventional Commits, « PR réservées aux collaborateurs pour l'instant, ouvrez une
   issue ».
7. **[A]** Ajouter `SECURITY.md` et `CODE_OF_CONDUCT.md` (Contributor Covenant 2.1).
8. **[A]** README : bandeau « pré-1.0, API instable, pas de release, pas de support garanti », étape
   `checkout-siblings.sh` dans le quick start, liens vers `STATUS.md` et `docs/plans/2026-11-22-road-to-1.0.0.md`,
   une phrase sur le workflow multi-agents et `workflow/`.
9. **[A]** Templates `.github/ISSUE_TEMPLATE/` (bug avec backend `STRING_TYPE`, version GNAT/Alire et OS ;
   question vers Discussions) et `config.yml`.
10. **[A]** Commit des points 3 à 9, `gmake ci-local-fast`, push.

La bascule (action sortante et peu réversible) :

11. **[P]** Settings > Visibility > Public.
12. **[P]** Features : Issues ON (ouvertes à tous), Discussions ON, Pull requests → « Collaborators only »
    (vérifier si l'onglet reste visible), Wiki OFF, Projects selon votre usage.
13. **[P]** Security : Private vulnerability reporting ON, Dependabot alerts ON (sur les actions).
14. **[P]** Ruleset sur `main` : bloquer force-push et suppression ; statut CI requis sur les PR.
15. **[A]** `ci.yml:165` : cron nocturne ; vérifier qu'aucune variable `ACLIDA_RUNNER_LABELS` ne route une PR
    vers un runner self-hosted.
16. **[P]** Description du dépôt : ajouter « pre-1.0, work in progress » et les topics (`ada`, `spark`, `cli`,
    `alire`).

Après la bascule, en parallèle du plan 1.0.0 :

17. **[P]** D1 du lib-split (il change le périmètre de 1.0.0), puis X9 (versions unifiées, `style` sans
    `common/src`).
18. **[P/A]** Préparer l'index : publier `anystrings` (ajouter un LICENSE à la racine), `radix_literals` et un
    termicap contenant 2883ec6 ; demander une release `umwi` 0.2.0 à l'amont ; sortir `gnatprove`/`sparklib` des
    dépendances runtime.
19. **[P]** DCO ou CLA, puis seulement ensuite rouvrir les PR à tous.
20. **[P]** Premier tag : `1.0.0` directement, ou au plus tôt `1.0.0-rc.1` quand le lot 12 rend le tag
    installable via `alr`.

---

Sources web :
- [GitHub Changelog — New repository settings for configuring pull request access (2026-02-13)](https://github.blog/changelog/2026-02-13-new-repository-settings-for-configuring-pull-request-access/)
- [GitHub Docs — Disabling pull requests](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/enabling-features-for-your-repository/disabling-pull-requests)
- [GitHub Community discussion #187038](https://github.com/orgs/community/discussions/187038)
- [GitHub Changelog — Restrict issue creation to collaborators only (2026-06-29)](https://github.blog/changelog/2026-06-29-restrict-issue-creation-to-collaborators-only/)
