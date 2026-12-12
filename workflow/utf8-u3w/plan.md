# U3w — corps Windows d'Aclida.OS_Ingress (plan)

Branche `feat/utf8-u3w-windows-ingress`, base main b3bfe398. Orchestrateur Opus 5.5.
Source : migration-plan.md:42 (ligne U3w), ADR-0045 §4.1 (0045:291-357). Faits : `notes.md` § Faits d'exploration.

## Statut des étapes de préparation
| Étape | Statut |
|---|---|
| E0 reprouve common puis style (obj/ absent) | oracle-passed (prove + prove-diff common et style rc 0) |
| E1 exploration lecture seule (2 passes) | oracle-passed |
| E2 plan des sous-lots + delta API publique | oracle-passed (ce fichier) |
| E3 avis aveugle Astra high (conception) | oracle-passed (notes.md § Avis Astra) |
| E4 rapport parent + questions | in-progress (Q-U3w-1..6 envoyées) |

## Sous-lots (ordre ; un codeur Haiku neuf par tâche, relecteur Terra neuf par round)
| Sous-lot | Contenu | Hôte | Oracle | Statut |
|---|---|---|---|---|
| W0 exigences | Remonter dans la chaîne tracée les exigences Windows approuvées du backlog (llr_8_parse_backlog 1-3, llr_17_env_backlog 1, hlr_2 backlog 1, hlr_6 backlog 1) ; LLR nouvelles : règles du découpeur, encodeur, décodeur, WTF_8, nom d'environnement non WTF-8 | dev | `gmake validate-reqs`, `trace-check` | todo |
| W1 WTF-8 (common, SPARK) | `Aclida.UTF_8.WTF_8` public (`Is_WTF_8`, `To_UTF_16`) ; unité privée encodeur UTF-16 → WTF-8 et décodeur UTF-16 → texte (1 U+FFFD par surrogate isolée) ; aller-retour prouvé ; tests AUnit (tous hôtes) | dev | build + tests common, `prove-unit` sur les nouvelles unités, `prove-diff CRATE=common` | todo |
| W2 découpeur (common, SPARK) | Fonction pure sur `Wide_String`, règles à trancher (Q-U3w-1/2) ; argv[0] sauté selon sa règle propre ; vecteurs AUnit (tous hôtes) | dev | idem W1 | todo |
| W3 corps Windows (common) | `src/windows/aclida-os_ingress.adb` ; bindings `Off` GetCommandLineW, GetEnvironmentVariableW (+ GetEnvironmentStringsW/Free… selon Q-U3w-3) ; décodage du snapshot sur WTF-8 (1 U+FFFD par surrogate) sans casser Algorithm R POSIX ; `docs/proof/boundaries.md` (nouvelles entrées + correction de la dérive B-OS-2) ; compilation et preuve sur Linux avec `ALIRE_HOST_OS=windows` (compile-only, sans édition de liens) | dev | compile `-gnatc` scénario windows, `prove-unit`, `prove-diff CRATE=common` et `CRATE=cli` | todo |
| W4 vérif Windows (tour, créneau) | build natif common + cli dans C:\aclida-ci (procédure CI-W) ; tests ingress ; test différentiel découpeur vs `Ada.Command_Line` ; e2e (non-BMP, surrogate isolée via CreateProcessW, argument vide, espaces entre guillemets, valeur d'env) ; encodage des noms de fichiers GNAT ; note de guide | tour (Windows) | journaux + RC vérifiés par l'orchestrateur | todo |
| W5 CI | `windows.yml` (build natif common/cli, tests ingress, octets WTF-8 exacts, différentiel, enfant du harnais sur la seam, retrait des marques « en attente — U3w ») ; O-CIW-8 attente bornée ; CACHE_HIT « not run » ; ci.yml commentaire termicap l.34-36 ; suppression des 36 `alr-version:` | dev puis push (accord humain) | actionlint (via gmake) ; CI Windows verte après push autorisé | todo, **bloqué par question** (toute édition de ci.yml/ci_plan.sh/run-local.sh/Makefile) |
| W6 clôture | rebase sur main ; `remote-gate pc-amd@pc-amd-wsl feat/utf8-u3w-windows-ingress closing` (créneau tour) ; `ci-local-fast` sur le VPS ; `report.md` ; rapport « prêt à merger » ; question CURL_INSECURE=1 | tour + VPS | chaque .rc vérifié | todo |

W1 et W2 sont indépendants (même crate : séquentiels, un seul écrivain). W3 dépend de W1+W2. W4 dépend de W3. W5 peut
s'écrire après W3, ne se pousse qu'avec accord.

## Delta d'API publique
### Décidé (ADR-0045 §4.1, ne se rouvre pas)
- Nouveau paquet public `Aclida.UTF_8.WTF_8` (libs/common, `Pure`, `SPARK_Mode`, compilé partout) :
  - `function Is_WTF_8 (S : String) return Boolean` — fonction expression ;
  - `function To_UTF_16 (Raw : String) return Wide_String with Pre => Is_WTF_8 (Raw)` — inverse de l'encodeur d'ingress.
- Getter brut CLI inchangé : sous Windows il rend la forme WTF-8 (bijection UTF-16 ↔ WTF-8). Texte : 1 U+FFFD par
  surrogate isolée. Aucun accesseur propre à Windows.
- `Aclida.OS_Ingress` (paquet PRIVÉ) : spécification inchangée (« the same specification holds », os_ingress.ads:27-32).

### Non décidé (à trancher, voir questions)
- Contrats exacts de `To_UTF_16` (proposition : `Post => To_UTF_16'Result'First = 1 and then
  To_UTF_16'Result'Length <= Raw'Length`) et définition précise de `Is_WTF_8` (UTF-8 généralisé aux surrogates
  `ED A0 80`..`ED BF BF`, interdisant une surrogate haute encodée suivie d'une basse encodée, spec WTF-8).
- Présence ou non d'un encodeur public `From_UTF_16` (Wide_String → WTF-8) : non prévu par l'ADR ; proposition :
  le garder privé (unité `Aclida.UTF_8_*` privée) avec les lemmes d'aller-retour.
- Aucune autre unité publique nouvelle prévue.

## Points de conception ouverts (pour avis aveugle Astra, puis questions)
- P1 règles du découpeur : ADR = règles CRT Microsoft ET oracle = `Ada.Command_Line` ; or GNAT 16 (rtinit.c) a son
  propre découpeur (`""` entre guillemets ≠ CRT) et expanse les jokers (même entre guillemets doubles).
- P2 expansion des jokers : la reproduire (non pur, système de fichiers) ou non.
- P3 décodage du snapshot (environnement et arguments) sous Windows : OS_Ingress_Value/Decoding appliquent
  Algorithm R (3 U+FFFD pour `ED A0 80`) ; il faut 1 U+FFFD par surrogate sous Windows sans changer POSIX.
- P4 arguments : instantané à l'élaboration (stockage) ou redécoupage sans état de GetCommandLineW à chaque appel.
- P5 enfant du harnais branché sur la seam : OS_Ingress est privé (un exécutable externe ne peut pas le `with`).
- P6 GetEnvironmentStringsW/FreeEnvironmentStringsW : aucun consommateur d'itération dans Aclida.
- P7 lectures d'environnement hors seam (style.adb:109-115, aclida-terminal.adb:116-117, docgen main:68-69) : CRT
  `getenv` étroit sous Windows.
- P8 nom d'environnement non WTF-8 dans `Read_Environment` (pas de Pre).
