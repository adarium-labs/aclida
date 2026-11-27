# Study lot 1b : D-i (implication selon la polarité) et D-m (capacité des impliqués)

Date : 2026-11-27. Base : `main` a35e62d7 (branche `track2/lot1b-polarity`, worktree `lot1b-polarity`).
Auteur : agent study (Haiku 5.5), sur demande de l'orchestrateur. Aucun code, aucune exigence modifiés.
Plan : `docs/plans/2026-11-22-road-to-1.0.0.md`, ligne 1b (3.5-6 j, 3 sous-lots).
Sources : `workflow/track2-p7e/d-i-polarity-design.md` (note Astra, acceptée), `workflow/track2-p7e/study.md` (§0.1, §0.2, §C.2).

Légende : **[HEAD]** vérifié dans le worktree ce jour. **[DES]** tiré de la note Astra. **[HUM]** décision humaine
datée. **[PROP]** proposition de ce study. **[À VÉRIFIER]** à confirmer par un test ou une lecture dans le sous-lot.

Limite : `CLAUDE.md` n'existe pas dans le worktree (seul `~/.claude/CLAUDE.md` existe). `.opencode/ada-style-guide.md`
est absent (le `AGENTS.md` le cite). `existing/` est absent du worktree (gitignored) ; les frameworks ont été lus dans
`/home/heziode/workspaces/aclida-next/existing/frameworks/`. Le conseil Paseo (Terra/Astra) prescrit par `AGENTS.md`
**n'a pas été demandé** : voir §F, F7.

---

## 0. Décisions applicables et périmètre

| Date | Décision | Conséquence ici |
|---|---|---|
| 2026-11-24 | Q6 (a) [HUM] : D-i s'applique à la comparaison (`typed_constraints.adb`) ET à la plage ; une règle, une exigence. | Un seul mécanisme couvre `Typed_Comparison_Condition` et `Typed_Range_Condition`. |
| 2026-11-24 | Q7 / Q11 [HUM] : validation et `Result` seulement aux trois entrées publiques ; pas d'autre `Pre` publique. | Interdit tout `Pre` nouveau sur `Add`. La primitive de ce lot est une exception explicite (2026-11-26). |
| 2026-11-26 | D-i redessiné [HUM] : involvement selon l'issue ternaire réelle ; **primitive publique additive** ; défaut qui délègue à `Collect_Involved` pour `True` et ne donne aucun témoin pour `False` ; **lot dédié après KI-048** ; D-m corrigé dans ce lot. | Périmètre de ce study. Le *paramètre de polarité* approuvé est discuté en F1. |
| 2026-11-26 | D-e [HUM] : le texte et le span de D-e sont dans `llr_15_diagnostics.7` puces 3 ; `llr_9_val.17` n'est pas amendé pour D-e (commit `eb5ef360`). | Tout texte de `when …` et toute règle de span vont dans `llr_15_diagnostics.7`. |
| 2026-11-26 | Plan 1b [HUM] : « touche le renderer avant les lots de preuve ». | Le rendu est dans ce lot (sous-lot 3), avant les lots SPARK. |
| (politique) | Pas de code défensif : `Pre`, sous-types, `not null` au lieu de gardes ; pas de clamp ; jamais `Assume`. Framework AoRTE : pas de tampon borné alimenté par des données appelant. [MEM] | Le `if List.Count < MAX_INVOLVED` silencieux disparaît. Pas de cap arbitraire (F2). |
| Q5 [HUM, ouvert] | Nouveau msgid : seul `'{0}' is absent` en contexte `note` est prévu (note, catalogue). Tout autre nouveau msgid = question (§F). | §C.3. |

**Hors périmètre** (à ne pas toucher dans ce lot) :
- D-n (message d'exception UTF-8 invalide) : lot propre, cf. `study.md` §0.2.
- KI-045 (capacité 70 déclarations) : ce lot choisit une structure qui ne doit pas dépendre de cette capacité (F2).
- Famille `Root /= null` des `Pre` publiques (Q11, Track 3).
- Nœuds `Xor` / `Implies` : n'existent pas [HEAD] (`Implies` construit `Present → Must_Have`, `Exactly_One` construit `Always → Must_Have_Exactly_One`).
- Sémantique de `String_Equals` négatif : il garde son propre test de présence (`aclida-cli-types-constrained-strings.adb:1577-1578`) ; ne pas le remplacer par `Not(String_Equals)`.
- D-h, D-j, D-k : déjà traités ou sans rapport.

---

## A. État à HEAD : vérification de la note et écarts

### A.1 Affirmations de la note confirmées [HEAD]

- `Collect_Involved` n'est appelé que sur la condition de la règle en échec : `root_command.adb:4548-4551` (condition) puis `4552-4554` (effet).
- `And` collecte les deux côtés : `concrete_conditions.adb:389-397`.
- `Or` ne collecte que les côtés vrais, mais en appelant le **booléen** `Evaluate` : `concrete_conditions.adb:407, 410`.
- `Not` n'a aucun `Collect_Involved` ; `Always` / `Never` non plus.
- Une feuille présente n'ajoute que si présente : `Present` `concrete_conditions.adb:382` ; comparaison `typed_constraints.adb:312` ; plage `:326`.
- `Absent` n'a **pas** de `Collect_Involved` (une seule surcharge : `Present`, `concrete_conditions.ads:166`, `.adb:373`).
- Un leaf typé sur option absente vaut `False` : `Try_Get_Value` teste la présence d'abord (`typed_constraints.adb:47-50`).
- Comparaison et plage testent `Conversion_Failed` **avant** la présence : `typed_constraints.adb:119`, `:213` ; `Unknown` sans témoin.
- `Evaluate_With_Blocking` évalue l'effet pour `True` **et** `Unknown` ; `Blocking` vrai seulement si `Unknown` et effet en échec : `typed_rules.adb:221-233`, appelé à `root_command.adb:8512-8517` (la note cite 8443).
- Les leaves chaîne (5 types) n'ont pas de `Evaluate_Outcome` ni de lecture de `Conversion_Failed` : 0 occurrence dans `types-constrained-strings.adb`.
- `String_Equals` négatif absent : `Evaluate` renvoie `False` avant d'appliquer la négation (`:1577-1578`).
- Les 14 implémentations : 7 (`concrete_conditions.ads` 146, 175, 195, 230, 265, 292, 310) + 2 (`typed_constraints.ads` 139, 179) + 5 (`types-constrained-strings.adb` 1541, 1614, 1713, 1844, 1978).
- Le compte d'évaluation des tests porte sur un `Recording_Condition` nu (`aclida_constraint_diagnostics_tests.adb:1053-1205`).
- `Rule_Text` élide `Present(X)` devant `Not(X < 18)` : `concrete_conditions.adb:430-436` (`Implied` accepte tout `V` non-groupe, dont `Not`) et `:443-447`. **Bug confirmé**.
- Les textes D-e (`when {0}, the command line is not allowed`) sont en place : `root_command.adb:4720-4728`.

### A.2 Écarts et points absents de la note

| # | Écart | Preuve [HEAD] | Conséquence |
|---|---|---|---|
| 1 | **Numéros décalés.** Plage : le `if` est à 326 ; la note cite 322 (ligne du paramètre `Into`). Comparaison : `if` à 312 ; la note cite 308 (`Into`). Appel `Evaluate_With_Blocking` : 8512 (note 8443). Appel `Collect_Involved` : 4549 (note 4605 en P7d). | `typed_constraints.adb:312, 326` ; `root_command.adb:4549, 8512` | Ne pas se fier aux numéros de la note ; les sous-lots recitent par contenu. |
| 2 | **`Add` déduplique déjà** par (handle, rôle) ; la note le demande comme un fait à créer. Seul le plafond est à retirer. | `condition_interface.adb:56-67` | La déduplication ne doit plus se faire pendant la collecte (§B.1, contrainte C3). |
| 3 | **Le plafond existe à trois endroits**, pas un : `MAX_INVOLVED` (public, `.ads:213`), le garde silencieux de `Add` (`.adb:65`), et les tableaux `Index_Array (1 .. MAX_INVOLVED)` du rendu (`root_command.adb:4507`) pour `Conds`, `Missing`, `Forbidden`. `Missing (N_Missing) := J` (`:4572`) n'a aucun contrôle. | voir colonne | Sans borne, les tableaux du rendu débordent : ils doivent suivre (§B.6). Non mentionné dans la note. |
| 4 | **Le rendu ne reçoit pas l'issue ternaire.** `Constraint_Diagnostic (Root_Cmd, Rule, Result)` recollecte la condition (`:4493-4496`, `:4548-4551`) sans `Rel_Conversion_Failed` (défini `:4480`, passé seulement à `Evaluate_With_Blocking`, `:8517`). | voir colonne | Il faut transporter l'issue et les témoins du chemin d'évaluation vers le rendu (§B.4). |
| 5 | **Double évaluation déjà présente.** `Or.Collect_Involved` appelle `Evaluate` sur ses deux fils, en plus de l'évaluation de l'issue ; la recollecte (#4) refait donc ce parcours pour une règle en échec. Les feuilles et `And` ne réévaluent pas (seul `Or` le fait). Aucun test ne le voit (le test `:1205` porte sur une feuille nue). | `concrete_conditions.adb:407, 410` | Le test T17 (§E1) doit échouer à HEAD. C'est un défaut de plus, à corriger par ce lot. |
| 6 | **Conflation présence condition / effet.** `Constraint_Diagnostic` met dans `Conds` les `Role_Present` de la condition et ceux de `Must_Have_Exactly_One` (`:4563-4566` ; `concrete_effects.adb:556`). Une condition `Present(c)` + `Exactly_One(a, b)` avec `a, b` présents listerait `c` à tort. | voir colonne | **À VÉRIFIER** par T25 à HEAD. La séparation condition / effet (§B.4) le corrige. |
| 7 | **`llr_9_val.4` ne parle que de présence** (`llr_9_val.yaml:100-120`) : il n'y a aucun texte d'involvement à amender, il faut en ajouter. | voir colonne | Amendement = ajout (§D.1). |
| 8 | **`llr_9_val.17` couvre déjà `Unknown` et le court-circuit** (`:380-407`). | voir colonne | Amendement limité (§D.2). |
| 9 | **`llr_15_diagnostics.7` dit « null default »** (`llr_15_diagnostics.yaml:163-~200`). Dernier identifiant : **17** (libre : 18). `llr_9_val` : dernier identifiant **36** (libre : 37). | voir colonne | Réécriture de la puce « primitive » ; nouvelles LLR numérotées 37 et 18 (§D.4). |
| 10 | **Docs qui citent `Collect_Involved` / « null primitive »** : ADR-0030 (`:171-172`, `:273-274`), `docs/tech-specs/diagnostics.md:98`, `docs/improvement-backlog.md:225`. `MAX_INVOLVED` n'est cité dans aucun doc. | grep | Mettre à jour ADR + tech-spec (§D.5). |
| 11 | **Aucun test ne nomme `Collect_Involved` ni `MAX_INVOLVED`** : tout passe par `Root.Run`. Les tests D-i prévus (`Test_Range_Rule_Absent_Option_Is_Involved`, etc.) n'existent pas. | grep `libs/cli/tests` | Noms libres ; tests de comportement via `Root.Run` (§E1). |
| 12 | **Extensions de test** : `Recording_Condition` (`aclida_constraint_diagnostics_tests.adb:56`), `Application_Condition` (`aclida_validation_tests.adb:684`), `Applied_Condition` et `Opaque_Inner` (`aclida_command_serialization_aclida2_tests.adb:1943, 1965`). `Opaque_Condition` (note) : présent dans un seul fichier de test, type exact **À VÉRIFIER**. | grep | Les extensions ne surchargent que `Evaluate` : le défaut doit rester sûr (§B.8). |
| 13 | **Cible `run-all-backends` absente** du `Makefile`. Les backends passent par `STRING_TYPE=<b> gmake test` (`Makefile:101, 207`) et `gmake e2e E2E_ARGS=--all-backends` (`:217`). | grep Makefile | Gates reformulés (§E, gates). |
| 14 | **Statuts SPARK** : `N/A` dans `condition_interface.ads:33`, `concrete_conditions.ads:31`, `typed_constraints.ads:45`, `typed_rules.ads:46`, `concrete_effects.ads:28`. `root_command.ads` sans `SPARK_Mode`. `types-constrained-strings.ads:90` : `SPARK_Mode => On` (spec). Corps : `SPARK_Mode => Off` (`.adb:30`, `:531`, `:536`). | voir colonne | Une seule unité peut porter une preuve : la spec des chaînes (§B.7). |
| 15 | **Proof baseline** : aucune entrée des unités touchées dans `tools/proof_baseline/cli.txt` (grep sur les noms d'unités). | grep | `prove-diff` attendu NEW 0. |
| 16 | **Empreinte réelle des textes** : aucun test ni scénario bbt ne fige un texte de règle négative ou d'absence (`is absent` n'apparaît que dans des messages de test ou des commentaires ; `package_manager_app.md:51` est de la prose). | grep `libs/cli/tests`, `libs/cli/examples` | Risque de régression de texte faible ; à confirmer par la suite complète en E3. |

---

## B. Conception détaillée

### B.1 Primitive publique (recommandation, voir F1)

Ajout dans `Aclida.CLI.Validation.Condition_Interface` (paquet `N/A`) :

```ada
--  Explains Self: evaluates it once (Kleene, as Evaluate_Outcome) and appends
--  its witnesses for the outcome it gets: True -> the arguments that make it
--  true, False -> the arguments that make it false (an absent argument
--  included), Unknown -> none.  Returns that outcome.
function Explain
  (Self              : Condition_Interface;
   Is_Present        : not null Argument_Present_Function;
   Get_Value         : Argument_Value_Function := null;
   Conversion_Failed : Argument_Conversion_Failed_Function := null;
   Into              : in out Involvement_List) return Condition_Outcome;
```

- **Défaut** : `Outcome := Evaluate_Outcome (...)` (une seule évaluation) ; si `Outcome = Condition_True`, appeler
  `Collect_Involved` (défaut approuvé pour `True`) ; **aucun témoin pour `False`** ; retourner `Outcome`.
  Une extension qui ne surcharge que `Evaluate` garde sa sortie (non-régression, T26).
- **Pas de `Pre`.** Pas de plafond. Pas de garde.
- `Collect_Involved` reste public et déclaré comme aujourd'hui (approbation 2026-11-26). Ses surcharges de bibliothèque
  deviennent le cas `True` de `Explain`, un seul chemin de code.

Nouveau rôle, côté condition uniquement :

```ada
type Involvement_Role is
  (Role_Present, Role_Value, Role_Missing, Role_Missing_Any, Role_Forbidden,
   Role_Absent);   --  NEW: the condition is true because this argument is absent
```

`Role_Missing` reste le rôle côté effet. `Role_Absent` n'apparaît jamais dans une liste d'effet. Le `case` du rendu
(`root_command.adb:4562-4578`) doit recevoir un bras : la compilation l'impose (aucun `others`).

### B.2 Émission des témoins par type (règle « témoins de l'issue propre »)

Chaque nœud émet selon **sa propre issue** ; le parent ne garde ou ne jette que ce qu'il faut (B.3). Cela réalise
la table de la note sans paramètre de polarité.

| Type (fichier:ligne) | Issue `True` | Issue `False` | Issue `Unknown` |
|---|---|---|---|
| `Present(X)` (`concrete_conditions.ads:146`) | `Role_Present X` | `Role_Absent X` | aucun |
| `Absent(X)` (`:175`) | `Role_Absent X` | `Role_Present X` | aucun |
| `And(L,R)` (`:195`) | les deux côtés (`True`) | côtés d'issue `False` seulement | aucun |
| `Or(L,R)` (`:230`) | côtés d'issue `True` seulement | les deux côtés (`False`) | aucun |
| `Not(X)` (`:265`) | témoins de `X` tels quels (`X` = `False`) | témoins de `X` tels quels (`X` = `True`) | aucun |
| `Always` (`:292`) / `Never` (`:310`) | aucun | aucun | — |
| `Typed_Comparison` (`typed_constraints.ads:139`) | `Role_Value X` | X absente : `Role_Absent X` ; X présente : `Role_Value X` | si `Conversion_Failed X` : aucun |
| `Typed_Range` (`:179`) | idem comparaison | idem comparaison | idem |
| `String_Equals` (`types-constrained-strings.adb:1541`) | `Role_Value X` | X absente : `Role_Absent X` ; présente sans valeur typée : `Role_Value X` **À VÉRIFIER** | voir F5 |
| `String_One_Of` (`:1614`), `String_Length` (`:1713`), `String_Pattern` (`:1844`), `String_Char_Set` (`:1978`) | idem | idem | voir F5 |
| `String_Equals` négatif | idem, avec son propre test de présence (`:1577-1578`) | X absente : `Role_Absent X` | voir F5 |

Remarques :
- `Absent` a donc pour témoin de `True` l'absence elle-même (`Role_Absent`), ce qui rend `Not(Present X)` et
  `Absent X` cohérents.
- `Not` ne transforme rien : son enfant a déjà émis les témoins de *son* issue, qui sont exactement ceux que la
  table demande au `Not`.
- Un leaf `Unknown` n'émet rien ; un composé `Unknown` n'émet rien (`Not(And(Unknown, False))` : `And` vaut `False`,
  seul le côté `False` est un témoin, donc `Not` vaut `True` avec ce témoin).
- Le court-circuit (`and then` après `False`, `or else` après `True`) n'évalue pas le côté suivant : il n'émet
  donc rien. Aucun témoin d'un nœud non évalué.

### B.3 Mécanisme : une passe, pas de réévaluation

Contrainte de la note : chaque prédicat utilisateur est évalué **une fois** (`Recording_Condition`, T17, T18).

- Chaque composé évalue ses fils une fois, dans l'ordre de l'évaluation courte, et **garde ou jette** leurs témoins
  après coup : `mark := Into.Count` avant le fils ; après le fils, si son témoin n'est pas retenu, on revient à
  `mark` (*truncate*).
- Règles de rétention (issue du composé) :
  - `And` : `True` → garder les deux fils ; `False` → garder les fils d'issue `False`, jeter les autres ;
    `Unknown` → jeter tout.
  - `Or` : `True` → garder les fils d'issue `True`, jeter les autres ; `False` → garder les deux ; `Unknown` → jeter tout.
  - `Not` : rien à jeter (`B.2`).
- **Contrainte C3 (déduplication).** `Add` ne doit plus dédupliquer pendant la collecte. Si un témoin identique
  existe déjà dans `Into` et que le fils suivant est écarté après coup, `Add` aurait fait disparaître le témoin
  retenu. La déduplication se fait au rendu (B.6), sur les (indice, rôle).
- Un prédicat utilisateur n'est jamais appelé deux fois dans une même passe. `Explain` d'un composé utilisateur
  doit appeler `Explain` de ses fils (et non `Evaluate`) pour garder ses témoins.

### B.4 Transport de l'issue et séparation condition / effet

- `Evaluate_With_Blocking` (`typed_rules.adb:201-278`) reçoit `Witnesses : in out Involvement_List` et l'alimente
  via `Explain` : une seule évaluation, qui sert à la fois à la décision et au rendu. Il retourne `Blocking` comme
  aujourd'hui.
- Les témoins de condition sont calculés à **chaque** évaluation de règle (y compris celles qui passent) : coût
  linéaire dans la taille de la règle, négligeable. Le calcul à la demande exigerait une seconde évaluation (interdite).
- `Constraint_Diagnostic` reçoit **deux listes séparées** : `Cond_Witnesses` (de `Explain`) et `Effect_Involved` (de
  `Effect_Interface.Collect_Involved`, `root_command.adb:4552-4554`). Cela supprime la conflation #6 et crée une
  séparation « condition / effet » exigée par la note.
- Le passage de `Rel_Conversion_Failed` au chemin d'évaluation et au rendu est explicite (écart #4).
- `Evaluate_With_Blocking` est une API publique (`typed_rules.ads:272`) : changement de signature assumé (pré-release,
  pas de `!`, pas de compatibilité).

### B.5 Texte du « quand » : `When_Text`

Une seule fonction `When_Text (Rule, Cond_Witnesses)` sert **tous** les textes `when …` (formes avec interdit,
avec obligation, `Fail`, `With_Message` note) :

1. Si les témoins de condition sont **un seul** `Role_Absent` → `When_Text` = texte de l'absence, msgid existant
   `'{0}' is absent` (`concrete_conditions.adb:79`, contexte `error`).
2. Sinon (témoins de valeur ou de présence, ou plusieurs absences) → `When_Text` = `Rule_Text (Rule.Condition)`
   (F3 pour les absences multiples).

Corrections de `Rule_Text` (`concrete_conditions.adb:419-459`) :
- **(a) obligatoire.** `Implied (P, V)` ne doit élider `P` que si `V` est un leaf de valeur (comparaison, plage,
  chaîne) portant sur la même option. Aujourd'hui il élide aussi devant `Not(...)` (bug A.1).
- **(b) et (c) à trancher (F4)** : `Not(Present X)` → `'X' is absent` ; `Not(Not X)` → `X`.

### B.6 D-m : stockage sans plafond

- `Involvement_List` (public, `condition_interface.ads:218-220`) devient une liste sans capacité. **Proposition :**
  `SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Involvement)`, déjà utilisé dans
  le projet (`root_command.ads:2188`). `MAX_INVOLVED` est supprimé (aucun doc ne le cite, #10). Choix à valider : F2.
- `Add` : plus de garde silencieuse ; pas de `Pre` ; pas de déduplication (C3).
- Rendu : `Conds`, `Missing`, `Forbidden` ne sont plus des `Index_Array (1 .. MAX_INVOLVED)` mais sont construits
  depuis la liste, **dédupliqués par (indice J, rôle)** (`Index_Of`, `root_command.adb:2754`). Un tableau de taille
  `Max_Custom_Args` (`root_command.ads:2260`) suffit si l'on préfère un tableau à une liste (variante F2-b).
- Un témoin dont `Index_Of` vaut `0` (argument hors racine) est ignoré (comportement actuel, `:4559-4561`) : à
  documenter, pas à changer.

### B.7 Statut SPARK (touched units)

| Unité | Statut | Preuve | Note |
|---|---|---|---|
| `aclida-cli-validation-condition_interface.ads/.adb` | N/A (`.ads:33`) | aucune | couverture stmt + MC/DC |
| `aclida-cli-validation-concrete_conditions.ads/.adb` | N/A (`.ads:31`) | aucune | idem |
| `aclida-cli-validation-typed_constraints.ads/.adb` | N/A (`.ads:45`) | aucune | idem |
| `aclida-cli-validation-typed_rules.ads/.adb` | N/A (`.ads:46`) | aucune | signature publique change |
| `aclida-cli-validation-concrete_effects.adb` | N/A (`.ads:28`) | aucune | liste de témoins seulement |
| `aclida-cli-types-constrained-strings.ads` | `SPARK_Mode => On` (`:90`) | `prove-diff` | **spec inchangée** (les surcharges sont dans le corps) |
| `aclida-cli-types-constrained-strings.adb` | corps `SPARK_Mode => Off` (`:30`) | aucune | surcharges `Explain` ici |
| `aclida-cli-commands-root_command.ads/.adb` | hors SPARK (pas de `SPARK_Mode`) | aucune | rendu |

Attendu : `gmake prove-diff CRATE=cli` avec **NEW 0**. Aucune unité `On` nouvelle ; aucune spec `On` modifiée.

### B.8 Contrat des extensions utilisateur

- Une condition utilisateur qui ne surcharge que `Evaluate` : évaluée une fois, sortie inchangée, aucun témoin
  `False`, témoins `True` = ceux de son `Collect_Involved` (aucun par défaut). Sortie identique à HEAD (T26).
- Une condition utilisateur **composée** de conditions de bibliothèque doit appeler `Explain` sur ses fils pour
  conserver leurs témoins ; sinon elle n'en a aucun (documenté dans l'ADR).
- Une extension opaque court-circuitée n'émet aucun témoin (écrit dans le contrat de `Explain`).

### B.9 Pré, défensif, API publique

- **Aucune `Pre` nouvelle.** Aucun garde de capacité. Aucun clamp. Aucun `Assume`. Le garde silencieux de `Add`
  (`.adb:65`) et les `Index_Array` disparaissent.
- Changements d'API publique (tous pré-release, sans `!`) : + `Explain` ; + `Role_Absent` ; `Involvement_List` change de
  forme ; `MAX_INVOLVED` supprimé ; `Evaluate_With_Blocking` reçoit les témoins. Chacun figure dans le `CHANGELOG`
  (E3) et l'ADR-0030 (D.5).

---

## C. Rendu

### C.1 Formes (cas discriminants)

Les messages sont sur la ligne `error:`. Les spans suivent C.2.

| # | Scénario | Texte exact proposé | Spans | Help |
|---|---|---|---|---|
| 1 | `Not(age < 18)` interdit `nightclub` ; `app --nightclub` | `error: when '--age' is absent, '--nightclub' cannot be used` | primaire sur `--nightclub` ; aucun span pour `--age` | `help: remove '--nightclub'` |
| 2 | même règle ; `app --age 30 --nightclub` | `error: when not ('--age' < '18'), '--nightclub' cannot be used` | primaire `--nightclub` ; secondaire sur `30` | `remove '--nightclub'` |
| 3 | `Not(Present config)` exige `profile` ; `app` | `error: when '--config' is absent, '--profile' is required` | insertion primaire (`add it here`) ; aucun span sur `--config` | `help: add '--profile'` |
| 4 | `Not(And(Present a, Present b))` interdit `publish` ; `app --a --publish` | `error: when '--b' is absent, '--publish' cannot be used` | primaire `--publish` ; **pas de span sur `--a`** | `remove '--publish'` |
| 5 | `Or(age < 18, vip)` interdit `nightclub` ; `app --vip --nightclub` | `error: '--nightclub' cannot be used with '--vip'` (inchangé) | inchangés | inchangés |
| 6 | racine d'issue `Unknown` (ex. `And(Unknown, True)`), effet en échec | aucun témoin ; pas de texte `when` sur la condition ; texte de l'effet (`X cannot be used here`) | effet | inchangé |
| 7 | `Absent(x)` interdit `y` ; `app --y` | `error: when '--x' is absent, '--y' cannot be used` | primaire `--y` | `remove '--y'` |
| 8 | `Not(Not(Present a))` interdit `b` ; `app --a --b` | `error: when '--a' is present, '--b' cannot be used` (si F4 = fold) | primaire `--b` ; secondaire `--a` | `remove '--b'` |
| 9 | option `--age` à défaut `30`, absente de la ligne ; `Not(age < 18)` interdit `nightclub` | `error: when '--age' is absent, '--nightclub' cannot be used` (un défaut ne rend pas présent, `llr_9_val.4`) | primaire `--nightclub` | `remove` |
| 10 | `--age` fournie par l'environnement (`APP_AGE=30`) ; `app --nightclub` | `error: when not ('--age' < '18'), '--nightclub' cannot be used` ; nom et provenance selon `Typed_Name_Of` (`root_command.adb:4412`) **À VÉRIFIER** | primaire `--nightclub` ; **aucun span sur la valeur** (pas de jeton) | `remove` |
| 11 | cas 1 avec `With_Message "custom"` | `error: custom` ; `note: '--age' is absent` (nouveau msgid note) | primaire `--nightclub` | `remove` |
| 12 | `Not(age<18)` interdit `a` et `b` ; `app --b --a` | `error: when '--age' is absent, '--a', '--b' cannot be used` (ordre des noms = ordre de la règle, comme aujourd'hui) | primaire sur `--b` (premier de la ligne de commande, D-c) ; secondaire `--a` | `remove '--a', '--b'` |
| 13 | 17 feuilles présentes en `And` + effet `Must_Not_Have T` | `error: '--t' cannot be used with '--o1', …, '--o17'` (le compte dans le message suit `Names`) | primaire `--t` ; secondaires sur les 17 | `remove '--t'` |
| 14 | extension évaluée comptée dans `Or` (T17, T18) | rendu selon le cas réel ; **compteur = 1** par évaluation | selon le cas | selon le cas |

Textes présumés à partir du code HEAD : cas 5 (`root_command.adb:4642-4651`), cas 2 (forme `when {0}, {1} cannot be used`, `:4601`), cas 3 (`:4629-4639`). Cas 6 : branche `{0} cannot be used here` (`:4652-4660`) ou repli `else` (`:4730-4731`) selon le type d'effet ; **à vérifier** en E1.

### C.2 Spans

- **Primaire** : premier interdit dans l'ordre de la ligne de commande (D-c, `First_In_Line`, `:4535-4544`). Sinon,
  premier exigeant dans l'ordre de la ligne de commande. Sinon, insertion (`:4773-4777`, primaire si aucune condition
  n'a de jeton).
- **Secondaire** : les autres interdits ; le mot d'une condition présente (`Point_At_Word`) ; la valeur d'une condition
  de valeur (`Point_At_Argument`, `Primary => False`).
- **Aucun span** pour un témoin `Role_Absent` (pas de jeton). Pour une valeur sans jeton (environnement, défaut),
  pas de span non plus, et **un tel témoin ne peut pas être primaire** : filtrer les candidats primaires par
  `Last_Token_Of > 0` avant le classement (D-c, D-d).
- **Risque R1** : si aucun candidat n'a de jeton et qu'il n'y a pas d'insertion, le diagnostic n'a pas de span
  primaire. Vérifier que le rendu le supporte (E3), sinon décider d'un span sur le nom de la règle. **À VÉRIFIER**.
- Span de valeur : un `Point_At_Argument` pour **chaque** opérande valeur, secondaire compris (la note).
- `With_Message` (D-d) : le texte personnalisé reste la ligne de message ; le primaire est calculé indépendamment de
  `Condition_Shown` ; une absence non nommée par le texte personnalisé devient une **note** (une par témoin).

### C.3 Msgids

**Réutilisés (aucun changement de texte)** :

| Msgid | Contexte | Emplacement |
|---|---|---|
| `when {0}, {1} cannot be used` | error | `root_command.adb:4601` |
| `when {0}, {1} is required` / `are required` | error | `:4629-4630` |
| `when {0}, one of {1} is required` | error | `:4615` |
| `{0} cannot be used with {1}` | error | `:4647` |
| `{0} cannot be used here` | error | `:4657` |
| `when {0}, the command line is not allowed` | error | `:4724` (D-e) |
| `'{0}' is absent` | error | `concrete_conditions.adb:79` (`Absent.To_String`) |
| `not ({0})` | error | `concrete_conditions.adb:255` |
| `remove {0}` | help | `:4755` |
| `add {0}` / `add one of {0}` | help | `:4798-4806` |
| `add it here` / `add them here` / `add one of them here` | label | `:4781-4792` |

**Nouveau (anticipé, Q5)** : `msgctxt "note" msgid "'{0}' is absent"` pour le témoin d'absence d'un `With_Message`.

**Nouveaux msgids supplémentaires** : aucun dans ce study, sauf si F3 retient la conjonction. Tout autre nouveau
msgid est une question (§F).

**Catalogue** : `tools/i18n_extract/scripts/regen_pot.sh` puis `--check` (CI, `ci.yml:1277`). Tout sous-lot qui
déplace une ligne de `root_command.adb` régénère les références `#:`.

---

## D. Exigences : textes proposés

Textes en anglais (langue des YAML et de l'ADR). Chaque amendement porte `meta.decision` (règle de la mémoire
« requirements editable »). `meta.decision` commun : `D-i/D-m, human 2026-11-26 (workflow/lot1b-polarity/study.md)`.

### D.1 `llr_9_val.4` (ajout d'un paragraphe)

> An argument takes part in the involvement of a failed rule through the outcome of the condition that names it:
> a presence test, a comparison or a range on an argument that is absent makes the argument absent, not present
> with a value, and a declared default never makes an argument present. A comparison and a range follow the same
> criterion. An absent argument has no token and no span.

### D.2 `llr_9_val.17` (ajout)

> A condition whose outcome is unknown names no argument; a composite condition whose outcome is unknown names none
> of its operands; an operand that is not evaluated because of short-circuit names nothing.

### D.3 `llr_15_diagnostics.7` (réécriture de la phrase « null default » + une puce)

Remplacer « conditions and effects report the arguments they involve through a primitive with a null default »
par :

> a condition reports the arguments that make its outcome through the primitive `Explain`, which reports for a true
> outcome what `Collect_Involved` reports and nothing for a false outcome, so that application-defined conditions
> compile and behave unchanged; effects keep `Collect_Involved`.

Ajouter une puce après la puce des conditions sur une valeur :

> * a rule whose condition makes an argument absent: the built message names the absence, as in `when '--age' is
>   absent, '--nightclub' cannot be used`, with no span on the absent argument; a negated condition whose operands are
>   present is stated by its condition text (`when not ('--age' < '18'), …`); the absence of a `With_Message` rule
>   that the custom text does not name is stated in a note, `'--age' is absent`.

### D.4 Nouvelles exigences

- `llr_9_val.37` (contrat de `Explain`) :
  > `Explain` evaluates a condition once; it appends the witnesses of the outcome it obtains (true: the arguments that
  > make it true; false: the arguments that make it false, an absent argument included; unknown: none); a composite
  > keeps the witnesses of the operands whose outcome it uses and no others; an extension that overrides only
  > `Evaluate` keeps its outcome and reports nothing for a false outcome.
- `llr_15_diagnostics.18` (capacité) :
  > The arguments that a failed rule involves are all reported, without a fixed capacity: no argument of a failed rule
  > is dropped from the diagnostic, whatever the number of arguments that the rule names.

### D.5 ADR-0030 (amendement)

Remplacer « a new null primitive (`Collect_Involved`) » par : « a new primitive `Explain` on conditions (which
reports what `Collect_Involved` reports for a true outcome and nothing for a false one) and `Collect_Involved` on
effects, both with a witness-free default ». Mettre à jour la ligne 273-274 (« Two new primitives »). Ajouter la
déduplication au rendu et la suppression de `MAX_INVOLVED`.

Documentation à suivre : `docs/tech-specs/diagnostics.md:98` et `docs/improvement-backlog.md:225`.

---

## E. Sous-lots

Ordre : E1 → E2 → E3, sur une même branche. Chaque sous-lot passe ses gates avant le suivant.

### E1. Contrat, LLR, tests rouges (0,5-1 j)

- **Fichiers** : `requirements/llr/llr_9_val.yaml` (.4, .17, .37), `requirements/llr/llr_15_diagnostics.yaml` (.7, .18),
  `docs/adr/0030-diagnostic-value-and-rendering.md`, `docs/tech-specs/diagnostics.md`,
  `docs/improvement-backlog.md` ; tests dans `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb` (et `.ads`).
- **Pas de code de production.** Les tests n'appellent que `Root.Run`, `Rule_Text` (public) et des extensions de test.
  Ils compilent sur HEAD et **échouent** (rouge attendu).
- **Tests exacts** (préfixe `Test_`, `--@covers` pour chacun) :

  | Nom | Scénario | Attendu |
  |---|---|---|
  | `Test_Not_Comparison_Absent_Option_Is_Named` | cas 1 | texte exact C.1 ; rouge à HEAD |
  | `Test_Not_Comparison_Present_Value_Keeps_Rule_Text` | cas 2 | texte exact ; secondaire sur `30` |
  | `Test_Range_Absent_Option_Is_Named` | cas 1 avec plage | comme cas 1 |
  | `Test_Not_Present_Requires_Names_Absence` | cas 3 | `when '--config' is absent, …` |
  | `Test_Not_And_Names_Only_Failing_Operand` | cas 4 | pas de span sur `--a` |
  | `Test_Or_Omits_Absent_Operand_When_Other_Is_True` | cas 5 | `--age` absent du message (non-régression, vert) |
  | `Test_Not_And_Unknown_False_Names_Only_False_Operand` | `Not(And(Unknown, False))` | seul le côté `False` ; **scénario de conversion à valider à HEAD** (le parseur peut bloquer avant la règle) |
  | `Test_Unknown_Root_Failed_Effect_Names_No_Condition` | racine `Unknown`, effet en échec | aucun texte `when` sur la condition |
  | `Test_Direct_Absent_Condition_Is_Named` | cas 7 | `when '--x' is absent` |
  | `Test_Double_Negation_Text_Is_Folded` | cas 8 | `when '--a' is present` (si F4 = fold) |
  | `Test_Declared_Default_Absent_Is_Named_Absent` | cas 9 | `is absent` malgré le défaut |
  | `Test_Environment_Value_Has_No_Token_Span` | cas 10 | aucun span sur la valeur d'environnement |
  | `Test_With_Message_Absent_Cause_Is_Noted` | cas 11 | note `'--age' is absent` |
  | `Test_Two_Forbidden_Primary_Is_First_On_Command_Line` | cas 12 | primaire sur `--b` |
  | `Test_Sixteen_Witnesses_Keep_Effect_Target` | 16 témoins puis effet (D-m) | la cible interdite apparaît |
  | `Test_Seventeen_Witnesses_Keep_Effect_Target` | 17 témoins puis effet (D-m) | idem |
  | `Test_Or_Evaluates_Operand_Once_In_Failed_Rule` | extension comptée dans `Or`, règle en échec | compteur = 1 ; **rouge à HEAD** (écart #5) |
  | `Test_Short_Circuited_Operand_Names_Nothing` | `And(False, extension)` | extension non évaluée, aucun témoin |
  | `Test_String_Equals_Absent_Is_Named` | `Not(String_Equals)` sur option absente | `when '--x' is absent` |
  | `Test_String_One_Of_Absent_Is_Named` | idem, `One_Of` | idem |
  | `Test_String_Length_Absent_Is_Named` | idem, `Length` | idem |
  | `Test_String_Pattern_Absent_Is_Named` | idem, `Pattern` | idem |
  | `Test_String_Char_Set_Absent_Is_Named` | idem, `Char_Set` | idem |
  | `Test_Rule_Text_Keeps_Presence_Under_Negated_Value` | `Rule_Text (Present X and Not(X < 18))` | contient `'X' is present` (**rouge à HEAD**, bug A.1) |
  | `Test_Exactly_One_Conflict_Excludes_Condition_Witness` | `Present(c)` + `Exactly_One(a, b)`, `a`, `b` présents | liste `a, b` seulement ; **à confirmer à HEAD** (écart #6) |
  | `Test_Application_Condition_Output_Unchanged` | extension ne surchargeant que `Evaluate` | sortie identique à HEAD (vert) |

- **Gates** : `gmake validate-reqs`, `gmake trace-check` (nouvelles LLR `@covers` acceptées) ; build standard.
- **Estimation** : 0,5-1 j.

### E2. Évaluation, collecte, capacité (1,5-2,5 j)

- **Fichiers** : `condition_interface.ads/.adb` (`Explain`, `Role_Absent`, conteneur, suppression de `MAX_INVOLVED`
  et du garde de `Add`, pas de déduplication) ; `concrete_conditions.ads/.adb` (`Explain` pour `Present`, `Absent`,
  `And`, `Or`, `Not`, `Always`, `Never` ; `Rule_Text` (a) ; (b)/(c) selon F4) ; `typed_constraints.ads/.adb`
  (`Explain` comparaison et plage) ; `types-constrained-strings.adb` (`Explain` des cinq feuilles, F5) ;
  `typed_rules.ads/.adb` (`Evaluate_With_Blocking` avec témoins) ; `concrete_effects.adb` (liste) ; `root_command.adb`
  (appels seulement, **pas** encore le rendu).
- **Tests** : `Test_Sixteen_*`, `Test_Seventeen_*`, `Test_Or_Evaluates_*`, `Test_Short_Circuited_*`,
  `Test_Rule_Text_*`, `Test_Application_*` passent ; les tests de texte restent rouges jusqu'à E3.
- **Gates** : `gmake build` (dev et release : `ACLIDA_BUILD_MODE=release gmake build`), sans avertissement ;
  `gmake test` ; `gmake all-coverage` puis `gmake check-coverage` (non restreint), lignes touchées en `+`.
- **Branche** : E2 doit rester sur la même branche que E3 (le rendu ne compile pas sans les témoins).

### E3. Rendu et intégration (1,5-2,5 j)

- **Fichiers** : `root_command.adb` (`Constraint_Diagnostic` : `When_Text`, bras `Role_Absent`, filtre des spans,
  note du `With_Message`, `Conds`/`Missing`/`Forbidden` depuis la liste dédupliquée, séparation condition/effet) ;
  `libs/cli/po/aclida_cli.pot` (`regen_pot.sh`) ; `CHANGELOG.md` (`[Unreleased]`) ; `docs/adr/0030` (D.5) ; `docs/tech-specs/diagnostics.md`.
- **Tests** : tous les `Test_*` de E1 passent ; suites `aclida_constraint_diagnostics_tests`,
  `aclida_constraint_shapes_tests`, `aclida_constraint_introspection_tests`, `aclida_typed_relationships_tests`.
- **CHANGELOG** (`[Unreleased]`, sans `!` ni `BREAKING CHANGE`) : `### Fixed` (absent option named in a negated rule ;
  involvement no longer dropped above 16 arguments) ; `### Changed` (`Explain`, `Role_Absent`, `MAX_INVOLVED` removed,
  `Evaluate_With_Blocking` reports witnesses).

### Gates (sous-lots E2 et E3)

| Gate | Commande | Attendu |
|---|---|---|
| Build dev / release | `gmake build` ; `ACLIDA_BUILD_MODE=release gmake build` | sans avertissement |
| Suite standard | `gmake test` | vert |
| Backends | `STRING_TYPE=uxstring gmake build test` ; `STRING_TYPE=wide_wide_string …` ; `STRING_TYPE=vss …` (et `wide_string` si la mémoire « vss dans chaque gate » le demande) | vert ; **un binaire par backend** (`bin/<backend>/`) |
| e2e | `gmake e2e` ; `gmake e2e E2E_ARGS=--all-backends` | vert ; `package_manager_app.md` relu |
| Catalogue | `tools/i18n_extract/scripts/regen_pot.sh --check` | vert après regen |
| Exigences | `gmake validate-reqs` ; `gmake trace-check` | vert |
| Couverture | `gmake all-coverage` ; `gmake check-coverage` (non restreint) | RC 0 ; lignes touchées en `+` |
| Preuve | `gmake prove-diff CRATE=cli` | **NEW 0** |
| Changelog | `CHANGELOG.md` `[Unreleased]` | `### Fixed` et `### Changed` |

Note : la cible `run-all-backends` demandée par l'orchestrateur n'existe pas (écart #13) ; ce tableau la remplace.

### Estimation

| Sous-lot | Estimation | Total cumulé |
|---|---|---|
| E1 | 0,5-1 j | 0,5-1 j |
| E2 | 1,5-2,5 j | 2-3,5 j |
| E3 | 1,5-2,5 j | 3,5-6 j |

Cohérent avec le plan (3,5-6 j).

### Risques

- **R1** : diagnostic sans span primaire (C.2). À vérifier en E3.
- **R2** : changement de signature de `Evaluate_With_Blocking` (API publique). Recenser les appelants en E2 (`grep`).
- **R3** : texte de règle négative existant non identifié par la grep (écart #16). La suite complète en E3 le révèle ; corriger les attendus seulement si le nouveau texte suit la table de C.1.
- **R4** : coût de `Explain` à chaque évaluation (calcul des témoins pour les règles qui passent). Négligeable, à mesurer si la suite de performance le montre.

---

## F. Questions ouvertes pour l'humain

Seuls les vrais choix sont listés. Pour chacun : options, pratique des frameworks (`existing/frameworks/`, lue dans
`/home/heziode/workspaces/aclida-next/`), recommandation.

### F1. Forme de la primitive (écart à la décision approuvée)

- **Contexte** : la décision du 2026-11-26 demande une primitive « avec paramètre de polarité ». Pour éviter la
  réévaluation exigée par la note, la primitive doit aussi rendre l'issue du nœud, car le parent ne connaît pas
  encore l'issue de ses fils.
- **A (recommandée)** : `Explain` sans paramètre de polarité, qui rend l'issue et émet les témoins de **son** issue ; les composés retiennent ou jettent (B.3). Une seule évaluation. Écart à la lettre : le paramètre de polarité disparaît.
- **B** : signature approuvée à la lettre, `Collect_Involved (Self; Polarity; …)` sans issue rendue. Chaque niveau réévalue ses fils, ce qui viole la note et les tests T17/T18, sauf mémoïsation des issues dans un contexte d'évaluation (un cache nouveau).
- **Frameworks** : aucun ne calcule une issue ternaire. Le plus proche, clap `required_unless_present` (`clap/clap_builder/src/parser/validator.rs:302-303`), nomme l'argument à fournir, pas la cause : pas de précédent.
- **Recommandation** : **A**. Demander un accord explicite sur l'écart au paramètre de polarité.

### F2. Stockage de D-m (sans plafond)

- **(a)** `SPARK.Containers.Formal.Unbounded_Vectors` (déjà dans le projet, `root_command.ads:2188`). Pas de plafond, pas de borne à prouver, allocation minime. **Recommandé.**
- **(b)** Tableau borné par `Max_Custom_Args × 5` (≈ 350 entrées). Borne issue des déclarations, pas des données ; mais elle suit KI-045 (70 aujourd'hui).
- **(c)** Discriminant = taille statique de la règle (nombre de références d'argument). Sans plafond et sans allocation, mais plus de code.
- **Frameworks** : non vérifié dans `existing/frameworks/` (à faire avant la décision).

### F3. Texte quand plusieurs témoins sont absents

- **(a)** Nouveau msgid conjonctif, par exemple `'{0}' and '{1}' are absent` (contexte `error`).
- **(b)** Repli sur `Rule_Text` : texte juste, pas de nouveau msgid, moins ciblé. **Recommandé.**
- **Frameworks** : non vérifié.

### F4. Forme de `Not(Present X)` et `Not(Not X)` dans `Rule_Text`

- **(a)** Normaliser : `Not(Present X)` → `'X' is absent` ; `Not(Not X)` → `X`. **Recommandé** (cas 8 et cas 3 deviennent lisibles).
- **(b)** Garder `not ('X' is present)`. Aucun changement de texte existant, mais la forme est moins nette.
- La correction de l'élision (`Implied`, B.5 a) est obligatoire et n'est pas une question.

### F5. Feuilles chaîne et conversion échouée

- **(a)** Aligner les cinq feuilles chaîne sur les feuilles typées : `Unknown` si la valeur a échoué à la conversion (`llr_9_val.17`, « value-dependent leaf »). Cela peut rendre bloquante une règle chaîne qui ne l'était pas.
- **(b)** Laisser les feuilles chaîne sans `Unknown` et le documenter.
- **Recommandation** : **(a)**, pour une seule règle (`llr_9_val.17`) ; à confirmer par un test de conversion à HEAD.

### F6. Q5 (msgid `note`)

- La note prévoit `'{0}' is absent` en contexte `note` (cas 11). Confirmation demandée, sans autre msgid. Pas d'alternative sérieuse proposée.

### F7. Second avis non demandé

- `AGENTS.md` demande un second avis (Paseo, Terra `codex/gpt-5.6-terra` pour la classification, Astra `codex/gpt-6.2-astra` thinking high pour les choix de conception) **avant** de poser une question à l'humain. Ce study ne l'a pas fait.
- **Recommandation** : demander à Astra sur F1 et F2 (choix de conception dur), puis à Terra sur F5 (classification de la conversion). Le résultat peut modifier les options ci-dessus.

---

## Résumé pour l'orchestrateur

- 3 sous-lots (E1 contrat et tests rouges ; E2 évaluation, collecte, capacité ; E3 rendu et intégration), 3,5-6 j.
- 7 questions ouvertes (F1 à F7), dont **F1** (écart à la signature approuvée) et **F2** (stockage) à valider.
- Trois défauts découverts à HEAD qui ne figurent pas dans la note : double évaluation dans `Or` (écart #5), plafond dans le rendu (#3), conflation condition / effet (#6, à confirmer par test).
- Aucune exigence ni aucun code modifié. Seul ce fichier est écrit.
