# utf8-u5d — rapport de lot (prêt à merger)

**Statut : Prêt à merger.** Tous les sous-lots sont `oracle-passed` (notes.md § Journal) ; la clôture D6 est verte sur
le VPS et en local au SHA abe83a7a (§ b). Le run léger final sur la tête documentaire 1f3fea07 est vert (§ b).

**But du lot.** Migrer en `UTF_8_String` les unités `help*`, `completion*`, `command-serialization*` et `shortcuts*`
de `libs/cli`, avec tests et traces `requirements/` (ADR-0045). Remplacer les 6 sites `Conversion_Boundary.To_Wide`
du périmètre par le décodage `Aclida.UTF_8`, et rendre `To_Json_String` conforme à `llr_21_command_ir_json_dump.12`.

**Base et tête.** Branche `feat/utf8-u5d-help-completion`. Base `main` = `origin/main` = 4bb38d09 (U5c mergé).
Tête au moment de la rédaction : c2411759, plus le présent commit. `git rev-list --count origin/main..HEAD` donne
119 commits avant ce commit (120 avec lui).

| Catégorie | Commits | Détail |
|---|---|---|
| Code | 55 | refactor 21, test 15, fix 12, style 5, chore(i18n) 2 |
| `docs(workflow)` | 53 (54 avec ce commit) | journal, questions, revues, handoffs |
| Autres documentations | 11 | docs(cli) 8, docs(reqs) 2, docs(proof) 1 |

**Historique.** Les hashes de notes.md et de questions.md antérieurs au rebase sur U5c (14a155d4, puis c60a125f)
sont ceux d'avant réécriture ; les hashes de ce rapport sont les hashes courants de `git log origin/main..HEAD`,
sauf les SHA de gate des sous-lots P1 à P5, qui sont les SHA réellement testés (pré-rebase). Sauvegarde locale
`backup/u5d-pre-rebase-ab22f416` (notes.md, 2026-12-26) : à supprimer après le merge, avec l'accord du parent.
Étape `dco` : 118 commits signés au SHA abe83a7a (notes.md § runner VPS bae963aa) ; aucun co-auteur.

## a. Commits

Lecture : sous-lot, commits de code (hashes courants), verdict final de la revue Terra (id de l'agent, round),
refus de revue P0/P1, gate VPS (run, SHA testé, verdict). Les `docs(workflow)` ne sont pas listés un par un.

| Sous-lot | Commits de code | Revue : verdict final | Refus P0/P1 | Gate VPS |
|---|---|---|---|---|
| S0 plan | (docs seulement) 063c05a8, 7c2f69e2, ed9ac450 | Astra 252abe29 (découpage) | 0 | — |
| P1 Help.Layout, List_Layout, Renderer partiel | b4616e37, 7a935605, 1bcef2df, c16991f3, afc451d4 | SHIPS, Terra 3753dd0c (r1) | 0 | run 8fe5f673 @364276a8 ok ; prove-diff cli 111 = 111 |
| P2 Shortcuts, Handle, Callbacks | 1e233f3d, 9229c7d8, 2a347fe0, bab7c054, 53c197b7 (test F1 de P1) ; docs af5afeb3, cfb913ad, ed8a6a9b | SHIPS, Terra d9be2452 (r3 ; r1 5d138e11 et r2 2f6f767a : P2 seuls) | 0 | run 71795734 @427dc1fb ok ; 111 = 111 |
| P3 pile shells | 17e71a05, 0853672d (preuve), 5b638bcd (B'), 05b1da3f | SHIPS, Terra 65db4c52 (r1 ; F1 P1 réfuté puis accepté) | 0 | run 7d043f81 @9a3988cc failed (forme A, 10 NEW) ; run ab3995e7 @12905fba ok ; 111 = 111 |
| P4 To_Json_String | fae94f17, e5969d84, fe3b75d9, ad79a586, 697ba08f ; docs d672d11f, 24858d9d, df17d602 | SHIPS, Terra cad6e916 (r3, après escalade Sonnet) | 2 (338b3a90 r1, 5850852d r2) | run 85122430 @24ecc490 ok ; 111 = 111 |
| P5 délimiteur engine:578 | 76c95d3a, 52c796b7 | SHIPS, Terra 5850852d (r1) | 0 | run 6f739933 @a54ac2c5 ok ; 111 = 111 |
| Rebase sur U5c + D1 | 5b0ecfd5, dd2de17e, 61a57d7b | SHIPS, Terra 488ff49d (range-diff) | 0 | run fc8ec8b3 @346a1e33 ok ; cli 66 = 66 |
| D2 completion racine, engine, install | bdb18d9e, 91a78e95, a9e46797, 1e96f3bd, 39f2cb67, 6e932885 | SHIPS, Terra 2456cfa8 (r1 : P2 seuls), correctifs vérifiés par Terra a62ff949 | 0 | run 491959a7 @8857fc5f ok ; 66 = 66 |
| D3 racine Help, Builder, Renderer | 96f3f4ed, 11a6bf92, 94bce66c, 09a212e7, 1b6d5bb5, 4bac8099, 6ed5a8d8, 46e92595, 3b256b5f, e6db4ab8, af13f46e | SHIPS, Terra fdcc7152 (r2 ; r1 a62ff949 : P2 seuls) | 0 | run cd5ad031 @11c5a18f failed (e2e ×2, 5 NEW help.adb) ; régression corrigée par 3b256b5f, e6db4ab8, af13f46e |
| D3b îlot Off de Delimiters_Annotation | 4117c1f0, ece56501 | SHIPS, Terra f1ed9bde | 0 | couvert par run a51bad4e |
| D4 sérialisation | 96845e17, dfef2d8f, d2bebd41, 444ba6b2 | SHIPS, Terra eff09f97 (r2, delta) puis f1ed9bde (444ba6b2) | 1 (416e765c r1 : F1 et F2 P1) | run deb6fb23 @6f18e274 failed (8 NEW Help, 5 tags) ; couvert par run a51bad4e |
| D5 traces et pot | 17e4e9c7 (pot), 4ee903cc (tags) | Terra 030f57f9 (classification, pot) | 0 | couvert par run a51bad4e |
| Preuve Help | a5a8f36c, da2d40a0, 1435d73f (type, sans raise) | SHIPS, Terra 41976e98 (r2 ; r1 43475f5b) | 1 (43475f5b : F1 P1) | run 6b05f52b @7141e7b7 failed (1 NEW, coverage, pot) ; repris par a51bad4e |
| Couverture, preuve, pot finaux | e57da386, 7bfc15ce, bb5971a5, 794dc606, 87da5abe, 9cfd7b4d ; 44e84d1d, 32f78c2d (fix revue) | SHIPS, Terra ec1f20c4 (r2 ; r1 f4bfb41e) | 1 (f4bfb41e : F1 P1) | run a51bad4e @4b1605b1 ok ; 66 = 66, coverage none grown |

**Escalades.** P4 : 2 refus, escalade vers Sonnet 5.5 (notes.md, « Codeur Sonnet P4 fix r2 b8b41dbe ») ; la revue
r3 SHIPS. Aucune escalade vers Opus ni vers le parent. Total des refus P0/P1 du lot : 5 (P4 ×2, D4 ×1, preuve Help ×1,
couverture ×1).

**Gates rouges, par ordre.** Aucun n'a été masqué : chacun a une cause et un correctif (notes.md).

| Run | SHA | Cause |
|---|---|---|
| 7d043f81 | 9a3988cc | forme A de P3 : 10 NEW de preuve (corrigés par B' et 9e547c70) |
| cd5ad031 | 11c5a18f | e2e : Constraint_Error help-renderer.adb:1173, :1224 ; 5 NEW help.adb |
| deb6fb23 | 6f18e274 | 8 NEW Help (Post non prouvées, 3 `parameter_checks`) ; reqs : 5 tags non tracés |
| 6b05f52b | 7141e7b7 | 1 NEW list_layout.adb ; coverage (6 fichiers) ; pot (références décalées) |

## b. Gate de clôture (D6)

Créneau accordé par le parent le 2026-12-27 (VPS libre, disque 78 %). SHA testé :
abe83a7abd9f475fe3882593be64aeab6c5b6c29. HEAD figée pendant les runs (aucun commit). Chaque `final.rc` a été
vérifié par l'orchestrateur (notes.md, entrée « Runner VPS bae963aa »).

**Run VPS fadf6b8b57fb463c9f6747b1c621cce3 — preset `closing`, 21 étapes, `state=ok`, `gate_rc=0`.**

| Étape | RC | SHA testé |
|---|---|---|
| build-dev | 0 | abe83a7a |
| build-style-dev | 0 | abe83a7a |
| build-style-release | 0 | abe83a7a |
| build-release | 0 | abe83a7a |
| build-all-crates | 0 | abe83a7a |
| test-cli (3348 tests, 0 échec) | 0 | abe83a7a |
| e2e | 0 | abe83a7a |
| prove (à froid) | 0 | abe83a7a |
| prove-diff-common (8 = 8) | 0 | abe83a7a |
| prove-diff-style (8 = 8) | 0 | abe83a7a |
| prove-diff-reflow (0) | 0 | abe83a7a |
| prove-diff-layout (0) | 0 | abe83a7a |
| prove-diff-aclida-terminal (0) | 0 | abe83a7a |
| prove-diff-cli (66 = 66, NEW 0) | 0 | abe83a7a |
| prove-diff-docgen (0) | 0 | abe83a7a |
| flow | 0 | abe83a7a |
| coverage (91,07 %, « none grown », baseline 87,34 %) | 0 | abe83a7a |
| reqs (validate-reqs, trace-check) | 0 | abe83a7a |
| pot | 0 | abe83a7a |
| dco (118 commits signés) | 0 | abe83a7a |
| pre-review BASE=main | 0 | abe83a7a |

**pre-review, sans dérogation.** TREE, COMMITS (118), MASKING, TESTS (34 procédures taguées), TRACE et FORMAT
(97 fichiers) : tous PASS. Aucun `PRE_REVIEW_ALLOW`. MASKING vert sans waiver est l'oracle de D3b (A-U5d-D3-2).

**Run VPS 2acc33e1e1504236aecdff3e5b017cb4 — `ci-local-fast`, RC 0 @abe83a7a.** Les sondes `check_help_surface`,
`check_framework_only` et `check_execution_context` sont ok.

**`gmake test` local (runner 930fde00), RC 0 @abe83a7a.** 8 suites, « Failed Assertions: 0 » partout : cli 3348,
env_read_failure 13, validation_truncation 3, docgen 313, style 208, reflow 111, terminal 56, common 179.
`check_client_no_ada2022: ok`, dernière commande de la recette (journal /tmp/u5d-closing-gmake-test.log).

**Commits postérieurs à abe83a7a.** c2411759 (notes), 19c5030d (ce rapport), 729a97d7 (`docs(cli)` : commentaires
seulement dans help-list_layout.ads et help-layout.ads), 1f3fea07 (notes). Aucune ligne de code ni de test ne change.
Run léger final au VPS, run a35faf892cba4feba97321beb638f62a, `state=ok gate_rc=0` (vérifié par l'orchestrateur :
`final.rc` et table) :

| Étape (run final) | RC | SHA testé |
|---|---|---|
| build-dev | 0 | 1f3fea07 |
| pre-review BASE=main (sans dérogation : TREE, COMMITS 122, MASKING, TESTS, TRACE, FORMAT PASS) | 0 | 1f3fea07 |
| dco (122 commits signés) | 0 | 1f3fea07 |
| reqs (55 fichiers, 0 erreur) | 0 | 1f3fea07 |

Le commit qui remplit ce tableau ne touche que workflow/utf8-u5d/report.md.

## c. Décisions

### (i) Décisions de l'humain (via le parent)

Toutes les questions sont dans questions.md ; chaque réponse y est consignée avec sa date (2026-12-23 ou 2026-12-26).

| Id | Décision |
|---|---|
| A-U5d-1 | Option A : type privé `Callback_Text` + `Value`, pour les `out` texte des `Try_*` |
| A-U5d-P1-2 | Option A : Pre publique de `Pad_Right` renforcée contre le débordement |
| A-U5d-P2-1 | Parent (coordination U5c) : conversions locales permises dans `Handle_Shortcut_*` de root_command |
| A-U5d-P2-2 | Option A : Pre publique `Path'Length <= Natural'Last - 5` sur `Shortcuts.Create` |
| A-U5d-P3-1 | Option B' : procédure conservée, `Install_Instructions_Text` privé + constructeur public |
| A-U5d-P4-1 | Option A : Pre publique `Value'Length <= Natural'Last / 6` sur `To_Json_String` |
| A-U5d-P4-2 | Option A : exception AoRTE tracée (§ Exception AoRTE) |
| A-U5d-D2-1 | (1) `Completion_Item` privé ; (2) octets bruts de l'installation ; (3) racine Help (§ API) |
| A-U5d-D3-2 | Option B : waiver MASKING refusé, d'où le sous-lot D3b |
| A-U5d-D3b-1 | Option A' : supprimer `Delimiters_Annotation`, extraire `Quote` en SPARK On, prouver |
| A-U5d-D4-1 | (1) `Dump_Document` privé + `Value` ; (2) 40 accesseurs/écrivains ; (3) interne noté |
| A-P-Repr | Accord permanent (2026-12-23) : Pre de représentabilité par consensus, sans question (notes.md, règle 24) |

A-P-Repr : aucun cas de ce lot n'est consigné comme décidé par ce biais (P1-2, P2-2 et P4-1 ont été posés à
l'humain) ; à vérifier si le parent en voit un.

### (ii) Décisions sans l'humain (consensus orchestrateur + Codex aveugle)

Règle 20 : position écrite AVANT de lire l'avis. Les écarts de méthode sont marqués en gras.

| Id | Décision | Avis | Écart de méthode |
|---|---|---|---|
| O-U5d-1 | Découpage du lot suit l'avis ; pas de pont `Tr` | Astra 252abe29 | Divergence initiale (pile shells indépendante), levée par ralliement |
| O-U5d-2 | Plan v2 (P1-P5 avant U5c, D1-D6 après) ; conversions autour de `Tr` | Explore ; règle parent | **Règle parent appliquée contre l'avis Astra 252abe29** ; acceptée par le parent 2026-12-23 |
| O-U5d-3 | `Pad_Right` compte via `Aclida.Terminal.Display_Width`, aucune API nouvelle (A-U5d-P1-1) | Astra 26fa0ebb | Divergence sur le moyen (compteur local), levée par ralliement |
| O-U5d-4 | Reste de `Renderer` reporté à D3 | aucun (planification) | Décision de planification, sans avis Codex |
| O-U5d-5 | `Same_Completion_Item` retirée (`"=" => Item_Texts."="`), aucune API nouvelle | Terra 2456cfa8 (P-a) | Aucun |
| O-U5d-6 | `Raw_Install_Path` en `Native_Vectors` (le record à discriminant levait Storage_Error) | Terra 2456cfa8 (P-b) | **Position écrite APRÈS l'avis** |
| O-U5d-7 | `Message_Text` ne tronque pas ; placeholder inatteignable par argv ; rien à changer | Terra 2456cfa8 (P-c) | **Position écrite APRÈS l'avis** |
| O-U5d-8 | Factorisation des 2 boucles de engine sans objet (conversion centralisée) | Terra a62ff949 (P-2) | Aucun |
| O-U5d-9 | `Doc_Fact_Feed_Vectors` : enfant public de bibliothèque conservé | Terra eff09f97 (divergent) | **Divergence Terra / orchestrateur sur un fait, tranchée par le compilateur** (444ba6b2) |
| O-U5d-10 | Tests d'accesseurs en `--@covers none:`, pas de LLR dérivée (précédents U5b, U5c) | Terra 030f57f9 | **Pas de position écrite avant l'avis sur ce point (D5)** |
| O-U5d-11 | `Make_Annotation` : sous-type `Text_Annotation_Kind` + helper à `case` exhaustif, sans `raise` | Terra 43475f5b | Aucun ; conforme à la règle du parent (2026-12-27) |

**Écart de méthode hors O-U5d-n.** A-U5d-P3-1 : le codeur de P3 a changé la forme d'un primitif public
(`Generate_Install_Instructions`, procédure devenue fonction) SANS avis Codex. L'orchestrateur a réécrit la question,
Astra 818c028b a recommandé B', l'humain a tranché B' ; le changement du codeur a été remplacé (5b638bcd).

**Autres décisions de l'orchestrateur, sans O-n.** Plan v2 envoyé au parent (accepté) ; réparations de preuve P3,
D3 et finales confiées d'emblée à Sonnet 5.5 (annoncé au parent) ; revue de P3 F1 réfutée puis arbitrée par le
même relecteur (ACCEPTED).

### (iii) Fait démenti

**A-U5d-D3-1.** La question « sonde 8 MiB : pile secondaire » est close par diagnostic (Sonnet 1c9c0fe6) : aucun
dépassement de pile. La sonde migrée déclarait `Ignored : UTF_8_String := ""` ; toute affectation non vide levait
`Constraint_Error`, avalé par `when Storage_Error`. La correction est dans la sonde (11a6bf92), pas dans le code de
production. L'hypothèse initiale de l'orchestrateur (corriger la production) reposait sur le fait faux.

## Changements d'API publique

Liste établie à partir de `git diff origin/main..HEAD -- 'libs/cli/src/*.ads'` et vérifiée nom par nom.

**A-U5d-1 — `Aclida.CLI.Shortcuts.Handle.Callbacks`.**
- Nouveau : `Callback_Text` (privé), `Value (Item : Callback_Text) return UTF_8_String`.
- Profil changé : les `out` `Exception_Name`, `Exception_Message` et le `Result` de `Try_Name` prennent `Callback_Text`.

**A-U5d-P1-2 — `Help.Layout.Pad_Right`.** Profil en `UTF_8_String`. Pre : `N <= Width and then Width - N <=
Natural'Last - Text'Length` (N = `Display_Width (Text)`). Post en `Display_Width`. Les autres sous-programmes de
Layout (`Word_Wrap`, `Hanging_Wrap`, `Wrap_Lines`) changent de type sans nouveau nom.

**A-U5d-P2-2 — `Shortcuts.Create`.** Pre `Path'Length <= Natural'Last - 5`. Les profils de `Shortcuts` passent en
`UTF_8_String` (fournisseurs, `Token_Vector`, `Entries`, callbacks `Load`/`Save`, `Make`, `Name`, `Lookup`, `Remove`).

**A-U5d-P3-1 — `Aclida.CLI.Completion.Shells.Backend`.**
- Nouveau : `Install_Instructions_Text` (privé), `Value`, `To_Install_Instructions_Text` (Post `Value = Text`).
- Profil changé : `Generate_Install_Instructions` reste une procédure, `Instructions : out Install_Instructions_Text`.
- Changés sans nouveau nom : `Name`, `Display_Name`, `Description`, `Usage_Example`, `Aliases`, `Matches_Name`,
  `Minimum_Version`, `Generate_Script`, `Format_Output`, `Reload_Hint`, `Unsupported_Message` en UTF-8 ;
  `Shell_Name_Array` devient `Aclida.Containers.String_Vectors.Vector` (`Shells`, précédent O-U5b-3).

**A-U5d-P4-1 — `To_Json_String`.** Profil UTF-8 et Pre `Value'Length <= Natural'Last / 6`.

**A-U5d-D2-1 (1) — `Aclida.CLI.Completion`.**
- `Completion_Item` devient privé (paquet `Item_Texts`, sous-type `Completion_Item` à la racine).
- Nouveaux : `Make_Item (Value, Description := "")`, `Value_Of`, `Description_Of`
  (dans `Item_Texts` et à la racine).
- `Append`, `Single_Result`, `Completion_Provider_Access` et `Engine` (`Prefix`, `Filter_By_Prefix`) en UTF-8.

**A-U5d-D2-1 (2) — octets bruts de l'installation.**
- Nouveaux (`Shells.Backend`) : `Raw_Install_Path` (privé), `Raw_Path (Path) return String` (`'First = 1`),
  `Make_Raw_Install_Path (Raw : String)`.
- `Resolved_Install_Path` : `Status` public conservé, `Path` en `Raw_Install_Path`.
- `Install` : `App_Name` en `UTF_8_String` ; `Home`, `XDG_Data_Home`, `XDG_Config_Home` en `String`.

**A-U5d-D2-1 (3) — `Aclida.CLI.Help`.**
- Nouveaux : `Annotation_Texts` (`Annotation_Text` privé, `Make_Text`, `Value_Of`) ; `Text_Of`, `Env_Name_Of`
  (`Annotation`) ; `Make_Annotation` ; `Make_Env_Annotation`.
- Nouveaux : `Entry_Texts` (`Entry_Columns` privé, `Make_Columns`, `Left_Of`, `Right_Of`) ; `Left_Column_Of`,
  `Right_Column_Of` ; `Make_Definition_Entry`.
- Nouveaux : `Example_Entry` privé, `Description_Of`, `Command_Of` (`Example_Entry`) ; `Make_Example` en UTF-8.
- Retypés en UTF-8 : `Application_Name`, `Title_Of`, `Description_Of`, `Text_Of` (`Help_Document`),
  `Group_Title`, `Get_Option_Arity_Description`.
- `Help.Renderer.Render` (2 surcharges) et `Help.Builder` (titres, descriptions) en `UTF_8_String`.

**A-U5d-D4-1 — `Command.Serialization`.**
- Nouveaux : `Dump_Document` (privé), `Value (Document) return UTF_8_String`.
- Nouveaux types privés de textes : `Dump_Option_Texts`, `Environment_Texts`, `Doc_Fact_Texts`, `Info_Doc_Texts`.
- 40 lecteurs et écrivains `X` / `Set_X` : `Dump_Options` 8 (`App_Version`, `Env_Prefix`,
  `Help_Long_Name`, `Epilogue`) ;
  `Environment_Entry` 10 (`Name`, `Description`, `Default`, `Allowed`, `Default_Hint`) ; `Doc_Fact_Entry` 4
  (`Text`, `Detail`) ; `Info_Doc_Facts` 18 (`License_Name`, `License_Identifier`, `License_Url`, `Contact_Name`,
  `Contact_Url`, `Contact_Email`, `Man_Title`, `Man_Source`, `Man_Manual`).
- Profil changé : `Serialize_To_JSON` ×2 (`Document : out Dump_Document`), `Add_Dump_Example`, `Add_Dump_Metadata`,
  `Add_Excluded_Command`.

**O-U5d-9 — enfant public.** `Aclida.CLI.Command.Serialization.Doc_Fact_Feed_Vectors` (`Vectors`, SPARK On).
`Root_Command` la réutilise ; l'instance privée du parent est `Doc_Fact_Store_Vectors`.

**Retraits.** `Same_Completion_Item` (jamais publiée, O-U5d-5). `Delimiters_Annotation` (fonction locale de
list_layout, D3b). Paquet privé `Aclida.CLI.Style_Seam` (spec et corps, 7bfc15ce : aucun appelant). `Join`
(`Shells.Backend`) a gagné `Pre Left'Length > 0` : déclarée dans le corps seulement, donc sans effet public.
Ajout privé : `Aclida.CLI.Completion.Shells.Ascii_Text` (`private package`, SPARK On).

**Changement visible.** `help_demo` affiche « … » à la place de « ? » (l'ancienne conversion Latin-1 perdait le
caractère ; notes.md, D3). Les exemples `command-shortcuts`, `completion_demo`, `custom_shell`, `help_demo` et
`showcase_app` sont adaptés.

**Écarts entre la liste attendue et le diff des `.ads`.**

| Nom | Écart |
|---|---|
| `Make_Annotation` | Public, nouveau, absent de la liste demandée (notes.md D3 : « inutilisé »). Ajouté ci-dessus |
| `Make_Text`, `Value_Of` (`Annotation_Texts`), `Make_Columns`, `Left_Of`, `Right_Of` (`Entry_Texts`) | Publics dans des paquets imbriqués, non nommés dans la liste. Ajoutés |
| `Item_Texts.Make_Item/Value_Of/Description_Of` | Doublés à la racine de `Completion` ; une seule décision A-U5d-D2-1 (1) |
| `Version_Meets_Minimum` | Garde `Version : String_Type` : reste de `String_Type` public hors liste (à vérifier, § e) |
| Nombre de `X/Set_X` | 40 confirmés (8 + 10 + 4 + 18) |
| `Same_Completion_Item`, `Delimiters_Annotation`, `Style_Seam` | Absents du diff (retraits), conformes |

## Exception AoRTE (A-U5d-P4-2)

**Fait.** Après A-U5d-P4-1, `To_Json_String` exige `Value'Length <= Natural'Last / 6`. Son seul appelant,
`Emit_Quoted` (`libs/cli/src/aclida-cli-command-serialization.adb`, interne à `Serialize_To_JSON`), ne peut pas
établir cette Pre statiquement : `Text_Seam.Message_Text_Of` ne borne pas la longueur de son résultat.

**Cause plus générale.** Le dump IR n'a aucune borne globale de capacité : `Serialize_To_JSON` accumule tout le
document sans borne (Terra 5850852d). Le défaut est préexistant : l'ancien accumulateur débordait aussi.

**Décision (humain, 2026-12-23).** Garder la Pre locale. La spec de `Serialize_To_JSON` et la LLR `llr_21.12`
(`meta.decision`) disent que la totalité vaut pour un document représentable. Le corps est en `SPARK_Mode Off` :
GNATprove ne donne aucun verdict sur cet appel. Destinataire : KI-045 (capacités dérivées de la taille d'entrée)
et Track 3. Aucune garde ni troncature n'a été ajoutée (règle AoRTE, notes.md règle 16).

**Corrélat corrigé.** Le débordement de `Position + Point.Step` en fin de chaîne indexée à `Natural'Last` (même
classe, finding F1 de Terra 5850852d) est corrigé par ad79a586 et testé par 697ba08f. Même classe à D4 :
`serialization.adb` délimiteurs, dfef2d8f.

## Hors périmètre

Fichiers touchés hors des quatre familles d'unités (help, completion, serialization, shortcuts), d'après le diff.

| Fichier | Pourquoi |
|---|---|
| `libs/cli/src/aclida-cli-commands-root_command.ad?` | Appelant de `Shortcuts`, `Completion_Item`, `Serialize_To_JSON` ; ajoute un `with` de l'enfant public (O-U5d-9). `Spec.Separator`, `Get_Epilogue`, `Set_Epilogue` et `Set_Metadata` ne sont PAS migrés (U5e) |
| `libs/cli/src/aclida-cli-style_seam.ad?` | Supprimés, paquet privé sans appelant (7bfc15ce) |
| `libs/cli/examples/{command-shortcuts,completion_demo,custom_shell,help_demo,showcase_app}` | Adaptation mécanique aux profils UTF-8 |
| `libs/cli/tests/probe_help_surface/src/*` | Sonde de compilation de la CI sur l'ancienne API |
| `libs/cli/po/aclida_cli.pot` | Références `#:` décalées (242 entrées, 0 msgid changé : 17e4e9c7, 87da5abe) |
| `libs/cli/tests/src/aclida_i18n_tests.adb` | Adaptation de test |
| `requirements/llr/llr_21_command_ir_json_dump.yaml` | Clause .12 (A-U5d-P4-1, A-U5d-P4-2 : `meta.decision`) |
| `docs/requirements-migration-map.md` | Miroir de la `meta.decision` ci-dessus |
| `docs/proof/boundaries.md` | B-CB-1 limitée aux appels `Name`, `List`, `Lookup` (Add/Remove directs de root_command) |

**Non touché.** `libs/cli/src/aclida-cli-i18n*` (U5c ; D3b n'a pas restructuré `Tr*`, option B au backlog) ;
`tools/`, `Makefile`, tout `.gpr`, tout `alire.toml` ; `config/*_config.*`, `existing/frameworks/` ; les 17 sites
`To_Wide` hors lot (§ e) ; les sites de Short_Name, migrés par U5c.

## d. Exemptions et baselines

| Contrôle | Résultat | Source |
|---|---|---|
| Dérogation pre-review (`PRE_REVIEW_ALLOW`) | Aucune ; MASKING PASS sans waiver | run fadf6b8b |
| Exemption de couverture (Xcov) | Aucune ; coverage « none grown », 91,07 % | run fadf6b8b |
| `tools/proof_baseline/*`, `tools/coverage_baseline.json` | Aucune modification (`git diff --stat` vide) | origin/main..HEAD |
| `Assume`, `Annotate`, `Assertion_Policy`, budget de preuve | Aucun | notes.md règles 5 et 17 |

La baseline de preuve `cli` (66) est celle de main : elle a été abaissée par U5c (run fc8ec8b3). U5d n'ajoute aucune
entrée et n'en retire aucune : « 66 = 66 ».

## e. Backlog, par destinataire

| Destinataire | Item | Source |
|---|---|---|
| Track 3 | Option B de D3b : traduction appelable depuis SPARK, révision d'ADR-0042 (choix D) | A-U5d-D3b-1 |
| Track 3 | Autres îlots `Off` qui n'existent que pour appeler `Tr*` : list_layout `Render_Allowed_Detailed`, `Render_Annotation` ; help.adb `Arity_Description`, `Get_Option_Arity_Description` ; execution.adb `No_Handler_Message` ; arity.adb `Validate_Arity`, `Describe_Arity` | notes.md, faits D3b |
| KI-045 / Track 3 | Capacité du dump IR : borne globale de `Serialize_To_JSON`, obligation non établie de `Emit_Quoted` | A-U5d-P4-2 |
| U5e | `Spec.Separator` (champ `String_Type` public de `Root_Command`, root_command.ads) | notes.md D3 |
| U5e | `Root_Command.Get_Epilogue`, `Set_Epilogue`, `Set_Metadata` ; autres `Message_Text_Of` à source `String_Type` (`Ann.Text`, `Raw_Label`, `Ex.Description`) | report U5c § j |
| U5e | Conversions vers `Root_Command` et `Environment` restantes ; `engine.adb:91` (`To_String_Type` vers `Command_Lookup`) | notes.md D2 |
| U5e / U7 | 17 sites `To_Wide` hors lot (arity ×5, code_point_slice ×1, root_command ×1, diagnostics ×8 U5c, arguments ×2 U5c S2b) ; `Conversion_Boundary` se retire au dernier consommateur ; `anystrings` jusqu'à U7 | plan.md § Hors U5d |
| Shells (backlog dev) | Espace initial des lignes directives Zsh, Fish, PowerShell (`Natural'Image`), absent de Bash : préexistant | notes.md D2 |
| Tests (backlog dev) | 5 tests d'accesseurs en `--@covers none:` : aucune LLR dérivée (O-U5d-10) | Terra 030f57f9 |
| Dev, à vérifier | Commentaire périmé `aclida-cli-help-list_layout.ads:28` (« keeps its String_Type fields ») | lecture du diff |
| Dev, à vérifier | `Version_Meets_Minimum` garde `Version : String_Type` (backend.ads) ; `with String_Types` encore dans `shells.ads` | lecture du diff |
| Dev | 2 boucles identiques `completion-engine.adb:183-188` et `756-762`, non factorisées (O-U5d-8, sans objet pour Terra) | notes.md D3 |
| Parent | Supprimer `backup/u5d-pre-rebase-ab22f416` après merge ; contrôles MASKING en NEEDS-EVIDENCE sur îlots préexistants (informatifs) | notes.md |
| `Pad_Right` | Si `Display_Width` passe aux colonnes réelles, l'unité de `Pad_Right` change (note de Astra 26fa0ebb) | notes.md O-U5d-3 |

## Leçons

- **Accumulateur `UTF_8_String := ""` réaffecté.** Un `UTF_8_String` initialisé est contraint par son
  initialiseur ; une affectation plus longue lève `Constraint_Error`. Vu seulement par l'e2e et par une sonde
  (D3 : sonde 8 MiB, renderer :1173 et :1224). Utiliser `Stored_String`, une expression conditionnelle ou une
  constante. Audit D3 : aucun autre cas dans le lot. Mémoire `utf8-migration-pitfalls`.
- **La revue Terra ne remplace ni l'e2e ni la preuve au VPS.** D3 avait passé la revue et `test-cli` ; le VPS a
  vu 2 e2e rouges et 5 NEW. Gate e2e + prove après chaque sous-lot, avant de le dire fini.
- **`prove-unit` local interdit.** Il lance une preuve à froid de toute la crate (~1 h 30, verrou heavy) ; le
  verdict est `prove-diff` au VPS (règle 23).
- **Un correctif de preuve peut créer une violation de couverture.** `raise Program_Error` pour une branche exclue
  par la Pre : défensif (SPARK way) et rouge au ratchet ; forme sans `raise` par le type (O-U5d-11).
- **Vérifier les faits avant de décider.** A-U5d-D3-1 (pile) ; O-U5d-9 (légalité de l'enfant public, tranchée par
  le compilateur, pas par deux avis divergents) ; Make_Annotation (`Join` interne vérifié dans les `.ads`).
- **Couverture et pot en fin de lot.** Le ratchet a rougi sur 6 fichiers au run 6b05f52b ; `check-coverage` dès la
  fin de D4 (règle 27). Le pot se rafraîchit après tout changement de lignes de `help.adb`.
- **Test qui couvre sans asserter.** F1 de Terra f4bfb41e : `Upper` n'était asserté que sur `Kind` ; un test doit
  tomber si l'implémentation devient l'identité.
- **Un codeur qui change une API publique sans avis** (A-U5d-P3-1) : la règle 25 impose la question avant commit,
  même avec consensus Codex.
- **Un seul écrivain par worktree.** Incident de l'orchestrateur : notes.md édité pendant un rebase (restauré
  aussitôt, rien n'a fui).
