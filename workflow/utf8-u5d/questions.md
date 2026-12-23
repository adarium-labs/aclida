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

## Q-U5d-P1-1 (2026-12-23) — comptage des points de code de `Pad_Right` en `UTF_8_String`

**Lot et but.** U5d, sous-lot P1a (`Aclida.CLI.Help.Layout`, spec + corps). But : `Pad_Right` prend et rend un
`UTF_8_String` au lieu de `String_Type`, sans changer son unité (points de code).

**Comportement actuel, avec exemple.** `Pad_Right (Text, Width)` ajoute des espaces jusqu'à `Width` points de code.
Contrat : `Pre => Code_Point_Length (Text) <= Width`, `Post => Code_Point_Length (Pad_Right'Result) = Width`.
Exemple : `Pad_Right ("é", 3)` = `"é  "` (un point de code, deux octets, puis deux espaces). Aujourd'hui
`Code_Point_Length` vient d'anystrings, qui prend un `String_Type`. Il faut une fonction équivalente, SPARK,
sur un `UTF_8_String`.

**Ce que j'ai vérifié.**
- `Aclida.UTF_8` (public) : seulement `Octet_At`, `Sequence_Width_At`, `Is_Covered`, `Is_Well_Formed`. Pas de compte
  de points de code.
- `Aclida.UTF_8_Walk.Steps_To` : compte de points de code, mais `Ghost` ; inutilisable à l'exécution.
- `Aclida.UTF_8_Decoding.Decode` : privé ; décode vers U+FFFD, pas un compte.
- `Aclida.UTF_8.Case_Mapping.Decode_Run (Run) return Wide_Wide_String` : public, SPARK. Son contrat écrit ne donne
  une décodification exacte que sur des séquences canoniques ; son rôle documenté est la mise en casse.
- `Aclida.UTF_8.Vendored_SPARKlib.Unicode.UTF_8.Code_Point_Length` : public, SPARK, exact. Mais
  `Aclida.UTF_8.SPARKlib_Bridge` déclare être « le seul unit Aclida qui nomme le paquet vendorisé », et ADR-0045 §8
  veut que les clients passent par des opérations en `UTF_8_String`. L'appeler depuis `Aclida.CLI` contourne cette
  règle.

**Options.**
- **A.** Ajouter dans `libs/common` une fonction publique `Aclida.UTF_8.Code_Point_Count (S : UTF_8_String)`, SPARK,
  prouvée par le bridge (Pre : bien formé). Coût : nouvelle API publique de `libs/common` et preuve à faire. Réversible
  tant qu'aucune version n'est publiée. Le plus propre, mais ce n'est pas une décision mécanique.
- **B.** `Aclida.UTF_8.Case_Mapping.Decode_Run (Text)'Length`, sans nouvelle API. Coût : pas de preuve neuve, mais un
  appel détourné d'un outil de mise en casse, et la correction dépend d'un fait à vérifier : tout `UTF_8_String`
  est-il composé de séquences canoniques (pas d'overlong, pas de substitut) ? Si oui, le compte est exact. Si non,
  B est faux pour `Pad_Right`.
- **C.** Garder `Pad_Right` en `String_Type` avec conversions aux bornes. Coût : viole la règle « plus de `String_Type` »
  dans l'unité. Non recommandé.
- **D.** Vendorisé direct depuis `Aclida.CLI` : rejeté (viole ADR-0045 §8).

**Recommandation.** B si la vérification de canonicité tient (l'appelant de `Pad_Right` n'a qu'à compter), sinon A.
Je ne fais ni l'un ni l'autre sans réponse.

**Sans réponse.** P1a est bloqué (Layout ne compile pas sans `Pad_Right`). P1b et P1c, qui appellent `Word_Wrap` et
`Hanging_Wrap` de Layout, sont bloqués dans cet ordre. Aucun fichier source n'est modifié. P2 à P5 ne sont pas
affectés.

**Complément (2026-12-23, après la consigne « chercher dans tous les enfants publics »).** Enfants publics de
`Aclida.UTF_8` (libs/common/src, non `private package`) : `Case_Mapping`, `Simple_Case`, `Substitution`, `Validation`,
`WTF_8`, `UCD_Case_Tables`, `Vendored_SPARKlib.Unicode` (et `.Models`, `.UTF_8`), `UTF_8_Decoded.Properties`,
`UTF_8_Walk.Lemmas`. Aucune fonction ne renvoie un compte de points de code exécutable sur `UTF_8_String` :
`Validation.Validate` renvoie seulement l'erreur ou non ; `Simple_Case.Mapped_Code_Points` opère sur
`Wide_Wide_String` pour la mise en casse ; `Substitution.Maximal_Subpart_Length` et `Steps_To` ne comptent pas
des points de code exécutables. La question reste donc ouverte : A (nouvelle API publique), B (`Decode_Run`, sous
réserve de la canonicité), ou autre.
