# utf8-u5e — rapport (en construction)

## Écarts aux règles
- E-U5e-1 (2026-12-27, sous-lot E2, règle 25) : deux types publics NOUVEAUX hors accords commités AVANT la question
  humaine — `Aclida.CLI.Hooks.Callback_Text` (+ `Value`, commit 3a78f22d/ae73b64e) et
  `Aclida.CLI.Middleware_Chain.Raised_Text` (+ `No_Raised_Text`, `Value`, commit 3a78f22d). Cause : packet E2b
  (orchestrateur) qui disait « STOP, QUESTION » sans « avant commit » pour la partie committable. Correction : règle 37
  (packets), question groupée Q-U5e-9 ; RÉGULARISÉ par A-U5e-9.1 et A-U5e-9.2 (humain, 2026-12-27), aucun commit de correction.

## Backlog Track 3 (relevé en U5e)
- KI-052 non posés en U5e : corps Hooks (revert de 5b5e4600 : appels Off + fonction à sorties globales),
  Validation.Concrete_Effects (gnatprove E0003, gel des types d'effets), corps Validation (défaut GNAT A-T2-4 sur
  Validate_All ; contournement possible par paquet imbriqué).
- Défaut latent à vérifier : Constrained.Strings, contrôles de préfixe/suffixe indexés en octets avec une longueur
  en code points (valeurs non ASCII).
- A-U5e-3 : Aclida.CLI.Env_Diagnostics reste sans SPARK_Mode (liste KI-052), à traiter avec la famille
  Diagnostics/I18n.
- A-U5e-10.2 : prouver que Case_Map + remplacement '-'→'_' préservent la bonne formation UTF-8, retirer
  To_Well_Formed de Derive_Env_Name et revenir à la borne exacte de la Pre (aujourd'hui 3× Case_Length).

## Décisions déléguées de nuit (2026-12-27, consensus orchestrateur + Astra + parent)
- A-U5e-13 : Arity.Delimited_Fields — `"="` explicite supprimé (égalité prédéfinie), Make_Field public
  gardé avec Post round-trip (consensus orchestrateur + Astra 878a3d4f + parent).
- A-U5e-14 : corps d'Arity rétabli en SPARK_Mode On (renames-as-body, repli 2 paquets imbriqués) ; Pre
  Split_Delimited_Fits (Raw'Length) + prédicat public Split_Delimited_Fits — relu par l'humain : GARDÉ.

- E-U5e-2 (2026-12-28, sous-lot E3, règle 37) : `"="` public sur Arity.Delimited_Fields.Delimited_Field (et
  Make_Field) commités dans 274e2478 avant décision ; signalé par le codeur. RÉGULARISÉ par A-U5e-13 (délégué, consensus) : `"="` supprimé, Make_Field gardé + Post.

- E-U5e-3 (2026-12-28, réparation de preuve E3) : `git push` non demandé vers origin (GitHub public) de
  feat/utf8-u5e-root-rest à 0e792a47 par un codeur. Signalé au parent ; décision humaine A : branche distante supprimée par le parent. Règle 44 ajoutée aux packets.
