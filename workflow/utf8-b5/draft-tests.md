# Brouillon de tests — lot B5 (seuils de capacité, sans grosse allocation)

> **HYPOTHÈSE Q-B5-1 = A, non décidée.** Tests dérivés des items de `draft-llr.md` (forme A).
> Aucun fichier de test n'est modifié. Rien n'est committé.

## 1. Contrainte centrale : atteindre M sans allouer

`M = Natural'Last = 2 147 483 647`. Une chaîne de longueur ~M occupe ~2 Gio : interdit.

Trois classes de tests :

- **A. Paramètre scalaire** : `Repeat_Plain (N)`, `Terminal.Indent (By)`. N ou By proches de M,
  objet d'entrée petit. Pre observable par `Assertion_Error`.
- **B. Prédicat pur** : `*_Fits (…)`, `*_Bytes`, constantes. Arguments `Natural` scalaires, pas de
  tampon. Pas de Pre déclenchée.
- **C. Post sur petite entrée** : `Concat`, `Wrap`, `Fill`, `Indent`, `Hyperlink`. Longueur exacte.

Conséquences :

- **Côté « passe » d'une frontière** (ex. `N = M / C'Length` exactement) ferait allouer ~2 Gio.
  Jamais testé directement : couvert par le prédicat (classe B).
- **`Render` et `Hyperlink`** : la Pre porte sur `Text'Length` / `Url_Text'Length`, donc sur un objet
  de longueur ~M. Pas de violation observable ; seule la classe B est possible.
- **`Concat`, `Append_Newline`, `Indent` (réflow)** : idem, la Pre porte sur une longueur de tampon ou de texte.

### 1.1 Prédicats et constantes à exposer (dépendance de ce plan)

Les tests B exigent des fonctions publiques, ou un test seam (pattern `aclida-*_test_seam.ads`
déjà utilisé dans `libs/cli`). Liste minimale, à valider avec `draft-llr.md` §7 :

- `Aclida.Style` : `Max_Render_Overhead : constant := 58`, `Render_Fits (Text_Length, Style, Caps)`,
  `Hyperlink_Reserve (Fallback, Osc8_Emitted) : Natural` (14 / 3 / 0), `Hyperlink_Fits (U, L, H)`.
- `Aclida.Terminal` : `Byte_Length (B)`, `Indent_Count (B)`, `Concat_Fits (L_Bytes, R_Bytes)`,
  `Newline_Fits (Bytes)`, `Indent_Fits (Bytes, Lines, By)`, `Repeat_Fits (N, C_Length)`.
- `Aclida.Reflow` : `Wrap_Fits`, `Fill_Fits`, `Wrap_Bytes`, `Fill_Bytes`, `Nonblank_Count`,
  `Indent_Fits_Bytes (Text_Length, Nonblank, Prefix_Length)`.

Sans ces fonctions, les tests B n'existent pas : le plan se réduit aux classes A et C.

### 1.2 Convention de Pre observée

Modèle déjà utilisé dans `libs/cli/tests/src/aclida_arity_tests.adb` (vers l.839) :

```ada
begin
   declare
      Unused : constant Terminal_Buffer := Repeat_Plain ("é", Natural'Last / 2 + 1);
   begin
      Assert (False, "Pre violée : Repeat_Plain doit lever Assertion_Error");
   end;
exception
   when Ada.Assertions.Assertion_Error =>
      null;
end;
```

`Assert (False, …)` lève `Assertion_Failed`, pas `Assertion_Error` : il n'est pas avalé.
Ce test ne passe que si la Pre est active, soit **build debug, `-gnata`**. En release sans `-gnata`
il échoue : soit le gpr de test force `-gnata`, soit ces tests sont exclus en release (à vérifier).

**Garde-fou mémoire** : aucun test n'appelle l'opération côté « passe » à la frontière. Les tests
de classe A n'appellent que le côté **violation**.

---

## 2. Tests proposés

Convention `--@covers` : première ligne éditable du corps, format `--@covers llr_<fichier>.<clé>`.
Chaque test cite la clause précise qu'il assert.

Suites cibles existantes :

- `libs/style/tests/src/` : `aclida_style_render_tests.adb`, `aclida_style_hyperlink_tests.adb`,
  `aclida_style_high_bounds_tests.adb`.
- `libs/aclida_terminal/tests/src/` : `aclida_terminal_tests.adb` (Concat, Append_Newline, Indent,
  Repeat_Plain), `aclida_terminal_high_bounds_tests.adb` (bornes).
- `libs/reflow/tests/src/` : `aclida_reflow_wrap_tests.adb`, `aclida_reflow_fill_tests.adb`,
  `aclida_reflow_indent_dedent_tests.adb`, `aclida_reflow_high_bounds_tests.adb`.

Légende : **Pre observée** = oui si `Assertion_Error` est levée et attrapée ; non pour prédicat ou Post.

### 2.1 Style : `Render` et `Hyperlink` (8 tests)

- **S1 `Test_Render_Fits_Boundary`** (`aclida_style_high_bounds_tests.adb`), Render, Pre observée : non.
  - Assertion : style avec SGR, caps couleur : `Render_Fits (M - 58, …) = True`,
    `Render_Fits (M - 57, …) = False`. `Default_Style` sans couleur (`H = 0`) : `Render_Fits (M, …) = True`.
  - `--@covers llr_26_style_render.10`
- **S2 `Test_Render_Max_Overhead_Constant`** (`aclida_style_render_tests.adb`), Pre observée : non.
  - Assertion : `Max_Render_Overhead = 58`.
  - `--@covers llr_26_style_render.10`
- **S3 `Test_Render_Post_Length_Bounded`** (`aclida_style_render_tests.adb`), Pre observée : non.
  - Assertion : `Render (Styled (bold, truecolor), "a")'Length` dans `1 .. 1 + 58` ;
    `Render (Default_Style, "a") = "a"`.
  - `--@covers llr_26_style_render.10`
- **S4 `Test_Hyperlink_Reserve_Plain_Text`** (`aclida_style_hyperlink_tests.adb`), Pre observée : non.
  - Assertion : `Hyperlink ("u", "l", caps, Plain_Text) = "l"` (longueur 1 = L + 0).
  - `--@covers llr_27_style_hyperlink.9`
- **S5 `Test_Hyperlink_Reserve_Text_Then_URL`** (`aclida_style_hyperlink_tests.adb`), Pre observée : non.
  - Assertion : `Hyperlink ("u", "l", caps, Text_Then_URL) = "l (u)"` (longueur 5 = U + L + 3).
  - `--@covers llr_27_style_hyperlink.9`
- **S6 `Test_Hyperlink_Reserve_Osc8`** (`aclida_style_hyperlink_tests.adb`), Pre observée : non.
  - Assertion : caps OSC 8, `U = 1`, `L = 1` : longueur 16 = 1 + 1 + 14 (séquence exacte à vérifier).
  - `--@covers llr_27_style_hyperlink.9`
- **S7 `Test_Hyperlink_Fits_Boundary`** (`aclida_style_high_bounds_tests.adb`), Pre observée : non.
  - Assertion : `Hyperlink_Fits (U => M - 14, L => 0, H => 14) = True` ;
    `Hyperlink_Fits (M - 14, 1, 14) = False`. Prédicat seul.
  - `--@covers llr_27_style_hyperlink.9`
- **S8 `Test_Hyperlink_Url_Length_Not_Capped`** (`aclida_style_hyperlink_tests.adb`), Pre observée : non.
  - Assertion : `Url_Text` de 300 octets sans caractère de contrôle : `Try_Hyperlink` renvoie `Ok`.
    Garde-fou du recadrage de l'item 7.
  - `--@covers llr_27_style_hyperlink.7`

### 2.2 Terminal : `Concat`, `Append_Newline`, `Indent`, `Repeat_Plain` (10 tests)

- **T1 `Test_Concat_Fits_Boundary`** (`aclida_terminal_high_bounds_tests.adb`), Pre observée : non.
  - Assertion : `Concat_Fits (M - 1, 1) = True`, `Concat_Fits (M - 1, 2) = False`, `Concat_Fits (M, 0) = True`.
  - `--@covers llr_41_terminal_capacity.1`
- **T2 `Test_Concat_Post_Byte_Sum`** (`aclida_terminal_tests.adb`), Pre observée : non.
  - Assertion : `Byte_Length (Plain ("ab") & Plain ("c")) = 3`.
  - `--@covers llr_41_terminal_capacity.1`
- **T3 `Test_Append_Newline_Fits_Boundary`** (`aclida_terminal_high_bounds_tests.adb`), Pre observée : non.
  - Assertion : `Newline_Fits (M - 1) = True`, `Newline_Fits (M) = False` (cas `Byte_Length (B) < M`).
  - `--@covers llr_41_terminal_capacity.2`
- **T4 `Test_Append_Newline_Post_Plus_One`** (`aclida_terminal_tests.adb`), Pre observée : non.
  - Assertion : `Byte_Length (Append_Newline (Plain ("ab"))) = 3`.
  - `--@covers llr_41_terminal_capacity.2`
- **T5 `Test_Indent_Pre_Violated_At_Natural_Last`** (`aclida_terminal_high_bounds_tests.adb`), Pre observée : **oui**.
  - Assertion : `Indent (Plain ("a"), Natural'Last)` lève `Assertion_Error` (borne = M - 1).
  - `--@covers llr_41_terminal_capacity.3`
- **T6 `Test_Indent_Post_Counts_Non_Terminal_Lines`** (`aclida_terminal_tests.adb`), Pre observée : non.
  - Assertion : `Indent (Plain ("a" & LF & "b"), 2)` : longueur 7 = 3 + 2 × 2 ; contenu
    `"  a\n  b"` (à confirmer contre le corps).
  - `--@covers llr_41_terminal_capacity.3`
- **T7 `Test_Indent_Fits_Boundary`** (`aclida_terminal_high_bounds_tests.adb`), Pre observée : non.
  - Assertion : `Indent_Fits (Bytes => M - 1, Lines => 1, By => 1) = True` ; `(M - 1, 1, 2) = False`.
  - `--@covers llr_41_terminal_capacity.3`
- **T8 `Test_Repeat_Plain_Pre_Violated_Above_Bound`** (`aclida_terminal_high_bounds_tests.adb`), Pre : **oui**.
  - Assertion : `Repeat_Plain ("é", Natural'Last / 2 + 1)` lève `Assertion_Error` (`C'Length = 2`,
    borne = M / 2). La Pre existante `Sequence_Width_At (C, 0) = C'Length` est satisfaite par `"é"`.
  - `--@covers llr_41_terminal_capacity.4`
- **T9 `Test_Repeat_Plain_Post_Length`** (`aclida_terminal_tests.adb`), Pre observée : non.
  - Assertion : `Byte_Length (Repeat_Plain ("é", 3)) = 6`.
  - `--@covers llr_41_terminal_capacity.4`
- **T10 `Test_Repeat_Fits_Boundary`** (`aclida_terminal_high_bounds_tests.adb`), Pre observée : non.
  - Assertion : `Repeat_Fits (N => M / 2, C_Length => 2) = True` ; `(M / 2 + 1, 2) = False` ; `(M, 1) = True`.
    Prédicat seul.
  - `--@covers llr_41_terminal_capacity.4`

Note : T5 et T8 n'allouent rien, la Pre étant évaluée avant le corps (scalaires seuls).
`"ab"` ne satisferait pas la Pre existante de `Repeat_Plain` : à éviter.

### 2.3 Réflow : `Wrap`, `Fill`, `Indent` (8 tests)

- **R1 `Test_Wrap_Pre_Violated_Tab_Width_Max`** (`aclida_reflow_high_bounds_tests.adb`), Pre : **oui**.
  - Assertion : `Wrap ("\t", Make_Wrap_Options (Tab_Width => Positive'Last))` lève `Assertion_Error`.
  - `--@covers llr_32_reflow_wrap.9`
- **R2 `Test_Wrap_Fits_Predicate_Tab_Width`** (`aclida_reflow_wrap_tests.adb`), Pre observée : non.
  - Assertion : `Wrap_Fits ("\t", Tab_Width => Positive'Last) = False` ; avec défaut `= True`.
  - `--@covers llr_32_reflow_wrap.9`
- **R3 `Test_Wrap_Post_Length_Equals_Wrap_Bytes`** (`aclida_reflow_wrap_tests.adb`), Pre observée : non.
  - Assertion : `Wrap ("ab cd", Width => 2) = "ab\ncd"`, longueur 5 = `Wrap_Bytes`.
  - `--@covers llr_32_reflow_wrap.9`
- **R4 `Test_Fill_Pre_Violated_Tab_Width_Max`** (`aclida_reflow_high_bounds_tests.adb`), Pre observée : **oui**.
  - Assertion : `Fill ("\t", Tab_Width => Positive'Last)` lève `Assertion_Error`.
  - `--@covers llr_33_reflow_fill.6`
- **R5 `Test_Fill_Fits_Predicate_Tab_Width`** (`aclida_reflow_fill_tests.adb`), Pre observée : non.
  - Assertion : `Fill_Fits ("\t", Tab_Width => Positive'Last) = False` ; avec défaut `= True`.
  - `--@covers llr_33_reflow_fill.6`
- **R6 `Test_Fill_Post_Length_Equals_Fill_Bytes`** (`aclida_reflow_fill_tests.adb`), Pre observée : non.
  - Assertion : `Fill ("a\n\nb", Width => 1)` : longueur = `Fill_Bytes (…)` ; deux LF de séparation conservés.
  - `--@covers llr_33_reflow_fill.6`
- **R7 `Test_Indent_Fits_Boundary`** (`aclida_reflow_indent_dedent_tests.adb`), Pre observée : non.
  - Assertion : `Indent_Fits_Bytes (T => M - 1, N => 1, P => 1) = True` ; `(M - 1, 1, 2) = False` ;
    `(0, 0, M) = True`.
  - `--@covers llr_34_reflow_indent_dedent.5`
- **R8 `Test_Indent_Post_Length_Counts_Nonblank_Lines`** (`aclida_reflow_indent_dedent_tests.adb`), Pre observée : non.
  - Assertion : `Indent ("a\n\n  b", "> ") = "> a\n\n>   b"`, longueur 10 = 6 + 2 × 2.
  - `--@covers llr_34_reflow_indent_dedent.5`

Note R1, R4 : elles supposent que `Tab_Width` entre dans la formule de longueur (tabulation étendue sur
`Tab_Width + 1`, cf. Q-B5-2 : tampons `n × (Tab_Width + 1) + 2`). Si le corps borne l'expansion par `Width`,
R1, R2, R4 et R5 deviennent sans objet : il faut un autre multiplicateur scalaire.

---

## 3. Bilan

- Style : 8 tests, 0 Pre observée.
- Terminal : 10 tests, 2 Pre observées (T5, T8).
- Réflow : 8 tests, 2 Pre observées (R1, R4).
- **Total : 26 tests, 4 Pre observées.**

Côté « passe » des frontières (M exactement, M-1 / M+1 via tampon) : **aucun test direct** ;
couvert par les prédicats (classe B) et les Post sur petites entrées (classe C).

## 4. Points incertains

1. Q-B5-1 non tranchée : ces tests supposent la forme A. Si B ou C, les prédicats changent.
2. Les prédicats `*_Fits`, `*_Bytes`, `Byte_Length`, `Indent_Count`, `Nonblank_Count` sont des API
   publiques nouvelles. Alternative : test seam (`aclida-terminal-*_test_seam.ads`) sans exposer les
   helpers. Décision humaine.
3. Pre observables (T5, T8, R1, R4) dépendent du build `-gnata`. Vérifier que les gpr de tests
   activent `-gnata` en release, sinon exclure ces 4 tests du build release.
4. À vérifier à l'écriture : séquence OSC 8 exacte (S6), contenu de `Indent` avec LF (T6), formule de
   tabulation dans `Wrap_Bytes` (R1, R4).
5. Chaque test porte un `--@covers` réel, pas `none: TAG-GAP` comme les tests de bornes existants :
   chaque borne a désormais sa LLR.
