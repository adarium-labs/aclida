# utf8-u5e — questions (ajout seul)

Format : `## Q-U5e-<n>` (auteur, date) puis `**A-U5e-<n>**` (réponse humaine via parent ou consensus O-U5e-n).

## Q-U5e-1 (orchestrateur, 2026-12-27) — tests libs/cli dépendants d'anystrings vs U7
99/106 unités de test `with String_Types` ; non assigné avant U7. Options A (lot U5f test-only après U5e, ∥ U6,
avant U7, recommandé, accord Astra 38372773), B (dans U5e), C (dans U6), D (début d'U7). Envoyée au parent. En attente.

**A-U5e-1 (humain via parent, 2026-12-27) : option A.** Nouveau lot U5f « tests sans anystrings » après U5e (parallèle
possible d'U6, obligatoire avant U7) : retirer tout import/usage d'anystrings des tests ; enveloppes restantes vers
`Aclida_UTF8_Test_Text.To_String_Type` (supprimées par KI-051 K6) ; gate 0 référence anystrings dans les tests +
suite complète verte. U5e ne l'exécute pas. Ligne U5f/U7 de migration-plan.md à mettre à jour (commit docs séparé).
