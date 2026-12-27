# tooling-grouped — lot outillage groupé (gates, CI, crates de test, preuve, Natural'Image, ratchet KI-052)
Base: 21c368d2  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-grouped  Branche: chore/tooling-grouped
Décisions : notes.md (O-TG-1..8). Questions ouvertes : questions.md.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| 0 | Inventaire backlog (lecture seule) | Explore aa6096f2 | oracle-passed | 0 | notes.md |
| 0b | Avis de conception aveugle | Astra f781030a | oracle-passed | – | notes.md |
| TG1 | Ratchet KI-052 : awk partagé, outil, liste mesurée (commit liste = accord humain), Makefile, pre-review, CI | codeur Haiku 110903e8 ; Terra r1 SHIPS | oracle-passed (local ; VPS à la clôture) | 0 | b9175c31, 27721bba (A-TG-5), ffd1ece8 ; Terra SHIPS ×2 |
| TG2 | Crates de test : cible Make paramétrée, test-cli = 3 suites, GPR abstrait partagé, config troncature | codeur Haiku ef2cfe9c ; Terra r1 (F1 réfuté, accepté) | oracle-passed (local) | 0 | e66c6dfe..fcaf47e7, test-cli/test RC 0 |
| TG3 | Étapes de gate test / check-client / 3 sondes dans closing ; preset `fast` = `ci-local-fast coverage` (A-TG-1) ; self-tests | codeur Haiku 034ebd2e ; Terra r1 SHIPS | oracle-passed (local) | 0 | 57802a7e |
| TG4 | CI plan : dernier commit d'un push (CI GitHub sinon inchangée, A-TG-1) | codeur Haiku | todo | 0 | |
| TG5 | Natural'Image Zsh/Fish/PowerShell + tests de régression + golden __complete | codeur Haiku 4e88c740 ; Terra r1 63c2f738 DO NOT SHIP | in-progress (fix r1 : F1 4 backends, F2 LLR) | 1 | |
| TG6 | Retrait R_Tr_Template_ST (i18n_extract), POT identique ; capture de preuve normalisée à l'écriture, aucune baseline (A-TG-3) | codeur Haiku | todo | 0 | |
| TG7 | Retrait probe_conversion_seam + libs/cli/probe + scénario aclida_cli.gpr + suffixes + réf. doc (A-TG-2), commit dédié, build + preuve VPS ; local_gate tolère .serena/project.yml signalé (A-TG-4) | codeur Haiku | todo | 0 | |
| TG8 | Clôture : closing complet + ci-local-fast au VPS, report.md, prêt à merger | runner Haiku | todo | 0 | |
Clos sans code : U5b-6 (52ab9876), U5b-13 (O-TG-7), exemples alire/config (O-TG-7).
