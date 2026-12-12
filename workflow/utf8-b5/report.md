# Lot B5 — rapport de clôture (capacité en octets des opérations de texte)

Lot : préconditions de longueur en octets (décision B5 = A, U4 § e), branche `feat/utf8-b5-capacity`.
Statut : code et revues terminés ; gate de clôture à compléter (§ g) ; ne pas merger avant.

## a. Périmètre et résumé

- Base : `d81296ab` (main). Commit de tête : `0e14882d`. Commits du lot : 52 (`git log --oneline d81296ab..HEAD`).
- Diffstat : 39 fichiers, +2958 / -417 (`git diff --stat d81296ab..HEAD`).
- main inchangé (pas de rebase, pas de push, pas de merge). Le commit de ce rapport ne touche que
  `workflow/utf8-b5/`.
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
- Tests : terminal 55/55.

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
- Tests : reflow 111/111.

### a.4 build (`-gnata`)

- `-gnata` retiré des 4 gpr style/reflow (lib et tests) : d54c5175 (Q-B5-5 = 1). Gpr identiques à main.
- Cause mesurée : le projet style compile `libs/common/src` ; avec `-gnata`, `Dynamic_Predicate` de
  `UTF_8_String` et `Type_Invariant` de `Stored_String` rescannent le texte à chaque `Append` (O(n²)).
- Mesures VPS : suite cli 8-10 s → 105-126 s (test 053 rouge) ; suite reflow 76-79 s → plus de 300 s.
- Conséquence : les Pre/Post B5 de style et reflow ne sont plus contrôlées à l'exécution (§ f, ADR-0046).

### a.5 exigences

- CONOPS § 5.5 « sortie terminal composée » (`requirements/conops.md`, 8c530ddf). Validé tel quel par
  l'humain (2026-12-11). Digest modifié : re-signature humaine requise (§ f).
- `hlr_14_terminal` : item .1 (capacité, 4c3d1f7b). Backlog `hlr_14_terminal_backlog` : item .1
  (composition, draft, sans LLR ; O-B5-4).
- `llr_41_terminal_capacity` : items 41.1 à 41.5 (`Byte_Length` = 41.5, ajouté après revue, ed8ef834).
- Items passés à `implemented` dans le commit qui livre le code (O-B5-1) : `llr_26` (26.10), `llr_27`
  (27.7, 27.9, 27.10), `llr_32.9`, `llr_33.6`, `llr_34.5`.
- `llr_27` item 7 « no length cap » révisé ; `llr_27` ramené à moins de 120 colonnes (ba2aa9a9).
- Carte de migration régénérée (06c8b721, c215640e, 5724702e) ; `validate-reqs` RC 0.

### a.6 ADR-0046

- `docs/adr/0046-assertion-policy-for-common-sources.md` : accepted, 2026-12-12, décideur humain
  (Q-B5-5 option 1). Amende ADR-0003 (+11 / -2 lignes, 0003 § « Amended by »). Index `docs/adr/README.md`.
- Politique effective : `common` sans assertions dans le binaire ; jamais `-gnata` sur un projet qui
  compile `common`. Lot ultérieur pour une cible d'assertions mesurée (§ f).

## b. Contrats publics (delta B5, `d81296ab..HEAD`)

Lignes à HEAD (`0e14882d`). Seuls les symboles ajoutés ou dont le contrat change pendant B5 sont listés.
Les changements U4 (B1–B4, String_Type → UTF_8_String) sont dans `workflow/utf8-u4/report.md` § b.

| Symbole | Fichier:ligne (HEAD) | Contrat |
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
| CONOPS § 5.5 | Texte validé tel quel (2026-12-11) | aveugle Terra e799ce7c : P1 corrigé | `notes.md` |

### d.2 Décisions de l'orchestrateur

| Décision | Sens | Revue | Référence |
|---|---|---|---|
| O-B5-1 | Items LLR `implemented` dans le commit de code | pas de revue aveugle consignée (voir note) | `notes.md` |
| O-B5-2 | `-gnata` sur le gpr terminal et ses tests | consensus Terra c8594811 (revue r1 terminal) | `notes.md` |
| O-B5-3 | Pre `Concat` / `Append_Newline` par analyse, sans test | consensus Terra fd2d571f (aveugle) | `notes.md` |
| O-B5-4 | HLR de composition terminal en backlog draft | consensus Terra a02336a1 (aveugle) | `notes.md` |
| O-B5-5 | Tabulations et blancs comptés par compte (a) | consensus 4cc700d3 ; divergence `Max_Tokens` | `notes.md` |
| O-B5-6 | `-gnata` sur les 4 gpr style/reflow, puis révisée | consensus 4cc700d3 ; révision a3ceab76 | `notes.md` |
| O-B5-7 | Lignes > 120 de la carte générée : réfutation | consensus cd09f052 ; idem 9c044159 | `notes.md` |

Note : O-B5-1 n'a pas de revue aveugle consignée. Le journal la rattache à la revue r2 LLR, qui ne la juge
pas explicitement. À confirmer si l'humain veut un avis séparé.

### d.3 Escalades (refus de l'agent Haiku, puis Sonnet 5.5)

| Sous-lot | Refus avant escalade | Escalade | Agent | Résultat |
|---|---|---|---|---|
| E5b terminal (P1 Byte_Length, Pre Concat) | 2 | Sonnet 5.5 | a2c15fc8 (T6) | ed8ef834 ; revue r3 SHIPS |
| E5c reflow (ESC seul, tampons) | 2 | Sonnet 5.5 | T10 | d4ee1dda, f384eb8f, d54c5175 ; revue r3 SHIPS |
| E5e ADR-0046 (options ≠ Q-B5-5) | 2 | Sonnet 5.5 | T13 (bb5db465) | options reproduites ; revue r3 SHIPS |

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
| Build -gnata | aveugle | Terra a3ceab76 | consensus | retrait (Q-B5-5) |
| Décision Max_Tokens | aveugle | Terra 668d916b | consensus | U5 (Q-B5-2 = 1) |

Revues non réalisées : la sonde 81daff6c (Terra sur -gnata) a été annulée car non aveugle (voies listées) ;
elle n'est pas comptée.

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

### f.2 Outillage (backlog)

- L'allowlist lean-ctx bloque `env`, `setsid`, `timeout` et `prove_diff` direct : les gates passent par
  `gmake remote-gate` / `local-gate` uniquement.
- Le runner AUnit n'a pas de filtre : une suite entière tourne même pour un test ciblé.
- Le binaire cli doit être lancé depuis `libs/cli/tests` (golden KI-046).
- Les objets locaux sont corrompus par les builds tués par OOM (échec local `Received_Octets`, 15 dossiers
  `obj/` et `lib/` mis à la corbeille avant le gate VPS 066693c8).

### f.3 Actions humaines post-merge

1. **Re-signature du CONOPS** (`gmake signoff`) : § 5.5 change le digest de `requirements/conops.md`.
   Ne pas signer depuis un agent.
2. **Validation de l'ADR-0046** (statut `accepted` dans le fichier ; décideur humain, Q-B5-5 option 1) :
   relecture et acceptation formelle.
3. **Report au registre et aux lots suivants** : `Max_Tokens` (U5), « common sans assertions » (lot
   d'assertions mesurée).
4. **Backlog outillage** (§ f.2).
5. **Resynchronisation de `.proof-cache`** après le merge, depuis la branche reprouvée.
6. **Remise en place du cache de preuve** sauvegardé sur la tour dans `~/remote-gate/b5-proof-cache-backup/`
   (sauvegarde faite avant la preuve sans cache du runner de clôture 477b034b).

## g. Gate de clôture

Gate tour `closing` sur `0e14882d` (preuve sans cache), à compléter par l'orchestrateur. Le runner
`477b034b-0b92-4f9f-9685-b80179f05df4` est lancé ; `RC`, durée, hôte et HEAD à saisir après vérification
des `.rc` (ne pas se fier au résumé de l'agent).

| Étape | RC | durée | hôte | HEAD |
|---|---|---|---|---|
| build-dev | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| build-style-dev | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| build-style-release | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| build-release | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| test-cli | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| e2e | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-common | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-style | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-reflow | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-layout | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-aclida-terminal | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-cli | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| prove-diff-docgen | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| flow | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| coverage | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| reqs | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| pot | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| dco | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| pre-review BASE=main | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |
| ci-local-fast (VPS) | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER | À COMPLÉTER |

Attendus à vérifier une fois complété : `prove-diff` sans nouvelle finding ; baseline inchangée (aucune
mise à jour de `tools/proof_baseline/` ni de `tools/coverage_baseline.json` dans ce lot) ; versions
`gnat_native`, `gnatprove`, `sparklib` = 16.1.0 dans chaque log.

## g bis. Gate intermédiaire VPS (commit `eb343263`, runner `066693c8`)

Gate de code sur `eb343263`. Les commits suivants (`b98e73b0`, `bb5db465`, `0e14882d`) ne touchent que
`docs/adr/` et `workflow/utf8-b5/` (`git diff --stat eb343263..HEAD`) : le code testé est celui de HEAD.

| Étape | RC | Valeur | Référence |
|---|---|---|---|
| test-cli | 0 | 3137/3137 ; test 053 OK | `066693c8-825b-484b-98ba-fdf5b13c490d` |
| e2e | 0 | — | même runner |
| durée cli (suite) | — | 7,8 s (run 2) ; main : 8-10 s | comparée à main d81296ab |
| durée reflow (suite) | — | 77 s × 2 ; main : 76-79 s | comparée à main d81296ab |
| versions gnat_native / gnatprove / sparklib | — | 16.1.0 | vérifiées dans les logs |

Ce gate vérifie la levée de la régression de durée liée à `-gnata` (Q-B5-5 = 1). Il ne remplace pas le gate
de clôture (§ g). `ci-local-fast` VPS : à compléter (§ g).

## Points incertains

- Q-B5-4 est une question de l'agent reflow (non humaine, 2026-12-11) : tranchée par O-B5-5, et non par
  l'humain. Le tableau § d.1 la range en « non humaine » pour éviter une fausse décision humaine.
- O-B5-1 n'a pas de revue aveugle consignée (§ d.2).
- Le journal ne dit pas si la Pre de `Repeat_Plain` (l. 264-267) est couverte par un test : seul son
  contrat est vérifié par analyse et par la revue.
- Le plan (E6, tests de seuil) indique « todo », mais `aclida_reflow_high_bounds_tests.adb` (329 lignes)
  et `aclida_terminal_capacity_tests.adb` (198 lignes) existent. Couverture à confirmer au gate.
- Le test `Test_Wrap_Fits_Rejects_Overlong_Output` (indent 150 000) bloquait à 100 % CPU pendant le travail
  reflow ; le journal l'attribue à `-gnata` sur `common` (retiré en d54c5175). Reflow 111/111 au commit
  `eb343263` ; à confirmer au gate de clôture.
- `-gnata` reste sur `aclida_terminal.gpr` et ses tests, et sur `aclida_cli.gpr`. Le journal conclut à une
  absence d'effet sur les durées (suite cli 8 s avec le gpr terminal, 9f21cd1a), sans mesure sur HEAD exact.
- Le worktree contient une modification non commitée de `workflow/utf8-b5/notes.md` (orchestrateur) :
  hors de ce rapport, non commitée ici.
- Durées VPS (runner 066693c8, charge ~1) : cli 7,8 s (run 2), reflow 77 s × 2 ; main : cli 8-10 s,
  reflow 76-79 s. Échantillon réduit : ce ne sont pas des bornes.
