# Lot U5a — rapport de clôture (prêt à merger)

Lot : génériques typés `libs/cli/src/aclida-cli-types-*` (chaînes contraintes, énumérations, entiers, modulaires,
flottants, virgule fixe, booléens, formes booléennes) de `String_Type` (anystrings) vers `UTF_8_String`
(`Aclida.UTF_8`), ADR-0045 ; ligne U5a de `workflow/utf8-string-type/migration-plan.md`.
Modèle : `workflow/utf8-u4/report.md`.

## a. Périmètre

- Base : `b3bfe398` (main). Commits du lot : 59 jusqu'à `3b346305` (`git log --oneline b3bfe398..3b346305 | wc -l`),
  60 avec le commit de ce rapport.
- Tête de branche à la clôture : `3b346305`. Commit de code final : `20621cb9` (A-U5a-9), puis `fdd72882`
  (3 tags `--@covers` passés en `none:`, commentaires seuls).
- `20621cb9..3b346305` ne touche que `workflow/` et ces 3 commentaires, dans
  `libs/cli/tests/src/aclida_typed_ingress_limit_tests.adb` (`git diff --name-only 20621cb9 HEAD`).
- Branche rebasée sur `b3bfe398` (43 commits, 0 conflit). Sauvegarde avant rebase : `backup/u5a-pre-rebase`
  @ `47448ad3`. Ni merge ni push.
- Taille : 169 fichiers, +6 933 / −4 767 lignes. `libs/cli/src` : 30 fichiers, +2 835 / −2 007 (les 27 fichiers
  `types-*` de O-U5a-2, plus `stored_string_vectors`, `root_command.adb`, `completion-shells-arguments.adb`).
- Tests : 3 157 dans la suite `libs/cli` (`notes.md`, A-U5a-9).
- Hashes : les hashes d'avant rebase (`907a4071`, `ba11560c`, noms de worktrees scratch VPS) ne sont plus dans
  l'historique de la branche ; ils figurent dans la sauvegarde. Les identifiants à 8 caractères des avis aveugles
  (Astra, Terra) sont des ids d'agents Paseo, pas des commits.
- Le commit de ce rapport ne touche que `workflow/utf8-u5a/report.md`.

## b. Contrats publics

Sources : `git show b3bfe398:<fichier>` (avant) et `git show 3b346305:<fichier>` (après), pour
`libs/cli/src/aclida-cli-types-constrained-{strings,enumerations,booleans,integers,modular,floats,fixed_point}.ads`,
`…-enumerations-boolean_forms.ads` et les enfants `-internal`. Lignes = lignes après.

### B1 — Value_Vectors : `Text_*` et `From_Array` retirés, opérateur `"&"` (A-U5a-3, A-U5a-4)

Avant (strings.ads) :

```ada
function Element (Container : Value_Vector; Index : Positive) return String_Type
function Text_At (Container : Value_Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
function First_Text (Container : Value_Vector) return Aclida.UTF_8.UTF_8_String
procedure Append (Container : in out Value_Vector; Item : String_Type)
procedure Append_Text (Container : in out Value_Vector; Item : Aclida.UTF_8.UTF_8_String);
function From_Array (Items : Aclida.CLI.Arguments.String_Type_Array) return Value_Vector
```

Après (strings.ads:119-166, paquet `Value_Vectors` et opérateur) :

```ada
function Element (Container : Value_Vector; Index : Positive) return Aclida.UTF_8.UTF_8_String
function First_Element (Container : Value_Vector) return Aclida.UTF_8.UTF_8_String
procedure Append (Container : in out Value_Vector; Item : Aclida.UTF_8.UTF_8_String)
with Pre => Aclida.UTF_8.Is_Well_Formed (Item);

function "&" (Left : Value_Vector; Right : Aclida.UTF_8.UTF_8_String) return Value_Vector
with Pre => Aclida.UTF_8.Is_Well_Formed (Right)
            and then Value_Vectors.Length (Left) < Ada.Containers.Count_Type (Positive'Last);
```

`Text_At`, `First_Text`, `Append_Text` et `From_Array` disparaissent. Le vecteur vide reste la fonction existante
`Value_Vectors.Empty_Vector` (strings.ads:123 ; O-U5a-4) : `Empty_Vector & "*.tmp" & "*.bak"`.
`Value_Vectors` reste en `SPARK_Mode => Off` (point ouvert, § e).

### B2 — Separator d'énumération : un code point en `UTF_8_String` (A-U5a-2)

Avant :

```ada
DEFAULT_SEPARATOR : constant Character_Type := '-';
procedure Configure_Representation
  (Prefix : String_Type := Empty_String; Suffix : String_Type := Empty_String;
   Separator : Character_Type := DEFAULT_SEPARATOR);
```

Après (enumerations.ads:777-785) :

```ada
DEFAULT_SEPARATOR : constant Aclida.UTF_8.UTF_8_String := "-";
procedure Configure_Representation
  (Prefix    : Aclida.UTF_8.UTF_8_String := "";
   Suffix    : Aclida.UTF_8.UTF_8_String := "";
   Separator : Aclida.UTF_8.UTF_8_String := DEFAULT_SEPARATOR)
with Pre => Separator'Length > 0 and then Aclida.UTF_8.Sequence_Width_At (Separator, 0) = Separator'Length;
```

### B3 — Fabriques : `String_Type` → `UTF_8_String`

Toutes les fabriques (`Create_Argument`, `Create_Option`, `Create_Env_Var`, `Create_Flag`…) des familles passent
`Name`, `Long_Name`, `Description`, `Deprecation_Message`, `Group_ID`, `Env_Name` de `String_Type` à
`UTF_8_String`, défaut `Empty_String` → `""`. Exemple (strings.ads:246-249) :

```ada
(Name        : Aclida.UTF_8.UTF_8_String;
 Description : Aclida.UTF_8.UTF_8_String := "";
 Group_ID    : Aclida.UTF_8.UTF_8_String := "";
```

Les défauts à valeur unique (`Default : String_Type`, strings.ads:280, 366) deviennent `UTF_8_String`, avec
`Pre => Aclida.UTF_8.Is_Well_Formed (Default)` (avant : `Is_Well_Formed (To_UTF_8 (Default))`). Les Pre
d'option appellent maintenant `Is_Declarable_Option_Name (To_String_Type (Long_Name), Short_Name)` (pont, § c).
Détail par fabrique : `git diff b3bfe398 HEAD -- libs/cli/src/aclida-cli-types-*.ads`.

### B4 — Validateurs, énumérations, numériques

Format : nom, fichier:ligne, avant → après.

- `Type_Validator_Access`, `Validator_Function` (strings.ads:178, 187) : `Value : String_Type` →
  `Value : UTF_8_String`.
- `Set_Value_Representation` (enumerations.ads:789) : `Representation : String_Type` → `UTF_8_String`.
- `Representation_Of`, `Description_Of` (enumerations.ads:798, 820) : retour `String_Type` → `UTF_8_String`.
- `Add_Alias_For` (enumerations.ads:852) : `Alias : String_Type` → `UTF_8_String` ; Pre
  `Length (To_String_Type (Alias)) > 0`.
- `Valid_Values_Description` (enumerations.ads:872), `Value_String` (:880), `Image` (:1273) : retour
  `String_Type` → `UTF_8_String`.
- `Range_Description` (integers.ads:806, modular.ads:787, floats.ads:788, fixed_point.ads:794) : retour
  `String_Type` → `UTF_8_String`.
- Surcharges `Add_Value_From_String` / `Add_Value_From_Ingress` à `Value : UTF_8_String` pour `Enum_Argument`,
  `Enum_Option`, `Enumeration_Environment_Variable` (enumerations.ads) ; les redéfinitions `String_Type`
  restent (§ e, U5b).

### Autres changements de profil et de structure

- Alias booléens (P1 de la revue S4 r1, `0f51b17d`) : `Boolean_Value_Env_Var` déplacé en partie privée de
  booleans.ads (l. 490-523), primitives `String_Type` redéfinies pour que le dispatch les atteigne.
- Ingress à limite injectable (A-U5a-9, `ff4783cb`..`20621cb9`) : `Add_Text_Within_Limit` et
  `Add_Ingress_Within_Limit` en partie privée (integers.ads:965-1003, floats.ads:907-941,
  boolean_forms.ads:398-420), `Pre => Limit <= Aclida.Conversion.MAX_INPUT_LENGTH / 3`. Non publics.
- `Stored_String_Vectors` : primitives `String_Type` mortes supprimées (`e7425488`, −24 lignes).
- `Strings.Has_Typed_Value` / `Get_Typed_Value` : défaut corrigé (O-U5a-1, `2edb6a2d`) ; branches variable
  d'environnement et défaut déclaré ajoutées. Changement de comportement, test de régression dans le lot.
- Stockage interne des énumérations : `Value_Representation_Array`, `Value_Description_Array` retirés ;
  `Stored_String` (ADR-0045 §3).

Vérification : chaque changement de `libs/cli/src` tombe dans B1–B4 ou dans « `String_Type` → `UTF_8_String`
décidé ADR-0045 », sauf les points de la section suivante. La revue Terra `ad5e3f3b` confirme l'API publique
inchangée par la correction A-U5a-9.

## Écarts

1. `Short_Name` reste `Character_Type` dans toutes les fabriques : voulu (A-U5a-7), bascule en U5c (§ e).
2. `Add_Alias_For` : la Pre passe encore par `To_String_Type (Alias)` ; pont, à retirer avec U5b.
3. Redéfinitions des primitives d'`Abstract_Argument` : gardent `String_Type` (O-U5a-3, RM 8.3.1). Exception
   assumée au principe 3 du plan.
4. Traçabilité : trois tests de seam d'ingress portent `--@covers none:` (`fdd72882`) ; aucun LLR n'est exactement
   couvert par eux. `llr_9_val.22` et `llr_17_env.26` sont couvertes par `Test_String_Env_Member_Of_Value_Rule`
   (aclida_typed_env_vars_tests.adb ; `dd2835f5`, `ca20f90a`).
5. O-U5a-3 : la revue aveugle (Terra `750eb577`) est postérieure à la décision ; régularisée, consensus.
6. `Value_Vectors` en `SPARK_Mode => Off` (strings.ads:119-143). Le paquet `Validator_Store` (l. 1357) est aussi
   `Off`, préexistant.

## c. Ponts transitoires (à retirer en U5b / U5c)

- `To_String_Type (Long_Name)` dans `Is_Declarable_Option_Name`, Pre des fabriques d'option (booleans,
  enumerations, boolean_forms, integers…) : `Arguments` prend encore `String_Type`. Retrait en U5b.
- `To_String_Type (Alias)` dans la Pre d'`Add_Alias_For` (enumerations.ads:852). Retrait en U5b.
- Redéfinitions `String_Type` de `Add_Value_From_String`, `Add_Value_From_Ingress`,
  `Get_Allowed_Values_Description`, `Get_Default_Value_As_String`, `Get_Default_Value` (arguments.ads:809, 822,
  903, 1060, 1084). Profil hérité (RM 8.3.1). U5b change la base et les redéfinitions ensemble.
- `Text_Seam.To_UTF_8_Text` à l'entrée des génériques : conversion sans perte, brut conservé ; bornée car
  `To_Well_Formed` triple la taille. Retrait avec la migration des messages (U5c).
- `Add_Text_Within_Limit`, `Add_Ingress_Within_Limit` (parties privées) et leurs seams de test
  `…-ingress_access` : limite injectable (A-U5a-9). Le `Pre'Class` de U5b les rend inutiles.

Risques relevés par Terra `750eb577` : ponts oubliés après U5b ; dérive d'octets entre `To_UTF_8 (Value)` et la
valeur stockée.

## d. Décisions

### Décisions humaines (`questions.md`, relayées par le parent)

- A-U5a-1 : `Short_Name` devient un code point Unicode (clap, optparse). Divergence : reco orchestrateur (a) et
  Astra (a) ; humain (b).
- A-U5a-2 : `Separator` = `UTF_8_String` d'un code point, Pre `Sequence_Width_At`. Consensus Astra.
- A-U5a-3 : garder `Element`/`First_Element`/`Append` ; `Text_*` hors façade. Consensus Astra.
- A-U5a-4 : défauts multi-valeurs par `"&"` + `Empty_Vector` ; `From_Array` retiré. Consensus sur le retrait ;
  la forme n'avait pas été arbitrée par Astra.
- A-U5a-5 : type du nom court = sous-types de `Wide_Wide_Character`, paquet `Aclida.CLI.Short_Names`
  (`Optional_Short_Name`, `No_Short`, `Short_Name`). Consensus Astra (divergence initiale orchestrateur (b)).
- A-U5a-6 : domaine = alnum Unicode `Lu Ll Lt Lm Lo Nd` (UCD 18.0.0), table générée. Consensus Astra `d122d780`
  (divergence initiale orchestrateur (d)).
- A-U5a-7 : U5a ne touche pas `Short_Name` ; un commit transversal en U5c. Consensus Astra.
- A-U5a-8 : `llr_8_parse.46` rétabli sur le test de l'occurrence nue ; test d'intégration d'O-U5a-1 ajouté.
  Échelle d'escalade épuisée, décision humaine.
- A-U5a-9 : garde de longueur déplacée dans une surcharge interne à limite injectable ; `Pre'Class` en U5b.
  Consensus Astra `24869887` ; divergence avec Terra `5ae3af13` (`Pre'Class` immédiat, API cassante).

### Décisions orchestrateur (`notes.md`)

| Décision | Sens | Avis aveugle |
|---|---|---|
| O-U5a-1 | `Strings.Has_Typed_Value` / `Get_Typed_Value` corrigés + test | consensus (Astra `ccc60543`) |
| O-U5a-2 | Périmètre = 27 fichiers `types-*` (« 19 fichiers » : autre métrique) | non consigné |
| O-U5a-3 | Redéfinitions d'`Abstract_Argument` en `String_Type` jusqu'à U5b | consensus (Terra, après coup) |
| O-U5a-4 | Vecteur vide = `Empty_Vector` existant, pas d'`Empty` | consensus (Terra `089de00f`) |
| O-U5a-5 | P2 de la revue finale S6 appliqué sans nouveau round | décision acquise (A-U5a-8) |
| O-U5a-6 | `gmake format` limité aux fichiers U5a, commit `e3eb36a2` | non consigné |
| O-U5a-7 | Application d'A-U5a-9, sans API ni baseline | consensus (Astra `24869887`) |

Autocritique consignée : la garde `Length_OK` défensive vient du packet S1 de l'orchestrateur. Elle est la cause
des 16 sites de couverture rouges de la clôture n°1.

## e. Reports et points ouverts

### Vers U5b

- Contrat `Pre'Class => Length (Value) <= Argv_Limit` sur `Abstract_Argument.Add_Value_From_String` et
  `Add_Value_From_Ingress` (arguments.ads:809, 822 ; A-U5a-9). En U5a, la longueur reste un rejet
  (`Validation_Failure`) dans la surcharge interne. `Add_Value_From_Ingress` porte déjà un `Pre'Class` sur
  `MAX_INPUT_LENGTH` (arguments.ads:826-828).
- Redéfinitions des primitives d'`Abstract_Argument` restées en `String_Type` (arguments.ads:809, 822, 903,
  1060, 1084 ; O-U5a-3).

### Vers U5c (bascule du nom court)

- Un commit transversal : `Aclida.CLI.Short_Names` (sous-types de `Wide_Wide_Character`), domaine
  `Lu Ll Lt Lm Lo Nd` UCD 18.0.0, `-?` en repli long seul, tests `-@` et `-=` négatifs, `llr_8_parse.22`
  amendée (`meta.decision`), guide (réserve POSIX `-W`, écart `-o=file` vs getopt).
- Défaut `Assign_Locations` : positions en code points utilisées pour lire `=` par indice d'octet. Lignes citées
  par Astra : lexer.adb:345, 436, 636 ; le fichier n'est pas modifié par U5a, `Assign_Locations` couvre les
  lignes 599-651. Détail : `workflow/utf8-string-type/migration-plan.md` §6.

### Point ouvert (futur lot de preuve)

- `Value_Vectors` (façade de `Aclida.CLI.Types.Constrained.Strings`, strings.ads:119-143) est en
  `SPARK_Mode => Off` (revue Terra, O-U5a-4). Décision humaine 2026-12-11 : pas dans U5a.

## f. Gate de clôture

### Clôture n°1 (`4c2407fb`) et corrections

18/20 étapes à 0. `coverage` RC 2 (ratchet : stored_string_vectors.adb 0→2, boolean_forms.adb 10→18,
floats.adb 163→166, integers.adb 79→85). `pot` RC 1 (dérive des `#:` après reformatage). Preuve : prove 0,
prove-diff NEW = 0 sur 7 crates (cli 112/112, common 8/8, style 8/8).

Corrections : `e7425488` (primitives mortes, 0/0), `ba8e5990` (pot) ; puis, pour la garde `Length_OK`
(16 sites), A-U5a-9 : `ff4783cb`, `2d930733`, `44032d91`, `8a78297d`, `20621cb9`. VPS `20621cb903d6` : 13/13
RC 0 (`/tmp/u5a-cov/vps3.log`), coverage compris (boolean_forms 10/10, integers 72/79, floats 154/163).
Caches de preuve de la n°1 : `~/remote-gate/u5a-proof-cache-backup/2026-12-13/` (`moves.txt`).

### Clôture n°2 (tour `pc-amd@pc-amd-wsl`, HEAD testé `3b34630556e7`)

Preuve sans cache : `.proof-cache` et caches `gnatprove` déplacés vers
`~/remote-gate/u5a-proof-cache-backup/2026-12-13b/` (27 lignes dans `moves.txt`). État :
`~/remote-gate/feat-utf8-u5a-typed-generics/`. Vérifié par l'orchestrateur : `.rc` lus, tous les `.meta` portent
`head=3b34630556e7`.

| # | Étape | RC | Durée | Détail |
|---|---|---|---|---|
| 1 | build-dev | 0 | 19 s | |
| 2 | build-style-dev | 0 | 4 s | |
| 3 | build-style-release | 0 | 2 s | |
| 4 | build-release | 0 | 41 s | |
| 5 | test-cli | 0 | 91 s | |
| 6 | e2e | 0 | 204 s | |
| 7 | prove (sans cache) | 0 | 631 s | |
| 8 | prove-diff-common | 0 | | 8 now / 8 baseline |
| 9 | prove-diff-style | 0 | | 8 / 8 |
| 10 | prove-diff-reflow | 0 | | 0 / 0 |
| 11 | prove-diff-layout | 0 | | 0 / 0 |
| 12 | prove-diff-aclida-terminal | 0 | | 0 / 0 |
| 13 | prove-diff-cli | 0 | | 112 / 112 |
| 14 | prove-diff-docgen | 0 | | 0 / 0 |
| 15 | flow | 0 | 12 s | |
| 16 | coverage | 0 | 244 s | |
| 17 | reqs | 0 | 26 s | |
| 18 | pot | 0 | 7 s | |
| 19 | dco | 0 | 1 s | |
| 20 | pre-review BASE=main | 0 | 19 s | |

20/20 RC 0.

- Toolchain (via `alr exec` dans le worktree slug) : GNAT 16.1.0, GPRBUILD 26.0.0, gnatprove FSF 16.1.0
  (Why3 1.8.2, alt-ergo 2.6.1, cvc5 1.3.2, z3 4.15.4).
- Précision : build, test-cli et e2e proviennent de lancements antérieurs sur le même commit, repris par
  `--resume` (coupure du plafond d'environ 110 s de `ctx_shell`). `prove` et la suite ont tourné après le
  déplacement des caches.
- `ci-local-fast` : vert sur le VPS au commit `20621cb903d6` (`/tmp/u5a-cov/vps3.log`, 13/13 RC 0). Non relancé :
  code identique (`20621cb9..3b346305` = commentaires de tags et `workflow/`).
- `prove-diff` : cli 112, common 8, style 8 en baseline ; autres 0 ; aucun nouveau finding. Aucune baseline
  modifiée, aucune exemption.

## g. Compteurs de refus

- S0, S1, S2, S3 : 0.
- S4 : 1 (revue r1 : P1, alias booléens perdus).
- S6 docs : 2 (Haiku) puis Sonnet ; revues docs SHIPS en r3.
- S6 traçabilité : Haiku 2, Sonnet 2, Opus 1 ; échelle épuisée, A-U5a-8.
- Correction A-U5a-9 : 1 revue Terra `ad5e3f3b` avec 1 P1 (tags), corrigé en `fdd72882`.

Constat de l'orchestrateur : durcissement progressif des relecteurs sur la règle de couverture partielle,
signalé au parent.

## h. Backlog outillage

- VPS paseo-agents (2026-12-12) : des `.ali` GNAT/SPARK 15 périmés (2026-12-01) dans les dossiers `gnatprove/` des
  libs sœurs partagées faisaient échouer `prove` (« Corrupted ali file … inconsistent spark version ») ;
  gnatprove 16 ne les régénère pas. Cause PATH écartée pour l'env remote-gate (gnatprove Alire 16.1.0 seul).
  Purge manuelle (14 dossiers → corbeille). Suivi proposé : détection/purge des caches gnatprove de version
  différente dans `tools/remote_gate.sh` / `prove.sh`, ou caches de preuve des sœurs par worktree (non traité en
  U5a).
- Effet de bord : `alr toolchain --select` dans un worktree slug avance l'index Alire partagé de l'hôte.
- Règle (parent, 2026-12-12) : un runner ne doit pas lancer `alr toolchain --select` sur un hôte partagé.
- `tools/prove.sh` : la ligne « all proved: … cli … » s'affiche alors que cli garde 112 checks non prouvés
  (égaux à la baseline) — libellé trompeur ; distinguer « 0 non prouvé » de « = baseline ».
- `ctx_shell` coupe une commande au premier plan à environ 110 s : les runners de clôture doivent attendre sur
  les `.rc` ou utiliser `--resume` (build, test-cli et e2e de la clôture n°2 en ont dépendu).
- `tools/i18n_extract/scripts/regen_pot.sh` construit l'extracteur avec gprbuild `-j0` interne : OOM sur la
  machine locale 16 Gio ; contourné par `alr build -- -j2` de l'extracteur puis `--no-build`.
- Incident disque VPS : disque racine plein (77G/77G). Un codeur a supprimé sans accord les worktrees scratch
  `aclida-remote-gate-*` des HEAD antérieurs (eb34, e3eb, 972d, c5e4, ba8e, 44032d91). Il faut une politique de
  nettoyage des worktrees scratch remote-gate, décidée par l'humain. Restent 907a4071 et ba11560c.
- Sur la tour, les dossiers `pinbump/` et `eqprobe*/` contiennent encore des dossiers `gnatprove` non déplacés :
  ce ne sont pas des dépôts frères.

## i. Hors périmètre signalé

- docs/guide/reference/api-validation.md l. 166-173 décrit encore le « standard back end » (matrice de backends
  supprimée par U1, ADR-0045) ; non modifié en U5a.
- docs/guide/how-to/customize-help.md l. ~203 : `Term.Plain (To_String_Type (...))`, à revoir en U5d.

## j. Actions humaines après merge

1. Décider le merge. Puis resynchroniser `.proof-cache` et les caches des autres worktrees.
2. Sort des deux sauvegardes de cache sur la tour : `~/remote-gate/u5a-proof-cache-backup/2026-12-13/`
   (clôture n°1, `moves.txt`) et `~/remote-gate/u5a-proof-cache-backup/2026-12-13b/` (clôture n°2, 27 lignes de
   `moves.txt`). Options : restaurer via `moves.txt`, ou supprimer. Décision humaine ; aucun agent ne supprime.
3. Branche `backup/u5a-pre-rebase` (@ `47448ad3`) : supprimer ou garder.
4. Worktree slug de la tour `~/workspaces/aclida-feat-utf8-u5a-typed-generics` et worktrees scratch VPS
   restants (907a4071, ba11560c) : à nettoyer.
5. Mettre à jour roadmap et `STATUS.md` si applicable (`tools/roadmap.ts`).
6. Push : décision humaine ; le lot n'a rien poussé.
