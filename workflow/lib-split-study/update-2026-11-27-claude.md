# Étude « découpage des bibliothèques » — mise à jour du 2026-11-27 (piste Claude)

Auteur : Claude (Opus 5.5), lecture seule. HEAD `a35e62d7` (main local), siblings `anystring` @ `914f551`
(2026-11-24), `termicap` @ `2883ec6` (2026-10-03). Entrées : tout `workflow/lib-split-study/` (BRIEF,
SYNTHESIS, pistes `claude/` et `codex/`, deux revues croisées), `STATUS.md`, `docs/plans/2026-11-22-road-to-1.0.0.md`,
`docs/plans/2026-10-31-track3-spark-prep.md`, `workflow/track2-p7e/study.md` § 0.1 et § D,
`workflow/track2-p7e/d-i-polarity-design.md`, `CHANGELOG.md` `[Unreleased]`, le code à HEAD.

Légende : **[V]** vérifié à HEAD dans ce passage (fichier:ligne relocalisé par contenu) ; **[I]** inféré
(raisonnement ou estimation, non exécuté). Aucune compilation, aucune preuve, aucun commit.

## Résumé exécutif

1. **Le diagnostic du 21/11 tient entièrement** : F1–F8 sont toujours vrais. Entre le 21/11 et HEAD, 240 commits, mais
   **aucun changement de source** dans `style`, `reflow`, `layout`, `aclida_terminal`, `common` (seuls des tests `reflow`
   ont perdu des `use type`), et le couplage de `cli` à la présentation est identique au caractère près (64 / 141 / 54
   références à `Aclida.Terminal` / `Aclida.Style` / `Termicap.`) [V].
2. **Trois faits nouveaux pèsent sur D1** : (a) les 127 checks non prouvés de `cli` sont **tous** hors présentation
   (parser, lexer, command, options) → basculer la présentation ne refait aucun lot de preuve ouvert [V] ; (b) les
   corps help/diagnostics sont `Off` **à cause** des caches de `style`/`termicap` (`aclida-cli-help-list_layout.adb:24-26`),
   et aucune frontière `B-*` de `docs/proof/boundaries.md` ne les justifie → T3-4 (critère 1.0.0) bute dessus [V] ;
   (c) `cli` n'a **aucune** dépendance sur `aclida_common` : il reçoit `Aclida`, `Results`, `Errors`… via `style`, qui
   compile `../common/src` [V].
3. **Recommandation D1 : une option C (« geler les noms, purifier la frontière »)**, plutôt que l'option A complète de
   l'étude ou B : un seul lot M/L (≈ 1,5–2 semaines [I]) avant T3-4 : hygiène X9, `Aclida.Style` rendu pur (I/O
   déplacée dans `aclida_terminal`), `Terminal_Buffer` privé, noms de crates du 1.0.0 fixés. Le reste du découpage
   (`text`/`vt`/`layout`/`interact`/`tui`…) devient **additif après 1.0.0**, sans 2.0.0 forcé.
4. **Open source** : rendre le dépôt public avant 1.0.0 ne demande pas d'avoir tranché tout le découpage ; ce qui est
   irréversible, c'est la **soumission à l'index Alire** (lot 12). Avant de publier le dépôt : trancher D1 + noms de
   crates (Q-B), et afficher `style`/`reflow`/`layout` comme expérimentaux.

## 1. Ce qui a bougé depuis le 2026-11-21

| Élément | Constat | Statut |
|---|---|---|
| Sources des crates de présentation | `git diff 1d77d77d..HEAD` sur `libs/{style,reflow,layout,aclida_terminal,common,docgen}` et les manifestes : 8 fichiers de test `reflow` (−15 lignes, `use type` sans effet), rien d'autre | [V] |
| Couplage `cli` → présentation | 7 specs + 8 corps `with` `Aclida.Style` / `Aclida.Terminal` / `Termicap` ; comptes inchangés (64/141/54) | [V] |
| Taille de `cli` | 98 specs, 78 corps, 74 876 lignes (étude : ~74 000, 97 specs) | [V] |
| KI-048 / P7e | Clos ; preuve `cli` 130 → 127 ; `common` et `style` 26/26 (`STATUS.md:20-21`) | [V] |
| anystrings `914f551` | `String_Type` privé sous `uxstring` / `wide_wide_string` ; toujours **aucun modèle fantôme de contenu** (pas de `Ghost` hors des tables de casse) ; façade `String_Types.Width` toujours sans `SPARK_Mode` (`../anystring/src/strings/standard/string_types-width.ads:18-19`) | [V] |
| termicap | Inchangé depuis le 2026-10-03 | [V] |
| Statut de l'étude | `workflow/lib-split-study/` est **non suivi par git** (`??`), aucun ADR, aucune mention dans le plan ni dans `STATUS.md` ; `existing/frameworks-analysis/aclida_terminal_libs_spec.md` reste le document « canonique » | [V] |

### Ce que P7e change pour le découpage

P7e n'a touché aucune frontière de crate, mais il installe des **précédents** utiles à D1 :

- **Privatisation d'API avant 1.0.0 comme politique** : `Exit_Code_Store`, `Command_Registry`, le registre de hooks
  (`Hook_Vector` privé, `Hook_Entry`/`Hook_Vectors` retirés, Q8), `Dump_Input` privé avec un constructeur unique
  (`study.md:45`, § D lignes 686-687). Rendre `Terminal_Buffer` privé (record public aujourd'hui,
  `libs/aclida_terminal/src/aclida-terminal.ads:140-143`) suit exactement cette ligne [V].
- **Points d'entrée qui renvoient un `Result`** (Q7 : `Set_Mode`, `Set_Options_Format_Config`, `Add_Dump_*`) : c'est
  le même style d'erreur qu'il faudra pour un `Open`/snapshot de terminal qui ne lève pas d'exception [I].
- **État par racine des raccourcis intégrés** (P7e-15a) et **finalisation d'urgence** (P7e-15b) : ils écrivent sur
  `Stderr` via `Aclida.Terminal` dans `root_command.adb` (corps hors SPARK). Le couplage est plus profond en
  logique, mais pas en API : la signature `Run (…, Stdout, Stderr : aliased in out Aclida.Terminal.Terminal)` est
  inchangée (`libs/cli/src/aclida-cli-commands-root_command.ads:1884-1888`, l'étude citait 1857-1858) [V].
- **Pipeline de diagnostics** (D-b/D-f ordre d'enregistrement, D-c/D-d/D-e spans) : le rendu reste dans
  `root_command` (Off) et `Aclida.CLI.Diagnostics.Rendering` (Off, `aclida-cli-diagnostics-rendering.ads:52-53`). Le
  lot 1b (D-i + D-m, « Rendering (root_command, SPARK Off) », `d-i-polarity-design.md:68`) et T3-13 (traduction au
  rendu) **touchent ces mêmes unités** → tout lot de présentation doit venir **après** 1b et T3-13 [V pour le
  périmètre, I pour l'ordre].

## 2. Revalidation des constats F1–F8

| # | Constat (SYNTHESIS § 1) | À HEAD | Preuve à HEAD |
|---|---|---|---|
| F1 | Statique uniquement : pas d'entrée, runtime, éditeur, plein écran, widgets, process/PTY | **Vrai** | `libs/layout/src/aclida-layout.ads:8-10` (paquetage vide) ; roadmap tier 4 : 10 features en attente, toutes de sortie/prompt (`STATUS.md:134-136`) [V] |
| F2 | Deux modèles de texte stylé : ANSI-dans-la-chaîne (`reflow`) vs texte + spans (`aclida_terminal`) | **Vrai** | `libs/reflow/src/aclida-reflow.ads:12-14,21,31` ; `libs/aclida_terminal/src/aclida-terminal.ads:135-143` [V] |
| F3 | `style` cache des I/O (cache de fond, XTVERSION, `Termicap.Capabilities.Get` en paramètre par défaut) → zéro SPARK | **Vrai** | défauts `:= Termicap.Capabilities.Get` à `aclida-style.ads:556,585,589` et `.adb:833,843,850` ; XTVERSION `.ads:698-713` ; cache `.ads:759-769` ; **0 pragma `SPARK_Mode`** dans `aclida-style.ad[sb]` ; surcharge pure existante `.adb:879` [V] |
| F4 | Largeur/césure dupliquées | **Vrai** | `Word_Wrap` local `libs/cli/src/aclida-cli-help-layout.adb:81-150` sur `Aclida.Style.Visible_Width` (`:104,137`) ; `Display_Width` = `Code_Point_Length` (`aclida-terminal.adb:314-317`) [V] |
| F5 | `cli` (cible de preuve 1.0.0) dépend de `style` + `aclida_terminal` non prouvés et expose leurs types | **Vrai** | `libs/cli/alire.toml:47-49` ; `Help_Styles` 13 rôles `Aclida.Style.Style_Type` (`aclida-cli-help.ads:368-380`) ; `Renderer_Func` renvoie `Terminal_Buffer` (`:715`) ; `Error_Styles` (`aclida-cli-errors.ads:286-289`) ; `Run` avec `Aclida.Terminal.Terminal` (`root_command.ads:1887-1888`) ; `Termicap.Dimensions` dans deux specs publiques (`aclida-cli-diagnostics-rendering.ads:50,72`, `aclida-defaults.ads:46`) [V] |
| F6 | Empaquetage tenu par les pins `path` : `style` compile `../common/src` ; contraintes insatisfiables | **Vrai, et plus grave** (voir N1) | `libs/style/aclida_style.gpr:8` ; `anystrings ~0.1.0` (common, style, reflow, terminal) vs `~0.3.0` (cli, layout), anystring est `0.3.0-dev` ; `umwi ~0.1.0` (style, reflow, terminal) vs `~0.2` exigé par anystrings, umwi est `0.2.0` [V] |
| F7 | termicap possède raw mode, sondes bloquantes, handler SIGWINCH ; `Detect` écrit déjà une requête DA1 | **Vrai** | `../termicap/src/termicap-osc.ads:128,138,349` (session `/dev/tty`, garde `Is_Raw`) ; `termicap-sigwinch.ads:43` (Off), `:53-67` (`Install`, self-pipe) ; `termicap-capabilities.ads:158-161` (`Detect`, `Side_Effects`, DA1) [V] |
| F8 | Granularité inversée | **Vrai** | trois crates mono-paquetage pour le texte statique, aucune pour l'interaction ; `cli` 74,9 kLOC [V] |

### Constats nouveaux (N1–N7)

- **N1 — `cli` n'a pas de dépendance sur `aclida_common`.** Son manifeste liste anystrings, functional, gnatprove,
  sparklib, termicap, `aclida_style`, `aclida_terminal` (`libs/cli/alire.toml:42-49`) ; 16 fichiers de `libs/cli/src`
  utilisent pourtant `Aclida.Results` / `Errors` / `Conversion` / `Containers`. Ils les reçoivent parce que
  `aclida_style.gpr:8` compile `../common/src`. `STATUS.md:123-124` le note déjà (« `aclida_style` as the only provider
  of the root `Aclida` package »). Conséquence : X9 n'est pas de l'hygiène optionnelle, c'est un **prérequis de toute
  publication** et de toute séparation de `style` [V].
- **N2 — Les 26 checks « de `style` » sont ceux de `common`.** `tools/proof_baseline/style.txt` et `common.txt` ont
  les mêmes 26 lignes (fichiers `aclida-conversion.adb`, `aclida-errors.adb`, `aclida-containers-string_vectors.adb`,
  seul le préfixe de crate diffère) ; `style` n'a aucun `SPARK_Mode`, donc « `style` prouve » est vide de sens. Le
  plan (lot 9 « 26 + 26 », `2026-11-22-road-to-1.0.0.md:46`) compte deux fois le même travail ; la fiche T3-9 le dit
  déjà (« one item fixes both crates », `track3-spark-prep.md:659`) [V].
- **N3 — Aucun check ouvert de `cli` n'est dans la présentation.** Les 127 se répartissent : parser 46+9, lexer 27+4,
  `command.adb` 27 + `.ads` 2, `command-options.adb` 6, `spark-containers-parameter_checks.ads` 6
  (`tools/proof_baseline/cli.txt`). Un lot de présentation ne refait donc **aucun** des lots 6–8 [V].
- **N4 — Les corps help/diagnostics sont `Off` à cause de la présentation, sans frontière documentée.**
  `aclida-cli-help-list_layout.adb:24-26` : « reach the termicap capability cache and the style background-detection
  cache, are SPARK_Mode => Off islands (KI-039) ». `Diagnostics.Rendering` est `Off` en entier ;
  `help-renderer.adb`, `help-builder.adb`, `help-layout.adb` ont des corps `Off`. `docs/proof/boundaries.md` ne
  contient que B-CB-1/2/3, B-VAL-1/2, B-I18N-1, B-OCC-1, B-ARITY-1, B-SLICE-1 : **aucune entrée de présentation**. Or le
  critère 1.0.0 n'admet d'`Off` que « unavoidable (I/O, calls into user code) » (`road-to-1.0.0.md:9-12`). T3-4 devra
  donc soit justifier ces îlots, soit les supprimer : D1 est **dans** le chemin critique du 1.0.0, pas à côté [V].
- **N5 — L'exposition publique réelle est petite.** Hors `obj/` générés : 2 sources d'exemples
  (`help_demo/src/help_demo_scenarios.adb`, `help_styles_demo/src/help_styles_demo_main.adb`), 15 fichiers de tests
  `cli` sur 233, 1 fichier de `docgen`, 3 pages du guide (`api-command.md:56-63`, `api-help.md:158-214`,
  `customize-help.md:193`), 7 fichiers d'exigences (38 mentions de `Style_Type`/`Terminal_Buffer`) [V]. Garder les
  noms de **paquetages** `Aclida.Style` / `Aclida.Terminal` rend la migration quasi invisible pour ces fichiers [I].
- **N6 — Le contrat d'offset de `Terminal_Buffer` est toujours ambigu.** `aclida-terminal.ads:105-106` dit « code-point
  index » ; `:118` et le corps (`aclida-terminal.adb:215`, `String_Types.Length`) comptent des unités de stockage. Le
  record est public (`:140-143`), donc l'invariant « jamais d'ANSI dans `Text` » dépend de l'appelant
  (`Plain`, `aclida-terminal.adb:208-210`). C'est un défaut de contrat public, à corriger avant 1.0.0 [V].
- **N7 — La clôture de `docgen` contient deux propriétaires des mêmes sources.**
  `libs/docgen/config/aclida_docgen_config.gpr:2-3` importe `aclida_cli.gpr` (→ `aclida_style.gpr`, qui contient
  `../common/src`) **et** `aclida_common.gpr` (Source_Dirs `"."`, `"src"`). Le binaire existe (2026-11-17), donc le
  build l'accepte aujourd'hui ; le mécanisme (même chemin de fichier, double objet de bibliothèque ?) n'est pas
  établi. À trancher dans le spike X5 [V pour les imports, I pour l'effet].

## 3. Revalidation des correctifs X1–X9

| Fix | Contenu | Statut à HEAD | Commentaire |
|---|---|---|---|
| X1 | Placer 1.0.0 dans le plan ; le contrat de présentation fait-il partie du 1.0.0 ? | **Ouvert, plus urgent** | N3 + N4 : le coût de preuve d'un basculement est faible côté lots ouverts, mais T3-4 l'exige de fait. Voir D1 (§ 4). |
| X2 | Tâches : cœur séquentiel SPARK, tâches dans un enfant Off, adaptateur Jorvik optionnel, spike 1 j | **Vrai, non urgent** | Aucun `task` dans `cli`/`style`/`aclida_terminal` (seulement des objets protégés, compatibles sans profil) [V]. Ne concerne que `tui`, après 1.0.0. |
| X3 | Gold sur le contenu texte impossible à énoncer | **Vrai** | `914f551` rend `String_Type` privé sur deux backends : un type privé est le support naturel d'une fonction fantôme `Model`, mais elle devrait exister sur les 5 backends ; pas fait [V/I]. |
| X4 | Bail `Terminal_Control` exclusif | **Vrai, non urgent** | termicap inchangé. Ne s'impose qu'avec l'entrée/raw mode (phase 3 de la synthèse). |
| X5 | Graphe de dépendances constructible + consommateurs vides | **Vrai, et déjà utile aujourd'hui** | N1 et N7 montrent que la clôture *actuelle* n'est pas vérifiée hors pins `path`. Spike faisable maintenant (§ 5). |
| X6 | Hygiène des preuves de l'étude | **Vrai** | Documents de l'étude inchangés depuis le 21/11. Sans effet sur D1. |
| X7 | Lacunes du catalogue (DEC 2026, OSC 52, restauration sur sortie anormale, OSC 9;4, titre/notifications) | **Vrai** | Sans effet avant 1.0.0, sauf : la restauration sur sortie anormale n'a pas d'objet tant que `cli` ne passe pas en raw mode [I]. |
| X8 | Enregistrement de capacités propre à `text` ; aucun paramètre par défaut d'une spec pure n'appelle une fonction `Side_Effects` | **Vrai, et applicable dès maintenant** | Les trois défauts `:= Termicap.Capabilities.Get` de `aclida-style.ads:556,585,589` sont exactement le cas visé. C'est le cœur de l'option C. |
| X9 | Contraintes de version unifiées ; un seul propriétaire par répertoire source | **Vrai, devient bloquant** | N1 : `cli` dépend implicitement de `common` via `style`. Le plus petit lot utile, faisable maintenant (§ 5). |

## 4. Décisions D1–D7

### D1 — Le contrat de présentation de la CLI fait-il partie du 1.0.0 ? (critique)

**La question, en clair.** L'API publique de `aclida_cli` nomme aujourd'hui des types de deux autres crates :
`Aclida.Style.Style_Type` (les 13 rôles de `Help_Styles`, les 4 de `Error_Styles`), `Aclida.Terminal.Terminal`
(les puits `Stdout`/`Stderr` de `Run`) et `Aclida.Terminal.Terminal_Buffer` (le retour d'un renderer de section).
Une fois 1.0.0 publié, déplacer ces types ou changer leur crate est une rupture semver → 2.0.0. Faut-il fixer leur
forme définitive avant 1.0.0, ou livrer tel quel et casser en 2.0.0 ?

**Options et conséquences aujourd'hui.**

| | A — phase 1 complète (étude) | B — livrer sur l'existant | **C — geler les noms, purifier la frontière** |
|---|---|---|---|
| Contenu | `aclida_text` (style pur + IR + largeur + césure), `aclida_vt` (encodeurs), refonte du writer `aclida_terminal`, bascule de `cli`, retrait de `style`/`reflow` | rien de plus que X9 (indispensable pour publier, N1) | X9 ; I/O de `Aclida.Style` (cache de fond, XTVERSION, défauts `Get`) déplacée dans `aclida_terminal`, snapshot pris par `Run`/`Open` et passé explicitement ; `Aclida.Style` en `SPARK_Mode => On` (au moins la spec) ; `Terminal_Buffer` privé + contrat d'offset fixé (N6) ; plus de `with Termicap` dans les specs publiques de `cli` ; noms de crates du 1.0.0 fixés (Q-B) |
| Ce qui reste après 1.0.0 | presque rien du socle | tout le découpage → **2.0.0 garanti** peu après | `vt`, IR renommée, migration `reflow`, `layout`, `interact`, `tui`, `document`, `platform` : **additifs** (nouvelles crates, paquetages `Aclida.Style`/`Aclida.Terminal` et types exposés par `cli` inchangés) |
| Taille [I] | étude : chemin critique ≈ 30 jours relatifs (p1a 20 ‖ p1b 10 → p1c 10 → p1d 10, `claude/proposed-split.md:337-342`), plus la preuve Gold de `text`/`vt` que X3 limite ; soit **3–4 lots L**, l'ordre de grandeur de toute la fin de Track 3 | **0** (+ X9, S–M) | **1 lot M/L** : X9 S–M (1–2 j), purification de `Style` M (2–3 j ; la surcharge pure existe déjà, `aclida-style.adb:879`), `Terminal_Buffer` privé M (2–3 j ; 15 fichiers de tests, guide `api-help.md`), specs sans `Termicap` S ; ≈ **6–9 jours** de lots, gates 5 backends compris |
| Churn d'API | fort sur les crates, faible pour les utilisateurs si les noms de paquetages restent | nul maintenant, total en 2.0.0 (tout utilisateur de `Run (…, Stdout, Stderr)`, des thèmes d'aide ou d'un renderer de section) | faible : `Terminal_Buffer` devient privé (accès par fonctions), `Current_Background_Mode` / `Hyperlink_Capabilities` changent de paquetage ; 2 exemples, 15 tests, 3 pages du guide (N5) |
| Effet preuve | `cli` atteint des crates Gold ; corps help/diag rendables On | T3-4 doit justifier les îlots help/diag `Off` par « détection cachée dans une crate de valeurs » — hors de la lettre du critère (N4) ; `aclida_style` publié avec 0 ligne SPARK | la raison écrite des îlots (`list_layout.adb:24-26`) disparaît ; les îlots restants deviennent une frontière nommée « présentation » ou passent On (voir Q-D) |
| Preuve « une fois ou deux » | une fois, mais plus tard | lots 6–8 une fois ; les unités de présentation **deux fois** (1.0.0 puis 2.0.0) + réécriture de `boundaries.md` | une fois : N3, aucun check ouvert n'est dans les unités touchées ; T3-4 se fait sur la forme finale |

**Placement dans le plan (option C) [I].** Nouveau lot **2b** « contrat de présentation », après le lot 1b (D-i/D-m,
rendu des diagnostics) et le lot 2 (T3-13, traduction au rendu) qui touchent les mêmes unités, et avant le lot 10
(T3-4). Il est disjoint des lots 3–8 (parser, lexer, command, génériques numériques) et peut tourner en parallèle
dans son propre worktree, avec une seule zone de conflit : `root_command.adb` (10 217 lignes). Le lot 9 (T3-9) se
réduit à 26 checks, pas 52 (N2), et devient trivial à mesurer une fois X9 fait.

**Recommandation de l'étude** : A (Claude Q3, Opus R1). **Ma recommandation : C.** Je rejoins l'étude sur le fond
(le contrat de présentation doit être fixé avant 1.0.0, B garantit une 2.0.0 et publie une crate sans SPARK), mais pas
sur l'ampleur : ce qui est irréversible au 1.0.0, ce sont les **noms** (crates du closure, paquetages et types que
`cli` expose) et la **pureté** de ce que `cli` appelle. L'IR `Terminal_Buffer` (texte sans ANSI + spans) est déjà la
bonne (`claude/current-split-assessment.md` § 3.5) ; `vt`, `layout` et la suite n'entrent pas dans l'API de `cli`
au 1.0.0 et peuvent arriver ensuite sans rupture. C coûte environ un dixième de A et supprime le 2.0.0 que B rend
certain.

### D2 — Granularité de l'interaction et de la TUI

**Question.** Une seule crate `aclida_interact` (prompts, éditeur de ligne, progression, fuzzy, keymaps) et une seule
`aclida_tui` (runtime + widgets), ou des crates séparées (`editor`, `prompts`, `progress`, `runtime`, `widgets`) ?
**Aujourd'hui** : aucun code n'existe ; la décision n'affecte ni 1.0.0 ni la preuve de `cli`. Seule conséquence
immédiate : les noms à réserver si l'on publie (§ 6). **Étude** : A (11 crates + docgen) avec déclencheurs de
découpe. **Moi** : d'accord avec A, **provisoire**, à re-trancher au démarrage de la phase « interact » ; ne pas
réserver de noms dans l'index d'ici là.

### D3 — Posture vis-à-vis des tâches Ada

**Question.** Le runtime TUI impose-t-il le profil Jorvik (partition entière : toute application qui l'utilise perd
`select`, les tâches dynamiques…), ou bien cœur séquentiel SPARK + tâches dans un enfant `Off` + adaptateur Jorvik
optionnel ? **Aujourd'hui** : `cli`, `style`, `aclida_terminal` n'ont aucune tâche, seulement des objets protégés
[V] ; rien ne contraint le 1.0.0. **Étude** : A + spike d'un jour. **Moi** : d'accord. Règle à écrire dès
maintenant dans l'ADR : **aucune crate du closure de `cli` n'impose de profil de partition**.

### D4 — Gold sur le contenu du texte

**Question.** Les propriétés du type « la césure conserve le contenu », « annuler restaure le texte » exigent un modèle
fantôme du contenu de `String_Type` (suite de points de code). On l'ajoute à anystrings (A), on prouve en Gold sur des
enregistrements d'indices avec `String_Type` en stockage seul (B), ou on se limite à AoRTE + propriétés de longueur
(C) ? **Aujourd'hui** : `914f551` n'apporte pas ce modèle ; il rend `String_Type` privé sur deux backends, ce qui
rendrait A plus naturel mais à écrire 5 fois [V/I]. Aucun impact sur le critère 1.0.0 (AoRTE + unités Gold
désignées, ADR-0003). **Étude** : B maintenant, A plus tard. **Moi** : d'accord ; avec l'option C de D1, aucune
crate « Gold sur le texte » n'est livrée avant 1.0.0, donc D4 peut attendre la phase `text`.

### D5 — Faire évoluer termicap ?

**Question.** termicap reste-t-il figé (sondes avant le bail uniquement, coût de liaison accepté pour les crates
pures), ou le découpe-t-on en `termicap_core` (pur : couleurs, downsampling, largeur de cellule, parseurs) +
`termicap` (détection, FFI), avec une interface de transport de sonde ? **Aujourd'hui** : termicap est en `1.0.0`
dans son manifeste, inchangé depuis le 2026-10-03 [V]. Avec C, `Aclida.Style` pur dépend encore des types de
couleur de termicap (règle « pas de second modèle de couleur »). **Étude** : A maintenant, B quand termicap bouge.
**Moi** : d'accord. Nuance de publication : une fois termicap dans l'index, `termicap_core` reste ajoutable sans
rupture (nouvelle crate) ; rien ne presse.

### D6 — Plancher Windows

**Question.** Windows 10+ (VT + enregistrements console + ConPTY, repli texte brut sur l'ancien conhost), ou en plus un
moteur de rendu Win32 hérité ? **Aujourd'hui** : la CI ne tourne que sous `ubuntu-latest` (`.github/workflows/ci.yml`,
aucun runner macOS/Windows) [V] ; l'écriture Windows passe par `_write` du CRT avec une classification EPIPE
incomplète (`libs/aclida_terminal/src/aclida_terminal_errno.c`, cité `:26` par l'étude) [V pour la CI]. Or
`aclida_terminal` est dans le closure du 1.0.0. **Étude** : A. **Moi** : d'accord avec A pour la cible, et **une
phrase est nécessaire avant 1.0.0** dans les « Known limitations » (lot 11, P8/P9) : niveau de support Windows et
macOS réellement testé.

### D7 — Garantie pour la saisie secrète

**Question.** Pour les prompts de mot de passe : seulement « pas d'écho, pas d'historique, pas de journal » (A), plus
effacement mémoire au mieux (B), ou effacement strict, qui casserait l'uniformité de `String_Type` (C) ?
**Aujourd'hui** : aucun prompt n'existe (PASSWORD-PROMPTS en attente, tier 4) ; zéro impact sur 1.0.0. **Étude** : A,
B plus tard. **Moi** : d'accord.

### Décisions qui manquent à la liste

- **Q-B — Noms des crates du closure 1.0.0.** Aujourd'hui `aclida_style` porterait `Aclida.Style` ; dans la cible, ce
  paquetage vit dans `aclida_text`. Publier `aclida_style` 1.x puis la retirer est du bruit dans l'index. Choix :
  renommer la crate `aclida_style` → `aclida_text` dans le lot 2b (paquetage `Aclida.Style` inchangé), ou garder
  `aclida_style` pour toujours et y loger la suite du texte. Coût du renommage [I] : manifestes, `.gpr`,
  `tools/prove_lib.sh`, `tools/prove.sh`, `tools/proof_baseline/style.txt`, baseline de couverture, CI ; S–M.
- **Q-D — Périmètre `Off` de T3-4 pour la présentation.** Après C, les îlots help/diagnostics restent-ils `Off` avec une
  frontière nommée (par exemple `B-PRES-1`, « rendu de présentation, aucun état du parseur modifié »), ce qui dépasse
  la lettre de Q9 (« I/O, user code »), ou passent-ils `On` (≈ 4,7 kLOC : renderer 1 418, builder 1 729, list_layout
  470, layout 215, diagnostics-rendering 886 ; L+) ? C'est une vraie décision humaine sur le critère du 1.0.0.

## 5. Actions de phase 0 faisables maintenant (quelles que soient D1–D7)

| # | Action | Taille | Risque | Remarque |
|---|---|---|---|---|
| P0-1 | Committer `workflow/lib-split-study/` (étude + cette mise à jour) | S | nul | Aujourd'hui non suivi : une revue externe ou un dépôt public ne le verraient pas. |
| P0-2 | **X9a** : unifier les contraintes (`anystrings ~0.3`, `umwi ~0.2`) dans `common`, `style`, `reflow`, `aclida_terminal` | S | faible | Manifestes seulement ; les pins `path` ne changent pas. Gate 5 backends (dépendances recompilées). |
| P0-3 | **X9b** : `cli`, `aclida_terminal` et `docgen` dépendent de `aclida_common` ; `aclida_style.gpr` cesse de compiler `../common/src` ; `style` dépend de `aclida_common` | S–M | moyen (régénération des configs Alire, registre de preuve, baseline `style.txt` qui doit se vider des 26 doublons, N2) | Prérequis de C et de toute publication (N1). Bon candidat pour remplir un trou entre deux lots. |
| P0-4 | Retirer la dépendance déclarée et inutilisée de `reflow` et `layout` sur `aclida_style` | S | faible | `aclida-reflow.ads:56-58` dit qu'elle ne sert qu'à éviter une dérive de version avec `layout`, lequel est vide. |
| P0-5 | **Spike X5 réduit** (hors dépôt, `/tmp`) : consommateurs vides (a) `aclida_cli` seul, (b) `aclida_cli` + `aclida_common`, (c) pins `path` remplacés par des contraintes de version pour simuler une résolution d'index | S–M (≤ 1 j) | nul pour le dépôt | Répond à N7 et chiffre Q11 (publication). À confier à un runner Haiku (règle « delegate background runs »). |
| P0-6 | Corriger le commentaire d'offset de `Terminal_Buffer` (N6) | S | nul | Documentation seule ; la privatisation va dans C. |
| P0-7 | Mention « expérimental, hors 1.0.0 » pour `style`, `reflow`, `layout` dans `README.md` / leurs `AGENTS.md` / `STATUS.md` | S | nul | Utile avant toute ouverture du dépôt (§ 6). |
| P0-8 | ADR « terminal suite split » au statut *Proposed* qui remplace § 0.2/§ 3 de `aclida_terminal_libs_spec.md` | S–M | nul | Après réponse à D1/Q-B ; fixe la règle « aucun profil de partition dans le closure de `cli` » (D3) et X8. |
| — | Spike tâches X2 | S | — | **Pas maintenant** : utile seulement avant la phase `tui`. |

Ordre conseillé : P0-1, P0-6, P0-7 (documentation, gratuits) ; P0-5 (renseigne P0-3 et Q11) ; P0-2 + P0-3 + P0-4
ensemble, dans un seul lot avec une seule gate 5 backends, ou directement comme première étape du lot 2b.

## 6. Ouverture du code avant 1.0.0

**Faut-il trancher le découpage avant de rendre le dépôt public ?** Non pour l'essentiel, oui pour une petite partie.

- **Ce qui est vraiment irréversible**, c'est la soumission à l'**index Alire** (lot 12) : un nom de crate publié y
  reste, et les utilisateurs l'écrivent dans leur `alire.toml`. Un dépôt GitHub public sans release ni entrée dans
  l'index peut encore renommer des crates et des paquetages ; il y a seulement du bruit pour les premiers lecteurs
  [I].
- **Ce qu'il faut avoir tranché avant d'ouvrir** : D1 et Q-B. Des regards extérieurs vont commenter précisément la
  forme de l'API publique (`Run` avec ses puits, thèmes d'aide, renderers) ; mieux vaut qu'ils commentent la forme
  visée. Le reste (D2–D7) peut rester ouvert, et même gagner à être discuté en public.
- **Effet de bord favorable [I, d'après la politique GitHub connue, non vérifiée ici]** : un dépôt public ne
  consomme pas le quota de 2 000 min/mois des runners standard. Cela lève la contrainte du mémo « GitHub Actions
  quota » et rend possibles les runners macOS/Windows qui manquent (D6).
- **Hygiène avant ouverture** [V] : `meta/aclida/alire.toml` a `maintainers = ["maintainer@example.com"]` et
  `website = "https://github.com/adarium/aclida"` alors que le remote est `adarium-labs/aclida` ; `existing/` est bien
  ignoré (`.gitignore:40`), donc les clones tiers ne fuient pas. À vérifier par l'humain (hors de ce passage) : le
  contenu de `.claude/`, `.opencode/`, `.omo/`, `AGENTS.md` et l'historique (adresses, chemins privés).

**Noms sûrs à exposer dès maintenant** (stables dans les deux pistes et dans la synthèse) :

| Nom | Sûr ? | Pourquoi |
|---|---|---|
| crate `aclida_cli`, paquetages `Aclida.CLI.*` | oui | cœur, présent dans toutes les cibles |
| crate `aclida_common` (`Results`, `Errors`, `Conversion`, `Containers`) | oui | inchangé dans la cible (« nothing else ») |
| crate `aclida_terminal`, paquetage `Aclida.Terminal` | oui pour le nom | contenu appelé à grossir (bail, entrée) ; `Terminal_Buffer` à privatiser (C) |
| paquetage `Aclida.Style` | oui si C garde le nom | la crate qui le porte est la question Q-B |
| crate `aclida_layout` | oui pour le nom | gardé dans la cible ; vide aujourd'hui |
| crate `aclida_docgen` | oui | outil, hors API |
| crates `aclida_style`, `aclida_reflow` | **non** | fusionnées dans `aclida_text` dans la cible : ne jamais les soumettre à l'index sous ces noms |
| crate méta `aclida` | à réserver | nom de famille ; il dépend aujourd'hui de `aclida_cli ^0.1.0` seul |
| `aclida_text`, `aclida_vt`, `aclida_interact`, `aclida_tui`, `aclida_platform`, `aclida_document`, `aclida_app` | ne pas publier | noms de travail ; D2 peut encore les changer |

## 7. Questions pour le propriétaire, par priorité

| # | Question | Ma réponse recommandée |
|---|---|---|
| 1 | **D1** : le contrat de présentation de `cli` est-il fixé avant 1.0.0 ? | **Oui, en version C** : un lot 2b (M/L, ≈ 6–9 j), après les lots 1b et 2, avant T3-4. Pas la phase 1 complète (A, ≈ 3–4 lots L), pas B (2.0.0 garanti). |
| 2 | **Q-B** : sous quels noms de crates publie-t-on le closure 1.0.0 ? | `aclida_common`, `aclida_terminal`, et `aclida_text` (renommage de la crate `aclida_style`, paquetage `Aclida.Style` gardé) ; `aclida_reflow` et `aclida_layout` hors du 1.0.0. |
| 3 | **X9 maintenant ?** (P0-2/3/4 : contraintes unifiées, `common` en vraie dépendance) | **Oui**, dans un trou entre deux lots ou en tête du lot 2b ; c'est un prérequis de la publication (N1), quelle que soit D1. |
| 4 | **Q-D** : après C, les îlots help/diagnostics restent-ils `Off` au 1.0.0 ? | **Oui, avec une frontière nommée `B-PRES-1`** documentée dans `boundaries.md` (rendu pur de présentation, aucun état du parseur, renderers utilisateur = appel de code utilisateur), en assumant l'écart avec la lettre de Q9 ; passage On après 1.0.0. |
| 5 | **Ouvrir le dépôt avant 1.0.0 ?** | **Oui, après les questions 1 et 2** et P0-1/P0-7 ; ne rien soumettre à l'index avant le lot 12. |
| 6 | **D6** : que dit le 1.0.0 sur Windows/macOS ? | Plancher A pour la cible ; au 1.0.0, « Linux testé en CI ; macOS et Windows non testés en CI » dans les Known limitations, sauf si des runners sont ajoutés (gratuits si le dépôt est public). |
| 7 | **D5** termicap | Figé (A) ; `termicap_core` éventuel plus tard, additif. |
| 8 | **D3** tâches | A + spike avant `tui` ; règle « aucun profil de partition imposé par le closure de `cli` » dans l'ADR. |
| 9 | **D4** Gold sur le texte | B maintenant, A (modèle fantôme dans anystrings) plus tard. |
| 10 | **D2** granularité | A provisoire (un `interact`, un `tui`), re-trancher au démarrage de la phase. |
| 11 | **D7** saisie secrète | A ; B plus tard. |

## Annexe — points vérifiés dans ce passage

`libs/cli/alire.toml:42-49` ; `libs/{common,style,reflow,aclida_terminal,layout}/alire.toml` (contraintes) ;
`../anystring/alire.toml:3,19` ; `../umwi/alire.toml:3` ; `../termicap/alire.toml:3` ; `libs/style/aclida_style.gpr:8` ;
`libs/docgen/config/aclida_docgen_config.gpr:2-3` ; `libs/cli/config/aclida_cli_config.gpr:2-7` ;
`libs/layout/src/aclida-layout.ads:8-10` ; `libs/style/src/aclida-style.ads:556,585,589,698-713,759-769` ;
`libs/style/src/aclida-style.adb:833,843,850,879` ; `libs/reflow/src/aclida-reflow.ads:12-31,56-58` ;
`libs/aclida_terminal/src/aclida-terminal.ads:105-106,118-143,221-230` ; `aclida-terminal.adb:208-221,314-317` ;
`libs/cli/src/aclida-cli-help.ads:103-107,368-380,715,763,1004` ; `aclida-cli-errors.ads:41,286-289` ;
`aclida-cli-help-renderer.ads:32-33,74,156` ; `aclida-cli-diagnostics-rendering.ads:49-53,72,78` ;
`aclida-defaults.ads:46` ; `aclida-cli-commands-root_command.ads:112,1845,1862,1884-1888,1969` ;
`aclida-cli-help-layout.adb:15,81-150,183` ; `aclida-cli-help-list_layout.adb:24-26` ;
`tools/proof_baseline/{cli,common,style}.txt` ; `docs/proof/boundaries.md` (titres `###`) ;
`docs/plans/2026-11-22-road-to-1.0.0.md:9-12,38-49` ; `docs/plans/2026-10-31-track3-spark-prep.md:570-584,653-671` ;
`workflow/track2-p7e/study.md:20-47,674-690` ; `workflow/track2-p7e/d-i-polarity-design.md:43-68,110` ;
`../termicap/src/termicap-osc.ads:128,138,349` ; `termicap-sigwinch.ads:43,53-67` ;
`termicap-capabilities.ads:158-161` ; `../anystring/src/strings/standard/string_types-width.ads:18-19` ;
`meta/aclida/alire.toml` ; `.github/workflows/ci.yml` ; `.gitignore:40` ; `git status` (étude non suivie) ;
`git diff 1d77d77d..HEAD` (crates de présentation).
