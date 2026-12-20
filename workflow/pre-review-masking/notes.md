# pre-review-masking — notes

Mini-lot outillage : la règle MASKING de `tools/pre_review.sh` reconnaît un `SPARK_Mode => Off` préexistant que
gnatformat a reformaté (3 lignes → 1), et FAIL toujours un Off réellement nouveau. Décision humaine 2026-12-20 :
corriger l'outil plutôt qu'un waiver. Base main = origin/main = 1c93b4c4. Branche chore/pre-review-masking-reformat.

## Constat (2026-12-20, pre_review.sh de main lancé sur U5b f4c0f331, lecture seule)

- MASKING FAIL, 12 lieux : `aclida-cli-arity.adb:451` + 11 dans `aclida-cli-validation.adb` (150, 175, 195, 207,
  247, 268, 286, 308, 326, 350, 428). `aclida-cli-validation.ads` : 11 NEEDS-EVIDENCE (la ligne `with SPARK_Mode
  => Off;` n'est pas ajoutée, seul le profil change) : déjà non bloquant.
- `arity.adb:451` (Split_By_Char) : vrai reformatage, même profil, même Off dans main (3 lignes → 1).
- `validation.adb` : PAS un reformatage. Dans main, le corps `package body Aclida.CLI.Validation` n'a aucun
  SPARK_Mode et aucun sous-programme du corps ne porte Off ; U5b ajoute `with SPARK_Mode => Off` sur 10 corps
  dont la spec porte Off dans main (et U5b change le type des paramètres, String_Type → UTF_8_String).
  Le fait « Off préexistant reformaté » du brief est faux pour ces lieux. Sémantiquement, un corps Off sous une
  spec Off ne masque rien de plus (spec Off ⇒ corps hors analyse), mais le texte Off est nouveau.

## Position de l'orchestrateur (écrite avant l'avis Astra)

Clé de déclaration normalisée, comparée à la base (même chemin) :
1. Pour chaque hit F (le texte masquant a une ligne ajoutée), extraire la déclaration entière : retour arrière
   depuis le match jusqu'au `;`, ` is `, ` begin ` précédent À PROFONDEUR DE PARENTHÈSES 0 (sinon un `;` entre
   paramètres coupe le profil et un renommage passerait), jusqu'à la fin de l'instruction (`;` ou ` is `).
   Retirer un `private` de tête.
2. Clé = ce texte (original, commentaires ôtés), en minuscules, TOUS les blancs supprimés.
3. Exemption limitée aux en-têtes de déclaration (procedure, function, package, task, protected, entry, éventuel
   overriding) : un `pragma SPARK_Mode (Off)` ou autre pragma masquant dont la ligne est ajoutée reste FAIL (pas
   d'identité : un déplacement passerait).
4. Même extraction sur le blob BASE du même chemin ; multiensemble des clés. Clé présente dans la base avec un
   compte HEAD ≤ compte BASE → reclassé N (NEEDS-EVIDENCE « reformatted pre-existing masking ») ; sinon F.
   Fichier absent de la base (ajout, renommage via --no-renames) → F.
5. Résultat : reformatage seul → N ; nouvelle décl, Off ajouté, On→Off, renommage, changement de type de
   paramètre → F (clé différente). Conservateur : tout changement de jeton = FAIL.
Conséquence : U5b garde 11 FAIL sur validation.adb (Off vraiment nouveaux sur les corps). Les lever demande soit
un waiver, soit une règle supplémentaire « corps Off dont la spec du même sous-programme porte Off dans BASE »
(corrélation .ads↔.adb, identité par nom+profil) : hors brief, décision parent/humain. Ma préférence : ne pas
l'ajouter dans ce mini-lot (risque de faux négatif, coût), waiver humain ciblé pour U5b sur ces 10 corps.

## Journal
- 2026-12-20 : lecture brief, constat ci-dessus.
