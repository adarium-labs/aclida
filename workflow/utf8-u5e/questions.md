# utf8-u5e — questions (ajout seul)

Format : `## Q-U5e-<n>` (auteur, date) puis `**A-U5e-<n>**` (réponse humaine via parent ou consensus O-U5e-n).

## Q-U5e-1 (orchestrateur, 2026-12-27) — tests libs/cli dépendants d'anystrings vs U7
99/106 unités de test `with String_Types` ; non assigné avant U7. Options A (lot U5f test-only après U5e, ∥ U6,
avant U7, recommandé, accord Astra 38372773), B (dans U5e), C (dans U6), D (début d'U7). Envoyée au parent. En attente.

**A-U5e-1 (humain via parent, 2026-12-27) : option A.** Nouveau lot U5f « tests sans anystrings » après U5e (parallèle
possible d'U6, obligatoire avant U7) : retirer tout import/usage d'anystrings des tests ; enveloppes restantes vers
`Aclida_UTF8_Test_Text.To_String_Type` (supprimées par KI-051 K6) ; gate 0 référence anystrings dans les tests +
suite complète verte. U5e ne l'exécute pas. Ligne U5f/U7 de migration-plan.md à mettre à jour (commit docs séparé).

## Q-U5e-2 (orchestrateur, 2026-12-27) — forme de Environment.Env_Reading
A (recommandée, accord Astra 7f9c033e) discriminant sans défaut `(Length : Natural)`, Value UTF_8_String (1 .. Length) ;
B type privé + lecteurs (nouveaux sous-programmes publics). Envoyée au parent. En attente ; E1 continue hors Env_Reading.

## Q-U5e-3 (orchestrateur, 2026-12-27) — KI-052 Env_Diagnostics (On impossible)
A (Astra) SPARK_Mode Off explicite + contrat de confiance ; B (orchestrateur) rien en U5e, Track 3. Divergence.
Envoyée au parent. Sans réponse : B.

**A-U5e-2 (humain via parent, 2026-12-27) : A.** `type Env_Reading (Length : Natural)`, `Value : UTF_8_String (1 .. Length)`,
discriminant SANS défaut, Length = 0 pour Unset/Empty/Oversized ; aucun nouveau type/sous-programme public ; listé au
rapport comme changement d'API publique décidé.

**A-U5e-3 (humain via parent, 2026-12-27) : B.** Rien posé sur Env_Diagnostics dans U5e ; reste dans la liste KI-052,
Track 3 avec la famille Diagnostics/I18n (backlog Track 3 du rapport). O-U5e-2/O-U5e-3 : pris acte.

## Q-U5e-4 (codeur E1 845f32d4 → orchestrateur, 2026-12-27) — `out` texte de Value_Providers.Handle.Callbacks
Try_Name/Try_Lookup : `out UTF_8_String` inutilisable (figé). A (recommandée) : type privé Callback_Text + Value dans
le paquet (précédent exact A-U5d-1) ; A' réutiliser celui de Shortcuts (couplage) ; B record discriminé. + accord
permanent demandé pour les autres frontières de callbacks d'E2. Envoyée au parent. E1 non commité en attente.

**A-U5e-4 (humain via parent, 2026-12-27) : A.** Value_Providers.Handle.Callbacks : propre type privé Callback_Text +
`Value (Item : Callback_Text) return UTF_8_String` (patron A-U5d-1) ; Try_Name/Try_Lookup sortent en Callback_Text.

**A-U5e-5 (humain via parent, 2026-12-27) : OUI, accord permanent U5e.** Même patron (Callback_Text privé + Value dans
CHAQUE paquet, sans réutilisation inter-paquets) pour hook_handle-callbacks, legacy_pre/legacy_post callbacks,
predicate_handle-callbacks, middleware_chain-callbacks ; chaque cas listé au rapport (API publique). Ne couvre QUE ce
patron sur des sorties `out` texte de frontières de callbacks ; toute autre forme reste une question.

## Q-U5e-6 (orchestrateur, 2026-12-27) — E1 : (1) addendum A-U5b-6.2 (valeurs de fournisseur mal formées :
callback-error au lieu de réparation U+FFFD ; test retiré ; chemin de liaison mort supprimé) ; (2) retrait de
l'instance publique Environment.String_Type_Vectors (temporaire, A-U5b-27). Recommandé : A et A. Envoyée au parent.

**A-U5e-6.1 (humain via parent, 2026-12-27) : A.** Valeurs de fournisseur mal formées → callback-error ; addendum à
A-U5b-6.2 (workflow/utf8-u5b/questions.md) : la réparation U+FFFD des valeurs de fournisseur est retirée (elle reste
pour argv, environnement, messages d'exception) ; test de réparation retiré ; chemin inatteignable
root_command.adb:6863-6891 supprimé ; contrôle de longueur en octets + diagnostic conservés.

**A-U5e-6.2 (humain via parent, 2026-12-27) : A.** Suppression de l'instance publique
Aclida.CLI.Environment.String_Type_Vectors (rapport : retrait d'API publique). Consensus O-U5e-4 (délimiteur) : pris
acte. E1 peut être commité puis revue + VPS.
