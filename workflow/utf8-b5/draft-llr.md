# Brouillon LLR — lot B5 (préconditions de capacité en octets)

> **HYPOTHÈSE Q-B5-1 = A, non décidée.** Ce brouillon suppose la forme A (Pre exacte par opération,
> Post de longueur, constantes et prédicats publics). Aucun fichier `requirements/` n'est modifié.
> Statut : brouillon pour revue humaine ; rien n'est committé.

Date de décision citée dans `meta.decision` : `B5 = A (2026-12-08)` (valeur imposée par le brief).
Les `questions.md` datent Q-B5-1 du 2026-12-11 : voir points incertains §7.

## 0. Périmètre

- `llr_26_style_render.yaml` item 10 : ajout, Pre/Post de `Render`.
- `llr_27_style_hyperlink.yaml` item 7 : recadrage « no length cap » → « no URL length limit ».
- `llr_27_style_hyperlink.yaml` item 9 : ajout, réserve `H` et Pre/Post de `Hyperlink`/`Try_Hyperlink`.
- `llr_32_reflow_wrap.yaml` item 9 : ajout, Pre/Post de `Wrap`.
- `llr_33_reflow_fill.yaml` item 6 : ajout, Pre/Post de `Fill`.
- `llr_34_reflow_indent_dedent.yaml` item 5 : ajout, Pre/Post de `Indent` (réflow).
- `llr_41_terminal_capacity.yaml` items 1 à 4 : **nouveau fichier**, `Concat`/`&`, `Append_Newline`,
  `Indent`, `Repeat_Plain`.

Numéros : `llr_26` finit à la clé 9, `llr_27` à 8, `llr_32` à 8, `llr_33` à 5, `llr_34` à 4, `llr_40` à 9
(`llr_40_typed_booleans.yaml` est le dernier fichier ; `llr_41` est le numéro libre suivant).

Conventions : chaque nouvel item porte `origin: synthesized` (pas de UID legacy) et un `meta.decision`
(obligatoire pour un item synthétisé, cf. `requirements/README.md`). `status: draft` tant que non implémenté.

Constantes de notation (EARS, en anglais comme les autres LLR) :
- `M` = `Natural'Last` = 2 147 483 647.
- `H` = réserve en octets (voir chaque item).

---

## 1. `llr_26_style_render.yaml` — item 10 (ajout)

**Avant** : aucun item ne fixe de borne de longueur pour `Render`.

**Après** (nouvel item, clé 10, après l'item 9) :

```yaml
  # --- B5 capacity ---
  10:
    text: |-
      The style library shall state, for the function ``Render`` (llr_26_style_render.1), the precondition
      ``Text'Length <= Natural'Last - H``, where ``H`` is ``0`` when ``Render`` emits no SGR sequence
      and ``Max_Render_Overhead`` (58 octets) otherwise, and shall guarantee that the returned string
      length lies in ``Text'Length .. Text'Length + H``.
    parent_req:
      - hlr_11_style.1
    verification: test
    implemented_by:
      - Aclida.Style.Render
      - Aclida.Style.Max_Render_Overhead
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
```

Justification : 58 octets = plus long préfixe SGR (fg + bg truecolor + attributs) + reset `ESC[0m`.
Le chiffre est à confirmer contre le corps (voir §7).

---

## 2. `llr_27_style_hyperlink.yaml`

### 2.1 Item 7 — recadrage « no length cap »

**Avant** (extrait, l.~180) :

```
      validation, no scheme requirement, no length cap and no C1-control check.
```

**Après** :

```
      validation, no scheme requirement, no URL length limit (the byte capacity of the result is governed
      by llr_27_style_hyperlink.9) and no C1-control check.
```

Le texte ne change que sur la portée : `Url_Text` n'a pas de limite de *validation*. La limite de
*capacité* (octets du résultat) passe dans l'item 9. Aucun changement de comportement.

### 2.2 Item 9 — réserve et précondition (ajout, clé 9)

**Avant** : aucune borne de capacité sur `Hyperlink` / `Try_Hyperlink`.

**Après** :

```yaml
  # --- B5 capacity ---
  9:
    text: |-
      The style library shall reserve, for the functions ``Hyperlink`` and ``Try_Hyperlink``
      (llr_27_style_hyperlink.7), ``H`` octets of overhead on the emitted string, with ``H = 14``
      when an OSC 8 sequence is emitted, ``H = 3`` for ``Text_Then_URL`` (the two characters ``" ("``
      and the closing ``")"``), and ``H = 0`` for ``Plain_Text``; the library shall state the
      preconditions ``Url_Text'Length <= Natural'Last - H`` and then
      ``Label_Text'Length <= Natural'Last - H - Url_Text'Length``, and shall guarantee that the returned
      string length is at most ``Url_Text'Length + Label_Text'Length + H``, and exactly
      ``Label_Text'Length`` when ``H = 0``.
    parent_req:
      - hlr_11_style.8
    verification: test
    implemented_by:
      - Aclida.Style.Hyperlink
      - Aclida.Style.Try_Hyperlink
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
```

Note : le `H = 14` de l'OSC 8 se décompose en `ESC]8;;` (5) + `ESC\` (2) à l'ouverture,
puis `ESC]8;;` (5) + `ESC\` (2) à la fermeture ; c'est une constante exacte, pas une majoration.

Point de conception (§7) : la Pre utilise `H` du branchement effectivement choisi
(fonction de `Capabilities` et `Fallback_Policy`) ou le maximum `14`. Le brouillon retient le
branchement exact ; le maximum est plus simple mais refuse à tort des entrées légitimes en `Plain_Text`.

---

## 3. `llr_32_reflow_wrap.yaml` — item 9 (ajout)

**Avant** : `Wrap` n'a que `Pre => Width (Options) >= 1` (aclida-reflow.ads:210).

**Après** :

```yaml
  # --- B5 capacity ---
  9:
    text: |-
      The reflow library shall state, for the function ``Wrap`` (llr_32_reflow_wrap.1), the
      preconditions ``Width (Options) >= 1`` and then ``Wrap_Fits (Text, Options)``, where
      ``Wrap_Fits`` holds exactly when ``Wrap_Bytes (Text, Options) <= Natural'Last``, and shall
      guarantee that the length of the returned string equals ``Wrap_Bytes (Text, Options)``.
    parent_req:
      - hlr_12_reflow.1
    verification: test
    implemented_by:
      - Aclida.Reflow.Wrap
      - Aclida.Reflow.Wrap_Fits
      - Aclida.Reflow.Wrap_Bytes
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
```

`Wrap_Bytes` est la fonction exacte de longueur de sortie. Elle dépend des options (`Tab_Width`,
`Preserve_Ansi`, indents) : elle doit être calculable sans allouer le résultat.
Le corps (`Init_Raw`, Q-B5-2) n'est pas couvert ici : voir §7.

---

## 4. `llr_33_reflow_fill.yaml` — item 6 (ajout)

**Après** :

```yaml
  # --- B5 capacity ---
  6:
    text: |-
      The reflow library shall state, for the function ``Fill`` (llr_33_reflow_fill.1), the
      preconditions ``Width (Options) >= 1`` and then ``Fill_Fits (Text, Options)``, where
      ``Fill_Fits`` holds exactly when ``Fill_Bytes (Text, Options) <= Natural'Last``, and shall
      guarantee that the length of the returned string equals ``Fill_Bytes (Text, Options)``.
    parent_req:
      - hlr_12_reflow.3
    verification: test
    implemented_by:
      - Aclida.Reflow.Fill
      - Aclida.Reflow.Fill_Fits
      - Aclida.Reflow.Fill_Bytes
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
```

`Fill_Bytes` = somme des `Wrap_Bytes` des paragraphes + séparateurs (N lignes vides → N LF conservés).

---

## 5. `llr_34_reflow_indent_dedent.yaml` — item 5 (ajout, `Indent` seulement)

**Après** :

```yaml
  # --- B5 capacity ---
  5:
    text: |-
      The reflow library shall state, for the function ``Indent`` (llr_34_reflow_indent_dedent.1), the
      precondition ``Prefix'Length = 0 or else Nonblank_Count (Text) <= (Natural'Last - Text'Length) /
      Prefix'Length``, where ``Nonblank_Count (Text)`` is the number of lines that ``Indent`` prefixes,
      and shall guarantee that the length of the returned string equals
      ``Text'Length + Nonblank_Count (Text) * Prefix'Length``.
    parent_req:
      - hlr_12_reflow.4
    verification: test
    implemented_by:
      - Aclida.Reflow.Indent
      - Aclida.Reflow.Nonblank_Count
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
```

`Dedent` n'est pas touché : il réduit la longueur, pas de borne à poser.
Division entière : `N * P <= M - T` ⇔ `N <= (M - T) / P` (exact en entiers).

---

## 6. `llr_41_terminal_capacity.yaml` — nouveau fichier

Aucune LLR ne couvre aujourd'hui `Aclida.Terminal` (`Concat`, `Append_Newline`, `Indent`, `Repeat_Plain`).
`hlr_11_style.yaml` mentionne le terminal (l.11, 14) mais sans opération de tampon. Proposition :
créer `requirements/llr/llr_41_terminal_capacity.yaml`, suivant le modèle des fichiers `llr_3x`.

```yaml
# Low-level requirements for the terminal buffer capacity (ADR-0019, Aclida.Terminal).
visibility: api
context: |-
  Byte-capacity preconditions of the Terminal_Buffer growing operations.
description:
  1:
    text: |-
      The terminal library shall state, for the functions ``Concat`` and ``"&"`` (ADR-0019), the
      precondition ``Byte_Length (R) <= Natural'Last - Byte_Length (L)``, and shall guarantee that the
      byte length of the result equals ``Byte_Length (L) + Byte_Length (R)``.
    parent_req:
      - hlr_11_style.1
    verification: test
    implemented_by:
      - Aclida.Terminal.Concat
      - Aclida.Terminal.Byte_Length
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
  2:
    text: |-
      The terminal library shall state, for the function ``Append_Newline``, the precondition
      ``Byte_Length (B) < Natural'Last``, and shall guarantee that the byte length of the result equals
      ``Byte_Length (B) + 1``.
    parent_req:
      - hlr_11_style.1
    verification: test
    implemented_by:
      - Aclida.Terminal.Append_Newline
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
  3:
    text: |-
      The terminal library shall state, for the function ``Indent`` (ADR-0019), the precondition
      ``By <= (Natural'Last - Byte_Length (B)) / Indent_Count (B)``, where ``Indent_Count (B)`` is one
      plus the number of non-terminal line feeds of ``B``, and shall guarantee that the byte length of
      the result equals ``Byte_Length (B) + By * Indent_Count (B)``.
    parent_req:
      - hlr_11_style.1
    verification: test
    implemented_by:
      - Aclida.Terminal.Indent
      - Aclida.Terminal.Indent_Count
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
  4:
    text: |-
      The terminal library shall state, for the function ``Repeat_Plain``, the precondition
      ``N <= Natural'Last / C'Length`` in addition to the existing preconditions (``C'Length > 0`` and
      ``C`` holding a single code point), and shall guarantee that the byte length of the result equals
      ``N * C'Length``.
    parent_req:
      - hlr_11_style.1
    verification: test
    implemented_by:
      - Aclida.Terminal.Repeat_Plain
    meta:
      origin: synthesized
      priority: must
      status: draft
      decision: "B5 = A (2026-12-08) ; Q-B5-1 (à venir)"
```

`parent_req` : `hlr_11_style.1` est un placeholder. Le bon parent (HLR terminal, ou nouvel HLR)
reste à choisir (§7). `Byte_Length` et `Indent_Count` sont de nouvelles fonctions publiques.

---

## 7. Points incertains (à trancher avant passage en `approved`)

1. **Q-B5-1 non tranchée** : tout ce brouillon suppose A. Si B ou C, les Pre et Post changent entièrement.
2. **Date** : `meta.decision` cite `2026-12-08` (brief) ; `questions.md` date Q-B5-1 du `2026-12-11`.
   À corriger dans un seul sens avant commit.
3. **H de `Hyperlink`** : Pre sur le `H` du branchement exact (retenu) ou sur le maximum `14`.
4. **Post exacts `Wrap_Bytes` / `Fill_Bytes`** : coût de preuve élevé. Alternative : Post majorée
   (`<= borne`), comme dans la forme B.
5. **Terminal `Indent`** : formule `Indent_Count = 1 + LF non terminaux` à vérifier contre le corps
   (le saut de ligne final et les lignes vides).
6. **Parent HLR** de `llr_41` : `hlr_11_style.1` est un placeholder. Un nouvel HLR « terminal buffer
   capacity » est peut-être préférable (décision humaine, CONOPS).
7. **Constante 58** (`Max_Render_Overhead`) : à confirmer par calcul du pire préfixe SGR.
8. **Nouveaux symboles publics** (`Byte_Length`, `Indent_Count`, `Nonblank_Count`, `Wrap_Bytes`,
   `Fill_Bytes`, `*_Fits`, `Max_Render_Overhead`) : chacun nécessite une entrée d'API et, selon la
   politique du dépôt, éventuellement un ADR.
9. **Q-B5-2 (défauts AoRTE du corps de `Wrap`/`Fill`)** : non couvert par ce brouillon ; aucune LLR
   de comportement n'est proposée ici pour `Init_Raw` ni pour la troncature silencieuse de `Tokens_Out`.
10. **Propagation** `Style_Seam.Render` (`libs/cli`, package privé) : la Pre se répercute sur les
    appelants ; hors LLR, traité dans le plan (E5).
