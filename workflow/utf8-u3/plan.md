# utf8-u3 — Ingress and raw octets everywhere (migration plan U3)

Base: 43c95630 (main = origin/main)  Worktree: ~/.paseo/worktrees/2sulhz1d/utf8-u3  Branche: feat/utf8-u3-ingress-raw
Orchestrateur: Opus 5.5 (rapporte au parent). Sources: `workflow/utf8-string-type/migration-plan.md` l.41 (ligne U3),
ADR-0045 §3, §4, §4.1, décisions A5 (octets bruts argv + env, HOME/XDG_* bruts), A-U2-Q2 (Run explicite en octets
natifs), A-U2-7 (option C « préfixe non ASCII garde les octets » différée à U3).

## Constats (exploration 2026-12-04, HEAD 43c95630)

- argv : process `Run` lit `Ada.Command_Line` + `String_Types.Command_Line.Argument_Count` dans
  `root_command.adb:9275-9290` ; process et argv injecté partagent déjà `Run_Ingress` (`:9248-9271`). Reste : sortir
  la lecture OS de root_command derrière le seam.
- Lecteurs d'env (lignes revalidées) : `aclida-cli-environment.adb:65,70` ; `i18n.adb:233-234` ;
  `completion-shells-detect.adb:257-258` ; `prerequisites-predicates.adb:53,59-60` ;
  `completion-install.adb:146-161,183-198` (HOME, XDG_DATA_HOME, XDG_CONFIG_HOME) ; `root_command.adb:4362-4363`,
  `:9835,:9841` (ACLIDA_COMP_CWORD), `:9881-9883` (ACLIDA_COMPLETE_SHELL). Tous via anystrings `String_Types.Environment`.
  Hors liste du plan (Ada.Environment_Variables, pas anystrings) : `libs/style/src/aclida-style.adb:99-100`,
  `libs/aclida_terminal/src/aclida-terminal.adb:65-66`, `libs/docgen/src/aclida_docgen_main.adb:48,60,69-70` →
  hors périmètre U3 (U3w/U4/U6), consigné.
- Brut : seul `Constrained.Strings` a `Get_Raw_Value`/`_At` (`types-constrained-strings.ads:919,927`) ;
  `Add_Value_From_Ingress` par défaut ignore `Raw` (`arguments.adb:341-350`) ; env lié via `Add_Value_From_String`
  sans brut (`root_command.adb:5829-5921`, `:6371-6399`) ; `Native_Value` (`root_command.adb:128-161`) perd les octets
  pour raccourci (`:7885`), champs délimités sauf le dernier (`:5569-5588`), préfixe non ASCII.
- Exigences : backlog `hlr_2_cli_parsing_backlog.1`, `hlr_6_cli_env_config_backlog.1`, `llr_8_parse_backlog.1-.2`,
  `llr_17_env_backlog.1` (+ `.3-.5` = U3w) ; waiver CONOPS 3.5 `trace_waivers.yaml:12-20`.
- Tests à inverser : `aclida_argv_ingress_tests.adb:205` (raccourci), `:234` (champ délimité) « U0 deviation ».

## Décisions de conception (orchestrateur, avis Codex Astra 83a1991c, 2026-12-04)

- **Seam** `private package Aclida.OS_Ingress` dans **libs/common** (enfant privé d'`Aclida` : visible des corps
  `Aclida.CLI.*`, `Aclida.Style.*`). Chaque élément (argv sans argv[0], valeur d'env) exposé avec : octets bruts, texte
  bien formé, et frontières scalaire→octet (`B[k]` = octets consommés après k scalaires). POSIX : texte et frontières
  par Algorithm R ; Windows (U3w) : décodage UTF-16 direct (surrogate isolé = 3 octets WTF-8, 1 U+FFFD) → même spec.
  Lookup env distingue absent / présent-vide. Lectures OS = état abstrait externe, `Off` limité aux bindings,
  conversion pure prouvée. Sélection du corps par `ALIRE_HOST_OS` (modèle `../termicap/termicap.gpr:11-24`) ; vérifier
  tout .gpr qui compile `../common/src` directement (`libs/style/aclida_style.gpr:8`). Itération sur l'env : non (YAGNI,
  aucun lecteur n'itère ; U3w l'ajoutera si besoin). `Command_Name`, `Exit_Status` : hors U3 (U7).
- **Règle brute = provenance, pas égalité de texte.** Une valeur liée porte l'identité de son élément source et son
  étendue demi-ouverte `[i,j)` en positions scalaires du texte décodé ; brut = octets `[B[i], B[j])` de l'élément reçu.
  Couvre préfixe non ASCII ou mal formé, U+FFFD en bord, champs délimités (étendue du splitter, champs vides inclus,
  pas `Field_Loc`), éléments transmis tels quels par un raccourci. Littéraux de raccourci, valeurs implicites, défauts,
  providers : brut = UTF-8 du texte fourni, même s'il coïncide avec du reçu. Idem pour l'env (valeur simple et
  multi-valeurs). Le brut garde l'orthographe reçue des typés (`001` → brut `001`).
- **A16 (2026-12-06)** : états OS portés par l'enfant public `Aclida.OS_State` (aucune opération, aucun type ; corps
  vide SPARK Off, modèle `Aclida.CLI.User_Code`). `Aclida.OS_Ingress` rattache ses états par `Part_Of` (SPARK RM 7.2.6(3)).
  Nouveau nom public à lister au rapport final. Pas d'ADR.

## Sous-lots

| # | Sous-lot | Contenu | Fichiers principaux | Dépend | Gate ciblé (codeur) | Est. | Statut | Refus | Preuve |
|---|---|---|---|---|---|---|---|---|---|
| A | Seam `Aclida.OS_Ingress` + corps POSIX (+ A3 `Oversized`) | spec privée (argv count/élément, env lookup ; brut ET texte par élément, pour que U3w branche son corps Windows sans changer la spec), corps POSIX `Off` mince, sélection par `ALIRE_HOST_OS` dans le .gpr ; `Run` process + 8 lecteurs env passent par le seam ; texte = Algorithm R du brut (comportement inchangé pour UTF-8 valide) ; install HOME/XDG_* sur octets bruts (A5) ; tests | nouveau `aclida-os_ingress.ads` + `posix/…adb` ; environment, i18n, shells-detect, predicates, install, root_command | — | build dev+release 0 message (common, style, cli), tests cli+common+style, `prove-unit` seam + units touchées, flow | 1,5 j | oracle-passed (SHIPS r3 Terra f47b756a ; gate codeur vert) | 2 | 26bf21d9 |
| B | Brut des valeurs issues de l'env | binding env → `Add_Value_From_Ingress` avec octets bruts (valeur simple + multi-valeurs délimitées) ; LLR `llr_17_env_backlog.1` activée (partie U3) ; tests AUnit + e2e env non UTF-8 | root_command (Bind_Env_Entities, Bind_Option_Env_Bindings), environment | A | idem + e2e env_vars/raw_argv_demo | 0,5 j | oracle-passed (SHIPS r1 Terra c3586534 ; gate codeur vert ; O-U3-3 Env_Fields privé) | 0 | e0b9583a |
| C | Miroirs `Get_Raw_Value*` | rétention brute pour tout argument porteur de valeur (défaut `Add_Value_From_Ingress`) ; `Get_Raw_Value`/`_At` sur integers, modular, floats, fixed_point, enumerations (booleans par instanciation), `Get_Raw_Value` sur `Argument_Access` (signature ADR §4) ; défaut/provider : brut = texte ; preuves | arguments, types-*, argument_arena | A (pas de conflit fonctionnel, séquentiel par worktree) ; portée finale = réponse Q-U3-1 | build, tests, `prove-unit` par unité | 1,5 j | oracle-passed (SHIPS r1 Terra 7f024f07 ; A5, O-U3-4..7) | 0 | 653347c5 |
| C2 | Miroirs étendus (A1, A2, A4) | (1) `Native_Vectors.Vector` → type privé SPARK, même nom (`Empty_Vector`, `Append`, `Length`, `Element` Post `'First = 1`), vecteur formel SPARKlib derrière (A2) ; `Get_Raw_Values` sur argument simple + chaque générique typé, Post longueur = `Value_Count`, `Element (R, I) = Get_Raw_Value_At (Arg, I)`. (2) `Extended_Option.Values` : éléments d'un type privé stocké (brut + texte, un index) (A4) ; `Get_Raw_Value`/`Get_Raw_Value_At` sur `Extended_Option` ; `Option_Result.Get_Raw_Value` avec brut porté par `Record_Occurrence`/`Make_Occurrence` ; `Get_Option_Chain` inchangé (texte). Signatures : `c2-signatures.md` | native_vectors, command-options, context, options, types-*, arguments, tests | C | build, tests, `prove-unit` par unité | 5 j | oracle-passed (C2a SHIPS 86a991fe Terra 260dc99a ; C2b SHIPS r2 Terra dd982081, r1 7e229f23 DO NOT SHIP procédural non compté ; A8 anystring cd06b17+f824ed8 SHIPS r1 94b4ff8b r2 e6aa817a ; O-U3-13, O-U3-14 ; P2 r2 : 2e repli de Native_Value sans test → tâche garde) | 0 | e8b26a3b |
| D | Règle brute généralisée | préfixe non ASCII (A-U2-7 option C), champs délimités, éléments transmis tels quels par un raccourci : brut = octets de l'élément reçu correspondant à l'étendue du texte ; inverser les 2 tests « U0 deviation » ; docs aux 3 sites de définition (spec `Get_Raw_Value`, ADR §4, api-command.md) + CHANGELOG ; LLR `llr_8_parse_backlog.2` | root_command (`Native_Value`, binding, shortcuts), arena | C | build, tests, e2e raw_argv_demo, prove-unit | 2,5 j | oracle-passed (SHIPS r2 Terra 03ac84a4 ; r1 DO NOT SHIP 43e6f144 P2 test délimiteur multi-octets ; O-U3-9, O-U3-10) | 1 | 99ba2249 |
| E | Exigences + traçabilité | HLR/LLR backlog → actives pour la part U3 (U3w reste backlog), `meta.decision`, `--@covers`, waiver CONOPS 3.5 réduit à U3w | requirements/ | A–D (ou au fil de chaque sous-lot) | `gmake validate-reqs`, `trace-check` | 0,5 j | en correction après r3 DO NOT SHIP (part A–D ; O-U3-11, O-U3-12 ; Sonnet b1ba8bb0 ; complément C2b ensuite) | 3 | |
| G | Clôture | rebase sur main, gate `closing` tour, `ci-local-fast` VPS, rapport prêt-à-merger | — | A–E SHIPS | tableau RC complet | — | todo | 0 | |

Chaque sous-lot : 1 codeur Haiku neuf (profil codeur, Serena), puis relecteur Terra neuf à l'aveugle → SHIPS.
Ratchet preuve : `prove-unit` en dev ; `prove-diff CRATE=cli` (+ `common` si seam dans common) NEW = 0 au gate final.
Pas de changement de baseline/couverture sans accord humain (diff exact).

## Changements d'API publique

| Changement | Statut |
|---|---|
| `Get_Raw_Value (Arg : Argument_Access) return String` (Post `'First = 1`) | déjà décidé (ADR-0045 §4, bloc de code ; A5) |
| `Get_Raw_Value` / `Get_Raw_Value_At` sur chaque générique typé (integers, modular, floats, fixed_point, enumerations ; booleans hérite) | déjà décidé (plan U3 « mirrors for every value getter » ; ADR §4 Scope A5 « string or typed ») |
| `Aclida.OS_Ingress` | décidé comme unité (ADR §4.1) ; prévu **privé** → pas d'API publique |
| Règle du brut élargie (préfixe non ASCII, champs délimités, raccourci) — comportement public de `Get_Raw_Value` + texte ADR §4 | accepté par l'humain (A1, 2026-12-04) comme application de A5 / A-U2-7 ; ajout B dans ADR §4 au sous-lot E (`meta.decision` A1) |
| `Get_Raw_Values` (pluriel) | décidé A1 ; type `Native_Vectors.Vector` privé SPARK décidé A2 → C2 |
| Miroirs sur `Extended_Option` / `Option_Result` | décidé A1 ; stockage = éléments privés de `Values` décidé A4 → C2 |
| `Env_Source` + `Oversized` | décidé A3 → sous-lot A |
| `Native_Vectors.Vector` privé (perte curseurs/for-of/indexation) | décidé A2 → C2 |
| `Exit_Status` (anystrings) dans specs publiques | hors U3 → U7 (aucun changement) |
- Total estimé U3 ≈ 6,5 j (plan initial 3,5 j) : règle de provenance (+1,5 j) et seam élément brut/texte/frontières (+0,5 j).
- Avec C2 (A1) : total ≈ 8,5 j ; dépassement noté par le parent, pas de blocage.
- Après A2–A4 : A 2 j, C2 5 j → total ≈ 12 j (plan initial 3,5 j) ; dépassement connu du parent.
