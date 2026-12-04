# utf8-u3 — questions (ajout seul)

## Q-U3-1 — 2026-12-04 — orchestrateur U3 — portée des getters « valeur brute »

**Projet / lot.** Aclida (framework CLI Ada/SPARK), chantier « un seul type chaîne UTF-8 » (ADR-0045), sous-lot U3
« ingress et octets bruts partout » : chaque valeur d'argument reçue de argv ou de l'environnement doit pouvoir être
relue telle que reçue (octets bruts), à côté du texte UTF-8 où les octets invalides sont remplacés par U+FFFD.

**Aujourd'hui.** Seul le type chaîne contrainte a les getters bruts : `Get_Raw_Value (Arg)` et
`Get_Raw_Value_At (Arg, Index)` (`aclida-cli-types-constrained-strings.ads:919,927`). Exemple : `prog --name=`
suivi des octets `C3 28` → `Get_Value` = `"�("` (texte), `Get_Raw_Value` = octets `C3 28`. Pour un entier
`--count=001`, aucun getter brut : on n'obtient que `1`.

**Déjà décidé (ne se rouvre pas).** ADR-0045 §4 et décision A5 (« octets bruts pour argv et valeurs issues de
l'environnement ») : en U3 on ajoute `Get_Raw_Value` / `Get_Raw_Value_At` sur **chaque** générique typé (entiers,
modulaires, flottants, virgule fixe, énumérations, booléens par héritage) et `Get_Raw_Value (Arg : Argument_Access)`
sur l'argument simple. Le brut garde l'orthographe reçue (`--count=001` → brut `001`, valeur `1`).

**Reste à trancher : trois getters non nommés par l'ADR.**
1. Un pluriel `Get_Raw_Values` (miroir de `Get_Values`, qui rend un vecteur de textes). Il rendrait un vecteur
   d'octets natifs (`Aclida.CLI.Native_Vectors.Vector`, le type déjà public utilisé par `Run (Root, Argv)`).
2. Des miroirs sur les getters de `Extended_Option` (`aclida-cli-command-options.ads:393-401`, accès par
   enregistrement d'option).
3. Un miroir sur `Option_Result.Get_Value` du contexte (`aclida-cli-context.ads:446`) : lecture « par niveau » de
   l'historique des occurrences d'une option dans les commandes parentes, documentée dans le guide
   (`api-command.md:409-411`).

**Options.**
- **A (recommandée) — handles seulement.** U3 livre uniquement les getters décidés (singulier + indexé). Pluriel : on
  boucle `for I in 1 .. Value_Count (Arg) loop … Get_Raw_Value_At (Arg, I)`. Conséquence : un handler qui lit une
  occurrence historique d'un parent via le contexte (`Option_Result`) n'a que le texte. API publique : +2 fonctions
  par générique typé, +1 sur l'argument simple. Coût U3 : ~1,5 j. Réversible : ajouter un getter plus tard ne casse
  rien.
- **B — tout miroir.** A + `Get_Raw_Values` + miroirs `Extended_Option` + `Option_Result`. Il faut alors conserver
  la provenance brute dans chaque occurrence enregistrée du contexte (sinon la lecture par le handle final peut rendre
  une autre occurrence). API publique : ~+12 fonctions supplémentaires. Coût : +1,5 à 2 j, plus de surface à prouver.
  Réversible difficilement (surface publique à maintenir avant 1.0.0).
- **C — A + pluriel seulement.** A + `Get_Raw_Values` rendant `Native_Vectors.Vector`. +0,3 j. Copie de vecteur, pas
  de besoin mesuré.

**Pratique des références.** clap : getters bruts sur les correspondances (`get_raw`, itérateur) ; picocli :
`originalStringValues` ; click : chaînes Python seulement ; commander/cliffy : `rawArgs` global. Pas de majorité pour
un vecteur pluriel d'octets ni pour un accès brut par niveau.

**Avis second modèle (Codex Astra, indépendant).** « Keep the approved handle getters… Value_Count +
Get_Raw_Value_At… avoids a vector copy and a new public signature… recommend limiting U3 mirrors to handles. »

**Sans réponse.** Le travail continue sur l'option A (seule la partie décidée est codée) ; B ou C s'ajoutent ensuite
sans rien casser.

A1 — 2026-12-04 — humain (relayé par le parent 49ac91b2) : **B — tous les miroirs.** En U3 : getters décidés
(singulier + indexé sur chaque générique typé, `Get_Raw_Value` sur l'argument simple) + `Get_Raw_Values` pluriel
(`Native_Vectors.Vector`) + miroirs bruts des getters `Extended_Option` + miroir brut sur `Option_Result` (provenance
brute conservée dans chaque occurrence enregistrée du contexte ; la lecture rend l'occurrence exacte). Tous prouvés
comme les autres getters bruts. Si une signature précise soulève un vrai choix non trivial (type de retour, sémantique
d'index), le remonter avant de coder cette partie. Traçabilité : l'amendement ADR §4 (règle du brut par position,
option C d'A-U2-7) est accepté comme application d'une décision existante ; l'ajout de B dans l'ADR §4 se fait au
sous-lot E avec `meta.decision` A1. Dépassement d'estimation noté par le parent, pas de blocage.

Q-U3-A1 — 2026-12-04 — sub-lot A (seam + env readers) — **valeur d'environnement au-delà de `Argv_Limit`**.

Projet : Aclida, lot U3 (ingress brut), sous-lot A : les huit lecteurs `String_Types.Environment` de `libs/cli/src`
passent par le nouveau seam privé `Aclida.OS_Ingress` (commits `d7798c77`, `70a62e0b`, argv déjà fait).

But du sous-lot : chaque valeur d'environnement arrive en octets bruts (`Aclida.OS_Ingress.Environment_Raw`), son
texte est `Algorithm R` de ces octets, et le lecteur ne doit plus passer par anystrings.

Comportement actuel : `String_Types.Environment.Get_Env` renvoie déjà le texte remplacé (anystrings,
`Replace_Ill_Formed`) ; `Aclida.CLI.Environment.Read` (`aclida-cli-environment.adb`) ne contrôle aucune longueur.

Pourquoi bloqué : le texte passe par `Aclida.UTF_8.Substitution.To_Well_Formed`, dont la précondition exige
`Length <= MAX_INPUT_LENGTH`. Pour une valeur d'environnement, la longueur est une donnée externe : le preuve ne peut
pas la garantir sans garde. Or la règle existante (`aclida-cli-ingress.ads`, A-U2-5) dit qu'une valeur de
l'environnement dont la longueur dépasse `Argv_Limit` est **rejetée** avec `Oversized_Message`, mais le rejet n'est
émis aujourd'hui que pour argv (`Run_Ingress` → `Ingress_Rejection.Reject_Oversized`) et pour les valeurs typées
(`Validation_Failure`). `Read` n'a pas de canal de diagnostic ni de code de sortie. Il n'existe donc aucune règle
d'émission pour un lecteur d'environnement.

Exemple : `ACLIDA_X` = 1 000 000 octets (sur Linux la limite réelle est 128 KiB par chaîne, donc inatteignable en
pratique, mais la précondition doit quand même être prouvée). Aujourd'hui : la valeur passe telle quelle, puis une
valeur typée la rejette. Après le seam sans règle : impossible d'écrire `Read` sans garde ou sans `Assume`.

Options.
- **A (recommandée) — variante `Oversized` dans `Env_Reading`.** `Read` renvoie `Source => Oversized` au-delà de
  `Argv_Limit` (sans texte). Chaque appelant émet `Oversized_Message` par `Ingress_Rejection` (code d'usage, comme argv),
  ou traite la valeur comme rejetée. Coût : 8 sites + tests, un cas de plus dans `Env_Reading`. Réversible.
- **B — rejet central dans `Read`.** `Read` remonte un `Result` d'erreur avec `Oversized_Message`. Coût : changement
  de signature de `Read` et de ses appelants ; aucun site n'a de canal d'erreur propre. Plus invasif que A.
- **C — borne par l'OS.** Déclarer la précondition `Environment_Raw` sur la longueur, en s'appuyant sur les limites
  système (128 KiB Linux, 32767 caractères Windows). Non prouvable (donnée externe) : supposerait une précondition non
  vérifiée, interdit par ADR-0003 (`pragma Assume`). Je ne le recommande pas.

Effet si pas de réponse : les huit lecteurs d'environnement restent sur anystrings ; `String_Types.Environment` reste
dans `libs/cli/src` ; sous-lot A incomplet. Le seam, son POSIX body, la sélection par `ALIRE_HOST_OS`, le passage
argv de `Run` et les tests (142 tests communs, cli 3017 et suites suivantes sans échec dans `gmake test`) restent
valides et committés.
