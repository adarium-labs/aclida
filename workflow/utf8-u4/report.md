# Lot U4 — rapport de clôture (prêt à merger)

Lot : pile terminal sans anystrings (`aclida_terminal`, `style`, `reflow`, `layout`), ADR-0045.

## a. Périmètre

- Commit de tête : `3877337c` (correction B6, voir § g bis). Closing complet sur `7b50e194`.
- Base : `752ef03f` (main). Commits du lot : 78 (`git log 752ef03f..7b50e194`).
- main inchangé (pas de rebase, pas de push, pas de merge).
- Le commit de ce rapport ne touche que `workflow/utf8-u4/`.

## b. Contrats publics

Sources : `git show 752ef03f:<fichier>` (avant) et `git show 7b50e194:<fichier>` (après). Fichiers : `libs/aclida_terminal/src/aclida-terminal.ads`, `libs/style/src/aclida-style.ads`, `libs/reflow/src/aclida-reflow.ads`. `aclida-terminal-platform.ads` : commentaires seuls, aucun profil modifié. `libs/layout` : spec inchangée (seule la doc `src/AGENTS.md` change).

### B1 — Terminal_Buffer et Wrap_Options privés

Terminal_Buffer, avant :

```ada
type Terminal_Buffer is record
   Text  : String_Types.String_Type;
   Spans : Style_Span_Vectors.Vector;
end record;
```

Terminal_Buffer, après (aclida-terminal.ads, environ l. 141-163) :

```ada
type Terminal_Buffer is private;

function Text (B : Terminal_Buffer) return Aclida.UTF_8.UTF_8_String;

function Span_Count (B : Terminal_Buffer) return Natural;

function Span_At (B : Terminal_Buffer; I : Positive) return Style_Span
with Pre => I <= Span_Count (B);
```

`Empty_Buffer : constant Terminal_Buffer;` est inchangé (déclaré avant et après).

Wrap_Options, avant (aclida-reflow.ads) :

```ada
type Wrap_Options is record
   Width             : Positive := 80;
   Initial_Indent    : String_Type := Empty_String;
   Subsequent_Indent : String_Type := Empty_String;
   Tab_Width         : Positive := 8;
   Break_On_Hyphens  : Boolean := True;
   Preserve_Ansi     : Boolean := True;
   Ambiguous_Wide    : Boolean := False;
   Long_Word_Policy  : Long_Word_Mode := Overflow;
end record;

Default_Wrap_Options : constant Wrap_Options := (others => <>);
```

Wrap_Options, après (aclida-reflow.ads, l. 134-173) :

```ada
type Wrap_Options is private;

Default_Wrap_Options : constant Wrap_Options;

function Make_Wrap_Options
  (Width             : Positive := 80;
   Initial_Indent    : Aclida.UTF_8.UTF_8_String := "";
   Subsequent_Indent : Aclida.UTF_8.UTF_8_String := "";
   Tab_Width         : Positive := 8;
   Break_On_Hyphens  : Boolean := True;
   Preserve_Ansi     : Boolean := True;
   Ambiguous_Wide    : Boolean := False;
   Long_Word_Policy  : Long_Word_Mode := Overflow) return Wrap_Options;
```

Les accesseurs en lecture seule sont en B4. Les défauts de `Wrap`/`Fill` passent de `Default_Wrap_Options` à `Make_Wrap_Options` (valeurs identiques).

### B2 — Hyperlink_Result privé (Style.Try_Hyperlink)

Avant (aclida-style.ads l. 257-259) :

```ada
package Hyperlink_Results is new Aclida.Results (Success_Type => String_Type, Error_Type => Hyperlink_Error_Record);

subtype Hyperlink_Result is Hyperlink_Results.Result;
```

Après (aclida-style.ads l. 260-273) :

```ada
type Hyperlink_Result is private;

function Is_Ok (R : Hyperlink_Result) return Boolean;

function Get_Value (R : Hyperlink_Result) return Aclida.UTF_8.UTF_8_String
with Pre => Is_Ok (R);

function Get_Error (R : Hyperlink_Result) return Hyperlink_Error_Record
with Pre => not Is_Ok (R);
```

Le paquet public `Hyperlink_Results` disparaît. Son instance sur `Stored_String` vit dans la partie privée (l. 940-948). `Try_Hyperlink` garde son nom et son type de retour `Hyperlink_Result`, mais ses paramètres deviennent `UTF_8_String` (voir la table « autres changements »).

### B3 — Repeat_Plain (Pre) et Render_To_Text

Repeat_Plain, avant (aclida-terminal.ads l. 215) :

```ada
function Repeat_Plain (C : String_Types.Character_Type; N : Natural) return Terminal_Buffer;
```

Repeat_Plain, après (aclida-terminal.ads l. 232-236) :

```ada
function Repeat_Plain (C : Aclida.UTF_8.UTF_8_String; N : Natural) return Terminal_Buffer
with Pre => C'Length > 0 and then Aclida.UTF_8.Sequence_Width_At (C, 0) = C'Length;
```

Render_To_String_Type, avant (l. 538-541) :

```ada
function Render_To_String_Type
  (B          : Terminal_Buffer;
   Caps       : Termicap.Capabilities.Terminal_Capabilities;
   Background : Aclida.Style.Background_Mode) return String_Types.String_Type;
```

Render_To_Text, après (l. 557-561) :

```ada
function Render_To_Text
  (B          : Terminal_Buffer;
   Caps       : Termicap.Capabilities.Terminal_Capabilities;
   Background : Aclida.Style.Background_Mode) return Aclida.UTF_8.UTF_8_String;
```

### B4 — Accesseurs de Wrap_Options (8)

Avant : composants lisibles directement (`Options.Width`, etc.). Après (aclida-reflow.ads, l. 153-173, lecture seule) :

```ada
function Width (Options : Wrap_Options) return Positive;
function Initial_Indent (Options : Wrap_Options) return Aclida.UTF_8.UTF_8_String;
function Subsequent_Indent (Options : Wrap_Options) return Aclida.UTF_8.UTF_8_String;
function Tab_Width (Options : Wrap_Options) return Positive;
function Break_On_Hyphens (Options : Wrap_Options) return Boolean;
function Preserve_Ansi (Options : Wrap_Options) return Boolean;
function Ambiguous_Wide (Options : Wrap_Options) return Boolean;
function Long_Word_Policy (Options : Wrap_Options) return Long_Word_Mode;
```

Le `Pre` de `Wrap` et `Fill` passe de `Options.Width >= 1` à `Width (Options) >= 1` (conséquence de B1).

### Autres changements de profil publics (String_Type → UTF_8_String, ADR-0045 décidé)

Lignes = lignes après (`libs/.../*.ads`).

| Nom | Fichier:ligne | Avant → après |
|---|---|---|
| Terminal.Plain | aclida-terminal.ads:180 | `S : String_Types.String_Type` → `S : UTF_8_String` |
| Terminal.Styled | aclida-terminal.ads:189 | `Text : String_Type` → `Text : UTF_8_String` (nom de paramètre conservé, voir Écarts) |
| Terminal.Display_Width | aclida-terminal.ads:270 | `S : String_Type` → `S : UTF_8_String` |
| Terminal.Captured | aclida-terminal.ads:389 | retour `String_Type` → `UTF_8_String` |
| Style.Render (sans fond) | aclida-style.ads:569-572 | `Text`, retour `String_Type` → `UTF_8_String` |
| Style.Render (avec fond) | aclida-style.ads:635-638 | `Text`, retour `String_Type` → `UTF_8_String` |
| Style.Prefix_For (×2) | aclida-style.ads:600, 642 | retour `String_Type` → `UTF_8_String` |
| Style.Suffix_For (×2) | aclida-style.ads:604, 647 | retour `String_Type` → `UTF_8_String` |
| Style.Hyperlink | aclida-style.ads:666-671 | `Url_Text`, `Label_Text`, retour `String_Type` → `UTF_8_String` |
| Style.Try_Hyperlink | aclida-style.ads:682-687 | `Url_Text`, `Label_Text` → `UTF_8_String` (retour : B2) |
| Style.With_True_Color (hex) | aclida-style.ads:419-420 | `Hex_String : String_Type` → `UTF_8_String` |
| Style.Strip_Ansi | aclida-style.ads:744 | `Input_Text` et retour → `UTF_8_String` |
| Style.Visible_Width | aclida-style.ads:756-757 | `Input_Text` → `UTF_8_String` |
| Style.Hex | aclida-style.ads:769 | `Hex_String` → `UTF_8_String` |
| Reflow.Wrap | aclida-reflow.ads:211-213 | `Text`, retour → `UTF_8_String` ; Pre : B1 |
| Reflow.Fill | aclida-reflow.ads:247-249 | `Text`, retour → `UTF_8_String` ; Pre : B1 |
| Reflow.Indent | aclida-reflow.ads:269-270 | `Text`, `Prefix`, retour → `UTF_8_String` |
| Reflow.Dedent | aclida-reflow.ads:290 | `Text`, retour → `UTF_8_String` |
| Reflow.Truncate | aclida-reflow.ads:346-348 | `Text`, `Ellipsis`, retour → `UTF_8_String` ; `Default_Ellipsis` : voir Écarts |

Vérification : chaque changement du diff tombe dans B1–B4 ou dans « String_Type → UTF_8_String décidé ADR-0045 », sauf les points ci-dessous.

## Écarts

1. `Terminal.Styled` : résolu par B6 (`3877337c`). Un renommage en `Content` avait été introduit ; il est annulé, le paramètre reste `Text` comme sur main. Plus aucun écart de contrat public sur `Styled`.
2. `Reflow.Default_Ellipsis` : type `UTF_8_String`, valeur U+2026 seule, repli `"..."` supprimé. Décidé plan #3 (ADR §1), hors B1–B4.
3. `Terminal.Concat` / `Terminal.Indent` : signatures inchangées, mais les offsets de spans sont désormais des points de code (O-U4-2). Changement de sémantique sans changement de profil.
4. `Style.Hyperlink_Results` : paquet public retiré (B2 le prévoit en « instance privée »). Conforme, signalé pour exhaustivité.
5. Traçabilité : O-U4-5 (planification) n'a pas d'avis aveugle consigné dans les notes.

## c. Adaptateurs transitoires cli (O-U4-1)

Tous en `SPARK_Mode => On` (O-U4-11), 0 `Off` dans ces fichiers. À supprimer en U5 avec leur dernier utilisateur.

| Unité | Fichiers | Rôle |
|---|---|---|
| Aclida.CLI.Terminal_Seam | libs/cli/src/aclida-cli-terminal_seam.ads/.adb | privé, adaptateur terminal |
| Aclida.CLI.Style_Seam | libs/cli/src/aclida-cli-style_seam.ads/.adb | privé, adaptateur style |
| Aclida.CLI.Terminal_Text_Test_Seam | libs/cli/tests/src/aclida-cli-terminal_text_test_seam.ads/.adb | test |
| aclida_test_terminal | libs/cli/tests/src/aclida_test_terminal.ads/.adb | façade de test |
| aclida_test_style | libs/cli/tests/src/aclida_test_style.ads/.adb | façade de test |
| Aclida.Style.Environment_Key | libs/style/src/aclida-style-environment_key.ads/.adb | enfant privé, O-U4-9 |
| Aclida.Style.Environment_Key_Test_Seam | libs/style/tests/src/aclida-style-environment_key_test_seam.ads/.adb | test, O-U4-9 |

Les deux dernières unités ne sont pas des adaptateurs cli. Elles sont comptées dans les 7 unités SPARK de O-U4-11.

## d. Décisions O-U4-2 à O-U4-11

| Décision | Sens | Avis aveugle |
|---|---|---|
| O-U4-2 | Offsets de spans en points de code, base 1 (ADR-0019:80) ; `Styled`, `Concat`, `Indent` corrigés | consensus (Astra) |
| O-U4-3 | `Write_Failure_Message` hors périmètre, renvoyé à U5e | Astra : non changé, pas de décision humaine requise |
| O-U4-4 | U4-R avance sans attendre Q-U4-1 ; ordre reflow → terminal → style | consensus (Astra) |
| O-U4-5 | Pas de Pre temporaire sur `Wrap_Options` (changement de contrat non décidé) ; U4R-001 reste ouvert jusqu'à B1 | non consigné |
| O-U4-6 | `To_Text` du seam cli total : valide préservé, mal formé ≤ seuil → U+FFFD, au-delà → diagnostic fixe | consensus (fix_hint du relecteur aveugle) |
| O-U4-7 | Même décision que O-U4-6, appliquée à la façade de test (U4T-102) | consensus (relecteur aveugle) |
| O-U4-8 | Valeur d'environnement au-delà du seuil → clé vide (`Environment_Key`) | consensus (fix_hint aveugle) |
| O-U4-9 | Paquet enfant privé `Aclida.Style.Environment_Key` + test enfant ; pas de baseline | patron U4-T validé en revue r4 |
| O-U4-10 | Rebase à 1 des entrées `UTF_8_String` (style, terminal, reflow) | consensus (Astra fd9fbc2a) |
| O-U4-11 | Sept unités en `SPARK_Mode On` ; aucun `Off` ni contrat ajouté | consensus (Terra e897773b + Astra cf31f9ff) |

Obligations B1–B6 et Q-U4-1..6 : réponses humaines consignées dans `questions.md`.
B6 (Q-U4-6) = A : `Aclida.Terminal.Styled` garde le nom de paramètre `Text`, comme sur main (`3877337c`).

## e. Obligation ouverte B5 et lot transverse à créer

B5 = A (2026-12-08) : capacité des concaténations au-delà de `Natural'Last`. Préexistant sur main (Unbounded d'anystrings). Rien n'est traité dans U4. Lot transverse à créer après U4 :

- préconditions de longueur en octets par opération : `Style.Hyperlink`/`Render`, `Terminal.Concat`/`Indent`, `Reflow.Wrap`/`Fill` ;
- alignement des LLR concernées, dont `llr_27_style_hyperlink` ;
- propagation aux appelants ;
- tests de seuil sans grosse allocation.

## f. Défauts reportés à U5

- Version `String_Type` contenant 0xFF → `Encoding_Error` dans `Render_Section` (avant le seam).
- `Generate_Help` garde `C3 28` brut (émission substituée, pas de U+FFFD).
- O-U4-3 : `Write_Failure_Message` → U5e.
- `SPARK_Mode => Off` préexistants dans des fichiers touchés : help, `root_command-internal`, `aclida-terminal` (corps et `platform`). Hors des 7 unités de O-U4-11.

## g. Gate de clôture

Gate tour `closing` sur 7b50e194 (`gmake remote-gate REMOTE_ARGS="pc-amd@pc-amd-wsl feat/utf8-u4-terminal-stack closing"`). Preuve sans cache : `.proof-cache` et 14 `obj/gnatprove` renommés hors de l'arbre. Pre-review relancée seule après ce déplacement.

| # | Étape | RC | tested HEAD |
|---|---|---|---|
| 1 | build-dev | 0 | 7b50e194 |
| 2 | build-style-dev | 0 | 7b50e194 |
| 3 | build-style-release | 0 | 7b50e194 |
| 4 | build-release | 0 | 7b50e194 |
| 5 | test-cli | 0 | 7b50e194 |
| 6 | e2e | 0 | 7b50e194 |
| 7 | prove (529 s, sans cache) | 0 | 7b50e194 |
| 8 | prove-diff-common | 0 | 7b50e194 |
| 9 | prove-diff-style | 0 | 7b50e194 |
| 10 | prove-diff-reflow | 0 | 7b50e194 |
| 11 | prove-diff-layout | 0 | 7b50e194 |
| 12 | prove-diff-aclida-terminal | 0 | 7b50e194 |
| 13 | prove-diff-cli | 0 | 7b50e194 |
| 14 | prove-diff-docgen | 0 | 7b50e194 |
| 15 | flow | 0 | 7b50e194 |
| 16 | coverage | 0 | 7b50e194 |
| 17 | reqs | 0 | 7b50e194 |
| 18 | pot | 0 | 7b50e194 |
| 19 | dco | 0 | 7b50e194 |
| 20 | pre-review BASE=main | 0 | 7b50e194 |

Plus : VPS `ci-local-fast` RC 0 (`heziode@paseo-agents`).

- `prove-diff` : cli 112, common 8, style 8 en baseline ; autres 0 ; « no new finding ».
- Couverture : 89,61 % ≥ 87,34 % ; « none grown ».
- Compilation par commit `a2371609..c474c587` : RC 0.
- Pins anystrings levés (A-U1-1).

## g bis. Gate B6 (correction `Styled`)

Commit testé : `3877337c`. Delta `7b50e194..3877337c` : `3877337c` (2 fichiers terminal : `aclida-terminal.ads`, `aclida-terminal.adb`) + commits `workflow/` seuls. Preuve sans cache terminal+cli (cache déplacé hors arbre vers `~/remote-gate/u4-proof-cache-backup/b6/`).

| Étape | RC | tested HEAD |
|---|---|---|
| build-dev | 0 | 3877337c |
| build-release | 0 | 3877337c |
| test-cli | 0 | 3877337c |
| prove (392 s, sans cache) | 0 | 3877337c |
| prove-diff-aclida-terminal | 0 (0 finding) | 3877337c |
| prove-diff-cli | 0 (112 = baseline, pas de nouveau finding) | 3877337c |
| flow | 0 | 3877337c |
| pre-review BASE=main | 0 | 3877337c |

Revue Terra aveugle `71bbd1a0` : SHIPS, 0 finding.

Premier gate de clôture (8210754a) : rouge (8 erreurs SPARK cli, MASKING 14 `Off`, pot, format, probe). Causes masquées car `prove-diff` local ne relance pas la preuve. Corrigé en U4-Z2 et U4-Z3.

## h. Compteurs de refus

| Sous-lot | Refus |
|---|---|
| U4-L | 0 |
| U4-R | Haiku 1 |
| U4-T | Haiku 2 + Sonnet 1 |
| U4-S | Haiku 2 + Sonnet 0 |
| U4-Z | 0 (revues SHIPS r1 ; r1 Z2+Z3) |
| U4-B6 | 0 |

## i. Écart d'estimation

Plan de migration : ~3 jours, sans la frontière cli (~200 sites src + ~680 sites tests). Réel : 3 sessions orchestrateur, 2 jours, 2 gates de clôture.

## j. Anomalies d'outil

- `local-gate` n'écrit pas toujours le `.rc` (sessions 1 à 3). Les gates locaux ont été vérifiés par logs ; le gate tour fait foi.
- `prove-diff` local compare une capture ; il ne relance pas la preuve.
