# tooling-grouped — lot outillage groupé (gates, CI, crates de test, preuve, Natural'Image, ratchet KI-052)
Base: 21c368d2  Worktree: /home/heziode/.paseo/worktrees/2sulhz1d/tooling-grouped  Branche: chore/tooling-grouped
Décisions : notes.md (O-TG-1..8). Questions ouvertes : questions.md.

| # | Tâche | Agent / rôle | Statut | Refus | Preuve |
|---|-------|--------------|--------|-------|--------|
| 0 | Inventaire backlog (lecture seule) | Explore aa6096f2 | oracle-passed | 0 | notes.md |
| 0b | Avis de conception aveugle | Astra f781030a | oracle-passed | – | notes.md |
| TG1 | Ratchet KI-052 : awk partagé, outil, liste mesurée (commit liste = accord humain), Makefile, pre-review, CI | codeur Haiku 110903e8 ; Terra r1 SHIPS | oracle-passed (local ; VPS à la clôture) | 0 | b9175c31, 27721bba (A-TG-5), ffd1ece8 ; Terra SHIPS ×2 |
| TG2 | Crates de test : cible Make paramétrée, test-cli = 3 suites, GPR abstrait partagé, config troncature | Haiku ef2cfe9c, bcff7e3b ; Terra r1 (F1 réfuté), r2 SHIPS | oracle-passed (local ; fix hôte 48651d5b) | 1 | e66c6dfe..fcaf47e7, test-cli/test RC 0 |
| TG3 | Étapes de gate test / check-client / 3 sondes dans closing ; preset `fast` = `ci-local-fast coverage` (A-TG-1) ; self-tests | codeur Haiku 034ebd2e ; Terra r1 SHIPS | oracle-passed (local) | 0 | 57802a7e |
| TG4 | CI plan : dernier commit d'un push (CI GitHub sinon inchangée, A-TG-1) | Haiku d4ba13e5, d3bc1437, 11ba734a ; Terra r1 SHIPS, r2 DNS, r3 SHIPS | oracle-passed (local) | 1 | c8e0b282, b4cf0b71, 305594e7, 11da0298 |
| TG5 | Natural'Image Zsh/Fish/PowerShell + tests de régression + golden __complete | Haiku 4e88c740, 71db8bac ; Sonnet 803f30bb ; Terra r1/r2 DNS, r3 SHIPS | oracle-passed (VPS 2a6c… prove/prove-diff-cli/coverage RC 0) | 2 | 1d94edd9, c09ce7f9, 17725b3b | |
| TG6 | Retrait R_Tr_Template_ST (i18n_extract), POT identique ; capture de preuve normalisée à l'écriture, aucune baseline (A-TG-3) | Haiku 6046643a (TG6a) | in-progress | 0 | |
| TG6c | check_prove_flow normalisé (613b450b) + réécriture normalisée cli.txt (A-TG-7) | Haiku b92989b0, d1ec390e ; Terra r1 DNS, r2 SHIPS | in-progress (accord humain cli.txt) | 1 | 613b450b ; cli.txt non commité sha 396b4044 |
| TG7 | Retrait probe_conversion_seam + libs/cli/probe + scénario aclida_cli.gpr + suffixes + réf. doc (A-TG-2), commit dédié, build + preuve VPS ; local_gate tolère .serena/project.yml signalé (A-TG-4) | Haiku 905cfdd1 ; Terra r1 SHIPS | oracle-passed (local) | 0 | |
| TG8 | Clôture : closing complet + ci-local-fast au VPS, report.md, prêt à merger | runners Haiku | oracle-passed | 0 | closing b05a7d19 ; final 38841d87 ; pre-review 3f968964 (8bd759c7) |
Clos sans code : U5b-6 (52ab9876), U5b-13 (O-TG-7), exemples alire/config (O-TG-7).
