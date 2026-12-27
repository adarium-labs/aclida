# tooling-grouped — lot outillage groupé (gates, CI, crates de test, preuve, Natural'Image, ratchet KI-052)
Base: 21c368d2  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-grouped  Branche: chore/tooling-grouped
Décisions : notes.md (O-TG-1..8). Questions ouvertes : questions.md.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| 0 | Inventaire backlog (lecture seule) | Explore aa6096f2 | oracle-passed | 0 | notes.md |
| 0b | Avis de conception aveugle | Astra f781030a | oracle-passed | – | notes.md |
| TG1 | Ratchet KI-052 : awk partagé, outil, liste mesurée (commit liste = accord humain), Makefile, pre-review, CI | codeur Haiku | todo | 0 | |
| TG2 | Crates de test : cible Make paramétrée, test-cli = 3 suites, GPR abstrait partagé, config troncature | codeur Haiku | todo | 0 | |
| TG3 | Étapes de gate test / check-client / 3 sondes dans closing ; self-tests ; (lignes rapides : Q1) | codeur Haiku | todo | 0 | |
| TG4 | CI plan : dernier commit d'un push ; (+ couverture rapide selon Q1) | codeur Haiku | todo | 0 | |
| TG5 | Natural'Image Zsh/Fish/PowerShell + tests de régression + golden __complete | codeur Haiku | todo | 0 | |
| TG6 | Retrait R_Tr_Template_ST (i18n_extract), POT identique | codeur Haiku | todo | 0 | |
| TG7 | Retrait probe_conversion_seam (+ libs/cli/probe et scénario si Q2 accordée) | codeur Haiku | blocked (Q2 pour la partie hors périmètre) | 0 | |
| TG8 | Clôture : closing complet + ci-local-fast au VPS, report.md, prêt à merger | runner Haiku | todo | 0 | |
Clos sans code : U5b-6 (52ab9876), U5b-13 (O-TG-7), exemples alire/config (O-TG-7), A-U5b-51 (si Q3 = clore).
