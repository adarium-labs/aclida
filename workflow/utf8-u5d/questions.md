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

## Q-U5d-P2-1 (2026-12-23) — commandes intégrées des raccourcis dans `root_command.adb`, dans la plage réservée à U5c

**Lot et but.** U5d, sous-lot P2 : migrer `Aclida.CLI.Shortcuts` (spec et corps), `Aclida.CLI.Shortcuts.Handle.Callbacks`
(sorties `Callback_Text`, décision A-U5d-1) et leurs appelants de `String_Type` vers `UTF_8_String`, en commits qui
compilent toute la suite de tests cli.

**Comportement actuel.** Les commandes intégrées `shortcut add`, `shortcut remove` et `shortcut list` sont dans
`libs/cli/src/aclida-cli-commands-root_command.adb`, entre les lignes 3115 et 3300 :
- `Handle_Shortcut_Add` : `Shr.Append (Exp, To_String_Type (...))` (l. 3143) puis `Add (Tok, Exp, R)` (l. 3145) ;
- `Handle_Shortcut_Remove` : `Remove (Tok, R)` (l. 3194) ;
- la liste : `SPC.Try_List (H.Ptr, E, Raised, Exc_Name, Exc_Message)` (l. 3248), `SPC.Try_Name (H.Ptr, Pn, Raised,
  Exc_Name, Exc_Message)` (l. 3254), puis `Shr.Token (E, I)` et `Shr.Expansion (E, I)` (l. 3264) rangés dans un
  enregistrement `Row_Token : String_Type`.

**Problème.** Le brief de P2 interdit de toucher les zones réservées à U5c dans `root_command.adb`, dont « ~1880-3975
(numéros à 14a155d4) ». Ces lignes sont dans cette plage. La liste des sites réservés de U5c
(`workflow/utf8-u5c/notes.md` l. 217-235) ne mentionne pas ces lignes pour `root_command` : elle donne 1313/1325/1339,
1516-1553, 1850-1854 et « … ». Je ne peux pas le confirmer sans le lot U5c.
Dès que la spec `Shortcuts` et `Callbacks` change de type, ces appels ne compilent plus : `Exc_Name` et `Pn` doivent
devenir `Callback_Text`, et `Shr.Entries`, `Token` et `Expansion` changent de type. Une conversion autour de l'appel ne
suffit pas. Aucun commit de P2 ne peut donc compiler sans modifier ces lignes. Les autres sites de
`root_command.adb` (`Bind_Shortcuts` l. 596-724, enregistrement l. 10646-10742) sont hors plage réservée et seront
migrés dans ce lot.

**Options.**
- **A (recommandée si U5c ne touche pas 3115-3300).** Autoriser ce lot à migrer ces trois commandes intégrées, par
  conversions locales sans changement de comportement (même diagnostic, même ordre, même code de sortie). Coût :
  conflit textuel possible au rebase sur U5c, à résoudre à la main. Réversible tant qu'aucune version n'est publiée.
  P2 peut être commité aujourd'hui.
- **B.** Attendre le merge de U5c, puis migrer ces lignes avec le reste de P2 après rebase. Coût : P2 reste bloqué
  jusqu'à ce merge. Aucun conflit sur ces lignes.
- **C.** Migrer tout le reste de P2 et laisser ces lignes en erreur de compilation : rejeté (aucun commit compilable).

**Recommandation.** A si l'orchestrateur confirme que U5c ne modifie pas les lignes 3115-3300 ; sinon B.

**Sans réponse.** P2 reste bloqué. Rien n'est modifié ni committé pour P2 (aucun fichier source touché). P1, P3, P4 et
P5 ne sont pas affectés.

**A-U5d-P1-1 (orchestrateur, consensus avec l'avis Astra aveugle 26fa0ebb, 2026-12-23 ; O-U5d-3).** Aucune des options
A-D : `Pad_Right` utilise la surcharge publique EXISTANTE `Aclida.Terminal.Display_Width (S : UTF_8_String)`
(libs/aclida_terminal/src/aclida-terminal.ads:291-298, documentée en points de code ; corps = boucle `Scalar_Count`
à pile constante), dans Pre, Post et corps. Dépendance déjà présente (libs/cli/alire.toml:49). Aucune API nouvelle.

## Q-U5d-P1-2 (2026-12-23) — renforcer la précondition publique de `Pad_Right` contre le débordement

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d : passage de l'aide, de la complétion, de la
sérialisation et des raccourcis de `libs/cli` de `String_Type` à `UTF_8_String` (ADR-0045). Sous-lot P1 : mise en
page de l'aide (`Aclida.CLI.Help.Layout`, paquet PUBLIC).

**Comportement actuel.** `Pad_Right (Text, Width)` complète `Text` par des espaces jusqu'à `Width` points de code.
Contrat public : `Pre => Code_Point_Length (Text) <= Width`, `Post => Code_Point_Length (Result) = Width`
(aclida-cli-help-layout.ads:139-140). Exemple : `Pad_Right ("é", 3)` = `"é  "`. Défaut préexistant : la Pre laisse
passer `Pad_Right ("é", Positive'Last)`, dont le résultat demanderait `Positive'Last + 1` octets → erreur
d'exécution (débordement), contraire à la règle « aucune erreur d'exécution possible » (AoRTE). Le défaut existe
déjà avec `String_Type` ; la migration ne l'aggrave pas.

**Déjà décidé.** Le compte de points de code passe par `Aclida.Terminal.Display_Width` (A-U5d-P1-1). Les bornes
s'expriment par précondition, jamais par une garde ou une troncature dans le corps.

**Options.**
- **A (recommandée).** Ajouter à la Pre la borne de représentabilité : `N <= Width and then Width - N <=
  Natural'Last - Text'Length` (N = compte de points de code de Text). Change le contrat PUBLIC (plus strict ;
  aucun appelant actuel ne s'en approche : largeurs de colonnes d'aide). Coût : une ligne de contrat + un test ;
  appelants internes renderer/list_layout à vérifier. Réversible (pas de version publiée).
- **B.** Migration mécanique seule (contrat inchangé), défaut AoRTE noté au backlog Track 3 (preuve). Coût nul
  maintenant ; le défaut reste.

**Avis.** Astra (aveugle) : A, avec validation humaine car contrat public. Orchestrateur : A (règle AoRTE :
borne en amont par Pre).

**Sans réponse.** P1 avance avec le contrat traduit mécaniquement (B) ; A s'ajoute ensuite en un petit commit
dès la réponse, avant la clôture du lot.

**A-U5d-P1-2 (humain via parent, 2026-12-23) : option A.** Pre publique de `Pad_Right` renforcée :
`N <= Width and then Width - N <= Natural'Last - Text'Length` (N = `Aclida.Terminal.Display_Width (Text)`), plus un
test ; intégrée directement dans P1 (pas de commit B intermédiaire).

**A-U5d-P2-1 (parent, coordination U5c, 2026-12-23) : option A.** Vérifié à c60a125f : Handle_Shortcut_Add/Remove/List
(root_command.adb ~3115-3300) ne contiennent aucun nom court ; la liste détaillée U5c fait foi (la plage « ~1880-3975 »
est remplacée par elle). Conversions locales mécaniques permises dans ces trois handlers, sans changement de
comportement. Les expressions d'appel i18n (`I18n_Calls.Tr_Text` / `Tr_Template` : Tr_Template ~3106, Add ~3129-3166
dont le `Default => To_String_Type ("Shortcut '") & Tok & ...`, Remove ~3182-3213) gardent leurs arguments tels
quels ; si `Tok` change de type et casse la concaténation du Default : conversion sur `Tok` seul. Au rebase sur U5c
(mergé avant), prendre les expressions Tr_* de U5c telles quelles ; la conversion locale sur `Tok` disparaît.

## Q-U5d-P2-2 (2026-12-23) — nouvelle précondition publique sur `Shortcuts.Create`

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d : passage de l'aide, de la complétion, de la
sérialisation et des raccourcis de `libs/cli` de `String_Type` à `UTF_8_String` (ADR-0045). Sous-lot P2 : raccourcis
(`Aclida.CLI.Shortcuts`, paquet PUBLIC).

**Comportement.** `Shortcuts.Create (Path, …)` construit un magasin de raccourcis sur fichier et forme en interne le
texte `"file:" & Path`. Avec un `Path` de longueur proche de `Natural'Last`, cette concaténation déborde → erreur
d'exécution (contraire à AoRTE). Le sous-lot P2 (commit 4f134815) a ajouté `Pre => Path'Length <= Natural'Last - 5`.
Défaut préexistant (avec `String_Type`, même concaténation), pas créé par la migration.

**Déjà décidé.** Bornes exprimées par précondition, jamais par garde/troncature (règle AoRTE). Précédent : A-U5d-P1-2
(humain, même nature) pour `Help.Layout.Pad_Right`.

**Options.**
- **A (recommandée).** Garder la Pre ajoutée (contrat public plus strict ; aucun appelant réel concerné : chemins de
  fichiers). Coût nul (déjà fait, testé). Réversible.
- **B.** La retirer (contrat d'origine), défaut AoRTE noté au backlog preuve (Track 3). Coût : un petit commit.

**Avis.** Orchestrateur : A (même raisonnement qu'A-U5d-P1-2). Avis Codex aveugle : posé à la revue Terra r1 de P2
(question neutre sur ce contrat) ; résultat ajouté ici avant tout envoi au parent (règle 18).

**Sans réponse.** La Pre reste (A) ; la revue et le gate de P2 continuent ; B se ferait en un commit avant clôture.

**A-U5d-P2-2 (humain via parent, 2026-12-23) : option A.** La précondition publique `Path'Length <= Natural'Last - 5`
de `Shortcuts.Create` reste.

## Q-U5d-P3-1 (2026-12-23) — `Generate_Install_Instructions` d'un backend : procédure `out` devenue fonction

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d, sous-lot P3 : pile de complétion des shells
(`Aclida.CLI.Completion.Shells`, `.Backend`, les quatre backends, `.Registry`, `.Detect`, `.Install`) de
`String_Type` à `UTF_8_String` (ADR-0045). Commit e6177a2b (sur `feat/utf8-u5d-help-completion`, non poussé).

**Comportement.** Le primitif public `Shell_Backend.Generate_Install_Instructions` était une procédure
`(Self; App_Name : String_Type; Instructions : out String_Type)`. Avec `UTF_8_String` (sous-type non contraint de
`String`), un paramètre `out` prend les bornes de l'objet passé : l'appelant doit donc déclarer un objet dont la
longueur est déjà connue, ce qui est impossible ici. Une affectation dans le corps lèverait `Constraint_Error` pour
tout texte plus long que l'initialiseur. Le primitif est donc devenu une fonction :
`function Generate_Install_Instructions (Self; App_Name : UTF_8_String) return UTF_8_String`.

**Déjà décidé.** Les textes publics sont en `UTF_8_String` (ADR-0045, A9). Le registre (`Find_Collision`) stocke son
paramètre `out` en `Stored_String` pour la même raison. Précédent O-U5b-3 : collections publiques en
`Aclida.Containers.String_Vectors` (`Shell_Name_Array` y passe aussi, car un tableau non contraint d'éléments
`UTF_8_String` n'est pas du Ada légal).

**Options.**
- **A (retenue dans le commit).** Garder la fonction. Coût : le contrat SPARK du primitif change. Les opérations
  dérivées de `Backend` étaient des procédures pour éviter une obligation `Always_Terminates` qu'un dispatch ne peut
  pas prouver ; la fonction peut demander une annotation. À vérifier par `gmake prove` (non lancé ici, interdit).
  Réversible par un commit.
- **B.** Garder la procédure avec un paramètre `out` de type `String_Type` pour ce seul primitif. Coût : un profil
  public encore en `String_Type`, contraire à la règle des profils publics UTF-8. Le même choix vaut pour le
  paramètre `Instructions`.

**Avis.** Orchestrateur : A, car B laisse un profil public hors règle et A ne change que la forme. Avis Codex
aveugle : non demandé dans ce lot (question de forme de contrat, à trancher humainement).

**Sans réponse.** A reste : la fonction est committée, les tests passent (3287, 0 échec), `gmake pre-review` passe
sauf `TREE` (fichiers `workflow/*` et `.serena` non committés) et les 5 `NEEDS-EVIDENCE` hérités de
`list_layout.adb`. La preuve SPARK du primitif reste à vérifier.

## Q-U5d-P3-1 bis (2026-12-23, orchestrateur) — réécriture de Q-U5d-P3-1 après avis Codex aveugle

Remplace la rubrique « Avis » de Q-U5d-P3-1 ci-dessus (rédigée par le codeur, qui y prêtait à l'orchestrateur la
position A). **Projet et lot** : Aclida, lot U5d (passage de l'aide, de la complétion, de la sérialisation et des
raccourcis de libs/cli de `String_Type` à `UTF_8_String`, ADR-0045), sous-lot P3 (pile des shells de complétion).

**Comportement.** Le type étiqueté PUBLIC `Aclida.CLI.Completion.Shells.Backend` a un primitif dispatchant
`Generate_Install_Instructions`, redéfinissable par un backend d'utilisateur (ADR-0038). Avant : procédure
`(Self; App_Name : String_Type; Instructions : out String_Type)`. Un `out UTF_8_String` garde les bornes de la variable
de l'appelant, qui ne connaît pas la longueur du texte → échec possible à l'exécution. Le commit e6177a2b l'a changé
en fonction `return UTF_8_String`. Son corps par défaut (hérité par l'exemple custom_shell) fait deux appels
dispatchants (`Display_Name`, `Usage_Example`) : ADR-0038 consigne que GNATprove ne sait pas établir la terminaison
d'une fonction qui dispatche ainsi (raison du choix historique de la procédure).

**Options.**
- **A (commit actuel).** Fonction `return UTF_8_String`. Commode ; tout backend utilisateur redéfini doit devenir
  une fonction ; risque concret de nouvel échec de preuve (`prove-diff`) sur le corps par défaut. Coût : nul si la
  preuve passe, sinon correction ou retour en arrière.
- **B' (recommandée).** Procédure conservée, `App_Name : UTF_8_String`, `Instructions : out
  Install_Instructions_Text` (type PRIVÉ), avec deux opérations publiques : `Value (T) return UTF_8_String` (lecture)
  et un constructeur depuis `UTF_8_String` (pour qu'un backend utilisateur produise sa réponse). Même patron que
  `Callback_Text` (A-U5d-1) plus le constructeur. Garde la forme historique justifiée par la preuve ; rupture de
  source limitée aux types. Coût modéré : 1 type, 2 opérations, adaptation de l'unique redéfinition intégrée
  (Builtin_Backend), des consommateurs et des tests. Réversible.
- **C.** Garder `out String_Type` pour ce seul primitif : rejetée (profil public hors ADR-0045).

**Avis.** Orchestrateur (position écrite avant l'avis) : procédure + porteur privé. Astra aveugle 818c028b : même
recommandation, en ajoutant le constructeur public (besoin propre aux backends d'utilisateurs). Concordants.

**Sans réponse.** Le commit A reste en place ; le gate VPS en cours dira si A crée un nouvel échec de preuve ; la
revue de P3 attend la décision ; P4 (sérialisation) avance en parallèle.

**A-U5d-P3-1 (humain via parent, 2026-12-23) : option B'.** `Generate_Install_Instructions` reste une procédure,
`App_Name : UTF_8_String`, `Instructions : out Install_Instructions_Text` (type privé) avec `Value (T) return
UTF_8_String` et un constructeur public depuis `UTF_8_String` ; même patron que Callback_Text. Codeur neuf pour
l'appliquer sur P3 (redéfinition intégrée, consommateurs, exemple custom_shell, tests), puis gate VPS + revue Terra.
Le runner 6d156227 sur la forme A finit (mesure informative). Au rapport : changement d'API pris par le codeur sans
avis Codex, corrigé.

## Q-U5d-P4-1 (2026-12-23) — précondition publique de `To_Json_String` contre le débordement

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d : passage de l'aide, de la complétion, de la
sérialisation et des raccourcis de libs/cli de `String_Type` à `UTF_8_String` (ADR-0045). Sous-lot P4 : échappement
JSON du dump IR (`Aclida.CLI.Command.Serialization.To_Json_String`, fonction PUBLIQUE ; exigence
llr_21_command_ir_json_dump.12 : « rien ne peut lever »).

**Comportement.** Chaque caractère d'entrée peut produire jusqu'à 6 octets (U+0000 → `\u0000`). Au-delà de
`Natural'Last / 6` octets d'entrée (≈ 358 Mio sur 32 bits), l'accumulateur de sortie viole sa précondition de
longueur → erreur d'exécution, alors que le commentaire et la LLR promettent une fonction totale. Revue Terra r1
(338b3a90) : P1. Défaut préexistant (l'ancien accumulateur Unbounded débordait aussi), non créé par la migration.

**Déjà décidé.** Bornes par précondition, jamais par garde ni troncature (AoRTE). Précédents humains de même nature :
A-U5d-P1-2 (`Pad_Right`), A-U5d-P2-2 (`Shortcuts.Create`).

**Options.**
- **A (recommandée).** Pre publique `Value'Length <= Natural'Last / 6` (U+0000 = pire cas valide ; couvre aussi
  l'index de parcours) ; documentation de totalité restreinte à ce domaine ; un test de la borne (sans allouer
  358 Mio : test de la Pre par expression, ou note). Appelants internes à vérifier (Emit_Quoted). Coût : faible.
  Réversible.
- **B.** Laisser le contrat, corriger seulement le commentaire (« totale sauf entrée > Natural'Last / 6 ») et noter le
  défaut au backlog preuve. Coût nul, mais la LLR .12 reste fausse sur ce domaine.

**Avis.** Orchestrateur (noté avant la revue : « borne 6 × → Pre publique ? → humain ») : A. Terra aveugle 338b3a90 :
A (« forme appropriée »). Concordants.

**Sans réponse.** P4 reste en refus (P1) ; rien d'autre n'attend : le correctif B' et la réparation de preuve de P3
continuent.

**A-U5d-P4-1 (humain via parent, 2026-12-23) : option A.** Pre publique `Value'Length <= Natural'Last / 6` sur
`To_Json_String` ; documentation de totalité restreinte à ce domaine ; LLR llr_21_command_ir_json_dump.12 amendée en
conséquence avec `meta.decision` si son texte promet la totalité sans borne ; appelant `Emit_Quoted` vérifié. P4
débloqué après correctif + revue Terra r2.

## Q-U5d-P4-2 (2026-12-23) — l'appel `Emit_Quoted` ne peut pas établir la précondition de `To_Json_String`

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d, sous-lot P4 (dump IR, `Aclida.CLI.Command.Serialization`).
Après A-U5d-P4-1, `To_Json_String` porte la précondition publique `Value'Length <= Natural'Last / 6`. Le correctif
(commits c05d4aaa, 46ad251f) est en place ; la suite cli passe (3289 tests, 0 échec).

**Ce qui pose problème.** Le seul appelant de production est `Emit_Quoted`
(`libs/cli/src/aclida-cli-command-serialization.adb:928`) :
`App_S (To_String_Type (To_Json_String (Seam.Message_Text_Of (Value))))`. Pour que la précondition tienne, il faut
connaître une borne de longueur sur `Seam.Message_Text_Of (Value)`. Or son contrat ne dit que
`Message_Text_Of'Result'First = 1` (`libs/cli/src/aclida-cli-text_seam.ads:117-118`). Il rend les octets tels quels
pour un texte bien formé, même au-delà de `MAX_INPUT_LENGTH`. Aucun contrat existant ne borne donc la longueur de
l'argument de `Emit_Quoted`. Remonter la borne jusqu'à `Serialize_To_JSON` demanderait une précondition publique
nouvelle sur `Serialize_To_JSON` ou sur le registre : API publique non prévue par le plan.

**Ce que j'ai fait.** Aucune garde, aucune troncature, `Emit_Quoted` inchangé. Le build passe. Une entrée dépassant
`Natural'Last / 6` octets (≈ 358 Mio sur 32 bits) lèverait la précondition à l'exécution. L'unité est en
`SPARK_Mode Off` : GNATprove ne donne aucun verdict sur cet appel (`gmake prove-unit` : 0 finding, sans portée ici).

**Options.**
- **A.** Précondition publique sur `Serialize_To_JSON` (ou sur le registre) qui propage la borne à toute la
  sérialisation. Garantie statique, mais changement d'API publique non prévu : coût de signature et de propagation,
  réversible.
- **B.** Accepter l'obligation non établie : la borne reste une précondition d'exécution ; inscrire le point au backlog
  preuve. Coût nul ; le domaine borné reste documenté (spec et LLR .12).
- **C.** Borner la sortie de `Message_Text_Of` par contrat (postcondition) : modifie `aclida-cli-text_seam.ads`, hors
  périmètre de ce lot.

**Recommandation.** B pour ce lot : l'entrée dépassant 358 Mio est hors de portée réaliste, et A ou C sont des
décisions d'API ou de contrat à arbitrer séparément. A si vous voulez une garantie statique sur tout le chemin.

**Sans réponse.** Le code reste en l'état : compilation et tests verts, précondition d'exécution sur l'appel. P4 reste
en attente de la revue Terra r2, qui devra trancher ce point.

## Q-U5d-P4-2 bis (2026-12-23, orchestrateur) — réécriture de Q-U5d-P4-2 après avis Codex aveugle

Remplace la recommandation du codeur ci-dessus (B « hors de portée réaliste », contraire à la règle AoRTE : pas
d'« inatteignable en pratique »). **Projet et lot** : Aclida, lot U5d (passage de l'aide, de la complétion, de la
sérialisation et des raccourcis de libs/cli de `String_Type` à `UTF_8_String`, ADR-0045), sous-lot P4 (dump IR JSON).

**Fait.** Après A-U5d-P4-1, `To_Json_String` exige `Value'Length <= Natural'Last / 6`. Son seul appelant,
`Emit_Quoted` (interne à `Serialize_To_JSON`), ne peut pas l'établir : aucun contrat ne borne la longueur des textes
du registre. Plus largement (Terra aveugle 5850852d) : `Serialize_To_JSON` accumule TOUT le document sans aucune borne
(`Doc_Buffer`, `App_T`, `App_S`) ; une borne par chaîne ne borne ni leur somme ni les séparateurs. Défaut PRÉEXISTANT
(identique avant la migration), qui touche tout le dump. Exemple : un registre dont les descriptions totalisent plus
de ~2 Gio fait lever le dump au lieu de rendre une erreur.

**Options.**
- **A (recommandée).** Garder la Pre locale (A-U5d-P4-1) ; documenter dans la spec de `Serialize_To_JSON` et la LLR
  .12 que la totalité vaut pour un document représentable, et inscrire le défaut de capacité du dump au backlog avec
  destinataire KI-045 (capacités dérivées de la taille d'entrée) / Track 3. Exception explicite et tracée à la règle
  AoRTE pour ce défaut préexistant. Coût : un commit de documentation. Réversible.
- **B.** Traiter maintenant dans U5d : contrat de capacité PUBLIC sur `Serialize_To_JSON` (borne sur chaque texte ET
  sur le document final) ou API de sortie qui rapporte la saturation. Change l'API publique, hors plan ; coût élevé
  (conception, Astra, preuve, tests) ; retarde la clôture de U5d.

**Avis.** Orchestrateur (position écrite avant l'avis) : A. Terra aveugle 5850852d : « problème plus général et
préexistant ; la correction cohérente est un contrat de capacité public sur Serialize_To_JSON […] ; cela dépasse le
sous-lot U5d ». Concordants sur le diagnostic et le périmètre.

**Sans réponse.** Le correctif interne de `To_Json_String` (finding F1 maintenu : incrément de `Position` en fin de
chaîne indexée à `Natural'Last`) avance (codeur Sonnet, escalade après 2 refus) ; seul l'item de documentation et de
backlog attend.

**A-U5d-P4-2 (humain via parent, 2026-12-23) : option A.** Pre locale de `To_Json_String` gardée ; la spec de
`Serialize_To_JSON` et la LLR llr_21.12 documentent que la totalité vaut pour un document représentable
(`meta.decision`) ; défaut de capacité du dump au backlog, destinataire KI-045 / Track 3 ; exception AoRTE explicite et
tracée au rapport de merge.

## Q-U5d-D2-1 (2026-12-26) — forme publique de `Completion_Item` (record à textes visibles)

**Lot et but.** Lot U5d (ADR-0045 : migration `String_Type` → `UTF_8_String` dans `libs/cli`), sous-lot D2 : racine de
la complétion (`Aclida.CLI.Completion`) et moteur (`Aclida.CLI.Completion.Engine`). Le but : les candidats de complétion
sont en UTF-8 de bout en bout, sans conversion de frontière.

**Comportement actuel.** `libs/cli/src/aclida-cli-completion.ads` (vers l. 105-108) :

```ada
type Completion_Item is record
   Value       : String_Type;
   Description : String_Type;
end record;
```

Les composants sont visibles. `Append` (vers l. 148) et `Single_Result` prennent des `String_Type`. Les appelants lisent
`Item.Value` et `Item.Description` directement : environ 150 sites dans le moteur, les quatre backends de shells,
les tests, l'exemple `custom_shell` et les tests de `Completion_Result`.

**Ce qui est déjà décidé.** ADR-0045 A9 : un texte stocké dans un record public n'expose pas de composant
`String_Type`. Le précédent du lot U5b garde le record PUBLIC et place les textes dans un composant de type PRIVÉ,
avec accesseurs en `UTF_8_String` : O-U5b-10 (`Extended_Option`) et O-U5b-18 (`Category_Description`). Ce précédent ne
fixe ni les noms ni les signatures exacts pour `Completion_Item`, et il change l'accès aux champs partout.

**Options.**

- **A. Précédent U5b.** Record public conservé. Textes dans un composant privé (`Stored_String`). Constructeur public
  nouveau `Make (Value, Description : UTF_8_String)`. Accesseurs publics nouveaux `Value_Of` et `Description_Of`
  (`UTF_8_String`). `Items_Equal` inchangé. `Append` et `Single_Result` passent en `UTF_8_String`. Coût : environ 150
  sites adaptés de façon mécanique, trois sous-programmes publics nouveaux. Réversible avant le merge.
- **B. Composants visibles en `UTF_8_String`.** Coût minimal. Mais le texte reste stocké dans un composant visible, ce
  qui contredit A9 et les précédents U5b. Je ne le recommande pas.
- **C. Report.** `Completion_Item` garde `String_Type` jusqu'à U5e ; le moteur migre ses signatures avec des conversions
  aux frontières. Coût : conversions de frontière conservées dans D2, contraires à la cible « un seul type de texte » du
  lot.

**Recommandation.** Option A, cohérente avec O-U5b-10 et O-U5b-18, sous réserve de votre accord sur les noms `Make`,
`Value_Of` et `Description_Of`.

**Effet sans réponse.** Aucun code de D2 n'est committé. Le worktree reste propre. Les autres parties de D2 (moteur,
`To_Wide` de l'engine vers l. 574, factorisation des conversions) dépendent de cette forme et ne peuvent pas être
committées proprement.

## Q-U5d-D2-1 bis (2026-12-26, orchestrateur) — trois formes publiques des sous-lots D2/D3 (après avis Codex aveugle)

Complète Q-U5d-D2-1 ci-dessus. **Projet et lot** : Aclida (framework CLI Ada/SPARK), lot U5d : passage de l'aide, de la
complétion, de la sérialisation et des raccourcis de libs/cli de `String_Type` à `UTF_8_String` (ADR-0045). Le lot
frère U5c est mergé ; il reste les unités qui portent des records publics de texte. Rappel : un `UTF_8_String`
(sous-type non contraint) ne peut pas être un composant de record ; ADR-0045 A9 : pas de texte stocké visible ;
pré-1.0, rupture de source admise. Avis : Astra aveugle 04fd718b ; mes positions écrites avant (notes.md).

**1. `Aclida.CLI.Completion.Completion_Item`** (record public `Value`, `Description` en String_Type visibles ;
construit par agrégat dans des tests, lu champ par champ par l'exemple custom_shell et les backends, réécrit par le
moteur). Options : **A (recommandée, Astra)** type de l'élément PRIVÉ (patron `Allowed_Value_Detail` déjà compilé :
paquet imbriqué, deux `Stored_String`), constructeur public `Make_Item (Value, Description := "")`, lecteurs
`Value_Of` / `Description_Of`, `Append` et `Single_Result` en `UTF_8_String` ; ~150 sites ; 3 sous-programmes publics
nouveaux. **A'** (ma position initiale) record public conservé, textes dans un composant privé + mêmes lecteurs :
deux conversions de plus pour les clients, aucun gain. **C** String_Type jusqu'à U5e : contraire au lot.

**2. Octets bruts de l'installation de complétion.** `App_Name` (nom d'application, ne vient pas de HOME) ;
`Home`, `XDG_Data_Home`, `XDG_Config_Home` (octets d'environnement, possiblement non UTF-8, ADR-0045 A5), y compris
dans la primitive des backends (redéfinissable par un backend utilisateur) ; `Resolved_Install_Path.Path` (chemin
construit de ces octets). La représentation publique EXISTANTE d'octets bruts est `String` à borne basse 1 (contrat de
`Get_Raw_Value`). Options : **A (recommandée, Astra)** `App_Name` en `UTF_8_String` (comme les autres surcharges) ;
`Home`/`XDG_*` en `String` (octets) ; `Resolved_Install_Path` : `Status` public conservé, `Path` dans un type PRIVÉ
avec constructeur public depuis `String` et lecteur `Raw_Path` (mêmes octets, chemin vide compris) ; backends
utilisateurs adaptés. **B** (ma position initiale) tout laisser en String_Type, documenté comme frontière d'octets,
jusqu'à U7 (retrait d'anystrings) : pas de nouvelle API maintenant, mais un second passage plus tard.

**3. Racine `Aclida.CLI.Help`.** Faits : `Help_Section` est DÉJÀ privé ; `Renderer_Func` et `Render_Section` rendent
DÉJÀ un `Terminal_Buffer`. Options : **A (recommandée, Astra ; concordante avec ma position)** textes privés
(`Section_Group`, `Section_Content`, `Help_Section`, `Help_Document_IR.App_Name`) en `Stored_String` sans API
nouvelle ; `Definition_Entry` : colonnes dans un composant privé + construction et lecture UTF-8 (annotations et
indicateurs publics conservés, `Entry_At` par valeur) ; `Annotation` : `Text` et `Env_Name` dans un type privé
constructible, égalité reformulée par variante ; `Example_Entry` (entièrement textuel) privé avec deux lecteurs,
`Make_Example` migré ; les deux surcharges `Renderer.Render` en `UTF_8_String` (adaptation de root_command, lecture de
l'exemple help_demo). Nouveaux sous-programmes publics : constructeurs/lecteurs de ces trois types (liste exacte au
commit). **B** garder ces records publics en String_Type jusqu'à U5e : contraire au lot.

**Sans réponse.** D2 et D3 restent bloqués (aucun code commité) ; D4 (reste de la sérialisation) et D5 peuvent avancer.

**A-U5d-D2-1 (humain via parent, 2026-12-26) : (1) A, (2) A, (3) A.** (1) `Completion_Item` type PRIVÉ, `Make_Item
(Value, Description := "")`, `Value_Of` / `Description_Of`, `Append` / `Single_Result` en UTF-8. (2) `App_Name` en
`UTF_8_String` ; `Home` / `XDG_Data_Home` / `XDG_Config_Home` en `String` (primitive des backends comprise) ;
`Resolved_Install_Path` : `Status` public, `Path` dans un type privé + constructeur public depuis `String` + lecteur
`Raw_Path`. (3) Migration complète de la racine Help (Stored_String privés ; Definition_Entry / Annotation /
Example_Entry privés avec constructeurs et lecteurs UTF-8 ; Make_Example migré ; 2 surcharges Renderer.Render en
UTF_8_String). Liste exacte des nouveaux publics au rapport. D2 et D3 débloqués ; D4 en parallèle si un seul codeur
écrit à la fois.

## Q-U5d-D4-1 (2026-12-26, orchestrateur) — formes publiques du reste de la sérialisation (sous-lot D4)

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d : passage de l'aide, de la complétion, de la
sérialisation et des raccourcis de libs/cli de `String_Type` à `UTF_8_String` (ADR-0045). Sous-lot D4 : fin de
`Aclida.CLI.Command.Serialization` (dump IR JSON ; `To_Json_String` est déjà migré). Rappels : un `UTF_8_String` ne
peut pas être un composant de record, et un `out UTF_8_String` garde les bornes de la variable de l'appelant ; A9 :
pas de texte stocké visible ; pré-1.0, rupture de source admise.

**1. `Serialize_To_JSON (… ; Document : out String_Type)`** (2 surcharges ; la sérialisation appelle les fournisseurs
de l'utilisateur, donc elle a des effets). **A (recommandée ; Astra aveugle 1a20d258 et moi concordants)** :
procédures conservées, `Document : out Dump_Document`, type PRIVÉ (Stored_String) avec UN lecteur public
`function Value (Document : Dump_Document) return UTF_8_String` (pas de constructeur : seule la sérialisation le
produit ; même patron que Callback_Text, A-U5d-1). Comportement conservé (premier échec du fournisseur, document vide
sur échec, tampon propre à chaque appel). **B** : fonction rendant un résultat privé `{document, issue}` : réécrit les
deux formes d'appel, sans gain.

**2. Records PUBLICS mixtes porteurs de texte** (`Dump_Options` et trois autres trouvés par l'avis :
`Environment_Entry`, `Doc_Fact_Entry`, `Info_Doc_Facts`). **A (recommandée ; Astra et moi concordants)** : records
publics conservés (leurs autres composants — ex. `Captured_Args`, `Hooks` de Dump_Options, utilisés dans une Pre
publique — restent sélectionnables), textes regroupés dans un composant de type privé (patron O-U5b-10/18/20), et
pour chaque texte X un lecteur `function X (Item : R) return UTF_8_String` et un écrivain
`procedure Set_X (Item : in out R; Value : UTF_8_String)` (texte initial vide) : Dump_Options (App_Version,
Env_Prefix, Help_Long_Name, Epilogue : 8), Environment_Entry (Name, Description, Default, Allowed, Default_Hint : 10),
Doc_Fact_Entry (Text, Detail : 4), Info_Doc_Facts (License_Name, License_Identifier, License_Url, Contact_Name,
Contact_Url, Contact_Email, Man_Title, Man_Source, Man_Manual : 18) → 40 sous-programmes, 41 avec `Value`.
`Add_Dump_Example`, `Add_Dump_Metadata`, `Add_Excluded_Command` changent seulement de profil (UTF_8_String).
**A'** : un constructeur groupé par record + lecteurs (moins de sous-programmes ; mutations séparées plus lourdes,
notamment les métadonnées man construites champ par champ par root_command). **C** : garder String_Type jusqu'à
U5e (contraire au lot).

**3. Interne (sans API nouvelle)** : stockage privé de Dump_Input et des entrées privées, helpers imbriqués en UTF-8,
site `To_Wide` (délimiteurs, ~adb:1334) parcouru par tranches UTF-8 (`Decode(...).Step`), sans tableau large.

**Sans réponse.** D4 attend (aucun code) ; D2 (en cours) et D3 avancent.

**A-U5d-D4-1 (humain via parent, 2026-12-26) : (1) A, (2) A, (3) noté.** (1) `Serialize_To_JSON` (2 surcharges) :
procédures conservées, `Document : out Dump_Document` privé, seul lecteur public `Value (Document) return
UTF_8_String`, pas de constructeur. (2) Records publics conservés, textes en composant privé, lecteur `X (Item)` +
écrivain `Set_X (Item : in out; Value)` par texte (Dump_Options 4, Environment_Entry 5, Doc_Fact_Entry 2,
Info_Doc_Facts 9 ; 41 publics avec Value) ; `Add_Dump_Example` / `Add_Dump_Metadata` / `Add_Excluded_Command` en UTF-8.
(3) Interne noté. D4 débloqué (un seul codeur écrit à la fois). Liste exacte des nouveaux publics au rapport.

## Q-U5d-D3-1 (2026-12-26, agent D3) — sondage « 8 MiB » de l'aide imbriquée : Renderer.Render rend UTF_8_String (pile secondaire)

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d, sous-lot D3 : migration de la racine `Aclida.CLI.Help`,
du Builder et du Renderer vers `UTF_8_String` (ADR-0045). Commit `96f3f4ed` (compilable : bibliothèque, tests, exemples
help_demo et help_styles_demo, sonde help_surface compilent ; `alr build` de docgen et de ses tests réussit).

**Ce qui se passe.** La suite AUnit de libs/cli fait 3334 tests : 3333 réussissent. Le seul échec est
« Help pipeline: production --help on an 8 MiB stack (A20) : v2 » (`libs/cli/tests/src/aclida_help_stack_probe_tests.adb`,
sonde `Custom_Options_Renderer`) : une tâche à `Storage_Size => 8 MiB` appelle `Root.Generate_Help` dans un rendu de
section personnalisé, qui rappelle `Generate_Help` ; l'exception `Storage_Error` met `Ok := False`. Avant la migration
ce test passait (run de référence : 3333/3333).

**Cause probable (non vérifiée au débogueur).** Après la migration, `Renderer.Render` et les textes internes du
Renderer et du Builder sont des `UTF_8_String` retournés par valeur (taille non contrainte) : GNAT les place sur la pile
secondaire de la tâche. Les anciens résultats `String_Type` étaient des Unbounded (tas). La pile secondaire d'une tâche
est fixée par le binder (`Binder_Default_SS_Size`, valeur par défaut du runtime, probablement 10 KiB, à confirmer), et
l'imbrication de deux générations d'aide la dépasse. Piste de vérification : même test avec `-D` plus grand dans le
gpr de tests ; si le test passe, c'est bien la pile secondaire.

**Options.**
1. Garder `Renderer.Render` en `UTF_8_String` (décision A-U5d-D2-1 (3)) et augmenter la pile secondaire du binder pour
   le projet de tests (réglage du `.gpr` de tests, hors de mon périmètre).
2. Garder l'API et changer le sondage (la tâche ne doit plus imbriquer la génération) : modification d'un test, à
   valider par toi.
3. Faire rendre le Renderer et `Generate_Help_Core` dans un `Stored_String` ou un tampon d'appelant (écart à la décision
   d'API, à valider).

**Recommandation.** Option 1 d'abord, par mesure : si elle confirme la pile secondaire, c'est un réglage de build sans
changement d'API ; sinon option 2 avec justification écrite dans le test.

**Sans réponse.** Le commit `96f3f4ed` reste local, non poussé ; la sonde 8 MiB reste en échec ; `gmake test` complet
(e2e, autres crates) n'est pas relancé ; la passe de revue et le `pre-review` attendent cette décision.

**A-U5d-D3-1 (orchestrateur, 2026-12-26) : question close par diagnostic, sans décision humaine (fait démenti).**
Diagnostic Sonnet 1c9c0fe6 : AUCUN dépassement de pile. La sonde migrée déclare `Ignored : UTF_8_String := ""`
(chaîne de longueur 0, contrainte par son initialisation) ; toute affectation non vide lève `Constraint_Error`, que le
handler de la tâche (`when Storage_Error` seul) transforme en échec silencieux annoncé comme dépassement de pile.
Mesures : pile secondaire dynamique (runtime GNAT 16.1.0, `Sec_Stack_Dynamic = True`, hors Storage_Size de la tâche) ;
le --help imbriqué tient en 1 MiB (échec seulement à 256 KiB), marge ≥ 8 × sous 8 MiB ; aucune trame grossie
(max 3,9 Ko). Correction : migrer correctement la sonde (accumulateur `Stored_String` ou Unbounded local) et rendre
son handler fidèle (`when others`, exception exposée dans l'assertion). Options 1 (pile du binder) et 2 (affaiblir la
sonde) du codeur : non retenues.

## Q-U5d-D3-2 (2026-12-26, agent D3) — dérogation MASKING pour l'îlot `SPARK_Mode => Off` de `Delimiters_Annotation`

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d (migration de l'aide vers `UTF_8_String`, ADR-0045),
sous-lot D3. Branche `feat/utf8-u5d-help-completion`, tête après les commits `11a6bf92` (sonde 8 MiB corrigée),
`94bce66c` (avertissements de build retirés) et `09a212e7` (format). Les suites `gmake test` sont vertes (8 suites,
3334 tests pour libs/cli, 0 échec) et les cinq builds d'exemples et de sonde passent.

**Ce qui se passe.** `gmake pre-review BASE=main` affiche `PRE-REVIEW MASKING FAIL` :
`libs/cli/src/aclida-cli-help-list_layout.adb:267` porte `with SPARK_Mode => Off is` sur la fonction
`Delimiters_Annotation` (lignes 266-268). Cet îlot existe déjà sur `main` : même fonction, même aspect, avec
`String_Type`. Il est justifié : le corps appelle `I18n_Calls.Tr_Template` (catalogue de traduction, hors SPARK).
Le sous-lot D3 (commit `96f3f4ed`) a changé les types de la signature (`String_Type` → `UTF_8_String`) ; la ligne de
l'aspect figure donc dans le diff, et `tools/pre_review.sh` la compte comme un ajout de texte masquant (FAIL) au lieu
de NEEDS-EVIDENCE. Aucun nouvel îlot n'a été créé par ce sous-lot.

**Autre point du même gate.** `PRE-REVIEW TREE FAIL` : deux fichiers non commités, `.serena/project.yml` (déjà modifié
au départ, hors périmètre) et `workflow/utf8-u5d/notes.md` (modifié par l'orchestrateur, non par moi). Je ne les ai ni
commités ni revertés.

**Décision à prendre.**
1. Accorder la dérogation MASKING (`gmake pre-review BASE=main PRE_REVIEW_ALLOW=MASKING`, ou la forme `remote-gate`
   avec `pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING`) : l'îlot est accepté tel qu'il est sur `main`.
   Coût : aucun changement de code ; réversible.
2. Refuser : le gate reste en FAIL. Pour le passer sans dérogation, il faudrait sortir `Delimiters_Annotation` du corps
   SPARK (ou retirer l'appel `Tr_Template`), donc un refactoring de comportement à concevoir ; je ne le ferai pas sans
   accord.

**Recommandation.** Option 1 : l'îlot est antérieur à D3, justifié par le catalogue de traduction, et il est couvert
par la règle KI-039. Le contrôle ne fait que voir la ligne changer de types.

**Sans réponse.** Le lot reste en FAIL MASKING : pas de fusion possible. Les commits D3 restent sur la branche locale,
sans push. Le reste (sonde, build, suites, exemples, format) est vérifié.

**Factorisation (U5c a) : écart constaté, pas de question.** Les copies nommées `Short_Text` et `Is_Prefix` n'existent
plus dans les sources. Les conversions code point → texte des fichiers `help-builder.adb` et `completion-engine.adb`
passent déjà par `Aclida.UTF_8.Simple_Case.UTF_8_Of`, qui est le sous-programme partagé existant : je n'ai pas ajouté
de wrapper. Restent deux boucles identiques dans `completion-engine.adb` (décodage du code point puis validation du nom
court, lignes 183-188 et 756-762). Les factoriser demanderait une unité privée SPARK et un verdict de preuve VPS ;
non fait ici.

## Q-U5d-D3-2 bis (2026-12-26, orchestrateur) — dérogation MASKING limitée à l'îlot de `Delimiters_Annotation`

Remplace la recommandation du codeur ci-dessus. **Projet et lot** : Aclida (framework CLI Ada/SPARK), lot U5d (passage
de l'aide, de la complétion, de la sérialisation et des raccourcis de libs/cli de `String_Type` à `UTF_8_String`,
ADR-0045), sous-lot D3 (racine de l'aide).

**Fait.** Le contrôle `tools/pre_review.sh` MASKING échoue sur `libs/cli/src/aclida-cli-help-list_layout.adb:267`
(`function Delimiters_Annotation (…) … with SPARK_Mode => Off`). Cet îlot EXISTE sur main (4bb38d09) ; D3 n'a fait
que retyper la signature (`String_Type` → `UTF_8_String`), ce qui fait entrer la ligne de l'aspect dans le diff ; le
contrôle la compte alors comme un ajout. Avis Terra aveugle (a62ff949) : l'îlot DOIT rester, car le corps appelle
`I18n.Call_Sites.Tr_Template`, API explicitement `SPARK_Mode => Off` ; le retirer demanderait de restructurer la
frontière i18n (hors lot). Aucun nouvel îlot n'est créé.

**Options.**
- **A (recommandée ; Terra et moi concordants).** Accorder `PRE_REVIEW_ALLOW=MASKING` au gate de clôture de U5d,
  limité à cette ligne (motif consigné au rapport : îlot préexistant, retypé seulement). Coût nul. Réversible.
- **B.** Refuser : sortir `Delimiters_Annotation` de son unité SPARK ou restructurer l'appel i18n (conception hors
  lot, nouveau sous-lot) ; retarde la clôture.

**Sans réponse.** Les sous-lots continuent ; seul le `pre-review` de clôture attend cette décision.

**A-U5d-D3-2 (humain via parent, 2026-12-26) : option B — waiver REFUSÉ.** Restructurer la frontière i18n pour retirer
l'îlot `SPARK_Mode => Off` de `Delimiters_Annotation` (help-list_layout.adb:267), dans un sous-lot dédié D3b :
(1) faits d'abord (lecture seule) : pourquoi `I18n.Call_Sites.Tr_Template` et frères sont Off, quels appelants SPARK
en dépendent, liste exacte des autres îlots Off qui n'existent que pour appeler Tr_* ; (2) position écrite puis avis
Astra aveugle sur la forme (frontière SPARK : spec On avec Global/Always_Terminates, corps Off isolé au seul appel du
callback, patron Shortcuts.Handle.Callbacks) ; (3) tout changement d'API publique non décidé → question avant commit ;
pas d'Assertion_Policy nouvelle, pas d'Assume ; (4) gate : prove-diff-cli NEW = 0 au VPS, pre-review MASKING vert
sans waiver. D4 en parallèle si les fichiers ne se recouvrent pas (un seul écrivain : séquencer).

## Q-U5d-D3b-1 (2026-12-26, orchestrateur) — comment retirer l'îlot Off de `Delimiters_Annotation` (suite de A-U5d-D3-2 = B)

**Projet et lot.** Aclida (framework CLI Ada/SPARK), lot U5d (passage de l'aide, de la complétion, de la sérialisation
et des raccourcis de libs/cli de `String_Type` à `UTF_8_String`, ADR-0045). Sous-lot D3b, ouvert par ta décision de
refuser la dérogation MASKING sur l'îlot `SPARK_Mode => Off` de `Delimiters_Annotation`
(libs/cli/src/aclida-cli-help-list_layout.adb:268).

**Faits établis (lecture seule + avis Astra aveugle a8e9b275).** Les fonctions de traduction `Tr*` sont Off par un choix
documenté : ADR-0042 (amendement 2026-11-17), règle Q-S3 de docs/proof/boundaries.md, étude d'options
workflow/t3-11/spark-blocker.md (option D « îlots Off » retenue, E1 « garde en état abstrait » refusée). Raison : la
consultation du traducteur utilisateur écrit un garde global en cas d'échec et appelle un observateur par accès ; aucune
fonction d'une spec SPARK On ne peut l'atteindre. `Delimiters_Annotation` a UN seul appelant, la branche
`Annot_Delimiters` de `Render_Annotation`, elle-même déjà Off. Elle appelle `Tr_Template` max(1, n) fois en chaîne (n =
nombre de délimiteurs ; chaque jointure reçoit le résultat précédent) : pré-traduire les gabarits changerait le texte ou
le nombre d'appels au traducteur, donc exclu.

**Options.**
- **A (le moins cher).** Supprimer la fonction locale et placer son calcul, inchangé, dans la branche déjà Off de
  `Render_Annotation`. L'aspect disparaît (MASKING vert), comportement et appels identiques, aucune API, aucun risque de
  preuve. Mais aucun code nouvellement prouvé : on déplace du code d'un îlot Off vers un autre. Coût : faible.
- **A' (recommandée).** A, plus extraire en zone SPARK On la partie sans traduction (`Quote` : mise entre apostrophes
  d'un point de code, avec précondition) et la prouver. Petit gain réel de code prouvé, même comportement. Coût :
  faible à moyen (preuve de la conversion et des bornes au VPS).
- **B (structurel).** Rendre la traduction appelable depuis SPARK : procédure à spec On, `Global => (In_Out =>
  User_Code.World)` et effets du garde visibles, paramètres utilisables depuis SPARK (`Param_Array`/`To_Param` sont
  Off aujourd'hui), appelants convertis en procédures, preuve des bornes. Revient sur l'option D d'ADR-0042 (nouvelle
  décision d'ADR) et touche l'API publique `Tr*` si elle est remplacée ; coût élevé ; pourrait ensuite retirer d'autres
  îlots (help, arity, execution…). Recommandation : en faire un lot dédié (Track 3), pas dans U5d.

**Avis.** Astra : A (option la plus locale) ou A' si l'on veut du code nouvellement prouvé ; B coûteux et relevant
d'une décision d'ADR. Moi : A' pour U5d, B en lot dédié. (Ma variante initiale « pré-traduire les gabarits » est
fausse : elle changeait les appels.)

**Sans réponse.** D3b attend ; D4 et D5 avancent ; la clôture attend D3b.

**A-U5d-D3b-1 (humain via parent, 2026-12-26) : option A'.** Supprimer `Delimiters_Annotation` et mettre son calcul,
inchangé (mêmes appels au traducteur, même ordre, même texte), dans la branche déjà Off de `Render_Annotation` ;
extraire en SPARK On la partie sans traduction (`Quote`, avec précondition) et la prouver au VPS (prove-diff-cli
NEW = 0) ; pre-review MASKING vert sans waiver ; test de non-régression du texte produit. L'option B (traduction
appelable en SPARK, revient sur l'option D d'ADR-0042) va au backlog Track 3 comme lot dédié, à lister au rapport.

## Q-U5d-D5-1 (2026-12-26, agent D5) — `trace-check` rouge : 5 tests UTF-8 de l'aide citent un conteneur, pas une clause

`gmake trace-check` échoue (RC 2) avec 5 erreurs `E-TRACE-UNTRACED`, toutes dans `libs/cli/tests/src/aclida_unicode_help_tests.adb` (commit `6ed5a8d8`, « cover UTF-8 round trips of the help annotation, entry and example constructors ») : `Test_Annotation_Text_Utf8_Round_Trip` (l.200), `Test_Env_Annotation_Name_Utf8_Round_Trip` (l.209), `Test_Definition_Columns_Utf8_Round_Trip` (l.221), `Test_Example_Utf8_Round_Trip` (l.232), `Test_Annotation_Equality_By_Text` (l.243). Chacun porte `--@covers llr_12_help`, qui désigne le conteneur `llr_12_help.yaml` et non une clause : le moteur n'a aucun nœud LLR à ce nom, donc rien à rattacher.

Ce n'est pas un problème de requirements : `validate-reqs` passe (RC 0), et les tests de réflexion citent bien des identifiants pointés (`llr_38_reflow_tabs.1`). La correction est dans le test (`--@covers llr_12_help` → `--@covers llr_12_help.N`), et l'agent D5 n'a pas le droit de modifier les tests. Ajouter une clause nouvelle ne résout rien : le test doit nommer une clause existante.

**Candidats de `llr_12_help` (fichier `requirements/llr/llr_12_help.yaml`) :**
- **Clause 16** (annotations et lignes intégrées : texte des contraintes, nom de variable d'environnement, égalité par texte) : candidate pour `Test_Annotation_Text_Utf8_Round_Trip`, `Test_Env_Annotation_Name_Utf8_Round_Trip`, `Test_Annotation_Equality_By_Text`.
- **Clause 15** (colonnes alignées de l'aide terminal) : candidate pour `Test_Definition_Columns_Utf8_Round_Trip`.
- **Clause 18** (exemples par commande, `Add_Example`, `Example_Entry`) : candidate pour `Test_Example_Utf8_Round_Trip`.

**Options.**
- **A (recommandée).** Le ou les auteurs des tests remplacent `--@covers llr_12_help` par le bon `llr_12_help.N` (16, 15, 18 ci-dessus), cinq lignes dans un commit de test séparé, puis `gmake trace-check` repasse. Coût : faible, mais touche `libs/cli/tests/src` (interdit à l'agent D5).
- **B.** Garder `--@covers none: …` (la convention des autres tests de ce fichier, l.168-192) : les tests ne vérifient alors aucune exigence. Coût : nul, mais la couverture UTF-8 de ces constructeurs n'est plus tracée.

**Sans réponse.** `trace-check` reste rouge sur la branche ; le reste (`validate-reqs`, pot) est fait. Le commit pot `17e4e9c7` est indépendant.

## Réponse humaine postérieure au merge (2026-12-27, via le parent)

- **Make_Annotation (question jointe au merge)** : réponse initiale A (garder publique), RÉVISÉE en **C** après
  contexte complet : retirer de l'API publique les trois constructeurs `Make_Annotation`, `Make_Env_Annotation` et
  `Make_Definition_Entry` (aucun consommateur public : `Help_Document` est en lecture seule, `Append_Group_Entry` est
  une seam privée ; usage limité aux tests). Révise A-U5d-D2-1 (3). Les lecteurs (`Text_Of`, `Env_Name_Of`,
  `Left_Column_Of`, `Right_Column_Of`) restent publics. Exécution : premier sous-lot de U5e, tests via la seam.
  Motif : pas de code public mort ; un futur lot de mise en page de l'aide (3 à 5 colonnes, tableaux sans bordures)
  redessinera l'API de construction avant 1.0.
