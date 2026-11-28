# Revue critique de `codex.md` (KI-051, propriété d'une racine), par Opus

Base relue : branche `study/ki-049-root-ownership`, HEAD `f54bd2ba`. Lecture seule. Je n'ai lancé ni build ni
gnatprove. Les résultats GNATprove cités viennent des sorties archivées du spike
(`spikes/ki-051-ownership/gnatprove-*.txt`). Les comptages viennent de `grep` sur `libs/cli` à ce HEAD.

VERDICT: NEEDS REVISION

La direction est fidèle à D et à l'intention d'ADR-0015. L'analyse des cycles de vie (incarnation, réinitialisation
au même emplacement, fabrique qui échoue à mi-chemin, épuisement du tas) est plus rigoureuse que celle de
`claude.md`. En revanche, quatre points bloquent l'acceptation en l'état :

- le contexte de lecture n'est pas réalisable en SPARK sous la forme décrite ;
- le crash GNATprove sous uxstring, établi par le spike, est absent de l'étude ;
- le défaut de taille n'est traité qu'en fin de migration ;
- le plan de migration n'est exécutable ni par lots ni par un dev Haiku.

## Findings

```json
[
  {
    "id": "C1",
    "severity": "P1",
    "location": "workflow/ki-049-root-ownership/codex.md:26,42,87",
    "claim": "Un Execution_Context limited private « porte l'incarnation et la vue de ces mêmes cellules » ; le handler lit Is_Set (Context, Flag) avec Pre => Contains (Context, Flag).",
    "evidence": "SPARK n'accepte un type accès anonyme (observateur ou emprunteur) que pour un objet autonome, un paramètre ou le résultat d'une fonction de traversée. Il le refuse comme composant de record. Un accès nommé vers les cellules d'une racine passée en in out à Run est un alias soumis aux règles de propriété : sa copie dans le contexte est un déplacement, pas une observation. codex.md:118 (« observation constante limitée à l'appel ») contredit donc codex.md:87. claude.md:216-218 relève le même obstacle et sépare la vue des valeurs (paramètre in) du contexte (chemin, diagnostics). Le spike lit les valeurs sur la racine elle-même (ki051-roots.ads, Get_Flag (Root, Flag)) et ne teste aucun contexte porteur de vue.",
    "suggested_fix": "Donner au handler deux paramètres : une vue en lecture (paramètre in, soit l'arène, soit la racine en in) et le contexte limité sans pointeur. Garder la précondition sur la vue : Contains (Values, Flag). Si l'auteur tient au contexte unique, décrire sa représentation privée et l'ajouter au spike 2 comme oracle bloquant."
  },
  {
    "id": "C2",
    "severity": "P1",
    "location": "workflow/ki-049-root-ownership/codex.md:64-66,88-90",
    "claim": "La convention d'appel transmet au corps du handler l'appartenance de ses captures, au moyen d'un paramètre d'environnement typé et d'une précondition de dispatch.",
    "evidence": "Codex a raison de soulever le problème, et claude.md l'ignore. Sous D, Add_Flag rend le handle en out à l'exécution, donc le handler le lit soit dans une variable de bibliothèque, soit dans un environnement. Avec une variable, 'Access d'un sous-programme à effets globaux est refusé en SPARK (ADR-0042, mécanisme M3, docs/adr/0042-*.md), et ADR-0042 exige « no package-level state on the callback path ». Avec un environnement, codex n'en donne aucune forme : type générique par environnement ? classe-large ? stockage par valeur dans la racine ? Rien de cela n'est spiké. C'est le cœur d'ADR-0015 sous D.",
    "suggested_fix": "Écrire les deux formes candidates. (a) Handle stocké dans une variable de bibliothèque, handler derrière la frontière Off d'ADR-0042, contrôle -gnata au moment de la lecture. (b) Générique Bind (Env_Type) dont l'environnement est stocké par valeur dans la racine et passé en in au handler, avec un Pre portant sur l'environnement. Faire trancher par le spike 2 avant le lot E, et recommander (a) pour 1.0.0 si (b) ne prouve pas."
  },
  {
    "id": "C3",
    "severity": "P1",
    "location": "workflow/ki-049-root-ownership/codex.md:146-151,236",
    "claim": "Instancier ensuite avec les véritables wrappers anystrings sur uxstring et wide_wide_string ; laisser la finalisation normale du champ au backend.",
    "evidence": "spikes/ki-051-ownership/gnatprove-level2-uxstring.txt:4 contient « GNAT BUG DETECTED » dans ki051-arguments.adb (Free). gnatprove-probes-uxstring.txt contient 4 GNAT BUG (sondes a, b, e, f), et la sonde g y échoue en flow. Les mêmes sources prouvent sans message sous standard, wide_wide_string et vss (297 contrôles, claude.md:516-521). Sous wide_wide_string, il faut en plus un défaut explicite Null_String_Value sur chaque composant String_Type (ki051-roots.ads, Command_Entry). L'oracle codex.md:236 ne peut donc pas passer aujourd'hui.",
    "suggested_fix": "Intégrer le risque R1 de claude.md. Restreindre l'oracle à standard, wide_wide_string et vss. Ajouter la question humaine sur la formulation de la preuve 1.0.0 (claude.md H7), et noter la contrainte du défaut explicite pour les backends à wrapper privé."
  },
  {
    "id": "C4",
    "severity": "P1",
    "location": "workflow/ki-049-root-ownership/codex.md:154-161,176-187",
    "claim": "La taille se règle en sortant successivement les tableaux du record ; les mesures arrivent au lot J, en dernier.",
    "evidence": "BRIEF.md:17-21 : sous vss, la suite dépasse 16 GiB, et sous 6 GiB elle s'arrête après 2317 tests sur 627 Storage_Error. Le palier de clôture de session (CLAUDE.md, « Validation tiers ») exige run-all-backends, si bien que tous les lots B à I se fermeraient avec ce palier rouge. Le registre (aclida-cli-command.ads:822-823) et les vecteurs internes de Command (aclida-cli-command.ads:685-710) sont des valeurs définies, sans pointeur propriétaire. Les passer en vecteurs formels non bornés ne touche donc ni à l'API ni à la propriété (claude.md:330-353, lot K1).",
    "suggested_fix": "Créer un lot « taille » indépendant, placé en tête : registre et vecteurs internes en SPARK.Containers.Formal.Unbounded_Vectors, Max_* gardés comme capacités prouvables. Gate : suite vss sous ulimit 6 GiB et contrôles KI-037 sur pile de 8 MiB. Garder le protocole de mesure de codex.md:160-165 pour le gate final."
  },
  {
    "id": "C5",
    "severity": "P1",
    "location": "workflow/ki-049-root-ownership/codex.md:170-206",
    "claim": "Lots A à J, tailles « par tranche », bascule atomique finale des clients restants, environ 750 sites.",
    "evidence": "(1) Aucun total : le plan ne peut pas être placé dans docs/plans/2026-11-22-road-to-1.0.0.md. (2) Les 750 sites ne comptent que la création des racines (312 New_Root_Command et 456 New_App, dans 68 fichiers de test ; grep à ce HEAD). Le changement de handle touche aussi environ 2045 occurrences de Argument_Access ou Flag_Access dans tests/src et examples, plus les lectures et les profils de handler (claude.md:365-375). (3) Les gates de C à F omettent le palier standard : suite standard, run_e2e, gmake prove-diff, et tools/prove.sh cli -- -k --mode=flow avec tools/ci/check_prove_flow.sh, que .opencode/ada-lessons-learned.md:277-281 rend obligatoires pour tout changement de spec libs/cli. (4) La « bascule atomique » de codex.md:198-199 sans mécanisme de coexistence défini revient à un big bang sur plus de 2000 sites. (5) Le lot C (pages, Clear récursif, variants, invariants de forme) relève de l'ingénierie de preuve et ne convient pas à un dev Haiku.",
    "suggested_fix": "Nommer le mécanisme de coexistence : les cases étrangères de claude.md:412-417 et 450-454, ou un adaptateur de fixture spécifié. Donner un total par lot. Ajouter le palier standard et le flow gate à chaque gate. Marquer les lots de preuve (B, C) Sonnet/Opus et réserver à Haiku les lots mécaniques (G, H), par lots de 6 à 8 fichiers avec un cliquet grep."
  },
  {
    "id": "C6",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:107-135",
    "claim": "Stockage par pages de branchement fixe (16), indexées par les chiffres du numéro, avec Clear récursif et variant sur le niveau, pour chaque famille.",
    "evidence": "Codex pose lui-même que les numéros sont append-only et denses (« préfixe effectivement construit », codex.md:84-86) : un stockage creux n'apporte donc rien. Les commandes sont des records définis qui n'ont pas besoin de pointeurs (C4). Seuls les arguments classe-large en demandent. Un trie impose un modèle fantôme récursif (unicité du chemin, compteur égal au nombre de cellules), et les trames des Add_* doivent le préserver : c'est la forme la plus chère à prouver. Le spike prouve un tableau inline de pointeurs propriétaires de taille fixe (MAX = 8, partie privée de ki051-roots.ads, boucle de Destroy de ki051-roots.adb). La croissance n'est spikée ni par codex ni par claude.",
    "suggested_fix": "Commandes et options : vecteurs formels non bornés de valeurs. Arguments : table dense de pointeurs propriétaires, agrandie par une boucle de déplacements prouvée. À défaut, un répertoire à deux niveaux de profondeur fixe, dimensionné par la capacité publiée et alloué paresseusement, sans récursion. Faire de la croissance un oracle du spike 2 et garder les pages comme repli."
  },
  {
    "id": "C7",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:29,93-103",
    "claim": "Émetteur strictement croissant à plage finie avec Pre Identity_Available ; un compteur modulaire ne satisfait pas la loi de fraîcheur.",
    "evidence": "Sur le fond, codex a raison. Le spike (mod 2**64 avec Successor qui saute 0, ki051-roots.ads:40-45) ne prouve la distinction que pour deux racines consécutives (ki051-scenario.adb:46-50). Il ne teste ni N racines ni la réinitialisation au même emplacement. Mais le Pre Identity_Available n'est pas déchargeable par un client SPARK : la valeur initiale de Last_Issued est inconnue des clients (ki051-roots.ads:88-90), et codex ne donne ni Initial_Condition ni Post de monotonie. Codex ne dit pas non plus que les deux variantes sont équivalentes pour l'AoRTE : un handle périmé ne pend jamais, l'indice reste borné, seul le sens peut être faux.",
    "suggested_fix": "Spécifier Root_Identity is range 0 .. 2**63 - 1, Initial_Condition => Last_Issued = 0, une Post Last_Issued = Last_Issued'Old + 1 sur Initialize et une Post Identity (Root) <= Last_Issued. Mettre au spike 2 : boucle de N racines, réinitialisation au même emplacement, dernière identité d'un émetteur miniature. Ce point ne demande pas de question humaine."
  },
  {
    "id": "C8",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:48-52",
    "claim": "Destroy a pour Pre Is_Ready ; un second Destroy viole son contrat ; le propriétaire détruit sur chaque sortie après l'initialisation.",
    "evidence": "Avec ce Pre, un nettoyage sur chemin d'exception (codex.md:56-57) doit savoir si Initialize a abouti. Le spike prouve un Destroy total, sans Pre, avec Post not Is_Live and Is_Reclaimed (ki051-roots.ads, Destroy ; ki051-roots.adb, boucles sans garde). Ce n'est pas du code défensif : la libération est inconditionnelle et, sur une racine vide, elle ne fait rien sur des null.",
    "suggested_fix": "Retirer le Pre de Destroy. Garder Pre => Is_Reclaimed (ou Is_Empty) sur Initialize."
  },
  {
    "id": "C9",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:68-78,265-271",
    "claim": "La racine construit ou reçoit en propriété exclusive les providers à état, backends et environnements de traducteur ; question humaine 2 sur le partage d'état mutable entre racines.",
    "evidence": "Le contrat documenté aujourd'hui est celui du propriétaire appelant, avec un accès non propriétaire (root_command.ads:374-382 pour les providers, 418-424 pour les shell backends, 1466-1471 pour le traducteur ; ADR-0037 et ADR-0038). Translator est un Translation_Func, un accès à fonction sans environnement (root_command.ads:2541), si bien que « remplacer un traducteur libère son ancien environnement » invente un objet. D vise l'arbre de déclaration (BRIEF.md:28-31), et la règle « aucun accès public dans l'arbre » ne couvre pas ces objets applicatifs. L'élargissement n'est ni justifié ni spiké. La question 2 présuppose qu'il est acquis.",
    "suggested_fix": "Garder les extensions possédées par l'appelant derrière la frontière ADR-0042 (claude.md:91-95). Si l'auteur veut les faire posséder par la racine, poser d'abord cette question (propriété racine ou appelant), avec son coût. Le partage d'état ne devient une question qu'ensuite."
  },
  {
    "id": "C10",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:259-264",
    "claim": "Question humaine 1 : création de racines depuis plusieurs tâches en 1.0.0.",
    "evidence": "Ce n'est pas un vrai choix pour 1.0.0. Le framework est déjà mono-exécution à l'échelle du processus : un drapeau global « run in progress » vaut pour n'importe quelle racine (requirements/llr/llr_1_cmd.yaml:418-436), un seam I18n global est activé par Run (root_command.ads:1466-1467), et Current_Root est un alias de processus (root_command.adb:1183). Deux Run concurrents seraient déjà rejetés comme imbriqués. Les références de frameworks citées (codex.md:262-264) ne tranchent rien, ce que codex concède.",
    "suggested_fix": "Transformer la question en contrainte documentée (« déclaration et Run depuis une seule tâche en 1.0.0 »), avec un émetteur séquentiel. La sûreté multi-tâche du framework entier relève d'un sujet post-1.0.0 distinct."
  },
  {
    "id": "C11",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:62-63,87",
    "claim": "Contains vérifie un « type de cellule compatible » et chaque générique retourne sa propre capacité.",
    "evidence": "Aucun modèle n'est donné pour une hiérarchie ouverte. Chaque instance des génériques typés (aclida-cli-types-constrained-*.ads) ajoute une extension de tag. Le spike n'a qu'une énumération fermée (Slot_Kind dans ki051-roots.ads). claude.md:318-326 nomme deux formes prouvables, un modèle d'élément fantôme ou une clé de genre par instance, et les renvoie au spike 2 (R2).",
    "suggested_fix": "Écrire les deux formes candidates, en faire un oracle du spike 2, et mettre le risque dans la section 8."
  },
  {
    "id": "C12",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:210-214",
    "claim": "Placer T3-13 (validateurs) avant le lot E, et la livraison après 2b.",
    "evidence": "T3-13 rend les validateurs prouvables alors qu'ils lisent par Argument_Access (accès général). Le lot E les repasse aux capacités, si bien que les validateurs seraient prouvés deux fois (claude.md:461-463). Le palier vss reste rouge jusqu'à la livraison (C4). La place de 2b dans l'ordre est un arbitrage légitime : les deux lots touchent le profil de Run et ses sinks (root_command.ads:1854-1858, 1884 ; SYNTHESIS.md:24).",
    "suggested_fix": "Lot taille tout de suite. Lots de propriété et de handles avant T3-13. Présenter l'ordre relatif avec 2b à l'humain, avec le coût de rebase de chaque sens (68 fichiers de test d'un côté, sites de présentation de l'autre)."
  },
  {
    "id": "C13",
    "severity": "P2",
    "location": "workflow/ki-049-root-ownership/codex.md:220-245",
    "claim": "Protocole GNATprove proposé ; « aucune exécution ; la faisabilité … reste ouverte ».",
    "evidence": "Le spike existe et répond déjà à une partie du protocole. Confirmé : contrôle de fuite en fin de portée à travers la vue limited private, quand la partie privée est en SPARK (ki051-scenario.adb:9-10 prouvé ; témoin gnatprove-negative-standard.txt:4). Confirmé aussi : précondition non prouvée après Destroy (:10), handle d'une autre racine (:15), arbre de règle abandonné (:21), capture avant extension puis lecture après grâce aux trames sur les modèles fantômes, 'Old sur une fonction fantôme d'une racine limitée, Destroy récursif avec Decreases => Size (ki051-conditions.ads:78). Non couvert : réemploi d'un propriétaire déplacé, oubli de libérer un fils dans Destroy, réinitialisation au même emplacement, destruction dans les deux ordres, dernière identité, croissance, hiérarchie ouverte, contexte et handler par accès à sous-programme, uxstring (C3).",
    "suggested_fix": "Réécrire la section 7 en écart par rapport au spike : ce qui est acquis, ce qui reste à faire (le spike 2). Préciser que si la partie privée de la racine passe en Off, le client a besoin de l'annotation Ownership/Needs_Reclamation."
  },
  {
    "id": "C14",
    "severity": "P3",
    "location": "workflow/ki-049-root-ownership/codex.md:1-4",
    "claim": "Titre « KI-049 du brief » ; utiliser le slug root-ownership « en attendant un identifiant libre ».",
    "evidence": "BRIEF.md:3-4 fixe l'identifiant à KI-051.",
    "suggested_fix": "Renommer en KI-051 et retirer l'item « ID libre » du lot A."
  },
  {
    "id": "C15",
    "severity": "P3",
    "location": "workflow/ki-049-root-ownership/codex.md:29-49",
    "claim": "Prédicats Is_Empty, Is_Ready et Is_Live ; Contains.",
    "evidence": "Run exige Is_Live (codex.md:46) alors qu'Initialize garantit Is_Ready (codex.md:30) : leur relation n'est pas dite. L'étude ne dit pas non plus si Contains est fantôme. S'il est public, il invite des gardes défensives côté utilisateur (claude.md H3 recommande fantôme).",
    "suggested_fix": "Ne garder qu'un prédicat de vie. Déclarer Contains, Identity_Of et Index_Of en Ghost."
  },
  {
    "id": "C16",
    "severity": "P3",
    "location": "workflow/ki-049-root-ownership/codex.md:78,112,213",
    "claim": "Citations : invariant parent avant fils à aclida-cli-command.ads:848 ; hooks à root_command.ads:321 ; « le split n'est pas propriétaire des handles CLI » à SYNTHESIS.md:24.",
    "evidence": "La ligne 848 est un commentaire. Is_Tree se trouve aux lignes 850-855. La ligne 321 est un paramètre Hook_Point. SYNTHESIS.md:24 dit que cli expose publiquement des types de style et de terminal, ce qui ne soutient pas l'affirmation sur les handles. Les autres citations vérifiées sont exactes : arguments.adb:614, arguments.ads:154 et 193, root_command.ads:127-128, 1845, 1862, 1884, 2276, 2413 et 2541, root_command.adb:1479, internal.adb:10-18, ADR-0015:43, llr_1_cmd.yaml:418, captured_run_tests.adb:3376 et 441, clap command.rs:101 et 527, click core.py:1622 et 1630, cobra command.go:1342.",
    "suggested_fix": "Corriger les trois renvois."
  }
]
```

## Points où codex.md et claude.md divergent

| # | Sujet | codex.md | claude.md | Qui a raison, avec la preuve |
|---|---|---|---|---|
| 1 | Vue de lecture du handler | Execution_Context porte la vue des cellules (:87) | paramètre `Values` en in, distinct du contexte (:202-218) | **claude** : SPARK refuse un observateur comme composant (C1) |
| 2 | Transport des captures jusqu'au handler | problème identifié, environnement typé et Pre de dispatch (:89) | silencieux : le handle vit implicitement dans une variable de bibliothèque | **codex** sur le diagnostic (ADR-0042 M3, « no package-level state ») ; solution ouverte des deux côtés (C2) |
| 3 | Identité | croissante bornée, Pre `Identity_Available`, modulaire refusé (:93-103) | `mod 2**64` avec saut de 0, risque R7 (:245-257) | **codex** sur la fraîcheur, que le spike ne prouve que pour deux racines ; à compléter par Initial_Condition et une Post de monotonie. AoRTE identique dans les deux cas (C7) |
| 4 | Pre de Destroy | `Is_Ready` (:49) | aucun Pre, Destroy total (:124-125) | **claude** : prouvé par le spike, nettoyage d'exception plus simple (C8) |
| 5 | Stockage des cellules | pages 16-aires creuses, Clear récursif (:121-135) | vecteurs formels non bornés pour les commandes, table de pointeurs pour les arguments (:279-284, 330-342) | **claude**, plus simple sur des numéros denses ; la croissance d'une table de pointeurs n'est spikée nulle part, car le spike utilise des tableaux inline fixes (C6) |
| 6 | Place du correctif de taille | lot J, en dernier | K1, en premier, sans changement d'API (:401-404) | **claude** : la suite vss est en OOM, le palier de session est rouge (BRIEF.md:17-21) (C4) |
| 7 | Déclaration des arguments | descriptif-valeur puis `Add_Flag (Root, Parent, Spec, Flag)` (forme clap) | `Add_*` en place avec les paramètres des fabriques actuelles (forme cobra/click), `Insert` de valeur en interne | les deux sont sûrs. La majorité des frameworks fait comme **claude** (claude.md:194-197), avec moins de churn. Codex doit inventorier les accès transitifs (Category_Access, accès à constante, sans danger). Choix humain H2 |
| 8 | Forme de Run | procédure avec `Code : out` (:45) | fonction `Side_Effects` (:143-151) | à égalité. Side_Effects ne contraint que le code SPARK (les tests sont Off) et évite de toucher les 31 exemples. À confirmer dans le spike 2 avant de choisir |
| 9 | Extensions (providers, backends, traducteur) | possédées ou instanciées par la racine (:68-78) | référencées sans possession, comme aujourd'hui (:91-95) | **claude** : contrat documenté root_command.ads:374-382, ADR-0037/0038, périmètre de D (C9) |
| 10 | Test du Run imbriqué (`Nested_App`) | seconde racine limitée de fixture au niveau bibliothèque (:201-206) | « Nested_App passe dans la portée du test » (:433) | **codex** : `Command_Handler` est un accès nommé de niveau bibliothèque, donc un handler ne peut pas atteindre une racine locale à un test sans `Unrestricted_Access` |
| 11 | Ordre dans le plan | après 2b, T3-13 avant E (:210-214) | K1 tout de suite, K0 à K8 avant T3-13 et 2b (:475) | **claude** pour K1 et T3-13 (les validateurs seraient sinon prouvés deux fois) ; l'ordre relatif avec 2b est à trancher par l'humain (C12) |
| 12 | uxstring | ignoré ; l'oracle exige la preuve (:236) | R1 et H7 : GNAT BUG prouvé par les sondes | **claude** (gnatprove-level2-uxstring.txt:4) (C3) |
| 13 | Preuve d'absence de fuite à l'exécution | octets et blocs vivants par cycle, en plus du RSS (:160-165) | pic RSS seul (:403, 435) | **codex** : l'allocateur garde des pages, le RSS ne prouve rien |
| 14 | Épuisement du tas et fabrique partielle | risque nommé, propriétaire temporaire (:253-255) | absent | **codex** : SPARK suppose que l'allocation réussit, donc Storage_Error reste hors AoRTE |
| 15 | Coexistence pendant la migration | unités internes parallèles puis bascule atomique (:172, 198) | cases étrangères de K3 à K7, supprimées en K8 (:412-417, 450-454) | **claude**, plus concret et découpable. Les cases étrangères réintroduisent pendant la migration un accès public non possédé, ce qui est acceptable si K8 les supprime et si un cliquet grep le vérifie |
| 16 | Contrôle de fuite côté client | « vérifier à travers la vue privée » (:55-56) | « annotation Ownership inutile » (:283-284) | les deux, avec une condition : c'est vrai **seulement** si la partie privée de la racine est en SPARK, comme dans le spike. Si elle passe en Off, l'annotation devient nécessaire |
| 17 | Faiblesses propres à claude.md, relevées en passant | — | (H5a) « table qui grandit » non spikée ; `tools/prove.sh:198` présenté comme gate « standard-only » alors que c'est le défaut de `STRING_TYPE` ; ligne 10 du tableau ; ligne 2 | à corriger dans la synthèse, pas dans codex.md |

## Synthèse

1. Codex respecte D et ADR-0015 : racine limitée, capacités opaques (incarnation, numéro), aucun accès public.
2. Ses citations de code sont exactes, à trois renvois imprécis près (C16) ; ses chiffres concordent avec le BRIEF.
3. Il est meilleur que claude.md sur la fraîcheur de l'identité, le transport des captures, le test Nested_App, la preuve de non-fuite par blocs vivants et le tas épuisable.
4. Bloquant : un contexte porteur de vue n'est pas réalisable en SPARK. Il faut adopter le paramètre `Values` séparé (C1).
5. Bloquant : le crash GNATprove sous uxstring prouvé par le spike est absent. L'oracle doit se limiter à standard, wide_wide_string et vss (C3).
6. Bloquant : la taille arrive en dernier. Un lot de taille en tête, sans API, rétablit le palier vss (C4).
7. Bloquant : migration sans total, sans palier standard ni flow gate, sous-comptée (750 contre plus de 2000 sites) et terminée en big bang (C5).
8. À simplifier : les pages 16-aires sont surdimensionnées pour des numéros denses. La croissance d'une table de pointeurs reste à spiker, chez codex comme chez claude (C6).
9. Les deux questions humaines sont mal posées. La concurrence est déjà exclue par l'état global de Run et devient une contrainte. Le partage d'extensions présuppose une propriété des extensions que D n'exige pas (C9, C10).
10. Prochaine étape : un spike 2 commun, avec ces oracles : croissance, N racines et réinitialisation, hiérarchie ouverte, handler par accès à sous-programme avec ses captures, Run en Side_Effects. La synthèse fusionne ensuite les deux études selon le tableau ci-dessus.
