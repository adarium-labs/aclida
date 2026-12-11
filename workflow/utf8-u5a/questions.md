# utf8-u5a — questions (ajout seul)

Format : `Q-U5a-n` (question autoportante) → `A-U5a-n` (réponse humaine, relayée par le parent).

## Q-U5a-1 (2026-12-11) — type des paramètres « un caractère » (nom court d'option, séparateur de représentation d'énumération)
Contexte : lot U5a d'Aclida (framework CLI Ada/SPARK) ; migration UTF-8 (ADR-0045) des génériques typés
`aclida-cli-types-*`. ADR-0045 supprime `Character_Type` (anystrings ; aujourd'hui = `Character`, 1 octet) sans
nommer de remplaçant. Deux usages publics :
- `Short_Name` (48 fabriques `Create_Option`…, défaut NUL = « pas de nom court ») ; aussi dans arguments,
  command-options, lexer, root_command (lots U5b/U5c). Le lexer n'accepte que `'!'..'~'` sauf `- : ;`
  (lexer.ads:119-120) : déclarer `Short_Name => 'é'` est impossible aujourd'hui (pas un Character ASCII) et un
  `Short_Name => ';'` est accepté à la déclaration mais jamais reconnu (`-;` devient une valeur, sans erreur).
- `Separator` / `DEFAULT_SEPARATOR := '-'` de `Configure_Representation` (enumerations.ads:776-783) : remplace `_`
  dans le libellé dérivé (`Dry_Run` → `dry-run`).
Options Short_Name : (a) sous-type de Character à prédicat statique = domaine du lexer + NUL (refus à la
déclaration, prouvable ; aucun changement de lexer) ; (b) un code point Unicode (clap `char`, optparse `Char`) :
change le lexer et la recherche de valeur attachée (U5c), +1-2 j ; (c) Character sans prédicat (statu quo).
Options Separator : (a) Character ASCII ; (b) UTF_8_String d'exactement un code point
(Pre `Separator'Length > 0 and then Sequence_Width_At (Separator, 0) = Separator'Length`, précédent U4
`Repeat_Plain`) ; (c) UTF_8_String quelconque non vide.
Recommandation : Short_Name (a), Separator (b). Avis aveugle Astra : identique (consensus). Références : clap
char pour nom court et délimiteur ; commander regex 1 caractère ; cliffy/picocli séparateur chaîne.
Sans réponse : les sites restent sur Character_Type (anystrings) ; le reste du lot avance.

## Q-U5a-2 (2026-12-11) — doublon d'accesseurs de `Value_Vector` (liste de valeurs d'une option chaîne)
`Strings.Value_Vectors` (public, strings.ads:120-157) a `Element`/`First_Element`/`Append` (String_Type) et
`Text_At`/`First_Text`/`Append_Text` (UTF_8_String, venus de l'arène 1b0f4f48). Après migration les deux paires ont
le même profil ; pas de shim en pré-release. Exemples (env_mapping, command_shortcuts) utilisent `Element`.
Options : (a) garder Element/First_Element/Append (convention Ada.Containers), supprimer les Text_* de la façade ;
(b) garder Text_*, supprimer Element… ; (c) garder les deux (refusé : doublon). Recommandation (a) ; Astra (a),
consensus. Interne `Stored_String_Vectors` inchangé.

## Q-U5a-3 (2026-12-11) — construire une liste de valeurs chaîne par défaut (`From_Array`)
`Value_Vectors.From_Array (Items : String_Type_Array)` (strings.ads:156 ; type dans arguments.ads:144) sert aux
défauts multi-valeurs : `Defaults => From_Array ([To_String_Type ("*.tmp"), To_String_Type ("*.bak")])`
(exemple doc_producer_demo_args.ads:232). Ada interdit un tableau de `UTF_8_String` de longueurs différentes.
Options : (a) opérateur `"&" (Left : Value_Vector; Right : UTF_8_String) return Value_Vector` + `Empty` :
`Defaults => Empty & "*.tmp" & "*.bak"` — SPARK simple, petit coût ; (b) aspect Ada 2022 `Aggregate`
(`Defaults => ["*.tmp", "*.bak"]`) — le plus lisible, mais GNATprove exige l'annotation Container_Aggregates,
interdite (ADR-0003) → à éviter dans une spec SPARK ; (c) tableau de holders (`Aclida.UTF_8.Holders`, repli ADR §3,
inexistant, à créer dans common) ; (d) supprimer From_Array, construction par `Append` seulement (verbeux dans une
déclaration). Recommandation (a). Astra a relevé le problème (« construction directe du vecteur opaque »), sans
choisir de forme : consensus sur le retrait du tableau, forme non arbitrée. Sans réponse : site gelé.

## Réponses humaines (2026-12-11, relayées par le parent ; numérotation du parent entre parenthèses)
- A-U5a-1 (parent Q-U5a-1, Short_Name) : **(b) code point Unicode**, comme clap/optparse. DIVERGENCE avec la
  recommandation orchestrateur (a) et avec Astra (a). Lexer et recherche de valeur attachée accepteront un nom
  court non ASCII (+1-2 j, prévu U5c). Avant de coder : plan.md doit fixer (1) type exact (nom, unité de base,
  valeur « pas de nom court ») et domaine (prédicat) ; (2) l'état transitoire U5a→U5c (nom non ASCII déclarable
  mais non reconnu). Revue aveugle Astra sur (1)(2), puis question pour tout point non décidé (nom public, domaine).
- A-U5a-2 (parent Q-U5a-2, Separator) : **(b)** UTF_8_String d'exactement un code point, Pre (consensus).
- A-U5a-3 (parent Q-U5a-3 = ma Q-U5a-2, accesseurs) : **(a)** garder Element/First_Element/Append ; Text_* hors
  façade publique (consensus).
- A-U5a-4 (parent Q-U5a-4 = ma Q-U5a-3, défauts) : **(a)** opérateur `"&" (Value_Vector, UTF_8_String)` + `Empty` ;
  From_Array retiré.
- Consignes : régulariser O-U5a-3 par revue aveugle Terra ; Text_Seam.Message_Text (borné MAX_INPUT_LENGTH)
  remplacé par une conversion sans perte pour toute donnée utilisateur (valeur, description, nom) + test de seuil.

## Q-U5a-5 (2026-12-11) — type public du nom court d'option en code point (suite de A-U5a-1)
Contexte : lot U5a d'Aclida (migration UTF-8 des génériques typés `aclida-cli-types-*`). Décidé (A-U5a-1) : le nom
court (`Short_Name => 'v'` dans les fabriques Create_Option…, aujourd'hui `Character` 1 octet, NUL = « pas de nom
court ») devient un code point Unicode, `-é` devant être déclarable et reconnu. Reste le type exact.
- (a) Sous-type de `Wide_Wide_Character` (revue aveugle Astra). Paquet neuf `Aclida.CLI.Short_Names` :
  `Optional_Short_Name` (scalaire admis ou `No_Short` = `Wide_Wide_Character'Val (0)`) pour fabriques/champs/getters,
  `Short_Name` (sans sentinelle) pour recherches/alias/jetons (évite qu'une recherche de NUL trouve une option sans
  nom court ; command-options.ads:83,202,590). Champ de taille fixe, égalité directe, `Short_Name => 'v'` inchangé.
  Non ASCII : `'é'` exige -gnatW8 côté utilisateur (sinon erreur de compilation, pas de silence) ; forme portable
  `Wide_Wide_Character'Val (16#E9#)`.
- (b) `UTF_8_String` d'exactement un code point (position initiale orchestrateur, même contrat que Separator) :
  `"é"` marche sans switch (convention ADR-0045), mais champ de taille variable dans les enregistrements
  (arguments, command-options, arène) → stockage borné/privé à ajouter, égalité sur chaînes ; `"v"` au lieu de `'v'`
  dans tous les appels (tests, exemples, docs).
Recommandation : (a) avec les noms ci-dessus. DIVERGENCE : orchestrateur initialement (b), rallié à (a) pour le
stockage fixe et la simplicité de preuve.

## Q-U5a-6 (2026-12-11) — domaine admis pour un nom court
Aujourd'hui (lexer.ads:119-120, llr_8_parse.22) : ASCII `'!'..'~'` sauf `- : ;` (`=` admis : `-=` désigne l'option
`=`, test lexer_tests.adb:1163).
- (a) ASCII actuel inchangé + hors ASCII les catégories Unicode L, N, P, S (lettres, nombres, ponctuation,
  symboles), moins Default_Ignorable_Code_Point et U+FFFD ; exclut contrôles, espaces, marques combinantes isolées,
  ZWJ/format, substituts, non-caractères, non assignés, usage privé. Égalité exacte, sensible à la casse, sans
  normalisation. Table d'intervalles générée depuis l'UCD 18.0.0 déjà versionnée (tools/ucd) ; fonction totale
  `Is_Short_Name` partagée par le prédicat et le lexer (prouvable). Coût : générateur + table (~0,5-1 j), amender
  llr_8_parse.22. (Astra)
- (b) Critère de largeur d'affichage ≥ 1 via umwi, hors espaces/contrôles/`- : ;` (position initiale orchestrateur) :
  mélange rendu et lexique ; umwi mesure des grappes, pas des scalaires.
- (c) Minimal : tout scalaire sauf contrôles, espace ASCII, `- : ;`, substituts (prédicat statique simple) ; laisse
  passer ZWJ, marques combinantes, U+FFFD (un octet invalide remplacé pourrait activer une option).
Recommandation (a). Divergence initiale (b), ralliement à (a).

## Q-U5a-7 (2026-12-11) — état transitoire entre U5a et U5c (lexer non ASCII prévu en U5c)
Problème : si U5a expose le nouveau type, `-é` devient déclarable alors que Arguments stocke encore un `Character`
(jusqu'à U5b) et que le lexer ne reconnaît que l'ASCII (jusqu'à U5c) → nom tronqué ou option silencieusement
inutilisable entre deux merges.
- (a) U5a ne touche PAS aux paramètres Short_Name (restent `Character_Type`) ; une bascule atomique ultérieure
  (commit transversal en U5c, avec le stockage U5b) change ensemble type, stockage, lexer, recherche de valeur
  attachée, aide/IR. Aucun contrat transitoire. (Astra)
- (b) Type final dès U5a, domaine temporairement restreint à l'ASCII reconnu (prédicat transitoire), élargi en U5c :
  contrat public transitoire + seconde migration des contrats. (position initiale orchestrateur)
- (c) Branches empilées U5a+U5b+U5c intégrées ensemble : pas de transitoire, intégration plus tardive, conflits U5d.
- (d) Avancer stockage Arguments + lexer dans U5a : empiète sur U5b/U5c, lexer = première unité Gold.
Recommandation (a). Divergence initiale (b), ralliement à (a).
Défaut repéré par Astra, hors U5a (pour U5c) : Assign_Locations réutilise une position en code points pour lire `=`
par indice d'octet (lexer.adb:345, 436, 636). Tests de bascule proposés : `-é`, scalaire hors BMP, `-aé`,
`-é=été`, alias, `-=`, octets bruts, aide, IR.
Sans réponse : sites Short_Name gelés (comme (a)) ; le reste du lot avance.
