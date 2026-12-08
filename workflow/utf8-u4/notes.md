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
