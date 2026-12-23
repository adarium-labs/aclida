# utf8-u5d — questions (ajout seul)

## Q-U5d-1 (2026-12-22) — forme des sorties texte des procédures `Try_*` des raccourcis

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d : passage des unités help, completion, sérialisation
et raccourcis de `libs/cli` du type de chaîne `String_Type` (Unbounded_String) au type `UTF_8_String` (sous-type de
`String` garanti UTF-8, ADR-0045). Sous-lot P2 : raccourcis (`Aclida.CLI.Shortcuts`, `.Handle`, `.Handle.Callbacks`).

**Comportement actuel.** La spec publique `aclida-cli-shortcuts-handle-callbacks.ads:45-72` expose trois procédures
qui appellent le fournisseur de raccourcis de l'utilisateur et capturent ses exceptions (ADR-0042 couche 7 : erreurs
comme valeurs). Elles rendent du texte par paramètres `out String_Type` :
`Try_Lookup (Item, Token, Result, Raised, Exception_Name, Exception_Message)`,
`Try_Name (Item, Result, Raised, Exception_Name, Exception_Message)` (Result = nom du fournisseur),
`Try_List (Item, Result, Raised, Exception_Name, Exception_Message)`.
Ce sont des procédures, pas des fonctions, car elles exécutent du code utilisateur (`Global => In_Out World`,
interdit à une fonction SPARK). Appelants : sérialisation du dump IR, root_command (expansion), tests.

**Problème.** `String_Type` disparaît. Un `out UTF_8_String` est légal mais garde les bornes de la variable de
l'appelant : l'appelant ne connaît pas d'avance la longueur du nom ou du message d'exception, donc l'affectation
peut échouer (erreur à l'exécution, contraire à AoRTE). Il faut une autre forme publique pour ces 3 × 2 sorties
d'exception et le nom de `Try_Name`. Le reste du sous-lot est mécanique (types déjà privés, profils en UTF-8).

**Déjà décidé, ne se rouvre pas.** ADR-0045 A9 : pas de stockage texte visible, lecture en `UTF_8_String`.
Procédures conservées (pas de fonctions). Exceptions toujours capturées et rendues comme valeurs.

**Options.**
- **A (recommandée).** Un type privé `Callback_Text` déclaré dans `Shortcuts.Handle.Callbacks`, avec une seule
  fonction de lecture `Value (T) return UTF_8_String` ; il remplace un par un `Exception_Name`, `Exception_Message`
  et le `Result` de `Try_Name`. Noms, ordre et modes des paramètres inchangés ; `Raised : out Boolean`,
  `Lookup_Result` et `Entries` inchangés. Appelant : `declare Name : Callback_Text; … Try_Name (H, Name, …);
  … Value (Name)`. Coût : faible (1 type, 1 fonction ; ~3 appelants de production, tests shortcuts, 2 exemples).
  Réversible tant qu'aucune version n'est publiée.
- **B.** Un seul `out` d'un type privé `Call_Outcome` qui regroupe `Raised`, le nom et le message d'exception (et le
  nom pour `Try_Name`), avec accesseurs `Raised (O)`, `Exception_Name_Of (O)`, `Exception_Message_Of (O)`,
  `Name_Of (O)`. Profils raccourcis, mais sens des paramètres changé (regroupement) ; plus de réécriture aux sites
  d'appel. Coût : moyen. Réversible.
- **C.** `out UTF_8_String` brut : rejetée (échec d'affectation possible sur longueur inconnue, non AoRTE).

**Avis.** Orchestrateur : B au départ (regroupement, vu comme conséquence d'A9). Avis Codex Astra aveugle
(7b9162e7) : A, et la forme demande une validation humaine car A9 ne prescrit pas de regrouper des paramètres
indépendants. Je me rallie à A. Divergence initiale → question obligatoire.

**Sans réponse.** Seul le sous-lot P2 (raccourcis) attend ; P1 (help layout/rendu), P3 (shells de completion),
P4 (sérialisation IR) et P5 continuent. P2 démarre sur A dès la réponse.

**A-U5d-1 (humain via parent, 2026-12-23) : option A.** Type privé `Callback_Text` + `Value (T) return UTF_8_String`,
remplace un par un Exception_Name, Exception_Message et le Result de Try_Name ; noms/ordre/modes inchangés ; Raised,
Lookup_Result, Entries inchangés. P2 peut démarrer.
