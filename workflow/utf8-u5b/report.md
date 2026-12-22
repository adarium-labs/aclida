# utf8-u5b — rapport de lot (prêt à merger)

**Statut : Prêt à merger.** Le S7 est clos : closing complet vert sur le VPS (§ b), la tour étant hors ligne
(A-U5b-54), puis run final vert au HEAD 6cf68e32 (ci-local-fast, pre-review, dco, reqs ; § b).

**But du lot.** Migrer en `UTF_8_String` l'API publique de `arguments`, `command`, `options`, `context`,
`prerequisites` et `validation` de libs/cli, avec tests, exigences et documentation (ADR-0045 : une seule
représentation de chaîne, UTF-8).

**Base et tête.** Branche `feat/utf8-u5b-arguments-command`, base `main` = 52ab9876 (rebasée). Tête au moment de la
rédaction : c2253c30, plus le présent commit. `origin/main..HEAD` compte 265 commits avant ce commit (266 avec lui) :
81 de code (feat, fix, refactor, test, style, chore), 173 `docs(workflow)` (174 avec ce commit) et 11 autres
documentations (`docs(...)`, `chore(i18n)`).

**Historique réécrit (accord du parent, branche non publiée).** La sauvegarde locale
`backup/u5b-pre-squash-346c5db1` pointe l'ancienne tête 346c5db1. Six commits qui s'annulaient ont été retirés :
b891c5b7 et 39ef9e94 (`Get_Default_Value` abstraite, expérience annulée), 20772b48 et 8538fe51 (son test), 1af50b23 et
85980416 (borne de `Validate_All` par contrat, annulée par A-U5b-53-15). L'arbre de la nouvelle pointe 1919fd70 est
identique à celui de 346c5db1. Les commits postérieurs à b891c5b7 ont changé de hash : les hashes de ce rapport et des
journaux antérieurs à la réécriture (`notes.md`, `questions.md`) pour le S7 se retrouvent dans la branche de
sauvegarde. Les hashes du rattrapage de couverture S7 en § a sont les hashes actuels.

## a. Commits

Lecture : sous-lot, commits de code (hashes courants de `git log origin/main..HEAD`), verdict final de la revue
Terra (id du commit relu, round), refus de revue P0/P1 (rounds rejetés), puis gate VPS. Les `docs(workflow)` (173)
ne sont pas listés un par un : journal, questions, revues et handoffs.

| Sous-lot | Commits de code | Revue : verdict final | Refus P0/P1 | Gate VPS |
|---|---|---|---|---|
| S2d prérequis | c523a7e7, 0f37baec, 6d7515f4, f066559a, b3e49a30 | SHIPS, Terra 16c09134 (r1) | 0 (2 échecs gate) | 9/9 RC 0 @d15886f6 |
| S2b-1 Value_Slices | 4e6ae97b, 65c1fce9, 65d6b0b1, da5e0800, 6f3c5fcd, f4c8e944 | SHIPS, Terra e9124aa5 (r2) | 1 (ea8dddb6) | 4187f2bf, puis format 340c2de4 ; prove-diff cli 112 = 112 |
| S2b valeurs parsées | 77ce588c, 0643fe53, ff2137b3 | SHIPS, Terra eaaf04f7 (r2) | 1 (92beafb7) | 1 échec (format) |
| S2b-3 implicites | f188c356, c111612a, 07554489, 052f0643 | SHIPS, Terra 85416085 (r4) | 1 (125e5d92) | 9/9 RC 0 @82d144a9 ; build, test, pre-review 0 @b4619805 |
| S1a-1 fournisseurs | 3eeac199, 55617a5b | SHIPS, Terra f028cc16 (r1) | 0 | 8/9 @79ab4e4b ; build-dev, test-cli, pre-review 0 @d2e95c70 |
| S1a-2 primitives | 7a2a8391 | SHIPS, Terra f960c0d1 (r1) | 0 | 9/9 RC 0 @2fcf1a12 ; prove-diff cli 112 = 112 |
| S1a-3 borne AoRTE | ca3f2347 | SHIPS, Terra 4384737d (r1) | 0 | 1 échec (disque VPS) ; repris : 9/9 RC 0 @f82cfa1e (run 6fc68e4b) |
| S2c Extended_Option, noms, AST | 272203c0, 3bc582e7, 7ed38fa6, 182658b6, 654d8c3e, 12e316f7, 07804bf4 | SHIPS, Terra e5cf78b4 (r4) | 3 (7e2d671d, 20c3cd69, d41aa30d) | 9/9 RC 0 @f82cfa1e (run 6fc68e4b) |
| S3 Command | 37849dbb, 711a1d5b | SHIPS, Terra 26dadf07 (r2) | 1 (f51a469a) | 8/9 @ff6d0041 (run cb532856) ; 2 déplacements (A-U5b-22) |
| S1b-2a textes déclaratifs | f553fc66 | SHIPS, Terra 6564debc (r1) | 0 | 8/9 @ff6d0041 (run cb532856) |
| S1b-2b collections | e02af50f, 70ec4cce | SHIPS, Terra 555e4304 (r2) | 1 (d1546250) | build, test, pre-review 0 @346805fa |
| S4a nom de contexte | 6a5c61dc | SHIPS, Terra febaa4ce (r1) | 0 | 7/8 RC 0 @f1146a85 (run 436f6ede) ; 3 FIXED, 2 NEW |
| S4b métadonnées | 9e9020e6, 8c372ee4, 9929c50a | SHIPS, Terra 482823a2 (r4, clôture ; r2 e68f81e5 et r3 add9194e DO NOT SHIP) | 2 | 7/8 RC 0 (run 52136f6b, avant correctifs) |
| S4c prérequis, message | 49f84f01 | SHIPS, Terra 4e741547 (r1) | 0 | 7/8 RC 0 (run 13662989) |
| S4d texte d'échec borné | 164d6321, 7466c306, 3ddbc845, 00b583e8 | SHIPS, Terra e5244de0 (r2) | 1 (b993e4ae) | 7/8 RC 0 @2c2c389a (run 457aacb7) ; 3 FIXED, 2 NEW |
| S5a descriptions, Value_Vectors | 0b1b5038, 5c1507b1, 4a3e6216 | SHIPS, Terra 4055e3a8 (r3) | 1 (54a6ab92, 3 P1) | run fb742028 @e47f8c1c : 8/9 (MASKING) |
| S5b callbacks, Image | c2b590c2 | SHIPS, Terra 4902b50f (r1) | 0 | 7/8 RC 0 (run 20407626 @358cda3f) ; A-U5b-22 seul |
| S5c rendus, conditions et effets | e52098f5, c915717e, 3cb757f5 | SHIPS, Terra 482823a2 (r1 ; P3 format corrigé e9014f91) | 0 | couvert : run 457aacb7 @2c2c389a et 6272ca8f @e57ab641 |
| S5d règles typées | 980e5511 | SHIPS, Terra fe86c6d2 (r1) | 0 | couvert : run 0d289f58 @e47f8c1c et 6272ca8f @e57ab641 |
| S5e validation, capacités | 4ec76e4b, 9952a092, a8e5cacf, a13bafa6 ; common 81fade1b | SHIPS, Terra 9d1a9599 (r3) | 2 (d4a4de52, c437a065) | 10 étapes RC 0 sauf prove-diff-cli (2 NEW) @dbf1522e (run c1588483) |
| S6 exigences, docs, pot | 64404bb7, 2287df75, f8337bb9 ; docs e57ab641, 926b6b19, 789f8f7a, dd92f600, 3faa5d47, bee334ee, 7b5c0a24 | SHIPS, Terra 450e7d52 (après r3 fb88d081) | 0 P1 (P2 doc seuls : 30bf2cff, 7cf45433, fb88d081) | 15 étapes RC 0 sauf prove-diff-cli (2 NEW) @e57ab641 (run 6272ca8f) ; test-cli 3244/3244 |
| S7 clôture | baseline a7d7e16b (A-U5b-51) ; env_read_failure dbbefce7 (A-U5b-52) ; rattrapage de couverture A-U5b-53 : tests fa4580ac, 894d0785, 218b34f0, 3f49f8c8, 2fc133c5, fbe29568, a7b57984, 274b64af, b1a11391, retraits de code mort d4332778, 78636be5, 99a5e3e0, 4e8c80fe, 11eef6d5, d3f16688, contrats 407a4f61, `Parameterized_Validator (<>)` 076d6679, crate validation_truncation f2959a82 ; check-client 461149c2 ; hygiène a412b4b6 (style), e9575ded (pot) ; sondes c2253c30 | SHIPS, Terra r4 407d6543 (r1 f95736d9 DO NOT SHIP, P2 seul ; r2 bd412406 SHIPS ; r3 9e42f9de DO NOT SHIP, P1-01 `Validate_All` CONFIRMED) | 1 (r3 9e42f9de, P1-01) | closing VPS 21/21 RC 0 @e9575ded (run 6ab5d0e2), § b ; run final au HEAD à remplir |

- S2p (conception du pont de tranches, avis Astra 417faa72) : aucun commit de code.
- Gate S6 vérifié : run `6272ca8f`, head `e57ab641`. Les commits `926b6b19` et `789f8f7a` (docs seules) lui étaient
  postérieurs ; le closing S7 (§ b, @e9575ded) les contient : la question est close.
- Les hashes de gate antérieurs au rebase sur 52ab9876 sont ceux du journal (notes.md), non recalculés.
- Les lignes S2d à S6 précèdent le S7 : leurs hashes n'ont pas changé. Seuls les hashes de S7 cités dans
  `notes.md` et `questions.md` avant la réécriture (voir « Base et tête ») sont à chercher dans la sauvegarde.

## b. Gate de clôture (étape → RC → SHA testé)

Closing complet sur le VPS `heziode@paseo-agents` (la tour est hors ligne : A-U5b-54), run `6ab5d0e2`
@e9575ded23957d8b7c217a1efb7f86dccb42c13d, `state=ok`, `gate_rc=0`. Vérifié par l'orchestrateur sur l'hôte (`.rc` et
`head=`).

| Étape | RC | SHA testé |
|---|---|---|
| build-dev | 0 | e9575ded |
| build-style-dev | 0 | e9575ded |
| build-style-release | 0 | e9575ded |
| build-release | 0 | e9575ded |
| build-all-crates | 0 | e9575ded |
| test-cli | 0 | e9575ded |
| e2e | 0 | e9575ded |
| prove | 0 | e9575ded |
| prove-diff-common | 0 | e9575ded |
| prove-diff-style | 0 | e9575ded |
| prove-diff-reflow | 0 | e9575ded |
| prove-diff-layout | 0 | e9575ded |
| prove-diff-aclida-terminal | 0 | e9575ded |
| prove-diff-cli (111 = 111) | 0 | e9575ded |
| prove-diff-docgen | 0 | e9575ded |
| flow | 0 | e9575ded |
| coverage (« none grown », 90,56 % pour une baseline de 87,34 %) | 0 | e9575ded |
| reqs | 0 | e9575ded |
| pot | 0 | e9575ded |
| dco | 0 | e9575ded |
| pre-review | 0 | e9575ded |

`pre-review` : waiver `PRE_REVIEW_ALLOW=MASKING` (A-U5b-52), limité à `tools/proof_baseline/cli.txt`. TREE, COMMITS
(264), MASKING, TESTS, TRACE et FORMAT PASS ; 25 NEEDS-EVIDENCE informatifs.

**Delta e9575ded..c2253c30.** Seulement `libs/cli/tests/probe_*/` (3 fichiers : sondes de compilation de la CI) et
`workflow/`. Aucune étape du closing ne compile ces sondes ; décision du parent : pas de closing complet refait. Run
final au VPS au HEAD final :

| Étape (run final) | RC | SHA testé |
|---|---|---|
| ci-local-fast | 0 | 6cf68e32 (run 3565ffb9) |
| pre-review (waiver MASKING) | 0 | 6cf68e32 (run 3565ffb9) |
| dco | 0 | 6cf68e32 (run 3565ffb9) |
| reqs | 0 | 6cf68e32 (run 3565ffb9) |

Run final 3565ffb9 @6cf68e32 (VPS) : state=ok, gate_rc=0 ; .rc et head= vérifiés par l'orchestrateur ; pre-review :
TREE, COMMITS (266), MASKING (waiver cli.txt seul), TESTS, TRACE, FORMAT PASS ; 16 NEEDS-EVIDENCE informatifs.

**Runs rouges du S7, pour mémoire.**
- Tour `8d701215` @a7d7e16b : coverage (compilation de env_read_failure) ; pre-review MASKING avant le waiver.
- Tour `9e73fbaa` @90aad76d : ratchet de couverture (~45 violations dans 20 fichiers).
- Tour `36ac1859` : tour hors ligne, aucune étape exécutée.
- VPS `48faa32c` @346c5db1 : pot ; pre-review COMMITS (« Revert ») et FORMAT.
- ci-local-fast `e31cefe8` @e9575ded : sondes de compilation (corrigées par c2253c30).

## c. Décisions prises sans l'humain

### Décisions prises SANS avis Codex préalable (à relire par le parent)

La règle 18 (2026-12-18) impose un avis Codex aveugle avant toute décision non planifiée. Les décisions ci-dessous
ont été prises avant cette règle, ou par précédent. Chacune garde sa validation a posteriori.

| Id | Décision | Validation a posteriori |
|---|---|---|
| A-U5b-11 | Forme `Option_Text` (paquet imbriqué visible, type privé) ; baseline refusée, correction de preuve exigée | Terra 7e2d671d r1 S2c (point 4 : conséquence d'A9) |
| A-U5b-12 | `Matches_Negated` : débordement `Name'First + 2` corrigé par court-circuit sur la longueur | Terra r1/r2 S2c (sémantique équivalente) |
| A-U5b-13 | Noms d'Arguments en UTF-8 dès S1b-1 ; ponts U5a retirés | Terra 20c3cd69 r2 (F2 corrigé) |
| A-U5b-16 | `Unknown_Command_Name` (type privé visible sans opération) ; `Exit_Code_Vectors` supprimé | Terra f51a469a r1 S3 (point 1) |
| A-U5b-17 | Alias courts d'option = vecteur privé de `Character_Type`, profils inchangés | Terra f51a469a r1 et 26dadf07 r2 S3 |
| A-U5b-19 / O-U5b-17 | `Add_Exit_Code` et wrappers suivent le type de l'appelé | Règle Terra d5c12308 appliquée, sans nouvel avis : **à relire** |
| A-U5b-20 | Correction de preuve S3 exigée (baseline et retour du lookup refusés) | Classement Terra 3a6675ef (déplacement d'obligations, Q-U5b-22) |
| A-U5b-23/24/25 | Conversions totales `Text_Seam.Message_Text` ; `Type_Info` et records privés ; contraintes en `Stored_String` | Terra 6564debc r1 S1b-2a (points 1, 2, 4) |
| O-U5b-20 | Forme de S4 : **position formée APRÈS lecture de l'avis Astra 70af048e** (comparaison non aveugle) | Accepté sur le fond par le parent (plan S4 + A9) |
| S7 régressions triviales | Correction sans question des régressions triviales du lot, par analogie avec A-U5b-52 (a) : check-client 461149c2 (client sonde sur l'ancienne API) et sondes de compilation c2253c30 (profils `String_Type`) | Approuvés a posteriori par le parent ; c2253c30 couvert par le delta limité à `probe_*/` (§ b) |
| Q-U5b-53-16 (a) | `Parameterized_Validator` : inatteignabilité de `Function_Value = null` par `(<>)`, `not null` d'`Add_String_Validator` et invariant `Count` ; aucune nouvelle fabrique publique | SANS avis Codex préalable (orchestrateur) ; revue a posteriori Terra r4 407d6543 : SHIPS |
| Réécriture d'historique | 6 commits qui s'annulaient retirés, sauvegarde `backup/u5b-pre-squash-346c5db1` (tête 346c5db1), arbre identique | Accord du parent (branche non publiée) ; voir « Base et tête » |

### Table des décisions

| Id | Décision | Revue Codex |
|----|----------|-------------|
| O-U5b-1 | Adaptations MÉCANIQUES dans help/completion/serialization, root_command, exemples, docgen, tests, imposées par les profils changés (redéfinitions completion-shells-registry.adb:44 incluses) ; Short_Name et lignes U5c exclus | Astra ffb0372b (consensus) + autorisation parent 2026-12-15 |
| O-U5b-2 | Records publics porteurs de texte → privés + constructeurs + accesseurs `UTF_8_String` (ADR-0045 A9, § 3 l. 216-220) ; `Stored_Value` déjà privé : migrer `Text`/`Make`, `Raw` préservé à l'octet | Astra ffb0372b (consensus après correction : ma position initiale « composant Stored_String visible » est illégale, `Aclida.UTF_8_Storage` étant enfant privé) |
| O-U5b-3 | Collections publiques de chaînes → type collection privé à `Element` UTF-8 ; `Aclida.Containers.String_Vectors` pour les résultats de taille connue | Astra ffb0372b (consensus) |
| O-U5b-4 | Constructeurs `Wide_Wide_String` gardés (frontière littéraux), `Hint`/`Delimiters` en texte UTF-8, test d'un délimiteur multi-octet ; sous-types `Declarable_Name`, `Failure_Text`, `Reported_Key` rebasés sur `UTF_8_String`, prédicats métier gardés | Astra ffb0372b (consensus) |
| O-U5b-6 | API de S2d classée conséquence d'A9 (record privé ⇒ constructeurs, accesseurs, emplacement) : enfant public `Prerequisites.Vectors`, `"="` = `Prerequisites_Equal` (préexistant), `Require_Unregistered_Predicate` (remplace l'agrégat `No_Handle`), `Satisfied/Failed/Raised_Evaluation`, accesseurs `<Champ>_Of` | Terra 16c09134 (consensus, SHIPS r1) |
| O-U5b-7 | `Consistent_Occurrence` (prédicat public, utilisé dans la Pre publique de `Context.Record_Occurrence`) : paramètre `Value` gardé, type `String_Type` → `UTF_8_String` seulement (et non `Value_Length : Natural`) | Terra 92beafb7 F3 (« conséquence mécanique, hors surface annoncée ») ; correction = changement de type décidé par ADR-0045 |
| O-U5b-8 | `Aclida.CLI.Env_Reader` (private package, env_reader.ads:27) : `Raw_Reading` gagne `Text_Length`/`Text` pour transmettre le texte réparé typé à root_command sans conversion non prouvée ; extension interne, pas d'API publique | Terra f960c0d1 (consensus, S1a-2 r1) |
| O-U5b-9 | Correction AoRTE du débordement (texte réparé jusqu'à 3 × Argv_Limit = 2 147 483 583 > Substitution.MAX = 715 827 882 ; témoin 238 609 295 octets 0xFF, atteignable par argv, environnement et fournisseurs) : parcours PRIVÉ du texte bien formé dans libs/cli ; `Value_Slices` et `Lexed_Text` acceptent jusqu'à `Conversion.MAX_INPUT_LENGTH`, sans `Scalar_Count`/`Octets_Before` de common sur le texte réparé ; comportement, API et libs/common inchangés | Astra 3623667b (consensus) ; Terra f960c0d1 P2 |
| O-U5b-10 | `Extended_Option` (S2c) : record PUBLIC conservé ; ses 4 textes (`Long_Name`, `Default_Value`, `Description`, `Deprecated_Msg`) et ses 2 collections d'alias regroupés dans un composant de type PRIVÉ (défini en partie privée) avec accesseurs UTF-8 ; `Short_Name : Character_Type` et `Get_Short` inchangés (gel U5c) ; état d'exécution accessible. Affine O-U5b-2 pour ce record : A9 satisfait (aucun texte visible), ~45 sélections au lieu de ~30 sites externes + tests d'états invalides perdus | Astra d9b2c4a1 (consensus) |
| A-U5b-11 | Forme `Option_Text` (paquet imbriqué visible, type privé, imposée par les règles de gel d'Ada) ; mise à jour de baseline refusée, correction de preuve exigée | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r1 S2c `7e2d671d` (point 4 : conséquence d'A9) |
| A-U5b-12 | Débordement `Name'First + 2` de `Matches_Negated` corrigé par court-circuit sur la longueur (pas de garde défensive) | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r1/r2 S2c (sémantique de `Matches_Negated` équivalente) |
| A-U5b-13 | Noms d'Arguments migrés en UTF-8 dès S1b-1 (`Get_Name`, `Get_Long_Name`, `Get_Display_Name`, `Declarable_Name`, `New_Flag`, `Create_Selector`), ponts U5a retirés | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r2 `20c3cd69` (F2 corrigé, changements mécaniques) |
| O-U5b-14 | `Resolution_Result` (command.ads:651) reste PUBLIC ; seul `Error_Name` passe dans un composant de type privé (précédent O-U5b-10) ; 85 lectures externes des autres champs intactes. Typage du nom issu de l'AST : question humaine Q-U5b-15 (défaut : octets exacts gardés en interne, sans accesseur, jusqu'à U5c) | Astra 94164fb1 (consensus) |
| O-U5b-15 | Wrappers publics `Root_Command.New_Root_Command` (ads:180) et `Find_Subcommand` ×2 (ads:1255, 1265) en `UTF_8_String` : propagation mécanique du profil de `Command` (précédent S1b-1) | Terra d5c12308 (consensus) |
| O-U5b-17 | Extension d'O-U5b-15 (A-U5b-19) : `Root_Command.Add_Exit_Code` ×4 (ads:1596, 1603, 1613, 1620) et tout wrapper public de `Root_Command` qui transmet un texte à `Command` sans le transformer suivent le type de l'appelé (liste exhaustive au rapport de S3) | règle Terra d5c12308 appliquée (pas de nouvel avis) |
| O-U5b-16 | Garde `Is_Well_Formed` dans completion-engine refusée (défensive) ; recherche par octets dans un enfant PRIVÉ d'`Aclida.CLI` partagé par `Command` et `Completion.Engine` ; mot de complétion non converti | Terra d5c12308 + Astra e022ae69 (consensus) |
| A-U5b-23/24/25 | Conversions totales par `Text_Seam.Message_Text` (précédent Numeric.Image / S2b-3) au lieu de `To_UTF_8_Text` ; `Type_Info` public + composant privé `Type_Info_Text` ; contraintes chaîne en `Stored_String` ; records déclaratifs privés (`Make_*`, `*_Of`, `Value_Texts`) | SANS avis Codex préalable (par précédent) ; validées a posteriori par Terra r1 S1b-2a `6564debc` (points 1, 2, 4 : couverts, chemin total sans précondition non établie, octets identiques) |
| O-U5b-18 | `Category_Description` (révision de A-U5b-25 pour ce record) : record public, vue complète avant `Category_Access`, textes dans un composant de type privé (limitation GNATprove `unsupported-type-inv-access-type`) ; identité d'accès préservée | Astra 43ae1e5a (consensus) |
| A-U5b-16 | `Unknown_Command_Name` (type privé visible sans opération) accepté ; suppression publique d'`Exit_Code_Vectors` (A9) | SANS avis Codex préalable (écart de méthode) ; validée a posteriori par Terra r1 S3 `f51a469a` (point 1 : « couverts par ADR-0045/A9 et A-U5b-14/16/19 ») |
| A-U5b-17 | Alias courts d'option = vecteur privé de `Character_Type`, profils inchangés (gel U5c) | SANS avis Codex préalable (écart de méthode) ; vérifiée par Terra r1/r2 S3 (`f51a469a` a relevé l'écart du code, `26dadf07` a confirmé la correction) |
| A-U5b-20 | Correction de preuve S3 exigée (baseline et retour du lookup dans command.adb refusés) | SANS avis Codex préalable ; la suite a été classée par Terra `3a6675ef` (déplacement d'obligations → Q-U5b-22) |
| O-U5b-19 | `To_UTF_8 (From_Env.Path)` directs de `aclida_completion_tests.adb:4123,4133` (octets mal formés injectés l.4110-4111, conversion non totale) : PRÉEXISTANTS (d72f5ee3, avant 9c53ef20), non touchés par U5b → backlog, pas de correction dans U5b ; l.4158/4167 sans défaut | Terra 555e4304 (classification aveugle) + orchestrateur (consensus) |
| O-U5b-20 | Forme de S4 (s4-design.md) : `Execution_Context`/`Execution_State` restent publics, textes dans des composants privés (`Stored_String`) + accesseurs UTF-8 (écriture préservée) ; `Metadata_Entry` privée ; `Prerequisite_State.Failure_Message` masqué, non borné ; `Option_Result` : `Value_Text`/`Get_Value` seulement ; troncature A-U5b-2 au plus long préfixe UTF-8 complet ; découpage S4a..S4d | Astra 70af048e + plan S4 + ADR-0045 A9 ; ÉCART DE MÉTHODE : ma position a été formée APRÈS lecture de l'avis Astra (comparaison non aveugle) ; acceptée sur le fond par le parent (couverte par le plan S4 + A9) |
| O-U5b-21 | Q-U5b-31 : preuve de la troncature (A-U5b-2) par lemmes privés `Ghost => Static` (unité `Aclida.CLI.Failure_Cut`, 053a1bf7), aucune `Assertion_Policy` ; appels ghost dans `Cut`/`Kept_Octets` conformes | Astra 871c481a (aveugle) + ma position écrite avant ; parent : accepté avec condition, vérifiée par Terra 5740b8f9 (compilation -gnata dev/release, aucune valeur non fantôme Static, Post/prédicats contrôlés) |
| O-U5b-22 | Q-U5b-32 : Post de présence de `Set_Metadata` par voie interne à libs/cli : comparateur privé `Left = Right or else Simple_Lower (Left) = Simple_Lower (Right)`, clé repliée non stockée, recherche = premier indice ; libs/common intact | Astra 265feb34 (aveugle) + ma position écrite avant ; parent : accepté (revue r3 : relation identique sur « Été »/« été », coût raisonnable) |
| O-U5b-23 | Q-U5b-34 (S4d-2, 51 step limits) : `Failure_Text`/`Reported_Key` RESTENT sous-types publics de `UTF_8_String` (prédicat de longueur) ; seul le PORTEUR du champ est privé, dans une petite unité privée (Stored_String, défaut vide, lecture 'First = 1 et longueur exacte, écriture/ajout à contrats de contenu) ; Post publique de `Bounded_Failure_Text` = A-U5b-2 complète (cas tronqué compris), exprimée sans nommer Failure_Cut ; `Cut` gagne `'First = 1` ; débordements Find / Append_Reported_Key réordonnés ; options tampon 64 Kio et baseline rejetées ; repli : compteur d'octets + invariant | Astra 2f925524 (aveugle) + ma position écrite avant (notes.md 7ede6c7a) |
| O-U5b-24 | Forme de S5 (s5-design.md) : profils UTF-8, textes stockés privés ; `Typed_Rule` : textes Id/Message dans un composant privé + `Id_Of`/`Message_Of` (patron Category_Description, A9) ; `Value_Vectors` vecteur UTF-8 privé ; découpage par familles S5a..S5e. Arbitrages capacités (Is_Truncated) et suppression de `Get_Referenced_Arguments` → Q-U5b-35 (humain) | Astra a657bc63 (aveugle) + ma position écrite avant (de43c096) |
| O-U5b-26 | Forme de A-U5b-35.1 (S5e) : compteurs publics existants `Validator_Count`/`Error_Count` (Post ≤ capacité) ; constructeurs Post compteur = 0 ; `Add_String_Validator` ×3 Pre `< Max_Chain_Validators` ; `Add_Error` ×2 Pre `< Max_Errors` ; `Add_Result` Pre `Is_Success or else < Max_Errors` ; `Is_Truncated` de la chaîne supprimé ; collecte interne de Validate_All garde `Is_Truncated` ; `Add_Arity_Result` propage la Pre | Astra f8af1669 (aveugle) + ma position écrite avant |
| O-U5b-27 | Traçabilité S6 : `Aclida.CLI.Value_Vectors` → nouvelle clause LLR sous hlr_3_cli_validation.6, bornée aux listes UTF-8 ordonnées des descriptions One_Of/Not_One_Of ; `Prerequisites.Vectors` → implemented_by de llr_2_cmd_prerequisites.8 ; pas d'HLR/CONOPS | exploration 6bae54db + Terra 111fa71e (aveugle) + ma position écrite avant |
| O-U5b-28 | `Root_Command.Set_Epilogue`/`Set_Metadata` (String_Type) stockent directement (pas de transmission à Command) → hors O-U5b-17, périmètre U5e (backlog) ; llr_7 reformulée sans identité de type ; llr_17:441 (API inexistante avant le lot) → backlog | Terra 111fa71e (aveugle) + ma position écrite avant |
| O-U5b-29 | Q-U5b-46 (2) : llr_8_parse.70 décrit un comportement observable (octets bruts de la tranche d'origine) vérifié par les 5 tests Test_Text_Bridge_* → ajouter `test` à sa méthode (proof + test) ; commentaires des tests : clause d'origine reçue seulement | Terra f98638e0 (aveugle) + ma position écrite avant |
| O-U5b-5 | Ordre : S2 → S1b → S1a → S3 → S4 → S5 → S6 → S7 ; rechiffrage après S2 | planification (orchestrateur), Astra : ordre feuilles d'abord, convergent |

## Décisions humaines

Réponses données par l'humain (directement ou via le parent), datées dans `questions.md`. Une ligne par
identifiant. Les réponses de l'orchestrateur suivent dans la seconde table.

| Id | Sens |
|---|---|
| A-U5b-1 | `Pre'Class` des primitives d'ingress : `Length (Value) <= Conversion.MAX_INPUT_LENGTH` (3 × Argv_Limit) |
| A-U5b-2 | Post de `Bounded_Failure_Text` : longueur ≤ MAX, marqueur présent, plus long préfixe UTF-8 complet |
| A-U5b-5 | Pont privé de tranches dans `root_command`, en U5b |
| A-U5b-6.1 | Lien tranche typée ↔ valeur de l'AST : précondition testée (précédent A12) ; preuve en U5c |
| A-U5b-6.2 | Fournisseurs de valeurs traités comme entrée externe au point de liaison |
| A-U5b-10 | Assertions locales `Ignore` (Ghost, Post, Loop_Invariant) acceptées pour `Value_Slices` seule |
| A-U5b-15 | `Error_Name` garde ses octets exacts en privé ; typage et accesseur UTF-8 reportés à U5c |
| A-U5b-22 | Baseline cli : 3 lignes FIXED retirées, 2 lignes NEW `command_lookup` ajoutées (112 → 111), ce seul déplacement |
| A-U5b-30 | (A) `Metadata_Entry`, `Metadata_Vector`, `Metadata_Vectors` supprimés ; (B) précondition de capacité sur `Set_Metadata` |
| A-U5b-33 | (c) `Normalized_Key` publique ; abandonnée (voir A-U5b-37) |
| A-U5b-35 | 35.1 (b) : capacités de Validation prouvables (Pre, compteurs publics) ; `Is_Truncated` gardé pour la collecte interne |
| A-U5b-37 | (c) `Set_Metadata` revient à la clé exacte (Post Has/Get) ; autre casse : l'appelant teste `Has_Metadata` |
| A-U5b-39 | (c) surface complète d'`Ada.Containers.Vectors` ; remplacée par A-U5b-42 |
| A-U5b-40 | (a) agrégat borné, deux collectes internes |
| A-U5b-41 | (a) quatre champs de déduplication dans un composant privé à invariant (unité `Failure_Messages`) |
| A-U5b-42 | (a) `Value_Vectors` = sous-ensemble prouvable (remplace A-U5b-39) |
| A-U5b-44 | (b) fonction ghost publique `Position_Index` ; repli (a) `To_Index` NON utilisé (19b9f564) |
| A-U5b-45 | (a1) même algorithme « ajouter ou lever la troncature » dans `Validate_All` et `Bind_Shortcuts` |
| A-U5b-47 | (a) Pre d'`Add_Error` : message ≤ `MAX_ERROR_MESSAGE` (65 536) ; révisée par A-U5b-48 |
| A-U5b-48 | (B) coupe à l'insertion au plus long préfixe UTF-8 complet + marqueur (`Failure_Cut`) ; révise A-U5b-47 |
| A-U5b-49 | (b) corriger l'outil MASKING d'abord, aucun waiver (outil corrigé, 2eb44d85) |
| A-U5b-50 | (a) Post de `Make_Error` dans libs/common, puis Post publiques de libs/cli rétablies |

Réponses de l'orchestrateur (pas d'humain) :

| Id | Sens |
|---|---|
| A-U5b-3 | Planification : S2 découpé en sous-lots compilables (S2a à S2e, puis redéfini) |
| A-U5b-4 | S2a supprimé : stockage et signatures qui l'alimentent migrent ensemble |
| A-U5b-7 | Pas d'helper public `Custom_Predicates_Equal` ; aucune API non décidée ajoutée |
| A-U5b-8 | Seuls P0/P1 bloquent une revue ; F3 (P3) non bloquant |
| A-U5b-9 | F1 (implicites) devient le sous-lot S2b-3 |
| A-U5b-11 à A-U5b-13 | Voir « Décisions prises SANS avis Codex préalable » |
| A-U5b-16, A-U5b-17 | Idem (`Unknown_Command_Name` ; alias courts) |
| A-U5b-18 | Wrappers publics de `Root_Command` en UTF-8 par propagation mécanique (`New_Root_Command`, `Find_Subcommand`) |
| A-U5b-19 | `Add_Exit_Code` ×4 suit le type de `Command` (extension d'O-U5b-15) |
| A-U5b-20, A-U5b-23 à A-U5b-25 | Voir « Décisions prises SANS avis Codex préalable » |
| A-U5b-26 | Forme de la capacité de Validation (Pre, compteurs publics), voir O-U5b-26 |
| A-U5b-27 | `Aclida.CLI.Environment` hors lot U5b (unité U5e) |
| A-U5b-28 | Verdict de preuve de `Environment` requis avant tout choix (règle 5) |

Les numéros A-U5b-21, 29, 31, 32, 34, 36, 38, 43 et 46 n'ont pas de ligne « A-U5b » dans `questions.md` (vérifié par
recherche : 0 occurrence dans `questions.md` et `notes.md`, sauf A-U5b-43 cité une fois dans le texte d'une question) ;
leurs décisions figurent en § c sous les identifiants O-U5b-21, 22, 23 et suivants.

### Expériences annulées

- **`Get_Default_Value` abstraite** (A-U5b-53-14). Essayée pour supprimer le corps de base inatteignable, puis mesurée :
  `Argument` et `Flag` devaient redéclarer l'opération, et chaque corps `("")` est aussi inatteignable que celui de
  base. La couverture de `arguments.ads` passait de 1 violation à 2, et toute extension utilisateur devait aussi la
  redéclarer. Annulée : l'opération reste non abstraite, `Get_Default_Value` est inchangée (1 violation, déjà en
  baseline). Piste restante : voir backlog U5c / Track 3.
- **Borne de `Validate_All` par contrat** (A-U5b-53-15). Pre qui lève `Assertion_Error` si
  `Max_Collected_Errors < Max_Chain_Validators`, pour retirer la branche « capacité atteinte ». La revue Terra r3
  (P1-01, CONFIRMED) a montré qu'elle casse une configuration non par défaut (`alire.toml`). Annulée ; remplacée par la
  crate de test `libs/cli/tests/validation_truncation` (capacité 1, valeurs exactes), qui couvre la troncature.

## Changements d'API publique (synthèse)
- `Aclida.CLI.Command.Options` : `Option_Alias_Vector` et `Option_Alias_Vectors` SUPPRIMÉS (publics). Justification
  ADR-0045 A9 : les alias longs d'`Extended_Option` étaient des composants publics `String_Type` ; ils passent dans
  le composant privé `Option_Text` (O-U5b-10), lus par `Long_Alias` / `Long_Alias_Count` / `Short_Alias_Count`
  (ajoutés). Classé conséquence d'A9 par Terra r1 S2c (point 4).
- `Extended_Option` : `Long_Name`, `Default_Value`, `Description`, `Deprecated_Msg`, `Short_Aliases`, `Long_Aliases`
  remplacés par `Texts : Option_Text.Texts` (privé) ; `Short_Name`, `Get_Short` et l'état d'exécution inchangés.
- `Value_Vector` : éléments `String_Type` → `Option_Values.Stored_Value` (O-U5b-3).
- `Has_Long` : désormais à corps (accesseur).
- Prérequis (S2d, O-U5b-6), primitives d'`Abstract_Argument` (S1a-2, A-U5b-1), noms d'Arguments (S1b-1, A-U5b-13),
  `Consistent_Occurrence` (O-U5b-7) : `String_Type` → `UTF_8_String`.
- `Aclida.CLI.Command` (S3) : getters, `Make_*`, `Add_Alias`, `Set_Long_Description`, `Set_Deprecated`,
  `Matches_Name`, `Find_Subcommand`, `Resolution_Error_Result`, `Resolve_Arguments` en UTF-8 ; `command.ads:55`
  `private with String_Types` (dépendance publique retirée, Terra r2 : admissible) ;
  `Root_Command` : `New_Root_Command`, `Find_Subcommand` ×2, `Add_Exit_Code` ×4 en UTF-8 (O-U5b-15/17) ;
  `Exit_Code_Entry` rendu privé (accesseurs `Entry_Code`, `Entry_Description`,
  `Entry_From_Style`, `Make_Exit_Code_Entry`) ; instance publique `Exit_Code_Vectors` SUPPRIMÉE (conséquence A9, aucun
  usage hors command.ads, A-U5b-16) ; `Alias_Vector` → `Aclida.Containers.String_Vectors.Vector` (O-U5b-3) ;
  `Unknown_Command_Name` (type privé visible, sans opération, composant `Error_Name`, O-U5b-14 / A-U5b-16) :
  ACCÈS DIRECT à `Resolution_Result.Error_Name` RETIRÉ jusqu'à U5c (décision humaine A-U5b-15).
- `Aclida.CLI.Arguments` (S1b-2a, 2e748731) : `Category_Description` perd ses champs `Name`/`Description` au
  profit de `Texts : Category_Text.Texts` (privé) + `Make_Category`, `Name_Of`, `Description_Of` ;
  `Allowed_Value_Detail`
  et `Enumeration_Value_Info` privés dans `Value_Texts` (`Make_*`, `*_Of`, égalités) ; `Type_Info` : 9 champs texte →
  `Texts : Type_Info_Text.Texts` ; getters/setters Description, Group_ID, Deprecation_Message, Default_Hint, Env_Name,
  Delimiters, `Hint`/`Delimiter_String`, `Split_Option_Value`, `New_Flag`, `Create_Selector.Description` en UTF-8.
  Comportement : une description aux octets mal formés est désormais REFUSÉE par le prédicat `UTF_8_String`
  (`Set_Description`), elle n'est plus réparée en U+FFFD à l'affichage (Terra r1 : conséquence légitime de l'ADR-0045).
- `Aclida.CLI.Arguments` (S1b-2b, 5b116da1) : `String_Type_Vectors` et `String_Type_Array` SUPPRIMÉS (O-U5b-3) ;
  `Text_Lists` ajouté ; `Get_Values`, `Get_Completion_Values`, `Get_Accepted_Values`, `Split_Option_Value`,
  `Make_Enumeration_Value_Info`/`Aliases_Of` en `Aclida.Containers.String_Vectors.Vector` ;
  `Command.Serialization.Set_Authors`, `Root_Command.Set_Authors`/`Get_Authors`/`Should_Early_Exit`,
  `Completion.Engine.Generate_Completions` : vecteur UTF-8 ; `Environment.Decode_Multi_Value` → type local
  `Environment.String_Type_Vectors` (A-U5b-27). Liste vérifiée exhaustive par Terra r1 S1b-2b `d1546250`.
- `Aclida.CLI.Context` (S4a, f1146a85) : `Get_Command_Name`/`Set_Command_Name`, `Get_Value (Option_Result)` en UTF-8 ;
  `Execution_Context.Command_Name` dans le type privé `Command_Name_Text` ; `Option_Result.Value_Text` privé (O-U5b-20).
- `Aclida.CLI.Context` (S4b, cc90debf + correctif) : `Metadata_Entry`, `Metadata_Vector`, `Metadata_Vectors` SUPPRIMÉS
  (A-U5b-30.A) ; `Execution_Context.Metadata` → `Metadata_Store` privé ; `Set/Get/Has_Metadata` en UTF-8 ;
  `Set_Metadata` reçoit la Pre `Has_Metadata (Ctx, Key) or else Metadata_Count (Ctx) < Max_Metadata` et
  `Metadata_Count` est AJOUTÉE (A-U5b-30.B : plus de perte silencieuse au-delà de la capacité).
- `Aclida.CLI.Context` (S4c, f09f5990) : `Prerequisite_State.Failure_Message` → type privé `Prerequisite_Failure_Text` ;
  `Get_/Set_Prerequisite_Failure_Message` AJOUTÉS (UTF-8, sans borne) ; `Mode`, `Last_Index`, `Failed` inchangés.
- `Aclida.CLI.Context` (S4d, 053a1bf7, 72f5b85f, b178d279) : `Failure_Text`/`Reported_Key` sous-types publics de
  `UTF_8_String` (≤ 65 536 / 262 144 octets) ; `TRUNCATION_MARKER` UTF-8 ; `Bounded_Failure_Text (UTF_8_String)` Pre
  'First = 1, Post 'First = 1, ≤ MAX, `Is_Prescribed_Cut` (ghost public à Post complète A-U5b-2) ; AJOUTÉS
  `Is_Prescribed_Cut`, `Failure_Text_Of`, `Reported_Key_Of`, `Empty_Failure_Text`, `Empty_Reported_Key`, types privés
  `Stored_*` ; `Execution_State.Error_Msg`, `Last_Error_Msg`, `Later_Error_Msg`, `Reported_Texts` → `Stored_*` privés ;
  `Get_Error_Message`/`Get_Last_Error_Message` → UTF-8. (Q-U5b-41 peut regrouper 4 champs.)
- `Aclida.CLI.Validation.Descriptions` (S5a, 2b41ecf1) : constructeurs et callbacks de `Walk` en UTF-8 ; `Value_Vectors`
  privé (Empty_Vector, Length, Is_Empty, Element, Append ; Q-U5b-39 sur les opérations retirées).
- Décidés, à appliquer : A-U5b-33 (Normalized_Key, Q-U5b-37 ouverte), A-U5b-35.1 (Pre de capacité de Validation,
  O-U5b-26), A-U5b-35.2 (Get_Referenced_Arguments gardé, vecteur UTF-8 ordonné).
- `Aclida.CLI.Validation` (S5b, d01f8b39) : `Argument_Value_Function` (Condition/Effect_Interface) et formel générique
  `Image` de Typed_Constraints en UTF-8 ; instances integers/modular/enumerations/floats/fixed_point migrées.
- `Aclida.CLI.Validation` (S5c, 52bb69ce, e1aeeca9) : `To_String` (conditions et effets), `Get_Primary_Option_Name`,
  `Rule_Text`, `Fail_With_Message` (effets + façade `Validation.Constraints`) en UTF-8 ; `Get_Referenced_Arguments` :
  `String_Type_Array` → `Text_Vectors.Vector` UTF-8 ordonné, nom conservé (A-U5b-35.2) ; `Fail_Effect.Custom_Message`,
  `Expected`, `Pattern`, `Char_Set` privés (Stored_String).
- Décidés, à appliquer : A-U5b-37 (S4b : commentaire de spec, pas de Normalized_Key), A-U5b-39 (Value_Vectors surface
  complète), A-U5b-41 (4 champs de déduplication dans un composant privé à invariant).
- `Aclida.CLI.Context` (S4d A-U5b-41, 14769f76) : `Execution_State.Error_Msg`, `Later_Error_Msg`, `Later_Truncated`,
  `Reported_Texts` → un champ `Failure : Failure_Record` (privé, invariant de borne de la clé de déduplication, unité
  privée `Aclida.CLI.Failure_Messages`) ; AJOUTÉS `Empty_Failure_Record`, `First_Failure_Text`, `Later_Failure_Text`,
  `Is_Later_Truncated`, `Dedupe_Key`, `Set_First_Failure`, `Add_Failure_Text`, `Clear_Failure_Record` ; RETIRÉS
  `Stored_Reported_Key`, `Empty_Reported_Key`, `Reported_Key_Of` ; magasin de métadonnées délégué à l'unité privée
  `Aclida.CLI.Metadata_Table` (contrats publics des métadonnées inchangés). Capacité perdue décidée (A-U5b-41) :
  réaffectation isolée d'un des 4 champs.
- Décidés, à appliquer : A-U5b-42 (Value_Vectors sous-ensemble prouvable), A-U5b-40 (deux collectes internes).
- Décidés, à appliquer : A-U5b-44 (Value_Vectors : fonction ghost publique de position), A-U5b-45 (procédure
  publique AJOUTÉE `Validation.Mark_Truncated (A)`).
- `Aclida.CLI.Value_Vectors` (S5a, bc1ce6ad, 19b9f564) : unité PUBLIQUE nouvelle (A-U5b-42) ; fonction ghost publique
  `Position_Index` AJOUTÉE (A-U5b-44) ; contrats de navigation, Find (première occurrence), Replace_Element, « & ».
- `Aclida.CLI.Validation` (S5e, 284d4b76 + correctif) : tout en UTF-8 ; Pre de capacité (O-U5b-26) ; `Is_Truncated`
  de la chaîne SUPPRIMÉ ; `Mark_Truncated` AJOUTÉE (A-U5b-45) ; COMPORTEMENT (A-U5b-48, révise A-U5b-47, 424019a5) :
  chaque message coupé à l'insertion au plus long préfixe UTF-8 complet + marqueur (Failure_Cut), borne 65 536, sans
  Pre de longueur ; AJOUTÉS : constantes `MAX_ERROR_MESSAGE`, `TRUNCATION_MARKER`, ghost `Stored_Message`,
  `Is_Cut_Message`, `Errors_Preserved` (+ lemmes Static) ; `Get_All_Errors` Post 'First = 1 (prouvé, SPARK On).
- Docs (S6b, 713a281e) : README, docs/guide, docs/architecture alignés ; docs/tech-specs inchangés.
- `Aclida.Errors.Make_Error` (libs/common, A-U5b-50) : Post AJOUTÉE `Message (Make_Error'Result) = <argument>`
  (renforcement, hors périmètre initial du lot, décision humaine).
- `Aclida.CLI.Option_Values` et `Context.Record_Occurrence` (S2b, S2b-3) : `Make`, `Text`, `Add_Value`,
  `Make_Occurrence`, `Record_Occurrence` en UTF-8 ; `Raw` conservé à l'octet ; implicites (`Get_Implicit_Value`,
  `Set_Optional_Value`) en UTF-8 (O-U5b-2, O-U5b-3, A-U5b-4).
- `Aclida.CLI.Arguments` (S1a, A-U5b-1) : `Add_Value_From_String`, `Add_Value_From_Ingress`, `Rejection_Message`,
  `Get_Default_Value` en UTF-8 ; `Pre'Class => Length (Value) <= Conversion.MAX_INPUT_LENGTH` ; surcharges
  `*_Within_Limit` retirées. `Bind_Config_Providers` (S1a-1) : procédure de corps seulement (root_command.adb:6525),
  aucune spec publique ; `Oversized_Message` reste dans `Aclida.CLI.Ingress` (ingress.ads:42).
- `Aclida.CLI.Validation` (S7, 076d6679, A-U5b-53-11) : AJOUTÉ `type Parameterized_Validator (<>) is private;`
  (validation.ads:243, discriminants inconnus ; vue complète inchangée). Le client passe par les fabriques
  (`Make_*_Validator`) ; la branche `Function_Value = null` d'`Apply` est retirée.
- Retraits du S7 en partie PRIVÉE, donc pas de changement d'API publique : `Resolve_Partial_Command` et
  `Analyze_Context` (completion-engine, A-U5b-53-PUB Q-3) ; `Same_Text` (égalité de stockage d'Arguments, remplacée par
  l'égalité de `Stored`, 4e8c80fe). `Get_Default_Value` n'a pas changé (A-U5b-53-14).
- Couverture vérifiée : S4a à S4d, S5a à S5e, `libs/common` (`Make_Error`), `Value_Vectors` (`Position_Index`),
  `Validation` (`MAX_ERROR_MESSAGE`, `TRUNCATION_MARKER`, `Mark_Truncated`, suppression de `Is_Truncated` de la chaîne,
  `Stored_Message`, `Is_Cut_Message`, `Errors_Preserved`). Aucun autre changement d'API publique n'est recensé dans les
  sources relues (notes.md, questions.md) ; pas de recensement automatique de la surface publique faite (à vérifier :
  non tranchable par ces sources).

## Hors périmètre
Fichiers hors des 34 unités touchés (adaptations mécaniques autorisées par le parent, 2026-12-15) :
| Fichier | Raison |
|---------|--------|
| libs/cli/src/aclida-cli-env_reader.ad? | S1a-2 : texte réparé typé transmis (O-U5b-8, unité privée) |
| libs/cli/src/aclida-cli-completion-shells-registry.adb, help-builder.adb, command-serialization.adb | S1a-2 : redéfinitions et conversions aux frontières (profils changés) |
| libs/cli/src/aclida-cli-commands-root_command.adb | S2b-2, S2b-3, S1a-1, S1a-2 : pont Value_Slices et sites qu'il alimente (A-U5b-5), liaison fournisseurs (A-U5b-6.2) |
| libs/cli/src/aclida-cli-execution.adb | S2d : une conversion `To_String_Type` au site d'appel (accesseur UTF-8) |
| libs/cli/src/aclida-cli-command-serialization.adb | S2d : lecture par accesseurs (record privé) |
| libs/cli/tests/src/aclida_command_serialization_aclida2_tests.adb, aclida_i18n_tests.adb, aclida_middleware_outcome_tests.adb | S2d : constructeurs/accesseurs à la place des agrégats/composants |
| libs/cli/examples/{prerequisites,doc_producer_demo,showcase_app} | S2d : constructeurs à la place des agrégats |

## d. Exemptions et baselines
- Aucune exemption. Un seul waiver `pre-review` : `PRE_REVIEW_ALLOW=MASKING` (A-U5b-52 (b), décision humaine),
  limité au changement de `tools/proof_baseline/cli.txt` (a7d7e16b). A-U5b-49 avait corrigé l'outil MASKING (commit
  2eb44d85, ancêtre de la tête).
- Baseline cli (`tools/proof_baseline/cli.txt`) : décision humaine A-U5b-22 (2026-12-18), pour le SEUL déplacement
  d'obligations vers `Aclida.CLI.Command_Lookup`. Commit dédié a7d7e16b (A-U5b-51 (a), minimal) : 3 lignes FIXED
  retirées (`aclida-cli-command.adb` ×2 « loop invariant » Current_Id/Sub_Id, `aclida-cli-command.ads` « Make_Topic »),
  2 lignes `aclida-cli-command_lookup.adb` « precondition might fail » ajoutées ; cli.txt passe de 112 à 111 lignes.
  `prove-diff-cli` : 111 = 111 au closing (§ b). Q-U5b-51 existe dans `questions.md` (l. 1594).
- Baseline de couverture : non modifiée (A-U5b-53) ; le closing indique « none grown » (90,56 % pour 87,34 %).
- Décision humaine A-U5b-10 (2026-12-17) : politique d'assertions locale de `Aclida.CLI.Value_Slices`
  (`Ghost`/`Post`/`Loop_Invariant => Ignore`, value_slices.ads:41, value_slices.adb:13, lemmes) ; contrats prouvés,
  non vérifiés à l'exécution ; le reste de libs/cli garde `-gnata`.

## e. Backlog et reports

Consolidé par destinataire. Chaque entrée renvoie à sa décision.

### U5c
- `Short_Name : Character_Type` (`Extended_Option`, `Get_Short`) : gelé jusqu'à U5c (O-U5b-10). Les sites hors
  périmètre (help-builder, completion-engine, command-serialization, tests completion) restent à migrer là.
- `Resolution_Result.Error_Name` : typage UTF-8 et accesseur public (A-U5b-15). Octets exacts en privé d'ici là.
- `Aclida.CLI.Types.Validation_Failure` (types.ads:76) encore en `String_Type` (A-U5b-45).
- Preuve du lien entre la tranche typée du pont `Value_Slices` et la valeur de l'AST (contrats de position du
  lexer et du parser, `Assign_Locations`) ; retirer alors la précondition testée et le pont (A-U5b-6.1).

- `Get_Default_Value` / `Default_Count` de `Abstract_Argument` (arguments.ads:1263-1282) : corps de base inatteignable
  (1 violation, dans la baseline). Piste : les sortir dans une interface réservée aux types typés, le pipeline testant
  l'appartenance à la classe ; changement d'API public. Décidé gardé en l'état par A-U5b-53-14 : piste Track 3 / U5c.

### U5e
- `Root_Command.Set_Epilogue` et `Set_Metadata` (magasin `Root.Metadata_Map`) encore en `String_Type` (O-U5b-28).
- `root_command.adb` ~712, `Winner_Tokens` des raccourcis : `Text_Seam.To_UTF_8_Text` sans borne établie
  (AoRTE ; antérieur au lot, ec1ac17a).
- `Aclida.CLI.Environment` : unité U5e, hors lot (A-U5b-27).

### libs/common
- `Aclida.UTF_8.Case_Mapping.Simple_Lower` : Post de bien-formation UTF-8 et idempotence (A-U5b-37).
  Les ajouter permettrait une clé normalisée publique ; A-U5b-33 est abandonnée.

### Outillage
- Crates de test à configuration non par défaut (`env_read_failure`, `validation_truncation`) : modèle à factoriser
  (projet d'extension `seam/`, copie de la configuration de crate ou corps substitué, branchement manuel dans
  `TEST_CRATES`, `COVERAGE_CRATES` et le Makefile ; A-U5b-53-15).
- Étape `coverage` absente des lignes rapides et de ci-local-fast (A-U5b-53) : la régression de couverture du lot
  (~45 violations, 20 fichiers) est restée invisible jusqu'au closing. À ajouter.
- `check-client` (tools/check_client_no_ada2022.sh) absent du closing : son client sonde appelait encore l'ancienne API
  (corrigé 461149c2), vu seulement par `gmake test`. À ajouter au closing.
- Étape `test-cli` du closing (A-U5b-52) : ne compile ni ne lance la crate `libs/cli/tests/env_read_failure` (seul
  `coverage` la compile) ; la régression corrigée en dbbefce7 a ainsi échappé à tous les gates du lot. À ajouter.
- Dérive de format de la capture de preuve (A-U5b-51) : la capture `-k` n'émet plus les suffixes
  `[provers reached step limit …]` / `[gave up]` (83 lignes de cli.txt) et 2 textes de aclida-cli-parsing-parser.ad?
  perdent « (e.g. when Index = Token_Index'Last) » ; baseline mise à jour au minimum (5 lignes) ; normalisation à faire.
- Cache des VC : résultats périmés (cause des échecs S5e, `.proof-cache` non vidé par `--clean`). Correction
  attribuée au mini-lot proof-cache-key (52ab9876) : mergé (main 52ab9876), branche rebasée dessus.
- Dérive de format de la baseline (suffixes `[provers …]`) : même entrée que la dérive de la capture ci-dessus (diff
  complet cité en Q-U5b-51 ; 160 lignes de format).
- Ajouter au closing : `check-client` ; les sondes de compilation (`check_help_surface.sh`, `check_framework_only.sh`,
  `check_execution_context.sh`), que seule `ci-local-fast` compile (régression vue au run `e31cefe8`) ; `coverage` dans
  les lignes rapides ; `test-cli` doit compiler `env_read_failure` et `validation_truncation`.
- `libs/cli/tests/probe_conversion_seam` n'est lancée par aucune étape et ne compile probablement plus (l'unité
  `Conversion_Probe` a disparu ; citée dans `docs/proof/boundaries.md:188`) : à supprimer ou réparer.
- Les exemples `libs/cli/examples/alire` et `config` ne sont compilés par aucune étape CI (pas de `tests/` e2e, non
  construits par `build_all_crates`).
- Crates de test à configuration copiée (`env_read_failure`, `validation_truncation` : `aclida_cli_config.ads` à
  régénérer à la main) : modèle à factoriser.
- LLR dérivée possible pour la troncature de `Validate_All` : les tests de `validation_truncation` sont tracés `none`.
- `tools/remote_gate.sh:690` plante sur un `.meta` vide au lieu de marquer l'étape en échec. La rétention des
  archives de preuve met à la corbeille sans jamais la vider (disque VPS plein le 2026-12-17).
- `Run_With_Limit` et `Internal.Run_With_Limit` n'expriment pas `Limit <= Substitution.MAX_INPUT_LENGTH` en
  précondition (appels actuels conformes).
- Tests completion préexistants : `aclida_completion_tests.adb:4123,4133` convertissent par `To_UTF_8` direct un texte
  mal formé (O-U5b-19). À traiter par le lot propriétaire, non corrigé dans U5b.

### Track 3 (preuve)
- `command_lookup` (A-U5b-22) : risque préexistant. Les identifiants de `Subcommands` ne sont pas prouvés valides
  (`Is_Tree` ne borne que les liens vers les parents). Obligations à `aclida-cli-command_lookup.adb` l.24
  (`Named_Like`) et l.42 (`Find_Subcommand_Text`). Pistes : invariant de type sur `Command_Registry`, ou `Is_Tree`
  étendu aux enfants.

### Autres
- Rendus internes `Render_Text` des effets encore en `String_Type` ; `Message_Text_Of` à la sortie (S5c).
- Chemin de troncature de `Validate_All` : testé par la crate `libs/cli/tests/validation_truncation` (capacité 1,
  A-U5b-53-15), pas avec les capacités par défaut.
- Quatre tests `Test_Implicit_Bridge_*` n'assertent pas le brut exact de l'implicite (Terra r4 S2b-3, P2).
- Pragmas `Assertion_Policy … Ignore` : règle à proposer pour ADR-0046 ou amendement (U7), avec régularisation de
  `libs/common/src/aclida-os_ingress_decoding.ads:44` (A-U5b-10).
- `requirements/llr/llr_17_env.yaml:441` cite `Set_Option_Category_Description`, inexistant avant U5b (O-U5b-28).

## Nouveaux msgid .pot
Aucun nouveau msgid. Les références `#:` sont régénérées (commit `f8337bb9`, `chore(i18n)`).
