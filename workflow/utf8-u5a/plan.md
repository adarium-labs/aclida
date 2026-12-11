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

### Non décidé → questions au parent
- Q-U5a-1 : type des paramètres « un caractère » (Short_Name, Separator, DEFAULT_SEPARATOR ; Character_Type disparaît).
- Q-U5a-2 : doublon d'accesseurs Value_Vector (Element/First_Element vs Text_At/First_Text, tous deux UTF_8_String).
Les sites concernés restent intacts jusqu'à la réponse.

### Défaut dans le périmètre
- O-U5a-1 (proposé, revue aveugle en cours) : `Strings.Has_Typed_Value` (strings.adb:1420-1429) n'a ni branche
  variable d'environnement ni branche défaut déclaré, contrairement aux 5 autres familles (ex. integers.adb:697-729).
  Correctif + test de régression dans S3.

## Sous-lots (une passe spec+corps par unité, feuilles d'abord ; principe 3)
| Sous-lot | Unités | Gate | Statut |
|---|---|---|---|
| S0 | preuve common puis style (obj/ absent) | prove-diff common, style | todo |
| S1 | numeric_conversions, integers(+internal), modular(+internal) | build, test-cli, prove-unit | todo |
| S2 | floats(+internal), fixed_point(+internal) | idem | todo |
| S3 | strings (+ O-U5a-1) | idem | todo |
| S4 | enumerations, boolean_forms, booleans | idem | todo |
| S5 | Short_Name/Separator/accesseurs/From_Array selon Q-U5a-1..3 | idem | blocked (Q) |
| S6 | docs/guide, LLR meta.decision, exemples, docgen | trace-check, validate-reqs | todo |
| Clôture | rebase après B5 ; tour closing (créneau parent) ; VPS ci-local-fast | tous .rc = 0 | todo |

## Suivi
| Tâche | Statut |
|---|---|
| exploration (lecture seule) | oracle-passed |
| plan sous-lots + delta API | in-progress |
| survey frameworks + avis Astra | oracle-passed |
| questions API au parent | in-progress (Q-U5a-1..3) |
