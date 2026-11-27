# Study lot 1b : D-i (implication selon la polarité) et D-m (capacité des impliqués)

Date : 2026-11-27. Base : `main` a35e62d7 (branche `track2/lot1b-polarity`, worktree `lot1b-polarity`).
Auteur : agent study (Haiku 5.5), sur demande de l'orchestrateur. Aucun code, aucune exigence modifiés.
Révision 4 (2026-11-27, Sonnet 5.5, après Terra r3) : décision humaine D-m API (`Involvement_List` privé, accesseurs
`Length` / `Element`) ; F5 résolu par test (plus de question humaine) ; tests directs du contrat `Explain` au début d'E2 (révision 5 : E1 ne commite que des tests compilables).
Révision 3 (2026-11-27) : décision humaine F1 = option (b) ; évaluateur à témoins rendu interne (enfant privé).
Révision 2 : réponses à la revue Terra r1 et avis Astra (agent `e57908b3`, lecture seule).
Plan : `docs/plans/2026-11-22-road-to-1.0.0.md`, ligne 1b.
Sources : `workflow/track2-p7e/d-i-polarity-design.md` (note Astra, acceptée), `workflow/track2-p7e/study.md` (§0.1, §0.2, §C.2).

Légende : **[HEAD]** vérifié dans le worktree. **[DES]** tiré de la note Astra. **[HUM]** décision humaine datée.
**[PROP]** proposition de ce study. **[À VÉRIFIER]** à confirmer par un test ou une lecture dans le sous-lot.

Limites : `CLAUDE.md`, `AGENTS.md` et `.opencode/ada-style-guide.md` sont présents dans le worktree (révision 4). `existing/`
est absent du worktree (gitignored) ; les frameworks ont été lus dans `/home/heziode/workspaces/aclida-next/existing/frameworks/`.

---

## 0. Décisions applicables et périmètre

| Date | Décision | Conséquence ici |
|---|---|---|
| 2026-11-24 | Q6 (a) [HUM] : D-i s'applique à la comparaison (`typed_constraints.adb`) ET à la plage ; une règle, une exigence. | Un seul mécanisme couvre `Typed_Comparison_Condition` et `Typed_Range_Condition`. |
| 2026-11-24 | Q7 / Q11 [HUM] : validation et `Result` seulement aux trois entrées publiques ; pas d'autre `Pre` publique. | Interdit tout `Pre` nouveau sur `Add`. |
| 2026-11-26 | D-i redessiné [HUM] : involvement selon l'issue ternaire réelle ; primitive publique additive **avec paramètre de polarité** ; défaut qui délègue à `Collect_Involved` pour `True` et ne donne aucun témoin pour `False` ; lot dédié après KI-048 ; D-m corrigé dans ce lot. | Périmètre de ce study. **Amendé le 2026-11-27 (ligne suivante) : le paramètre de polarité est remplacé.** |
| 2026-11-27 | **F1 = option (b) [HUM]** : `Explain` en une passe (issue + témoins de l'issue), **sans paramètre de polarité** ; le corps par défaut pour les extensions appelle `Evaluate_Outcome` par dispatch puis l'ancien `Collect_Involved` seulement sur `True`. Amendement de la décision du 2026-11-26 (même intention : polarité adoptée, mécanisme différent). | §B.1 à §B.4. Aucune question humaine ouverte sur la forme de la primitive. |
| 2026-11-27 | **Surface publique [HUM]** : seule la primitive `Explain` sur `Condition_Interface` est accordée. `Evaluate_With_Witnesses` n'est pas une entrée publique. | Évaluateur à témoins interne : enfant privé (§B.4). Aucune autre entrée de calcul publique ; les accesseurs de lecture de la liste sont accordés à la ligne suivante. |
| 2026-11-27 | **D-m, API d'`Involvement_List` [HUM]** : le type devient **privé** (vecteur non borné caché dans la partie privée) ; `Add (Into, Arg, Role)` **inchangé** (les extensions compilent sans changement) ; **deux accesseurs publics en lecture** `Length (List) return Natural` et `Element (List; Index : Positive) return Involvement` (`Pre` : `Index in 1 .. Length (List)`) ; retrait de `Items`, `Count`, `MAX_INVOLVED` ; ajout de `Role_Absent`. Remplace la forme « type public, `Items` vecteur » des révisions 2-3. | §B.6 et §B.9 (profils exacts, liste des changements), §E2 (lecteurs migrés), §E3 (CHANGELOG). La `Pre` d'`Element` est la seule `Pre` publique nouvelle ; elle est accordée par cette décision (lecture, pas une validation de données de l'appelant : Q7/Q11 inchangées). |
| 2026-11-26 | D-e [HUM] : texte et span de D-e dans `llr_15_diagnostics.7` puce 3 ; `llr_9_val.17` non amendé pour D-e (commit `eb5ef360`). | Tout texte `when …` et toute règle de span vont dans `llr_15_diagnostics.7`. |
| 2026-11-26 | Plan 1b [HUM] : « touche le renderer avant les lots de preuve ». | Le rendu est dans ce lot (E3). |
| 2026-11-27 | Q5 [HUM] : seul msgid nouveau = `'{0}' is absent` en contexte `note`. | Décidé. §C.3. |
| (politique) | Pas de code défensif : `Pre`, sous-types, `not null` au lieu de gardes ; pas de clamp ; jamais `Assume`. Framework AoRTE : pas de tampon borné alimenté par des données appelant. [MEM] | Le garde silencieux de `Add` disparaît. Pas de plafond. |

**Hors périmètre** :
- D-n (message d'exception UTF-8 invalide) : lot propre, cf. `workflow/track2-p7e/study.md` §0.2.
- KI-045 (capacité 70 déclarations) : la structure de ce lot ne dépend pas de cette capacité.
- Famille `Root /= null` des `Pre` publiques (Q11, Track 3).
- Nœuds `Xor` / `Implies` : n'existent pas [HEAD] (`Implies` construit `Present → Must_Have`, `Exactly_One` construit `Always → Must_Have_Exactly_One`).
- Sémantique de `String_Equals` négatif : il garde son propre test de présence (`aclida-cli-types-constrained-strings.adb:1577-1578`) ; ne pas le remplacer par `Not(String_Equals)`.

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
- `Rule_Text` élide `Present(X)` devant `Not(X < 18)` : `concrete_conditions.adb:430-436` (`Implied` accepte tout `V` non-groupe, dont `Not`) et `:443-447`. **Bug confirmé**.
- Les textes D-e (`when {0}, the command line is not allowed`) sont en place : `root_command.adb:4720-4728`.
- `Evaluate_With_Blocking` n'a qu'un appelant : `root_command.adb:8512` (grep `libs/`).
- `Generate_Auto_Message` est locale au corps de `typed_rules.adb:26-67`, appelée seulement en `:273`.

### A.2 Écarts et points absents de la note

| # | Écart | Preuve [HEAD] | Conséquence |
|---|---|---|---|
| 1 | **Numéros décalés.** Plage : le `if` est à 326 ; la note cite 322 (ligne du paramètre `Into`). Comparaison : `if` à 312 ; la note cite 308. Appel `Evaluate_With_Blocking` : 8512 (note 8443). Appel `Collect_Involved` : 4549 (note 4605). | `typed_constraints.adb:312, 326` ; `root_command.adb:4549, 8512` | Ne pas se fier aux numéros de la note ; les sous-lots se repèrent par contenu. |
| 2 | **`Add` déduplique déjà** par (handle, rôle) ; la note le présente comme à créer. Seul le plafond est à retirer. | `condition_interface.adb:56-67` | `Add` garde sa déduplication (profil et comportement inchangés, décision D-m) ; la fusion des contributions passe par `Add` (§B.3). |
| 3 | **Le plafond existe à trois endroits** : `MAX_INVOLVED` (public, `condition_interface.ads:213`), le garde silencieux de `Add` (`.adb:65`), et les tableaux `Index_Array (1 .. MAX_INVOLVED)` du rendu (`root_command.adb:4507`) pour `Conds`, `Missing`, `Forbidden`. `Missing (N_Missing) := J` (`:4572`) n'a aucun contrôle. | voir colonne | Les trois disparaissent (§B.6). Non mentionné dans la note. |
| 4 | **Le rendu ne reçoit pas l'issue ternaire.** `Constraint_Diagnostic (Root_Cmd, Rule, Result)` recollecte la condition (`:4493-4496`, `:4548-4551`) sans `Rel_Conversion_Failed` (défini `:4480`, passé seulement à `Evaluate_With_Blocking`, `:8517`). | voir colonne | Transport de l'issue et des témoins depuis l'évaluation (§B.4). |
| 5 | **Double évaluation déjà présente.** `Or.Collect_Involved` appelle `Evaluate` sur ses deux fils, en plus de l'évaluation de l'issue ; la recollecte (#4) refait ce parcours pour une règle en échec. Les feuilles et `And` ne réévaluent pas. | `concrete_conditions.adb:407, 410` | Test `Test_Or_Operand_Evaluated_Once_In_Failed_Rule` rouge à HEAD (§E1). |
| 6 | **Conflation présence condition / effet.** `Constraint_Diagnostic` met dans `Conds` les `Role_Present` de la condition et ceux de `Must_Have_Exactly_One` (`:4563-4566` ; `concrete_effects.adb:556`). Une condition `Present(c)` + `Exactly_One(a, b)` avec `a, b` présents listerait `c` à tort. | voir colonne | **À VÉRIFIER** par `Test_Exactly_One_Conflict_Excludes_Condition_Witness` à HEAD. La séparation condition / effet (§B.4) le corrige. |
| 7 | **`llr_9_val.4` ne parle que de présence** (`llr_9_val.yaml:100-120`) : aucun texte d'involvement à amender, il faut en ajouter. | voir colonne | Ajout (§D.1). |
| 8 | **`llr_9_val.17` couvre déjà `Unknown` et le court-circuit** (`:380-407`). | voir colonne | Amendement limité (§D.2). |
| 9 | **`llr_15_diagnostics.7` dit « null default »** (`llr_15_diagnostics.yaml:163-~200`). Dernier identifiant : **17** (libre : 18). `llr_9_val` : dernier identifiant **36** (libre : 37). | voir colonne | Réécriture (§D.3) ; nouvelles LLR 37 et 18 (§D.4). |
| 10 | **Docs qui citent `Collect_Involved` / « null primitive »** : ADR-0030 (`:171-172`, `:273-274`), `docs/tech-specs/diagnostics.md:98`, `docs/improvement-backlog.md:225`. `MAX_INVOLVED` n'est cité dans aucun doc. | grep | Mise à jour ADR + tech-spec (§D.5). |
| 11 | **Aucun test ne nomme `Collect_Involved` ni `MAX_INVOLVED`** : tout passe par `Root.Run`. Les tests D-i prévus par la note n'existent pas. | grep `libs/cli/tests` | Noms libres ; tests de comportement via `Root.Run`, plus tests directs du contrat `Explain` et de `Involvement_List` (§E1). |
| 12 | **Extensions de test** : `Recording_Condition` (`aclida_constraint_diagnostics_tests.adb:56`), `Application_Condition` (`aclida_validation_tests.adb:684`), `Applied_Condition` et `Opaque_Inner` (`aclida_command_serialization_aclida2_tests.adb:1943, 1965`). `Opaque_Condition` (note) : présent dans un seul fichier de test, type exact **À VÉRIFIER**. | grep | Les extensions ne redéfinissent que `Evaluate` : le défaut doit rester sûr (§B.8). |
| 13 | **Gate de backends** : pas de cible `gmake` pour les backends. Le script existe : `libs/cli/tests/scripts/run-all-backends.sh` (§E, gates). | `Makefile:101, 207` ; script | Gates réécrits (§E). |
| 14 | **Statuts SPARK** : `N/A` dans `condition_interface.ads:33`, `concrete_conditions.ads:31`, `typed_constraints.ads:45`, `typed_rules.ads:46`, `concrete_effects.ads:28`. `root_command.ads` sans `SPARK_Mode`. `types-constrained-strings.ads:90` : `SPARK_Mode => On` (spec). Corps : `SPARK_Mode => Off` (`.adb:30`, `:531`, `:536`). | voir colonne | Une seule unité porte une preuve : la spec des chaînes (§B.7). |
| 15 | **Proof baseline** : aucune entrée des unités touchées dans `tools/proof_baseline/cli.txt`. | grep | `prove-diff` attendu NEW 0. |
| 16 | **Empreinte réelle des textes** : aucun test ni scénario bbt ne fige un texte de règle négative ou d'absence (`is absent` n'apparaît que dans des messages de test ou des commentaires ; `package_manager_app.md:51` est de la prose). | grep | Risque faible ; à confirmer par la suite complète en E3. |
| 17 | **Réévaluation observable à HEAD (court-circuit violé).** Pour une règle `Or(Always, Recording)` dont l'effet échoue, l'issue (`Or.Evaluate_Outcome`, `concrete_conditions.adb:177-193`) s'arrête à `True` sans toucher `Recording`, mais `Constraint_Diagnostic` appelle `Or.Collect_Involved`, qui appelle `Evaluate` sur les deux fils (`:407, 410`) : le compteur passe de 0 à 1. Pour `Or(Recording, Always)` : 1 pour l'issue, 1 pour la collecte, soit 2. Constat par **lecture du code** ; à confirmer par exécution en E1. | `concrete_conditions.adb:177-193, 407, 410`, `root_command.adb:4548-4551` | Défaut de correction (court-circuit et compte). Le test `aclida_constraint_diagnostics_tests.adb:1205` ne le voit pas (feuille nue). |

---

## B. Conception détaillée (option b, décidée le 2026-11-27)

### B.1 Primitive `Explain`

Ajout dans `Aclida.CLI.Validation.Condition_Interface` (seule entrée publique nouvelle accordée) :

```ada
--  Explains Self: evaluates it once (Kleene, as Evaluate_Outcome) and appends
--  to Into the witnesses of the outcome it obtains: True -> the arguments that
--  make it true; False -> the arguments that make it false, an absent argument
--  included; Unknown -> none.  Returns that outcome.
function Explain
  (Self              : Condition_Interface;
   Is_Present        : not null Argument_Present_Function;
   Get_Value         : Argument_Value_Function := null;
   Conversion_Failed : Argument_Conversion_Failed_Function := null;
   Into              : in out Involvement_List) return Condition_Outcome;
```

- **Corps par défaut** (extensions utilisateur qui ne redéfinissent pas `Explain`) : `Outcome := Evaluate_Outcome (...)`
  (une seule évaluation, par dispatch) ; si `Outcome = Condition_True`, appeler `Collect_Involved` (défaut approuvé
  pour `True`) ; **aucun témoin pour `False`** ; retourner `Outcome`. Une extension qui ne redéfinit que `Evaluate`
  garde sa sortie (non-régression, T26).
- **Implémentations de bibliothèque** (`Present`, `Absent`, comparaison, plage, cinq feuilles chaîne, `And`, `Or`,
  `Not`) : elles émettent les témoins des **deux** issues selon le tableau B.2. Elles ne passent pas par le corps par défaut.
- **Pas de `Pre`.** Pas de plafond. Pas de garde.
- `Collect_Involved` reste public et déclaré (approbation 2026-11-26). Ses surcharges de bibliothèque sont remplacées
  par `Explain` ; seule l'extension utilisateur continue de l'appeler, par le corps par défaut.

Nouveau rôle, côté condition uniquement :

```ada
type Involvement_Role is
  (Role_Present, Role_Value, Role_Missing, Role_Missing_Any, Role_Forbidden,
   Role_Absent);   --  NEW: the condition is true (or false, see B.2) because this argument is absent
```

`Role_Missing` reste le rôle côté effet. `Role_Absent` n'apparaît jamais dans une liste d'effet. Le `case` du rendu
(`root_command.adb:4562-4578`) reçoit un bras : la compilation l'impose (aucun `others`).

### B.2 Témoins par type

Chaque nœud émet selon **sa propre issue** ; le parent fusionne selon B.3.

| Type (fichier:ligne) | Issue `True` | Issue `False` | Issue `Unknown` |
|---|---|---|---|
| `Present(X)` (`concrete_conditions.ads:146`) | `Role_Present X` | `Role_Absent X` | aucun |
| `Absent(X)` (`:175`) | `Role_Absent X` | `Role_Present X` | aucun |
| `And(L,R)` (`:195`) | contributions des deux fils | contributions des fils d'issue `False` | aucun |
| `Or(L,R)` (`:230`) | contributions des fils d'issue `True`, **sans** témoin `Role_Present` (rendu HEAD conservé : cas 5, §R7) | contributions des deux fils | aucun |
| `Not(X)` (`:265`) | contribution de `X` telle quelle | contribution de `X` telle quelle | aucun |
| `Always` (`:292`) / `Never` (`:310`) | aucun | aucun | — |
| `Typed_Comparison` (`typed_constraints.ads:139`) | `Role_Value X` | X absente : `Role_Absent X` ; X présente : `Role_Value X` | si `Conversion_Failed X` : aucun |
| `Typed_Range` (`:179`) | idem comparaison | idem comparaison | idem |
| `String_Equals` (`types-constrained-strings.adb:1541`) | `Role_Value X` | X absente : `Role_Absent X` ; présente sans valeur typée : `Role_Value X` **À VÉRIFIER** (E1) | voir F5 |
| `String_One_Of` (`:1614`), `String_Length` (`:1713`), `String_Pattern` (`:1844`), `String_Char_Set` (`:1978`) | idem | idem | voir F5 |
| `String_Equals` négatif | idem, avec son propre test de présence (`:1577-1578`) | X absente : `Role_Absent X` | voir F5 |

Remarques :
- `Absent` a donc pour témoin de `True` l'absence elle-même (`Role_Absent`), ce qui rend `Not(Present X)` et `Absent X` cohérents.
- `Not` ne transforme rien : son fils a déjà émis les témoins de *son* issue, qui sont exactement ceux que la table demande au `Not`.
- Un leaf `Unknown` n'émet rien ; un composé `Unknown` ne fusionne aucune contribution. `Not(And(Unknown, False))` : `And` vaut `False` et seule la contribution du côté `False` est retenue ; `Not` vaut `True` avec ce témoin.
- Le court-circuit (`and then` après `False`, `or else` après `True`) n'évalue pas le côté suivant : il n'émet donc rien.

### B.3 Mécanisme : une passe, contributions par fils, fusion après décision

Contrainte : chaque prédicat utilisateur est évalué **une fois** par règle (`Recording_Condition`, §E1).

- Chaque nœud composé évalue ses fils une fois, dans l'ordre et avec le court-circuit actuels
  (`concrete_conditions.adb:111-134` pour `And`, `:171-193` pour `Or`).
- Chaque fils écrit ses témoins dans une **liste locale** (sa contribution), et non dans la liste du parent.
  La troncature en fin de liste **ne suffit pas** : dans `And(Present(A), Present(B))` avec `A` présent et `B`
  absent, le fils `A` produit `A présent` et doit être écarté, le fils `B` produit `B absent` et doit rester.
- Le parent décide de son issue, puis **fusionne** les seules contributions retenues :
  - `And` : `True` → fusionner les deux ; `False` → fusionner les contributions d'issue `False` ; `Unknown` → rien.
  - `Or` : `True` → fusionner les contributions d'issue `True` ; `False` → fusionner les deux ; `Unknown` → rien.
  - `Not` : fusionner la contribution du fils telle quelle.
- **Déduplication** : celle de `Add` (écart #2), sur `(handle, rôle)`, en préservant l'ordre de première apparition. La
  fusion d'une contribution append ses éléments par `Add` ; la déduplication ne retire que des doublons exacts, jamais un
  témoin distinct retenu. Le plafond, seul défaut de `Add`, disparaît.
- Un prédicat utilisateur n'est jamais appelé deux fois pour une règle. Une condition utilisateur composée de
  conditions de bibliothèque appelle `Explain` sur ses fils (et non `Evaluate`) pour conserver leurs témoins.

### B.4 Évaluateur à témoins : enfant privé, pas d'entrée publique

Contrainte humaine (2026-11-27) : `Evaluate_With_Witnesses` ne doit pas être publique. `root_command` doit pouvoir
l'appeler ; la solution retenue est un **enfant privé de `Aclida.CLI`**.

- **Nouveau fichier** `libs/cli/src/aclida-cli-rule_witnesses.ads` / `.adb` :
  `private package Aclida.CLI.Rule_Witnesses with SPARK_Mode => Off`, avec une seule fonction
  `Evaluate_With_Witnesses (R : Typed_Rule; Is_Present; Blocking : out Boolean; Get_Value; Conversion_Failed; Witnesses : in out Involvement_List) return Validation_Result`.
  La logique est celle de `Evaluate_With_Blocking` (`typed_rules.adb:201-278`), déplacée, et `Generate_Auto_Message`
  (`typed_rules.adb:26-67`) suit avec elle (elle n'a pas d'autre appelant, cf. A.1).
- **Visibilité (vérifiée)** : un enfant privé de `Aclida.CLI` est visible des descendants de `Aclida.CLI`, donc du
  corps de `Aclida.CLI.Commands.Root_Command` et de `Aclida.CLI.Validation.Typed_Rules`, et de rien hors de la
  hiérarchie. **Précédent exact** : `libs/cli/src/aclida-cli-recording.ads:43` (`private package Aclida.CLI.Recording`),
  importé par `root_command.adb:53` (`with Aclida.CLI.Recording;`) et utilisé à `root_command.adb:8510`.
- **Typed_Rule est public** : `typed_rules.ads:112-117` (champs `Condition`, `Effect`, `Message`, `Severity`). Le
  nouvel enfant peut donc lire la règle sans entrée nouvelle.
- **Appelant** : `root_command.adb:8512` appelle `Aclida.CLI.Rule_Witnesses.Evaluate_With_Witnesses` ; `root_command.adb`
  reçoit `with Aclida.CLI.Rule_Witnesses;` à côté de la ligne 53.
- **`Aclida.CLI.Validation.Typed_Rules.Evaluate_With_Blocking` garde son profil public** (`typed_rules.ads:272`) et
  devient une délégation vers `Rule_Witnesses` avec une liste locale jetée. Il n'y a plus qu'une seule implémentation.
  Dépendance : le corps de `typed_rules.adb` fait `with Aclida.CLI.Rule_Witnesses;` ; la spec de `Rule_Witnesses`
  `with` seulement `Typed_Rules` (spec) : pas de cycle de spécifications.
- **`SPARK_Mode => Off`** sur le nouvel enfant : il contient la logique de rendu de témoins et n'est pas une unité `On`.

### B.5 Texte du « quand » : `When_Text` et `Rule_Text`

Une seule fonction `When_Text (Rule, Cond_Witnesses)` sert tous les textes `when …` (interdit, obligation, `Fail`,
note du `With_Message`) :

1. Si les témoins de condition sont **un seul** `Role_Absent` → `When_Text` = texte de l'absence, msgid existant
   `'{0}' is absent` (`concrete_conditions.adb:79`, contexte `error`).
2. Sinon (témoins de valeur ou de présence, ou plusieurs absences) → `When_Text` = `Rule_Text (Rule.Condition)`.
   Plusieurs absences : repli sur `Rule_Text` (décidé, F3).

Corrections de `Rule_Text` (`concrete_conditions.adb:419-459`) :
- **(a) obligatoire.** `Implied (P, V)` ne doit élider `P` que si `V` est un leaf de valeur (comparaison, plage,
  chaîne) portant sur la même option. Aujourd'hui il élide aussi devant `Not(...)` (bug A.1).
- **(b) décidé (F4)** : `Not(Present X)` → `'X' is absent` ; `Not(Not X)` → texte de `X`. Structure et groupement conservés.

### B.6 D-m : stockage sans plafond

Décision humaine du 2026-11-27 (§0) : `Involvement_List` devient un type **privé**. Profils exacts dans
`aclida-cli-validation-condition_interface.ads` (partie publique, puis partie privée) :

```ada
type Involvement_List is private;

--  Number of involvements in List, in order of first appearance.
function Length (List : Involvement_List) return Natural;

--  The Index-th involvement of List (1 = first appended).
function Element (List : Involvement_List; Index : Positive) return Involvement
with Pre => Index in 1 .. Length (List);

--  unchanged, still public: append Arg with Role unless already in List with that role
procedure Add (List : in out Involvement_List; Arg : Argument_Access; Role : Involvement_Role);

private
   package Involvement_Vectors is new SPARK.Containers.Formal.Unbounded_Vectors
     (Index_Type => Positive, Element_Type => Involvement);   --  precedent: root_command.ads:2188
   type Involvement_List is record
      Items : Involvement_Vectors.Vector;                      --  empty by default, no capacity
   end record;
```

- `Involvement` (handle, rôle) reste public et inchangé, avec ses valeurs par défaut (`Arg => null`, `Role =>
  Role_Present`) : handle non copié (propriété de l'appelant).
- **Liste exacte des changements publics de `Involvement_List`** : (1) le type devient privé ; (2) `Items` et `Count`
  disparaissent ; (3) `Length` et `Element` sont ajoutés (lecture seule) ; (4) `MAX_INVOLVED` et `Involvement_Array`
  disparaissent (aucun doc ne cite `MAX_INVOLVED`, écart #10) ; (5) `Add` garde son profil et sa déduplication, perd
  son garde de capacité ; (6) `Role_Absent` s'ajoute à `Involvement_Role`. Les profils de `Collect_Involved` (conditions et effets)
  sont inchangés.
- **Un objet `Involvement_List` s'obtient par déclaration** (valeur par défaut vide) : aucune fonction de création
  nouvelle. Une extension ne peut plus lire ou écrire `Items`/`Count` : aucun usage hors `libs/cli/src` à HEAD (grep
  ci-dessous).
- **Pas de `Pre` sur `Add`.** La seule `Pre` nouvelle est celle d'`Element` (décision 2026-11-27). Pas de clamp, pas de
  garde, jamais `Assume`.
- **SPARK** : `condition_interface.ads` reste `SPARK_Mode => N/A` (`:33`), aucune unité `On` nouvelle ; le vecteur
  formel n'y est pas prouvé. Pas de statut à choisir pour la liste. `prove-diff` attendu NEW 0 (§B.7).
- **Pas de borne dérivée comme invariant** de la liste (avis Astra) : le nombre de couples dépend du filtrage par
  racine et des doublons provisoires.
- **Lecteurs de `Items` et `Count` [HEAD] à migrer vers `Length` / `Element`** (grep sur `libs/`, `docs/`, `tools/`,
  `requirements/` ; aucune lecture dans `libs/cli/tests`, `libs/cli/examples`, `docs/guide`, ni dans les autres crates) :

  | Lecteur | `file:line` [HEAD] | Migration |
  |---|---|---|
  | `Is_Value` : `Involved.Count`, `Involved.Items (I).Arg`, `.Role` | `root_command.adb:4516-4517` | `Length (Involved)`, `Element (Involved, I).Arg / .Role` |
  | boucle de répartition par rôle : `Involved.Count`, `Involved.Items (K).Arg` | `root_command.adb:4557, 4559` | idem |
  | `case Involved.Items (K).Role`, `Has_Value_Role`, `Any_Of` | `root_command.adb:4562, 4568, 4573` | `Element (Involved, K).Role` ; bras `Role_Absent` ajouté (E3) |
  | recherche de la faute : `Involved.Count`, `Involved.Items (I)` | `root_command.adb:4817-4819` | idem |
  | écrivains, inchangés (passent par `Add`) | `concrete_conditions.adb:383` ; `typed_constraints.adb:313, 327` ; `types-constrained-strings.adb:2633` ; `concrete_effects.adb:502, 516, 530, 551, 556` ; `condition_interface.adb:56-67` | aucun changement d'appel |

  Le seul code qui touche les champs est `condition_interface.adb:56-69` (corps de `Add`) et `root_command.adb`.
- **Rendu, plafond des tableaux** : `type Index_Array is array (1 .. Cond_If.MAX_INVOLVED) of Natural` et `Conds`,
  `Missing`, `Forbidden` (`root_command.adb:4507-4509`) **disparaissent**. Ils deviennent des vecteurs non bornés locaux
  au corps de `Constraint_Diagnostic` (instance de `SPARK.Containers.Formal.Unbounded_Vectors (Positive, Natural)`,
  même précédent) ; `Names` et `First_In_Line` (`:4519, :4535`) prennent ce vecteur. Les compteurs `N_Conds`,
  `N_Missing`, `N_Forbidden` sont remplacés par leurs `Length`. Les `Missing (N_Missing) := J` / `Forbidden (...) := J`
  (`:4572, :4577`), sans contrôle à HEAD, deviennent des `Append` sans plafond. `Conds` reste dédupliqué par indice J
  (`:4564`) ; `Index_Of` : `root_command.adb:2754`.
- Un témoin dont `Index_Of` vaut `0` (argument hors racine) est ignoré (comportement actuel, `:4559-4561`) : à documenter.
- **Écart au § B.6 (E3, orchestrateur)** : `Conds`, `Missing` et `Forbidden` ne sont pas des vecteurs non bornés. Ils sont
  dimensionnés par comptage des témoins candidats de chaque rôle (`Count_Role`, sur la liste de la condition et celle de
  l'effet) : un élément au plus par témoin, sans constante, sans plafond ni clamp. Un témoin hors racine ou répété laisse
  son élément inutilisé.

### B.7 Statut SPARK (unités touchées)

| Unité | Statut | Preuve | Note |
|---|---|---|---|
| `aclida-cli-validation-condition_interface.ads/.adb` | N/A (`.ads:33`) | aucune | couverture stmt + MC/DC ; type privé + vecteur formel non prouvés ; ni clamp ni `Assume` |
| `aclida-cli-validation-concrete_conditions.ads/.adb` | N/A (`.ads:31`) | aucune | idem |
| `aclida-cli-validation-typed_constraints.ads/.adb` | N/A (`.ads:45`) | aucune | idem |
| `aclida-cli-validation-typed_rules.ads/.adb` | N/A (`.ads:46`) | aucune | profil inchangé ; corps délégué |
| `aclida-cli-rule_witnesses.ads/.adb` (nouveau, enfant privé) | `SPARK_Mode => Off` | aucune | évaluateur à témoins |
| `aclida-cli-validation-concrete_effects.adb` | N/A (`.ads:28`) | aucune | liste de témoins seulement |
| `aclida-cli-types-constrained-strings.ads` | `SPARK_Mode => On` (`:90`) | `prove-diff` | **spec inchangée** (les surcharges sont dans le corps) |
| `aclida-cli-types-constrained-strings.adb` | corps `SPARK_Mode => Off` (`:30`) | aucune | surcharges `Explain` ici |
| `aclida-cli-commands-root_command.ads/.adb` | hors SPARK (pas de `SPARK_Mode`) | aucune | rendu |

Attendu : `libs/cli`, `prove-diff` avec **NEW 0**. Aucune unité `On` nouvelle ; aucune spec `On` modifiée.

### B.8 Contrat des extensions utilisateur

- Une condition utilisateur qui ne redéfinit que `Evaluate` : évaluée une fois, sortie inchangée, aucun témoin `False`,
  témoins `True` = ceux de son `Collect_Involved` (aucun par défaut). Sortie identique à HEAD (T26).
- Une condition utilisateur **composée** de conditions de bibliothèque doit appeler `Explain` sur ses fils ; sinon elle n'a aucun témoin (documenté dans l'ADR).
- Une extension opaque court-circuitée n'émet aucun témoin (écrit dans le contrat de `Explain`).
- Une surcharge utilisateur de `Collect_Involved` peut être appelée sur une règle réussie ou sur un fils écarté ensuite. Si elle a des effets de bord, le changement est observable : risque accepté, voir R5.

### B.9 Pré, défensif, API publique

- **Une seule `Pre` publique nouvelle** : celle d'`Element` (`Index in 1 .. Length (List)`), accordée le 2026-11-27.
  Aucune sur `Add`, `Explain`, `Length`. Aucun garde de capacité. Aucun clamp. Aucun `Assume`.
- Changements d'API publique (pré-release, sans `!`), liste exacte : + `Explain` ; + `Role_Absent` ; `Involvement_List`
  devient **privé** ; + `Length`, + `Element` (profils §B.6) ; − `Items`, − `Count`, − `MAX_INVOLVED`, − `Involvement_Array`.
- **Inchangés** : `Evaluate_With_Blocking` (profil), `Add` (profil et déduplication), `Collect_Involved` (déclaré),
  `Involvement` (type et valeurs par défaut).
- **Interne** : `Aclida.CLI.Rule_Witnesses` (enfant privé, non publique).
- Chacun figure dans le `CHANGELOG` (E3) et l'ADR-0030 (D.5).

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
| 6 | racine d'issue `Unknown` (ex. `And(Unknown, True)`), effet en échec | aucun témoin ; pas de texte `when` sur la condition ; texte de l'effet | effet | inchangé |
| 7 | `Absent(x)` interdit `y` ; `app --y` | `error: when '--x' is absent, '--y' cannot be used` | primaire `--y` | `remove '--y'` |
| 8 | `Not(Not(Present a))` interdit `b` ; `app --a --b` | `error: '--b' cannot be used with '--a'` (corrigé en E3 par l'orchestrateur : double négation pliée = rendu de `Present`, cf. F4) | primaire `--b` ; secondaire `--a` | `remove '--b'` |
| 9 | option `--age` à défaut `30`, absente de la ligne ; `Not(age < 18)` interdit `nightclub` | `error: when '--age' is absent, '--nightclub' cannot be used` (un défaut ne rend pas présent, `llr_9_val.4`) | primaire `--nightclub` | `remove` |
| 10 | `--age` fournie par l'environnement (`APP_AGE=30`) ; `app --nightclub` | `error: when not ('--age' < '18'), '--nightclub' cannot be used` ; nom et provenance selon `Typed_Name_Of` (`root_command.adb:4412`) **À VÉRIFIER** | primaire `--nightclub` ; **aucun span sur la valeur** (pas de jeton) | `remove` |
| 11 | cas 1 avec `With_Message "custom"` | `error: custom` ; `note: '--age' is absent` | primaire `--nightclub` | `remove` |
| 12 | `Not(age<18)` interdit `a` et `b` ; `app --b --a` | `error: when '--age' is absent, '--a', '--b' cannot be used` (ordre des noms = ordre de la règle, comme aujourd'hui) | primaire sur `--b` (premier de la ligne de commande, D-c) ; secondaire `--a` | `remove '--a', '--b'` |
| 13 | 17 feuilles présentes en `And` + effet `Must_Not_Have T` | `error: '--t' cannot be used with '--o1', …, '--o17'` | primaire `--t` ; secondaires sur les 17 | `remove '--t'` |
| 14 | extension évaluée comptée dans `Or` (§E1) | rendu selon le cas réel ; **compteur = 1** par évaluation | selon le cas | selon le cas |

Textes présumés à partir du code HEAD : cas 5 (`root_command.adb:4642-4651`), cas 2 (forme `when {0}, {1} cannot be used`,
`:4601`), cas 3 (`:4629-4639`). Cas 6 : branche `{0} cannot be used here` (`:4652-4660`) ou repli `else` (`:4730-4731`) ;
**à vérifier** en E1.

### C.2 Spans

- **Primaire** : premier interdit dans l'ordre de la ligne de commande (D-c, `First_In_Line`, `:4535-4544`). Sinon,
  premier exigeant dans l'ordre de la ligne de commande. Sinon, insertion (`:4773-4777`, primaire si aucune condition
  n'a de jeton).
- **Secondaire** : les autres interdits ; le mot d'une condition présente (`Point_At_Word`) ; la valeur d'une condition
  de valeur (`Point_At_Argument`, `Primary => False`).
- **Aucun span** pour un témoin `Role_Absent` (pas de jeton). Pour une valeur sans jeton (environnement, défaut), pas de
  span, et **un tel témoin ne peut pas être primaire** : filtrer les candidats primaires par `Last_Token_Of > 0` avant le classement.
- **Risque R1** : si aucun candidat n'a de jeton et qu'il n'y a pas d'insertion, le diagnostic n'a pas de span primaire.
  Vérifier que le rendu le supporte (E3). **À VÉRIFIER**.
- Span de valeur : un `Point_At_Argument` pour **chaque** opérande valeur, secondaire compris.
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

**Nouveau (décidé, Q5)** : `msgctxt "note" msgid "'{0}' is absent"` pour le témoin d'absence d'un `With_Message`.
**Aucun autre nouveau msgid** : la conjonction de plusieurs absences est repliée sur `Rule_Text` (F3, décidé).

**Catalogue** : `tools/i18n_extract/scripts/regen_pot.sh` puis `--check` (CI, `ci.yml:1277`). Tout sous-lot qui déplace
une ligne de `root_command.adb` régénère les références `#:`.

---

## D. Exigences : textes proposés

Textes en anglais (langue des YAML et de l'ADR). Chaque amendement porte `meta.decision`. `meta.decision` commun :
`D-i/D-m, human 2026-11-26, amended 2026-11-27 (option b; workflow/lot1b-polarity/study.md)`.

### D.1 `llr_9_val.4` (ajout d'un paragraphe)

> An argument takes part in the involvement of a failed rule through the outcome of the condition that names it:
> a presence test, a comparison or a range on an argument that is absent makes the argument absent, not present
> with a value, and a declared default never makes an argument present. A comparison and a range follow the same
> criterion. An absent argument has no token and no span.

### D.2 `llr_9_val.17` (ajout)

> A condition whose outcome is unknown names no argument; a composite condition whose outcome is unknown names none
> of its operands; an operand that is not evaluated because of short-circuit names nothing.

Note : cet amendement **n'est pas** pour F5. `llr_9_val.17` exige déjà (`llr_9_val.yaml:380-407`) qu'une feuille dépendant
d'une valeur, évaluée, qui lit un argument présent dont la conversion a échoué donne `Unknown` (bloquant). Aucun amendement
n'est nécessaire pour aligner les feuilles chaîne (§F5).

### D.3 `llr_15_diagnostics.7` (réécriture de la phrase « null default » + une puce)

Remplacer « conditions and effects report the arguments they involve through a primitive with a null default »
par :

> a condition reports the arguments that make its outcome through the primitive `Explain`; the default body of
> `Explain`, which application-defined conditions inherit, reports what `Collect_Involved` reports for a true outcome
> and nothing for a false outcome, so that such conditions compile and behave unchanged; the library conditions
> (presence, absence, comparisons, ranges, string tests, `And`, `Or`, `Not`) report the witnesses of a false outcome
> as well as of a true one; effects keep `Collect_Involved`.

Ajouter une puce après la puce des conditions sur une valeur :

> * a rule whose condition makes an argument absent: the built message names the absence, as in `when '--age' is
>   absent, '--nightclub' cannot be used`, with no span on the absent argument; a negated condition whose operands are
>   present is stated by its condition text (`when not ('--age' < '18'), …`); the absence that a `With_Message` text
>   does not name is stated in a note, `'--age' is absent`.

### D.4 Nouvelles exigences

- `llr_9_val.37` (contrat de `Explain`) :
  > The framework shall make `Explain` evaluate a condition once and append to the involvement list the witnesses of
  > the outcome it obtains (true: the arguments that make it true; false: the arguments that make it false, an absent
  > argument included; unknown: none). A composite keeps the witnesses of the operands whose outcome it uses and no
  > others. The default body of `Explain` reports nothing for a false outcome, and an extension that overrides only
  > `Evaluate` keeps its outcome.
  > *Reformulé en EARS (validateur E-EARS-NOSHALL), sens inchangé.*
- `llr_15_diagnostics.18` (capacité) :
  > The framework shall report all the arguments that a failed rule involves, without a fixed capacity: no argument of
  > a failed rule is dropped from the diagnostic, whatever the number of arguments that the rule names.
  > *Reformulé en EARS (validateur E-EARS-NOSHALL), sens inchangé.*

### D.5 ADR-0030 (amendement)

Remplacer « a new null primitive (`Collect_Involved`) » par : « a new primitive `Explain` on conditions, whose default
body reports what `Collect_Involved` reports for a true outcome and nothing for a false one, and which the library
conditions override to report the witnesses of both outcomes; `Collect_Involved` remains on effects with a null
default ». Mettre à jour les lignes 273-274 (« Two new primitives ») : `Explain` sur les conditions, `Collect_Involved`
sur les effets. Ajouter : suppression de `MAX_INVOLVED` et des champs `Items`/`Count`, `Involvement_List` privé (vecteur non borné
caché) avec accesseurs de lecture `Length` et `Element`, `Add` inchangé (déduplication conservée), évaluateur à
témoins interne (enfant privé `Aclida.CLI.Rule_Witnesses`, non public).

Documentation à suivre : `docs/tech-specs/diagnostics.md:98` et `docs/improvement-backlog.md:225`.

---

## E. Sous-lots

Ordre : E1 → E2 → E3, sur une même branche. Chaque sous-lot passe ses gates avant le suivant. Découpage pour l'option (b).

### E1. Contrat, LLR, tests rouges (0,5-1 j)

- **Fichiers** : `requirements/llr/llr_9_val.yaml` (.4, .17, .37), `requirements/llr/llr_15_diagnostics.yaml` (.7, .18),
  `docs/adr/0030-diagnostic-value-and-rendering.md`, `docs/tech-specs/diagnostics.md`, `docs/improvement-backlog.md` ;
  tests dans `libs/cli/tests/src/aclida_constraint_diagnostics_tests.adb` (et `.ads`).
- **Pas de code de production.** E1 ne commite que des tests **qui compilent sur HEAD** (règle du workflow : les tests
  compilent, même rouges ; `engine/workflow/README.md:28-30, 41`). Ce sont les tests intégrés ci-dessous : `Root.Run`,
  `Rule_Text` (public) et extensions de test ; ceux marqués **rouge** sont compilés et exécutés par la gate et échouent
  à HEAD (rouge attendu).
- **Les tests directs d'`Explain`, `Length`, `Element` et `Add` ne sont pas dans E1** : ils ne peuvent pas compiler sur
  HEAD (ces entrées n'existent pas). Leur création **et** leur branchement sur la suite sont le premier changement
  d'E2 (§E2), dans le même changement que les déclarations publiques. Aucun fichier non compilé n'est commité.
- **Tests** (préfixe `Test_`, `--@covers` pour chacun) :

  | Nom | Scénario | Attendu |
  |---|---|---|
  | `Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule` | `Or(Always, Recording)`, effet `Fail` ; compteur `Recording` remis à 0 avant `Root.Run` | compteur = **0** ; rouge à HEAD (lecture : 1), écart #17 |
  | `Test_Or_Operand_Evaluated_Once_In_Failed_Rule` | `Or(Recording, Always)`, effet `Fail` | compteur = **1** ; rouge à HEAD (lecture : 2), écart #5 |
  | `Test_Not_Comparison_Absent_Option_Is_Named` | cas 1 | texte exact C.1 ; rouge à HEAD |
  | `Test_Not_Comparison_Present_Value_Keeps_Rule_Text` | cas 2 | texte exact ; secondaire sur `30` |
  | `Test_Range_Absent_Option_Is_Named` | cas 1 avec plage | comme cas 1 |
  | `Test_Not_Present_Requires_Names_Absence` | cas 3 | `when '--config' is absent, …` |
  | `Test_Not_And_Names_Only_Failing_Operand` | cas 4 | pas de span sur `--a` |
  | `Test_Or_Omits_Absent_Operand_When_Other_Is_True` | cas 5 | `--age` absent du message (non-régression, vert) |
  | `Test_Not_And_Unknown_False_Names_Only_False_Operand` | `Not(And(Unknown, False))` | seul le côté `False` ; **scénario de conversion à valider à HEAD** (le parseur peut bloquer avant la règle) |
  | `Test_Unknown_Root_Failed_Effect_Names_No_Condition` | racine `Unknown`, effet en échec | aucun texte `when` sur la condition |
  | `Test_Direct_Absent_Condition_Is_Named` | cas 7 | `when '--x' is absent` |
  | `Test_Double_Negation_Text_Is_Folded` | cas 8 | `'--b' cannot be used with '--a'` (corrigé en E3 : double négation pliée = rendu de `Present`, cf. F4) |
  | `Test_Declared_Default_Absent_Is_Named_Absent` | cas 9 | `is absent` malgré le défaut |
  | `Test_Environment_Value_Has_No_Token_Span` | cas 10 | aucun span sur la valeur d'environnement |
  | `Test_With_Message_Absent_Cause_Is_Noted` | cas 11 | note `'--age' is absent` |
  | `Test_Two_Forbidden_Primary_Is_First_On_Command_Line` | cas 12 | primaire sur `--b` |
  | `Test_Sixteen_Witnesses_Keep_Effect_Target` | 16 témoins distincts puis cible interdite (D-m) | la cible est nommée et porte le span primaire |
  | `Test_Seventeen_Witnesses_Keep_Effect_Target` | 17 témoins distincts puis cible interdite (D-m) | idem |
  | `Test_Short_Circuited_Operand_Names_Nothing` | `And(False, extension)` | extension non évaluée, aucun témoin |
  | `Test_String_Equals_Absent_Is_Named` | `Not(String_Equals)` sur option absente | `when '--x' is absent` |
  | `Test_String_One_Of_Absent_Is_Named` | idem, `One_Of` | idem |
  | `Test_String_Length_Absent_Is_Named` | idem, `Length` | idem |
  | `Test_String_Pattern_Absent_Is_Named` | idem, `Pattern` | idem |
  | `Test_String_Char_Set_Absent_Is_Named` | idem, `Char_Set` | idem |
  | `Test_String_Conversion_Failure_Reachability` | option chaîne dont la conversion échoue, règle sur chacune des cinq feuilles chaîne, effet en échec (`Root.Run`) | **sonde de reachabilité** : le résultat est consigné (§F5, message de commit E1). Atteignable : la sonde devient `Test_String_Leaf_Conversion_Failed_Is_Unknown` (cinq cas, **rouge à HEAD**, exigé par `llr_9_val.17`). Non atteignable : la sonde reste, verte, et documente l'absence de cas (aucun changement de code) |
  | `Test_Rule_Text_Keeps_Presence_Under_Negated_Value` | `Rule_Text (Present X and Not(X < 18))` | contient `'X' is present` (**rouge à HEAD**, bug A.1) |
  | `Test_Exactly_One_Conflict_Excludes_Condition_Witness` | `Present(c)` + `Exactly_One(a, b)`, `a`, `b` présents | liste `a, b` seulement ; **à confirmer à HEAD** (écart #6) |
  | `Test_Application_Condition_Output_Unchanged` | extension ne redéfinissant que `Evaluate` | sortie identique à HEAD (vert) |

- **Gates** : `gmake validate-reqs`, `gmake trace-check` (nouvelles LLR `@covers` acceptées) ; build standard **et**
  la **gate de phase rouge** (définie ci-dessous) avec pour liste attendue les tests marqués **rouge** ci-dessus.
- **Gate de phase rouge** (E1, premier changement d'E2, fin d'E2 ; conforme à l'oracle `engine/workflow/README.md:28-30,41`
  : les tests compilent, leur exécution est attendue rouge) : `cd libs/cli/tests && alr build` **RC 0** (la suite compile) ;
  puis `./bin/standard/aclida_cli_tests` **lancé depuis `libs/cli/tests`** (les tests golden de KI-046, `aclida_conversion_golden_tests.adb`, lisent leurs fichiers par un chemin relatif à ce répertoire : lancé ailleurs, trois d'entre eux échouent hors de toute modification), dont le code retour est **0 même quand des assertions échouent** (AUnit ne sort pas non nul) et ne juge donc **pas** la
  gate : la gate est que l'ensemble des tests en échec (lignes `FAIL`/`ERROR` du rapport AUnit) est **exactement** la
  liste attendue nommée de la phase (consignée dans le message de commit), et que tous les autres passent ; `gmake
  trace-check` RC 0. `gmake test` n'est qualifié de **vert** (RC 0) qu'en fin d'**E3**, quand plus aucun test n'est rouge.
- **Estimation** : 0,5-1 j.

#### E1 : Rendu dérivé des conventions existantes (consigné à l'exécution d'E1)

Le § C ne fixe pas tous les détails de rendu. Chaque dérivation suit la convention épinglée à HEAD par un test voisin
(`libs/cli/tests/src/`), qui est cité ci-dessous :

| Détail | Dérivation | Test voisin épinglé |
|---|---|---|
| Span secondaire d'une valeur de condition (cas 2) : `--` sous la valeur, sans libellé | identique à la forme `when '--age' < '18', …` | `aclida_constraint_diagnostics_tests.adb:711-718` (`Test_Forbids_Value_Condition`) |
| Primaire d'un interdit sous `… cannot be used` : `^` sans libellé | identique | `…:381-389` (`Test_Default_Not_Present`), `…:711-718` |
| Secondaire d'une présence (cas 8) : `---` sans libellé sous le nom de l'option | identique à `-----` sous `--tmp` | `…:381-389` (`Test_Default_Not_Present`) |
| Insertion d'un argument absent (cas 3) : `^ add it here` après `app` | identique à `^ add one of them here` sur `app` seul | `…:685-691` (`Test_Requires_One_Of`) |
| Ordre `= help:` puis `= note:` (cas 11) | identique | `aclida_parse_diagnostics_tests.adb:469-471` (`Test_Repeated_Negated_Flag`) |
| Nom d'une valeur d'environnement (cas 10) | `Typed_Name_Of` rend `Quoted (Display_Name (Arg))` sans jeton de ligne de commande : `'--age'` | `root_command.adb:4412-4424` |
| Valeur d'environnement sans span (cas 10) | pas de jeton, donc pas de span (C.2) ; pas de note (aucune note n'est prescrite) | C.2 |
| Span sur le nom de l'option (secondaire `-----`) et sur la valeur (primaire `^`) d'une valeur de condition sans cible | HEAD l'affiche pour `--age 5` : `----- ^` | `Test_Value_Condition_Without_Target_States_Condition_First` (même fichier) |

Sorties HEAD constatées (non-régression, attendus verts) :
- cas 5 (`Or (age < 18, vip)`, `--vip --nightclub`) : `error: '--nightclub' cannot be used with '--vip'`, span
  `----- ^^^^^^^^^^^` (`--vip` secondaire, `--nightclub` primaire, sans libellé). **Écart** : B.2/B.3 (Or, côté vrai :
  `Role_Present vip`) ajouterait un span secondaire sur `--vip` ; le study dit « inchangé ». Retenu : HEAD (vert).
- cas 6 (racine `Unknown`) : erreur de conversion puis `error: root unknown failed` ; span `-----` sur `--age`,
  `^^^^^^^^^^^^` sur la valeur. Aucun `when`. Retenu : HEAD (vert).

**Liste rouge effective (E1, gate de phase rouge)** : 18 tests échouent, tous contre leur cible (aucun n'a passé au
HEAD) : `Test_Not_Comparison_Absent_Option_Is_Named`, `Test_Declared_Default_Absent_Is_Named_Absent`,
`Test_Direct_Absent_Condition_Is_Named`, `Test_Double_Negation_Text_Is_Folded`, `Test_Not_And_Names_Only_Failing_Operand`,
`Test_Two_Forbidden_Primary_Is_First_On_Command_Line`, `Test_Rule_Text_Keeps_Presence_Under_Negated_Value`,
`Test_Range_Absent_Option_Is_Named`, `Test_Not_Present_Requires_Names_Absence`,
`Test_Not_Comparison_Present_Value_Keeps_Rule_Text`, `Test_Environment_Value_Has_No_Token_Span`,
`Test_With_Message_Absent_Cause_Is_Noted`, `Test_String_Equals_Absent_Is_Named`, `Test_String_Length_Absent_Is_Named`,
`Test_String_Pattern_Absent_Is_Named`, `Test_String_One_Of_Absent_Is_Named`, `Test_String_Char_Set_Absent_Is_Named`,
`Test_Short_Circuited_Operand_Names_Nothing`.

**Incohérence du study** : seuls `Test_Not_Comparison_Absent_Option_Is_Named` et `Test_Rule_Text_Keeps_Presence_Under_Negated_Value`
sont marqués « rouge » dans § E1 ; les 16 autres ont une cible différente de HEAD et sont donc rouges. Proposition : les
marquer rouge dans le study (à décider par l'orchestrateur ; le study n'est pas modifié ici sur ce point).

**Tests non écrits en E1** (cible non fixée par le study, ou gate non atteinte) :
- `Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule` et `Test_Or_Operand_Evaluated_Once_In_Failed_Rule` :
  la règle n'a aucun jeton (R1, § C.2) ; le rendu d'un diagnostic sans span primaire n'est pas fixé.
- `Test_Not_And_Unknown_False_Names_Only_False_Operand` : scénario de conversion non construit (validation HEAD non faite).
- `Test_Sixteen_Witnesses_Keep_Effect_Target` et `Test_Seventeen_Witnesses_Keep_Effect_Target` : le study n'assertit que
  « la cible est nommée et porte le span primaire » ; la sortie complète à 16-17 soulignements n'est pas fixée. **Conséquence** :
  `llr_15_diagnostics.18` n'a aucun test de couverture, donc `gmake trace-check` échoue (`E-TRACE-UNCOVERED`).
- `Test_String_Conversion_Failure_Reachability` (sonde F5) : **non exécutée**. Preuve de code, négative :
  `Add_Value_From_String` de `String_Option` ajoute la valeur et renvoie `Validation_Success`
  (`types-constrained-strings.adb:1449-1456` ; parent `arguments.adb:327`) ; `Run_Conversion_Failed` n'est posé qu'au rejet
  de la valeur à l'argv (`root_command.adb:5177`). Une feuille chaîne ne peut donc pas lire un échec de conversion : cas non
  atteignable. Une sonde d'exécution reste à écrire si l'orchestrateur la veut.
- `Test_Exactly_One_Conflict_Excludes_Condition_Witness` : écarté. Le HEAD liste aussi `--c` (`options '--c', '--a', '--b' cannot
  be used together`, confirmant l'écart #6), mais le § E1 ne fixe que « liste a, b seulement », pas le reste du rendu.

#### E1 : classement final (2e passe, 2026-11-27) : liste rouge et tests verts

Méthode : pour chaque échec, sortie réelle comparée à l'attendu ligne à ligne. Un test est **rouge légitime (a)** si
l'écart porte uniquement sur ce que le lot change (nom d'un argument absent, `Role_Absent`, note d'absence, plafond,
`Rule_Text` corrigé, explication en une passe). Sinon l'attendu est faux (b) et il est corrigé sur HEAD.

| Test | Écart constaté (E = cible, G = sortie réelle) | Classe |
|---|---|---|
| `Test_Not_Comparison_Absent_Option_Is_Named` (cas 1) | seule la ligne 1 : `when '--age' is absent` / `'--nightclub' cannot be used here` | (a) |
| `Test_Declared_Default_Absent_Is_Named_Absent` (cas 9) | ligne 1 seule | (a) |
| `Test_Direct_Absent_Condition_Is_Named` (cas 7) | ligne 1 seule | (a) |
| `Test_Double_Negation_Text_Is_Folded` (cas 8) | ligne 1 ; plus le span secondaire `---` sur `--a` (témoin de présence, absent au HEAD) | (a) |
| `Test_Not_And_Names_Only_Failing_Operand` (cas 4) | ligne 1 seule (primaire sur `--publish` identique) | (a) |
| `Test_Two_Forbidden_Primary_Is_First_On_Command_Line` (cas 12) | ligne 1 seule : les spans D-c (`^^^ ---`) sont **identiques au HEAD** ; l'écart est le nom de l'absence | (a) |
| `Test_Rule_Text_Keeps_Presence_Under_Negated_Value` (A.1) | `not ('--age' < '18')` au lieu de `'--age' is present and not (...)` | (a) |
| `Test_Range_Absent_Option_Is_Named` (cas 1, plage) | ligne 1 seule | (a) |
| `Test_Not_Present_Requires_Names_Absence` (cas 3) | ligne 1 : `when '--config' is absent,` manque | (a) |
| `Test_Not_Comparison_Present_Value_States_Negated_Condition` (cas 2) | ligne 1 seule : `when not (...)` manque, **spans identiques au HEAD** (`-- ^^^`). Le préfixe `when` d'un témoin de valeur est celui de B.5 (`When_Text`) | (a), jugement signalé |
| `Test_Environment_Value_Has_No_Token_Span` (cas 10) | ligne 1 seule (même écart que cas 2) ; nom `'--age'` identique | (a), jugement signalé |
| `Test_With_Message_Absent_Cause_Is_Noted` (cas 11) | la note `= note: '--age' is absent` manque | (a) |
| `Test_String_Equals/Length/Pattern/One_Of/Char_Set_Absent_Is_Named` (×5) | ligne 1 seule | (a) |
| `Test_Short_Circuited_Operand_Names_Nothing` | ligne 1 (`when '--x' is absent`, témoin de `And` faux) ; le compteur reste 0 | (a) |
| `Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule` | sortie HEAD **identique** ; compteur 1 au lieu de 0 | (a) |
| `Test_Or_Operand_Evaluated_Once_In_Failed_Rule` | sortie HEAD identique ; compteur 2 au lieu de 1 | (a) |
| `Test_Not_And_Unknown_False_Names_Only_False_Operand` | bloc de conversion **identique au HEAD** ; ligne 6 seule : `when '--b' is absent` | (a) |
| `Test_Exactly_One_Conflict_Excludes_Condition_Witness` | ligne 1 et ligne de span : `--c` retiré (écart #6) ; spans de `a`/`b` **identiques au HEAD** | (a) |

**Liste rouge finale : 24 tests** (`Test_Not_Comparison_Absent_Option_Is_Named`, `Test_Declared_Default_Absent_Is_Named_Absent`,
`Test_Direct_Absent_Condition_Is_Named`, `Test_Double_Negation_Text_Is_Folded`, `Test_Not_And_Names_Only_Failing_Operand`,
`Test_Two_Forbidden_Primary_Is_First_On_Command_Line`, `Test_Rule_Text_Keeps_Presence_Under_Negated_Value`,
`Test_Range_Absent_Option_Is_Named`, `Test_Not_Present_Requires_Names_Absence`, `Test_Not_Comparison_Present_Value_States_Negated_Condition`,
`Test_Environment_Value_Has_No_Token_Span`, `Test_With_Message_Absent_Cause_Is_Noted`, `Test_String_Equals_Absent_Is_Named`,
`Test_String_Length_Absent_Is_Named`, `Test_String_Pattern_Absent_Is_Named`, `Test_String_One_Of_Absent_Is_Named`,
`Test_String_Char_Set_Absent_Is_Named`, `Test_Short_Circuited_Operand_Names_Nothing`,
`Test_Or_Short_Circuited_Operand_Not_Evaluated_In_Failed_Rule`, `Test_Or_Operand_Evaluated_Once_In_Failed_Rule`,
`Test_Not_And_Unknown_False_Names_Only_False_Operand`, `Test_Exactly_One_Conflict_Excludes_Condition_Witness`,
`Test_Sixteen_Witnesses_Keep_Effect_Target`, `Test_Seventeen_Witnesses_Keep_Effect_Target`).

**Verts (non-régression, sortie HEAD)** : `Test_Fifteen_Witnesses_Keep_Forbidden_Target` (quinze témoins, cible nommée : le
gabarit de la cible existe déjà au HEAD jusqu'à quinze entrées), `Test_Or_Omits_Absent_Operand_When_Other_Is_True` (cas 5 ;
spans HEAD, voir R7), `Test_Unknown_Root_Failed_Effect_Names_No_Condition` (cas 6),
`Test_Application_Condition_Output_Unchanged` (llr_9_val.37), `Test_String_Conversion_Failure_Reachability` (F5).

**Rendu à seize et dix-sept témoins (dérivé, llr_15_diagnostics.18)**

- Le HEAD à seize témoins n'est pas la cible : la cible (`Test_Sixteen`, `Test_Seventeen`) est **perdue** au HEAD. Les
  entrées de la liste (témoins + cible) dépassent le plafond de seize (D-m) ; `Constraint_Diagnostic` retombe alors sur
  le gabarit `options {0} cannot be used together` (`root_command.adb:4703-4712`) sans la cible, et le primaire tombe sur le
  dernier témoin. Le gabarit cible, `{0} cannot be used with {1}`, est choisi dès que la cible est présente
  (`root_command.adb:4642-4651`).
- **Témoin vert à quinze** : `Test_Fifteen_Witnesses_Keep_Forbidden_Target` (quinze témoins plus la cible, seize entrées, sous le
  plafond). Sa sortie HEAD est le gabarit cible et sert de base : message `'--t' cannot be used with '--o1', …, '--o15'`,
  ligne de code `  | …` puis `--o3 … --o15 --t`, soulignements `----` (o3 à o9) et `-----` (o10 à o15), `^^^` sur `--t`,
  notes `related token: --o1` et `--o2`, `= help: remove '--t'`.
- **Mécanisme (code)** : `Snippet` (`aclida-cli-diagnostics-rendering.adb:709-833`). Étape 0 : ligne complète si elle tient
  dans `Avail = Width − GUTTER_WIDTH` (`GUTTER_WIDTH = 4`, `aclida-cli-diagnostics-rendering.ads:57`). Étape 1 : tokens de
  span et voisins seulement. Étape 2 : fenêtre centrée sur le primaire ; si la fin dépasse, `Stop = Total`,
  `Start = Stop − Avail + 1` ; le premier caractère visible est remplacé par `…` ; les spans hors fenêtre deviennent des notes
  `related token: <jeton>` (libellé vide, `:815-817`), dans l'ordre des spans. Largeur : `DEFAULT_COLUMNS` = 80 en puits
  `Capture` (`root_command.adb:330-333`), donc `Avail = 76`.
- **Validation du modèle** : il reproduit le quinze à l'octet (début de fenêtre colonne 13, le `2` de `--o2` remplacé par `…`,
  notes `--o1` et `--o2`). Une seconde position de fenêtre n'est pas testable : le puits `Capture` force la largeur à 80.
- **Seize témoins** (`Test_Sixteen_Witnesses_Keep_Effect_Target`, rouge) : ligne de 94 colonnes, cible en colonnes 92-94.
  Début de fenêtre colonne 19 (espace après `--o3`) : `…--o4 --o5 … --o16 --t`. Notes `related token: --o1`, `--o2`, `--o3`.
  Soulignements `----` pour o4 à o9, `-----` pour o10 à o16, `^^^` sur `--t`.
- **Dix-sept témoins** (`Test_Seventeen_Witnesses_Keep_Effect_Target`, rouge) : ligne de 100 colonnes, cible en colonnes 98-100.
  Début de fenêtre colonne 25 (premier caractère de `--o5` remplacé par `…`, d'où `…-o5 --o6 … --o17 --t`). Notes `--o1` à `--o5`.
  Soulignements `----` pour o6 à o9, `-----` pour o10 à o17, `^^^` sur `--t`.
- **Incertitude** : la fenêtre à seize et dix-sept n'est pas observable au HEAD (cible perdue). Le modèle est validé à une
  position seulement. Le `…-o5` du dix-sept est la conséquence littérale du code (un caractère remplacé), non un choix.
- **Gabarit HEAD à seize** : sa disposition de spans reste celle du gabarit « together » (libellés `cannot be used with this`,
  primaire sur le dernier témoin). Elle est remplacée par le gabarit cible, qui n'a pas de libellé (cf. quinze).
- **Gate** : `llr_15_diagnostics.18` est couverte par le quinze (vert), le seize et le dix-sept (rouges).

**Sonde F5 (`Test_String_Conversion_Failure_Reachability`, vert)** : exécutée. Cinq feuilles chaîne (`Equals`, `Length`,
`Pattern`, `One_Of`, `Char_Set`), chacune avec une règle `Fail` et un argument `--x` d'octet invalide `16#FF#` : aucune n'est
bloquée, la commande réussit, aucune sortie. **Non atteignable** : l'échec de conversion n'existe pas pour une chaîne
(`String_Option.Add_Value_From_String` renvoie toujours `Validation_Success`, `types-constrained-strings.adb:1449-1456`,
`arguments.adb:327` ; `Run_Conversion_Failed` n'est posé qu'au rejet d'un argument de l'argv, `root_command.adb:5177`).

### E2. Évaluation, collecte, capacité (1,5-3,25 j)

- **Premier changement d'E2 (atomique, la suite compile avant de poursuivre)** : les **déclarations publiques**
  (`Explain` avec son corps par défaut, `Role_Absent`, `Involvement_List` privé, `Length`, `Element`, suppression de
  `Items`, `Count`, `MAX_INVOLVED`, `Involvement_Array`, `Add` sans garde de capacité) **et** le nouveau paquet de tests
  directs `libs/cli/tests/src/aclida_condition_explain_tests.ads/.adb`, branché sur la suite de `libs/cli/tests` dans ce
  même changement ; les lecteurs de `Items`/`Count` de `root_command.adb` sont migrés dans ce changement (sinon la
  bibliothèque ne compile pas). Gate de ce changement : `gmake build` (dev et release) RC 0 puis la **gate de phase
  rouge** (E1) : la suite compile ; les tests directs du corps par défaut et de `Add` passent ; la liste attendue des
  tests en échec est exactement `Test_Explain_Library_*` (compilés, rouges jusqu'à leur implémentation plus loin dans
  E2) plus les tests rouges d'E1 encore non traités. Ce n'est qu'une fois cette gate satisfaite que le reste d'E2
  commence.
- **Hiérarchie des extensions de test** (le paquet de tests directs ; `Condition_Interface` a deux primitives abstraites,
  `Evaluate` (`condition_interface.ads:116-120`) et `To_String` (`:178`)) :
  - `Base_Counting` : type concret `new Condition_Interface with` (champs : verdict `Boolean`, accès à un enregistrement de
    compteurs `Evaluate_Calls`, `Outcome_Calls`, `Collect_Calls`). Il fournit `Evaluate` (incrémente `Evaluate_Calls`,
    rend le verdict), `To_String`, et surcharge `Collect_Involved` (incrémente `Collect_Calls`, ajoute un témoin
    `Role_Value`). Il ne redéfinit **pas** `Evaluate_Outcome`. C'est l'extension « `Evaluate` seul » : `Counting_Eval` est
    simplement `Base_Counting`.
  - `Counting_Outcome` : `new Base_Counting with` (champ : issue `Condition_Outcome`), qui redéfinit `Evaluate_Outcome`
    (incrémente `Outcome_Calls`, rend l'issue). Elle hérite de `Evaluate` de `Base_Counting`, qui n'est donc jamais appelé
    par le dispatch voulu : les tests de `Counting_Outcome` vérifient `Evaluate_Calls = 0` et `Outcome_Calls = 1`.
  - Tous les compteurs sont lus **après** l'appel d'`Explain` et remis à zéro avant.
- **Fichiers** :
  - `condition_interface.ads/.adb` : `Explain`, `Role_Absent` ; `Involvement_List` privé (vecteur non borné en partie
    privée), `Length`, `Element` (+ `Pre`), suppression de `Items`, `Count`, `MAX_INVOLVED`, `Involvement_Array` et du garde
    de capacité de `Add` ; la déduplication de `Add` est conservée (profil inchangé).
  - `concrete_conditions.ads/.adb` : `Explain` pour `Present`, `Absent`, `And`, `Or`, `Not`, `Always`, `Never` ; fusion par
    contributions ; `Rule_Text` (a), (b).
  - `typed_constraints.ads/.adb` : `Explain` comparaison et plage.
  - `types-constrained-strings.adb` : `Explain` des cinq feuilles. **Si la sonde F5 de E1 est positive** (conversion
    échouée atteignable) : les cinq feuilles lisent `Conversion_Failed` et rendent `Unknown` sans témoin, **alignées sur
    `llr_9_val.17`** (conformité à l'exigence existante, pas un changement de sémantique : `### Fixed`) ; `String_Equals`
    négatif garde son test de présence (`:1577-1578`). Sinon : aucun changement.
  - `aclida-cli-rule_witnesses.ads/.adb` (**nouveau**, enfant privé, `SPARK_Mode => Off`) : `Evaluate_With_Witnesses`, logique et
    `Generate_Auto_Message` déplacées depuis `typed_rules.adb`.
  - `typed_rules.adb` : `Evaluate_With_Blocking` délègue (profil public `typed_rules.ads:272` inchangé).
  - `concrete_effects.adb` : liste.
  - `root_command.adb` : `with Aclida.CLI.Rule_Witnesses;` ; appel à `:8512` migré ; **tous les lecteurs de `Items`/`Count`**
    (`:4516-4517`, `:4557-4573`, `:4817-4819`, tableau §B.6) passés à `Length`/`Element` ; les tableaux `Index_Array`
    (`:4507-4509`) remplacés par des vecteurs non bornés locaux (le plafond du rendu disparaît dès E2 ; §B.6) ; le
    texte rendu ne change pas en E2 (il change en E3).
  - `libs/cli/tests` : création et branchement du paquet `aclida_condition_explain_tests` (premier changement ci-dessus).
- **Tests directs du contrat public `Explain`** (paquet `aclida_condition_explain_tests`, `--@covers llr_9_val.37`,
  créés et branchés au premier changement d'E2 ; extensions `Base_Counting` (= `Counting_Eval`) et `Counting_Outcome` de la
  hiérarchie ci-dessus ; `Is_Present` local) :

  | Nom | Scénario | Attendu |
  |---|---|---|
  | `Test_Explain_Default_Evaluate_Only_True` | `Counting_Eval`, `Evaluate` rend `True` | `Explain` rend `Condition_True` ; **évaluations = 1** ; `Collect_Involved` appelé **1** fois ; `Length (Into) = 1` (le témoin de l'extension) |
  | `Test_Explain_Default_Evaluate_Only_False` | `Counting_Eval`, `Evaluate` rend `False` | `Condition_False` ; évaluations = 1 ; **`Collect_Involved` jamais appelé** ; `Length (Into) = 0` |
  | `Test_Explain_Default_Evaluate_Outcome_True` | `Counting_Outcome`, issue `Condition_True` | `Condition_True` ; **une seule évaluation dispatchée** (`Outcome_Calls = 1`, `Evaluate_Calls = 0`) ; `Collect_Involved` appelé 1 fois ; `Length = 1` |
  | `Test_Explain_Default_Evaluate_Outcome_False` | `Counting_Outcome`, issue `Condition_False` | `Condition_False` ; `Outcome_Calls = 1`, `Evaluate_Calls = 0` ; `Collect_Involved` jamais appelé ; `Length = 0` |
  | `Test_Explain_Default_Evaluate_Outcome_Unknown` | `Counting_Outcome`, issue `Condition_Unknown` | `Condition_Unknown` ; `Outcome_Calls = 1`, `Evaluate_Calls = 0` ; `Collect_Involved` jamais appelé ; `Length = 0` |
  | `Test_Explain_Default_Appends_To_Existing_List` | liste déjà remplie (2 éléments), `Counting_Eval` `True` | les 2 éléments sont conservés dans l'ordre, le témoin de l'extension est le 3e |
  | `Test_Explain_Library_Present_False_Names_Absence` | `Present(X)`, `X` absent | `Condition_False` ; `Length = 1` ; `Element (1)` = (`X`, `Role_Absent`) |
  | `Test_Explain_Library_Or_Short_Circuit_Once` | `Or(Counting_Eval True, Counting_Eval True)` | `Condition_True` ; **premier fils 1 évaluation, second fils 0** |
  | `Test_Involvement_List_Add_Beyond_Sixteen_Keeps_All` | 40 `Add` d'arguments distincts | `Length = 40` ; `Element (1)` et `Element (40)` corrects ; aucun témoin perdu (D-m) |
  | `Test_Involvement_List_Add_Deduplicates_Handle_And_Role` | `Add (A, Role_Value)` deux fois, puis `Add (A, Role_Present)` | `Length = 2` (doublon exact retiré, rôle distinct conservé) |

- **Tests** : `Test_Explain_*`, `Test_Involvement_List_*`, `Test_Sixteen_*`, `Test_Seventeen_*`, `Test_Or_*`,
  `Test_Short_Circuited_*`, `Test_Rule_Text_*`, `Test_Application_*` passent ; les tests de texte restent rouges jusqu'à
  E3. Si la sonde F5 est positive, `Test_String_Leaf_Conversion_Failed_Is_Unknown` passe en E2.
- **Gates** (après le premier changement, qui a sa propre gate ci-dessus, puis en fin d'E2) : `gmake build` (dev et
  release : `ACLIDA_BUILD_MODE=release gmake build`), sans avertissement ;
  **gate de phase rouge** (E1) avec pour liste attendue exactement les tests de texte qui restent rouges jusqu'à E3
  (tous les autres, y compris `aclida_condition_explain_tests`, passent ; liste de fin d'E2 consignée dans « #### E2 : clôture » ci-dessous) ; `gmake all-coverage` puis `gmake
  check-coverage` (non restreint), lignes touchées en `+`. `gmake test` **vert (RC 0)** est une gate de fin d'**E3**.
- **Branche** : E2 et E3 sur la même branche (le rendu ne compile pas sans les témoins).

#### E2 : clôture (2026-11-27) : liste rouge de fin d'E2 et couverture

- **Liste rouge observée de fin d'E2** (gate de phase rouge, `standard`, `uxstring`, `wide_wide_string`, `vss` : identique sur les quatre) : **17 tests**, tous `FUNC-DIAG-007`, tous des absences non nommées ou des cas `Unknown` / court-circuit dont le texte d'absence est attendu en E3 :
  `Not on an absent option names the absence` (llr_9_val.4, C.1 cas 1), `Declared default still names the absence` (cas 9), `Absent condition names the absence` (cas 7), `Double negation reads as its operand` (cas 8), `Not And names only the failing operand` (cas 4), `Two forbidden under a negated value: primary first` (cas 12), `Not on an absent range names the absence` (cas 1, plage), `Not Present requires names the absence, insertion primary` (cas 3), `With_Message: the absence is noted` (cas 11), `Not Equals / Length / Pattern / One_Of / Char_Set on an absent string names the absence` (×5), `A short-circuited extension is not evaluated and names nothing` (cas 14), `Not And with an Unknown operand names only the False operand` (llr_9_val.17), `Exactly_One under a condition does not list the condition` (écart #6).
- **Passages anticipés légitimes** (sortis de la liste rouge de l'E1) : `Rule_Text keeps the presence under a negated value` (A.1), `Not on a present value states the negated condition` (cas 2), `Environment value: no span on the value` (cas 10), `Or` (court-circuit et évaluation unique), `Sixteen` et `Seventeen witnesses`. Pour les cas 2 et 10 l'assertion porte sur la sortie stderr complète (message, spans, note d'aide) et sur le code de sortie 2 : ce sont des passages légitimes, la correction de `Rule_Text` et du préfixe `when` étant arrivée en E2.
- **Couverture des branches E2 (décisions de clôture)** :
  - `Generate_Auto_Message` (`rule_witnesses.adb`) n'était atteint par aucun test. Atteignable par `Root.Run` seulement via une extension utilisateur d'`Effect_Interface` dont l'échec n'a pas de message : testé sous une condition de présence (`Test_Silent_Effect_Failure_Names_Effect_Then_Condition`). Sous une condition de valeur, le rendu de E2 écrit « when X, the command line is not allowed » sans le message d'effet : c'est le rendu de E3. La branche sentinelle (« unconditional failure ») n'est atteignable que par une extension qui porte ce texte ; le `Fail` intégré a toujours un message (`Test_Silent_Unconditional_Failure_Reads_As_Not_Allowed`).
  - Gardes défensives supprimées (invariants commentés dans le code) : `Is_Failure` de `Evaluate_With_Witnesses` (structurellement vraie : `Single_Results` n'a que deux états, le succès étant retourné plus haut), les gardes `null` de `Generate_Auto_Message`, et la garde `Rule.Effect /= null` de `Involved_Of` (seul site d'appel : une règle sans effet ne peut pas échouer).
  - Gate de fin d'E2 après ces suppressions : `check-coverage` non scopé RC 0 ; les 146 lignes de code touchées par E2 dans `libs/cli/src` sont à `+` (aucune exemption de rendu E3 nécessaire).
  - Branches `Explain` et `Rule_Text` non couvertes par les tests de texte : tests directs dans `aclida_condition_explain_tests` (absence présente, `Or` et `Not` sur `Unknown`, négation, double négation, `Or`, groupe, chaque atome de `Implied` y compris un option sans nom long).

### E3. Rendu et intégration (1,5-2,5 j)

- **Fichiers** : `root_command.adb` (`Constraint_Diagnostic` : `When_Text`, bras `Role_Absent`, filtre des spans, note
  du `With_Message`, `Conds`/`Missing`/`Forbidden` depuis la liste fusionnée, séparation condition / effet) ;
  `libs/cli/po/aclida_cli.pot` (`tools/i18n_extract/scripts/regen_pot.sh`) ; `CHANGELOG.md` (`[Unreleased]`) ;
  `docs/adr/0030` (D.5) ; `docs/tech-specs/diagnostics.md`.
- **Tests** : tous les `Test_*` de E1 passent ; suites `aclida_constraint_diagnostics_tests`,
  `aclida_constraint_shapes_tests`, `aclida_constraint_introspection_tests`, `aclida_typed_relationships_tests`.
- **CHANGELOG** (`[Unreleased]`, sans `!` ni `BREAKING CHANGE`) :
  - `### Fixed` : absent option named in a negated rule ; involvement no longer dropped above 16 arguments ; `Or`
    operands evaluated once in a failed rule ; **(seulement si la sonde F5 est positive)** string constraints now report
    an unknown outcome when the argument's value failed conversion, as `llr_9_val.17` requires.
  - `### Changed` (entrée exacte) : `Condition_Interface.Explain` added (one pass: outcome and witnesses); `Role_Absent`
    added to `Involvement_Role`; `Involvement_List` is now a private type read through the new `Length` and `Element`
    (`Add` is unchanged); `Items`, `Count`, `MAX_INVOLVED` and `Involvement_Array` removed, a failed rule no longer
    drops involved arguments above a fixed capacity.

### Gates de fin de lot (fin d'E3)

En fin d'E2, les lignes « Suite standard » et « Backends » suivent la **gate de phase rouge** (même liste attendue de
tests de texte rouges, sur chaque backend) ; toutes les lignes ci-dessous sont vertes (RC 0) en fin d'E3.

| Gate | Commande | Attendu |
|---|---|---|
| Build dev / release | `gmake build` ; `ACLIDA_BUILD_MODE=release gmake build` | sans avertissement |
| Suite standard | `gmake test` | vert |
| **Backends (gate réelle)** | `libs/cli/tests/scripts/run-all-backends.sh uxstring wide_wide_string vss` | vert pour les trois backends ; le script copie `libs/cli/alire.toml` et `libs/cli/tests/alire.toml` vers `*.t3-backends.bak`, modifie `STRING_TYPE` in place, et **restaure les deux manifestes** à la sortie (trap ; `KEEP_PINS=1` les laisse modifiés, à ne pas utiliser). Contrôle après run : `git status --short libs/cli/alire.toml libs/cli/tests/alire.toml` vide et aucun `*.t3-backends.bak` restant |
| e2e standard | `tools/run_e2e.sh` | vert |
| **e2e final** | `tools/run_e2e.sh --all-backends` (gate finale du lot, sur les cinq backends) | vert ; `package_manager_app.md` relu |
| Catalogue | `tools/i18n_extract/scripts/regen_pot.sh --check` | vert après regen |
| Exigences | `gmake validate-reqs` ; `gmake trace-check` | vert |
| Couverture | `gmake all-coverage` ; `gmake check-coverage` (non restreint) | RC 0 ; lignes touchées en `+` |
| Preuve | `gmake prove-diff CRATE=cli` | **NEW 0** |
| Changelog | `CHANGELOG.md` `[Unreleased]` | `### Fixed` et `### Changed` |

Note : `tools/run_e2e.sh` accepte `--all-backends` (« same on the five anystrings backends », `tools/run_e2e.sh:15`).
La cible `run-all-backends` citée par l'orchestrateur n'existe pas dans le `Makefile` ; le script est le
`libs/cli/tests/scripts/run-all-backends.sh` ci-dessus.

---

## F. Décisions et points de forme

Aucune question humaine ouverte. Les points ci-dessous sont décidés dans ce study ou résolus par test en E1.

### F1. Forme de la primitive : **décidée par l'humain le 2026-11-27, option (b)**

- **Retenue (b)** : `Explain` en une passe, sans paramètre de polarité (§B.1 à B.3). Amende la décision du 2026-11-26
  (même intention : polarité adoptée ; mécanisme différent, voir §0).
- **Écartée (a)** : polarité avec réévaluation des fils. Raison : elle réévalue les prédicats utilisateurs
  (`Or(Always, Recording)` : compteur 1 au lieu de 0) ; les opérandes `And(False, …)` et `And(Unknown, False)` ne se
  distinguent pas sans réévaluation.
- **Écartée (c)** : polarité conservée avec trace d'évaluation par occurrence. Raison : correcte, mais plus lourde
  (5-8 j estimés, trace indexée, tests d'identité d'occurrence, mémoire à chaque évaluation). L'humain a choisi (b).
- **Avis Astra** (agent `e57908b3`, 2026-11-27) : recommandait (b) ; reconnaissait (c) correct et fidèle à la décision ;
  écartait (a).
- **Frameworks** (`existing/frameworks/`) : aucun ne calcule une issue ternaire ni ne rend les témoins d'une négation.
  Précédents proches : clap `required_unless_present` nomme l'argument requis, pas la cause
  (`clap/clap_builder/src/parser/validator.rs:302-303`) ; cobra décrit le groupe et les membres manquants
  (`cobra/flag_groups.go:161`).

### F2. Stockage et API de D-m : **décidé par l'humain le 2026-11-27** (§0, §B.6)

`Involvement_List` **privé** (vecteur formel non borné en partie privée), `Add` inchangé, accesseurs `Length` / `Element`,
retrait de `Items`, `Count`, `MAX_INVOLVED`. Pas de borne dérivée comme invariant (filtrage par racine et doublons
provisoires). Les révisions 2-3 (type public, `Items` vecteur) sont remplacées.

### F3. Plusieurs absences : **décidé** (repli sur `Rule_Text`, §B.5)

Repli sur `Rule_Text` quand plus d'une absence est en cause ; pas de conjonction synthétisée, pas de msgid nouveau.
Pratique des frameworks : cobra liste les membres manquants dans un seul message (`cobra/flag_groups.go:161` :
« if any flags in the group [%v] are set they must all be set; missing %v ») sans synthétiser de conjonction ;
clap liste les arguments en conflit (`clap/clap_builder/src/error/format.rs:162`). Les deux énumèrent ; aucun ne
reconstruit une phrase logique.

### F4. Forme de `Not(Present X)` et `Not(Not X)` : **décidé** (§B.5 b)

**Correction E3 (orchestrateur, 2026-11-27)** : `Not(Not(Present a))` est logiquement `Present a`. Il se rend donc
exactement comme `Present a` interdit `b` : `'--b' cannot be used with '--a'`, spans HEAD. L'attendu « when '--a' is
present » venait de la dérivation d'E1, non d'une décision humaine ni du § C : il est retiré. Aucune forme `when` n'est
ajoutée pour une présence niée ; le `Not_Condition` reste privé (aucune entrée publique nouvelle).

`Not(Present X)` → `'X' is absent` ; `Not(Not X)` → texte de `X`, structure et groupement conservés. Base : la table D-i de
`workflow/track2-p7e/d-i-polarity-design.md` fixe déjà `when '--config' is absent, …` pour `Not(Present(config))`. Aucun
framework étudié ne rend une condition niée : pas de précédent, la décision vient de la note acceptée.

### F5. Feuilles chaîne et conversion échouée : **conformité à `llr_9_val.17`, pas une question humaine**

`llr_9_val.17` (`llr_9_val.yaml:380-407`) exige déjà qu'une feuille dépendant d'une valeur, effectivement évaluée, qui
lit un argument présent dont la conversion a échoué donne `Unknown` (bloquant) ; une feuille de présence seule ne lit
jamais de valeur. Les cinq feuilles chaîne sont des feuilles de valeur (0 lecture de `Conversion_Failed` dans
`types-constrained-strings.adb`, §A.1). Il n'y a donc rien à décider : il reste à savoir si le cas est atteignable.

- **E1 : test de reachabilité** `Test_String_Conversion_Failure_Reachability` (§E1), par `Root.Run`, avec une règle sur
  chacune des cinq feuilles. Résultat consigné dans le message de commit E1.
- **Atteignable** : en E2 les cinq feuilles sont **alignées sur `llr_9_val.17`** (`Unknown`, sans témoin) ; c'est la mise
  en conformité d'un comportement qui contredit l'exigence existante, pas un amendement de LLR ; CHANGELOG `### Fixed`
  (§E3). Le test rouge `Test_String_Leaf_Conversion_Failed_Is_Unknown` passe au vert.
- **Non atteignable** : aucun changement de code ni de document ; la sonde reste comme test vert.
- `String_Equals` négatif conserve son test de présence (`:1577-1578`) ; le critère `Unknown` s'applique avant, quand la
  valeur est lue.
- Avis Astra : le critère de LLR 9.17 s'applique aux chaînes (confirmé).

**Résultat E1 (exécuté)** : `Test_String_Conversion_Failure_Reachability` est vert ; les cinq feuilles chaîne sont **non
atteignables** pour un échec de conversion (preuve de code et d'exécution, voir « classement final » de §E1). Aucun
changement de code en E2 pour F5 ; le cas `Test_String_Leaf_Conversion_Failed_Is_Unknown` n'est donc pas écrit.

### F6 et F7 : retirés

- F6 (msgid `note`) : **décidé** par Q5 (seul msgid nouveau : `'{0}' is absent` en contexte `note`).
- F7 (second avis) : **fait** : Astra consulté (§F1, §B.6). Terra a reçu le study en revue (r1 et r2).

---

## Estimation (option b retenue)

| Sous-lot | Estimation |
|---|---|
| E1 contrat et tests rouges | 0,5-1 j |
| E2 déclarations + tests directs d'`Explain`, évaluation, collecte, capacité, `Involvement_List` privé, évaluateur interne (+ alignement F5 si atteignable) | 1,5-3,25 j |
| E3 rendu et intégration | 1,5-2,5 j |
| **Total** | **3,5-6,75 j** (Terra : 3,5 j optimiste ; 6 j plausible) |

Le plan 1b donne 3,5-6 j : la borne haute dépasse de 0,75 j (tests directs d'`Explain`, déplacés en E2, ~0,25 j ; type
privé et migration des lecteurs de `Items`/`Count` ~0,25 j ; alignement F5 ~0,25 j si la sonde est positive). La borne
basse est inchangée.

### Risques

- **R1** : diagnostic sans span primaire (C.2). À vérifier en E3.
- **R2** : `Evaluate_With_Blocking` garde son profil ; son seul appelant (`root_command.adb:8512`) passe à
  `Rule_Witnesses`. Recenser les appelants restants en E2 (grep).
- **R3** : texte de règle négative existant non identifié par la grep (écart #16). La suite complète en E3 le révèle ;
  corriger les attendus seulement si le nouveau texte suit la table de C.1.
- **R4** : coût de `Explain` à chaque évaluation de règle (témoins calculés aussi pour les règles qui passent).
  Négligeable, à mesurer si la suite de performance le montre.
- **R5** : une surcharge utilisateur de `Collect_Involved` peut être appelée sur une règle réussie (§B.8). Recensé à HEAD
  (grep `libs/cli/tests`, `libs/cli/examples`, `docs/`) : **aucune surcharge utilisateur** ; seuls les textes de
  documentation citent la primitive (ADR-0030, tech-spec, backlog). Risque accepté (§B.8), à retraiter seulement si une
  surcharge apparaît avant E2.
- **R6** : le paquet de tests directs dépend des déclarations publiques (`Explain`, `Length`, `Element`, `Role_Absent`) :
  il est donc créé et branché dans le même changement que ces déclarations, au début d'E2 (§E2), jamais commité non
  compilé en E1. Risque résiduel : ce premier changement d'E2 est large (déclarations + migration des lecteurs de
  `root_command.adb` + tests) ; il est la première gate d'E2 et doit satisfaire la **gate de phase rouge** (liste attendue : `Test_Explain_Library_*` et les rouges d'E1 encore non traités) avant tout autre changement d'E2.

---

- **R7 (écart, décidé par l'orchestrateur, 2026-11-27)** : `workflow/track2-p7e/d-i-polarity-design.md` contient deux
  affirmations qui se contredisent pour `Or(age < 18, vip)` avec `--vip --nightclub` : sa table de témoins (ligne 28,
  `Or` : sous-fils vrais) donnerait un témoin `Role_Present vip` ; sa table de rendu (ligne 76) dit « unchanged », et
  HEAD n'affiche aucun span sur `--vip` (cas 5). **Retenu** : rendu HEAD (vert), donc les témoins `Role_Present` des fils
  vrais d'un `Or` ne sont pas rendus en span (§B.2). Le cas `Not (Not (Present a))` (cas 8) n'est pas un `Or` et garde son
  span secondaire.

## Résumé pour l'orchestrateur

- **Décision humaine intégrée** : F1 = (b) `Explain` en une passe, sans paramètre de polarité (2026-11-27). Option (c) écartée
  par l'humain ; option (a) écartée pour sa correction.
- **D-m API (décision humaine 2026-11-27)** : `Involvement_List` privé ; `Add` inchangé (déduplication conservée) ; accesseurs
  publics `Length` et `Element` (`Pre Index in 1 .. Length (List)`) ; retrait de `Items`, `Count`, `MAX_INVOLVED`,
  `Involvement_Array` ; ajout de `Role_Absent`. Lecteurs migrés : `root_command.adb:4516-4517, 4557-4573, 4817-4819` ; plafond
  des tableaux de rendu (`:4507-4509`) supprimé. Unités `N/A`, aucune unité `On` nouvelle, ni clamp ni `Assume`.
- **Surface publique** : `Explain`, `Role_Absent`, `Length`, `Element` (+ type privé). `Evaluate_With_Witnesses` n'est pas
  publique : elle est dans l'enfant privé `Aclida.CLI.Rule_Witnesses` (`aclida-cli-rule_witnesses.ads/.adb`), visible de
  `root_command` (précédent : `aclida-cli-recording.ads:43`, `root_command.adb:53`). `Evaluate_With_Blocking` garde son profil.
- **F5** : pas une question. `llr_9_val.17` exige déjà `Unknown` ; sonde de reachabilité en E1, alignement des cinq feuilles
  chaîne en E2 si atteignable (`### Fixed`), sinon rien.
- **Tests directs du contrat `Explain`** : créés et branchés au **début d'E2**, dans le même changement que les
  déclarations publiques (ils ne peuvent pas compiler en E1) ; extension `Evaluate` seul / `Evaluate_Outcome` seul
  (hiérarchie `Base_Counting` / `Counting_Outcome`), `True` / `False` / `Unknown`, une seule évaluation dispatchée, témoins de
  `Collect_Involved` seulement sur `True`. E1 ne contient que des tests qui compilent (rouges attendus).
- **Questions humaines ouvertes** : aucune.
- **Estimation** : 3,5-6,75 j (plan : 3,5-6 j ; dépassement de la borne haute expliqué §Estimation).
- Aucune exigence ni aucun code modifié. Seul ce fichier est écrit.
