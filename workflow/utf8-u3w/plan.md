# U3w — corps Windows d'Aclida.OS_Ingress (plan)

Branche `feat/utf8-u3w-windows-ingress`, base main b3bfe398. Orchestrateur Opus 5.5.
Source : migration-plan.md:42 (ligne U3w), ADR-0045 §4.1 (0045:291-357). Faits : `notes.md` § Faits d'exploration ;
mesures Windows : `questions.md` § Faits mesurés ; réponses humaines : `questions.md` § Réponses (A-U3w-1..6).

## Statut des étapes de préparation
| Étape | Statut |
|---|---|
| E0 reprouve common puis style (obj/ absent) | oracle-passed (prove + prove-diff common et style rc 0) |
| E1 exploration lecture seule (2 passes) | oracle-passed |
| E2 plan des sous-lots + delta API publique | oracle-passed (ce fichier) |
| E3 avis aveugle Astra high (conception) | oracle-passed (notes.md § Avis Astra) |
| E4 rapport parent + questions | oracle-passed (A-U3w-1..6 reçues 2026-12-12) |

## Sous-lots (ordre ; un codeur Haiku neuf par tâche, relecteur Terra neuf par round, un seul écrivain)
| Sous-lot | Contenu | Hôte | Oracle | Statut |
|---|---|---|---|---|
| W0 exigences + ADR | Amender ADR-0045 §4.1 (A-U3w-1 grammaire GNAT 16 ; A-U3w-2 jokers littéraux, écart exclu du différentiel ; A-U3w-5 `From_UTF_16` public ; A-U3w-4 NO_COLOR par la seam) ; remonter dans la chaîne tracée les exigences Windows approuvées du backlog (llr_8_parse_backlog 1-3, llr_17_env_backlog 1, hlr_2 backlog 1, hlr_6 backlog 1) avec `meta.decision` ; LLR nouvelles : grammaire du découpeur, jokers littéraux, encodeur/décodeur, WTF_8 (3 fonctions), noms d'env (O-U3w-5), itération interne de l'environnement (A-U3w-3), NO_COLOR par la seam | dev | `gmake validate-reqs`, `gmake trace-check`, `gmake pre-review` | oracle-passed (5b9a4c5e, ea1acb56, 27fcdcd3 ; Terra r1 2×P2 (non bloquants), r2 SHIPS) |
| W1 WTF-8 (common, SPARK) | `Aclida.UTF_8.WTF_8` public (signatures ci-dessous) ; unité privée de parcours UTF-16 (O-U3w-2 : pas = paire valide ou unité seule → scalaire + largeur brute ; texte avec 1 U+FFFD par surrogate isolée) ; aller-retour prouvé ; tests AUnit (tous hôtes) | dev | build + tests common, `prove-unit` sur les nouvelles unités, `prove-diff common` | oracle-passed (e2850ce8..c1eafc1e ; Sonnet ; Terra r1 1×P2 corrigé ed0f3f9a, vérifié par l orchestrateur ; pre-review 6 PASS) |
| W2 découpeur (common, SPARK) | Fonction pure sur `Wide_String`, grammaire GNAT 16 (`rtinit.c` skip_argument/skip_quoted_string, mesurée), argv[0] consommé sans SearchPath, aucune expansion de jokers, paire d'apostrophes extérieures retirée comme GNAT (A-U3w-8) ; mesure + remplissage (O-U3w-3) ; vecteurs AUnit (dont les 20 vecteurs mesurés, win-probe/) | dev | idem W1 | oracle-passed (r5 SHIPS ; décision humaine W2 ; voir notes.md) |
| W3 corps Windows (common) | `src/windows/aclida-os_ingress.adb` ; bindings `Off` GetCommandLineW, GetEnvironmentVariableW, GetEnvironmentStringsW, FreeEnvironmentStringsW ; snapshot à provenance (O-U3w-2) ; noms d'env (O-U3w-5) ; routine INTERNE (privée) d'itération de l'environnement, corps POSIX et Windows (forme décidée au début de W3, revue aveugle) ; `docs/proof/boundaries.md` (nouvelles entrées Off + correction de la dérive B-OS-2) ; compilation et preuve sur Linux avec `ALIRE_HOST_OS=windows` (sans édition de liens) | dev | compile scénario windows, `prove-unit`, `prove-diff common` et `cli` | oracle-passed (fusionné e75205fc, r5 SHIPS ; ancres + couverture s5 ; closing VPS propre @45dda259 19/20 + MASKING exempté) |
| W3b NO_COLOR par la seam | `libs/style/src/aclida-style.adb:109-115` et `libs/aclida_terminal/src/aclida-terminal.adb:111-119` lisent NO_COLOR par `Aclida.OS_Ingress.Read_Environment` (snapshot unique, présence + non vide, sémantique ADR-0019 inchangée) ; terminal dépend déjà d'aclida_style qui compile common/src | dev | build + tests style, terminal ; prove-diff style | oracle-passed (e1ec2e85..47300363 ; Terra r2 SHIPS ; VPS @18402eee prove + prove-diff common 8/8, style 8/8, terminal 0/0, 0 nouveau) |
| W4 vérif Windows (tour, créneau accordé) | build natif common + cli dans C:\aclida-ci (procédure CI-W) ; tests ingress ; différentiel découpeur vs `Ada.Command_Line` (écarts nommés : jokers, A-U3w-2) ; e2e via `Aclida.Ingress_Probe` (O-U3w-4 : non-BMP, surrogate isolée via CreateProcessW, argument vide, espaces entre guillemets, valeur d'env, itération d'env) ; encodage des noms de fichiers GNAT (CreateFileW non-BMP puis ouverture par l'API Ada étroite ; GNAT_CODE_PAGE absente puis CP_UTF8) ; note de guide | tour (Windows) | journaux + RC vérifiés par l'orchestrateur | oracle-passed (W4f 4f8e091e, 76c6dc64 ; tour @76c6dc64 24/24 ; Terra r4 5470a628 SHIPS ; guide c6968445 + 72e01abd, Terra d7a4b952 SHIPS) |
| W5 CI | `windows.yml` (build natif common/cli, tests ingress, octets WTF-8 exacts, différentiel, `Aclida.Ingress_Probe`, itération d'env, retrait des marques « en attente — U3w ») ; O-CIW-8 attente bornée ; CACHE_HIT « not run » ; ci.yml commentaire l.34-36 ; suppression des 36 `alr-version:` (A-U3w-6) | dev | actionlint et `act -l` (via gmake si allowlist) ; CI Windows verte après push (1 push = 1 question) | oracle-passed (2ae6c498..3eff5ffa ; Terra r2 f24a8064 + W5b 302bfb8b SHIPS ; CI GitHub 49506747698 + 49506747636 success @bd5807d5) |
| W6 clôture | rebase sur main ; `remote-gate pc-amd@pc-amd-wsl feat/utf8-u3w-windows-ingress closing` (créneau tour) ; `ci-local-fast` sur le VPS ; `report.md` (docgen SOURCE_DATE_EPOCH en suivi, A-U3w-4) ; rapport « prêt à merger » ; question CURL_INSECURE=1 | tour + VPS | chaque .rc vérifié | oracle-passed (tour @2ab5323b closing + VPS ci-local-fast + CI GitHub @bd5807d5 ; report.md § Prêt à merger) |

W0 → W1 → W2 → W3 → W3b séquentiels (même worktree). W4 après W3/W3b. W5 rédigeable après W3, push sur accord.

## Delta d'API publique (décidé : ADR-0045 §4.1 + A-U3w-5)
Nouveau paquet public `Aclida.UTF_8.WTF_8` (libs/common/src/aclida-utf_8-wtf_8.ads, `Pure`, `SPARK_Mode`,
`Always_Terminates`, compilé sur toutes les plateformes) :

```ada
--  True for the empty string and for every sequence of minimal UTF-8 sequences and of
--  generalized surrogate triplets ED A0 80 .. ED BF BF, except a high-surrogate triplet
--  (ED A0..AF xx) immediately followed by a low-surrogate triplet (ED B0..BF xx).
function Is_WTF_8 (S : String) return Boolean is (...);   --  expression function

--  The UTF-16 code units of Raw (inverse of From_UTF_16).
function To_UTF_16 (Raw : String) return Wide_String
with
  Pre  => Is_WTF_8 (Raw),
  Post => To_UTF_16'Result'First = 1 and then To_UTF_16'Result'Length <= Raw'Length;

--  The WTF-8 form of a sequence of UTF-16 code units (paired surrogates → 4 octets,
--  unpaired surrogate → its 3-octet generalized form, other units → UTF-8).
function From_UTF_16 (Units : Wide_String) return String
with
  Pre  => Units'Length <= Natural'Last / 3,
  Post =>
    From_UTF_16'Result'First = 1
    and then From_UTF_16'Result'Length <= 3 * Units'Length
    and then Is_WTF_8 (From_UTF_16'Result)
    and then To_UTF_16 (From_UTF_16'Result) = Units;
```

- `=` sur tableaux compare longueurs et composants (pas les bornes) : `To_UTF_16 (From_UTF_16 (X)) = X` vaut pour tout
  `X'First`.
- La précondition `Units'Length <= Natural'Last / 3` (représentabilité du résultat, borne 3 octets par unité) est la
  seule clause hors du texte de A-U3w-5 : conséquence AoRTE, sans effet pour une valeur réelle (une ligne de commande
  Windows est limitée à 32 767 unités). Signalée au parent.
- L'autre sens (`From_UTF_16 (To_UTF_16 (Raw)) = Raw` pour `Is_WTF_8 (Raw)`) est prouvé en lemme fantôme PRIVÉ (pas
  de Post croisé, pour éviter des contrats mutuellement récursifs).
- Getter brut CLI inchangé : sous Windows il rend la forme WTF-8. Texte : 1 U+FFFD par surrogate isolée.
- `Aclida.OS_Ingress` (paquet PRIVÉ) : ajout d'une routine interne d'itération de l'environnement (A-U3w-3), sans
  effet public. Toute API publique supplémentaire → question avant de coder.
