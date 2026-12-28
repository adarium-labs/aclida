# tooling-grouped — questions (ajout seul)

## Q-TG-1 — 2026-12-27 — orchestrateur TG — « coverage dans les lignes rapides »
Projet Aclida, lot outillage groupé (étapes de gate, CI, crates de test). Vous avez décidé « coverage dans les lignes
rapides ». Aujourd'hui la table des étapes (tools/gate_steps.txt) n'a qu'un preset, `closing` (ligne complète de
clôture) ; la seule ligne rapide est l'étape `ci-local-fast` (le plan rapide de la CI GitHub rejoué par `act` au VPS),
qui ne mesure pas la couverture. Moi et l'avis Codex divergeons sur l'interprétation :
- A (recommandé, moi) : nouveau preset `fast` dans gate_steps.txt (build-dev, test-cli, check-client, sondes,
  coverage, reqs) pour les sous-lots intermédiaires ; ci-local-fast et la CI GitHub inchangées. Coût faible,
  réversible, aucun minute GitHub en plus.
- B (Codex) : A + ajouter une sélection « couverture seule » au plan rapide de la CI (donc aussi sur chaque push
  GitHub et dans ci-local-fast). Couverture vue à chaque push ; coût CI plus élevé (repo public : minutes gratuites),
  ci-local-fast plus long.
- C : preset `fast` = `ci-local-fast coverage` (deux étapes, CI inchangée).
Sans réponse : je fais A dans TG3 (réversible) et j'attends la réponse pour la partie CI (TG4).

## Q-TG-2 — 2026-12-27 — orchestrateur TG — retrait de la sonde de conversion morte, fichiers hors périmètre
Projet Aclida, lot outillage groupé. Décision humaine : retirer la crate de test morte
libs/cli/tests/probe_conversion_seam (aucune étape ni CI ne la lance). Elle a une moitié vivante hors de mon
périmètre : libs/cli/probe/ (3 unités Ada : aclida-cli-conversion_probe.ads/.adb, aclida-cli-conversion_boundary-probe.adb),
le scénario ACLIDA_CONVERSION_PROBE et son mapping de corps dans libs/cli/aclida_cli.gpr:8-49, des suffixes dans
libs/cli/tests/aclida_cli_tests.gpr:16-41, une référence docs/proof/boundaries.md:210. Ces fichiers ne sont pas sous
libs/*/src (U5e ne les touche pas), mais libs/cli/aclida_cli.gpr est le projet de la bibliothèque, pas une crate de test.
Moi et Codex recommandons de tout retirer ensemble.
- A (recommandé) : je retire la crate ET libs/cli/probe + le scénario + suffixes + référence doc, dans un commit
  dédié de ce lot (build complet + preuve au VPS). Réversible par revert.
- B : je ne retire que libs/cli/tests/probe_conversion_seam ; le reste reste mort (backlog).
Sans réponse : TG7 attend ; le reste du lot avance.

## Q-TG-3 — 2026-12-27 — orchestrateur TG — dérive de format de la capture de preuve (A-U5b-51)
Projet Aclida, lot outillage groupé. Backlog U5b : « dérive de format de la capture de preuve » — la baseline
tools/proof_baseline/cli.txt garde d'anciennes décorations (54 lignes `[provers…]`/`gave up`, 2 `e.g. when`) que la
capture actuelle n'écrit plus. Fait vérifié par Codex : prove-diff passe capture ET baseline dans le même normaliseur
(tools/prove_findings.sh:72-84, prove_diff.sh:246-260, testé tools/test_prove_tools.sh:280-311) : la comparaison est
juste. Divergence : moi, normaliser aussi la capture à l'écriture (pour que baseline-update écrive le format comparé) ;
Codex : rien à corriger, clore.
- A (recommandé, après vérification) : clore sans code ; la réécriture textuelle de la baseline reste une décision
  humaine future (commit baseline dédié).
- B : normaliser la capture à l'écriture (petit changement tools/, aucune baseline touchée).
- C : B + réécrire la baseline au format normalisé (diff exact soumis avant commit).
Sans réponse : A (rien n'est fait, réversible).

## Q-TG-4 — 2026-12-27 — orchestrateur TG — local-gate refuse un arbre où Serena a modifié .serena/project.yml
Projet Aclida, lot outillage groupé. `gmake local-gate` exige un arbre suivi propre (tested HEAD = checkout HEAD) ;
Serena réécrit .serena/project.yml (fichier suivi) pendant les sessions, ce qui fait refuser le gate. Divergence :
- A (Codex, recommandé) : ne rien changer à local-gate (contrôle intégral) ; lancer les gates locaux dans un worktree
  propre sans session Serena. Coût nul.
- B (moi) : local-gate tolère ce seul fichier, signalé dans la sortie. Petit changement, réversible.
- C : versionner un modèle .serena/project.yml.template et ignorer la copie active (réglages partagés à valider).
Sans réponse : A (rien n'est fait).

A-TG-1 — 2026-12-27 — humain (via parent 2ccd117a) : C — preset `fast` = `ci-local-fast coverage` (deux étapes),
CI GitHub inchangée.
A-TG-2 — 2026-12-27 — humain : A — retirer la crate probe_conversion_seam ET libs/cli/probe/, le scénario
ACLIDA_CONVERSION_PROBE de libs/cli/aclida_cli.gpr (accord explicite pour toucher ce fichier), les suffixes de
aclida_cli_tests.gpr et la réf. docs/proof/boundaries.md:210 ; commit dédié ; build complet + preuve au VPS.
A-TG-3 — 2026-12-27 — humain : B — normaliser la capture à l'écriture (tools/ seulement), AUCUNE baseline touchée.
A-TG-4 — 2026-12-27 — humain : B — local-gate tolère le seul fichier .serena/project.yml modifié, signalé dans la
sortie, avec test du script.
Note humaine 2026-12-27 : TG5 peut modifier libs/cli/tests/src/aclida_completion_tests.adb et
aclida_completion_runtime_tests.adb (U5e prévenu de ne pas les toucher). Liste ratchet KI-052 : diff exact au parent
AVANT commit.

A-TG-5 — 2026-12-27 — humain (via parent 2ccd117a) : A — liste de référence tools/spark_mode_baseline.txt telle que
proposée (85 lignes, 79 chemins, sha256 909615a3ce895b60ed80bbaf4f62b9774517ab29d070442bba7233a63437512a), commit dédié
« chore(tools): record the SPARK_Mode ratchet reference list » sans modification ; l'outil lit la liste depuis le blob git.

## Q-TG-6 — 2026-12-27 — orchestrateur TG — sélection `none` du plan CI qui ne vide pas la liste des jobs
Sur main, tools/ci/ci_plan.sh garde FAST_JOBS (push sur branche avec PR ouverte) ou FULL_JOBS (schedule déjà vert)
quand MODE=none (confirmé par Terra r1 TG4). A laisser ; B mini-lot dédié plus tard, table avant/après.

A-TG-6 — 2026-12-27 — humain (via parent 2ccd117a) : B — backlog, mini-lot dédié APRÈS ce lot, avec table
événement → jobs avant/après ; rien dans TG.

## Q-TG-7 — 2026-12-27 — orchestrateur TG — fait démenti sur A-TG-3 (capture déjà normalisée à l'écriture)
TG6b : la baseline est déjà écrite normalisée (prove_diff.sh --update-baseline → prove_findings_normalise) ; seul
l'ancien contenu de tools/proof_baseline/cli.txt est décoré. Option : réécrire cette baseline au format normalisé.

A-TG-7 — 2026-12-27 — humain (via parent 2ccd117a) : RÉÉCRIRE tools/proof_baseline/cli.txt au format normalisé,
maintenant, commit baseline dédié, SANS changer aucun finding. Produire la version normalisée (même normaliseur que
prove-diff), prouver l'équivalence (prove_findings_normalise(ancienne) == nouvelle, ensembles identiques, compte 66
inchangé), puis envoyer AVANT le commit : diff exact (ou stat + sha256 avant/après) et la preuve. Pas de commit sans
relais d'accord du parent.

A-TG-8 — 2026-12-27 — humain (via parent 2ccd117a) : A — commit dédié « chore(tools): normalise the cli proof
baseline » contenant SEULEMENT tools/proof_baseline/cli.txt, blob sha256
396b4044d75a44137b0ede1954ff3afa2a16b4a490f707f4169c778734286489 (diff = /tmp/tg-cli-baseline.diff, 66 = 66).

## Q-TG-9 — 2026-12-28 — orchestrateur TG — dérogation pre-review MASKING pour la baseline approuvée
pre-review échoue (MASKING) sur tools/proof_baseline/cli.txt modifié par b34c69d9 (approuvé A-TG-8). A (recommandé)
`pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING` au re-run, justifié par A-TG-8 (précédent U5b a7d7e16b) ; B retirer
b34c69d9 du lot. Exemption = humain seulement (hors délégation de nuit). Envoyée au parent.

## Q-TG-12 — 2026-12-28 — orchestrateur TG — ordre et fixture des autotests de pre-review (divergence a posteriori)
O-TG-11 (c67b13fe) a été décidé sans avis Codex préalable ; avis Terra 7f0e3a86 a posteriori : converge sur l'essentiel,
diverge sur (a) l'ordre (après pre_review.sh) et (b) la fixture (chemin absolu au lieu de stubs). Question au réveil.

A-TG-9 — 2026-12-28 — humain (via parent 2ccd117a) : A — `pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING` sur la
branche poussée, waiver justifié par A-TG-8 (baseline cli normalisée b34c69d9).
A-TG-12 — 2026-12-28 — humain : A pour (a) ordre (autotests avant pre_review.sh) et (b) fixture (stubs) : c67b13fe reste.
Merge + push : approuvés par l'humain, faits par le parent après pre-review RC 0 (pas par l'orchestrateur TG).
