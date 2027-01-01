# Q-S5-1 : forme de Root_Command et vision 1.0 (Opus, lecture seule, 2027-01-01)

Chemins relatifs au worktree ki051-k3. RC = `libs/cli/src/aclida-cli-commands-root_command.ads`. [inf] = inféré, non vérifié par l'outil.

## 1. Usage actuel
- Tous les appels sont qualifiés par le paquet, `Root.X (App, …)` : examples 454, docs/guide 69, tests 2116, docgen (`aclida_docgen-command.adb:79-80,153`). La notation préfixée sur un objet racine apparaît **0 fois** (grep sur les noms d'objet App/R/R1/R2/Legacy/…). Le piège : `Root` est un renommage de paquet (81 × `package Root renames`, p. ex. `hello_world.adb:49,69`). Preuve par l'essai : S5 a compilé la variante non taguée, tests et examples verts (`workflow/ki-051-k3/notes.md:375`).
- Aucune dérivation. `'Class` n'apparaît qu'à trois endroits : `Root_Command_Access` (RC:140), `Populate` (`…root_command.adb:1706`) et 2 `Free` de test (`aclida_root_callbacks_tests.adb:55`, `aclida_root_lifecycle_tests.adb:61`). Aucun dispatching sur la racine.
- Côté API : 154 profils prennent `Root : Root_Command_Access` et 8 prennent l'objet (grep RC). Sur main, le type était `tagged private` non limité (main RC:130).

## 2. API cible 1.0
- ADR-0044 § 1.1 (l. 69-71) : `limited private` avec DIC. `Root_Command_Access`, `New_Root_Command` et les factories d'accès sont supprimés en K8 (aussi PLAN.md:270, gate « legacy grep = 0 » l. 277).
- Tous les profils cibles mettent l'objet en premier et se lisent en appel qualifié : `Add_Flag (Root, Owner, Spec, Flag)` (ADR § 5.1, 5.3), `Bind (Root, Cmd, Env, Handler)` (§ 6.3), `Run` avec `Root : in out Root_Command` (§ 6.5). `Current_Root` est supprimé en K4 (§ 6.6). Les handles sont des records privés `(Identity, Index)`, non tagués (§ 4.1 ; RC:201).
- Conséquence [inf] : après K8, la surcharge d'accès `Register_Builtin_Shortcut_Command` (RC:726) disparaît, et avec elle `Has_Shortcut_Command_Capacity (Root_Command_Access)` (RC:413) et `Remaining_Builtin_Reserve` (RC:405). Seule la surcharge objet (RC:718) survit, et sa Pre devra de toute façon être réécrite sur l'objet.

## 3. Ergonomie
- RM 4.1.3(9.2/3) : la vue préfixée exige un type tagué. GNAT 16.1 ne l'étend aux types non tagués qu'en « Curated Extension » sous `-gnatX` (gnat_rm.info 16.1, § 17.2.4). Ce n'est pas de l'Ada 2022, et on ne peut pas l'imposer aux clients.
- La perte réelle est nulle (0 usage). Le guide documente déjà `Root.X (App, …)`. Seul `docs/guide/reference/api-command.md:27-28` est à corriger.
- La fluidité des frameworks de référence (clap `Command::new().arg()`, cliffy `new Command().option()`) est de toute façon impossible avec un type limité et des `out` handles [inf]. Le tag n'y change rien.

## 4. Extensibilité
- Dans la pratique, on sous-classe dans 3 frameworks sur 8 : click `AliasedGroup(click.Group)` (`click/docs/extending-click.md:89`), commander `createCommand` (`commander.js/examples/custom-command-class.js:7`), oclif (`templates/.../hello/index.ts.ejs:3`). Cobra et clap sont des structs sans héritage (`cobra/command.go:54`, `clap_builder/src/builder/command.rs:74`). Picocli passe par des interfaces (`CommandLine.java:1658,5592`).
- Chez Aclida, ces besoins passent par les hooks (10 points), les bindings de classe fermée (ADR § 6.3), les providers et les layouts. L'ADR n'exclut la dérivation que par la lettre (« limited private »). Une extension dérivée casserait le DIC et la propriété de l'arène [inf].

## 5. Lot 2b et ADR-0047
- La racine reste dans `aclida_cli` (lib-split-study/SYNTHESIS.md:86). Le lot 2b touche les types de présentation (l. 21), pas la forme de la racine. KI-051 passe avant 2b (road-to-1.0.0.md, ligne 1c).
- ADR-0047 : le registre d'API promise est tenu **par unité** (private-packages-study/SYNTHESIS.md:82). A1-a et A1-b ne changent donc rien au registre.
- La preuve client 1.0 se fait sur une fixture `SPARK_Mode => On` qui appelle des sous-programmes à Pre (SYNTHESIS.md:292), avec une surface figée avant T3-4 (ADR-0047:142). Un client SPARK doit pouvoir déclarer une racine et prouver la Pre `Is_Reclaimed` d'`Initialize`, ce qui exige le DIC, donc un type non tagué.
- A1-b ajoute une fonction publique, mais c'est précisément la forme 1.0. A1-a fige dans un profil public un `aliased` et un `'Unchecked_Access` qui ne servent qu'une API supprimée en K8. Leur acceptabilité en SPARK est douteuse [inf].

## 6. SPARK 1.0
- Tagué + DIC appelant des primitives : refusé par GNATprove 16.1 (6 findings, RC:140 ; notes.md:360).
- Tagué + Type_Invariant : « not yet supported » (ki-051-root-ownership/SYNTHESIS.md:253-254). L'option B perd donc aussi l'invariant [inf : aujourd'hui masqué par le rejet du DIC].
- B sans DIC : un client SPARK ne peut plus prouver `Is_Reclaimed` sur une racine déclarée. Cela contredit ADR-0044:92 et :215, et `Assume` est interdit (ADR-0003). C : une dette permanente, contraire à la cible 1.0 (0 non prouvé).
- Non tagué + DIC : prouvé dans les spikes (SYNTHESIS.md:73). Non tagué + DIC + Type_Invariant : 2 erreurs (notes.md:373, rapport S5 non reproduit).
- L'invariant des stores séparés ne vit que de K3 à K7 : K8 supprime le store legacy. Côté arène, il est déjà garanti par les contrats : `Owns` exige `Identity /= NO_IDENTITY` (`…root_command.adb:1787`), une racine legacy a `NO_IDENTITY` (RC:216-217), et tout `Add_*` de K4 exige `Owns (Root, Owner)` (ADR § 5.3). Côté legacy, le chemin est hors SPARK (findings « access to incomplete type », notes.md:361).
- A2-b affirme `Count (Arena) = 0`. C'est vide en K3 (aucune insertion publique) et faux dès K4, donc à arracher. A2-a reste juste.

## Recommandation révisée
**A + A1-b + A2-a précisé.**
- Par rapport à la recommandation initiale, seul A1 change : A1-a → A1-b. `Has_Shortcut_Command_Capacity (Root : Root_Command)` devient la forme survivante (la surcharge d'accès délègue via `.all`). Renommer `Self` en `Root` (RC:719) pour l'aligner sur les 154 autres profils et sur l'ADR. `Remaining_Builtin_Reserve` reçoit sa surcharge objet si la Pre l'exige.
- A2-a : pas de contrat en K3. K4 écrit la séparation là où il centralise les écritures de l'arène. L'arène est couverte par `Owns`. Pour le legacy, soit une Pre `Identity (Root.all) = NO_IDENTITY` sur les insertions legacy, soit une contrainte documentée jusqu'à K8 (décision K4).

Risques :
- K4 : penser à la séparation côté legacy. Le test O-4 `Root_A'Access` (`aclida_root_lifecycle_tests.adb:557`) montre qu'on peut passer une racine Initialize à l'API legacy.
- K6/K7 : aucun risque de notation (0 usage préfixé).
- K8 : supprimer les surcharges d'accès ; la forme objet est déjà en place.
- 2b : aucun risque.
- ADR-0047 : aucun si la forme est figée avant T3-4.

## Amendement ADR-0044 § 1 (proposé)
« 1.1 bis. `Root_Command` n'est pas tagué (ni `'Class`, ni dérivation, ni vue préfixée). Raisons : GNATprove ne prend en charge ni un DIC à primitives ni un Type_Invariant sur un type tagué, et les extensions passent par les hooks et les bindings. Tout profil public 1.0 prend `Root : [in out] Root_Command` en premier, sans paramètre `aliased` ni type d'accès. Les requêtes utilisées dans une Pre existent sous forme objet. La séparation des stores (§ 8) n'est pas un Type_Invariant : elle découle de `Owns` côté arène, est traitée en K4 côté legacy et disparaît en K8. » Corriger aussi `api-command.md:27-28`.
