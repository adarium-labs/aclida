# U3w W3 — conception du corps Windows d'Aclida.OS_Ingress (phase 1, sans code)

Statut : proposition pour revue aveugle. Aucun fichier Ada modifié. Fichiers non touchés : requirements/llr/llr_8_parse.yaml,
carte de migration, docs/adr/0045-utf8-string-type.md (autre codeur en cours). Base : 42131b1b.

Faits d'entrée (cités) :
- Spec privée : `libs/common/src/aclida-os_ingress.ads` (header l.27-32 : « the Windows body (lot U3w) … the same specification
  holds » ; `Read_Environment` l.72 ; `Argument_*` l.77-end).
- Corps POSIX : `libs/common/src/posix/aclida-os_ingress.adb:30` (`SPARK_Mode => Off`) ; lecture env = `__gnat_getenv` +
  `memcpy` (imports l.37-42, `Read_Environment` l.44-65), arguments = `Ada.Command_Line` (l.67-97).
- Sélection : `libs/common/aclida_common.gpr:7-17` (`ALIRE_HOST_OS=windows` → Source_Dirs `src/windows`, sinon `src/posix`).
- Découpeur : `aclida-os_ingress_splitting.ads` (Program_End, Total_Units, Argument_Count, Split ; seule Pre commune
  `Line'First = 1`) ; `aclida-os_ingress_bounds.ads` (Is_Bounded, Lemma_*) ; corps `…splitting.adb:106-165`.
- Substitution : `aclida-utf_8-substitution.ads:36` `MAX_INPUT_LENGTH = Natural'Last / 3`.
- W1 (existe) : `aclida-utf_8-wtf_8.ads` (Is_WTF_8 l.33, To_UTF_16 l.55, From_UTF_16 l.61) ; `aclida-utf_16_walk.ads`
  (Unit_At, Is_Pair, Units_Of_Step, Octets_Of_Step, Scalar_Of_Step, Scalar_Count, Octets_Before, Text) ;
  `aclida-utf_8_wtf8_steps.ads` (Width l.44, Code_Point l.65, Is_Surrogate_Triplet l.34).
- Snapshot env : `aclida-os_ingress_value.ads` : `type Environment_Value is record Present; Raw : Unbounded_String`
  (partie privée, l.71-74) ; Text/Octets_Before via Algorithm R (`aclida-os_ingress_decoding.ads` l.64-98).
- Décisions : ADR-0045 §4.1 (`docs/adr/0045-utf8-string-type.md`, non relu ici : cité par `notes.md` Faits 1) ; O-U3w-2/3/5,
  A-U3w-3 (= B : itération écrite maintenant), A-U3w-8 (apostrophes) dans `questions.md`.

## 1. Découpage en unités

- **`src/posix/` (inchangé)** : corps Off actuel. Non modifié en W3 sauf la représentation du snapshot (§3, §4).
- **`src/windows/aclida-os_ingress.adb`** : nouveau corps, `SPARK_Mode => Off`, SEUL endroit avec des bindings Win32.
  Il contient :
  1. bindings (`pragma Import (Stdcall, …)`, DWORD = `Interfaces.Unsigned_32`, LPWSTR/LPCWSTR = `System.Address`) :
     `GetCommandLineW`, `GetEnvironmentVariableW`, `GetEnvironmentStringsW`, `FreeEnvironmentStringsW` (les 4 de
     llr_17 stmt 3/5/6) **plus deux bindings non listés au plan** : `SetLastError` / `GetLastError` (présent-vide vs
     ERROR_ENVVAR_NOT_FOUND, §4) et `lstrlenW` (longueur NUL-terminée de la ligne de commande, §2). À inscrire dans
     boundaries.md (B-OS-4) ; signalé au parent.
  2. copie des unités : lecture unité à unité (`Wide_Character`) depuis l'adresse, Off.
  3. corps des `Argument_*` et de `Read_Environment` ; routine d'itération (§5).
- **Commun (SPARK, `src/`, compilé sur tous les hôtes)** : tout ce qui n'a pas d'OS :
  - `Is_Accepted_Name (Name : String) return Boolean` = non vide ∧ `Is_WTF_8 (Name)` ∧ aucun octet NUL ∧ aucun `=`
    (O-U3w-5). Expression pure, prouvable, testable sous Linux.
  - constructeur snapshot depuis les octets WTF-8 (`Of_WTF_8`, §3) ; fonctions texte/bornes de la variante WTF-8.
  - analyse d'une entrée du bloc d'environnement `=C:=…` / `Name=Value` (§5) : fonction pure sur `Wide_String`.
  - lemmes d'équivalence WTF-8 ↔ UTF-16 (§3, risque R6).
- **Ce qui reste hors SPARK** : seulement les appels Win32 et les copies mémoire. Le corps Off ne contient aucune
  décision de format (grammaire, validité de nom, interprétation de `=`) : elle est appelée depuis le commun.

## 2. Arguments

Obtention de N dans la partie Off :
1. `P := GetCommandLineW` (pointeur possédé par le processus, jamais libéré).
2. `N := lstrlenW (P)` (NUL-terminée par l'OS).
3. Déclaration `Line : Wide_String (1 .. N)` (Off) remplie unité à unité depuis P. Donc `Line'First = 1` **par construction**.

Deux passes, sans garde :
```
Table : constant Argument_Table := Build (Line);   --  Off, package-level
type Argument_Table (Count, Total : Natural) is record
   Units   : Wide_String (1 .. Total);
   Starts  : Natural_Array (1 .. Count);
   Lengths : Natural_Array (1 .. Count);
end record;
function Build (Line : Wide_String) return Argument_Table is
   --  Total = Total_Units (Line), Count = Argument_Count (Line) : deux appels SPARK, dans les discriminants.
begin
   return T : Argument_Table (Argument_Count (Line), Total_Units (Line)) do
      Split (Line, T.Units, T.Starts, T.Lengths);
   end return;
end Build;
```
- `Split` Pre : `Line'First = 1` (par déclaration) ; `Units'Last = Total_Units (Line)` (par le discriminant) ;
  `Starts'Last = Argument_Count (Line)` (par le discriminant) ; `Lengths'Last = Starts'Last` (même discriminant). Rien de
  plus à établir ; **aucune garde**.
- `Post` de Split (`Is_Bounded (Starts, Lengths, Units'Last)`) fournit les bornes de chaque argument ; `Argument_Raw (I)`
  = `From_UTF_16 (Units (Starts (I) + 1 .. Starts (I) + Lengths (I)))` (Pre de From_UTF_16 : `Units'Length <=
  Natural'Last / 3`, premisse OS, §7 R2).
- Premisses non syntaxiques, toutes sur le contrat OS, trusted et inscrites dans B-OS-3 : N ≤ 32 767 (limite
  documentée de CreateProcess, donc de la ligne), valeur d'environnement ≤ 32 767 unités. Aucune ne se teste par un
  `if`.
- `Argument_Count` (spec) = `Table.Count` ; `Argument_Length (I)` = `Argument_Raw (I)'Length`.
- Aucun `Unbounded_String` : tableaux de taille exacte, discriminants.

## 3. Snapshot à provenance (O-U3w-2)

Décision de conception à appliquer : le texte d'un Windows est décodé DIRECTEMENT depuis UTF-16 (1 U+FFFD par surrogate
isolée), jamais par Algorithm R sur les octets WTF-8.

- **Arguments** : la provenance est portée par le tableau d'unités lui-même. Les fonctions texte/bornes du corps Windows
  appellent le parcours UTF-16 de W1 (`Aclida.UTF_16_Walk`) sur le tranche `Units (…)`. Aucune donnée supplémentaire.
- **Environnement** : le snapshot ne stocke que des octets (`Raw`). La provenance est un booléen fixé par le
  constructeur : `Of_Octets` (POSIX, Algorithm R, comportement actuel) ou `Of_WTF_8` (Windows, Pre `Is_WTF_8 (Raw)`,
  fourni par `From_UTF_16` Post). Texte et bornes Windows = parcours WTF-8 (`Aclida.UTF_8_WTF8_Steps` : chaque triplet
  surrogate = 1 scalaire U+FFFD, chaque séquence valide = son scalaire). **Lemme à prouver (W3)** : pour
  `Raw = From_UTF_16 (U)`, le parcours WTF-8 donne le même nombre de scalaires et les mêmes décalages d'octets que le
  parcours UTF-16 de U (induction : une paire = 4 octets = 1 scalaire ; une unité isolée = 3 octets = 1 U+FFFD).
- **Où vit la provenance** : dans le type (booléen du snapshot pour l'environnement) et dans le corps (quelle fonction
  est appelée). Jamais déduite du contenu : un octet `ED A0 80` POSIX reste 3 U+FFFD.
- **API publique** : aucun changement. `Aclida.UTF_8.WTF_8` (W1) est déjà la surface publique attendue ; `Of_WTF_8` est
  privé.

## 4. Lecture d'une variable (O-U3w-5)

1. `Is_Accepted_Name (Name)` faux → `Present => False`, **sans appel OS** (commun SPARK).
2. Sinon `Units := To_UTF_16 (Name)` ; tampon NUL-terminé `Wide_String (0 .. 32767)` (32 768 unités, une seule lecture).
3. `SetLastError (0)` ; `Ret := GetEnvironmentVariableW (name, buffer, 32768)` ; puis :
   - `Ret = 0` et `GetLastError = 0` → **présent, valeur vide** (distinct de l'absent) ;
   - `Ret = 0` et `GetLastError = ERROR_ENVVAR_NOT_FOUND (203)` → absent ;
   - `1 ≤ Ret ≤ 32 767` → présent, unités `buffer (0 .. Ret-1)` → `From_UTF_16` → `Of_WTF_8` ;
   - autre valeur → premisse OS violée (B-OS-4), pas de garde.
4. POSIX inchangé (son NUL tronque : écart documenté dans B-OS-2 déjà existant, O-U3w-5).

Le `SetLastError (0)` est nécessaire : sans lui, un succès avec valeur vide peut laisser une erreur antérieure. C'est
le seul point où le code Windows dépend d'un état global de thread (documenté).

## 5. Itération interne de l'environnement (A-U3w-3 = B : écrit maintenant)

Entrées du bloc : `GetEnvironmentStringsW` rend un bloc de chaînes `name=value` NUL-terminées, fin = chaîne vide ; il
contient des entrées `=C:=C:\dir` (variables cachées, nom commençant par `=`). Analyse commune : sauter le premier `=`,
le nom va jusqu'au second `=` (index ≥ 2) ; absence de second `=` = premisse OS violée. La routine ne retourne que les
entrées analysées ; le nom `=C:` est donc représentable (il a un `=` en tête : il n'est pas un nom acceptable par
`Is_Accepted_Name`, ce qui est cohérent, car non lisible par nom).

Trois formes possibles (aucune retenue) :

| Forme | Description | Avantages | Coûts |
|---|---|---|---|
| F1 visiteur générique | `generic with procedure Visit (Name, Value : String)` instanciée par le corps Off ; `Free` dans un bloc `begin … exception when others => Free; raise;` | libération structurelle sur tout chemin ; pas d'état exposé ; un seul point de sortie | générique dans un corps Off ; `exception` sans traitement (règle « pas d'exceptions pour le contrôle » : propagation seulement) |
| F2 curseur limité | `type Env_Cursor is limited private` ; `Open`, `Next`, `Current`, `Close` (Pre `Is_Open`) | le consommateur contrôle le rythme | `Close` manuel : oubli possible, la garantie de libération repose sur le discipline appelant |
| F3 tableau copié | Off copie tout le bloc dans un tableau `Entry_Array` borné | aucune callback, aucun état | bornes inventées (nombre d'entrées non borné par l'OS) ; mémoire proportionnelle à l'environnement |

Libération : `FreeEnvironmentStringsW` appelé sur tout chemin (F1 : sortie normale et propagation ; F2 : `Close` ;
F3 : après la copie). Testable : sous Windows, compter les entrées du bloc vs. `GetEnvironmentVariableW` nom par nom ;
sous Linux, F1 peut être testée par un corps POSIX équivalent (`environ` lu via `pragma Import (C, environ)`, même
contrat : entrée = `name=value`, sans entrées `=`), ce qui permet un test AUnit commun à F1 seul. Le corps POSIX n'est
pas requis pour W3 ; à décider après la revue (A-U3w-3 impose la routine et son test CI, pas la forme).

## 6. Exigences, boundaries, tests, compilation

**Exigences à promouvoir** (ids backlog → cibles ; les ids traçés sont attribués à la promotion, README § Backlog) :
- `llr_17_env_backlog` stmt 2 (noms) → LLR traçée ; stmt 3 (lecture unique 32 767 + terminateur) ; stmt 4 (présent-vide) ;
  stmt 5 (itération) ; stmt 6 (libération sur tout chemin). Cible : `Aclida.OS_Ingress` + commun.
- `llr_17_env_backlog` stmt 1 (partie Windows de l'ingress) : promouvoir après W2/W3, implémentée par
  `Aclida.OS_Ingress`, `Aclida.UTF_8.WTF_8`.
- `llr_8_parse_backlog` desc 1-3 (argv Windows : copie, deux passes, grammaire) : **attendre le rebase** sur le
  codeur qui modifie `llr_8_parse.yaml` (apostrophes, A-U3w-8).
- `hlr_2_cli_parsing_backlog` 1 et `hlr_6_cli_env_config_backlog` 1 : promouvoir avec les LLR ci-dessus.
- `llr_17_env_backlog` stmt 7 (NO_COLOR) : W3b, pas W3.

**Entrées `docs/proof/boundaries.md`** (même commit que le corps Off, règle l.10) :
- `B-OS-3` : corps Windows de `Aclida.OS_Ingress`, argument. Why Off : bindings `GetCommandLineW` / `lstrlenW`.
  Premisses trusted : N ≤ 32 767 ; la ligne est un tableau d'unités UTF-16 bien rangé ; Pre de From_UTF_16 satisfaite
  par cette borne. Not claimed : que la ligne est celle que Windows a passée à CreateProcess.
- `B-OS-4` : bindings environnement (`GetEnvironmentVariableW`, `GetEnvironmentStringsW`,
  `FreeEnvironmentStringsW`, `SetLastError`, `GetLastError`). Premisses : valeur ≤ 32 767 unités ; retour 0 + erreur 0 =
  présent vide ; bloc terminé par chaîne vide ; entrées `name=value` (`=` en tête = variable cachée). Not claimed : la
  correction de ces fonctions, testée en CI (W4/W5), pas prouvée.
- `B-OS-2` (correction de la dérive, l.226-243) : `Ada.Environment_Variables` → `__gnat_getenv` + `memcpy` (corps réel
  posix l.45-62) ; `Ada.Command_Line` inchangé ; ajouter le champ **Evidence** (manque) ; « Owner » → « Owner ADR » ;
  fixer la ligne 30 (confirmée) et la mention « Argument_* et Read_Environment » (l.231-232) selon la spec.

**Tests AUnit** (`libs/common/tests/src/aclida-os_ingress_tests.adb`, 13 routines POSIX existantes) :
- sous Linux (tous hôtes) : `Is_Accepted_Name` (vide, non WTF-8, NUL, `=`, valide) ; `Of_WTF_8` puis texte/bornes
  (surrogate isolée → 1 U+FFFD, paire → 1 scalaire) ; lemme WTF-8/UTF-16 sur vecteurs ; parse `=C:=…` et `Name=Value` ;
  Split sur les 20 vecteurs mesurés (`win-probe/`, déjà pris par W2) ;
- sous Windows (CI, W4/W5) : `Argument_*` et `Read_Environment` contre le harnais (9 vecteurs), présent-vide,
  absent, bloc d'environnement (entrées `=C:`), libération (appel répété sans fuite visible) ;
- aucun test AUnit n'appelle le corps Windows sous Linux : il n'est pas compilé sur Linux à l'exécution.

**Compilation / preuve sous Linux, sans édition de liens** (à valider en phase 2, pas exécuté ici) :
```
cd libs/common && flock /tmp/aclida-heavy.lock env ALIRE_HOST_OS=windows alr exec -- gprbuild -P aclida_common.gpr -c -j2
flock /tmp/aclida-heavy.lock env ALIRE_HOST_OS=windows tools/prove.sh common   # à confirmer (usage de tools/prove.sh)
```
`-c` = compilation sans liaison ; le corps Windows est alors compilé (Off, donc sans prouver) et les unités SPARK
communes prouvées sous la sélection Windows.

## 7. Risques et points ouverts

- **R1 (bloquant de forme)** : `Environment_Value` contient un `Unbounded_String` (`aclida-os_ingress_value.ads` l.73, partie
  privée). La règle permanente interdit `Ada.Strings.Unbounded` pour stocker des données (seule exception : UTF_8_Storage).
  Le constructeur Windows ne peut pas le conserver. Voir QUESTION.
- **R2** : premisses 32 767 et Pre de From_UTF_16 (`Natural'Last / 3`) — trusted, inscrites B-OS-3/4. Pas de garde écrite.
- **R3** : `Read_Environment` devient fonction si le snapshot est contraint par discriminant (dépend de R1).
- **R4** : `SetLastError (0)` avant `GetEnvironmentVariableW` ; un test CI doit distinguer présent-vide d'absent.
- **R5** : entrées `=C:=…` : premisse de format du bloc ; une entrée sans second `=` n'est pas prévue par l'OS.
- **R6** : lemme WTF-8 ↔ UTF-16 à prouver (induction sur les pas) ; coût de preuve inconnu, à surveiller (budget de pas,
  cf. notes sur le step budget).
- **R7** : le corps Off et les lectures `lstrlenW` / `Set/GetLastError` ajoutent des bindings ; les inscrire (B-OS-4).
- **R8** : libération sur exception dans F1 : `exception when others => Free; raise;` — à accepter comme propagation,
  pas comme contrôle.
- **R9** : `Argument_Raw` recalcule `From_UTF_16` à chaque appel (coût O(n) par appel, acceptable : ≤ 32 767 unités).
- **R10** : sibling `apostrophes` (A-U3w-8) modifie le découpeur en parallèle : W3 ne démarre le code qu'après rebase.
- **R11** : `docgen` lit `SOURCE_DATE_EPOCH` hors seam : hors W3 (A-U3w-4).

## Options du point 5 (pour revue aveugle, sans trancher)
- F1 visiteur générique : recommandé si la routine reste interne (aucune fuite de curseur).
- F2 curseur : recommandé si un consommateur futur doit arrêter tôt sans callback.
- F3 tableau : écarté par défaut (bornes inventées).

QUESTION (au parent, pour R1) — voir section « Report ».
