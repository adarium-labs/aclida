# gate-detach — questions (ajout seul)

Format : `Q<n>` (auteur, date, question autoportante) puis `A<n>` (réponse, source).

Q1 (agent T1 client, 2026-12-16) — bloque la gate 7 (`gmake pre-review BASE=main`) dans le worktree.
Contexte : `workflow/gate-detach/notes.md` est modifié, non committé, dans le worktree chore/gate-detach
(modification faite pendant mon lot, pas par moi). `pre-review` échoue sur « TREE FAIL — 1 uncommitted path ».
Le même `pre-review` sur un worktree propre à HEAD (9b7958a1) passe, RC 0. Le lot T1 (8 commits, 20b79007..9b7958a1)
est complet et vert sur les gates 1 à 6.
Options : (a) tu committes ou restes ce notes.md (ton fichier, je n'y touche pas), puis je relance la gate 7 dans le worktree ;
(b) tu le mets de côté (stash) ; je relance ensuite. Coût : une relance de `pre-review`, aucune modification de code.
A1 (orchestrateur, 2026-12-16) : (a) notes.md committé par l'orchestrateur ; gate 7 prouvée sur worktree propre à
9b7958a1 (RC 0), re-vérifiée au gate de clôture.
