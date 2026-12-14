# U3w — rapport de lot (en construction)

## Décisions prises sans l'humain (à valider au merge ; réversibles d'ici là)
| Id | Objet | Revue Codex | Statut |
|---|---|---|---|
| O-U3w-2..5 | Décisions de conception après revue Astra df99f0d4 (questions.md § Décisions orchestrateur) | Astra high | consensus |
| O-U3w-6 | Post public de To_UTF_16 (option (d) du relecteur) | Astra high e72dffc8 | option nouvelle retenue |
| O-U3w-7 | Test_Walk_Text_And_Octets sans exigence promue | Terra 945b5360 | consensus |
| O-U3w-8 | Budget de preuve du découpeur | consigne parent | — |
| O-U3w-9 | Conception du corps Windows W3 | Astra high 9cc11cc4 | consensus |
| O-U3w-10 | Scission llr_8_parse.87/.88, Post exact de Trim_Argument | Astra high 8c557cae | consensus |
| O-U3w-11 | F1 provenance WTF-8, F3 noms d'env, F2 → Q-U3w-10 | Astra high 3e024246 | consensus |
| O-U3w-13 | llr_8_parse.72 : Post complet sur Is_WTF_8 (verification proof conservée) | Terra c78c2753 | divergence initiale levée par argument |
| O-U3w-12 | Test de l'échec de lecture d'environnement par substitution de corps dans un projet de test | Astra high 3c8842f8 | divergence initiale levée par argument ; tranchée par le parent |

## Exemptions à valider par l'humain
- `PRE_REVIEW_ALLOW=MASKING` pour le `SPARK_Mode => Off` du corps Windows (libs/common/src/windows/aclida-os_ingress.adb),
  posée en session 3 sans accord humain tracé ; frontière documentée B-OS-3 (docs/proof/boundaries.md).

## Décisions humaines du lot (rappel)
- A-U3w-10, A-U3w-11, Q-U3w-13 (B : .76 en test), décisions W2 et tags common.

## Backlog
- P2 W2 r4 : Post exact de Trim_Argument (copie 'Old quadratique sous -gnata).
