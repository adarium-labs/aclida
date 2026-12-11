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
