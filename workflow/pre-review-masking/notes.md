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

## Extension de périmètre (parent, 2026-12-20, classification Terra aveugle c437a065)

Off AJOUTÉ sur un corps (.adb) sans aspect dans BASE, dont la spec du même sous-programme était Off dans BASE →
équivalent (non-FAIL, NEEDS-EVIDENCE). Corps Off dont la spec n'était pas Off dans BASE → FAIL. Le parent cite 4
lieux (~175, 207, 350, 428) ; mon run en liste 11 dans validation.adb : à départager par Astra / la démo (les
autres ont peut-être une spec Off aussi). Ma préférence « waiver » est caduque. Transmis à Astra (steer).
Position : appariement par nom de sous-programme (insensible à la casse) dans le .ads de même base de nom
(`x.adb` ↔ `x.ads`) ; spec BASE Off requise ; surcharges : toutes les specs BASE de ce nom avec le même nombre de
paramètres doivent être Off (sinon FAIL, conservateur) ; spec absente de BASE, corps sans spec → FAIL.

## Avis Astra 61d3a6b0 et consensus (2026-12-20)

Astra confirme : arity.adb:451 = seul reformatage ; les 11 corps de validation.adb (150…428) relèvent tous de
l'extension (corps sans mode dans main, spec Off explicite dans main ; U5b change les types, Apply change de
place). Les 4 lieux du parent sont un sous-ensemble.

- O-Mask-1 (consensus) : règle A « reformatage ». Pour un hit F d'un aspect Off dans un en-tête de déclaration
  (procedure/function/package/task/protected/entry), extraire l'en-tête entier à profondeur de parenthèses 0
  (début après le `;`/`is`/`begin` de niveau 0 précédent, fin au `;` ou `is` de niveau 0 suivant, sans borne de
  400 car.). Clé = chemin + portée qualifiée (paquets englobants) + en-tête normalisé (commentaires ôtés, blancs
  ôtés hors littéraux, minuscules hors littéraux, littéraux exacts). Appariement univoque HEAD↔BASE (blob de
  l'ancêtre commun BASE...HEAD), multiensemble : compte HEAD ≤ compte BASE → N, sinon F. Fichier ajouté ou
  renommé → F. Pragma masquant sur ligne ajoutée → F (pas d'identité).
- O-Mask-2 (consensus, extension parent) : règle B « corps sous spec Off ». Aspect Off ajouté sur un corps
  `x.adb` → N seulement si : BASE a, dans `x.ads` même chemin, la spec du sous-programme avec aspect Off explicite
  ET, dans `x.adb`, son corps sans aspect SPARK_Mode ; HEAD a la spec toujours Off. Appariement spec↔corps et
  BASE↔HEAD : profil exact, ou, si seuls les types de paramètres diffèrent, nom unique (aucune surcharge de ce nom
  dans la portée, dans les deux révisions), même nature, mêmes noms/modes de paramètres dans l'ordre, même type
  résultat. Ambiguïté, spec absente/ajoutée, corps sans spec, ancien On → F. Astra plus strict que ma position
  (nombre de paramètres + toutes surcharges Off) : retenu Astra.
- O-Mask-3 (consensus) : classement par occurrence avant agrégation, priorité F (existant l. 381). La règle N
  existante (ligne masquante en contexte, autre ligne ajoutée) est inchangée ; un renommage sur en-tête
  multi-ligne qui garde la ligne Off en contexte reste NEEDS-EVIDENCE (= examen humain), limite documentée.
- Faux négatif admis : remplacement homonyme qui imite exactement une migration de types (indiscernable entre
  deux instantanés) → reste NEEDS-EVIDENCE, donc vu en revue.
- Détail des N : « reformatted pre-existing masking » (règle A), « body Off under a spec Off in BASE » (règle B).

## Journal
- 2026-12-20 : lecture brief, constat ci-dessus. Astra 61d3a6b0 lancé (conception). Extension parent reçue.
- 2026-12-20 : C1 codeur 0ff6b0c1 → 7bc551b9 (137 tests, démo U5b 0 FAIL MASKING). R1 Terra 44607bfa : DO NOT SHIP
  (refus 1/2 Haiku) : F1 portée = paquets seulement (déplacement entre sous-programmes déclassé),
  F2 pragma SPARK_Mode du corps BASE ignoré par règle B. Renvoyé au codeur 0ff6b0c1.
- 2026-12-20 : r2 DO NOT SHIP → Sonnet e02e90d8 (b80bcc7c), r3 SHIPS ; M6 survivant → 8bded8d2,
  r4 SHIPS ; VPS b260986d ok sur 8bded8d2. Prêt à merger (report.md).
