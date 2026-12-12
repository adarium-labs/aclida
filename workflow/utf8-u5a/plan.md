# utf8-u5a — plan

Lot U5a : génériques typés `libs/cli/src/aclida-cli-types-*` de String_Type (anystrings) vers UTF_8_String /
Aclida.UTF_8 (ADR-0045 ; migration-plan.md l. 46). Périmètre réel : 27 fichiers (14 .ads, 13 .adb, dont 4 `-internal`
et `numeric_conversions`), ~1 730 lignes String_Type (le plan annonçait 19 fichiers / 1 303 sites, autre métrique).
Rayon : 11 unités src hors types-* (instanciations completion-shells-arguments.ads:57, commands-root_command.adb:98),
83 fichiers tests, 32 fichiers d'exemples, libs/docgen (command.ads:44-70), docs/guide (~148 lignes).

## Delta d'API publique

### Décidé (ADR-0045 / plan) : codé sans question
| Élément | Cible | Source |
|---|---|---|
| Paramètres et résultats texte (Image, Value_String, Representation_Of, Description_Of, Valid_Values_Description, Configure_Representation Prefix/Suffix, Add_Alias_For, Starts_With/Ends_With/Contains/Only_Characters/Without_Characters, When_*, Add_Value_From_Ingress Value) | `UTF_8_String`, `Result'First = 1` | ADR §2, §4 |
| Profil des formels/accès validateurs (Type_Validator_Access, Validator_Function) | paramètre `UTF_8_String` | ADR §2 (paramètres) |
| Bornes Length_* / Min / Max des contraintes | code points (déjà le cas : Code_Point_Length) | ADR §1 l. 72-74 |
| Brut (Get_Raw_Value, Raw de Add_Value_From_Ingress) | `String` d'octets | ADR §4, A9 |
| Stockage interne | privé (Stored_String_Vectors / UTF_8_Storage), jamais public | ADR §3 |
| Pliage de casse (alias, représentations, When_Value_*) | sémantique inchangée (Simple_To_Lower, copie common U2) | pas de changement de comportement |
| Normalisation | aucune (inchangé) | ADR muet → comportement actuel |
| Messages d'erreur / Text_Seam | inchangés, adaptateur conservé ; migration en U5c | migration-plan U5c |

### Décidé par l'humain (2026-12-11, questions.md A-U5a-1..4)
| Élément | Cible |
|---|---|
| Short_Name | un code point Unicode (A-U5a-1, divergence avec la reco (a) ; détails ci-dessous, en revue) |
| Separator / DEFAULT_SEPARATOR | `UTF_8_String` d'exactement un code point, Pre `Separator'Length > 0 and then Sequence_Width_At (Separator, 0) = Separator'Length` ; `DEFAULT_SEPARATOR := "-"` (A-U5a-2) |
| Value_Vectors | garder Element/First_Element/Append (UTF_8_String) ; Text_At/First_Text/Append_Text hors façade publique (A-U5a-3) |
| Défauts multi-valeurs | `Empty` + `function "&" (Left : Value_Vector; Right : UTF_8_String) return Value_Vector` ; From_Array retiré (A-U5a-4) |
| Ponts | Text_Seam.Message_Text (borné MAX_INPUT_LENGTH) interdit pour toute donnée utilisateur ; conversion sans perte + test de seuil (consigne humaine) |

### Short_Name = code point : position initiale orchestrateur (écrite avant la revue aveugle Astra 25461b99 ; divergence ; ralliement à Astra → Q-U5a-5/6/7, questions.md ; non codée)
(1) Type et domaine — position propre, avant comparaison :
- Unité de base : `UTF_8_String` d'exactement un code point (même contrat que Separator), plutôt que
  Wide_Wide_Character : un littéral `'é'` dans un `Character`/`Wide_Wide_Character` dépend de l'encodage source
  (-gnatW8), alors qu'un littéral chaîne `"é"` porte ses octets UTF-8 sans switch (convention ADR-0045).
- Nom public : sous-type `Short_Option_Name` (paquet à choisir : Aclida.CLI.Arguments, propriétaire du nom) ;
  « pas de nom court » = chaîne vide `""` (constante `No_Short_Name`), au lieu de NUL.
- Domaine (prédicat dynamique, prouvable) : vide, ou exactement un scalaire bien formé, hors C0/DEL/C1, hors
  espace et espaces Unicode, hors `-` `:` `;` (et `=` ? à vérifier contre le lexer), de largeur d'affichage ≥ 1
  (exclut marques combinantes, format/ZWJ) si une donnée de largeur est disponible côté cli.
(2) Transition U5a → U5c :
- Arguments (U5b) stocke encore Character_Type et le lexer (U5c) n'accepte que l'ASCII : un nom non ASCII déclaré
  en U5a serait tronqué ou silencieusement non reconnu.
- Position : type final dès U5a, domaine temporairement restreint à l'ASCII reconnu par le lexer (prédicat
  transitoire documenté), élargi en U5c quand lexer + recherche de valeur attachée acceptent le non-ASCII.
  Alternative : avancer U5b-arguments + lexer dans U5a (empiète sur 2 lots, lexer = première unité Gold).

### Défaut dans le périmètre
- O-U5a-1 (proposé, revue aveugle en cours) : `Strings.Has_Typed_Value` (strings.adb:1420-1429) n'a ni branche
  variable d'environnement ni branche défaut déclaré, contrairement aux 5 autres familles (ex. integers.adb:697-729).
  Correctif + test de régression dans S3.

## Sous-lots (une passe spec+corps par unité, feuilles d'abord ; principe 3)
| Sous-lot | Unités | Gate | Statut |
|---|---|---|---|
| S0 | preuve common puis style (obj/ absent) | prove-diff common, style | oracle-passed (NEW = 0) |
| S1 | numeric_conversions, integers(+internal), modular(+internal) | build, test-cli, prove-unit | ebdc045b, gate vert, SHIPS r1 (oracle-passed) |
| S2 | floats(+internal), fixed_point(+internal) | idem | 23b2d7ab..ffd2adb8, SHIPS r1, test-cli VPS RC 0 sur ffd2adb8 (oracle-passed) |
| S3 | strings : 1939aaa8 (O-U5a-1), 6ea54a15 (S3a), e515eff2..907a4071 (S3b) | gate VPS vert, SHIPS ×3 ; preuve en attente | oracle-passed (hors preuve) |
| S4 | enumerations, boolean_forms, booleans (+ Separator A-U5a-2) : f31f384d..ba11560c | gate VPS vert, SHIPS r2 (1 refus r1) | oracle-passed (hors preuve) |
| S5 | Short_Name : reporté à U5c (A-U5a-7) ; Separator/accesseurs/From_Array faits en S3a/S4 | — | retiré du lot |
| S6 | docs (guide, tech-specs, CHANGELOG), .pot, traçabilité : 36308ae0..043064c6 | reqs/pot VPS, validate-reqs, trace-check | oracle-passed |
| Clôture | rebase sur b3bfe398 fait (e3eb36a2), VPS rapides + ci-local-fast verts ; tour closing en attente de créneau | tous .rc = 0 | in-progress |

## Suivi
| Tâche | Statut |
|---|---|
| exploration (lecture seule) | oracle-passed |
| plan sous-lots + delta API | in-progress |
| survey frameworks + avis Astra | oracle-passed |
| questions API au parent | in-progress (Q-U5a-1..3) |
