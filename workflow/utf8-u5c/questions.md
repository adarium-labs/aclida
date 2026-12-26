# utf8-u5c — questions (ajout seul)

## Q-U5c-1 (2026-12-22) — emplacement du générateur de la table des catégories des noms courts
Le nom court devient un code point Lu Ll Lt Lm Lo Nd (UCD 18.0.0) testé par une table d'intervalles générée ;
tools/ interdit au lot ; tools/ucd (générateur Ada des tables de casse de libs/common) existe.
Options : (A) étendre tools/ucd ; (B) script sous libs/cli/scripts lisant tools/ucd/data ; (C) table manuelle.
Recommandation orchestrateur : (A) ; avis Astra eb73e16f : (B).

A-U5c-1 (humain via parent, 2026-12-23) : (A). Dérogation LIMITÉE à tools/ucd/src et tools/ucd/regenerate.sh (aucun
.gpr, aucun alire.toml ; s'il en faut un → nouvelle question). Une seule version UCD ; régénération vérifiable : le
packet du codeur rejoue regenerate.sh et vérifie que les tables de casse de libs/common restent identiques.

## Q-U5c-4 (2026-12-23) — traçabilité du test de Get_Error_Name (divergence orchestrateur / Terra r1)
Options : (A) nouvelle LLR llr_1_cmd (Terra, recommandée) ; (B) clause sous llr_8_parse.27 (position initiale).
Sans réponse : (A) appliquée dans l'amend S2a, réversible. Envoyée au parent le 2026-12-23.
A-Q-U5c-4 (parent, 2026-12-23) : pas de question humaine (ralliement = consensus) ; (A) appliquée, O-U5c-7.

## Q-U5c-5 (2026-12-23) — texte transmis à l'observateur d'échec du traducteur (coupe à 200 octets)
Fait (Terra f59af2bd) : Contain (i18n-call_sites.adb:31-45) transmet à l'observateur `Whole (1 .. 200)` (octets,
sans marqueur) ; en UTF-8, la coupe peut tomber dans un caractère (`a`×199 + `é` → `a`×199 + C3). L'observateur est
installé par Root_Command (diagnostic `callback-error`), pas par l'application. Divergence : orchestrateur
(précédent A-U5b-2 applicable) / Terra (décision humaine : A-U5b-2 visait Bounded_Failure_Text).
Options : (A) plus long préfixe UTF-8 complet, sans marqueur (recommandée) ; (B) Failure_Cut + « [truncated] » ;
(C) U+FFFD ; (D) borne en scalaires. Sans réponse : S3a avance sur les autres commits ; l'observateur attend.
A-U5c-5 (humain via parent, 2026-12-23) : (A) plus long préfixe UTF-8 complet dans 200 octets, sans marqueur ; coupes
ASCII inchangées ; test multi-octet ajouté (199 « a » + « é » + « z » → 199 « a »).

## Q-U5c-6 (2026-12-24) — précondition d'indice sur Translation_Request.Param / Set_Param
Avant (main i18n.ads:136-153) : champs publics Params (1 .. 8) et Param_Count (0 .. 8) ; lire Params (k) pour
Param_Count < k <= 8 permis (valeur conservée). Après b25c1b8f : collection privée, `Param (R, Index)` et `Set_Param`
avec Pre `Index <= Param_Count`. Options : (A) garder la Pre (recommandée) ; (B) Param total sur 1 .. 8, rend "" au-delà
du compte, Set_Param au-delà interdit par capacité seule. Sans réponse : S3a continue sur (A), réversible avant merge.
A-U5c-6 (humain via parent, 2026-12-24) : (A) Pre publique Index <= Param_Count sur Param et Set_Param ; test réduit/renommé accepté ; test de capacité complète ajouté (fait en 479313ba).

## Q-U5c-7 (2026-12-24, a posteriori, règle 16) — nouveau type public Param_Value + To_Param (0b5f010f)
Avant (call_sites.ads:73) : `type Param_Array is array (Positive range <>) of String_Type` (String_Type contraint,
agrégats `[To_String_Type ("x"), …]`). Après : `type Param_Value is private` (Stored_String), `To_Param
(UTF_8_String) return Param_Value`, `Param_Array is array (Positive range <>) of Param_Value` ; 235 To_Param, 31
fichiers. Options : (A) garder (recommandée, Terra 54b00b8b) ; (B) Aclida.Containers.String_Vectors.Vector ;
(C) réutiliser la collection privée de Translation_Request ; (D) paramètres positionnels fixes. Non bloquante.
A-U5c-7 (humain via parent, 2026-12-24) : (A) Param_Value + To_Param + Param_Array gardés ; O-U5c-11 au rapport « prise sans question préalable, validée A-U5c-7 ».

## Q-U5c-8 (2026-12-24, AVANT commit) — nouveaux sous-programmes/types publics de S3b (Errors)
Faits (main) : `Substitution` record public (Placeholder, Value : String_Type ; errors.ads:260-265) ;
CLI_Error champs publics Message, Command_Path, Argument_Name, Provided_Value, Expected, Got, Custom_Message
(errors.ads:70-98) avec lecteurs Get_Message/Get_Command_Path/Get_Argument_Name seulement (340-346) ; stockage
`Suggestion_Storage is Sug.Suggestion_Array (1 .. Max_Error_Suggestions)` (= Default_Max_Suggestions = 3 :
capacité PRÉEXISTANTE) dont l'élément `Sug.Suggestion` (Name : String_Type, Distance) est public (suggestions.ads:63).
Proposé (O-U5c-12) : Make_Sub + lecteurs Placeholder/Value (Substitution privé) ; 4 lecteurs CLI_Error
(Provided_Value, Expected, Got, Custom_Message) ; élément de suggestion d'erreur privé (nom UTF-8 + distance) +
constructeur + lecteurs. Options : (A) ces ajouts ; (B) champs String_Type laissés publics jusqu'à U5e (pas
d'ajout, migration incomplète) ; (C) records publics à champs UTF-8 bornés (sous-types de longueur fixe) — non
retenue (A9).
A-U5c-8 (humain via parent, 2026-12-24) : (A) migration complète d'Errors (Substitution privé + Make_Sub + lecteurs ; 7 textes CLI_Error privés + 4 lecteurs ; type privé de suggestion propre à Errors, capacité 3).

## Q-U5c-9 (2026-12-24, AVANT commit) — accès public aux suggestions d'une CLI_Error
Options : (A) `Get_Suggestion (Error, Index) return Error_Suggestion`, Pre `Index <= Get_Suggestion_Count (Error)`
(recommandée, Terra 0a89c0e0) ; (B) `Get_Suggestions (Error) return Suggestion_Storage` (tableau fixe de 3, cellules
sentinelles visibles) ; (C) retirer les assertions (affaiblissement, exclu). + compte borné à 0 .. 3.
A-U5c-9 (humain via parent, 2026-12-24) : (A) Get_Suggestion (Error, Index) return Error_Suggestion, Pre Index <= Get_Suggestion_Count (Error), compte borné 0 .. 3 par contrat ; tests llr_9_val.5 gardent leurs assertions.

## Q-U5c-10 (2026-12-24, AVANT commit) — Highlight privé (Get_Text, Get_Role) ; Parse_Diagnostic_Text,
Make_Parse_Diagnostic, Get_Message, Get_Token. (A) ajouts (recommandée) ; (B) champs String_Type publics jusqu'à U5e.
## Q-U5c-11 (2026-12-24) — troncature du token de diagnostic à 4 096 : (A) octets + réparation U+FFFD identique,
LLR amendée (recommandée) ; (B) plus long préfixe complet ; (C) 4 096 caractères.

## Q-U5c-12 (2026-12-24) — valeurs implicites multiples d'une option : défaut AoRTE + convention de jointure
(1) Pre publique sur Set_Optional_Value `Length (Values) <= 1 or else Has_Delimiters (O)` (recommandée) vs garde ;
(2) jointure : délimiteur canonique (code) vs ", " (REQ-IRJSON-018) — recommandé : garder le code, amender la LLR.
A-U5c-10 (humain via parent, 2026-12-24) : (A) Highlight privé + Get_Text/Get_Role ; Parse_Diagnostic_Text privé +
Make_Parse_Diagnostic + Get_Message/Get_Token (forme O-U5b-10).
A-U5c-11 (humain via parent, 2026-12-24) : (C) token de diagnostic coupé à 4 096 CARACTÈRES (code points), conforme à
llr_8_parse.yaml:1134 ; 4 095 a + é → 4 095 a + é (+ marqueur si coupé) ; pas d'U+FFFD de coupe ; borne mémoire
≤ 4 × 4 096 octets prouvée ; tests coupe avant/après caractère de 2, 3, 4 octets ; meta.decision si besoin ; avis
Codex sur la forme du contrat interne.
A-U5c-12 (humain via parent, 2026-12-24) : (1) Pre publique Length (Values) <= 1 or else Has_Delimiters (O) sur Set_Optional_Value + tests autorisé/refusé ; (2) code inchangé, REQ-IRJSON-018 amendée (meta.decision).

## Q-U5c-13 (2026-12-24) — invariant « plusieurs valeurs implicites ⇒ délimiteur » : surcharges publiques
Has_Delimiters (Option'Class) (ajoutée en e5ed5468) et Implicit_Count (Option'Class) + Pre publique sur
Set_Delimiters. (A) recommandée (Terra 493687c4) ; (B) Pre sur le getter seulement ; (C) Type_Invariant.
A-U5c-13 (humain via parent, 2026-12-24) : (A) Has_Delimiters (Option'Class) gardée ; Implicit_Count (Option'Class) ajoutée ; Pre publique Delimiters'Length > 0 or else Implicit_Count (O) <= 1 sur Set_Delimiters + test du cas refusé.

## Q-U5c-14 (2026-12-25) — retrait de la fonction publique `Create_Help_Flag_Fallback` (repli d'aide `-?`)
Projet Aclida, lot U5c (migration UTF-8 du parsing ; S4 = noms courts d'options = un code point Unicode lettre ou
chiffre, décision humaine A-U5a-6, avec « `-?` devient long-only »). Fait : la spec publique
`Aclida.CLI.Commands.Root_Command` déclarait `function Create_Help_Flag_Fallback return Flag_Access` (« crée le flag
d'aide avec `-?` comme repli quand `-h` est pris »). `?` n'étant plus un nom court valide, cette fonction ne peut plus
produire ce qu'annonce son nom ; le relais D l'a supprimée (WIP 8395d356, non mergé). Le repli effectif devient
`--help` seul quand `-h` est occupé (comme `-V`). Exemple : option utilisateur `-h, --host` déclarée → avant : aide
`-?, --help` ; après : `--help`.
Options : (A) supprimer la fonction (recommandé : sa raison d'être disparaît avec la décision humaine ; pré-release,
casse libre ; aucun appelant hors root_command.adb) ; (B) la garder, renommée/redéfinie pour créer un flag `--help`
long-only (API publique nouvelle de fait) ; (C) la garder telle quelle : impossible (`'?'` refusé par le type).
Sans réponse : (A) reste appliquée sur la branche de travail ; le commit final S4 attend la réponse (réversible).

A-U5c-14 (humain via parent, 2026-12-25) : (A). Create_Help_Flag_Fallback supprimée ; aide `--help` seul quand `-h` est pris ; à lister au rapport (retrait public + changement visible) et au CHANGELOG Unreleased.

## Q-U5c-15 (2026-12-25) — portée de S5a : preuve du lien « tranche Value_Slices = valeur de l'AST » (décision A-U5b-6.1)
Projet Aclida, lot U5c (migration UTF-8 du parsing de libs/cli ; S1-S4 faits, lot U5d attend le merge d'U5c).
Décidé (A-U5b-6.1, 2026-12-15) : la valeur liée à une option est une « tranche typée » prouvée sous-chaîne de l'argv ; son
égalité avec la valeur de l'AST est une précondition tenue par 5 tests ; « la preuve complète du lien est faite en U5c », puis
la précondition testée et le pont (fonctions internes Lexed_Text / Native_Value de root_command.adb) sont retirés.
Fait établi : aucun contrat ne relie aujourd'hui la valeur d'un token à une sous-chaîne de l'argument ; Assign_Locations,
Tokenize_Args_Leveled (lexer) sont hors SPARK ; root_command.adb (11 178 l.) n'est pas en SPARK hors Native_Value ; les
raccourcis réécrivent l'argv (littéraux synthétiques). Exemple : `--clé=` (diagnostic sur `=`, valeur vide après `=`).
Estimation Astra : 1 à 2 semaines (lexer → AST → champs délimités → appelants ; chemin des octets natifs à part).
Options :
(A) Preuve complète dans U5c (plan Astra, 4 commits). Coût 1-2 semaines ; retarde le merge d'U5c et le début d'U5d ; aucune
    API publique ; risque de preuve réel (unités hors SPARK à passer en SPARK).
(B) Partiel dans U5c : le lexer construit texte + provenance ensemble et la liaison lit ce texte (égalité par construction
    jusqu'à la sortie du lexer) ; la conservation parser/AST/champs et le chemin natif restent testés ; ~3-5 jours ; amende
    A-U5b-6.1 (preuve complète reportée à Track 3 / U5e).
(C) Reporter S5a entier à un lot dédié après le merge d'U5c (et d'U5d) : U5c merge avec la précondition testée actuelle,
    inscrite au backlog du rapport ; aucun coût pour U5c ; amende A-U5b-6.1 (« en U5c » → lot dédié).
Recommandation orchestrateur : (C) — la preuve touche le lexer ET root_command (périmètre U5e / Track 3), son coût dépasse
le reste du lot et bloque U5d ; un lot dédié peut la mener sur la grammaire finale sans contrainte de calendrier.
Avis Astra : faisable en 1-2 semaines (A), limitation = à remonter à l'humain.
Sans réponse : S5b et S6 avancent ; S5a ne démarre pas ; le merge d'U5c attend la réponse.

A-U5c-15 (humain via parent, 2026-12-25) : (C). S5a reporté à un lot dédié après les merges U5c et U5d ; U5c merge avec la précondition testée actuelle (5 tests Test_Text_Bridge_*) ; A-U5b-6.1 amendé (« en U5c » → « lot dédié », sur la grammaire finale). Rapport : backlog « lot dédié preuve provenance lexer → liaison » avec l avis Astra cb6a3e26 (provenance construite par le lexer, conservation parser/AST/champs, chemin natif à part, piège `--clé=`), mention au § e.

## Q-U5c-16 (2026-12-25) — retrait de deux fonctions publiques résiduelles du lexer (`Is_Option_Char`, `Is_Whitespace`)
Projet Aclida, lot U5c (migration UTF-8 du parsing de libs/cli, ADR-0045 « une seule représentation UTF-8 »). Fait (revue
finale de lot, Terra) : la spec publique `Aclida.CLI.Parsing.Lexer` déclare encore, sur l'ancien type caractère d'anystrings,
`function Is_Option_Char (C : Character_Type) return Boolean` (lettre/chiffre/`-`/`_` ; documentée « Latin-1 sur standard,
Unicode complet sur vss », matrice supprimée par ADR-0045 ; AUCUN appelant dans le dépôt) et `function Is_Whitespace (C :
Character_Type) return Boolean` (SP/HT/LF/CR ; appelée seulement par le corps du lexer, 3 sites ; aucun test). Elles
obligent la spec à garder `with String_Types` : l'API du lexer reste à deux représentations.
Options : (A) retirer `Is_Option_Char`, rendre `Is_Whitespace` privée (corps du lexer, sur `Character`), retirer le
`with String_Types` de la spec — recommandé : aucun appelant externe, pré-release (casse libre), conforme à ADR-0045 ;
noté au CHANGELOG Unreleased et au rapport ; (B) les garder et corriger seulement la documentation, retrait au lot U5e —
laisse la double représentation dans le périmètre parsing d'U5c.
Sans réponse : (A) est préparée sur une branche de travail ; le commit et le gate de clôture final attendent la réponse.

A-U5c-16 (humain via parent, 2026-12-25) : (A). Is_Option_Char retirée ; Is_Whitespace privée dans le corps du lexer (sur Character) ; `with String_Types` retiré de la spec du lexer ; CHANGELOG Unreleased + rapport ; P2 command-options.ads:273 dans le même correctif ; puis revue Terra du correctif et nouveau closing complet sur le SHA corrigé (closing aad8904e = diagnostic).

## Décisions humaines au rapport (via parent, 2026-12-26)
A-U5c-17 : MERGE = oui (merge + push faits par le parent, après les deux points ci-dessous).
A-U5c-18 : LLR dérivées llr_1_cmd.66 et llr_9_val.39 SIGNÉES par l'humain (signature formelle = `gmake signoff` /
requirements/signoffs.yaml, réservés à l'humain).
A-U5c-19 : baseline cli 111 → 66 : oui, commit dédié retirant exactement les 45 lignes FIXED, puis pre-review:BASE=main, dco
et prove-diff-cli au VPS ; waiver PRE_REVIEW_ALLOW=MASKING autorisé si et seulement si pre-review refuse à cause du seul
fichier de baseline (précédent A-U5b-52), limité à ce commit.
A-U5c-20 : les 4 MASKING NEEDS-EVIDENCE (i18n.ads:325/357/426, lexer.adb:784) acceptés tels quels ; backlog Track 3 / lot
dédié S5a.
