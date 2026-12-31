# utf8-u7 — questions (append-only)

Format : `## Q<n> — <date> — <agent> — <tâche>` (question, autoportante, en français) puis `A<n> — <date> — humain|orchestrateur: ...` (réponse).

## Q1 — 2026-12-31 — codeur U7-2 — script CI qui vérifie une règle `String_Types.Text_IO` disparue

Contexte : `.github/workflows/ci.yml:294` lance `scripts/check-string-types-text-io.sh`. Ce script (racine du dépôt, hors périmètre U7-2) vérifie que `String_Types.Text_IO` n'apparaît que dans `Aclida.Terminal`. Le paquet `String_Types` n'existe plus dans le dépôt (ADR-0045) : le script passe donc à vide, et ses commentaires (lignes 2 à 6) citent anystrings. Le commit U7-2 ne le modifie pas.

Options :
- (a) Supprimer le script et son étape CI dans le sous-lot qui touche la CI (cohérent avec « aucun texte vivant ne cite String_Types »). Coût : une modification de `.github/workflows/ci.yml`, hors de ce sous-lot.
- (b) Le garder jusqu'à U7-3/U7-4 et réécrire seulement ses commentaires.

Recommandation : (a), dans le sous-lot qui touche la CI.

Sans réponse : le script reste, passe à vide, et ses commentaires restent en l'état.

Fait pour U7-2 : les commits `4c7aef73` et `5312724f`..`64dd2d9f` n'incluent pas ce script.

## Q2 — 2026-12-31 — codeur U7-2 — preuve de l'extracteur i18n sans harnais de test

Contexte : la suppression de la branche `String_Types.To_String_Type` dans `tools/i18n_extract/src/i18n_extract-walk.adb` (commit `4c7aef73`) doit être couverte par un test ou une fixture qui fixe le résultat `Not_Static` de l'appel. Or `tools/i18n_extract/` n'a aucun répertoire de tests : son seul contrôle est la dérive du `.pot` (`tools/i18n_extract/scripts/regen_pot.sh --check`, qui passe, RC 0). Aucune source du dépôt ne définit de paquet `String_Types`, donc l'appel ne peut pas se résoudre et tombe dans le repli `Not_Static` de toute façon.

Options :
- (a) Pour U7-2 : accepter la preuve par dérive du `.pot` (RC 0, catalogue inchangé), plus la recherche d'appels (aucune source concernée). Coût : aucun ; la branche n'a plus de test direct.
- (b) Créer un petit harnais de test de l'extracteur (fixture avec un appel `String_Types.To_String_Type ("x")` attendu `Not_Static`). Coût : une nouvelle infrastructure de test et une exécution d'`alr` dans un répertoire de test, hors périmètre.

Recommandation : (a) pour U7-2, (b) en backlog si l'extracteur gagne un harnais.

Sans réponse : (a) reste en vigueur, et le rapport U7-2 signale l'écart à la règle d'auto-revue n° 2.

A1 — 2026-12-31 — orchestrateur (O-7, accord avis Codex aveugle Terra 6.1 36aa700d) : (a) supprimer
`scripts/check-string-types-text-io.sh` et son étape `.github/workflows/ci.yml:293-294` au round de fix U7-2. Ne pas
écrire que `check-no-ada-text-io.sh` garde toute la frontière d'encodage (il ne couvre pas Stream_IO/appels natifs).
ADR-0019:297 reste historique (O-5) ; contrôle de frontière plus général = backlog.

A2 — 2026-12-31 — orchestrateur (O-8, accord avis Codex) : (a) preuve acceptée pour U7 (`regen_pot.sh --check` RC 0 +
aucun appel `String_Types`). Backlog : harnais de l'extracteur, fixture d'un appel de conversion dans un site extrait →
diagnostic Not_Static, aucune entrée extraite.

## Q3 — 2026-12-31 — codeur U7-5 — KI-001 : ICE GNAT `vss` toujours ouvert ?

KI-001 (`docs/known-issues.md` § KI-001) ne peut pas être clos « obsolète » : le backend `vss` est retiré, mais le
déclencheur décrit dans l'entrée (tableau contrôlé de `Boolean` dans `Value_Representation_Array`) subsiste :
`libs/cli/src/aclida-cli-types-constrained-enumerations.adb:39` est `array (T) of Storage.Stored_String`, et `Stored_String`
est un `Unbounded_String` (`libs/common/src/aclida-utf_8_storage.ads:65`, contrôlé). Le workaround
`-fno-tree-loop-vectorize` reste actif (`libs/cli/aclida_cli.gpr:49`). Je n'ai pas lancé de build GNAT 16 aarch64 pour
savoir si l'ICE se reproduit encore sur l'arbre UTF-8.

Décision demandée : (a) laisser KI-001 ouvert et lancer un reproducteur sur l'arbre courant (lot séparé, build) ;
(b) le clore « obsolète » si l'on admet que le motif ne déclenche plus l'ICE (à vérifier par build) ; (c) autre.
Le retrait du workaround `aclida_cli.gpr:49` est un changement de code : hors U7-5.

## Q4-Q6 — 2026-12-31 — orchestrateur — U7-4 page interop (relayées au parent)
Q4 deps vss_text/uxstrings dans le seul manifeste d'exemple ; Q5 ligne anystrings sans code ; Q6 ADR-0045 constructeur
vérifié (fait démenti : Validate n'établit pas Is_Well_Formed).

A-U7-1 — 2026-12-31 — humain (via parent) : (a) vss_text 26.2.0 + uxstrings 0.9.2 (registre Alire) AUTORISÉS dans le
seul manifeste libs/common/examples/utf8_interop, au titre d'A4 ; les 7 crates libs/* restent hors clôture. Si vss_text
ne compile pas sous GNAT 16 : repli VSS en extrait non compilé, à signaler au parent.
A-U7-2 — 2026-12-31 — humain : (a) ligne anystrings sans code (To_UTF_8 / From_UTF_8, renvoi anystring/docs/text-model.md
§ 5), exception explicite à « chaque exemple compilé ».
A-U7-3 — 2026-12-31 — humain : (a) amendement texte ADR-0045 (Is_Well_Formed établit le prédicat, Validation.Validate
donne l'offset), pas de nouvelle API.

## Q7 — 2026-12-31 — orchestrateur — U7-5 paquet ADR (@64ae3450, workflow/utf8-u7/adr-0046-amendment-draft.md, adr-0045-check.md)

A-U7-4 — 2026-12-31 — humain : TOUT APPROUVÉ. A (ADR-0046 règle 4 + Annexe A, 69 sites) : Q-A1 garder Ghost => Ignore
(40, extension A15) ; Q-A2 garder Post/Assert/Loop_*/Refined_Post/Type_Invariant => Ignore (33), lot ultérieur unité par
unité après mesure ; Q-A3 garder Pre => Ignore (4 sites) maintenant, lot « réduire » optionnel (backlog) ; Q-A4 retirer
les 2 Pre => Check de tests dans un lot ultérieur (backlog). B (note datée ADR-0019) : appliquer. C (ADR-0045 A-1..A-9) :
appliquer. Application mot pour mot par un codeur, revue.

## Q8 — 2026-12-31 — orchestrateur — U7-6 ratchet couverture (candidat /tmp/u7-cov-candidate.json, run tour 282ba2d7)

A-U7-5 — 2026-12-31 — humain (via parent) : (a) committer le candidat TEL QUEL (87,34 → 91,25 %, aucune hausse) dans un
commit dédié `chore(coverage): ratchet the coverage baseline after U7` ; baselines de preuve inchangées ; closing complet
sur la tête rebasée (check-coverage valide la nouvelle base) + ci-local-fast VPS, puis READY-TO-MERGE.

## Q9 — 2026-12-31 — orchestrateur — U7-7 pre-review MASKING (closing VPS run 6b920af4, tête f294e4d9)

A-U7-6 — 2026-12-31 — humain (via parent) : dérogation PRE_REVIEW_ALLOW=MASKING AUTORISÉE pour la tête f294e4d9 (seule
cause : tools/coverage_baseline.json, ratchet A-U7-5 a632c0b6). Relance de la seule étape
pre-review:BASE=main:PRE_REVIEW_ALLOW=MASKING sur le VPS. Note orchestrateur : la branche porte depuis f294e4d9 des
commits workflow/ seuls (notes, questions) ; la relance se fait sur la branche (règle : jamais sur un hash), donc sur
une tête dont le diff avec f294e4d9 est limité à workflow/utf8-u7/.
