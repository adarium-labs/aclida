# tooling-grouped — lot outillage groupé (gates, CI, crates de test, preuve, Natural'Image, ratchet KI-052)
Base: 21c368d2  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-grouped  Branche: chore/tooling-grouped
Décisions : notes.md (O-TG-1..8). Questions ouvertes : questions.md.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| 0 | Inventaire backlog (lecture seule) | Explore aa6096f2 | oracle-passed | 0 | notes.md |
| 0b | Avis de conception aveugle | Astra f781030a | oracle-passed | – | notes.md |
| TG1 | Ratchet KI-052 : awk partagé, outil, liste mesurée (commit liste = accord humain), Makefile, pre-review, CI | codeur Haiku 110903e8 ; Terra r1 SHIPS | in-progress (TG1b : lecture liste par blob) | 0 | b9175c31, liste 27721bba (A-TG-5) |
| TG2 | Crates de test : cible Make paramétrée, test-cli = 3 suites, GPR abstrait partagé, config troncature | codeur Haiku ef2cfe9c | in-progress (revue) | 0 | e66c6dfe..fcaf47e7, test-cli/test RC 0 |
| TG3 | Étapes de gate test / check-client / 3 sondes dans closing ; preset `fast` = `ci-local-fast coverage` (A-TG-1) ; self-tests | codeur Haiku | todo | 0 | |
| TG4 | CI plan : dernier commit d'un push (CI GitHub sinon inchangée, A-TG-1) | codeur Haiku | todo | 0 | |
| TG5 | Natural'Image Zsh/Fish/PowerShell + tests de régression + golden __complete | codeur Haiku | todo | 0 | |
| TG6 | Retrait R_Tr_Template_ST (i18n_extract), POT identique ; capture de preuve normalisée à l'écriture, aucune baseline (A-TG-3) | codeur Haiku | todo | 0 | |
| TG7 | Retrait probe_conversion_seam + libs/cli/probe + scénario aclida_cli.gpr + suffixes + réf. doc (A-TG-2), commit dédié, build + preuve VPS ; local_gate tolère .serena/project.yml signalé (A-TG-4) | codeur Haiku | todo | 0 | |
| TG8 | Clôture : closing complet + ci-local-fast au VPS, report.md, prêt à merger | runner Haiku | todo | 0 | |
Clos sans code : U5b-6 (52ab9876), U5b-13 (O-TG-7), exemples alire/config (O-TG-7).
