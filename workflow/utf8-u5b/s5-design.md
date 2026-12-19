# utf8-u5b — S5 : forme de la migration de Validation

Décision : O-U5b-24 (consensus, report.md § c). Questions ouvertes : Q-U5b-35 (points 1 et 2 ci-dessous, arbitrages 1 et 2).


Migrer S5 par FAMILLES DE PROFILS : changer le résultat d'une primitive abstraite oblige à adapter dans le même
sous-lot ses redéfinitions (types contraints, tests compris). Séparer Condition_Interface de ses implémentations
laisserait un état non compilable. (plan.md:27, aclida-cli-validation-condition_interface.ads:180,
aclida_command_serialization_aclida2_tests.adb:1942)

Surface : 19 fichiers Validation ; consommateurs hors famille : 19 src, 6 exemples, 20 tests CLI, 1 docgen (with
directs). Docgen construit une règle avec des handles. Visiteurs de sérialisation, témoins, commande racine : plus
d'attention ; pour ces clients, adaptations de profils et d'accès seulement. AdaSAT, noms courts, parseur, formats de
sortie : périmètre inchangé. (aclida_docgen-command.adb:172, aclida-cli-command-serialization.adb:1808,
aclida-cli-rule_witnesses.adb:114)

| Surface | Forme proposée |
|---|---|
| Descriptions | `Description` reste privée. Comparaisons, intervalles, listes, contraintes de longueur/caractères et `Fail` prennent du `UTF_8_String`. Callbacks de visite alignés. Scalaires des nœuds en `Stored_String`. Vecteurs de handles gardés. `Value_Vectors` : vecteur UTF-8 PRIVÉ sans plafond configuré, lecture et ajout typés (précédent des chaînes contraintes ; le vecteur commun impose un discriminant de capacité). (descriptions.ads:88, :109, :165, :198 ; types-constrained-strings.ads:119 ; containers-string_vectors.ads:43) |
| Interfaces, conditions, effets | `Argument_Value_Function`, les deux `To_String`, `Get_Primary_Option_Name`, `Rule_Text`, `Fail_With_Message` et le formel générique `Image` en UTF-8 ; `Effect_Interface` partage le callback de valeur ; redéfinitions et paramètres effectifs des génériques migrés ensemble ; `Fail_Effect.Custom_Message` privé. (condition_interface.ads:72, effect_interface.ads:83, concrete_conditions.adb:530, concrete_effects.ads:291, typed_constraints.ads:55, types-constrained-integers.adb:1089) |
| Règles et façades | `Rule`, `With_Id`, `With_Message` et renommages en UTF-8. `Condition`, `Effect`, `Severity`, `Origin`, `Members` accessibles ; composant privé regroupant les deux textes + getters `Id_Of`, `Message_Of`. Égalité publique sur les sept valeurs, valeurs par défaut et sens du message vide préservés. `Typed_Relationships` manipule des handles. (typed_rules.ads:109, typed_rules.adb:32, constraints.ads:112, typed_relationships.ads:60) |
| Validation | `Validation_Failure`, `Add_Error (Message)`, `Get_All_Errors`, callback, chaîne, `Apply`, validateurs, fabrique de motif ; motif en `Stored_String` ; `String_Error` a déjà son getter UTF-8. Jointure LF, longueurs en points de code, glob (`?` = un scalaire, casse repliée en ASCII) préservés. (validation.ads:75, :137, :251, :292 ; validation.adb:107, :264, :349 ; errors.ads:42) |

Bornes et preuve : noms/libellés issus d'Arguments déjà UTF-8 ; traduction, image ou callback ancien à la frontière →
`Text_Seam.Message_Text_Of` (A-U5b-23). La validité UTF-8 ne borne ni la somme des messages joints ni une
concaténation récursive : établir séparément longueur représentable et indices (notamment `V_Len + 1` du glob).
(arguments.ads:1646, :1680 ; text_seam.ads:76, :113 ; validation.adb:107, :377)

Arbitrages signalés :
1. Dépassement : chaîne et agrégat REFUSENT déjà l'élément excédentaire et exposent `Is_Truncated` ; tests l'exigent ;
   capacités configurables (défaut 16 et 32, alire.toml:29). Distinguer la collecte interne de `Validate_All` (peut
   produire plus d'erreurs que de places) ; une Pre sur chaque ajout interne ne découle pas des configurations.
   (validation.adb:54, :143, :196 ; aclida_validation_tests.adb:154, :305)
2. Primitive obsolescente : supprimer `Get_Referenced_Arguments` et `String_Type_Array` APRÈS ACCORD ; les garder
   exige un résultat vectoriel UTF-8 ordonné. Garder `Get_Primary_Option_Name` (utilisé par `Rule_Text`).
   (effect_interface.ads:143 ; aclida_concrete_conditions_effects_tests.adb:629 ; condition_interface.ads:184)
3. Construction externe : composant texte privé de `Typed_Rule` et opérations publiques conservées de `Value_Vectors`
   (agrégation/itération des applications). A9 fixe le stockage privé. (ADR-0045:219 ; typed_rules.ads:112 ;
   descriptions.ads:88)

Découpage Haiku (≤ ~40 fichiers, clients directs inclus) : S5a descriptions, vecteur, visiteurs ; S5b callback de
valeur et `Image` avec instances ; S5c primitives de rendu, conditions et effets concrets (si > plafond : rendu des
conditions / des effets séparés) ; S5d règle, relations, façades, lecteurs ; S5e validateurs simples, agrégats,
capacités. Estimation sur lecture, sans build ni preuve.
