# U3w — questions (ajout seul)

Format : `Q-U3w-n` (question), `A-U3w-n` (réponse humaine relayée par le parent), `O-U3w-n` (décision orchestrateur).

## O-U3w-1 — pas de reprouve locale de common/style (2026-12-12)
Constat (runner 3f167017, vérifié par l'orchestrateur) : sur `dev`, `alr exec -- gnat --version` = GNAT 15.2.0
(toolchain par défaut gnat_native_15.2.1 ; 16.1.0 installé mais non sélectionné) et `gnatprove` résolu dans le PATH =
`~/.alire/bin/gnatprove` FSF 15.0, qui masque la dépendance de crate `gnatprove=16.1.0`. Même résultat dans le worktree
utf8-u5a. `.proof-cache/FSF_16.1.0…` date du 2026-12-07 : les preuves locales 16.1.0 ont fonctionné jusque-là.
`alr toolchain --select` interdit sur hôte partagé. Décision : aucune preuve locale ; preuves (prove, prove-diff-<crate>)
sur le VPS par `gmake remote-gate`, après le premier sous-lot SPARK. Signalé au parent (environnement à réparer par
l'humain si la preuve locale doit revenir). Pas de revue aveugle : constat d'environnement, aucune option de conception.

## O-U3w-1 (correction, 2026-12-12, parent) — constat FAUX
Le constat ci-dessus est faux. Dans l'environnement Alire du crate
(`cd libs/common && alr exec -- bash -c 'command -v gnat gnatprove; gnat --version; gnatprove --version'`), on obtient
gnat_native_16.1.0 et gnatprove_16.1.0 (GNAT 16.1.0, FSF 16.1.0) : chaque crate résout GNAT 16 par sparklib ^16.1.0,
même si la sélection globale reste en 15.2.1. `~/.alire/bin/gnatprove` (FSF 15.0) n'est visible qu'HORS de `alr exec`,
et tools/prove.sh passe par `alr exec` (prove.sh:51). La preuve locale est donc saine. Nouvelle décision : preuve locale
autorisée (`tools/prove.sh` ou `gmake prove-unit`, sous flock, -j2) ; le gate complet reste sur le VPS. Règle runners :
toute vérification de version se fait DANS `alr exec -- bash -c '…'` depuis le dossier du crate.

## Faits mesurés — sonde Windows de la tour (2026-12-12 21:52-21:58, GNAT 16.1.0, agent 0695a908)
Résultats : workflow/utf8-u3w/win-probe/results.txt ; sources : win-probe/src/. Lancement CreateProcessW, ligne brute.
ADA = Ada.Command_Line (GNAT 16) ; CRT = argv mingw-w64 `-municode` ; SHELL = CommandLineToArgvW.
- `probe "a b""c d"` → ADA `a bc d` (1 arg) ; CRT = SHELL `a b"c`, `d`.
- `probe a"b"" c d` → ADA `ab c d` (1) ; CRT = SHELL `ab"`, `c`, `d`.
- `probe """"` → ADA `` ; CRT = SHELL `"`.
- `""` seul, `"" x`, antislashs devant `"`, guillemet non fermé, espaces/tab en tête et fin, `é` : identiques partout.
- `probe *.txt` et `probe "*.txt"` (dossier avec 1.txt, 2.txt) → ADA ET CRT mingw : `1.txt`, `2.txt` ; SHELL : `*.txt`.
  `'*.txt'` → ADA `*.txt` (GNAT retire la paire d'apostrophes extérieures, sans expansion), CRT = SHELL `'*.txt'`
  [CORRIGÉ 2026-12-13, Q-U3w-8 ; l'énoncé initial « `'*.txt'` partout » était faux pour ADA]. Sans correspondance : motif tel quel.
- Surrogate isolée `a\uD800b`, `\uDC00` → ADA `a` EF BF BD `b`, EF BF BD ; CRT = SHELL gardent D800 / DC00.
- Command_Name (ADA) vide sur les 20 vecteurs (SearchPath non vérifié dans rtinit.c, programme hors du dossier
  courant) ; hors de la seam (qui n'expose pas le nom du programme).
- Fichier créé par Ada.Text_IO.Create avec les octets UTF-8 de `é.txt` → `é.txt` (U+00E9) sur NTFS, sans
  GNAT_CODE_PAGE. CP_ACP non mesuré.

## Décisions orchestrateur (après revue aveugle Astra high df99f0d4)
- O-U3w-2 (texte ; consensus sur l'option nouvelle du relecteur) : parcours SPARK privé des unités UTF-16, partagé
  argv et env ; le snapshot garde sa provenance (constructeurs Windows depuis l'UTF-16 ; Of_Octets/Algorithm R pour
  POSIX) ; lemme d'induction : texte direct = parcours WTF-8 avec triplet surrogate → 1 scalaire (même compte, mêmes
  décalages). Aucun effet public.
- O-U3w-3 (arguments ; consensus) : copie de GetCommandLineW à l'élaboration, deux passes mesure/remplissage dans des
  tableaux de taille exacte, pas d'Unbounded_String. Aucun effet public.
- O-U3w-4 (harnais ; consensus) : enfant `Aclida.Ingress_Probe` dans un projet de test lié à aclida_common (son corps
  `with` la seam privée) ; lanceur CreateProcessW de CI-W inchangé ; attendus argv et env fournis par le lanceur.
- O-U3w-5 (noms d'env ; consensus) : nom vide, non WTF-8, contenant NUL ou `=` → Absent sans appel OS ; lecture unique
  dans un tampon dimensionné au maximum Win32 documenté (32 767 unités + terminateur) ; présent-vide distinct de
  ERROR_ENVVAR_NOT_FOUND. POSIX inchangé (écart documenté : NUL tronque sous POSIX).

## Q-U3w-1 — Grammaire du découpeur d'arguments Windows (guillemets doubles répétés)
Projet Aclida (framework CLI Ada/SPARK), lot U3w : sous Windows, Aclida lit lui-même la ligne de commande en UTF-16
(GetCommandLineW) et la découpe en arguments par une fonction SPARK prouvée, pour rendre les arguments sans perte
(WTF-8). Il faut fixer les règles de découpage.
Problème : l'ADR-0045 §4.1 exige à la fois « les règles du run-time C Microsoft » et l'égalité avec ce que rend
`Ada.Command_Line`. Mesuré sous Windows, les deux diffèrent sur `""` dans une zone entre guillemets :
`prog "a b""c d"` → GNAT/Ada.Command_Line : 1 argument `a bc d` ; CRT Microsoft et CommandLineToArgvW : 2 arguments
`a b"c` et `d`. `prog """"` → GNAT : `` ; CRT : `"`. Tous les autres cas mesurés (antislashs, vides, guillemet non
fermé, espaces) sont identiques.
Déjà décidé, non rouvert : lecture UTF-16 par Aclida, WTF-8 dans le getter brut, aucun accesseur propre à Windows.
- A (recommandée) : grammaire GNAT 16 (`""` dans une zone ferme puis rouvre la zone et ne produit rien). Identique à
  Ada.Command_Line, donc aux applications Aclida actuelles sous Windows ; oracle différentiel exact sur toute ligne bien
  formée (hors jokers, Q-U3w-2). Coût : amender « Microsoft C run-time rules » dans ADR-0045 §4.1 et la LLR backlog
  llr_8_parse_backlog l.14-20. Réversible (fonction pure).
- B : règles CRT Microsoft (`""` dans une zone → `"` littéral), comme C/C++, Rust std, Python. L'oracle différentiel
  exclut ces vecteurs (écarts nommés) ; changement visible pour qui passe `""` entre guillemets ; amender « égal à
  Ada.Command_Line » dans l'ADR.
Avis : Astra high (aveugle) → A ; orchestrateur avant mesure → B, après mesure → A : consensus sur A.
Références : clap passe par Rust std (règles CRT) ; les autres frameworks reçoivent l'argv de leur run-time.
Sans réponse : W0-W1 (exigences, WTF_8, encodeur/décodeur) avancent ; le découpeur (W2) attend.

## Q-U3w-2 — Jokers (`*`, `?`) dans les arguments Windows
Même lot. Mesuré : GNAT (Ada.Command_Line) ET le CRT mingw développent `*.txt` en noms du dossier courant, y compris
entre guillemets doubles (`"*.txt"` → `1.txt`, `2.txt`) ; seules des apostrophes évitent l'expansion, et elles restent
dans l'argument (`'*.txt'` → `'*.txt'`). CommandLineToArgvW, Rust std, Python : aucune expansion. Une application
Aclida reçoit donc aujourd'hui des noms développés sous Windows et ne peut pas recevoir un `*` littéral nu.
- A (recommandée) : aucune expansion ; `*`, `?`, apostrophes littéraux. Découpeur pur et prouvable, indépendant du
  dossier courant, comme sous Unix où le shell développe. Changement sous Windows (`*.txt` reste `*.txt`). Coût :
  amender ADR-0045 §4.1 (« y compris l'expansion des jokers ») et la LLR backlog ; tests 0/1/n correspondances,
  nu/guillemets/apostrophes, écarts nommés dans le différentiel. Réversible.
- B : reproduire l'expansion GNAT (FindFirstFileW/FindNextFileW/FindClose en binding Off ; préfixe, ordre natif, règle
  des apostrophes), figée à l'élaboration. Comportement actuel conservé ; partie non pure dépendant du système de
  fichiers ; ~1 j de plus ; tests dépendants du dossier courant.
Avis : Astra → A ; orchestrateur → A : consensus. Sans réponse : W2 attend ; le reste avance.

## Q-U3w-3 — Bindings d'itération de l'environnement (GetEnvironmentStringsW / FreeEnvironmentStringsW)
Même lot. Le plan, l'ADR-0045 §4.1 (l.338-340) et l'exigence approuvée backlog llr_17_env_backlog l.13 prévoient ces deux
bindings pour parcourir tout l'environnement. Aucun code d'Aclida ne parcourt l'environnement (vérifié dans libs/*/src) ;
seule la lecture par nom existe (GetEnvironmentVariableW).
- A (recommandée) : les reporter jusqu'au premier consommateur ; amender plan, ADR §4.1 et LLR backlog. Réversible.
- B : les ajouter sans appelant ; corps Off non exercé (ni parcours ni libération testés).
Avis : Astra → A ; orchestrateur → A : consensus. Sans réponse : hypothèse A, W3 avance sans eux.

## Q-U3w-4 — Lectures d'environnement qui contournent la seam d'ingress
Même lot. La seam privée Aclida.OS_Ingress doit porter toutes les lectures d'environnement d'Aclida (header de sa spec).
Trois endroits lisent encore par Ada.Environment_Variables (sous Windows : getenv étroit du CRT, page ANSI) :
libs/style/src/aclida-style.adb:109-115 et libs/aclida_terminal/src/aclida-terminal.adb:116-117 (NO_COLOR) ;
libs/docgen/src/aclida_docgen_main.adb:68-69 (SOURCE_DATE_EPOCH ; docgen est un exécutable hors de la hiérarchie
Aclida, il ne peut pas `with` la seam privée). Valeurs ASCII en pratique ; défaut préexistant, pas une régression.
- A : style et terminal dans U3w (snapshot unique, supprime la course Exists/Value) ; docgen en suivi distinct.
  +0,5 j ; deux crates de plus (tests, traces).
- B (recommandée par l'orchestrateur) : les trois en suivi distinct (petit lot après U3w) ; U3w reste centré sur le
  corps Windows (déjà L, 5 j).
- C : les trois dans U3w, avec une façade publique pour docgen (nouvelle API publique).
Avis : Astra → A ; orchestrateur → B : DIVERGENCE (portée et calendrier seulement). Sans réponse : hypothèse B, noté au
backlog.

## Q-U3w-5 — API publique Aclida.UTF_8.WTF_8 : contrats exacts
Même lot. L'ADR-0045 §4.1 a décidé le paquet public `Aclida.UTF_8.WTF_8` (libs/common, Pure, SPARK, toutes
plateformes) avec `Is_WTF_8` et `To_UTF_16 (Raw) return Wide_String with Pre => Is_WTF_8 (Raw)`. À fixer :
- `Is_WTF_8 (S)` (fonction expression) : vrai pour le vide et pour toute suite de séquences UTF-8 minimales ou de
  triplets surrogate `ED A0 80`..`ED BF BF` ; FAUX si un triplet de surrogate haute est immédiatement suivi d'un
  triplet de surrogate basse (la paire a sa forme canonique sur 4 octets ; spécification WTF-8) ;
- `To_UTF_16` : `Post => To_UTF_16'Result'First = 1 and then To_UTF_16'Result'Length <= Raw'Length` ; aucun
  terminateur ajouté ; NUL de données préservé ;
- l'encodeur inverse (UTF-16 → WTF-8) et les lemmes d'aller-retour restent PRIVÉS.
- A (recommandée) : tel quel. B : publier aussi `From_UTF_16` (pour remonter un nom lu par un appel *W d'une
  application) : API publique en plus, non prévue par l'ADR.
Avis : Astra → A ; orchestrateur → A : consensus. Sans réponse : W1 démarre sur A (B ajouterait seulement une
fonction publique).

## Q-U3w-6 — Autorisation d'éditer la CI (sans push)
Même lot, sous-lot W5. À modifier : .github/workflows/windows.yml (build natif libs/common et libs/cli, tests
d'ingress, octets WTF-8 exacts, test différentiel, enfant Aclida.Ingress_Probe, retrait des marques « en attente —
U3w ») ; tools/ci/windows_ingress_harness (attente bornée de l'enfant, O-CIW-8) ; affichage CACHE_HIT « not run » sur
cache manquant ; .github/workflows/ci.yml (commentaire périmé l.34-36 « termicap unpublished » ; suppression des 36
lignes `alr-version:` ignorées — setup-alire@v4 n'a pas cet input, l'input `version` déjà présent fixe alr 2.1.1).
ci_plan.sh, run-local.sh, Makefile : aucune modification prévue.
- A (recommandée) : autoriser l'édition locale et les commits ; chaque push vers origin = question séparée.
- B : différer W5.
Sans réponse : W5 n'est pas commencé.

## Réponses humaines (2026-12-12, relayées par le parent)
- A-U3w-1 = A : grammaire GNAT 16 ; amender ADR-0045 §4.1 et la LLR backlog (meta.decision). Consensus.
- A-U3w-2 = A : aucune expansion ; `*`, `?`, apostrophes littéraux ; amendement ADR + LLR ; l'écart est exclu du test
  différentiel. Consensus.
- A-U3w-3 = B (divergence avec orchestrateur et Astra) : écrire MAINTENANT GetEnvironmentStringsW /
  FreeEnvironmentStringsW (exigence approuvée), testés : au moins une routine INTERNE d'itération de l'environnement,
  testée sous Windows en CI ; entrées Off dans docs/proof/boundaries.md. Nouvelle API publique éventuelle → question
  d'abord.
- A-U3w-4 = A (avis Astra ; divergence avec orchestrateur) : style et terminal lisent NO_COLOR par la seam dans U3w ;
  docgen suivi à part (à noter dans report.md).
- A-U3w-5 = B : `From_UTF_16` public aussi dans Aclida.UTF_8.WTF_8 ; aller-retour prouvé dans les contrats publics
  (Post de From_UTF_16 : Is_WTF_8 (Result) et To_UTF_16 (From_UTF_16 (X)) = X). Reste accepté : Is_WTF_8 faux pour une
  paire encodée séparément ; To_UTF_16 Result'First = 1 et Length <= Raw'Length. Signatures exactes dans plan.md ;
  hors de ce cadre → question.
- A-U3w-6 = A : édition locale + commits autorisés (windows.yml, harnais, ci.yml l.34-36 et alr-version ×36), avec
  actionlint et `act -l` ; chaque push vers origin = question séparée.

## Q-U3w-7 — Précondition de représentabilité sur From_UTF_16 (non bloquante)
Lot U3w (corps Windows de l'ingress Aclida). A-U3w-5 a fixé `From_UTF_16 (Units : Wide_String) return String` public,
Post `Is_WTF_8 (Result)` et `To_UTF_16 (From_UTF_16 (X)) = X`. Un `Wide_String` arbitraire peut avoir jusqu'à
Integer'Last unités ; son WTF-8 prend jusqu'à 3 octets par unité, et dépasserait alors la longueur maximale d'un
`String` : sans précondition, la fonction ne peut pas être exempte d'erreur d'exécution (AoRTE). Proposition (seule
clause hors du texte de A-U3w-5) : `Pre => Units'Length <= Natural'Last / 3`, plus `Post` `Result'First = 1` et
`Result'Length <= 3 * Units'Length`. Sans effet réel (ligne de commande Windows ≤ 32 767 unités ; variable d'env
≤ 32 767). Alternative : aucune ; une borne plus large n'est pas représentable. Revue aveugle : Astra high (df99f0d4)
a demandé d'elle-même d'« établir la représentabilité du résultat » de l'encodeur : consensus.
Sans réponse : W1 code avec cette précondition (réversible : clause seule).
- A-U3w-7 (2026-12-12, consensus) : oui. From_UTF_16 reçoit `Pre => Units'Length <= Natural'Last / 3`.

## Q-U3w-W1-1 — Post public de To_UTF_16 : sans caractérisation, le round trip est indémontrable (bloquant pour W1)

Lot U3w, sous-lot W1 (`Aclida.UTF_8.WTF_8`). Constat de preuve : le Post public de `From_UTF_16`
`To_UTF_16 (From_UTF_16'Result) = Units` (plan.md, A-U3w-5), et le lemme privé
`From_UTF_16 (To_UTF_16 (Raw)) = Raw` (statement 19), portent sur le CONTENU de `To_UTF_16`. Or le Post public
décidé de `To_UTF_16` ne dit que `Result'First = 1` et `Result'Length <= Raw'Length`. Aucune déclaration visible
de l'interface ne dit quelles unités `To_UTF_16 (Raw)` rend : le prouveur ne peut donc pas établir l'égalité,
quelle que soit la preuve interne du corps (un corps n'est pas utilisé par les appelants).

Exemple : `From_UTF_16 ((1 => D800))` = `ED A0 80`, et `To_UTF_16 (ED A0 80)` doit valoir `(1 => D800)`. Le
Post actuel accepte n'importe quel tableau de longueur 1 pour ce second appel.

Décisions prises (ne pas rediscuter) : contrats de plan.md ; pas de Post public décrivant le modèle interne
(ADR-0045 : aucun autre déclaré public sans question).

Options :
- A (recommandée) : une fonction publique ghost `Code_Units (Raw : String) return Wide_String` (aspect Ghost,
  Post : `Code_Units'Result'First = 1` et `Code_Units'Result'Length <= Raw'Length`), définie dans le corps du
  paquet public par le modèle privé (enfant privé fantôme). `To_UTF_16` reçoit le Post `To_UTF_16'Result =
  Code_Units (Raw)`, `From_UTF_16` garde son Post actuel. Coût : une déclaration publique, sans effet à
  l'exécution (ghost), retirable si l'API la refuse ; le round trip devient prouvable.
- B : garder les Post de plan.md sans caractérisation. Les statements 18 (partie aller-retour) et 19 ne sont
  alors pas prouvables : W1 ne peut pas passer le gate.
- C : un Post public exprimé avec des fonctions déjà publiques (Is_WTF_8, Aclida.UTF_8, Sequence_Width_At) : à
  ma connaissance impossible pour un résultat en UTF-16, à confirmer si tu vois une formulation.

Effet sans réponse : W1 reste ouvert (commits de reprise, aucun gate vert) ; les autres parties (parcours UTF-16,
Put, prédicat de Text) continuent dans la limite de leurs blocages propres.

Réponse attendue : A, B ou C (ou une autre formulation).


## O-U3w-6 — réponse à Q-U3w-W1-1 (orchestrateur, 2026-12-12 ; revue aveugle Astra high e72dffc8 : option nouvelle (d), retenue)
Aucune API publique ajoutée : modèle ghost PRIVÉ `Decode_Model (Raw)` (indépendant des conversions exécutables) et
`Refined_Post` sur le CORPS de To_UTF_16 (bornes publiques + `To_UTF_16'Result = Decode_Model (Raw)`) ; le corps de
From_UTF_16 (après celui de To_UTF_16) prouve son Post public par ce contrat raffiné. Options A (ghost publique
Code_Units) et C (Post croisé) écartées : A coûte une API, C est invalide sur le domaine (ASCII de longueur
Natural'Last / 3 + 1 viole la Pre de From_UTF_16) et crée un cycle de contrats. Le lemme inverse privé exige
`Raw'Length <= Natural'Last / 3`. Constat Astra : débordement réel `Next := Next + 1` dans To_UTF_16 sur une entrée
ASCII de longueur Natural'Last (aclida-utf_8-wtf_8.adb:55) → compteur d'unités écrites. Pas de question humaine.


## Q-U3w-W1-2 — Test_Walk_Text_And_Octets sans exigence promue à citer (pre-review TESTS en échec, hérité du codeur Haiku)

Lot U3w, sous-lot W1. `gmake pre-review BASE=main` exige que chaque procédure `Test_*` ajoutée porte `--@covers <id>`
d'une exigence promue. `Test_Walk_Text_And_Octets` (libs/common/tests/src/aclida-utf_8-wtf_8_tests.adb:154) vérifie le
texte du parcours UTF-16 (`Aclida.UTF_16_Walk.Text`, `Scalar_Count`, `Octets_Before` : un U+FFFD par surrogate isolée).
Cette exigence est le backlog `requirements/backlog/llr/llr_8_parse_backlog.yaml` énoncé 14 (parent
`hlr_2_cli_parsing_backlog.1`, qui couvre aussi la livraison au gestionnaire du texte ET de la valeur native : W3), non
promue ; les énoncés promus 71-75 (parent `hlr_2_cli_parsing.13`, conversion WTF-8 seule) ne couvrent pas ce test.
Exemple : `Text ([16#61#, 16#D800#, 16#62#])` = `61 EF BF BD 62`.

Décisions prises (ne pas rediscuter) : preuves W1 closes (commit 468adc23) ; aucun `--@covers` faux, aucun renommage hors
`Test_*` (masquage), aucune modification d'exigence sans accord.

Options :
- A (recommandée) : promouvoir l'énoncé 14 en `llr_8_parse.76` avec parent `hlr_2_cli_parsing.13`, dont le texte est
  élargi à « et le texte de la valeur » ; `Aclida.OS_Ingress` reste implémenteur à W3. Coût : 2 éditions de
  requirements/ + validate-reqs ; réversible (retour au backlog).
- B : retirer le test du walk de W1 et le réintroduire en W3 avec la promotion de `hlr_2_cli_parsing_backlog.1`. Coût :
  perte de couverture du walk jusqu'à W3 ; réversible.
- C : promouvoir `hlr_2_cli_parsing_backlog.1` entière maintenant (HLR approuvé, non implémenté) : faux tant que W3 n'a
  pas livré la valeur au gestionnaire. Écartée.

Effet sans réponse : pre-review reste en échec sur TESTS (les 5 autres contrôles passent) ; W1 ne peut pas se
clore ; le reste du lot W2 peut démarrer (common, SPARK) sans dépendre de ce test.

Réponse attendue : A, B ou autre.

## O-U3w-7 — réponse à Q-U3w-W1-2 (orchestrateur, 2026-12-13 ; revue aveugle Terra 945b5360 : consensus avec l'option A)
Scinder l'énoncé 14 du backlog llr_8_parse : la partie livrée en W1 (parcours UTF-16 privé : texte avec 1 U+FFFD par
surrogate isolée, nombre de scalaires, octets bruts avant N scalaires) est promue sous un nouvel id tracé
(llr_8_parse.76, parent hlr_2_cli_parsing.13 élargi au texte de la valeur) ; la livraison du texte au gestionnaire (W3)
reste au backlog. Test_Walk_Text_And_Octets cite llr_8_parse.76. Pas d'effet d'API.

## Q-U3w-W2-1 — Budget de preuve du découpeur d'arguments (lot W2)
Lot W2 : unité privée SPARK `Aclida.OS_Ingress_Splitting` (libs/common/src/aclida-os_ingress_splitting.ads/.adb et
-model.ads/.adb) qui découpe la ligne de commande Windows (UTF-16) selon la grammaire GNAT 16 mesurée, en deux passes
de tailles exactes. But : prouver AoRTE, terminaison, égalité mesure/remplissage, bornes de chaque argument.
Build libs/common : vert (RC 0). Preuve `prove-unit` : 21 checks non prouvés après trois tentatives (18, 28, puis 21),
presque tous « provers reached step limit » sous `--steps=11200` (libs/common/aclida_common.gpr). Ce budget est un
choix du projet (note de contexte de preuve dans ce même fichier) : je ne l'ai pas touché.
Décisions déjà prises (non rouvertes) : grammaire GNAT 16 (A-U3w-1), pas d'expansion des jokers (A-U3w-2), bornes
MAX_LINE = 32 767 unités, tableaux et lignes 1-basés en précondition, program name consommé par `Program_End`.
Exemple de cause : `Total + Units_From (Line, Index, S)` et les invariants quantifiés de `Split` (Starts/Lengths).

Options :
- A (défaut si pas de réponse) : garder 11 200 et continuer à réduire le modèle (lemmes par mode, bornes intermédiaires).
  Coût : plusieurs itérations de 2 à 3 min, sans garantie de clore. Réversible.
- B : relever le budget de pas pour ce seul fichier (`--steps` plus élevé, par unité). Coût : une décision de projet à
  prendre ; contredit la discipline 11 200 ; réversible (retirer l'exception).
- C : affaiblir le contrat (ne prouver que le remplissage, ou retirer la preuve des bornes d'argument). Coût : contredit
  l'exigence du lot ; non recommandé.

Effet sans réponse : W2 reste non commité (rien d'approuvé ni poussé), W3 bloqué, les tests AUnit ne sont pas écrits.

## O-U3w-8 — réponse à Q-U3w-W2-1 (orchestrateur session 2, 2026-12-13 ; consigne parent)
A d'abord : garder `--steps=11200` et réduire le modèle de preuve (codeur Sonnet 5.5 neuf, techniques W1 : unités
ghost séparées, quantificateurs dans les corps de lemmes, fonctions ordinaires à contrat, indices relatifs, tests
soustractifs). B (Proof_Switches par unité) seulement si A échoue ET après revue aveugle ; C écartée. En outre, la Pre
`Line'Length <= MAX_LINE` (32 767) est remise en cause : le corps Windows W3 doit pouvoir l'établir sans garde
défensive depuis la donnée OS ; sinon borne tirée de la donnée elle-même (longueur réelle, deux passes), règle AoRTE.
Le choix final de la borne est soumis à revue aveugle avant d'être retenu.

## Q-U3w-8 — Apostrophes autour d'un argument Windows : correction d'un fait faux de Q-U3w-2
Projet Aclida (framework CLI Ada/SPARK), lot U3w : sous Windows, Aclida lit lui-même la ligne de commande UTF-16
(GetCommandLineW) et la découpe par une fonction SPARK prouvée (sous-lot W2, livré, revue SHIPS), selon la grammaire de
GNAT 16 (`Ada.Command_Line`), pour rendre des arguments identiques à ceux d'aujourd'hui, mais sans perte.
**Correction.** Q-U3w-2 (jokers) affirmait : « `'*.txt'` → `'*.txt'` partout (apostrophes gardées) ». C'est FAUX pour
GNAT. Mesuré sous Windows (GNAT 16.1.0) : `prog '*.txt'` → `Ada.Command_Line` rend `*.txt` ; seuls le CRT Microsoft et
CommandLineToArgvW rendent `'*.txt'`. Le code source GNAT (rtinit.c:440-442, 491-496) le confirme et va plus loin : il
retire une paire d'apostrophes extérieures de TOUT argument (après le traitement des guillemets doubles) qui commence et
finit par `'` (longueur ≥ 2), avec ou sans joker. Exemples GNAT : `'x'` → `x` ; `''` → argument vide ; `'` → `'` ;
`'a` → `'a` ; `O'Brien` → `O'Brien` ; `"'x'"` → `x` ; `'a b'` → deux arguments `'a` et `b'` (les apostrophes ne
groupent pas). A-U3w-2 (« `*`, `?` et apostrophes littéraux ») a donc été prise sur un fait faux pour sa partie
apostrophes.
Déjà décidé, non rouvert : grammaire GNAT 16 (A-U3w-1) ; aucune expansion de `*` et `?` (A-U3w-2, partie jokers).
Le code W2 livré garde aujourd'hui les apostrophes (`'*.txt'` → `'*.txt'`).
- A (recommandée) : retirer la paire d'apostrophes extérieures comme GNAT (avec ou sans joker), sans jamais développer
  les jokers. Cohérent avec A-U3w-1 : les applications Aclida reçoivent exactement ce qu'elles reçoivent aujourd'hui de
  `Ada.Command_Line` ; le vecteur 14 et `'x'` entrent dans l'égalité différentielle stricte ; seul écart restant :
  les jokers. Coût : ~0,5 j ; règle pure ; les deux passes (mesure, remplissage) doivent en tenir compte, nouvelle
  preuve (budget inchangé) ; amender ADR-0045 §4.1 et llr_8_parse.86 (meta.decision), 2 attendus AUnit + cas limites ;
  nouveau round de revue. Référence fixée sur la valeur par défaut de GNAT (`__gnat_do_argv_expansion = 1`, l'option
  qui la met à 0 garderait les apostrophes) : à documenter. Réversible.
- B : garder les apostrophes littérales (code actuel, comme le CRT, Rust std, Python). Coût nul en code ; changement
  visible pour qui tape `'x'` dans une application Aclida existante (reçoit `'x'` au lieu de `x`) ; second écart nommé
  dans l'oracle différentiel (llr_8_parse.86 déjà rédigé ainsi), même sans joker.
- C (option nouvelle du relecteur, non recommandée) : retirer les apostrophes seulement autour d'un argument contenant
  un joker. Corrige le vecteur 14 mais laisse diverger `'x'` et `''` ; prédicat de plus à prouver, sans reproduire GNAT.
Avis : revue aveugle Astra high (97f8dae1, faits seuls) → A ; orchestrateur → A : consensus.
Sans réponse : W2 reste ouvert (non clos) ; W3 (corps Windows) peut démarrer, il ne dépend pas de cette règle.

## Q-U3w-9 — Faire entrer les tests de libs/common dans le gate de traçabilité (Makefile TEST_CRATES)
Projet Aclida, lot U3w (corps Windows de l'ingress, migration UTF-8). `gmake trace-check` (gate de traçabilité de la
CI : chaque exigence bas niveau doit être couverte par un test et/ou une preuve tagués) est VERT sur main et ROUGE sur
la branche : 23 exigences non couvertes, llr_8_parse.71-.76 (conversion WTF-8, sous-lot W1) et .77-.87 (découpeur
Windows, W2). Les tests existent et portent déjà `--@covers`, mais le Makefile (l.89-96, `TEST_CRATES`) exclut
libs/common/tests de l'inventaire TEST (« common stays out until it has some [requirements] » : c'est désormais le cas).
Défaut de l'orchestrateur : la clôture de W1 n'avait pas passé trace-check (12 erreurs déjà à la fin de W1).
Précédent dans le projet : lot B5, Q-B5-6 = 1 : aclida_terminal est entré dans TEST_CRATES, chaque routine a reçu un
tag (55 routines, 37 en `--@covers none: <raison précise>`).
Mesuré (simulation sans éditer le Makefile, TEST_CRATES surchargé) : ajouter common donne 54 erreurs à corriger :
52 routines sans tag (aclida_conversion_tests 38, aclida_containers_tests 5, aclida_results_tests 9 : code commun
sans exigence propre → `none:` avec raison précise, ou exigence réelle si une LLR les couvre) et 2 tags faux
(aclida-os_ingress_tests.adb:200 et :230 citent llr_8_parse.68/.69 dont la vérification est preuve seule → `none:`).
Partie hors question (travail du lot, sans décision humaine) : .71-.76 manquent aussi leur couverture PREUVE ; la couche
PROOF ne reconnaît qu'un `--@covers` posé sur un `Post` (requirements/trace_chain.yaml:41-50, modèle :
aclida-os_ingress_decoding.ads:105) ; il faudra poser ces ancres sur des Post qui prouvent réellement chaque propriété
(aucun tag sur une simple borne) ; si cela exige une API publique nouvelle → question séparée.
- A (recommandée) : ajouter libs/common/tests à TEST_CRATES (1 ligne du Makefile + son commentaire) ; taguer les 52
  routines (`none:` motivé ou exigence réelle) ; corriger les 2 tags faux. Coût ~0,5 j (codeur Haiku), aucun effet de
  code ; toute future routine de common devient comptable en CI, comme terminal. Réversible.
- B : waivers de trace pour les 23 exigences (requirements/trace_waivers.yaml, signature humaine). Rejetée par la revue
  aveugle : ce sont des exigences implémentées et testées, pas des exceptions ; les waivers masqueraient la couverture.
- C : passer le gate en mode partiel (`--allow-unselected test`) : rejetée ; ne crée aucune couverture.
Avis : revue aveugle Terra (1ea21d6b, faits seuls) → A ; orchestrateur → A ; précédent B5 → A : consensus.
Sans réponse : trace-check reste rouge ; W2 et le lot ne peuvent pas se clore ; W3 peut avancer.

## Réponses humaines (2026-12-13, relayées par le parent)
- A-U3w-8 = A (consensus) : retirer la paire d'apostrophes extérieures comme GNAT (avec ou sans joker), jamais
  d'expansion de jokers. Amender ADR-0045 §4.1 et llr_8_parse.86 ; cas limites `'x'`, `''`, `'`, `'a`, `O'Brien`,
  `"'x'"`, `'a b'` ; preuve refaite au budget inchangé ; nouveau round de revue. Le fait faux de « Faits mesurés »
  est corrigé (l.31).
- W3 : lancement immédiat, en parallèle de Q-U3w-9 (encore sans réponse) ; 2 sous-agents vivants au plus ; un seul
  écrivain par worktree.

## O-U3w-9 — conception du corps Windows W3 (orchestrateur, 2026-12-13 ; revue aveugle Astra high 9cc11cc4 comparée à la note Haiku a85189f8)
1. Itération (consensus) : procédure interne `Iterate_Environment` à visiteur dans la spec privée de la seam ; Windows :
   propriétaire local Limited_Controlled, FreeEnvironmentStringsW une seule fois dans Finalize ; bloc nul = échec
   distinct d'un environnement vide ; entrées `=…` ignorées ; coupe au premier `=` ; POSIX via
   Ada.Environment_Variables.Iterate ; tests synthétiques Linux + réels Windows CI (entrée cachée, vide, `a=b`).
2. Stockage de Environment_Value (DIVERGENCE ; retenu : Astra) : type privé défini et procédure `out` conservés ;
   champ Unbounded_String remplacé par un stockage dynamique d'octets visible de SPARK (vecteur formel SPARKlib),
   présence et provenance explicites. Option Haiku (type discriminé + fonction) écartée : OS_State est External
   Async_Writers (aclida-os_ingress.ads:59-61) → fonction volatile, 6 sites d'appel cli cassés. Stored_String écarté
   (UTF-8 bien formé exigé). Aucun effet d'API publique ; met fin à l'usage Unbounded préexistant (règle permanente).
3. Provenance (consensus) : dans le snapshot ; Windows : invariant Is_WTF_8 (Raw) à la construction, observateurs par
   le même UTF_16_Walk ; preuve par induction (préfixe textuel, nombre de scalaires, décalage brut).
4. Bornes (consensus) : découpeur sans plafond ; Pre de From_UTF_16 (A-U3w-7) établie par prémisse de frontière Off
   documentée (limite Win32 32 767 terminateur compris), sans garde ; lecture nommée : tampon 32 768 unités.
5. Bindings : 6 (GetCommandLineW, GetEnvironmentVariableW, SetLastError, GetLastError, GetEnvironmentStringsW,
   FreeEnvironmentStringsW) ; lstrlenW retiré ; erreur 0 = présent-vide, 203 = absent, autre = échec OS ;
   boundaries.md : B-OS-2 complétée (dérive), B-OS-3 Windows (8 champs).

## Réponse humaine à Q-U3w-9 (2026-12-13, relayée par le parent, session 3)
- A-U3w-9 = A (consensus Terra 1ea21d6b et précédent B5) : ajouter libs/common/tests à TEST_CRATES (Makefile:89-96)
  et mettre à jour son commentaire ; taguer les 52 routines (LLR réelle, sinon `--@covers none: <raison précise>` ;
  seule la forme `--@covers` est acceptée) ; corriger les 2 tags faux (aclida-os_ingress_tests.adb:200 et :230 citent
  llr_8_parse.68/.69, vérifiées par preuve seule) ; faire relire ces tags par un Terra neuf, sans rouvrir la décision.
- Les ancres de PREUVE de llr_8_parse.71-.76 restent un travail du lot, sans décision humaine ; question seulement si
  elles exigent une nouvelle API publique.
- Placement : worktree principal, après la revue W2 r3 ; un seul écrivain par worktree.

## O-U3w-10 — remédiation du P1/P2 de la revue W2 r3 (orchestrateur session 3, 2026-12-13 ; revue aveugle Astra high 8c557cae : consensus)
Fait (Terra r3 30b20060) : le Post de Split (aclida-os_ingress_splitting.ads:112) ne garantit que Is_Bounded mais porte
`--@covers llr_8_parse.87`, exigence vérifiée par test ET preuve dont le texte (llr_8_parse.yaml:1731) couvre aussi le
contenu du tampon, l'accord des passes et les apostrophes hors des arguments : la couche PROOF revendique plus que le
théorème démontré. Trim_Argument (aclida-os_ingress_bounds.ads:60-74) : Post de bornes seules, commentaire plus fort.
Décision :
1. Scinder llr_8_parse.87 sans perdre d'obligation : .87 garde le comportement observable (tampon exact, tranches,
   accord des passes, apostrophes hors des arguments), `verification: test` seul ; nouvelle LLR llr_8_parse.88 =
   bornage (chaque argument dans le tampon, tables de la taille du nombre d'arguments), `verification: proof`, ancre
   `--@covers llr_8_parse.88` sur le Post Is_Bounded de Split. meta.decision sur les deux (filiation, O-U3w-10).
   Carte de migration régénérée. Test direct ajouté : deux arguments adjacents élagués (apostrophes), dont un vide,
   contenu du tampon et tables vérifiés.
2. Trim_Argument : Post exact sur les valeurs d'entrée (condition apostrophes → (début+1, longueur−2), sinon entrée
   inchangée), contexte de preuve limité (Refined_Post si utile) ; commentaire aligné, limite (non-recouvrement hors
   Within) écrite. .86 reste vérifiée par test.
Rejeté : prouver toute la .87 (modèle du préfixe émis, invariants quantifiés sous un budget déjà à 11 200 steps ;
coût élevé, sans gain d'API). Aucun effet d'API publique ni sur W3.

## O-U3w-11 — points ouverts de la livraison W3 027af08a (orchestrateur session 3, 2026-12-13 ; revue aveugle Astra high 3e024246)
- F1 provenance WTF-8 du snapshot (consensus) : PAS de modification du Post public de WTF_8.From_UTF_16. Preuve
  privée : constructeur privé `Of_WTF_8` conservant la provenance, contrat du stockage garantissant la restitution
  exacte des octets, correspondance par induction entre le parcours des séquences WTF-8 et `UTF_16_Walk` à chaque
  frontière (paire, surrogate isolée, unité ordinaire) ; appliqué à `From_UTF_16 (U)` par l'aller-retour public, il
  couvre aussi les arguments. Repli admis si la preuve bloque : noyau privé de l'encodeur avec Post de longueur
  exacte, partagé par la fonction publique et l'ingress (option de la revue). Test Linux : même triplet ED A0 80 par
  les deux provenances (texte = 1 U+FFFD, première frontière brute = 3).
- F3 noms d'env (consensus) : `Is_Accepted_Name` extrait dans une unité privée SPARK commune, testée sous Linux (vide,
  mal encodé, NUL, `=`, ordinaire, surrogate WTF-8).
- F2 erreur Win32 inattendue → Program_Error : défaut (exception) ; la politique observable touche des interfaces
  publiques de libs/cli → Q-U3w-10.

## Q-U3w-10 — Échec de lecture d'une variable d'environnement sous Windows : quelle politique ?
Projet Aclida, lot U3w (corps Windows de la seam privée Aclida.OS_Ingress, qui lit arguments et environnement).
Actuel (branche W3, non mergée) : `Read_Environment (Name, Value)` (procédure, paramètre `out`, sans canal d'échec) ;
sous Windows, GetEnvironmentVariableW rend 0 puis GetLastError : 0 → variable présente et vide, 203 → absente,
TOUT AUTRE code (en pratique quasi inatteignable : ex. mémoire insuffisante) → le corps lève Program_Error. Le projet
interdit les exceptions pour le contrôle de flux (modèle Result). POSIX (Ada.Environment_Variables) ne peut pas échouer.
Six lectures directes dans libs/cli dépendent de la seam : env_reader (canal d'erreur existant), prédicats de
prérequis (booléen public), i18n (choix de langue), installation et détection de complétion (classification).
Déjà décidé : itération d'environnement (bloc nul = échec distinct, `Succeeded`), aucune exception.
- A : `Read_Environment` rend un Aclida.Results (snapshot ou erreur OS avec code natif) ; les 6 sites cli traitent
  l'échec : propagation là où un canal existe (env_reader), « absent » documenté ailleurs. Coût ~1 j, 6 sites cli et
  leurs tests, contrats publics de cli inchangés sauf diagnostic d'env_reader. Réversible.
- B (recommandée par l'orchestrateur) : la seam assimile tout code autre que 0 à « absente », écrit comme prémisse
  de frontière (B-OS-3) ; aucun changement cli. Coût ~1 h. Perte : le diagnostic d'une panne OS quasi inatteignable.
  Réversible (A reste possible plus tard).
Avis : revue aveugle Astra high → A (divergence) : garder le code natif et faire décider la politique des interfaces
booléennes ; orchestrateur → B (coût, symétrie avec POSIX qui ne peut échouer, atteignabilité quasi nulle).
Sans réponse : W3 continue sur F1/F3 ; Program_Error reste sur la branche W3 et bloque sa revue finale.

## Décision humaine sur W2 après épuisement de l'échelle (2026-12-13, relayée par le parent)
- W2 continue selon la recommandation de l'orchestrateur : codeur Haiku NEUF, puis revue Terra NEUVE à l'aveugle r5.
  Si r5 refuse, W2 revient définitivement au parent.
- Contenu : llr_8_parse.88 réduite à « chaque entrée fournie est dans le tampon » (bornage seul) ; la clause de
  cardinalité (une entrée par argument) passe dans llr_8_parse.87, vérifiée par test ; meta.decision sur les deux,
  carte de migration régénérée ; Test_Bounds_Predicates → `--@covers none: <raison précise>` (aucun identifiant
  d'exigence dans la raison ni dans les lignes de commentaire contiguës). Gate : tests, validate-reqs, pre-review.
- P2 de W2 r4 (Post exact de Trim_Argument : copie des tableaux 'Old à chaque argument, coût quadratique sous
  -gnata) : backlog du rapport de lot. Cohérent avec ADR-0046 : common ne tourne pas avec -gnata dans les binaires
  livrés.

## A-U3w-10 — réponse humaine à Q-U3w-10 (2026-12-14, relayée par le parent, session 4)
**A** (avis Astra ; divergence avec l'orchestrateur, qui recommandait B). `Read_Environment` rend un Aclida.Results :
le snapshot, ou une erreur OS avec son code natif. Les 6 sites cli traitent l'échec : propagation là où un canal
existe (env_reader), « absent » documenté ailleurs (prédicats de prérequis, i18n, installation/détection de
complétion). Tests de ces sites ; plus aucun Program_Error. Contrats publics de cli inchangés, sauf le diagnostic
d'env_reader : si ce diagnostic modifie une API publique ou un texte de message (.pot), question d'abord.

## Q-U3w-11 — Diagnostic d'un échec OS de lecture d'une variable d'environnement liée à une option (env_reader)
Projet Aclida, lot U3w (corps Windows de la seam privée qui lit arguments et environnement). Suite de A-U3w-10
(lecture d'environnement → Result ; propagation là où un canal existe : env_reader ; question si API publique ou .pot).
Contexte : env_reader = liaison d'une option, d'un argument ou d'un flag à une variable d'environnement déclarée.
Le type public `Aclida.CLI.Environment.Env_Source` (Unset, Empty, Present, Oversized) n'a aucun canal d'échec.
Exemple : sous Windows, `--level` lié à `APP_LEVEL` ; GetEnvironmentVariableW échoue avec un code OS autre que
« absente » (quasi inatteignable). Actuel (branche W3 93ca74f8, provisoire) : l'échec est lu comme Unset → le défaut
de `--level` est choisi en silence.
Déjà décidé : Result dans la seam, sites sans canal → « absent » (prédicats, i18n, complétion), aucune exception.
- A (recommandée ; avis aveugle Astra high da13c83a, option nouvelle par rapport au codeur) : API publique INCHANGÉE.
  Le lecteur privé `Read_Raw` porte l'échec avec le code OS ; seul `Environment.Read` (public) le projette sur Unset
  (appel direct = convention « absent »). Aux liaisons (options/arguments/flags et entités environnement), l'échec
  rejette la liaison (présence comprise : existence inconnue), écarte défauts et fournisseurs comme un rejet de valeur
  actuel, et émet l'erreur `env-read-failed` avec le nom effectif et le code. UNE entrée .pot nouvelle :
  `msgctxt "error"` / `msgid "could not read environment variable '{0}' (OS error {1})"`. LLR à préciser sous
  hlr_6_cli_env_config.1/.2 (llr_17_env), tests par injection d'un échec synthétique. Coût ~1 j. Réversible.
- B (proposition du codeur) : ajouter `Failed` à `Env_Source` public (+ code dans `Env_Reading`), rejeté comme
  Oversized. Change une API publique (case exhaustifs des appelants), même entrée .pot, mêmes LLR. Coût ~1 j. Réversible.
- C : garder Unset partout (provisoire actuel). Aucun coût ; un défaut peut être choisi en silence après une panne OS,
  ce qui contredit la « propagation là où un canal existe » de A-U3w-10.
Références : aucun framework étudié (clap, click, commander, cobra, picocli, cliffy) ne signale un échec OS de lecture ;
picocli applique le défaut sur null, cliffy saute les noms sans permission.
Avis : orchestrateur → A (consensus avec Astra) : seule option qui propage sans toucher l'API publique.
Sans réponse : W3 garde le provisoire C, sa revue continue ; la fusion de W3 attend la réponse.

## Décision humaine sur les tags common après épuisement de l'échelle (2026-12-14, relayée par le parent)
- Haiku NEUF : aclida_conversion_tests.adb:1265 → `--@covers none: <raison précise>` (aucun identifiant d'exigence).
  Gate : tests common, validate-reqs, pre-review.
- Puis Terra NEUF, revue BORNÉE à cette ligne et à la non-régression des autres tags (diff 960d729f..HEAD), sans
  nouvel audit complet (précédent B5, Q-B5-7). SHIPS → tags common clos, reprise de l'ordre (rebase sur 9525732d,
  ancres .71-.76, W3). Refus → retour au parent.

## A-U3w-11 — réponse humaine à Q-U3w-11 (2026-12-14, relayée par le parent ; consensus Astra)
**A.** API publique inchangée. `Read_Raw` (privé) porte l'échec avec le code OS ; `Environment.Read` (public) le
projette sur Unset. Aux liaisons option/argument/flag (et entités environnement) : l'échec rejette la liaison (présence
comprise), écarte défauts et fournisseurs, émet `env-read-failed` avec nom effectif et code. UNE entrée .pot nouvelle,
approuvée telle quelle : `msgctxt "error"` / `msgid "could not read environment variable '{0}' (OS error {1})"` ; tout
autre texte = nouvelle question. LLR sous hlr_6 (llr_17_env) avec meta.decision ; tests par injection d'un échec
synthétique.

## Note parent (2026-12-14) — dérogation MASKING à faire valider
La dérogation `PRE_REVIEW_ALLOW=MASKING` (SPARK_Mode Off du corps Windows, libs/common/src/windows/aclida-os_ingress.adb)
a été posée en session 3 sans accord humain tracé : à inscrire comme décision à valider par l'humain dans le rapport
« prêt à merger ».

## Q-U3w-12 — Comment tester l'échec d'une lecture d'environnement sans état d'injection dans le code livré (W3)
Projet Aclida, lot U3w (corps Windows de la seam privée qui lit arguments et environnement), suite de A-U3w-11
(échec OS → liaison rejetée + `env-read-failed` ; « tests par injection d'un échec synthétique »).
Problème : l'échec est impossible sous POSIX et quasi inatteignable sous Windows ; pour le tester, le codeur a mis dans
libs/cli un paquet privé `Aclida.CLI.Env_Read_Seam` dont le corps garde un état d'injection modifiable, avec des
contrats SPARK qui le cachent (`Global => null`). Revue W3 r4 (Terra) : P1 bloquant (contrats faux ou frontière SPARK
non déclarée). Trois sites consomment le lecteur (options, arguments, flags : root_command.adb:5980, 6015, 6590).
Déjà décidé : A-U3w-11 ; aucune API publique nouvelle ; aucune frontière SPARK_Mode Off nouvelle.
- A (avis aveugle Astra high 3c8842f8) : la bibliothèque livrée n'a plus aucun état d'injection (`Read` appelle la seam
  OS, contrats honnêtes, prouvable). Un projet GPR de test, sous libs/cli/tests, étend aclida_cli et substitue ce seul
  corps (noms de test constants → échec avec code constant ; sinon vraie lecture) ; petit exécutable AUnit dédié,
  branché dans la cible de test et la couverture. Couvre le câblage réel des 3 sites (rejet, handler non appelé,
  ligne `env-read-failed` exacte). Coût : ~0,5-1 j, un second build de cli pour les tests (temps et mémoire), outillage
  Makefile/couverture. Précédent dans le dépôt : remplacement de corps et shim OS de test (aclida_cli.gpr:8,24,35).
- B (avis initial de l'orchestrateur) : pas d'état d'injection ; la décision (Result → issue de liaison) reste une
  fonction pure privée, testée avec un Result synthétique ; le chemin de production n'appelle que la seam OS. Coût
  ~2 h, aucun outillage. Limite : le câblage des 3 sites vers cette décision n'est vérifié que par revue et preuve,
  pas par un test qui traverse une exécution.
Avis : DIVERGENCE initiale (orchestrateur B, Astra A). Après lecture de l'argument d'Astra (câblage des 3 sites non
testé par B), l'orchestrateur rejoint A ; question posée car la règle 2026-12-14 exige une question en cas de divergence.
Sans réponse : W3 est bloqué (P1) ; les ancres de preuve .71-.76 attendent la fusion de W3.

## O-U3w-12 — réponse à Q-U3w-12 (parent, 2026-12-14 ; avis aveugle Astra high 3c8842f8 ; divergence initiale levée par argument)
Option A. Divergence initiale (orchestrateur B : fonction pure testée seule ; Astra A) levée par argument : B ne teste
pas le câblage réel des 3 sites (root_command.adb:5980, 6015, 6590) ; orchestrateur rallié à A, parent d'accord.
Décision : aucun état d'injection dans la bibliothèque livrée (Env_Read_Seam : `Read` seul, appelle la seam OS,
contrats exacts, corps SPARK) ; projet GPR de test sous libs/cli/tests qui étend aclida_cli et substitue ce seul corps
(noms de test constants → Failure avec code constant ; sinon vraie lecture) ; petit exécutable AUnit dédié branché dans
`gmake test` et la couverture ; 3 sites testés de bout en bout (liaison rejetée, handler non appelé, ligne
`env-read-failed` exacte). Modifications Makefile, couverture et gpr couvertes par cette décision. Réversible.

## Q-U3w-13 — llr_8_parse.72 et .76 déclarées « proof » sans contrat prouvé (2026-12-14)
trace-check : E-TRACE-UNCOVERED sur .72 (Is_WTF_8, expression function sans Post) et .76 (contenu de
UTF_16_Walk.Text, Post de bornes seules ; implemented_by erroné : Aclida.UTF_8.WTF_8). Avis aveugle Terra c78c2753 :
garder proof pour les deux (.72 : Post complet, coût faible ; .76 : modèle fantôme du texte, coût moyen à élevé),
corriger implemented_by. Orchestrateur (avis posé avant) : test pour les deux. .72 : divergence levée par argument
(O-U3w-13). .76 : divergence → question (A Terra preuve ; B test + cas surrogate basse isolée).
### Réponse humaine (2026-12-14, relayée par le parent) : **B** pour .76
.76 → `verification: test` avec meta.decision ; ajouter le cas surrogate basse isolée pour que chaque clause soit
assertée exactement ; implemented_by corrigé (Aclida.UTF_16_Walk.Text).

## O-U3w-13 — llr_8_parse.72 : Post complet sur Is_WTF_8 (orchestrateur, 2026-12-14 ; Terra c78c2753 ; divergence initiale levée par argument)
trace_chain.yaml:43 n'accepte que des Post comme ancre PROOF ; les tests ne sont pas exhaustifs. Décision : Post sur
Is_WTF_8 égalant la caractérisation entière de .72 (UTF-8 minimal ou triplet ED A0..BF 80..BF, sauf paire haute+basse),
prouvé sans Assume, ancre `--@covers llr_8_parse.72`. verification reste proof. Réversible.

## A-U3w-12 — réponse humaine : dérogation PRE_REVIEW_ALLOW=MASKING (2026-12-14, relayée par le parent, session 5)
**VALIDÉE**, limitée au seul corps Windows de la seam d'ingress, frontière B-OS-3 (docs/proof/boundaries.md) :
- unité unique : `libs/common/src/windows/aclida-os_ingress.adb` (corps Windows d'`Aclida.OS_Ingress`, `SPARK_Mode`
  Off, sélectionné quand `ALIRE_HOST_OS=windows`) ;
- liaisons Win32 couvertes (pragma Import Stdcall) : `GetCommandLineW`, `GetEnvironmentVariableW`, `SetLastError`,
  `GetLastError`, `GetEnvironmentStringsW`, `FreeEnvironmentStringsW`.
La clôture passe `PRE_REVIEW_ALLOW=MASKING` explicitement pour ce seul motif. Toute autre unité en `SPARK_Mode` Off
reste interdite sans nouvelle question humaine.

## O-U3w-14 — 8cf71aaf : switches de preuve de l'unité predicate dans aclida_style.gpr (orchestrateur s5, 2026-12-14 ; Terra a30bf1b3 : consensus)
Faits (Terra) : style prouve ../common/src (aclida_style.gpr:14), donc l'unité aclida-utf_8_wtf8_predicate ; common
lui donne déjà `--steps=100000` + cvc5,z3,altergo (aclida_common.gpr:69, ea469b2a) ; sans 8cf71aaf, prove-diff-style
voit 2 step-limit nouveaux sur cette unité ; aucune baseline modifiée ; seuls .ads/.adb de l'unité touchés ; précédent
07657885 (unité SPARKlib vendorée recopiée de la même façon). Classement : ALIGNEMENT DE CONFIGURATION, pas de hausse
de budget. Orchestrateur (avis posé avant, 91b7417b) : idem. Décision : 8cf71aaf conservé. Réversible.

## O-U3w-15 — llr_8_parse.72 : ancre de preuve par lemme d'équivalence privé (orchestrateur s5, 2026-12-14 ; Astra high 119cbc45 ; divergence initiale levée par argument)
Avis orchestrateur posé avant : retour à test. Astra : option nouvelle — un lemme fantôme dans
Aclida.UTF_8_WTF8_Predicate (sens de dépendance existant), `Post => Aclida.UTF_8.WTF_8.Is_WTF_8 (S) = Satisfies (S)`
taggé `--@covers llr_8_parse.72` ; Satisfies exprime déjà la caractérisation entière (predicate.ads:30) et les deux
implications sont déjà prouvées (Lemma_Satisfies predicate.ads:87, Lemma_Of_Is_WTF_8 :107) : le lemme les combine
(trace_chain.yaml:43 n'impose pas de Post sur la fonction publique ; .73 est déjà ancré dans le noyau privé).
Les 4 échecs de session 4 portaient sur un Post de la fonction publique, pas sur ce lemme : l'argument de coût de
l'orchestrateur tombe. Tests : ajouter low–high, low–low, high–ASCII–low acceptés et une paire high–low après un
préfixe valide rejetée. Repli commun aux deux avis : si le lemme ne se prouve pas au budget DÉJÀ en vigueur pour
l'unité (100000 steps, aucune hausse), `.72` passe en `verification: test` seul avec meta.decision (schéma .76).
Décision : consensus sur ce plan conditionnel. O-U3w-13 remplacée. Réversible.

## O-U3w-16 — couverture : 3 groupes restants (orchestrateur s5, 2026-12-14 ; Terra b9c84919 ; consensus A et C, B : divergence levée par argument)
Avis orchestrateur posé avant (37d9a308) : (A) retirer les conjoints redondants ; (B) précondition sur Width/Step_Width ;
(C) `with Ghost`.
- A (wtf_8.ads:48,51) — Terra : inatteignable (le conjoint universel précédent, :43, rend faux tout octet de
  continuation invalide avant ; test :153) ; retirer les deux prédicats de continuation du conjoint de paire ; sens
  de Is_WTF_8 inchangé ; risque de preuve moyen (predicate.ads:49 écrit la paire en entier : lemme/refonte si besoin).
  CONSENSUS.
- B (wtf8_steps.ads:35-39, 47, 58) — Terra : ATTEIGNABLE sous les contrats des helpers (Is_Surrogate_Triplet sans Pre,
  `ED A0 00`, Offset 0) ; tests directs des helpers privés sur octets malformés ; Is_High_Triplet/Is_Low_Triplet
  (:90, :95) seulement en contexte fantôme → Ghost. L'orchestrateur abandonne la précondition : la branche n'est pas
  défensive (contrat sans Pre qui l'admet), une Pre alourdirait les appelants sans motif. Divergence levée par argument.
- C (wtf8_model.ads:176, 180-182) — Terra : références toutes fantômes (kernel.adb:168), modèle déjà Ghost => Ignore
  (:32) → Scalar_Units, Scalar_Unit Ghost. CONSENSUS.
Décision : appliquer A, B, C. Aucune exemption. Réversible.

## Q-U3w-14 — Push pour le premier run de la CI Windows (W5) (2026-12-14, session 7)
Lot U3w (corps Windows de la seam d'ingress Aclida.OS_Ingress), sous-lot W5 : le job GitHub Actions Windows vérifie
désormais en natif ce que la tour a vérifié à la main (builds common/tests/style/cli, tests common, sonde
Aclida.Ingress_Probe + lanceur CreateProcessW + 6 comparaisons d'attendus) ; harnais de transport borné par une
échéance unique (O-U3w-21) ; « miss » au résumé de cache ; ci.yml : 36 `alr-version:` ignorés supprimés + commentaire.
Revue Terra r2 f24a8064 SHIPS (1 P3 en backlog). Locaux : actionlint 0, act -l 0, validate-reqs 0, pre-review MASKING 0.
Tour : harnais 9/9, chemin échéance exercé (RC 1 attendu). Diff : `git diff 223af99b..<HEAD> -- . ':!workflow'`
(5 fichiers, +280/−82). main n'a pas avancé (rebase inutile).
Fait : windows.yml ne se déclenche en push que sur `main` et `ci/windows-*` ; pousser feat/utf8-u3w-windows-ingress ne
lance PAS le job Windows (seulement ci.yml).
- A (recommandée) : `git push origin HEAD:ci/windows-u3w` → windows.yml + ci.yml (sous-ensemble push). Coût : runners
  hébergés gratuits (dépôt public). Réversible (branche à supprimer après). Nouveau push du même nom si le run échoue
  = nouvelle question.
- B : pousser feat/utf8-u3w-windows-ingress et l'humain lance `gh workflow run windows.yml --ref …` (2 actions).
- C : différer le run CI à la PR de merge (risque : premier run Windows réel au moment du merge).
Sans réponse : W6 (clôture tour + VPS) avance ; le rapport « prêt à merger » mentionnera la CI Windows non exécutée.

### A-U3w-14 — réponse humaine à Q-U3w-14 : **A** (2026-12-15, relayée par le parent)
Autorisé : `git push origin HEAD:ci/windows-u3w` (job Windows + ci.yml), rien d'autre (ni main, ni tag, ni PR, ni
`gh workflow run`). Si le run échoue : jusqu'à 2 pushes correctifs sur la même branche, en avance rapide, chacun après
une revue Terra SHIPS avec actionlint et act -l à 0, sans nouvelle question. Au-delà de 3 pushes au total, ou si le
correctif touche libs/*/src, une API ou une baseline : retour au parent. Vérification du run par l'orchestrateur
(`gh run view`, conclusion de chaque job, 6 comparaisons d'attendus ; URL et ID rapportés). Suppression de
origin/ci/windows-u3w après le merge : au parent, pour accord humain.
