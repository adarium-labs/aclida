# lot3b-rebased — rapport READY-TO-MERGE (2027-01-01)

Branche `feat/lot3b-shortcuts-rebased`, base main `287c7281`. HEAD testé `f4f8f3fb` (les commits au-dessus ne
touchent que `workflow/lot3b-rebased/`). Non poussée sur origin. Décision humaine A7 (lot 3b avant KI-051 K3).

## Contenu
- R1 `758d15bb` : 6 tests booléens typés T0 portés en UTF-8 (ex-branche lot3b-t0-booleans-coverage, identique à T0).
- R2 `9925b6dd`..`d227bdfb` : KI-049, un argv(1) nom/alias de sous-commande n'est jamais expansé ; built-ins installés
  avant le bind ; diagnostic internal-error conservé sur exception à l'installation/bind.
- R3 `516df62e`..`b508c3ba` : API publique prévue `Root_Command.Add_Shortcut` ×2 (UTF_8_String ; `not null access`),
  refus capacité → nom/alias → autre provider, sans Add ; helpers internes (Try_Add, Try_Refuse_Full) ; `shortcut add`
  routé ; `llr_20_shell.97` (ex-.62 de la branche source).
- R4 `4c4b5f8f`..`956cdeca` : KI-050, séparateur `--` testé et documenté, exemple d'aide, KI-049/KI-050 fermés ;
  llr_20_shell .20 (réaligné sur Token_Vector), .22, .23, .97 → implemented ; backlog llr_8_parse_backlog.5 approved.
- `6edbdb37` : catalogue .pot régénéré (références `#:` seulement).

## Gates
- Closing VPS (tour injoignable) run 1eb79470… sur 2de6d97b : 25/26 RC 0 (dont prove cold, prove-diff ×7, flow,
  coverage, e2e, pre-review sans waiver) ; pot RC 1 → corrigé `6edbdb37`.
- ci-local-fast VPS run f4a8aa0a… sur 2de6d97b : ok.
- Relance ciblée run c3d34d9d… sur f4f8f3fb : pot, reqs, dco, pre-review:BASE=main RC 0 (O-12).
- Aucune baseline (preuve, couverture) modifiée ; aucune dérogation ; aucun Assume/Annotate ; aucun String_Type.

## Décisions à lister (détail dans notes.md)
- A-3b-1 (humain) : Try_Add interne, aucune API publique.
- O-1 ré-application par tâche ; O-2 branche t0 non mergée à part (gardée en référence, sort = humain) ; O-3 ID .62
  conservé pour __complete, Add_Shortcut en .97 ; O-4 ordre R1-R4.
- O-5 diagnostic sur exception à l'installation/bind sans test (aucune seam sans API nouvelle).
- O-6 refus capacité dans Add_Shortcut avant Add ; O-7 statuts approved → implemented en fin de lot ; O-8 nouveau
  format des collisions à l'enregistrement.
- O-9 annulée (contredisait llr_20_shell.87) ; O-9' capacité d'abord, puis nom/alias, puis autre provider.
- O-10 aide : exemple `shortcut add ci -- commit --amend -x`, synopsis généré inchangé `[ARGUMENTS]...` (écart au
  libellé du plan source ; synopsis personnalisé = API future, humain).
- O-11 résiduels non bloquants : test sans `--` en `ci --amend` (pas `ci commit --amend`) ; test .20 sans provider
  enregistré ; W-RS3 `.22` (deux « shall », préexistant) au backlog.
- O-12 relance ciblée au lieu d'un closing complet pour le delta .pot seul.

## Revues
R1 SHIPS ; R2 SHIPS (+ delta SHIPS) ; R3 DO NOT SHIP ×2 → Sonnet → SHIPS ; R4 DO NOT SHIP ×1 → SHIPS (+ delta SHIPS).

## Suites
- Merge FF sur main et push : humain. Après merge : resynchroniser `.proof-cache`, tour pc-amd-wsl (toujours
  injoignable) à resynchroniser à son retour ; slug VPS `feat-lot3b-shortcuts-rebased` à nettoyer (accord humain).
- Branches sources lot3b-ki-049-050-shortcuts et lot3b-t0-booleans-coverage : à fermer (humain).
