# utf8-u5e — questions (ajout seul)

Format : `## Q-U5e-<n>` (auteur, date) puis `**A-U5e-<n>**` (réponse humaine via parent ou consensus O-U5e-n).

## Q-U5e-1 (orchestrateur, 2026-12-27) — tests libs/cli dépendants d'anystrings vs U7
99/106 unités de test `with String_Types` ; non assigné avant U7. Options A (lot U5f test-only après U5e, ∥ U6,
avant U7, recommandé, accord Astra 38372773), B (dans U5e), C (dans U6), D (début d'U7). Envoyée au parent. En attente.

**A-U5e-1 (humain via parent, 2026-12-27) : option A.** Nouveau lot U5f « tests sans anystrings » après U5e (parallèle
possible d'U6, obligatoire avant U7) : retirer tout import/usage d'anystrings des tests ; enveloppes restantes vers
`Aclida_UTF8_Test_Text.To_String_Type` (supprimées par KI-051 K6) ; gate 0 référence anystrings dans les tests +
suite complète verte. U5e ne l'exécute pas. Ligne U5f/U7 de migration-plan.md à mettre à jour (commit docs séparé).

## Q-U5e-2 (orchestrateur, 2026-12-27) — forme de Environment.Env_Reading
A (recommandée, accord Astra 7f9c033e) discriminant sans défaut `(Length : Natural)`, Value UTF_8_String (1 .. Length) ;
B type privé + lecteurs (nouveaux sous-programmes publics). Envoyée au parent. En attente ; E1 continue hors Env_Reading.

## Q-U5e-3 (orchestrateur, 2026-12-27) — KI-052 Env_Diagnostics (On impossible)
A (Astra) SPARK_Mode Off explicite + contrat de confiance ; B (orchestrateur) rien en U5e, Track 3. Divergence.
Envoyée au parent. Sans réponse : B.

**A-U5e-2 (humain via parent, 2026-12-27) : A.** `type Env_Reading (Length : Natural)`, `Value : UTF_8_String (1 .. Length)`,
discriminant SANS défaut, Length = 0 pour Unset/Empty/Oversized ; aucun nouveau type/sous-programme public ; listé au
rapport comme changement d'API publique décidé.

**A-U5e-3 (humain via parent, 2026-12-27) : B.** Rien posé sur Env_Diagnostics dans U5e ; reste dans la liste KI-052,
Track 3 avec la famille Diagnostics/I18n (backlog Track 3 du rapport). O-U5e-2/O-U5e-3 : pris acte.

## Q-U5e-4 (codeur E1 845f32d4 → orchestrateur, 2026-12-27) — `out` texte de Value_Providers.Handle.Callbacks
Try_Name/Try_Lookup : `out UTF_8_String` inutilisable (figé). A (recommandée) : type privé Callback_Text + Value dans
le paquet (précédent exact A-U5d-1) ; A' réutiliser celui de Shortcuts (couplage) ; B record discriminé. + accord
permanent demandé pour les autres frontières de callbacks d'E2. Envoyée au parent. E1 non commité en attente.

**A-U5e-4 (humain via parent, 2026-12-27) : A.** Value_Providers.Handle.Callbacks : propre type privé Callback_Text +
`Value (Item : Callback_Text) return UTF_8_String` (patron A-U5d-1) ; Try_Name/Try_Lookup sortent en Callback_Text.

**A-U5e-5 (humain via parent, 2026-12-27) : OUI, accord permanent U5e.** Même patron (Callback_Text privé + Value dans
CHAQUE paquet, sans réutilisation inter-paquets) pour hook_handle-callbacks, legacy_pre/legacy_post callbacks,
predicate_handle-callbacks, middleware_chain-callbacks ; chaque cas listé au rapport (API publique). Ne couvre QUE ce
patron sur des sorties `out` texte de frontières de callbacks ; toute autre forme reste une question.

## Q-U5e-6 (orchestrateur, 2026-12-27) — E1 : (1) addendum A-U5b-6.2 (valeurs de fournisseur mal formées :
callback-error au lieu de réparation U+FFFD ; test retiré ; chemin de liaison mort supprimé) ; (2) retrait de
l'instance publique Environment.String_Type_Vectors (temporaire, A-U5b-27). Recommandé : A et A. Envoyée au parent.

**A-U5e-6.1 (humain via parent, 2026-12-27) : A.** Valeurs de fournisseur mal formées → callback-error ; addendum à
A-U5b-6.2 (workflow/utf8-u5b/questions.md) : la réparation U+FFFD des valeurs de fournisseur est retirée (elle reste
pour argv, environnement, messages d'exception) ; test de réparation retiré ; chemin inatteignable
root_command.adb:6863-6891 supprimé ; contrôle de longueur en octets + diagnostic conservés.

**A-U5e-6.2 (humain via parent, 2026-12-27) : A.** Suppression de l'instance publique
Aclida.CLI.Environment.String_Type_Vectors (rapport : retrait d'API publique). Consensus O-U5e-4 (délimiteur) : pris
acte. E1 peut être commité puis revue + VPS.

## Q-U5e-7 (orchestrateur, 2026-12-27) — records publics à composants texte (E2)
Execution_Result, Hook_Context_Entry, Callback_Outcome.Outcome → types privés + lecteurs (+ Make_Entry) ; accord
orchestrateur + Astra e106d8e8 ; + accord permanent demandé pour le même patron dans la suite d'U5e. Envoyée au parent.

**A-U5e-7.1 (humain via parent, 2026-12-27) : A pour les 3 types.** Execution_Result privé (discriminant Status
visible) + Callback_Raised_Of + Callback_Message_Of, Error_Message_Of en UTF_8_String ; Hook_Context_Entry privé +
Make_Entry/Key_Of/Value_Of (vecteur, alias Hooks, égalité par clé conservés, contrats round-trip) ;
Callback_Outcome.Outcome privé + Status_Of/Exception_Name_Of/Exception_Message_Of, Success/Is_Ok/Raised_Outcome
conservés (octets d'exception réparés avant construction). Sources d'exemples hook_points/telemetry_hook éditables
(pas les manifestes).

**A-U5e-7.2 (humain via parent, 2026-12-27) : OUI, accord permanent U5e.** Record public à composants texte → type
privé + lecteurs `<Champ>_Of` + constructeur `Make_…` seulement si des clients construisent ; chaque cas au rapport.
Ne couvre QUE ce patron ; discriminant, nouveau type non-record ou changement de sémantique = question.

## Q-U5e-8 (orchestrateur, 2026-12-27) — noms de paquets publics techniques (E2)
(1) Hook_Context_Entry : paquet imbriqué `Hook_Types.Hook_Context_Entries` au lieu des unités publiques
Hook_Context_Impl(+Vectors) commitées dans e71e99e5 (A) ou unités renommées (B). (2) Execution_Result : paquet
imbriqué `Execution.Command_Execution` + renames pour contourner le défaut GNAT A-T2-4 (A). Accord Astra 05fe70b0.

**A-U5e-8.1 (humain via parent, 2026-12-27) : A.** Paquet imbriqué visible Hook_Context_Entries dans
Aclida.CLI.Hook_Types (type privé + Make_Entry/Key_Of/Value_Of + égalité par clé) ; noms actuels de Hook_Types
conservés par sous-type/renommages ; Hook_Context_Vectors instancié après ; unités Hook_Context_Impl et .Vectors
SUPPRIMÉES (commit de correction, pas de réécriture d'historique).

**A-U5e-8.2 (humain via parent, 2026-12-27) : A.** Paquet imbriqué visible Command_Execution dans Aclida.CLI.Execution
pour la surcharge fonction Execute_Command (Off gardé sur la fonction), réexportée par renames ; aucune nouvelle région
Off ; commentaire citant A-T2-4. Worktree fix/utf8-u5e-e1-proof : pris acte ; accord de suppression VPS à demander à
la fin.

## Q-U5e-9 (orchestrateur, 2026-12-27) — régularisation E-U5e-1
(1) Hooks.Callback_Text + Value (out Error_Msg d'Execute_Hooks_At_Point) ; (2) Middleware_Chain.Raised_Text +
No_Raised_Text + Value (composant Chain.Raised_Message). Recommandé A/A (garder), accord Astra 72d85510. Envoyée.

**A-U5e-9.1 (humain via parent, 2026-12-27) : A.** Hooks.Callback_Text + Value approuvés (extension d'A-U5e-5 à Hooks).
**A-U5e-9.2 (humain via parent, 2026-12-27) : A.** Middleware_Chain.Raised_Text + No_Raised_Text + Value approuvés
(porteur privé, Chain reste public). Test non-ASCII de Raised_Text à ajouter AVANT le gate VPS d'E2.

## Q-U5e-10 (orchestrateur, 2026-12-27) — contrats publics de la réparation de preuve E1
(1) posts Empty_Vector/Append de Aclida.Containers.String_Vectors (A accepter) ; (2) Pre 3×Case_Length de
Derive_Env_Name/Resolve_Effective_Name (A accepter + test à la borne ; B prouver Case_Map ; C baseline). Divergence
orchestrateur/Astra 88b290e9 sur (2). Envoyée.

**A-U5e-10.1 (humain via parent, 2026-12-27) : A.** Postconditions de String_Vectors (Empty_Vector, Append, Length
avancée) acceptées ; prouvées au round 3 (prove-diff common/style/cli).
**A-U5e-10.2 (humain via parent, 2026-12-27) : A.** Borne 3× sur Derive_Env_Name / Resolve_Effective_Name acceptée,
test à (Natural'Last - 2)/3 et successeur, listée au rapport (Pre publique décidée par l'humain, divergence
tranchée). Backlog Track 3 : prouver que Case_Map + '-'→'_' préservent la bonne formation, retirer To_Well_Formed,
revenir à la borne exacte. O-U5e-6/7 : pris acte.

## Q-U5e-11 (orchestrateur, 2026-12-27) — E3 tableaux publics
(1) Suggestions.String_Array → String_Vectors (4 fonctions) ; (2) Arity.Value_Array supprimé, Value_List privé +
Truncated_Of ; (3) Delimited_Field en paquet imbriqué Delimited_Fields ; accords permanents P1 (tableau → String_Vectors)
et P2 (paquet imbriqué pour élément de vecteur du même paquet). Accord Astra 4769ca34. Envoyée.

**A-U5e-11.1 (humain via parent, 2026-12-27) : A pour les trois.** String_Array supprimé → String_Vectors.Vector pour
les 4 paramètres ; Value_Array supprimé, Value_List privé + Truncated_Of (lecteurs UTF-8, limite 256 et troncature
inchangées) ; paquet imbriqué visible Delimited_Fields dans Arity.
**A-U5e-11.2 (P1) : OUI, accord permanent.** Tableau public de String_Type → Aclida.Containers.String_Vectors.Vector
(entrée ou résultat), type tableau supprimé ; chaque cas au rapport.
**A-U5e-11.3 (P2) : OUI, accord permanent.** Record à texte rendu privé et élément d'un vecteur formel du même paquet →
paquet imbriqué visible portant le type (patron A-U5e-8.1), noms conservés ; chaque cas au rapport.
Hors de ces patrons et de A-U5e-5/7.2 : toujours question.

## Q-U5e-12 (orchestrateur, 2026-12-27) — test de borne de la Pre 3× (A-U5e-10.2)
Prédicat en partie privée refusé par GNAT (environment.ads:127:13 "Derived_Name_Fits" is undefined) — ma piste était
fausse. A (recommandée) fonction publique Environment.Derived_Name_Fits appelée par les 2 Pre + test de borne ;
B renoncer au test de borne. Envoyée.

**A-U5e-12 (humain via parent, 2026-12-27) : A.** Nouvelle fonction publique
`Aclida.CLI.Environment.Derived_Name_Fits (Mapped_Length, Prefix_Length : Long_Long_Integer) return Boolean`
(expression function, formule exacte), appelée par les deux Pre ; test à la borne ((Natural'Last - 2)/3 accepté,
successeur refusé) ; documentée « predicate of the precondition » ; au rapport. Dans le round 3 VPS si prête.

## Q-U5e-13 (orchestrateur, 2026-12-28) — E-U5e-2 : `"="` et Make_Field de Arity.Delimited_Fields
A (recommandée, accord Astra 878a3d4f) supprimer `"="` (égalité prédéfinie), garder Make_Field + Post round-trip ;
B garder les deux ; C supprimer les deux. Envoyée au parent (délégation de nuit).

**A-U5e-13 (délégué, consensus orchestrateur + Astra 878a3d4f + parent, 2026-12-28) : A.** Supprimer le `"="`
explicite de Delimited_Field (commit de correction ; test : égalité texte+position inchangée ; prove-diff au prochain
round VPS) ; garder Make_Field public + `Post => Value_Of (Make_Field'Result) = Value and then Span_Of
(Make_Field'Result) = Span`. Rapport : décisions déléguées de nuit ; E-U5e-2 régularisé.

## Q-U5e-14 (orchestrateur, 2026-12-28) — E3 : (1) SPARK_Mode du corps d'Arity (renames-as-body, repli 2 paquets
imbriqués) ; (2) Pre Raw'Length < Positive'Last sur Split_Delimited (test : preuve + test existant, ou prédicat public).
Accord Astra 8b1830a1. Envoyée (délégation de nuit).

**A-U5e-14 (délégué, consensus orchestrateur + Astra 8b1830a1 + parent, 2026-12-28).** (1) A : essai renames-as-body
local ; si GNAT refuse (erreur exacte consignée), repli sur 2 paquets imbriqués visibles Arity_Validation et
Value_Operations (On hérité, Off par fonction, renommages au niveau d'Arity, noms/profils inchangés), commentaire A-T2-4.
(2) B : Pre `Split_Delimited_Fits (Raw'Length)` sur Split_Delimited seul ; prédicat PUBLIC Split_Delimited_Fits (Length)
(expression function, formule exacte) testé à la borne ; À FAIRE RELIRE par l'humain au réveil ; vérifier les 3 appels
de production (argv borné ; chaînes programmatiques : note au rapport).

**Relecture humaine A-U5e-14.2 (via parent, 2026-12-28) : GARDÉE** (prédicat public Split_Delimited_Fits).
**E-U5e-3 (humain via parent, 2026-12-28) : A** — branche distante origin/feat/utf8-u5e-root-rest supprimée par le
parent (vérifié ls-remote). VPS (accord humain) : worktree hôte aclida-fix-utf8-u5e-e1-proof, slug
~/remote-gate/fix-utf8-u5e-e1-proof et branche fix/utf8-u5e-e1-proof du bare supprimés (disque 82 % → 67 %).

## Q-U5e-15 (orchestrateur, 2026-12-28) — Version : String (octets bruts, A5 U3) pour Is_Version_Supported ×2 et
Version_Meets_Minimum. A (recommandée, accord Astra 0965f715) / B UTF_8_String. Envoyée au parent. Sans réponse : A.

**A-U5e-15 (HUMAIN via parent, 2026-12-28) : B.** `Version : UTF_8_String` dans Completion.Shells.Is_Version_Supported,
Backend.Is_Version_Supported, Version_Meets_Minimum ; octets mal formés réparés (U+FFFD) avant comparaison ; chemin
réel cohérent (Value_Outcome) ; test « 5.9\xFF » ; listé au rapport (déroge à la logique A5 d'U3 pour ce cas). Revert
de la forme A par commit de correction. Fin de la délégation de nuit : questions de nouveau à l'humain via le parent.

## Q-U5e-16 (orchestrateur, 2026-12-28) — cohérence A-U5e-15 pour Env_Binding / Shell_Detection
Lecteurs Value_Of (Env_Binding), Version_Of, Shell_Name_Of (Shell_Detection) en String brut (79b31cde) vs UTF_8_String
réparé. llr_20_shell.49 n'exige pas les octets bruts (seul un test). Envoyée au parent.

**A-U5e-16 (HUMAIN via parent, 2026-12-28) : A.** Env_Binding.Value_Of, Shell_Detection.Version_Of et Shell_Name_Of
rendent UTF_8_String RÉPARÉ (U+FFFD) ; Make_Env_Binding prend `Value : UTF_8_String` ;
Test_Detect_Live_Version_Raw_Octets_Kept inversé (attend « 5.2� », renommé) ; même commit de correction que A-U5e-15 ;
au rapport.

## Q-U5e-17 (orchestrateur, 2026-12-29) — capacité de Set_Metadata (et famille)
A : Metadata_Count public + Pre (précédent U5b) dans U5e, famille → KI dédié ; B : toute la famille dans U5e ;
C : exception AoRTE documentée. Accord Astra 9c07932b sur A. Envoyée.

## Q-U5e-18 (orchestrateur, 2026-12-29) — forme de Bind_Shortcuts (sorties texte)
A (Astra) Shortcut_Text privé + Value ; B (orchestrateur) record de résultat privé + lecteurs ; C String_Type jusqu'à U7.
Divergence. Envoyée.

**A-U5e-17 (HUMAIN via parent, 2026-12-29) : B.** TOUTE la famille dans U5e, patron U5b (Execution_Context.Set_Metadata,
context.ads:743) : pour chaque collection alimentée par l'appelant (Set_Metadata, Register_Value_Provider,
Register_Shortcut_Provider, Add_Environment_Variable, Add_Constraint, Add_Author, priorités de catégorie, chemin commun
Add_See_Also/Add_File/Add_Standard/Set_Bugs/Set_History/Add_Custom_Section, Add_Subcommand, Shortcuts.Append ×2, flux
de sérialisation) : fonction publique `<Collection>_Count`, Pre de capacité (remplacement à capacité toujours permis
là où il existe), Post (variation exacte du compte), tests. Ces fonctions publiques sont COUVERTES par la décision ;
liste exhaustive au rapport. Inventaire exhaustif délégué d'abord, puis sous-lot dédié R-CAP découpé ; Opus/Sonnet
pour la preuve ; vérifier Add_Argument/Add_Flag/Add_Option/Add_Example (déjà bornés) pour l'uniformité des noms.

**A-U5e-18 (HUMAIN via parent, 2026-12-29) : B.** Bind_Shortcuts rend un record PRIVÉ de résultat (vecteur réécrit,
Expanded, Original_Token, Provider_Name, Outcome) avec lecteurs `…_Of` (UTF_8_String pour les textes) ; tous les
appelants adaptés (exemple command-shortcuts compile-only, Run_With_Argv, tests) ; 1 type + lecteurs publics couverts,
au rapport ; test non-ASCII des lecteurs. (Rappel parent A-U5e-17 : redessiner le stockage métadonnées/auteurs UNE fois
dans R-CAP, couverture root_command.ads traitée là, sans test artificiel ni exemption.)

## Q-U5e-19 (orchestrateur, 2026-12-29) — périmètre de A-U5e-17 (extras de l'inventaire)
A étendre aux points 1-2 + Pre'Class pour les Add dispatchants ; B liste initiale seulement, extras → KI ; C point 1 seul. Envoyée.

**A-U5e-19 (HUMAIN via parent, 2026-12-29) : A.** A-U5e-17 étendue aux points 1 (Set_Handler ×2 avec remplacement à
capacité, Add_Exit_Code, Set_Section_Order) et 2 (Add_Alias_For, Add_Validator ×6, Value_Vectors.Append,
Completion.Append, Translator_Failure.Add_Sensitive_Value, Condition_Interface.Add, puits de Diagnostics), même patron,
au rapport ; point 3 : `Pre'Class` de capacité sur l'Add abstrait des fournisseurs de raccourcis (contrat imposé aux
implémentations utilisateur, documenté spec + rapport). Add_Author borné à 64 (cohérent avec le dump), test du 65e
refusé par la Pre. Puits de Diagnostics internes : si appelés QUE par le framework, une Pre que le framework prouve
suffit (pas de compteur public inutile si un compteur existant ou la structure l'exprime) — au cas par cas avec Astra,
sans nouvelle question tant que c'est ce patron. Découper en lots supplémentaires.

## Q-U5e-20 (orchestrateur, 2026-12-29) — R-CAP : remplacement à capacité sans lecteur de présence ; String_Type_Array
(a) Priorités de catégorie et Set_Bugs/Set_History : aucun lecteur public ne dit « déjà présent ». A surcharges
`<Collection>_Count (Root, Clé)` (0 ou 1) ; B prédicats Has_… ; C Pre stricte sans remplacement. (b) String_Type_Array
(public, sans anystrings) : A garder ; B renommer Text_Array. Envoyée au parent.

**A-U5e-20 (HUMAIN via parent, 2026-12-29).**
- (a) = A : compteurs à clé `Command_Category_Priority_Count (Root, Category)`, `Option_Category_Priority_Count (Root,
  Category)`, `Doc_Fact_Count (Root, Command, Kind)` → 0 ou 1 ; Pre `…_Count (Root, Clé) = 1 or else …_Count (Root) <
  Max_…` ; tests à plein (remplacement réussi, priorité 0 comprise) ; au rapport.
- (b) : renommer String_Type_Array → Text_Array (spec, alias concrete_effects, 5 fichiers de tests) ; au rapport comme
  renommage public (sous-lot AS).
- (c) (soulevé par le parent) : borne des MÉTADONNÉES de Root_Command ≥ 50 (capacité de main, pas de régression) ; 16
  refusé ; valeur cohérente avec la sérialisation/dump, test au maximum et au-delà refusé. Même vigilance pour toutes les
  bornes : aucune inférieure à la capacité effective sur main (priorités, faits du man, auteurs vs dump) ; toute
  réduction = question.

## Q-U5e-21 (orchestrateur, 2026-12-29) — valeurs des bornes jusqu'ici non bornées (faits du man, priorités)
A garder 1024/256/100 ; B monter ; C autre. Envoyée au parent.

**A-U5e-21 (HUMAIN via parent, 2026-12-29) : B.** Métadonnées 1024, faits du man 4096, priorités de catégorie 1024
(commandes) / 1024 (options) ; auteurs 64 (dump). Vérifier que le dump accepte ces valeurs (sinon l'aligner à la hausse
ou STOP + question) ; tests à pleine capacité de durée raisonnable. Doc_Fact_Count exposant Serialization.Doc_Fact_Kind :
couvert par A-U5e-20.a ; vérifier que le `with` Serialization public dans la spec du root ne crée ni cycle d'élaboration
ni dépendance inversée gênante (sinon déplacer le type ou sous-type local) — consensus avec Astra suffit, au rapport.

## Q-U5e-22 (orchestrateur, 2026-12-29) — Pre'Class de capacité sur Shortcut_Provider.Add : primitives de compte
A primitives abstraites nouvelles Shortcut_Count (Self) / (Self, Token) ; B mêmes primitives NON abstraites,
implémentation par défaut sur List, redéfinies par Static/File (recommandée) ; C capacité côté framework seulement
(Failure à plein, pas de Pre'Class ; écart à A-U5e-19). Envoyée au parent.

## Q-U5e-23 (orchestrateur, 2026-12-29) — Completion_Result.Append vs llr_19_config.9 (fait qui dément A-U5e-19)
A retirer Completion.Append de R-CAP (llr_19_config.9 intacte, KI Track 3, recommandée) ; B amender la LLR et
borner en amont (Get_Completion_Values borné, moteur prouvé) ; C borner le résultat au moteur (troncature = changement
de comportement). Envoyée au parent.

**A-U5e-22 (HUMAIN via parent, 2026-12-29) : B.** Primitives NON abstraites Shortcut_Count (Self) et Shortcut_Count
(Self, Token), implémentation par défaut calculée sur List dans le type parent ; Static/File les redéfinissent sur leur
stockage ; Pre'Class `Shortcut_Count (P, Token) = 1 or else Shortcut_Count (P) < Max_Shortcut_Entries` + Post'Class
exacte ; spec documentée : coût de la version par défaut (appel à List) et obligation de cohérence List/Shortcut_Count
pour un utilisateur qui redéfinit l'un ou l'autre ; tests : fournisseur utilisateur minimal (défaut) + Static + File,
remplacement à plein accepté, ajout à plein refusé. Au rapport (divergence moi/Astra tranchée par l'humain).

**A-U5e-23 (HUMAIN via parent, 2026-12-29) : A.** Completion.Append RETIRÉ de R-CAP ; llr_19_config.9 inchangée, aucun
changement d'API ni de comportement ; capacité de la complétion (moteur + vecteurs non bornés de l'appelant) au backlog
Track 3, listée au rapport avec le fait démenti (A-U5e-19 vs llr_19_config.9, completion.ads:147-149) et les lignes
completion-engine.adb:574/609/653/802/862.

## Q-U5e-24 (orchestrateur, 2026-12-29) — registre plein : Run échoue en ajoutant les commandes intégrées
A réserve consommable (capacité utilisateur −5/−6) ; B quotas utilisateur + stockage physique agrandi (pas de
réduction, plus de preuve) ; C hors U5e → KI Track 3. Envoyée au parent.

**A-U5e-24 (HUMAIN via parent, 2026-12-29) : A.** Réserve consommable : constante publique de réserve, Pre d'admission
sur les 3 compteurs (commandes, filles directes de la racine, handlers ; 250/59/251 par défaut), vérification statique
des minima de config (Max_Examples ≥ 5, Max_Options ≥ 2), réserve d'une définition --help par commande ; au rapport.
CONSIGNE HUMAINE associée : « il faudra sérieusement considérer de passer tous les éléments bornés (tableaux / vecteurs
au minimum) en non bornés ». Pour U5e, cap inchangé (A), mais : (1) AUCUN nouveau stockage borné physique là où un
vecteur non borné + Pre suffit (R-CAP-D/E : vecteur non borné) ; (2) au rapport, entrée backlog « Étude : collections
non bornées » (destinataire : lot dédié avant/avec KI-045 et Track 3) : inventaire des stockages bornés physiques de
libs/cli (tableaux fixes, vecteurs formels bornés : Max_Commands, Max_Subcommands, Max_Handlers, Max_Section_Order,
tables d'exit codes, métadonnées 1024, etc.), coût du passage en non borné pour la preuve (AoRTE : Storage_Error, Pre
restantes), effet sur la réserve d'A-U5e-24.

## Q-U5e-26 (orchestrateur, 2026-12-29 ; envoyée sous le n° 25, renumérotée) — R-CAP-E : Add_Alias_For (raise sur conflit) et Value_Vectors.Append
(a) Add_Alias_For : A observateur public de compatibilité dans la Pre ; B raise gardé, exception AoRTE au backlog ; C
le conflit remplace. (b) Value_Vectors.Append (instances formelles) : A Pre du conteneur formel existante suffit (aucune
entité) ; B façade bornée. Envoyée au parent.

**A-U5e-25 (HUMAIN via parent, 2026-12-29) — stockage borné des métadonnées du root (point soulevé après A-U5e-24).**
GARDER le tableau privé borné des métadonnées (1024) dans U5e ; le lister EN TÊTE de l'étude « collections non
bornées » au rapport.

**A-U5e-26 (HUMAIN via parent, 2026-12-29).**
- (a) = A : Add_Alias_For : observateur public nouveau (Alias_Value / Is_Alias_Compatible — un seul si suffisant) +
  Alias_Count (total et par alias) ; Pre `(Alias_Count (Alias) = 1 and then compatible) or else Alias_Count <
  Max_Aliases` ; raise supprimé ; tests (redéclaration compatible acceptée, conflit refusé par la Pre, capacité) ; preuve
  au VPS ; table de 64 listée dans l'étude « collections non bornées ».
- (b) = A : Value_Vectors.Append : rien à ajouter (Pre du conteneur formel + Length) ; au rapport.

## Q-U5e-27 (orchestrateur, 2026-12-29) — doublons d'un jeton chargés par Load (File_Shortcut_Provider)
A la dernière gagne dès Load (état 9cdea17d, règle nouvelle + clause LLR) ; B dédoublonnage à la création en gardant la
PREMIÈRE (comportement d'avant conservé, plus aucun doublon) ; C dédoublonnage en gardant la dernière. Envoyée au parent.

## Q-U5e-28 (orchestrateur, 2026-12-29) — puits alimentés par des flux amont non bornés
Condition_Interface.Add, Translator_Failure.Add_Sensitive_Value (+ D3 Diagnostics probablement) : A hors R-CAP, vers
l'étude « collections non bornées » / Track 3 (recommandée) ; B borner chaque flux amont (nouvelles Pre publiques).
Post ajoutée à Command.Subcommand_Count (≤ Max) : info. Envoyée au parent.

## Q-U5e-29 (orchestrateur, 2026-12-29) — Add_Alias_For : appelant dans completion-shells-* (hors périmètre)
A autoriser une Pre sur Register_Catalog_Aliases (completion-shells-arguments.ads/.adb) ; B exception déclarée, sans
Pre de capacité sur Add_Alias_For ; C Pre d'Add_Alias_For seulement de compatibilité (pas de capacité). Envoyée au parent.

**A-U5e-27 (HUMAIN via parent, 2026-12-30) : B.** Dédoublonner à la création du File_Shortcut_Provider en gardant la
PREMIÈRE entrée de chaque jeton (comportement d'avant pour Load) ; ensuite aucun doublon : Add (remplacement), Remove,
Lookup, Shortcut_Count cohérents par construction ; le bug « shortcut add ne prend pas effet » reste corrigé ; clause LLR
« la première entrée chargée gagne » sous hlr_7_cli_shell.2 (consensus, au rapport) ; spec shortcuts.ads alignée
(commentaires ~183-185/249-250 : remplacement par Add, première au chargement) ; tests : Load avec doublons → première
gagne, puis Add remplace, Remove supprime l'unique entrée ; borne Shortcut_Count respectée au chargement (doublons non
comptés). Écart E-U5e-4 (9cdea17d sans avis aveugle préalable) au rapport.

**A-U5e-28 (HUMAIN via parent, 2026-12-30) : A.** Condition_Interface.Add, Translator_Failure.Add_Sensitive_Value et les
puits de Diagnostics (D3) restent des vecteurs NON bornés, sans Pre de capacité (limite = mémoire) ; inventaire + flux
amont au rapport et dans l'étude « collections non bornées » / Track 3. Post `Subcommand_Count <= Max_Subcommands` : OK
(consensus).

**A-U5e-29 (décision PARENT, périmètre, 2026-12-30) : A.** completion-shells-* est dans le périmètre U5e depuis le merge
du lot outillage ; poser la Pre sur Register_Catalog_Aliases et vérifier que ses appelants l'établissent ; revue, au
rapport. Sous-lot G docs : OK.

**A-U5e-30 (HUMAIN via parent, 2026-12-30) : A pour les deux diffs de clôture** (vérifiés par le parent : retraits
seuls, `git apply --check` OK). (1) workflow/utf8-u5e/closing-ratchet-ki052.diff → commit dédié « chore(spark): … » ;
(2) workflow/utf8-u5e/closing-baseline-cli.diff → commit dédié « chore(proof): … » UNIQUEMENT si la preuve froide de
clôture sur la tête finale redonne exactement ces 65 findings (sinon nouveau diff au parent). Contenu inchangé ; sha256
des fichiers commités au rapport.

## Q-U5e-31 (orchestrateur, 2026-12-30) — pre-review du closing : COMMITS (3 « Revert ») et MASKING (15 SPARK_Mode Off)
A waiver `PRE_REVIEW_ALLOW=COMMITS,MASKING` (recommandée) ; B réécrire les 3 sujets + closing complet ; C waiver COMMITS,
retrait des Off. Envoyée au parent.

**A-U5e-31 (HUMAIN via parent, 2026-12-30) : A.** Waiver `pre-review:BASE=main:PRE_REVIEW_ALLOW=COMMITS,MASKING` pour le
re-run de pre-review d'U5e ; liste exacte au rapport (3 reverts e2b5666c/0aae5555/fa534a46 ; 15 SPARK_Mode Off avec leur
décision A-U5e-14 / A-U5e-8.2 / seam ; 9 NEEDS-EVIDENCE). Ordre : (a) corriger docgen (cause + test de régression) ;
puis commits baselines + rapport ; puis re-run court sur la tête finale : test (complet), prove + prove-diff-* si du code
a changé, reqs, pot, dco, pre-review avec ce waiver, ci-local-fast ; puis « prêt à merger » (run ids, SHA testé, diff
testé→tête hors workflow vide).

## Q-U5e-32 (orchestrateur, 2026-12-30) — COMMITS n'est pas waivable (tools/pre_review.sh:25)
A réécrire les 3 sujets « Revert » (rebase non interactif, arbres identiques) + closing complet ou re-run court ;
B merge avec COMMITS rouge documenté ; C squash-merge. Envoyée au parent.

**A-U5e-32 (HUMAIN via parent, 2026-12-30) : reword + re-run court.** Sauvegarde locale backup/u5e-pre-reword sur
98520978 ; réécriture NON interactive des SEULS sujets des 3 reverts (corps et Signed-off-by gardés) ; preuve : diff
98520978 → nouvelle tête VIDE et tree ids égaux ; push de la branche vers le bare VPS uniquement (jamais origin) ;
re-run court : pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING, dco, reqs, test ; « prêt à merger » avec les run ids
(closing f322e3f3 sur 4a779dd2, re-run 9c938914/1920af5f sur 98520978, et ce re-run) + égalité des arbres. Backlog
Outillage : accepter `revert` (ou un sujet de revert conforme) dans le contrôle COMMITS ; documenter que COMMITS n'est pas
waivable.
