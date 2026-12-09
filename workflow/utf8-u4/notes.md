# utf8-u4 — notes (passation)

Lot U4 du chantier utf8-string-type : pile terminal (`aclida_terminal`, `style`, `reflow`, `layout`) sans anystrings
(migration-plan.md ligne U4 ; ADR-0045 §1-3, §5). Branche `feat/utf8-u4-terminal-stack`, base main 752ef03f.
Worktree /home/heziode/.paseo/worktrees/2sulhz1d/utf8-u4 ; Paseo workspace wks_bccdecf5aa22bb3d (srv_tKppX7rQUaTw).
Décisions humaines du lot : B1, B2… ; décisions orchestrateur : O-U4-n. Rapport au parent, jamais à l'humain.

## Règles permanentes (humain) — s'appliquent à toutes les sessions
- 2026-12-06 — Revue aveugle préalable de TOUT questionnement : question humaine ET arbitrage O-U4 tranché par
  l'orchestrateur (refus/acceptation d'écart, réfutation de finding, choix de représentation ; aucune exception pour les
  petits arbitrages). D'abord, revue indépendante de la problématique : Codex Astra high (choix de conception) ou Terra
  (classification, atteignabilité). Le problème lui est donné À L'AVEUGLE (code + faits, sans options ni
  recommandation). Puis comparer ; la décision ou la question indique « consensus » ou « divergence » et cite toute
  option nouvelle proposée par le relecteur.
- 2026-12-06 — Jamais `Ada.Strings.Unbounded` (ni appel ni nom) dans le code Aclida pour stocker des données (seule
  exception : la vue complète privée de `Aclida.UTF_8_Storage`, ADR-0045 §3). Si une preuve l'exige → le codeur
  s'arrête, question humaine.
- 2026-12-06 — (parent) Tout packet codeur exige, AVANT chaque commit et chaque gate : `awk 'length > 120'` sur les
  fichiers modifiés (sortie vide) et compilation des tests (build côté tests). Un gate complet ne sert jamais à trouver
  une ligne trop longue.
- 2026-12-07 — (parent) Le démon Paseo collecte l'exécution d'un agent resté IDLE : un agent qui rend la main pendant
  qu'un gate détaché tourne n'est jamais réveillé. Tout packet codeur/runner : ne JAMAIS rendre la main pendant un
  gate ; attendre au premier plan en boucle courte bornée (`tail --pid` ou `for i in $(seq 1 N); do test -f <étape>.rc
  && break; …; done`, chaque appel < 10 min, répété jusqu'au .rc), puis rapporter. Orchestrateur : agent sans
  notification dans le délai attendu → vérifier .rc/git log et relancer par send_agent_prompt.
- 2026-12-08 (parent, lancement U4) — Toute modif d'API Ada publique NON déjà décidée (plan, ADR-0045) → question
  avant de coder. Aucune modification de baseline preuve/couverture ni d'exemption sans accord humain explicite (diff
  exact). Ni code défensif, ni Assume, ni Annotate ; code inatteignable → humain. Codeurs : gates via
  `gmake local-gate LOCAL_ARGS="…"` uniquement. Clôture : `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl
  feat/utf8-u4-terminal-stack closing"` (preuve sans cache) puis `ci-local-fast` sur le VPS ; vérifier chaque .rc
  soi-même. Un seul agent écrivain par worktree ; codeur Haiku 5.5 neuf par tâche ; relecteur Terra neuf par round,
  à l'aveugle ; escalade 2 refus → Sonnet 5.5 → 2 refus → Opus 5.5 → parent. Serena dans chaque prompt.
  Commits Conventional `git commit -s`, sans Co-Authored-By, sans marqueur breaking, ajout fichier par fichier.
  Ni merge ni push. Handoff à ~120k tokens. Coordination jobs lourds : `flock /tmp/aclida-heavy.lock` (lot CI-W
  en parallèle).

## Session 1 (2026-12-08, orchestrateur Opus 5.5)
- Contexte lu (plan migration U4, ADR-0045 §3/§5, règles U3, handoff parent). A-U1-1 : U4 lève les pins anystrings
  larges de libs/reflow/tests et libs/reflow/examples/paragraph_demo et fait passer les 7 assertions.
- Exploration déléguée : 2 agents lecture seule (terminal+style ; reflow+layout+pins). En attente.
- Exploration rendue → plan.md (b92a6a86) : 5 sous-lots, 10 changements d'API (3 décidés, 7 à valider). Écart au
  plan de migration : ~200 sites src + ~680 sites tests libs/cli appellent terminal/style en String_Type (frontière #10).
- En vol : avis aveugle Astra high a46268a8 (points #4-#10) ; codeur U4-L Haiku 66fbabf9 (layout). Après Astra :
  comparer, décisions O-U4 (planification) ou questions Q-U4 (API), rapport parent.
- U4-L oracle-passed 2d79cfc2 (prove-diff-layout RC 0 vérifié), Haiku 66fbabf9 archivé ; revue groupée avec U4-R.
- Astra a46268a8 rendu (archivable) → O-U4-1..4 + Q-U4-1..3 (questions.md, e8b3e167). Questions relayées au parent.
- En vol : codeur U4-R Haiku ca99dc00 (reflow sauf forme Wrap_Options). Refus revue U4-R : 0.
- Prochaine action : à son retour, vérifier .rc/git log, puis relecteur Terra neuf à l'aveugle (diff b92a6a86..HEAD
  limité à libs/layout + libs/reflow). Attendre réponses Q-U4-1..3 pour U4-T/U4-S.
- U4-R (Haiku ca99dc00, gardé pour corrections) : 612a1960, e7ee0e3a, b95f4a54, 187f5bb9 (doc). Vérifié : arbre propre,
  local-gate e2e / prove-diff-reflow / coverage (« none grown ») / reqs RC 0 sur b95f4a54. Écarts acceptés : helpers
  test + demo en String_Type pour les 2 indents (attente Q-U4-1) ; pins functional/radix_literals ; pas d'étape test
  reflow dans gate_steps (tests passés via coverage, 91/0).
- Revue r1 U4-L+R : Terra 5b612296, aveugle, diff b92a6a86..187f5bb9 (libs/layout, libs/reflow). Refus : 0.
- Revue r1 U4-L+R (Terra 5b612296, archivé) : DO NOT SHIP, U4R-001 P1 — indents `Wrap_Options` en String_Type
  (standard = octets sans validation, anystring standard_string_operations.adb:139-147) copiés dans Stored_String
  (aclida-reflow.adb:559, 584-586, 799-801) sans précondition ; mal formé → échec de prédicat/invariant sous -gnata,
  octets invalides en sortie sinon (reflow sans -gnata). CONFIRMED par le codeur ca99dc00. Refus U4-R = 1/2.
- Pas d'arbitrage (O-U4-5, planification) : U4R-001 reste OUVERT ; il est résolu par la forme finale des indents
  (réponse Q-U4-1, A ou B : texte typé UTF-8). Le Pre temporaire proposé par le relecteur serait un changement de
  contrat public non décidé → non appliqué. U4-R bloqué sur Q-U4-1 ; après réponse : codeur ca99dc00 (dernier pas
  Wrap_Options + U4R-001), puis revue r2 Terra neuve.
- B1/B2/B3 = A (humain, 2026-12-08, via parent) consignées 8c2d2517 ; O-U4-1..4 approuvées. Signatures exactes au
  rapport final (diffs).
- U4-R dernier pas (Wrap_Options privé + Make_Wrap_Options, retrait anystrings, U4R-001) relancé : Haiku ca99dc00.
  Ensuite : revue r2 Terra neuve (U4-L+R), puis U4-T (codeur Haiku neuf : terminal + B1/B3 + O-U4-1 adaptateur cli +
  O-U4-2 offsets scalaires), puis U4-S (B2).
- U4-R dernier pas 2e9a4858 (ca99dc00) : Wrap_Options privé + Make_Wrap_Options + Default_Wrap_Options ; plus aucun
  anystrings dans reflow ; local-gate e2e/prove-diff-reflow/coverage/reqs RC 0 sur 2e9a4858 (vérifié .rc + head).
  Écart : 8 accesseurs publics NON décidés par B1 (Width requis par le Pre ; 7 pour des tests de défauts).
- En vol : revue r2 Terra 028b967a (aveugle, b92a6a86..2e9a4858) ; classification aveugle Terra a88201ce des 8
  accesseurs (préalable à question/arbitrage). Refus U4-R : 1/2.
- Revue r2 U4-L+R (Terra 028b967a, archivé) : SHIPS ; U4R-001 CLOSED ; 2 P3 doc (U4R-101 `\n` littéral
  aclida-reflow.ads:110 ; U4R-102 commentaire test wrap_tests.adb:188) envoyés au codeur ca99dc00 (dernier travail,
  commentaires seuls, sans local-gate) ; à archiver après. Refus U4-R final : 1/2. U4-L et U4-R = SHIPS.
- Q-U4-4 (accesseurs Wrap_Options, 8 publics hors B1) posée au parent (bdb0fa6e) ; recommandation A (garder) ;
  non bloquante ; réponse à appliquer avant clôture.

## HANDOFF 2026-12-08 (session 1 → session 2) — lire d'abord
- Lire « Règles permanentes » en tête, puis plan.md et questions.md (B1-B3 = A ; O-U4-1..5 ; Q-U4-4 ouverte).
- Fait : U4-L (2d79cfc2) et U4-R (612a1960..2e9a4858 + doc P3 b3abc69f, vérifié, ca99dc00 archivé) — SHIPS r2 ; gates locaux verts
  sur 2e9a4858 (e2e, prove-diff-reflow, coverage, reqs ; prove-diff-layout sur 2d79cfc2). Vérifier que le commit doc
  P3 du codeur ca99dc00 est arrivé (git log), arbre propre, puis archiver ca99dc00.
- Prochaine action : U4-T, codeur Haiku NEUF (profil codeur, Serena), packet :
  * terminal sans anystrings (alire.toml :11/:22) ; B1 : Terminal_Buffer privé (`Text (B) return UTF_8_String`,
    `Span_Count`, `Span_At` Pre I <= Span_Count, `Empty_Buffer`), texte en Stored_String ; partie privée Terminal
    (Capture `Buffer`) en Stored_String + Append ; `Put_To_Sink` écrit `Value` sans To_UTF_8 (adb:182) ;
  * B3 : `Repeat_Plain (C : UTF_8_String; N : Natural)` Pre « exactement un scalaire » (ex. `Sequence_Width_At (C, 0)
    = C'Length`, Aclida.UTF_8) ; `Render_To_String_Type` → `Render_To_Text` return UTF_8_String ;
  * Plain, Styled, Display_Width (×2, scalaires), Captured → UTF_8_String (décidé ADR) ;
  * O-U4-2 : offsets de spans en scalaires base 1 (ADR-0019:80) ; corriger Styled/Concat/Indent (aujourd'hui unités
    de stockage) ; Walk_Buffer curseur UTF-8 monotone ; test Styled multi-octets autour d'un LF ;
  * O-U4-1 : adaptateur transitoire côté cli = enfant PRIVÉ de Aclida.CLI reprenant les profils String_Type actuels
    (renames locaux redirigés), conversions préservant les octets (pas Text_Seam.To_UTF_8_Text sur grosses sorties) ;
    façade test-support pour les tests cli (Captured ~631 sites) ; docgen (aclida_docgen_main.adb:97) et exemples
    adaptés au minimum ; aucune API publique cli ajoutée ;
  * gates : local-gate avec build-dev, build-release, test-cli, e2e, prove-diff-aclida-terminal, prove-diff-cli,
    coverage, reqs (vérifier noms dans tools/gate_steps.txt) ; spec terminal SPARK On (DIC/invariant Stored_String).
  Puis revue Terra neuve aveugle ; puis U4-S (style, B2 : Hyperlink_Result privé ; Visible_Width sans To_UTF_8 ;
  cache de détection ; tests ; appelants cli via l'adaptateur) ; puis U4-Z (CHANGELOG, docs, rapport final avec
  diffs exacts des signatures B1-B3 demandés par l'humain, gate tour closing + ci-local-fast VPS).
- O-U4-3 : Write_Failure_Message hors périmètre, signalé au parent pour U5e.

## Session 2 (2026-12-08, orchestrateur Opus 5.5, remplace d687e182)
- B4 (Q-U4-4) = A (humain, via parent) : 8 accesseurs Wrap_Options gardés ; à lister au rapport final. Q-U4-4 close.
- Vérifié : HEAD 39c1236b, arbre propre, P3 doc b3abc69f présent.
- En vol : codeur U4-T Haiku 7835a236 (packet = handoff + B1/B3/O-U4-1/O-U4-2 ; gate local-gate build-dev build-release
  test-cli e2e prove-diff-aclida-terminal prove-diff-cli coverage reqs). Refus U4-T : 0. Ensuite revue Terra aveugle.
- U4-T (Haiku 7835a236, gardé pour corrections ; relancé 1× après collecte Paseo pendant un build) : 8b74b64a..b68ac22b
  (7 commits ; 8b74b64a seul casse le build cli). Vérifié : arbre propre ; build-release .rc 0 ; logs sans .rc :
  test-cli 3135/0, e2e tout ok, coverage « none grown » 89.59 %, reqs 0 erreur (8905b6c0), prove-diff-cli/terminal ok
  (8905b6c0). ANOMALIE outil : local-gate n'écrit ni .rc ni fin de .meta pour la plupart des étapes (runner tué ?) →
  signalé au parent ; logs acceptés comme preuve intermédiaire, gate tour de clôture fait foi.
- Question codeur : Pre Is_Well_Formed de To_Text (seam cli) vs texte utilisateur mal formé → atteignabilité confiée
  à la revue aveugle r1 (Terra 8a7ac1d2, diff 01d1e067..b68ac22b). Refus U4-T : 0.
- Revue r1 U4-T (Terra 8a7ac1d2, archivé) : DO NOT SHIP, 3 P1 : U4T-001 Indent ne coupe pas les spans aux LF
  (CONFIRMED, fix d4e63c08) ; U4T-002 Pre To_Text atteignable (codeur : REFUTED sur le chemin cité, Format_Error rend
  Custom_Message brut ; Pre retirée quand même) ; U4T-003 commits non compilables (CONFIRMED, historique réécrit :
  4bcc200d unique). Refus U4-T = 1/2.
- O-U4-6 (consensus avec le fix_hint du relecteur aveugle) : To_Text du seam cli totale, substitution U+FFFD comme
  Text_Seam (37ff94ae). Chemin U+FFFD sans test (aucune entrée cli atteignable trouvée).
- Défaut hors U4 trouvé par le codeur : version (String_Type) contenant 0xFF rendue par Render_Section →
  Ada.Strings.UTF_Encoding.Encoding_Error avant le seam → signalé au parent (U5).
- Gate local 37ff94ae : .rc 0 build-dev, build-release, prove-diff-aclida-terminal, prove-diff-cli, reqs ; logs sans
  .rc : test-cli 3135/0, e2e 36 ok, coverage none grown 89.60 %. Branche locale backup/u4t-pre-rewrite à supprimer
  en U4-Z.
- Revue r2 U4-T (Terra 38af4974, archivé) : DO NOT SHIP — U4T-101 P1 To_Text pas totale (Pre longueur de
  To_Well_Formed, Natural'Last/3) ; U4T-102 P2 façade de test ≠ seam (pas de substitution) ; U4T-103 P3 doc
  contradictoire + commentaires String_Type résiduels du spec terminal. Refus U4-T = 2/2 → escalade Sonnet 5.5 neuf ;
  Haiku 7835a236 archivé.
- Avis aveugle Astra high 507b18df (archivable) : atteignable (texte applicatif long, concaténations) ; recommande
  To_Text = Text_Seam.Message_Text (To_UTF_8 (Item), Substitution.MAX_INPUT_LENGTH) : valide → préservé, mal formé
  ≤ seuil → U+FFFD, mal formé > seuil → diagnostic fixe existant ; rejette Pre de longueur / type borné / Result.
- O-U4-7 (consensus Astra ; précise O-U4-6) : appliquer cette forme ; interne au paquet privé, aucune API publique.
- U4-T corrections r2 (Sonnet 3b62411e, gardé) : ab3367b6 (To_Text via Message_Text, O-U4-7), 4eec76f1 (doc). 3/3
  CONFIRMED. Gate local 4eec76f1 : 8 .rc = 0 vérifiés (build-dev, build-release, test-cli, e2e, prove-diff-terminal,
  prove-diff-cli, coverage, reqs). Rendu --help réel d'une description mal formée → Encoding_Error dans
  Style.Visible_Width (amont du seam) → à traiter/vérifier en U4-S (Visible_Width sans To_UTF_8) ; sinon U5.
- En vol : revue r3 Terra 4fea2c4d (aveugle, 01d1e067..4eec76f1). Refus U4-T : 2 (Haiku) + 0/2 (Sonnet).
- Revue r3 U4-T (Terra 4fea2c4d, archivé) : DO NOT SHIP — U4T-201 P1 Repeat_Plain de la façade test sans Pre ;
  U4T-202 P2 To_Text façade sans 3e cas. Refus Sonnet 1/2. Corrigé 72a3041e (Sonnet 3b62411e) : Repeat_Plain mort
  retiré ; paquet de test Aclida.CLI.Terminal_Text_Test_Seam (libs/cli/tests) délègue au seam. Gate 72a3041e :
  build-dev, test-cli (OOM parasite 1er passage, relance 0), coverage, reqs .rc = 0 vérifiés.
- En vol : revue r4 Terra 021f8aaa (aveugle, 01d1e067..72a3041e).
- Revue r4 U4-T (Terra 021f8aaa, archivé) : SHIPS ; U4T-301 P3 commentaire corrigé 68c4a1b9 (Sonnet 3b62411e,
  archivé). U4-T CLOS : 4bcc200d..68c4a1b9 ; refus Haiku 2/2 + Sonnet 1/2 (3 au total). Gate complet 4eec76f1 tout 0 ;
  72a3041e (tests seuls) build-dev/test-cli/coverage/reqs 0.
- Suivant : U4-S, codeur Haiku neuf.
- U4-S (Haiku 102b718c, gardé) : 0da4271f (commit unique). Gate local 0da4271f : 11 .rc = 0 vérifiés (build-dev,
  build-style-dev/release, build-release, test-cli, e2e, prove-diff-style/terminal/cli, coverage, reqs) ; style 183/0,
  terminal 43/0, cli 3137/0. anystrings absent des 4 manifestes. NB prove-diff = comparaison de capture (pas de preuve
  relancée) → la preuve fraîche est au gate tour.
- Question codeur : --help avec description C3 28 : plus d'exception, mais octets émis bruts hors seam (pas de
  U+FFFD) → classement régression/préexistant confié à la revue r1 aveugle (Terra e1d52051, 0e4766fc..0da4271f).
  Points ouverts signalés par le codeur : Env_Or_Empty → To_Well_Formed Pre longueur non garantie (cf. U4T-101) ;
  rattachement --@covers llr_12_help.15 partiel. Refus U4-S : 0.
- Revue r1 U4-S (Terra e1d52051, archivé) : DO NOT SHIP — U4S-001 P1 Env_Or_Empty → To_Well_Formed Pre longueur
  (régression branche) ; U4S-002 P2 test --help C3 28 faible. --help émet bien EF BF BD 28 (amélioration vs main) →
  question codeur close. Refus U4-S 1/2. O-U4-8 (consensus fix_hint aveugle) : valeur env > seuil → clé vide.
- Gate coverage RC 2 (aclida-style.adb 144→146, branches du garde) → O-U4-9 (patron U4-T validé r4) : paquet enfant
  privé Aclida.Style.Environment_Key (limite en paramètre) + paquet de test enfant dans libs/style/tests ; pas de
  baseline. Commits fe1ee7df, 370d2c14, 039b1e47, 43436407. Gate 43436407 : 9 .rc = 0 vérifiés, none grown ;
  style 187/0.
- En vol : revue r2 Terra 8d85bd7a (aveugle, 0e4766fc..43436407).
- Revue r2 U4-S (Terra 8d85bd7a, archivé) : DO NOT SHIP — U4S-101 P1 concaténations des API publiques UTF_8_String
  sans contrat de capacité (style.adb:904/976/1227/1287 ; Text'Length proche de Natural'Last → Constraint_Error) ;
  U4S-102 P2 --@covers llr_30_style_adaptive.4 erroné (env key) ; U4S-103 P2 --@covers llr_12_help.15 non démontré
  (test --help C3 28). Refus Haiku 2/2 → escalade Sonnet neuf ; Haiku 102b718c archivé.
- U4S-101 = choix de contrat public possiblement transverse → avis aveugle Astra high fd9fbc2a en vol ; Sonnet traite
  d'abord U4S-102/103.
- Avis Astra fd9fbc2a (archivé) sur U4S-101 → O-U4-10 (consensus) : rebase à 1 (régression U4, tranches à indices
  élevés) dans U4 ; plafond de capacité préexistant → Q-U4-5 → B5 = A (lot transverse après U4, obligation ouverte
  au rapport final).
- U4-S corrections r2 (Sonnet 811b7b85, gardé) : 0bee852a, 01d9ea18 (rattachements → TAG-GAP), 60f0fdb1 (style
  Rebased), 924cb128 (tests terminal), 092b9721 (reflow). 3/3 CONFIRMED ; tests rouges avant fix (style, reflow).
  Gate élargi 092b9721 : 12 .rc = 0 vérifiés ; style 197/0, terminal 47/0, reflow 97/0.
- En vol : revue r3 Terra (aveugle, 0e4766fc..092b9721). Refus U4-S : Haiku 2/2 + Sonnet 0/2.
- Revue r3 U4-S (Terra 99a725d4, archivé) : SHIPS ; U4S-201 P3 (tests haute borne ASCII seulement : ajouter un cas
  multi-octets + ANSI à Positive'Last sur Strip_Ansi / Visible_Width / borne 1) → à faire en U4-Z. U4-S CLOS :
  0da4271f..092b9721 ; refus Haiku 2/2 + Sonnet 0/2. Sonnet 811b7b85 archivé. Aucun agent en vol.

## HANDOFF 2026-12-08 (session 2 → session 3) — lire d'abord
- Lire « Règles permanentes », puis questions.md (B1–B5 = A ; Q-U4-1..5 closes) et cette section.
- Fait : U4-L (2d79cfc2), U4-R (612a1960..2e9a4858, b3abc69f), U4-T (4bcc200d..68c4a1b9), U4-S (0da4271f..092b9721),
  tous SHIPS. Dernier gate local complet vert : 092b9721 (12 .rc = 0). HEAD = ce commit de notes, arbre propre.
- Décisions orchestrateur session 2 (toutes avec avis aveugle, consensus) : O-U4-6/7 To_Text du seam cli totale =
  Text_Seam.Message_Text (valide préservé, mal formé ≤ seuil → U+FFFD, > seuil → diagnostic fixe) ; O-U4-8/9 clé env
  style > seuil → "" dans enfant privé Aclida.Style.Environment_Key + paquet de test dans libs/style/tests ; O-U4-10
  rebase à 1 des entrées UTF_8_String (style/terminal/reflow).
- Compteurs de refus : U4-L 0 ; U4-R 1 (Haiku) ; U4-T Haiku 2 + Sonnet 1 ; U4-S Haiku 2 + Sonnet 0.
- Prochaine action U4-Z (codeur Haiku NEUF, Serena) :
  * U4S-201 P3 : test haute borne multi-octets + ANSI (Strip_Ansi, Visible_Width, 'First = 1) ;
  * CHANGELOG (sans marqueur breaking) ; docs : AGENTS.md (anystrings encore cité ?), docs/guide et src/AGENTS.md des
    crates terminal/style/reflow/layout, commentaires String_Type résiduels (aclida-terminal*.ads/adb) ;
  * supprimer la branche locale backup/u4t-pre-rewrite (git branch -D, après vérif qu'elle n'est pas sur un remote) ;
  * plan.md : statuts U4-L/R/T/S oracle-passed + suivi.
  Puis revue Terra neuve aveugle du diff U4-Z ; puis rebase sur main si main a bougé ; puis runner neuf (Haiku) :
  `gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u4-terminal-stack closing"` (preuve sans cache ; NB
  prove-diff local ne relance pas la preuve : la tour fait foi) puis `ci-local-fast` sur le VPS
  (`gmake remote-gate REMOTE_ARGS="heziode@paseo-agents feat/utf8-u4-terminal-stack ci-local-fast"`) ; vérifier
  chaque .rc soi-même.
- RAPPORT FINAL « PRÊT À MERGER » au parent : diffs exacts des signatures B1 (Terminal_Buffer privé ; Wrap_Options
  privé + Make_Wrap_Options + Default_Wrap_Options), B2 (Hyperlink_Result privé), B3 (Repeat_Plain, Render_To_Text),
  B4 (8 accesseurs Wrap_Options : Width, Initial_Indent, Subsequent_Indent, Tab_Width, Break_On_Hyphens,
  Preserve_Ansi, Ambiguous_Wide, Long_Word_Policy) ; adaptateurs transitoires cli (Aclida.CLI.Terminal_Seam privé,
  façade tests aclida_test_terminal + Aclida.CLI.Terminal_Text_Test_Seam) O-U4-1 ; offsets en points de code O-U4-2 ;
  O-U4-3 Write_Failure_Message → U5e ; B5 : obligation ouverte de capacité (Natural'Last) → lot transverse à créer
  (Pre de longueur en octets par opération : Style.Hyperlink/Render, Terminal.Concat/Indent, Reflow.Wrap/Fill ;
  LLR dont llr_27_style_hyperlink ; propagation appelants ; tests de seuil sans grosse allocation) ; défauts U5 :
  version String_Type 0xFF → Encoding_Error dans Render_Section ; Generate_Help garde C3 28 brut (émission
  substituée) ; pins levés (A-U1-1) ; couverture 89.60 % ≥ 87.34 %, none grown ; compteurs de refus ; écart
  d'estimation (plan migration ~3 j, frontière cli ignorée) ; anomalie outil local-gate (.rc manquants, session 1-2).

## Session 3 (2026-12-08, orchestrateur Opus 5.5, remplace 964a7780)
- main = origin/main = 752ef03f (pas de rebase). U4-Z codeur Haiku 4b1a3a92 : 83fd0b29 (test U4S-201), 5c2d9e85
  (CHANGELOG), c4519f0d (commentaires terminal), 02a4afde (plan.md). Gate local 02a4afde : 8 .rc = 0 vérifiés
  (build-dev, build-style-dev/release, build-release, test-cli 3137/0, e2e, coverage 89.61 % none grown, reqs) ;
  1er lancement : test-cli sans .rc (anomalie local-gate récurrente), relance verte.
- backup/u4t-pre-rewrite supprimée par l'orchestrateur (tip e6c7d44d ; aucune réf distante, aucun push du lot).
- Revue r1 U4-Z (Terra 1c1ec1d5, archivé) : SHIPS ; U4Z-001 P2 rattachement --@covers du test haute borne → corrigé
  par le codeur (consensus fix_hint aveugle). Refus U4-Z : 0.
- Vérification U4Z-001 (codeur, 2026-12-08) : CONFIRMED. llr_28_style_ansi.2 = suppression d'une séquence CSI (ESC [,
  paramètres 0x30–0x3F, intermédiaires, final 0x40–0x7E, du ESC au final) ; llr_29_style_width.1 = largeur visible
  ignorant les séquences ANSI. Le test asserte Strip_Ansi (SGR) et Visible_Width = 3 sur ce cas. Correctif e931fb5c
  (une ligne : `--@covers llr_28_style_ansi.2 llr_29_style_width.1`) ; style 198/0.
- Gate de clôture 8210754a (runner Haiku 0764893c, archivé ; a rendu la main pendant le gate, relancé) : aucun cache de
  preuve à renommer (worktree du slug absent sur la tour, clone partagé sans .proof-cache) → preuve fraîche.
  Tour : RC 0 partout SAUF prove 1, prove-diff-cli 1 (8 nouveaux findings : root_command.adb « Terminal » non SPARK,
  help-list_layout.adb Len/Visible_Width), flow 1, pot 1 (références source .pot), pre-review 2 (MASKING 14 Off,
  TESTS 7 sans --@covers aclida_terminal_buffer_tests.adb, FORMAT ~45 fichiers). VPS ci-local-fast 2 (probe
  help_surface_probe.adb:30 dépendance circulaire Help_Surface_Renderers → Aclida_Test_Terminal). .rc vérifiés.
  Référence U3 sur la tour : tout 0 sauf pre-review 2. Leçon : prove-diff local = comparaison de capture, n'a pas vu
  les findings cli.
- En vol : classement aveugle Terra e897773b (régression/préexistant par étape). Puis sous-lot de corrections.
- Classement Terra e897773b (archivé) : toutes les étapes rouges = régressions U4 (U3 : prove/flow/pot/ci-local-fast
  verts ; pre-review U3 rouge sur 2 Off common seulement).
- U4-Z2 (Haiku 5d15e146, archivé) : d97cee22 (tags TAG-GAP buffer tests), 5b9070cf (probe sur Aclida.Terminal),
  771cacc9 (pot), 2a88db86 (gnatformat 42 fichiers). Gate local 2a88db86 vérifié : build-dev, test-cli, build-release,
  e2e, coverage, reqs, pot = 0 ; pre-review 2 (MASKING seul ; FORMAT/TESTS/TRACE/COMMITS/TREE PASS). Anomalie .rc
  manquants encore (build-release, coverage relancés).
- O-U4-11 (questions.md ; avis Astra cf31f9ff archivé, consensus) : 7 adaptateurs en SPARK On. Suivant : U4-Z3 codeur
  Haiku neuf, preuve cli fraîche sur la tour ; puis revue Terra aveugle U4-Z2+Z3 ; puis gate de clôture complet.
- U4-Z3 (Haiku 3fcec66e, archivé) : 95579a24..c474c587 (15 commits ; 8 intermédiaires non SPARK-légaux, sommet
  prouvé). 7 adaptateurs en SPARK On, 0 Off, aucun contrat ajouté. Vérifié : tour prove, prove-diff-cli (« no new
  finding », 112 = baseline), prove-diff-style/terminal, flow, pre-review (MASKING PASS) = 0 ; local build-dev/release,
  build-style-dev/release, test-cli 3137/0, e2e, coverage 89.61 %, reqs, pot = 0 ; head c474c587.
- Revue r1 U4-Z2+Z3 (Terra 6126da91, archivé) : SHIPS ; U4Z-101 P2 compilation par commit non démontrée → vérifiée par
  le runner de clôture (build par commit dans un worktree jetable). Refus U4-Z : 0.
- Suivant : runner Haiku neuf : compilation par commit, renommage .proof-cache du slug sur la tour, closing tour,
  ci-local-fast VPS ; puis rapport « prêt à merger ».
- Gate de clôture 2 sur 7b50e194 : tour 20/20 RC 0 (pre-review relancée seule après déplacement du cache renommé hors arbre), VPS ci-local-fast 0 ; compilation par commit OK. Rapport final : report.md. Lot prêt à merger (décision au parent/humain). Aucun agent en vol.
- Rapport final 9ca9c8d9 (rédacteur Haiku ee8d64e2, archivé) : écarts b : Styled Text→Content (non décidé → Q-U4-6,
  faits Terra 81d4913c archivé) ; Default_Ellipsis (décidé plan #3) ; offsets Concat/Indent (O-U4-2) ; O-U4-5 sans
  avis aveugle (écart de processus, sans objet depuis B1). Rapport « prêt à merger » envoyé au parent, sous réserve
  Q-U4-6. Aucun agent en vol.
- B6 (Q-U4-6 = A) : 3877337c (Haiku 735ad46f) ; revue Terra 71bbd1a0 SHIPS ; gate tour 3877337c 8/8 RC 0 (preuve fraîche
  terminal+cli). Observation : prove.sh affiche « all proved » alors que cli garde 112 non prouvés en baseline (libellé =
  exécution complète, pas zéro non prouvé ; KI-039). Lot prêt à merger. Aucun agent en vol.
