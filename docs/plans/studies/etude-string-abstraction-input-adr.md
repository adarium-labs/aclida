# Étude — Abstraction string d'Aclida : anystrings, Wide_Wide_String, VSS, Unbounded vs String

**Nature :** étude de recherche, input pour un futur ADR (pas d'implémentation).
**Projet :** `/Users/heziode/workspaces/Ada/aclida-next` — question du mainteneur du 2026-10 (citation) :
« J'ai abstrait les strings avec un String_Type de anystrings. Mais n'aurait-il pas été préférable
d'utiliser Wide_Wide_String directement ? […] L'usage d'anystrings pour un projet consommateur
est-il très contraignant ? anystrings utilise des types non contraints (Unbounded_* en standard,
sinon VSS ou UXStrings) — ne serait-il pas mieux d'utiliser un String plutôt qu'un Unbounded
pour anystrings (ou, sans anystrings, un String direct plutôt qu'Unbounded) ? »

---

## 0. État des lieux mesuré (base factuelle)

| Fait | Source |
|---|---|
| ~9 800 références à `String_Type` sous `libs/` ; ~4 700 lignes touchent une conversion de frontière (`To_String_Type`, `From_UTF_8`, `To_UTF_8`, `To_Wide_Wide_String`) — soit **~48 % de plomberie de conversion** | grep `String_Type` / `libs/` |
| Tailles mesurées des records help (`'Size/8`, `probe_help_surface`) : `Help_Section` 754 624 o (standard, wide_string, wide_wide_string) → 951 776 o (uxstring) → **1 936 448 o (vss)** ; `Definition_List` 47 112 → 59 400 → 120 840 o ; `Definition_Entry` ≈368 → 464 → 944 o | `docs/tech-specs/help-extension-contract-v2.md` §1.1 |
| Document help complet : **12–31 Mo** ; ~50 000 champs string dans une section ; facteur vss ≈ **×2,6 par champ** (le « ×16 » souvent cité est le facteur de *nesting* entre types : `Help_Section`/`Definition_List` ≈ 16 sur un même backend, pas le facteur std→vss) | ibid. §1.3 ; `docs/tech-specs/help-pipeline-redesign.md` |
| CI : suite 2 245 tests × 5 backends (`run-all-backends.sh`), e2e `--all-backends` (5 backends × 2 TERMs = 10 runs), probes de compile par backend, 6 pins « siblings » (anystring, umwi, radix_literals, termicap, functional, vss_text) | `.github/workflows/ci.yml` (jobs `backend-gates`, `e2e`) |
| SPARK : échelle AoRTE/Gold (ADR-0003) ; 6 crates passent gnatprove, `libs/cli` rouge (KI-039, ~600 erreurs de légalité, majoritairement *access-to-subprogram*, pas les strings) ; preuve scopée par crate `--no-subprojects` — le vendor n'est jamais prouvé | `docs/known-issues.md` KI-039 |
| Pièges string documentés : 20+ entrées « String Types » (qualification des littéraux sous uxstring, `Character_Type` vs `Character`, Latin-1 vs UTF-8, em-dash KI-013, évasion JSON par `To_Wide_Wide_String`, …) | `.opencode/ada-lessons-learned.md` § String Types ; ADR-0019 (Bucket F, ~300 sites, 6 commits de migration) |

---

## 1. Anystrings vs `Wide_Wide_String` direct

### 1.1 Ce que `Wide_Wide_String` apporterait

- **Indexation O(1) par code point** : un élément = un scalaire Unicode (RM A.4.7 ; chaque
  `Wide_Wide_Character` couvre 0..16#10FFFF#).
- **Type pur, SPARK total** : tableau non contraint standard, aucune controlled type, prouvable
  à Gold sans zone d'opacité — c'est le vrai avantage, et il n'est pas négligeable.
- **Zéro dépendance** (NFR-DEP-001 : `llr_39_nfr.2`).

### 1.2 Ce que ça coûterait

1. **Mémoire ×4 sur le contenu** : 4 octets/slot vs 1 octet/char UTF-8. Le texte d'aide est
   massivement ASCII : « --verbose » coûte 32 octets en WWS contre 8 en UTF-8. VSS a précisément
   choisi UTF-8 en stockage interne pour cette raison (source mesurée plus bas).
2. **Type indéfini → impossible en champ de record non borné.** `Wide_Wide_String` est un tableau
   *unconstrained* : un champ doit être borné (discriminant, constante `Max`, ou access). Avec
   ~50 000 champs string dans une section help et des bornes du genre `Max_Description = 256`,
   chaque champ coûterait 1 Kio *inline* au lieu de ~8–16 octets de pointeur Unbounded : le
   problème de taille de records (KI-040) explose d'un ou deux ordres de grandeur, au lieu d'être
   résolu par le heap backing d'Unbounded. **WWS direct rend le problème que l'ADR-0036 vient de
   clore strictement pire, pas meilleur.**
3. **Incompatible avec le formal du generic anystrings tel que spécifié.** `type String_Type is
   private` (`src/anystrings.ads:30`) exige un actual *défini* (RM 12.5.1) : `Standard.String`,
   `Wide_String`, `Wide_Wide_String` (indéfinis) ne peuvent pas l'instancier. anystrings l'écrit
   noir sur blanc : « We use Unbounded_String instead of Standard.String because String is an
   unconstrained array type which cannot be used as a generic formal private type »
   (`src/strings/standard/standard_strings.ads`). Un WWS « direct » exigerait soit
   `type T (<>) is private` + bornage systématique, soit un wrapper.
4. **Interop écosystème : l'Ada moderne parle UTF-8 bytes, pas UTF-32.** Les interfaces OS et
   bibliothèques (`Ada.Command_Line`, `Ada.Directories`, `Ada.Text_IO`, `Ada.Strings.UTF_Encoding`,
   AWS, JSON, SQLite…) sont `String`-based = bytes. Un API WWS convertirait à **chaque** frontière
   OS/JSON/fichier (O(n) + alloc). Le backend `wide_string` d'ailleurs ne représente même pas
   >U+FFFF (pas de surrogates, par construction — `docs/text-model.md` §2) : c'est UTF-16-ish
   tronqué, pas « UTF-8/16/32 sans souci » comme le suggère la question.
5. **Le piège inverse existe déjà** : le projet a migré *depuis* des manipulations byte/String
   vers `String_Type` (ADR-0019 Bucket F). Revenir à un type tableau manipulé directement
   réintroduirait la classe de bugs (slicing qui coupe un scalaire multi-octets — le contre-exemple
   exact de `text-model.md` §7).

### 1.3 VSS vs Wide_Wide_String — les modèles internes

VSS (`vss_text 26.2.0`, source lue dans `~/.local/share/alire/releases/vss_text_26.2.0_c021ca33`) :

- `Virtual_String` est `tagged private` avec aspect `String_Literal => To_Virtual_String`
  (`vss-strings.ads:64`) — les littéraux deviennent des Virtual_String sans appel explicite
  (c'est ce qui crée les ambiguïtés d'overload documentées sous uxstring dans les lessons).
- Implémentation `UTF8_String_Data` (`vss-implementation-utf8_strings.ads:25-39`) : **un buffer
  UTF-8 partagé, refcounté** (Manager/`Reference`/`Unreference`), plus `Size` (code units UTF-8),
  `Length` **en code points mis en cache**, `Flags`, `Storage_Address`. Pas de chunks dans la 26.x :
  un seul bloc. Conséquences : mémoire ≈ Unbounded_String (contenu UTF-8) **plus** un bloc
  `Manager` constant → facteur ×2,6 mesuré par champ ; `Length` O(1) ; itération par *cursors*
  (O(n) au pire pour sauter un code point) ; **graphemes/normalisation/segmentation** disponibles
  (itérateurs grapheme, word, line — `vss-strings-cursors-iterators-*`), ce que ni WWS ni
  Unbounded n'offrent.

Donc face à WWS : VSS stocke ~1 octet/char (ASCII) au lieu de 4, offre l'API Unicode complète
(dont les graphemes, dont `Aclida` aura besoin pour TERMINAL-LAYOUT/UAX-11 — déjà anticipé via
`String_Types.Width`/UMWI, `text-model.md` §4.3), et coûte un runtime contrôlé non SPARK.
Face à anystrings-standard : VSS compte des **code points** là où standard compte des **bytes**
(`Length ("héllo")` = 5 vs 6) — même stockage UTF-8, sémantique de mesure différente
(`text-model.md` §2).

### 1.4 Coût de conversion aux frontières (mesuré dans le code)

- `standard` : `To_String_Type` = **byte-identité** (copie memcpy, aucune validation — le stockage
  EST UTF-8, `standard_string_operations.ads` § FUNC-CONV-001) ; `To_UTF_8` = `To_String`
  byte-identité ; `From_UTF_8` valide puis copie (`standard_utf_8_bridge.adb`). Frontière UTF-8
  quasi gratuite.
- `vss` : `To_String_Type (String)` passe par **Latin_1 → WWS → Virtual_String**
  (`vss_operations.adb:155-158`) — double conversion ET **lossy** (>U+00FF corrompu) ; il faut
  passer par `From_UTF_8`. C'est documenté comme piège (lessons : « To_String_Type(Bytes) »
  signifie 中文 sur un backend et 6 chars Latin-1 sur un autre).
- **Règle d'interop qui découle de tout ceci : le protocole de frontière d'Aclida est UTF-8
  (`From_UTF_8`/`To_UTF_8`), jamais Latin-1.** `text-model.md` §5 le dit exactement : c'est « the
  only API on this library whose semantics are identical across backends ».

**Verdict §1 :** WWS direct perd sur la mémoire (×4), sur les records (bornage inline catastrophique
sur ce codebase précisément), sur l'interop écosystème, et ne rentre même pas dans le formal
anystrings actuel. Il ne gagne que sur SPARK-pureté et zéro dépendance. VSS native conserve la
mémoire UTF-8 et le comptage code points mais impose un runtime contrôlé non SPARK et une
dépendance dure. La question n'est donc pas « WWS vs anystrings » mais « quelle sémantique de
mesure et quelle dépendance » — et c'est déjà le rôle du `STRING_TYPE` switch.

---

## 2. Interopérabilité pour les consommateurs

### 2.1 Les vraies options d'une app qui a son propre type string

1. **Compiler le framework sur LE type de l'app** — l'option unique d'Aclida. Si l'app utilise
   `Unbounded_String` (backends `standard`), `UXString` (`uxstring`) ou `Virtual_String` (`vss`),
   `String_Type` **est littéralement leur type** (subtype) : zéro conversion, zéro friction. C'est
   plus fort que ce qu'offre la plupart des frameworks. Pour un type proprio, le backend `custom`
   (`STRING_PATH`, `aclida_cli.gpr` ; ADR-0006) permet de fournir son propre package de back-end.
2. **Convertir aux frontières via le protocole UTF-8** : entrée `From_UTF_8 (Bytes)` (total,
   `UTF_8_Decode_Result`, jamais d'exception), sortie `To_UTF_8 (S)` (total). Coût réel :
   O(n) + une alloc par traversée ; sur `standard`, quasi memcpy ; sur `vss`/`uxstring`, décodage.
   Pour un CLI (milliers d'octets, I/O dominante), négligeable ; les 4 700 lignes de conversion du
   repo montrent surtout le coût *source*, pas runtime.
3. **Ne jamais** utiliser `To_String_Type`/`To_Latin_1` comme protocole : Latin-1 est lossy et
   backend-dépendant (§1.4, lessons-learned).

### 2.2 Le pattern « framework définit son type, app convertit aux frontières » est-il standard ?

Oui, et c'est même la norme :

- **VSS** : définit `Virtual_String` ; les libs de son écosystème l'exposent tel quel ; les apps
  convertissent via `VSS.Strings.Conversions` (To_UTF_8_String, To_Wide_Wide_String…).
- **AWS** : expose `Standard.String` / `Unbounded_String` ; un consommateur VSS convertit.
- **GNATCOLL** : idem — `String`/`Unbounded_String` selon les modules.
- **clap-rs** (référence affichée du projet) : n'a même pas de type propre — `&str` emprunté sur
  argv ; l'analogie Ada « slices dans un buffer possédé » existe (getters retournant `String`
  borné sur stockage interne) mais ouvre des problèmes d'aliasing que SPARK interdit largement et
  que l'ownership Ada ne protège pas (pas de borrow checker) ; voir aussi le choix opposé d'A23
  (handle opaque) dans help contract v2.
- La différence d'Aclida : **le choix du type est paramétrable au build**, ce qu'aucun des
  frameworks ci-dessus n'offre.

### 2.3 L'usage d'anystrings est-il très contraignant pour un consommateur ?

- **Ce qui est contraint** : (a) écrire `To_String_Type`/`From_Character` au lieu de
  `To_Unbounded_String`/`" +"` ; (b) qualifier les littéraux `String'("...")` face aux overloads
  (ambiguïtés uxstring, 38 call sites dans un seul fichier de tests — lessons) ; (c) **un backend
  par programme** — deux backends ne coexistent pas (négatif explicite d'ADR-0006) ; (d) la
  discipline anti-pièges (§ String Types des lessons).
- **Ce qui ne l'est pas** : `alr with anystrings` et c'est réglé ; le type par défaut est LE type
  le plus répandu de l'écosystème (`Unbounded_String`) ; les conversions UTF-8 sont totales et
  documentées. L'ADR-0018 a déjà supprimé la pire friction (getters `String` qui trunquaient).
- Verdict : contraignant *modérément* — c'est le prix d'une API Unicode cohérente ; il est
  **inférieur** à ce que coûterait un API WWS natif (conversion à chaque OS call) et comparable à
  n'importe quel framework qui possède son type.

---

## 3. Unbounded vs String (bounded/fixed) — par zone du framework

| Zone | Recommandation technique | Pourquoi |
|---|---|---|
| **Parsing hot path** (lexer → tokens) | Idéalement des **index/slices dans le buffer d'entrée** (zéro copie, zéro alloc), ou bounded string court | Le token vit le temps du parse ; ni Unbounded ni String borné ne bat des indices. Aujourd'hui `String_Type` = 1 alloc heap + refcount par token — coût réel mais dominé par l'I/O terminal. |
| **Stockage durable** (AST, `Command`, annotations, help IR) | **Unbounded-like** (heap backing, taille fixe du champ) | L'alternative bounded-inline est précisément la cause racine de KI-040 : vecteurs formels bornés × champs string = records de 754 Ko–1,9 Mo. Unbounded garde les records petits et **dosés au heap**, ce que le handle opaque A22/ADR-0036 exploite ensuite. |
| **API publique** | Type du backend (aujourd'hui `String_Type`) | Unbounded = valeur auto-possédée, pas de question de lifetime ; String retourné devrait soit copier (bounded, coût ×Max) soit aliaser (dangereux, non-SPARK). |
| **Types contraints** (ADR-0009) | Bounded possible *per use site* | Le système de types génériques pourrait borner, mais le repo a choisi `String_Type` + vecteurs formels (`types-constrained-strings.ads:111-115`) — cohérent avec le reste. |

**Records par valeur — les trois candidats :**
- `Unbounded` (choisi) : champ 8–16 o, contenu au heap, refcount ; copies O(1) au prix d'un Adjust.
- `String` borné (discriminant/Max) : copie O(n) à chaque affectation, record grossit de n×unité
  par champ → le désastre mesuré de §0 ; intérêt nul sans besoin de valeur inline.
- `access` : contrôle total, mais ownership manuel → exactement ce que A22 a fui en créant le
  handle limité `Help_Document` (Free idempotent, Is_Built) ; SPARK 24 apporte l'ownership d'access
  mais ce n'est pas le socle visé.

**SPARK — le point que la question soulève à juste titre :**
- `Unbounded_String` est **controlled** (RM A.4.5) : on ne peut pas *déclarer* un controlled type
  en SPARK (KI-039 le montre sur `Magic_String_Base'Class` de vss : « not allowed in SPARK (due to
  controlled types) »), mais on peut **utiliser** des controlled types déclarés hors SPARK ;
  GNATprove les traite comme opaques et **ne modélise pas Adjust/Finalize** (sémantique de
  finalisation non prise en compte). C'est ainsi que le projet est légal : le generic
  `Anystrings` est `SPARK_Mode On` avec des expression-functions sur des formels purs
  (`src/anystrings.ads:240`), les **corps des opérations par backend sont dans des packages
  SPARK_Mode Off** (`standard_string_operations`, `vss_operations`, …), et le facade
  `String_Types` n'est que des renames. SPARK côté app voit des appels black-box assumés totaux.
- Conséquence honnête : le plafond SPARK d'Aclida sur le stockage string est **opacité** — on
  prouve ses contrats autour, pas la structure. Les vecteurs formels SPARK à éléments
  `String_Type` passent en flow (`command.ads:128`, `arguments.ads:132`), mais quelques
  résidus d'égalité subsistent (notes KI-039 / help v2 : `Length (Empty_String) = 0` manque comme
  contrat anystrings).
- Un **String pur (fixed)**, lui, est intégralement SPARK : c'est l'argument réel de l'option
  « alléger » (§5-B), payé par le bornage inline (§3 ci-dessus) — un arbitrage mémoire-contre-preuve,
  pas une amélioration gratuite.

---

## 4. Ce que le projet a déjà payé (et ce que ça achète)

1. **Le facteur backend sur les records** : 12→31 Mo, ×2,6 par champ string (mesuré, §0). Ce coût
   n'est **plus exposé** : A22/A23 + ADR-0036 ont mis l'IR au heap derrière un handle et les records
   au private, avec un gate 8 Kio par backend. Refondre les types string ne récupérerait qu'une
   fraction de ça, désormais invisible.
2. **La matrice CI 5 backends** : suite AUnit ×5, e2e ×10, probes de compile par backend, 6 pins
   siblings à matérialiser et cacher (`ci.yml`). Coût continu réel mais borné et déjà
   industrialisé (`run-all-backends.sh`, `check_help_surface.sh`).
3. **La taxonomie de pièges** (20+ leçons, ADR-0019 anti-patterns, skill `ada-conventions`) : c'est
   l'actif le plus précieux — chaque piège uxstring/vss est désormais un réflexe codifié + un gate
   CI (check-no-ada-text-io, check-string-types-text-io). **Changer de stratégie string jetterait
   cet actif pour en reconstruire un autre.**
4. **La couche OS ré-possédée** : `String_Types.Text_IO/Environment/Command_Line/Directories/Width`
   — pour rester backend-neutre, le framework a réécrit ses frontières OS (ADR-0019 : `Ada.Text_IO`
   interdit workspace-wide, 2 classes d'exception). Ce n'est pas du coût mort, c'est le prix de
   l'invariance de comportement par backend (« behave identically on every back end », AGENTS.md).
5. **L'audit record → ADR-0036** : l'option B du contract v2 (pull facade, 8 Kio) a réglé
   l'exposition des tailles ; la question des types string au sein des records *publics* restants
   (`Command.Name/Description/…`, `arguments.ads:179,184`) est le résidu — mais ces champs sont
   petits et par-valeur, sans vecteur borné inline.

---

## 5. Recommandation structurée

### Option A — Garder anystrings tel quel
- Impact 4 backends : aucun. Impact SPARK : aucun (posture actuelle inchangée, KI-039 indépendant).
- Impact consommateurs : aucun ; le backend `custom` reste la soupape.
- Coût : 0. Risque principal inchangé : le backend par défaut (`standard`) cache les bugs de
  portabilité (mitigation existante : validation wide+uxstring obligatoire, § Backend portability
  d'AGENTS.md).

### Option B — Alléger : String pur + UTF-8 validé partout, type interne « owned »
- Ce que ça signifie : abandonner le switch, un seul type interne (record possédé UTF-8,
  non-controlled, prouvable à Gold), API publique = ce type (ou `String`).
- Gains : SPARK structurel (le vrai gain), records plus petits que vss, une seule sémantique
  (code points via décodage, ou bytes documentés), CI réduite de 5→1.
- Coûts : les types string sont **dans les records publics** (`Command`, `Argument`,
  `Annotation`, ~63 `.ads` dans cli, ~9 800 refs) → refonte comparable ou supérieure au Track 2
  entier (semaines, tous les tests à réécrire), la promesse ADR-0006 disparaît (consommateurs
  UXString/VSS convertissent TOUJOURS), l'actif « lessons 5 backends » devient caduc, et il faut
  réécrire `String_Types.Text_IO/Environment/...` sur le type interne. Le gain mémoire sur
  `standard` est quasi nul (UTF-8 déjà). **Mauvais rapport coût/bénéfice avant 1.0 ; candidat
  post-1.0 uniquement si la preuve Gold du stockage string devient une exigence (domaine
  safety-critical).**

### Option C — Basculer VSS natif (Virtual_String dans l'API)
- Gains : code points natifs, graphemes/width sans UMWI optionnel, une seule « vraie » lib
  Unicode Ada, littéraux natifs.
- Coûts : dépendance dure `vss_text` pour tout consommateur (NFR-DEP-001/002 à réécrire), runtime
  contrôlé **non SPARK** dans les specs (pire que A : aujourd'hui vss est un *choix*, il deviendrait
  un *plancher*), records publics ~×2,6 vs standard (invisible dans le heap IR mais réel dans les
  petits records publics), la matrice 5→1 avec suppression des backends wide (perdus pour les
  consommateurs wide), refonte API équivalente à B. **Non.**

### Option D (recommandée) — Garder anystrings, documenter le protocole d'interop, guetter VSS
- Garder l'architecture actuelle (A), et en plus :
  1. **Amender ADR-0006** avec la recette d'interop consommateur : « le protocole de frontière est
     UTF-8 — `From_UTF_8` en entrée, `To_UTF_8` en sortie ; `To_String_Type (String)` est
     byte-identity uniquement sur `standard` et Latin-1 sur les autres backends ; `To_Latin_1` est
     lossy » (fait mesuré §1.4). Aujourd'hui cette règle est éparpillée entre text-model.md,
     lessons-learned et ADR-0018 — elle mérite une section normative.
  2. **Corriger le contrat manquant** remonté par la preuve : `Length (Empty_String) = 0` sur
     anystrings (résidu KI-039/help-v2) — petit, externe, à remonter au crate.
  3. Documenter que **« l'app choisit son backend » EST le mécanisme d'interop primaire** (§2.1.1),
     avec le backend `custom` comme secondaire.
- Impact backends : aucun. Impact SPARK : aucun régression ; le plafond « strings opaques » est
  assumé et la préoccupation SPARK-pure reste traitable par unités (ADR-0003 ladder). Impact
  consommateurs : amélioration documentaire pure. Release 1.0 : compatible.

### Recommandation pour la release 1.0
**Option A + les deux aménagements documentaires de D.** Aucun changement de type string avant la
release : le coût de refactor (B ou C) se mesure en semaines sur ~9 800 références et une matrice
de tests ×5, pour un gain surtout théorique (mémoire : rien sur standard ; SPARK : plafond déjà
assumé par la ladder ADR-0003 ; interop : déjà résolu par le choix de backend + UTF-8). Les items
de release checklist en cours (pins siblings, `-gnat2022`, Track 3 SPARK) ne sont pas affectés.

### Piste post-1.0 si le sujet mérite un ADR
Un ADR n'est justifié que si l'un de ces déclencheurs se réalise :
1. **TERMINAL-LAYOUT / UAX-11 arrive** (features T4 pendantes) et les graphemes deviennent une
   exigence de premier ordre → ADR « Width et segmentation : UMWI optionnel vs backend vss natif »
   (aujourd'hui : `String_Types.Width` opt-in, LGPL isolé — `text-model.md` §4.3).
2. **Un consommateur réel** signale la friction anystrings (sinon, pas de données — ne pas
   refactorer sur spéculation) → ADR « backend custom/out-of-the-box interop ».
3. **Exigence SPARK Gold sur le stockage string** (client safety-critical) → ADR « backend
   `custom` de référence : owned UTF-8 non-controlled, prouvable », livré comme backend additionnel
   d'anystrings (n'impose rien aux autres consommateurs, ne régresse pas sur la matrice).
Le point 3 est la seule voie qui captures le vrai bénéfice de « String plutôt qu'Unbounded » —
et elle est additive, pas destructive.

---

## Sources citées

**Repo aclida-next** : `AGENTS.md` (§ Backend portability) ; `docs/adr/0006-generic-string-abstraction.md` ;
`docs/adr/0003-spark-gold-target.md` ; `docs/adr/0018-string-type-for-user-value-getters.md` ;
`docs/adr/0019-terminal-output-abstraction.md` (Bucket F, anti-patterns, SPARK posture, amendment 2026-10-06) ;
`docs/adr/0036-help-extension-pull-facade.md` ; `docs/tech-specs/help-extension-contract-v2.md` (§1.1 table mesurée,
§1.3 causes racines, G1–G6, option B) ; `docs/tech-specs/help-pipeline-redesign.md` ; `docs/known-issues.md`
(KI-013, KI-039, KI-040) ; `.opencode/ada-lessons-learned.md` (§ String Types) ;
`.opencode/skills/ada-conventions/SKILL.md` ; `requirements/llr/llr_39_nfr.yaml` (NFR-COMPAT-001/002,
NFR-DEP-001/002) ; `.github/workflows/ci.yml` ; `libs/cli/src/aclida-cli-command.ads`,
`aclida-cli-arguments.ads`, `aclida-cli-types-constrained-strings.ads` ; `STATUS.md` (2 245 tests × 5 backends).

**anystring (sibling)** : `README.md` (4 couches, SPARK signature On) ; `docs/text-model.md` (§2 table
backend-native, §5 frontière UTF-8, §7 erreurs) ; `src/anystrings.ads` (formels : `type String_Type is
private` :30, `Character_Type is (<>)` :33, frontières :84-157 ; SPARK_Mode :240) ;
`src/strings/standard/standard_strings.ads` (pourquoi Unbounded) ; `standard_string_operations.ads`
(FUNC-CONV-001 byte-identity, To_Latin_1 lossy) ; `standard_utf_8_bridge.adb` ;
`src/strings/vss/vss_operations.adb` (:155-163 Latin-1 double conversion, :308-316 UTF-8/WWS).

**Vendor (localement installé)** : `vss_text 26.2.0` — `source/text/vss-strings.ads` (Virtual_String
tagged private, String_Literal aspect :64-67) ; `source/text/implementation/vss-implementation-utf8_strings.ads`
(`UTF8_String_Data` :25-39 : refcount, Size, Length code points) ; `uxstrings 0.9.4` —
`src/uxstrings1.ads` (:351-355 : Controlled + access UTF-8 array).

**Langage** : RM 12.5.1 (actual défini pour formal private) ; RM A.4.5 (Unbounded, controlled) ;
RM A.4.7 (Wide/Wide_Wide) ; RM 6.2(3-6) (passage par référence non garanti — cité par help-v2 §1.1) ;
SPARK RM/UG : types controlled non déclarables en SPARK, sémantique Adjust/Finalize non modélisée
(preuve empirique dans KI-039 sur `Magic_String_Base'Class`) ; SPARK.Containers.Formal (éléments
avec default init — ADR-0019 sign-off Momus).
