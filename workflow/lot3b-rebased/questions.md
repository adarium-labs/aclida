# lot3b-rebased — questions (ajout seul)

## Q1 (2027-01-01) — Try_Add public ou interne
Lot 3b (raccourcis de commande, Aclida). Le WIP source 2191e283 ajoute `Try_Add` dans la spec publique de
`Aclida.CLI.Shortcuts.Handle_Callbacks` : appelle `Provider.Add` et convertit une exception du provider en échec.
Options : (a) interne au corps de Root_Command (aucune API publique, recommandé orchestrateur) ; (b) public dans
Callbacks, profil UTF-8, frontière B-CB-1 (Codex : décision humaine, repli interne). Sans réponse : R1/R2 avancent,
R3 part sur (a).

A1 (humain via parent, 2027-01-01) : A-3b-1 = (a) helper interne au corps de Root_Command, aucune API publique `Try_Add`.
