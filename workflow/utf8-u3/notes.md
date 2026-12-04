# utf8-u3 — notes (passation)

## 2026-12-04 — session 1 (orchestrateur Opus 5.5, rapporte au parent)
- Exploration déléguée (2 agents lecture seule) → constats dans plan.md.
- Avis conception Codex Astra demandé (agent 83a1991c, lecture seule) : règle brute généralisée (étendue mappée par
  Algorithm R), portée des miroirs (`Get_Raw_Values`, Extended_Option, Option_Result), placement/spec du seam
  `Aclida.OS_Ingress`, `Exit_Status`.
- Décision orchestrateur (planification) : `Exit_Status` anystrings reste jusqu'à U7 ; lecteurs env style/terminal/docgen
  (Ada.Environment_Variables) hors U3.
- Pièges connus : `cd <worktree> &&` dans ctx_shell (jail lean-ctx) ; `alr build` RC sans pipe ; build dev ET release
  0 message ; style tests via run_detached (COLORFGBG) ; gates lourds sur la tour.
- Astra 83a1991c rendu (archivable) → décisions de conception dans plan.md ; question Q-U3-1 (portée miroirs) écrite,
  hypothèse de travail option A (handles seulement).
- Plan commité 3755d795. Sous-lot A lancé : codeur Haiku 9bdb1867 (profil codeur, Serena).
- A1 (humain, 2026-12-04) à Q-U3-1 : option B, tous les miroirs (cf. questions.md). Nouveau sous-lot C2 (pluriel,
  Extended_Option, Option_Result avec provenance par occurrence). Signatures exactes établies avant packet C2 ; choix
  non trivial → question. Amendement ADR §4 règle par position = application de décision existante (accepté) ; ajout
  B dans ADR §4 au sous-lot E, `meta.decision` A1.
