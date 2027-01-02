# ki-051-k3 — plan

| Étape | Codeur | Gate de sortie | Statut |
|---|---|---|---|
| 1. Inventaire lecture seule | Sonnet | rapport | oracle-passed |
| 2. Position + avis Codex aveugle | Astra | notes O-1..O-8 | oracle-passed |
| S1. Contrats : limited private, DIC, Is_Live/Is_Reclaimed/Identity, Command_Handle, Owns, Initialize, Destroy (spec) ; corps Initialize, identités ; tests identité / réinit / périmé / étranger | Sonnet | build + gmake test + pre-review ; revue Astra | oracle-passed (SHIPS r2) |
| S2. Séparation des stores (O-3), Destroy complet (inventaire champ par champ), double Destroy, Destroy legacy (O-5) | Sonnet | build + gmake test + prove-unit ciblé si unité SPARK + pre-review ; revue Astra | oracle-passed (SHIPS r2) |
| S3. Suite callbacks legacy + nouvelle racine (O-4) ; leak protocol 500 cycles, chiffres dans known-issues § KI-051 | Haiku | test + égalité 10/500 ; revue Terra 6.1 | oracle-passed (SHIPS r2) |
| S4. Exigences (hlr .10, llr .1 .3, llr_4 .1 .2 .9, meta.decision), retrait waiver leaf 1.4 (diff humain), docs (STATUS, CHANGELOG, known-issues), compteurs ratchet | Haiku | validate-reqs + trace-check ; revue Terra 6.1 | oracle-passed (SHIPS r3) |
| 4. Closing VPS (tour injoignable) + ci-local-fast VPS | runner Haiku | toutes les lignes avec RC | oracle-passed (closing 2 a90cb2aa, fast efdb675e) |
| S5. Fix closing 1 (seam, couverture, pot) | Opus | preuve à froid ciblée | oracle-passed |
| S6. Racine non taguée (A-K3-3..6) | Opus + Sonnet | preuve à froid, gate limité ; revue Astra | oracle-passed (SHIPS r2) |
| 5. Rapport READY-TO-MERGE | — | report.md | oracle-passed |
