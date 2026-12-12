# Lot B5 — rapport de clôture (capacité en octets des opérations de texte)

**Prêt à merger : oui, gate partiel @972dfcab (B5 HEAD = 972dfcab + commits workflow seulement).**

Lot : préconditions de longueur en octets (décision B5 = A, U4 § e), branche `feat/utf8-b5-capacity`.
Statut : code, revues et gate de clôture terminés (§ g). Le merge reste une décision humaine ; l'humain peut
exiger une clôture complète supplémentaire (§ g.3).

## a. Périmètre et résumé

- Base : `d81296ab` (main). Code final : `972dfcab`. Commits du lot : 69 jusqu'à `1063239a`
  (`git rev-list --count d81296ab..1063239a`). Le commit de ce rapport ne touche que `workflow/utf8-b5/`.
- Diffstat : 46 fichiers, +3373 / -432 (`git diff --stat d81296ab..1063239a`).
- main inchangé (pas de rebase, pas de push, pas de merge).
- Périmètre : B5 = A (2026-12-08). Décision Q-B5-1 = A (2026-12-11) : Pre exacte par opération, Post de
  longueur, constantes et prédicats publics, extension à `Repeat_Plain`, `Append_Newline`, `Reflow.Indent`.
- Hors périmètre (reporté, § f) : `Max_Tokens` (troncature silencieuse), défauts classés au registre U5.

### a.1 style (`libs/style`, `libs/cli` seam et façade)

- `Max_Render_Overhead` = 58 octets : SGR d'ouverture (≤ 54) + reset `ESC [ 0 m` (4). Public, constant.
- `Link_Reserve` (fonction publique) = 14 (OSC 8 émis), 3 (`Text_Then_URL`), 0 (libellé seul).
- `Render` (2 surcharges) : `Pre'Class` `Text'Length <= Natural'Last - Max_Render_Overhead`, `Post'Class`
  borne le résultat. `'Class` car `Style_Type` est tagué (c29fc9f5).
- `Hyperlink` et `Try_Hyperlink` : Pre exacte via `Link_Reserve` ; Post sur la longueur du résultat
  (`Try_Hyperlink` : seulement pour un résultat Ok).
- `Style_Seam.Render` (privé cli) : Pre sur `To_Text (Text)'Length`, car `To_Text` peut remplacer un octet
  invalide par U+FFFD (3 octets). La façade de test `aclida_test_style` porte la même Pre (da58c438).
- Tests : style 208/208 ; cas Try_Hyperlink Ok `Text_Then_URL` et `Plain_Text` ajoutés (3751062d).

### a.2 terminal (`libs/aclida_terminal`)

- `Byte_Length` public, O(1) : longueur du texte stocké (ed8ef834, llr_41.5).
- `Indent_Count` public, O(N) : `UTF_8_Storage` n'offre pas d'accès par élément ; coût justifié dans la
  spécification (834dbf7f).
- Pre/Post : `Concat` (`"&"`), `Append_Newline`, `Indent`, `Repeat_Plain`.
- Pre de `Concat` et `Append_Newline` vérifiée par analyse (≈ 2 Gio, inspection du contrat), sans test
  dédié ; ni exemption ni symbole public ajouté (O-B5-3).
- `-gnata` reste dans `aclida_terminal.gpr` et ses tests (711eaa83). Le projet ne compile pas `common`
  (`Source_Dirs` = `src`), donc la politique ADR-0046 est respectée ; suite cli mesurée à 8 s (9f21cd1a).
- Tests : terminal 55/55 (`aclida_terminal_capacity_tests` : Pre de `Repeat_Plain` testée par
  `Assertion_Error`, `Test_Repeat_Plain_Pre_Violated`).

### a.3 reflow (`libs/reflow`)

- `Wrap_Fits` / `Wrap_Bytes`, `Fill_Fits` / `Fill_Bytes` : prédicat exact (`<= Natural'Last`) ; `_Bytes`
  mesure la traversée de `Wrap`/`Fill` sans allouer le résultat (8a02994a).
- `Nonblank_Count` public ; Pre de `Indent` : `Nonblank_Count * Prefix'Length <= Natural'Last - Text'Length`.
- Tampons exacts : dimensionnés depuis l'entrée. Avant correctif, `Init_Raw (1 .. 4n+4)` levait
  `Constraint_Error` pour un texte d'un octet avec indent de 9 espaces (sonde 79e59b2f ; Q-B5-2 = 1).
- Tabulations et blancs en attente comptés par compte, non matérialisés (de31134f, 2aaf4f6b ; O-B5-5).
  Blancs de tête comptés, `Fill` en flux : la table de lignes n'est plus sur la pile.
- ESC seul : `N_Tok = 0` menait à `Positive (0)` ; corrigé (d4ee1dda).
- Ordre ANSI après blancs de tête restauré (15ec54dc, test Ansi-047) ; 2aaf4f6b avait changé ce
  comportement, rétabli après revue.
- Lint du gate (clôtures #1 et #2) : `-gnatwj` et `-gnatwr` corrigés dans 972dfcab (§ g.2, § g.3).
- Tests : reflow 111/111.

### a.4 build (`-gnata`)

- `-gnata` retiré des 4 gpr style/reflow (lib et tests) : d54c5175 (Q-B5-5 = 1). Gpr identiques à main.
- Cause mesurée : le projet style compile `libs/common/src` ; avec `-gnata`, `Dynamic_Predicate` de
  `UTF_8_String` et `Type_Invariant` de `Stored_String` rescannent le texte à chaque `Append` (O(n²)).
- Mesures VPS : suite cli 8-10 s → 105-126 s (test 053 rouge) ; suite reflow 76-79 s → plus de 300 s.
- Conséquence : les Pre/Post B5 de style et reflow ne sont plus contrôlées à l'exécution (§ f, ADR-0046).

### a.5 exigences

- CONOPS § 5.5 « sortie terminal composée » (`requirements/conops.md`, 8c530ddf). Validé tel quel par
  l'humain (2026-12-11). Digest modifié : re-signature humaine requise (§ f.3).
- `hlr_14_terminal` : item .1 (capacité, 4c3d1f7b). Backlog `hlr_14_terminal_backlog` : item .1
  (composition, draft, sans LLR ; O-B5-4).
- `llr_41_terminal_capacity` : items 41.1 à 41.5 (`Byte_Length` = 41.5, ajouté après revue, ed8ef834).
- Items passés à `implemented` dans le commit qui livre le code (O-B5-1) : `llr_26` (26.10), `llr_27`
  (27.7, 27.9, 27.10), `llr_32.9`, `llr_33.6`, `llr_34.5`.
- `llr_27` item 7 « no length cap » révisé ; `llr_27` ramené à moins de 120 colonnes (ba2aa9a9).
- Carte de migration régénérée (06c8b721, c215640e, 5724702e) ; `validate-reqs` RC 0.
- Tags `--@covers` des tests terminal : 55 routines, 37 en `none:` précis (§ f.2, Q-B5-6/7).

### a.6 ADR-0046

- `docs/adr/0046-assertion-policy-for-common-sources.md` : accepted, 2026-12-12, décideur humain
  (Q-B5-5 option 1). Amende ADR-0003 (+11 / -2 lignes, 0003 § « Amended by »). Index `docs/adr/README.md`.
- Politique effective : `common` sans assertions dans le binaire ; jamais `-gnata` sur un projet qui compile
  `common`. Lot ultérieur pour une cible d'assertions mesurée (§ f).

## b. Contrats publics (delta B5, `d81296ab..HEAD`)

Lignes vérifiées au commit `972dfcab` par sondage (`Max_Render_Overhead`, `Link_Reserve`, `Byte_Length`,
`Indent_Count`, `Repeat_Plain`, `Wrap_Fits`, `Nonblank_Count`). Seuls les symboles ajoutés ou dont le contrat
change pendant B5 sont listés.

| Symbole | Fichier:ligne | Contrat |
|---|---|---|
| `Style.Max_Render_Overhead` | `libs/style/src/aclida-style.ads:551` | constante 58 |
| `Style.Link_Reserve` | `aclida-style.ads:682` | Post `in 0 \| 3 \| 14` (l. 687) |
| `Style.Render` (sans fond) | `aclida-style.ads:588-589` | Pre'Class l. 588 ; Post'Class l. 589 |
| `Style.Render` (avec fond) | `aclida-style.ads:657-658` | Pre'Class l. 657 ; Post'Class l. 658 |
| `Style.Hyperlink` | `aclida-style.ads:706-716` | Pre l. 706-711 ; Post l. 712-716 |
| `Style.Try_Hyperlink` | `aclida-style.ads:734-747` | Pre l. 734-739 ; Post l. 740-747 (Ok) |
| `Style_Seam.Render` (privé cli) | `libs/cli/src/aclida-cli-style_seam.ads:42-49` | Pre l. 48-49 |
| Façade test `Render` | `libs/cli/tests/src/aclida_test_style.ads:27-34` | Pre l. 33-34 |
| `Terminal.Byte_Length` | `libs/aclida_terminal/src/aclida-terminal.ads:158` | O(1), sans Pre |
| `Terminal.Indent_Count` | `aclida-terminal.ads:169` | retour `Positive`, O(N) |
| `Terminal.Concat` / `"&"` | `aclida-terminal.ads:219-225` | Pre l. 221 ; Post l. 222 |
| `Terminal.Append_Newline` | `aclida-terminal.ads:234-237` | Pre l. 236 ; Post l. 237 |
| `Terminal.Indent` | `aclida-terminal.ads:248-251` | Pre l. 250 ; Post l. 251 |
| `Terminal.Repeat_Plain` | `aclida-terminal.ads:262-268` | Pre l. 264-267 ; Post l. 268 |
| `Reflow.Wrap_Fits` | `libs/reflow/src/aclida-reflow.ads:215` | prédicat, sans Pre |
| `Reflow.Wrap_Bytes` | `aclida-reflow.ads:217-218` | Pre l. 218 (Wrap_Fits) |
| `Reflow.Wrap` | `aclida-reflow.ads:221-224` | Pre l. 223 ; Post l. 224 (Pre Width : U4) |
| `Reflow.Fill_Fits` | `aclida-reflow.ads:262` | prédicat, sans Pre |
| `Reflow.Fill_Bytes` | `aclida-reflow.ads:264-265` | Pre l. 265 (Fill_Fits) |
| `Reflow.Fill` | `aclida-reflow.ads:268-271` | Pre l. 270 ; Post l. 271 |
| `Reflow.Nonblank_Count` | `aclida-reflow.ads:293` | retour `Natural`, sans Pre |
| `Reflow.Indent` | `aclida-reflow.ads:298-302` | Pre l. 300-301 ; Post l. 302 |

Remarques :
- Aucun symbole supprimé par B5 : `Concat`, `Append_Newline`, `Indent` sont redéclarés avec Pre/Post.
- `Style_Seam` et les façades de test (`aclida_test_style`) : Pre au niveau seam, non publiques hors cli.
- `Terminal_Seam` : aucune modification B5 (renommages héritent des Pre, § c).

## c. Adaptateurs et façades (cli)

| Unité | Fichiers | Rôle B5 |
|---|---|---|
| `Aclida.CLI.Style_Seam` | `libs/cli/src/aclida-cli-style_seam.ads/.adb` | privé ; Pre `Render` (42-49) |
| `Aclida.CLI.Terminal_Seam` | `libs/cli/src/aclida-cli-terminal_seam.ads/.adb` | privé ; renames inchangés |
| `aclida_test_style` | `libs/cli/tests/src/aclida_test_style.ads/.adb` | façade ; Pre l. 33-34 |

Ces adaptateurs sont à reprendre en U5 comme ceux de U4 (à confirmer). Les appelants `Off` (≈ 60
`Style_Seam.Render`, ≈ 15 `Terminal."&"`) ne sont pas prouvés sur leur Pre. Depuis d54c5175, la Pre de
`Style.Render` n'est plus contrôlée à l'exécution : GNAT la génère dans le corps appelé, compilé sans
`-gnata` (ADR-0046 ; § f).

## d. Décisions

### d.1 Décisions humaines

| Décision | Sens | Revue (consensus) | Référence |
|---|---|---|---|
| Q-B5-1 = A | Pre exacte + Post ; constantes, prédicats, Byte_Length | consensus Astra 88594abe | `questions.md` |
| Q-B5-2 = 1 | Tampons Reflow corrigés dans B5 ; Max_Tokens → U5 | consensus Terra 668d916b | `questions.md` |
| Q-B5-3 = 1 | Feuille CONOPS § 5.5 ; hlr_14_terminal ; llr_41 | consensus Terra cb1da841 | `questions.md` |
| Q-B5-4 | Non humaine (question agent), tranchée par O-B5-5 | voir d.2 | `questions.md` |
| Q-B5-5 = 1 | Retrait de `-gnata` style/reflow ; ADR amendant ADR-0003 | consensus Terra a3ceab76 | `questions.md` |
| Q-B5-6 = 1 | Tests terminal dans TEST_CRATES ; tags `--@covers` ou `none:` précis | Terra e624ccbd | `questions.md` |
| Q-B5-7 = 1 | Fin d'échelle tags : 2 corrections r5 (Sonnet neuf) | bornée 80da2d7f SHIPS | `questions.md` |
| CONOPS § 5.5 | Texte validé tel quel (2026-12-11) | aveugle Terra e799ce7c : P1 corrigé | `notes.md` |

### d.2 Décisions de l'orchestrateur

| Décision | Sens | Revue | Référence |
|---|---|---|---|
| O-B5-1 | Items LLR `implemented` dans le commit de code | revue r2 style+LLR 22d3609f : sans objection | `notes.md` |
| O-B5-2 | `-gnata` sur le gpr terminal et ses tests | consensus Terra c8594811 (revue r1 terminal) | `notes.md` |
| O-B5-3 | Pre `Concat` / `Append_Newline` par analyse, sans test | consensus Terra fd2d571f (aveugle) | `notes.md` |
| O-B5-4 | HLR de composition terminal en backlog draft | consensus Terra a02336a1 (aveugle) | `notes.md` |
| O-B5-5 | Tabulations et blancs comptés par compte (a) | consensus 4cc700d3 ; divergence `Max_Tokens` | `notes.md` |
| O-B5-6 | `-gnata` sur les 4 gpr style/reflow, puis révisée | consensus 4cc700d3 ; révision a3ceab76 | `notes.md` |
| O-B5-7 | Lignes > 120 de la carte générée : réfutation | consensus cd09f052 ; idem 9c044159 | `notes.md` |

Note O-B5-1 : la revue r2 style+LLR (22d3609f, DO NOT SHIP sur le style) a examiné les LLR, dont les statuts
`implemented` introduits par le commit de code, sans objection ; seul P3 (`llr_27`, lignes > 120 colonnes) a été
relevé, puis corrigé (ba2aa9a9).

### d.3 Escalades (refus de l'agent Haiku, puis Sonnet 5.5, puis Opus 5.5)

| Sous-lot | Refus avant escalade | Escalade | Agent | Résultat |
|---|---|---|---|---|
| E5b terminal (P1 Byte_Length, Pre Concat) | 2 | Sonnet 5.5 | a2c15fc8 (T6) | ed8ef834 ; revue r3 SHIPS |
| E5c reflow (ESC seul, tampons) | 2 | Sonnet 5.5 | T10 | d4ee1dda, f384eb8f, d54c5175 ; revue r3 SHIPS |
| E5e ADR-0046 (options ≠ Q-B5-5) | 2 | Sonnet 5.5 | T13 (bb5db465) | options reproduites ; revue r3 SHIPS |
| Tags terminal (Q-B5-6/7) | Haiku ×2 → Sonnet ×2 → Opus ×1 | humain (Q-B5-7) | T15-T20 | 80da2d7f SHIPS |

Pas d'escalade pour E4 (LLR, 1 refus), E5a (style, 1 refus) : corrections par Haiku neuf.

## e. Revues et verdicts par round

Une revue = un relecteur Terra neuf par round, à l'aveugle (code et faits, sans options). Verdicts :

| Sous-lot | Round | Agent / ID | Verdict | Findings |
|---|---|---|---|---|
| LLR (E4) | r1 | Terra dc335b4b | DO NOT SHIP | P1 statut draft ; P2 `Link_Reserve` ambigu |
| Style (E5a) | r2 | Terra 22d3609f | DO NOT SHIP | P1 façade sans Pre ; P2 tests Try_Hyperlink ; P3 llr_27 |
| Style (E5a) | r3 | Terra a02336a1 (A) | SHIPS | — |
| Terminal (E5b) | r1 | Terra c8594811 | DO NOT SHIP | P1 Pre Concat non testée ; P2 Indent_Count ; P3 gpr |
| Terminal (E5b) | r2 | Terra a02336a1 (B) | DO NOT SHIP | P1 Byte_Length sans LLR ; P2 map (réfutée, O-B5-7) |
| Terminal (E5b) | r3 | Terra cd09f052 | SHIPS | — |
| Reflow (E5c) | r1 | Terra d732900a | DO NOT SHIP | P1-a blancs de tête ; P1-b table de lignes sur la pile |
| Reflow (E5c) | r2 | Terra c41d112b | DO NOT SHIP | P1 ESC seul → `Positive (0)` ; P2 llr_33 > 120 |
| Reflow (E5c) | r3 | Terra b4101d76 | SHIPS | — |
| ADR-0046 (E5e) | r1 | Terra 37f2a6cc | DO NOT SHIP | P1-a règle `-gnata` absolue ; P1-b alternatives ≠ options |
| ADR-0046 (E5e) | r2 | Terra 070318f2 | DO NOT SHIP | options ≠ Q-B5-5 → escalade Sonnet |
| ADR-0046 (E5e) | r3 | Terra 9c044159 | SHIPS | P2 index README, 166 car. (non bloquant) |
| Tags terminal (Q-B5-6) | r4 | Terra f87de89a | DO NOT SHIP | raisons « no LLR yet » fausses (llr_41.1/.3/.4) |
| Tags terminal (Q-B5-6/7) | r5 | Terra cb59b55d | DO NOT SHIP | P1 : capture (llr_39_nfr.4) ; errno (.10) |
| Tags terminal (Q-B5-7) | bornée | Terra 80da2d7f | SHIPS | 2 corrections r5 (685dad71) ; 53 autres OK |
| Build -gnata | aveugle | Terra a3ceab76 | consensus | retrait (Q-B5-5) |
| Décision Max_Tokens | aveugle | Terra 668d916b | consensus | U5 (Q-B5-2 = 1) |

Revues non réalisées : la sonde 81daff6c (Terra sur -gnata) a été annulée car non aveugle (voies listées) ;
elle n'est pas comptée. Les tours r1 à r3 de revue des tags ne sont pas consignés par identifiant dans `notes.md`.

## f. Défauts reportés, suites à donner, actions humaines

### f.1 Défauts reportés (registre U5 et lots suivants)

- **`Max_Tokens` — troncature silencieuse à 65 536 tokens** (`libs/reflow/src/aclida-reflow.adb`, Push
  ignore le surplus, l. 251-281 ; l. 275, 691). Confirmé : 65 537 tabulations, `Tab_Width => 1` → 65 536
  octets rendus, 1 perdu sans erreur. Perte de contenu, classe autre que la capacité. Renvoyé à U5.
- **`Fill` sur une entrée blanche non vide contredit llr_33.5** (« returns empty ») : renvoie des LF.
  Défaut préexistant, hors périmètre B5. Renvoyé à U5.
- **`Push_Style` tronque les séquences ANSI > 64 octets** : à confirmer (signalé pendant le travail sur
  llr_26 / llr_27, non vérifié par exécution).
- **« common tourne sans assertions sur main »** : `aclida_common.gpr` pose `-gnata`, mais le binaire
  cli compile `common/src` via style sans assertions. ADR-0046 ouvre un lot ultérieur pour une cible
  d'assertions mesurée (coût O(n²) des prédicats de `UTF_8_String` et de `Stored_String`).
- **Contrats B5 de style et reflow non contrôlés à l'exécution** (conséquence de Q-B5-5 = 1) : vérifiés
  par les tests qui assertent les longueurs exactes et par la preuve aux appelants SPARK On. Pre et Post
  de `Reflow.Indent` ne sont plus contrôlées (GNAT génère le contrôle dans le corps appelé, § a.4).
- **Génération de `docs/requirements-migration-map.md`** : lignes > 120 (convention existante ; 445 lignes
  sur main). Fichier généré, « ne pas éditer » (O-B5-7).
- **HLR de composition terminal en backlog draft, sans LLR** (`hlr_14_terminal_backlog`, O-B5-4).
- **`Indent_Count` O(N)** : `UTF_8_Storage` n'a pas d'accès par élément. Coût justifié ; à revoir si
  `UTF_8_Storage` expose un accès par slice.
- **Tampons sur pile proportionnels au paragraphe** (`Toks`, `Exp`, `Para_Str`) : préexistants.
- **Documentation double** : `libs/aclida_terminal/src/aclida-terminal.ads:253-261`, deux blocs
  `@param C` pour `Repeat_Plain` (un ancien, un nouveau). À nettoyer.

### f.2 Outillage et suites à donner (backlog)

- La ligne `closing` ne compile pas `reflow` seul avec ses warnings-as-errors ; seul `ci-local-fast` le fait
  (cause de la clôture #2 rouge sur `ci-local-fast`, § g.2).
- L'allowlist lean-ctx bloque `env`, `setsid`, `timeout` et `prove_diff` direct ; le mot « gnatprove » est
  bloqué par un hook. Les gates passent par `gmake remote-gate` / `local-gate` uniquement.
- Le runner AUnit n'a pas de filtre : une suite entière tourne même pour un test ciblé.
- Le binaire cli doit être lancé depuis `libs/cli/tests` (golden KI-046).
- Les objets locaux sont corrompus par les builds tués par OOM (échec local `Received_Octets`, 15 dossiers
  `obj/` et `lib/` mis à la corbeille avant le gate VPS 066693c8).
- Des agents runners rendent la main avec un moniteur en arrière-plan.
- 37 routines terminal en `none:` faute de LLR de composition (HLR backlog `hlr_14_terminal_backlog.1`).
- `llr_39_nfr.4` en verification review : les tests de capture ne peuvent pas la citer (E-TRACE-METHOD).

### f.3 Actions humaines post-merge

1. **Re-signature du CONOPS** (`gmake signoff`) : § 5.5 change le digest de `requirements/conops.md`.
   Ne pas signer depuis un agent.
2. **Validation de l'ADR-0046** (statut `accepted` dans le fichier ; décideur humain, Q-B5-5 option 1) :
   relecture et acceptation formelle.
3. **`Max_Tokens` vers U5** : troncature silencieuse à 65 536 tokens (§ f.1).
4. **« common sans assertions » vers un lot ultérieur** : cible d'assertions mesurée (ADR-0046).
5. **`Fill` sur une entrée blanche non vide** : contredit llr_33.5 (§ f.1) ; à trancher.
6. **`Push_Style` tronque l'ANSI au-delà de 64 octets** : à confirmer par exécution (§ f.1).
7. **Backlog outillage** (§ f.2).
8. **Resynchronisation de `.proof-cache`** après le merge, depuis la branche reprouvée.
9. **Remise en place ou suppression des 3 backups de cache sur la tour** :
   `~/remote-gate/b5-proof-cache-backup/20261212-113918`, `20261212-165816`, `20261212-175012`.
10. **LLR de composition terminal** : 37 routines en `none:` (`hlr_14_terminal_backlog.1`, § f.2).

## g. Gate de clôture

Trois gates sur trois commits de code. Chaque `.rc` a été relu par l'orchestrateur, pas seulement le résumé
des agents.

### g.1 Clôture #1, tour @0e14882d (slug remote-gate-0e14882d3195)

17/20 verts. Trois rouges, tous corrigés avant la clôture #2 :

- `build-style-dev` : `-gnatyl` sur `aclida-style.adb` (lignes 1213, 1223, 1236), corrigé par 76acb4ff.
- `reqs` : E-TRACE-UNCOVERED llr_41.1 à llr_41.5. Cause : `TEST_CRATES` (Makefile:94) n'incluait pas
  `libs/aclida_terminal/tests`. Corrigé par Q-B5-6 (8b6e5366 et suivants).
- `pre-review` : FORMAT seul (11 fichiers du diff), corrigé par fd231d03.

Preuve fraîche (527 s, 7 crates prouvées) ; prove-diff sans nouvelle finding ; test-cli 3137/3137 ; coverage
89,71 % contre 87,34 % ; versions crates 16.1.0. `ada_tracer` gnat 15.1.2 = pin d'outil, identique au gate U4.

### g.2 Clôture #2, tour @387c1bd2 (slug remote-gate-387c1bd2e483)

20/20 RC 0.

| Étape | RC | durée |
|---|---|---|
| build-dev | 0 | 20 s |
| build-style-dev | 0 | 3 s |
| build-style-release | 0 | 2 s |
| build-release | 0 | 40 s |
| test-cli | 0 | 95 s |
| e2e | 0 | 237 s |
| prove | 0 | 764 s |
| prove-diff-* (7 crates) | 0 | 0-1 s |
| flow | 0 | 14 s |
| coverage | 0 | 251 s |
| reqs | 0 | 61 s |
| pot | 0 | 45 s |
| dco | 0 | 1 s |
| pre-review | 0 | 6 s |

- Preuve sans cache (backup `~/remote-gate/b5-proof-cache-backup/20261212-165816`), 7 crates prouvés.
- prove-diff : common 8/8, style 8/8, cli 112/112, autres 0.
- test-cli 3137/3137 (test 053 OK) ; coverage 89,71 % contre 87,34 % ; versions 16.1.0.

Puis `ci-local-fast` VPS @387c1bd2 : RC 2. Les warnings `-gnatwj` (lignes 547, 589 : agrégats `()`) et
`-gnatwr` (lignes 822, 846 : conversions redondantes) dans `aclida-reflow.adb` sont traités en erreur par le
job « build every crate (dev + release) ». La clôture tour ne construit pas `reflow` seul : angle mort (§ f.2).

### g.3 Gate partiel @972dfcab (slug remote-gate-972dfcab0e95)

Décision du parent, selon le précédent B6 de U4 : pas de troisième clôture complète. La seule modification
depuis 387c1bd2 est syntaxique (T21, 972dfcab) : `[]` à la place de `()` pour les agrégats, deux conversions
redondantes retirées, reformatage. Vérifié : `build_all_crates` dev/release, 7 crates, RC 0 ; reflow 111/111.

```diff
 libs/reflow/src/aclida-reflow.adb | 11 ++++-------
 1 file changed, 4 insertions(+), 7 deletions(-)
```

Diff exact (`git diff 387c1bd2 972dfcab`) :

```diff
diff --git a/libs/reflow/src/aclida-reflow.adb b/libs/reflow/src/aclida-reflow.adb
index 5eee12e6..02199e9c 100644
--- a/libs/reflow/src/aclida-reflow.adb
+++ b/libs/reflow/src/aclida-reflow.adb
@@ -544,7 +544,7 @@ package body Aclida.Reflow is
    ---------------------------------------------------------------------------
    function Spaces (Count : Long_Long_Integer) return String
-   is (1 .. Natural (Count) => ' ');
+   is [1 .. Natural (Count) => ' '];
    type Out_Sink is record
       Counting : Boolean := False;
@@ -586,7 +586,7 @@ package body Aclida.Reflow is
             return;
          end if;
-         Append (Sink.Buf, (1 .. Natural (Count) => C));
+         Append (Sink.Buf, [1 .. Natural (Count) => C]);
       end if;
       Sink.Total := Sink.Total + Natural (Count);
       Sink.Last := C;
@@ -819,9 +819,7 @@ package body Aclida.Reflow is
                               Line_Buf := To_Stored (Tok_Str);
                               Line_Width := Line_Width + Long_Long_Integer (W);
                               Has_Word := True;
-                           elsif Long_Long_Integer (Line_Width) + Pend_Ws_N + Long_Long_Integer (W)
+                           elsif Line_Width + Pend_Ws_N + Long_Long_Integer (W) <= Long_Long_Integer (Avail) then
                               --  Word fits on current line.  Here the pending whitespace is at most
                               --  Avail, so its octets are bounded by the width.
@@ -842,8 +840,7 @@ package body Aclida.Reflow is
                                     Pos            : Positive := Tok_Str'First;
                                     On_Line_Budget : constant Natural :=
                                       Natural
-                                           (0, Long_Long_Integer (Avail) - Long_Long_Integer (Line_Width) - Pend_Ws_N));
+                                        (Long_Long_Integer'Max (0, Long_Long_Integer (Avail) - Line_Width - Pend_Ws_N));
                                     First_Split    : constant Natural :=
                                       Cluster_Split (Tok_Str, On_Line_Budget, Word_Cfg);
```

Tour (slug remote-gate-972dfcab0e95) :

- build-dev 0 (21 s), build-release 0 (38 s).
- prove 0 (565 s, sans cache, backup `20261212-175012`).
- prove-diff-reflow 0 (0/0), prove-diff-cli 0 (112/112).

VPS (slug remote-gate-972dfcab0e95, 11 étapes, RC 0 chacune) :

| Étape | RC | durée | Valeur |
|---|---|---|---|
| build-dev | 0 | 74 s | — |
| build-release | 0 | 123 s | — |
| build-style-dev | 0 | 13 s | — |
| build-style-release | 0 | 8 s | — |
| test-cli | 0 | 357 s | 3137/3137, 053 OK |
| e2e | 0 | 662 s | — |
| coverage | 0 | 732 s | 89,71 % |
| reqs | 0 | 146 s | 55 fichiers, 0 erreur |
| pre-review | 0 | 22 s | 6 PASS |
| pot | 0 | 77 s | — |
| ci-local-fast | 0 | 2031 s | workflow-push PASS |

Versions : 16.1.0 ; outils épinglés `ada_tracer` 15.1.2 et `i18n_extract` 15.2.1.

Attendus : `prove-diff` sans nouvelle finding ; aucune mise à jour de `tools/proof_baseline/` ni de
`tools/coverage_baseline.json` dans ce lot.

## g bis. Gate intermédiaire VPS (commit `eb343263`, runner `066693c8`)

Gate de code sur `eb343263`. Les commits suivants ne touchent que `docs/adr/` et `workflow/utf8-b5/`
(`git diff --stat eb343263..HEAD`) : le code testé est celui de HEAD, à l'exception de la syntaxe de
972dfcab (§ g.3).

| Étape | RC | Valeur | Référence |
|---|---|---|---|
| test-cli | 0 | 3137/3137 ; test 053 OK | `066693c8-825b-484b-98ba-fdf5b13c490d` |
| e2e | 0 | — | même runner |
| durée cli (suite) | — | 7,8 s (run 2) ; main : 8-10 s | comparée à main d81296ab |
| durée reflow (suite) | — | 77 s × 2 ; main : 76-79 s | comparée à main d81296ab |
| test Overlong (`Wrap_Fits_Rejects_Overlong_Output`) | — | reflow 111/111 en 77 s au VPS | même runner |
| versions gnat_native / gnatprove / sparklib | — | 16.1.0 | vérifiées dans les logs |

Ce gate vérifie la levée de la régression de durée liée à `-gnata` (Q-B5-5 = 1). Il ne remplace pas le gate
de clôture (§ g.1, § g.2, § g.3).

## Points incertains

- Q-B5-4 est une question de l'agent reflow (non humaine, 2026-12-11) : tranchée par O-B5-5, et non par
  l'humain. Le tableau § d.1 la range en « non humaine » pour éviter une fausse décision humaine.
- `-gnata` reste sur `aclida_terminal.gpr` et ses tests, et sur `aclida_cli.gpr` (O-B5-2). Durées VPS
  @972dfcab : étape `test-cli` 357 s, `e2e` 662 s, `coverage` 732 s (étapes complètes). Durées VPS
  @eb343263 (runner 066693c8, charge ~1) : suite cli 7,8 s (run 2), reflow 77 s × 2 ; main : cli 8-10 s,
  reflow 76-79 s. Échantillon réduit : ce ne sont pas des bornes. Aucune mesure isolée de l'effet du gpr
  terminal.
- `notes.md` : modification non commitée du journal de l'orchestrateur, hors de ce commit.
