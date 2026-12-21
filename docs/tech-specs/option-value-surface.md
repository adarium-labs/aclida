# Technical Specification: Option Value Surface (Option_Arity, Optional Values, Delimiters, Default Hints, Empty Values)

**Requirements:** FUNC-PARSE-029, FUNC-PARSE-030, FUNC-HELP-020, FUNC-HELP-021, FUNC-SHELL-020,
REQ-IRJSON-018, REQ-MAN-010, REQ-MAN-011, REQ-MKDN-007 (new); FUNC-PARSE-015, FUNC-PARSE-023,
FUNC-PARSE-024, FUNC-SHELL-002-H, FUNC-SHELL-003-F (amended)
**Design:** ADR-0031 (authoritative, accepted), builds on ADR-0029. Fixes KI-008, KI-012, KI-015
and the empty-value point of KI-036.
**Date:** 2026-10-01
**Status:** Draft

## 1. Overview

ADR-0031 closes the option value surface in five points. This lot implements them on every
surface at once (parsing, binding, help, IR, man, Markdown, completion):

- **`Option_Arity`** (KI-008). A derived type of `Aclida.CLI.Arity.Arity` with a predicate
  `minimum >= 1`. `Optional`, `Any_Count` and `At_Most` become abstract for it, so passing them
  to an option factory does not compile. Every option factory takes it.
- **Optional-value options** (KI-015). `Create_Optional_Value_Option`, four overloads per typed
  generic. Only an attached value is a value (`--color=never`, `-cnever`, `-c=never`). A bare
  `--color` binds the declared implicit value(s), with the command line as source. The next word
  is never consumed.
- **Declared delimiters** (KI-015, FUNC-PARSE-015). `Delimiters : Delimiter_Set` (a string literal type,
  see "Ergonomics follow-up" in §3) on `Create_Option` and `Create_Optional_Value_Option`. The first character is canonical, the
  others are alternatives. Each value word is split, empty fields are kept, and the values after
  splitting count toward the per-occurrence arity. `Word_Capture` (`One_Word` by default,
  `Variadic` on request) decides how many words one occurrence takes. `Set_List_Delimiter` and
  `Lexer.Split_Value` are removed.
- **`Default_Hint`** (KI-012). A display-only default text on the overloads that take no
  default. It is rendered as `[default: <hint>]` everywhere and emitted as
  `x-aclida-default-hint`. It never binds a value.
- **Explicit empty values** (KI-036). An empty argv element is a token wherever a value is
  expected. `Has_Value` comes from the presence of a value token, not from its length.

Design principles:

1. **Split, count, convert.** For every source (command line, environment, provider), the
   binder first splits a raw element on the declared delimiters, then counts the fields toward
   the occurrence, then converts each field through `Add_Value_From_String`. One helper does the
   split for all sources (§4.7.3).
2. **Implicit values are stored as text**, like declared defaults: the typed factory renders
   them once with the image function that `Get_Default_Value` already uses. The non-generic
   binder then replays them through `Add_Value_From_String`, exactly as `Apply_Defaults` does.
   No new dispatching primitive is needed in the six generics.
3. **The token shape belongs to the parser, not to the lexer.** A short option that takes a
   value takes the rest of its cluster, whether the value is required or optional. Only the
   parser decides whether a missing attached value means "take the next word" (required) or
   "bare occurrence" (optional). The lexer table (`Lexer_Option_Def`) does not change.
4. **Derived surfaces read declared facts.** Help, IR and completion read `Is_Optional_Value`,
   `Get_Delimiters`, `Get_Word_Capture` and `Get_Default_Hint`. None of them re-derive these
   facts from the arity.

**Deviations from the ADR text, decided here** (see §8 for the open ones):

- `Option_Arity` is declared **after the arity queries** (`Minimum_Required`,
  `Maximum_Allowed`, `Validate_Arity`, `Satisfies_Arity`, `Describe_Arity`), not right after the
  constructors. Otherwise the queries would not be inherited, contrary to FUNC-PARSE-024
  ("every arity constructor and query SHALL be inherited"). Consequence: 29 test call sites of
  the form `Query (Constructor (...))` become ambiguous and need a qualification (§7.2).
  Verified by prototype (§5.1).
- The splitter is a new **code-point** function, `Aclida.CLI.Arity.Split_Delimited` (fields) and `Field_Count_Up_To` (count), not
  `Split_By_Char`. `Split_By_Char` handles one character only, works on bytes under the
  `standard` backend, returns zero values for `""` (FUNC-PARSE-030 requires one empty value)
  and is capped at `Max_Values = 256`. `Split_By_Char` and `Split_By_Delimiter` stay as they
  are (FUNC-ENV-009).
  Note (KI-046 L5, 2026-11-19): the byte description of `Split_By_Char` above is the state before L5.
  `Split_By_Char` now converts its value once through the conversion seam and splits code points on
  every back end; `Split_By_Delimiter` keeps its results. Its proof status is in `docs/proof/boundaries.md`
  (B-ARITY-1).
- `Default_Hint` is the **last** parameter of the no-default overloads, in the slot that
  `Default` / `Defaults` hold in the other overloads. The ADR listing put it after
  `Implicit_Value` only as an illustration.
- The short form `-o=value` strips the `=` for **every** value-taking short option. Today a
  required-value option receives `=value` (verified: `git_like_app commit -m=hello` prints
  `=hello`). clap behaves the same way (`parser.rs:972`).

## 2. Affected Packages

| Unit (file) | Change |
|---|---|
| `Aclida.CLI.Arity` (`aclida-cli-arity.ads/.adb`, SPARK) | `Option_Arity`; `Optional` / `Any_Count` / `At_Most` declared after it (not inherited); `Word_Capture_Mode`; `Minimum_Required` / `Maximum_Allowed` as expression functions; `Post` on `Required`, `One_Plus`, `At_Least`; `Split_Delimited` / `Field_Count_Up_To` |
| `Aclida.CLI.Arguments` (`.ads/.adb`) | `Single_Value_Arity : Option_Arity`; `Default_Hint` on `Abstract_Argument`; `Delimiters`, `Word_Capture`, `Implicit_Values` on `Option`; accessors (§4.2); `Split_Option_Value`; `Captures_Following_Words`; `Has_Consistent_Value_Surface`; removal of `Set_List_Delimiter` / `Get_List_Delimiter` / `List_Delimiter`; `One_Word` / `Variadic` re-exports; `Exactly` / `At_Least` / `In_Range` / `One_Plus` option arity re-exports; `Hint_Text` and `Delimiter_Set` literal types |
| `Aclida.CLI.Types.Constrained.{Strings,Integers,Floats,Fixed_Point,Modular,Enumerations}` | 3 `Create_Option` (new type and parameters); **4 new** `Create_Optional_Value_Option`; `Default_Hint` on the no-default `Create_Environment_Variable` |
| `Aclida.CLI.Types.Constrained.Booleans` | `Default_Hint` on `Create_Environment_Variable` (its only, no-default, overload) |
| `Aclida.CLI.Command.Options` | `Make_Multi_Option (Value_Arity : Option_Arity := One_Plus)` |
| `Aclida.CLI.Parsing.Lexer` (SPARK) | Empty argv element becomes an `Argument` token; `=` stripped after a value-taking short option; `Split_Value` and `Value_Delimiter` removed |
| `Aclida.CLI.Parsing.AST` (SPARK) | `Make_Option`: `Has_Value => True`; `Make_Option_No_Value` gains `Position`, `Name_Loc` |
| `Aclida.CLI.Parsing.Parser` (SPARK) | `Option_Def.Optional_Value`, `Option_Def.Delimiters`; `Def_*` parameters; bare occurrence; same-element attachment rule; field-counting variadic loop |
| `Aclida.CLI.Commands.Root_Command` (`.ads/.adb`) | `Add_Option` precondition; registry mirror (`Sync_Option_To_Command`); Step 4 defs and spelling shape; Step 7.4 split / implicit binding; env and provider elements; FUNC-PARSE-023 hint; env-entity IR feed |
| `Aclida.CLI.Help` / `.Builder` / `.Layout` / `.Renderer` | `Annot_Delimiters`; `[=<META>]` placeholder; default hint |
| `Aclida.CLI.Help` (legacy `Format_Option_Or_Flag`, `Format_Argument`, deleted by Track 2 A20) | Default hint only (via `Get_Default_Display`) |
| `Aclida.CLI.Command.Serialization` | Holder facets, `x-aclida-default-hint` on options and environment entries, real holder minimum |
| `Aclida.CLI.Completion.Engine` | Word normalisation, attached values, delimiter prefix, bare optional values |
| `libs/cli/po/aclida_cli.pot`, `docs/tech-specs/i18n.md` §4.6 | 3 new msgids (§4.13) |
| `libs/docgen` (`json_reader`, `model`, `man_renderer`, `markdown_renderer`, `command`, `options`) | Reader facets, rendering, aclida-doc declarations (KI-012) |
| Examples | `ls_like`, `options_demo`, `git_like_app`, `doc_producer_demo`, `completion_demo` (§7.4) |

## 3. Type Design

### 3.1 `Aclida.CLI.Arity` (SPARK)

Order inside the visible part (all existing declarations keep their place):

1. `Arity_Kind`, `Arity` (unchanged; discriminant default `Zero_Or_One`).
2. Constructors (unchanged), with new `Post` contracts on `Required`
   (`Kind = Exactly_N and Exact_Count = 1`), `One_Plus` (`Kind = One_Or_More`) and `In_Range`
   (it already has one). `At_Least` already has one.
3. `Arity_Result`, `Valid_Arity` (unchanged).
4. Queries. `Validate_Arity` and `Satisfies_Arity` are unchanged. **`Minimum_Required` and
   `Maximum_Allowed` become expression functions** in the spec, moved from the body (§5).
   `Describe_Arity` is unchanged.
5. **New, right after `Describe_Arity`:**

```ada
--  The arity of ONE occurrence of an option: minimum at least 1
--  (FUNC-PARSE-024).  Every constructor and query above is inherited.
type Option_Arity is new Arity
with Dynamic_Predicate => Minimum_Required (Arity (Option_Arity)) >= 1;

--  Positional-only constructors, declared AFTER the derivation: they stay
--  primitives of Arity and are not inherited (compile error for options).
--  (Moved here from the constructor section; until 2026-10-02 they were
--  abstract overrides.)
function Optional return Arity;
function Any_Count return Arity;
function At_Most (N : Natural) return Arity;

--  Words taken by one occurrence of a delimited option (FUNC-PARSE-015).
type Word_Capture_Mode is (One_Word, Variadic);
```

6. `To_Validation_Result`, `Add_Arity_Result`, the delimiter section and the value-list section
   are unchanged. They take `Arity_Result` / `Arity` and are not inherited, which is harmless.
7. **New, at the end of the delimiter section** (code-point based, keeps empty fields, no cap):

```ada
--  The fields of Raw split on every character of Delimiters, the first
--  Limit kept (Limit = Positive'Last keeps all); spans are code points.
type Field_Span is record
   First : Positive;
   Last  : Natural;
end record;

type Delimited_Field is record
   Value : String_Type;
   Span  : Field_Span;
end record;

package Delimited_Field_Vectors is new
  SPARK.Containers.Formal.Unbounded_Vectors (Index_Type => Positive, Element_Type => Delimited_Field);

type Delimited_Split is record
   Fields    : Delimited_Field_Vectors.Vector;
   Truncated : Boolean := False;
end record;

function Split_Delimited (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Delimited_Split
with SPARK_Mode => Off;   --  one whole-value conversion of Raw

--  min (Total, Limit), Total = 1 + the number of delimiter code points in Raw.
--  The parser's bound: it does not build the fields.
function Field_Count_Up_To (Raw : String_Type; Delimiters : String_Type; Limit : Positive) return Positive
with Post => Field_Count_Up_To'Result <= Limit;
```

`Delimited_Field_Count`, `Delimited_Field` and `Delimited_Field_Span` were deleted in KI-046 L2 (pre-release; no compatibility shim). With empty `Delimiters`, the count is 1 and the field is `Raw`. The bodies decode `Raw` and
`Delimiters` once through `To_Wide_Wide_String`, compare code points, and rebuild each field with
`From_Wide_Wide_String`. This is correct on every backend, including non-ASCII delimiters under
`standard` (`.opencode/ada-lessons-learned.md`, String Types).

**No default initialisation.** The prototype shows that GNAT does **not** check the predicate of
`X : Option_Arity;` (the object silently gets `Zero_Or_One`). Rule: no object, component or
`out` parameter of type `Option_Arity` is ever declared without an initial value. Storage stays
`Arity` (§3.2). Only constants and `in` parameters with defaults use the type.

### 3.2 Argument records (private part of `aclida-cli-arguments.ads`)

```ada
type Abstract_Argument is abstract tagged record
   ...
   --  List_Delimiter removed (Set_List_Delimiter is gone, ADR-0031 §3)
   --  Display-only default text (FUNC-HELP-020); options and env entities
   Default_Hint : String_Type := Empty_String;
end record;

type Option is new Argument with record
   ...                                  --  Short_Name, Inheritable, Required
   --  Declared delimiters, canonical first (FUNC-PARSE-015); "" = none
   Delimiters      : String_Type := Empty_String;
   --  Words per occurrence of a delimited option (FUNC-PARSE-015)
   Word_Capture    : Aclida.CLI.Arity.Word_Capture_Mode := Aclida.CLI.Arity.One_Word;
   --  Implicit values of an optional-value option, rendered as text in
   --  declaration order; empty = the option requires its value (FUNC-PARSE-029)
   Implicit_Values : String_Type_Vectors.Vector;
end record;
```

`Argument_Arity` stays `Aclida.CLI.Arity.Arity`. Factories store `Arity (Arity_In)`.

### 3.3 Constants (`aclida-cli-arguments.ads`, "Common Arity Constants")

- `Single_Value_Arity : constant Aclida.CLI.Arity.Option_Arity := Aclida.CLI.Arity.Exactly (1);`
  It stays in `Aclida.CLI.Arguments`, where every factory default already names it; only its
  type changes. The inherited `Exactly` is chosen by the expected type.
- `Required_Single_Arity`, `Optional_Single_Arity` and `Flag_Arity_Constant` keep the type
  `Arity` (positionals, environment entities, flags).
- Re-exports, following the occurrence-policy precedent:
  `function One_Word return Aclida.CLI.Arity.Word_Capture_Mode renames Aclida.CLI.Arity.One_Word;`
  and the same for `Variadic`. Declarations can then write `Word_Capture => Args.Variadic`.

### 3.4 Parse tree (`aclida-cli-parsing-ast.ads`, SPARK)

- `Make_Option` keeps its profile. Its `Post` becomes `Make_Option'Result.Has_Value` (always
  True: a value token is present, whatever its length; FUNC-PARSE-030).
- `Make_Option_No_Value (Name; Is_Long := True; Position : Natural := 0; Name_Loc : Source_Loc :=
  No_Loc)` represents the **bare occurrence** of an optional-value option (`Has_Value = False`,
  `Is_Continuation = False`, `Value_Loc = No_Loc`).

### 3.5 Parser definition (`aclida-cli-parsing-parser.ads`)

```ada
type Option_Def is record
   Short_Name     : Character_Type;
   Long_Name      : String_Type;
   Requires_Value : Boolean;          --  takes a value (required OR optional)
   Is_Variadic    : Boolean;          --  captures the following bare words
   Description    : String_Type;
   Max_Values     : Positive;
   Level          : Natural := 0;
   Inherited      : Boolean := True;
   --  Optional value: only an attached value counts; a bare occurrence
   --  binds the implicit values (FUNC-PARSE-029)
   Optional_Value : Boolean := False;
   --  Declared delimiters: the variadic loop counts fields, not words
   --  (FUNC-PARSE-015 Variadic)
   Delimiters     : String_Type := Empty_String;
end record;
```

- `Is_Variadic` now means **"captures the following bare words"**. Step 4 sets it to
  `Args.Captures_Following_Words (Arg)` (§4.2). That is false for a `One_Word` delimited option
  and for an optional-value option, even when their arity maximum is greater than 1.
  `Args.Is_Variadic` (arity maximum > 1) keeps its meaning for help, IR and env decoding.
- `Def_Option`, `Def_Long_Option` and `Def_Short_Option` gain
  `Optional_Value : Boolean := False; Delimiters : String_Type := Empty_String` (last, with
  defaults: existing calls compile). `Options_Equal` compares the two new components. The
  `others => <>` aggregates (completion engine) stay valid.
- **`Lexer_Option_Def` is unchanged** (principle 3).

## 4. Interface Design

### 4.1 Arity queries on `Option_Arity`

Inherited, without conversion: `Minimum_Required (Arity_In)`, `Maximum_Allowed (Arity_In)`,
`Satisfies_Arity (Arity_In, N)`, `Validate_Arity`, `Describe_Arity`. The factory preconditions
below use them directly.

### 4.2 `Aclida.CLI.Arguments`: new and changed subprograms

All are class-wide, in the style of the existing accessors (setters on `Option'Class` /
`Abstract_Argument'Class`, getters on `Argument_Access`). Getters return the neutral value for
non-options.

| Subprogram | Contract / meaning |
|---|---|
| `procedure Set_Delimiters (Argument_Instance : in out Option'Class; Delimiters : String_Type)` | Stores the set as declared (order kept) |
| `function Get_Delimiters (Argument_Instance : Argument_Access) return String_Type` | `""` when none or not an option |
| `function Has_Delimiters (Argument_Instance : Argument_Access) return Boolean` | `Length (Get_Delimiters) > 0` |
| `function Canonical_Delimiter (Argument_Instance : Argument_Access) return Character_Type` | `Pre => Has_Delimiters`; the first code point (`Element` on the wide form) |
| `procedure Set_Word_Capture (... : in out Option'Class; Mode : Arity.Word_Capture_Mode)` / `function Get_Word_Capture (Argument_Access) return Arity.Word_Capture_Mode` | `One_Word` by default |
| `procedure Set_Optional_Value (... : in out Option'Class; Values : String_Type_Vectors.Vector)` | Makes the option optional and sets its implicit values; the empty vector is legal (ADR-0043 D16a). Called by the typed factories only |
| `function Is_Optional_Value (Argument_Access) return Boolean` | The stored optional-value fact: True for every optional-value option, whatever its implicit count (ADR-0043 D16a) |
| `function Implicit_Count (Argument_Access) return Natural` / `function Get_Implicit_Value (Argument_Access; Index : Positive) return String_Type` | `Pre => Index <= Implicit_Count` |
| `function Get_Implicit_Value_As_String (Argument_Access) return String_Type` | The implicit values joined with the canonical delimiter (one value: its text). This is the attached spelling that would bind the same values (`a,b` for `--tags=a,b`) |
| `procedure Set_Default_Hint (... : in out Abstract_Argument'Class; Hint : String_Type)` / `function Get_Default_Hint (Argument_Access) return String_Type` | Display text, verbatim |
| `function Get_Default_Display (Argument_Access) return String_Type` | `Get_Default_Value_As_String` when non-empty, else `Get_Default_Hint`. The **single** display source for help, legacy help and the env-entity feed |
| `function Captures_Following_Words (Argument_Access) return Boolean` | `Is_Option and then Is_Variadic and then not Is_Optional_Value and then (not Has_Delimiters or else Get_Word_Capture = Variadic)` |
| `function Split_Option_Value (Argument_Instance : Argument_Access; Raw : String_Type) return String_Type_Vectors.Vector` | The fields of `Raw` on the declared delimiters (`Arity.Delimited_Field`), `[Raw]` when none; `""` gives `[""]` |
| `function Has_Consistent_Value_Surface (Argument_Access) return Boolean` | Delimiters imply a maximum > 1; `Variadic` implies delimiters; for an optional-value option, a maximum > 1 implies delimiters and a non-empty implicit list satisfies the arity (an empty one is legal, D16a); `Required` implies an empty hint. Used by the `Add_Option` precondition, because `Set_Arity` / `Set_Required` remain public and can break a factory-checked declaration afterwards |
| **removed** `Set_List_Delimiter`, `Get_List_Delimiter` | Replaced by `Canonical_Delimiter` |

### 4.3 Typed factories (the six generics)

`T`, `Value_Vector` and `Argument_Access` are the generic's own names (`Aclida.UTF_8.UTF_8_String`,
ADR-0045, and the string vector for `Strings`). Common abbreviations below: `NUL = Character_Type'Val (0)`,
`Ari = Aclida.CLI.Arity`.

**`Create_Option`, three overloads.** The parameter list becomes:

```ada
(Long_Name           : Aclida.UTF_8.UTF_8_String := "";
 Short_Name          : Character_Type := NUL;
 Description         : Aclida.UTF_8.UTF_8_String := "";
 Arity_In            : Ari.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;   --  type changed
 Delimiters          : Delimiter_Set := No_Delimiters;                                  --  new
 Word_Capture        : Ari.Word_Capture_Mode := Ari.One_Word;                           --  new
 Is_Deprecated .. Allow_Empty_Env                                                       --  unchanged
 --  then exactly one of:
 Default_Hint        : Hint_Text := No_Hint              --  overload 1 (no default), new, last
 Default             : T                                 --  overload 2
 Defaults            : Value_Vector                      --  overload 3
) return Argument_Access
```

Preconditions (`Minimum_Required (Arity_In) >= 1` is **removed**; the type carries it):

```ada
Pre =>
  (Long_Name /= "" or else Short_Name /= NUL)
  and then (Is_Empty (Delimiters) or else Ari.Maximum_Allowed (Arity_In) > 1)       --  015 AC6
  and then (Word_Capture = Ari.One_Word or else not Is_Empty (Delimiters))          --  015 AC11
  --  overload 1:
  and then (not Required or else Is_Empty (Default_Hint))                            --  HELP-020 AC4
  --  overloads 2 and 3 instead:
  and then not Required                                                              --  unchanged
```

Each clause `C` is written `(C or else raise Ada.Assertions.Assertion_Error with
"<Factory>: <rule> (<fix>)")` (ergonomics follow-up below); the clauses above show `C` only.

Inserting `Delimiters` / `Word_Capture` after `Arity_In` follows the ADR listing. No positional
`Create_Option` call exists in `libs/` (every call uses named associations), so the insertion
breaks no call.

**`Create_Optional_Value_Option`, four new overloads** (FUNC-PARSE-029). There is no
`Word_Capture`: the value is always the single attached word.

```ada
function Create_Optional_Value_Option
  (Long_Name           : Aclida.UTF_8.UTF_8_String := "";
   Short_Name          : Character_Type := NUL;
   Description         : Aclida.UTF_8.UTF_8_String := "";
   Arity_In            : Ari.Option_Arity := Aclida.CLI.Arguments.Single_Value_Arity;
   Delimiters          : Delimiter_Set := No_Delimiters;
   Implicit_Value      : T;                  --  overloads A, B  (Implicit_Values : Value_Vector in C, D)
   Is_Deprecated       : Boolean := False;
   Deprecation_Message : Aclida.UTF_8.UTF_8_String := "";
   Group_ID            : Aclida.UTF_8.UTF_8_String := "";
   Category            : Aclida.CLI.Arguments.Category_Access := null;
   Hidden              : Boolean := False;
   Inheritable         : Boolean := True;
   Occurrences         : Aclida.CLI.Occurrences.Occurrence_Declaration := Aclida.CLI.Occurrences.Root_Default;
   Required            : Boolean := False;
   Value_Hint          : Aclida.CLI.Completion.Value_Hint_Kind := Aclida.CLI.Completion.No_Hint;
   Completion_Provider : Aclida.CLI.Completion.Completion_Provider_Access := null;
   Env_Name            : Aclida.UTF_8.UTF_8_String := "";
   Env_Is_Explicit     : Boolean := False;
   Sensitive           : Boolean := False;
   Allow_Empty_Env     : Boolean := False;
   Default_Hint        : Hint_Text := No_Hint)          --  A and C;  "Default : T" in B,  "Defaults : Value_Vector" in D
   return Argument_Access
with
  Pre =>
    (Long_Name /= "" or else Short_Name /= NUL)
    and then (Is_Empty (Delimiters) or else Ari.Maximum_Allowed (Arity_In) /= 1)           --  015 AC6
    and then (not Is_Empty (Delimiters) or else Ari.Maximum_Allowed (Arity_In) = 1)        --  029 AC10
    and then Ari.Satisfies_Arity (Arity_In, 1)                                              --  A, B
    --  C, D: Ari.Satisfies_Arity (Arity_In, Natural (Value_Vectors.Length (Implicit_Values)))
    and then (not Required or else Is_Empty (Default_Hint))                                 --  A, C
    --  B, D: and then not Required
```

| Overload | Implicit | Absent-option value | Hint |
|---|---|---|---|
| A | `Implicit_Value : T` | none | `Default_Hint` |
| B | `Implicit_Value : T` | `Default : T` | — |
| C | `Implicit_Values : Value_Vector` | none | `Default_Hint` |
| D | `Implicit_Values : Value_Vector` | `Defaults : Value_Vector` | — |

- The implicit parameter has no default, so it cannot be omitted. It sits after `Delimiters`,
  as in the ADR. Calls name it (`Implicit_Value => Always`). Named notation also resolves A
  versus C and the `Default` / `Default_Hint` variants. No two overloads accept the same set of
  named actuals, so FUNC-HELP-020 AC3 ("Default and Default_Hint together do not compile") holds
  by construction.
- `Satisfies_Arity (Arity_In, Count)` with a minimum of at least 1 implies a non-empty vector.
- Bodies: as `Create_Option`, plus `Set_Implicit_Values` with the image of each implicit value.
  The image is the one used by `Get_Default_Value`: `Numeric.Image` for the numeric generics,
  `Representation_Of` for enumerations, the value itself for strings.
- The two delimiter clauses encode `(Delimiters = "") = (Max = 1)`: a delimited option needs a
  maximum > 1, and an optional-value option with a maximum > 1 needs delimiters. They are split
  so that each failure has its own message.

**`Create_Environment_Variable`** (no-default overload of each generic, and the Booleans one):
the new last parameter `Default_Hint : Hint_Text := No_Hint`, with
`Pre => Is_Empty (Default_Hint) or else Ari.Minimum_Required (Arity_In) = 0`. This is the
FUNC-ENV-005 analogue of "Required excludes a default".

**Ergonomics follow-up (2026-10-02, ADR-0031 "Ergonomics").**

- `Hint_Text` and `Delimiter_Set` are private types of `Aclida.CLI.Arguments` with a
  `String_Literal` aspect (`To_Hint_Text` / `To_Delimiter_Set` on `Wide_Wide_String`, through
  `String_Types.From_Wide_Wide_String`, total on every backend). Full view: a record holding a
  `String_Type` (unbounded). Runtime text: `Hint (S)`, `Delimiters (S)`. Queries: `Is_Empty`,
  `Hint_String`, `Delimiter_String` (not `To_String_Type`, which would make every
  `To_String_Type ("...")` ambiguous). `No_Hint` / `No_Delimiters` are functions, so `No_Hint`
  stays overloadable next to the `Value_Hint_Kind` literal `Completion.No_Hint`.
- `Default_Hint` is the **last** parameter in every generic. The Strings exception (hint before
  `Allow_Empty_Env`, to avoid a homograph of the `Default : Aclida.UTF_8.UTF_8_String` overload) is gone: the
  types differ.
- Storage and accessors (`Set_Delimiters`, `Get_Delimiters`, `Set_Default_Hint`,
  `Get_Default_Hint`, the parser's `Option_Def.Delimiters`) stay `String_Type`.
- Every factory precondition clause, and the `Has_Consistent_Value_Surface` clause of
  `Root_Command.Add_Option`, carries `or else raise Ada.Assertions.Assertion_Error with "..."`.
  GNATprove (15.1) accepts the form and treats it as a precondition the caller must prove.
- `Aclida.CLI.Arguments` re-exports `Exactly`, `At_Least`, `In_Range` and `One_Plus` returning
  `Option_Arity` (renamings of the inherited primitives).

**Flags.** `New_Flag` always has a default (`Default_Value : Boolean := False`), so it has no
no-default overload and takes no hint. The IR emitter is shared, so flag objects would carry
the member if one ever existed. **`Create_Argument`** (positionals) is unchanged.

**`Command.Options.Make_Multi_Option`**: `Value_Arity : Arity.Option_Arity := Arity.One_Plus`,
stored as `Arity.Arity (Value_Arity)`.

### 4.4 Lexer (`aclida-cli-parsing-lexer.adb`)

1. **Empty argv element** (`Tokenize_Args_Leveled`, the `elsif Length (Arg) > 0` branch): a new
   `else` branch appends `Tok.Make_Argument (Empty_String)`. `Assign_Locations` gives it
   `(Arg => I, First => 0, Last => 0)` (whole element), as for any single token.
2. **Short cluster** (`Process_Short_Options_With_Defs`): when `Requires_Value (Opt_Char)` and
   `Pos < Arg_Len`, the value is the rest of the cluster **without one leading `=`**. When the
   rest is exactly `=`, the value is `""` (`-m=`, `-c=`). The rule is the same for required and
   optional values (principle 3): `-cnever` and `-c=never` give `never`, and `-vc` gives a
   bare `-c`. `Process_Short_Options` (the no-definition path) already strips it.
3. `Split_Value` and the `Value_Delimiter` subtype are removed. `Process_Argument` keeps its
   `Length (Arg) > 0` precondition: it only serves `Tokenize (String)`.

### 4.5 Parser (`Parse_With_Options`, `aclida-cli-parsing-parser.adb` ~472-558)

For a known option with `Requires_Value`:

```
if Next_Is_Value (...) and then (not Opt_Def.Optional_Value
                                 or else Value_Token.Loc.Arg = Current_Token.Loc.Arg) then
   attached occurrence  (unchanged: one value node, no continuation)
elsif Opt_Def.Optional_Value then
   bare occurrence: AST.Add_Option (Make_Option_No_Value (Token_Value, Is_Long,
                                    Position => Opt_Pos, Name_Loc => Current_Token.Loc))
   --  the next token is NOT consumed (FUNC-PARSE-029)
elsif next token is Argument then
   first value node; if Opt_Def.Is_Variadic: continuation loop
else
   missing value (unchanged)
```

- **Same-element rule.** For an optional value, an `Option_Value` token is attached only when
  it comes from the same argv element as the option token. The lexer emits a free-standing
  `Option_Value` for a word such as `-é` (invalid short character). Without this rule,
  `--color -é` would capture it.
- **Field-counting variadic loop** (FUNC-PARSE-015 `Variadic`). `Taken` starts at
  `Ari.Field_Count_Up_To (First_Value, Opt_Def.Delimiters, Opt_Def.Max_Values)` and adds the field count of
  each captured word. The loop runs `while Taken < Max_Values`. With empty delimiters every
  word counts 1, which is today's behaviour. AC10: `In_Range (1, 3)`: `a,b,c d` stops after the
  first word (3 reached); `a,b c,d` takes both words (4 values, reported at Step 7.6).
- After `--`, tokens are positional as before (FUNC-PARSE-029 AC12).

### 4.6 Root_Command: declarations

- **Registry mirror** (`Sync_Option_To_Command`, ~952): non-flag options pass
  `Optional_Value => Args.Is_Optional_Value (Arg)` and `Delimiters => Args.Get_Delimiters (Arg)`
  to `Def_Option` / `Def_Long_Option`, so that the completion engine sees them (§4.10).
- **Step 4** (`Build_Option_Definitions`, ~2480): `Add_Lexer_Def` is unchanged. The parser
  definition passes `Is_Variadic => Args.Captures_Following_Words (Reg_Arg)`,
  `Optional_Value => Args.Is_Optional_Value (Reg_Arg)` and
  `Delimiters => Args.Get_Delimiters (Reg_Arg)`.
- **Spelling shape** (FUNC-PARSE-028 as amended by KI-024, FUNC-PARSE-029 "Token shape").
  *Corrected 2026-10-01:* the shape adds **no** conflict rule. Only two declarations of one
  spelling on the same command conflict, whatever their shape. Across levels, the nearest visible
  declaration decides the token shape (`app sub --color never` follows `sub`'s declaration).
  `Spellings_Conflict` is unchanged, and the tests (`aclida_optional_value_tests`) assert this.
- **`Add_Option`** (both overloads): the precondition adds
  `and then Aclida.CLI.Arguments.Has_Consistent_Value_Surface (Opt)`.

### 4.7 Root_Command: binding pipeline

#### 4.7.1 Command line, Step 7.4 (`Sync_AST_To_Handles`, ~3764)

`Bind_Option_Value (J, Value, Word_Loc, Value_Loc)` becomes split → count → convert:

```
Fields := Args.Split_Option_Value (Reg_Arg, Value)        -- [Value] without delimiters
for K in Fields:
   open entry Value_Count += 1                              -- Step 7.6 counts fields
   Run_Locations (J).Append ((Word_Loc, Field_Loc (K)))     -- one location PER VALUE
   Add_Value_From_String (Field (K)); Set_Value_Source (CLI)  -- conversion error: as today
   Mirror (..., Field (K))
```

`Run_Locations` is indexed per value (`Value_Loc_Of (J, Index)`, ~2817), so every field gets
its own entry. `Field_Loc (K)`: `Value_Loc` narrowed to the field's `Span` (offset from
`Value_Loc.First`, or from 1 when `First = 0`, i.e. a whole element). An empty field takes the
whole `Value_Loc`. Example: `--port 80,x` puts the primary span on `x` (FUNC-PARSE-015 AC8).

**Bare occurrence.** A new `Bind_Implicit_Values (J, Word_Loc)` handles a start node with
`not Node.Option_Data.Has_Value`, which only an optional-value option can produce. For
`I in 1 .. Implicit_Count`, it does the same as above with `Get_Implicit_Value (I)`: no
splitting, `Value_Loc => Word_Loc`, source CLI (FUNC-PARSE-029 "as if attached"). The
occurrence-policy handling (`Single` repeat, `Last_Wins` reset, `Repeatable`) runs before, as
for every occurrence start. `Required` is satisfied by the CLI source (AC11).

#### 4.7.2 Step 7.6

Step 7.6 is unchanged: it reads `Occurrence_Log.Entries (K).Value_Count`, which now counts
fields (attached, separate or implicit). `--pair=a,b` (exactly 2, delimiter `,`) gives 2 and
passes. `--pair a,b,c` gives 3 and fails (FUNC-PARSE-015 AC4).

#### 4.7.3 Environment and providers (FUNC-SHELL-002-H, FUNC-SHELL-003-F)

A new local procedure, shared by `Bind_Option_Env_Bindings` (~4216) and `Bind_Config_Providers`
(~4103), replaces their two per-element loops:

```ada
procedure Bind_Source_Elements
  (Root_Cmd    : Root_Command_Access;
   Entity      : Args.Argument_Access;
   Elements    : Args.String_Type_Vectors.Vector;   --  ':'-decoded env value, or provider values
   Source      : Aclida.CLI.Value_Source.Value_Source;
   Source_Note : Translated_Text;
   On_Error    : not null access function (E : Ada.Exceptions.Exception_Occurrence) return Diag.Diagnostic;
   Diags       : in out Diag.Diagnostic_List);
```

1. For each element: `Fields := Split_Option_Value (Entity, Element)`, then
   `Add_Value_From_String` for each field (conversion errors through `On_Error`, as today).
2. Arity, by effective policy:
   - `Single` / `Last_Wins`: one `Validate_Source_Arity` on the **total** field count (the
     whole source is ONE occurrence). This is today's call, now counting fields.
   - `Repeatable` **and** `Has_Delimiters`: `Validate_Arity` per element, on that element's
     field count. A violation gives the same `Arity_Error` + `Source_Note` diagnostic.
   - `Repeatable` without delimiters: no check, as today (each element is one single-value
     occurrence).
3. `Set_Value_Source (Entity, Source)`.

`:` decoding still applies when `Args.Is_Variadic` (maximum > 1) or `Repeatable`, so a delimited
option is always decoded. The non-decoded path (single value) goes through the same procedure
with a one-element vector. **Implicit values never apply to the environment or providers**:
there is no "bare" element. An empty variable follows FUNC-SHELL-002-F unchanged; with
`Allow_Empty_Env` it is the element `""`, which splits into one empty field. Standalone
environment entities (`Bind_Env_Entities`) are unchanged: positional-style, no delimiters.

#### 4.7.4 Surplus hint (FUNC-PARSE-023, `Emit_Unexpected_Argument`, ~4407)

- The list form is used when `Args.Has_Delimiters (Reg_Arg)`. Its joiner is
  `Canonical_Delimiter`: the word values of the occurrence and the surplus token, joined. AC16:
  `--no-section EXAMPLES,AUTHORS`. AC17: `--x A;B`. Otherwise the help line uses the
  "repeat the option" form (AC18).
- **The note** ("option {0} takes one value / {1} values per occurrence") is emitted only when it
  is true: the occurrence used the separate form and the option captures following words, or has
  a maximum of 1. It is **omitted** for a delimited `One_Word` occurrence (its maximum, e.g.
  `Positive'Last`, counts fields, not words) and for an attached occurrence. This also fixes
  today's `--files=a b` (maximum unbounded), which would print "takes 2147483647 values".
  Consequence: the aclida-doc e2e scenario (`libs/docgen/tests/e2e/aclida_doc.md:182`) loses
  its `= note:` line.
- A bare optional-value occurrence has `Value_Loc = No_Loc`, so `--color never` without a
  positional gives the plain `unexpected argument 'never'` (FUNC-PARSE-029 AC4).

### 4.8 Help (FUNC-HELP-020, FUNC-HELP-021)

- **Left column** (`Help.Builder.Build_Left_Column`). When `Args.Is_Optional_Value (Arg)`:
  - long name present: `[-c, ]--color[=<COLOR>]`. The `Variadic_Ellipsis` goes inside the
    angle brackets, as today: `--tags[=<TAGS…>]`;
  - short only: `-c[=<VALUE>]`. `VALUE` is the docgen fallback name; a short-only required
    option keeps today's form (no placeholder).
  - META is derived from the long name, as for every option. No value-name facility exists, so
    the `WHEN` of the requirement examples renders as `COLOR` (§8 Q4).
- **Delimiter annotation**: new `Annotation_Kind` literal `Annot_Delimiters`, built after
  `Annot_Repeatable`. Canonical order: **Arity, Repeatable, Delimiters, Default, Allowed, Env,
  Deprecated** (fills the "technical-specification detail" of FUNC-HELP-021). With 7 kinds,
  `Max_Annotations_Per_Entry = 8` is enough. `Ann.Text` holds the raw delimiter set (the literal
  joins the `Text` arm of the `Annotation` variant, `aclida-cli-help.ads:132`;
  `Annotations_Equal` covers it through `others`). The renderer and the layout (both
  `case Ann.Kind` sites) quote each
  character as `'c'`, join them (§4.13), and render
  `"(" & Tr_Template ("values separated by {0}", "annotation", [Joined]) & ")"` in the
  `Repeatable` annotation style.
- **Default hint**: step 2 of `Build_Annotations` reads `Args.Get_Default_Display (Arg)` in
  place of `Get_Default_Value_As_String`. It renders `[default: <hint>]` through the existing
  `Annot_Default_Value` path: same envelope, same translation of the envelope, and the hint is
  never passed to the catalogue. The standalone environment section (FUNC-ENV-010) calls
  `Build_Annotations` too, so it is covered.
- Legacy `Aclida.CLI.Help.Format_Option_Or_Flag` / `Format_Argument` (deleted by Track 2 A20; historical note, used by tests only at the time): read
  `Get_Default_Display`. No bracket or delimiter form is added there.
- The usage line is unchanged.

### 4.9 Command IR (REQ-IRJSON-018, `aclida-cli-command-serialization.adb`)

`Emit_Value_Holder` (~552) becomes:

```ada
procedure Emit_Value_Holder
  (H_Level      : Natural;
   Required     : Boolean;               --  False for an optional-value option
   Placeholder  : String_Type;
   Min, Max     : Natural;
   Delimiters   : String_Type;           --  "" = none
   Word_Capture : Arit.Word_Capture_Mode;
   Implicit     : String_Type);          --  an implicit value is declared (ADR-0043 D16d)
```

Member order inside the holder: `name`, `required`, `arity{minimum,maximum}`,
`x-aclida-delimiter` (first character), `x-aclida-delimiter-alternatives` (array of
one-character strings, only with more than one character), `x-aclida-word-capture: "variadic"`
(only `Variadic`), `x-aclida-implicit-value`. This follows the pivot showcase `--tag`, where the
delimiter keys follow `arity`.

`Emit_Feed_Option` (~588):

- `Required => not Args.Is_Optional_Value (Handle)`;
- `Min => Arit.Minimum_Required (Ar)`, the real per-occurrence minimum (always >= 1), instead of
  the hard-coded 1. No pinned dump has an option with a minimum above 1;
- `Implicit => Args.Get_Implicit_Value_As_String (Handle)` when optional-value;
- after `x-aclida-default`: `x-aclida-default-hint` when `Get_Default_Hint` is non-empty. The
  factory overloads already make the two exclusive; the emitter still emits the hint only when
  no default string was emitted.

Environment entities: `Environment_Entry` gains `Default_Hint : String_Type := Empty_String`.
The feed (`root_command.adb` ~6593) fills it, and the emitter (~1057) writes
`x-aclida-default-hint` after `x-aclida-default`. Positional objects emit none of these members.
The unmatched-registry path (~740) is unchanged.

### 4.10 Completion (FUNC-SHELL-020, `aclida-cli-completion-engine.adb`)

1. **Word normalisation** (new first step of `Generate_Completions`). bash splits `--tag=a,b`
   into `--tag`, `=`, `a,b` (`COMP_WORDBREAKS`); zsh, fish and PowerShell do not. The engine
   joins `[opt, "=", value]` into `opt=value`, and `[opt, "="]` at the cursor into `opt=`,
   where `opt` is a long option word. It records how the shell holds the cursor word:
   `Whole` (`--tag=a,b`), `After_Equals` (`a,b`, bash) or `Equals_Only` (`=`, bash). All later
   steps (the partial command resolution, the context analysis, `Collect_Already_Used`) run on the
   normalised words. This also fixes today's miscount of `=` and the value as positionals under
   bash.
2. **Bare optional values.** `Classify_Option_Word`: a long or short word ending on an option
   whose definition has `Optional_Value` sets `Next_Is_Value := False`. The following word
   completes as if the option took no value (AC3). `Collect_Already_Used` still stops a cluster
   at a value-taking letter.
3. **Attached values.** When the normalised cursor word is `--name=<partial>` and `name` takes a
   value (required or optional): `Lead := "--name="`, `Arg := Argument_Lookup (Long_Name)`, and
   the result is the delimited candidates of `Arg` for `<partial>` (step 4), each prefixed with
   `Lead`. This step runs **before** the `Cursor_Starts_Dash` branch, which would otherwise offer
   option names.
4. **Delimited candidates** (also for the separate form, `Expecting_Option_Value`). Let `Kept` be
   `Partial` up to and including its last declared delimiter character (code points) and `Rest`
   the remainder. The candidates are `Argument_Candidates (Arg, Rest)`: provider (called with
   `Rest`), value hint or allowed values. Each becomes `Lead & Kept & value`, and the filter runs
   on `Lead & Partial`. Without delimiters, `Kept = ""` (AC5 unchanged).
5. **Re-spelling for the shell.** `Whole`: emit as computed. `After_Equals`: strip `Lead` from
   each candidate (bash replaces only `a,b`). `Equals_Only`: replace `Lead` with `=` (bash
   replaces the `=` word). The engine stays shell-agnostic: the word shape tells it what to do.
   Each backend golden (FUNC-SHELL-012) is pinned by a test.
6. A value hint that delegates to the shell (files, directories) is not prefixed. The shell
   completes the whole word; this is a documented limitation.

### 4.11 docgen reader, model, renderers (REQ-MAN-010, REQ-MKDN-007)

- **Model** (`aclida_docgen-model.ads`). `Option_Node`: `Value_Optional : Boolean := False`,
  `Delimiters : Unbounded_String` (canonical first, then the alternatives),
  `Implicit_Value : Unbounded_String` (read, not rendered), `Word_Capture_Variadic : Boolean`
  (read, not rendered), `Default_Hint : Unbounded_String`. `Environment_Node`:
  `Default_Hint : Unbounded_String`.
- **Reader** (`Parse_Holder_Value` ~881, which gains an `in out Option_Node` view or extra `out`
  parameters). `required` (`false` sets `Value_Optional`), `x-aclida-implicit-value`,
  `x-aclida-delimiter`, `x-aclida-delimiter-alternatives` (array of strings; each must hold one
  character, otherwise the reader fails), `x-aclida-word-capture`. Option object:
  `x-aclida-default-hint`. Environment object (~856): `x-aclida-default-hint`. These become
  accepted members, read with the first holder only (`Holder_Seen`).
- **Man** (`man_renderer.adb` ~269 and ~309):
  - head: when `Value_Optional`, `[=\fI<META>\fR...]` with the `...` inside the brackets, glued
    to the last spelling (no space). Otherwise unchanged;
  - tail: the `(values separated by ',' or ';')` token comes **right after the arity
    token** (which already carries `repeatable`) and before the default, as in the help. Its
    quoted characters are ROFF-escaped. The default part uses `Default_Value` when non-empty,
    else `Default_Hint`, through the same `[default: …]` code and the same ROFF escaping (AC1).
- **Markdown** (`Option_Cell` ~185, `Option_Description_Cell` ~203):
  - cell: `--color[=COLOR]`, `--tags[=TAGS...]`;
  - parts: `values separated by …` after `repeatable` and before `default:`; `default:`
    uses `Default_Value`, else `Default_Hint`. The hint and default **text** goes through
    `Escape_Table_Cell` (AC1: `<title>` must not become raw HTML). Today the default part is
    appended unescaped, which is wrong as soon as it holds `<`, `|` or `*`.
- Environment entries (man ENVIRONMENT, Markdown environment table): default, else hint.
- English wording and joining rule identical to the help (§4.13); docgen is not translated.

### 4.12 aclida-doc (KI-012, REQ-MAN-011; `libs/docgen/src`)

`aclida_docgen-command.adb` declarations:

| Option | Description after the purge | Declaration change |
|---|---|---|
| `--output-dir` | `directory for generated pages (created if missing)` | already `Required => True` |
| `--input` | unchanged | — |
| `--format` | `output format` | already enumeration + `Default` |
| `--section` | `man section` | **`Default => 1`** (the `Section_Domain` bounds show `1..9`) |
| `--separator` | `filename/reference separator (shared by both formats)` | already `Default` |
| `--date` | unchanged (value syntax stays) | — |
| `--title` | unchanged | — |
| `--source` | `override the .TH source` | **`Default_Hint => "<title> <version>"`** |
| `--manual` | `override the .TH manual` | **`Default_Hint => "<title>"`** |
| `--see-also` | unchanged | — |
| `--no-section` | `suppress an optional man section` | **`Arity_In => One_Plus, Delimiters => ",", Occurrences => Repeatable`** (`One_Word` default); `Set_List_Delimiter` call removed |

- `--section` with a default: `Section_Value` (~230) keeps working, since `Was_Set` is now True
  through the default. The framework rule "`--format markdown` excludes `--section`" uses source
  presence (`Rel_Is_Argument_Present`, CLI / env / provider only), so the default does not
  trigger it. `Man_Only_Used` (`command.adb:319`, no caller outside the spec) would become True
  through the default: **remove it**, or make `Was_Set` source-based. This spec chooses
  removal: it has no caller.
- `aclida_docgen-options.adb`: remove `Split_On_Comma` and `Comma_Field_Vectors` (~302-320).
  `Check_No_Section` (~380) validates the single field it receives. Step 9 of `Parse` (~597)
  iterates `No_Section_Value_At` directly. Fix the header comment (~16-30): `--output-dir` is
  required by the framework (FUNC-PARSE-026); man-only options are rejected by a framework rule;
  `--no-section` is split by the framework (FUNC-PARSE-015).
- AC2: `--no-section EXAMPLES --no-section AUTHORS` and `--no-section EXAMPLES,AUTHORS` give the
  same two values. `--no-section EXAMPLES AUTHORS` hits §4.7.4.

### 4.13 Messages (FUNC-HELP-021, FUNC-I18N-003/004)

| msgid | ctxt | params | where |
|---|---|---|---|
| `values separated by {0}` | `annotation` | 0 = quoted character list | help renderer / layout |
| `{0} or {1}` | `annotation` | 0 = list so far, 1 = last quoted character | joining, last pair |
| `{0}, {1}` | `annotation` | 0 = list so far, 1 = next quoted character | joining, earlier pairs |

Join rule: 1 character `','`; 2 characters `',' or ';'`; 3 characters `',', ';' or ':'`.
The quotes stay outside the catalogue. The help adds the parentheses around the translated
annotation. The `.pot` is regenerated with `tools/i18n_extract`, and the rows go into
`docs/tech-specs/i18n.md` §4.6. The hint text is application text and is never translated
(FUNC-HELP-020). No error msgid is added: the arity, conversion and surplus diagnostics reuse
their existing msgids.

## 5. SPARK Strategy

### 5.1 Prototype (Ada legality, verified)

Throwaway prototypes in `/tmp/oa_proto` and `/tmp/oa_p2`, built with the Alire toolchain
(`gnat_native 15.1.2`, `gnatmake -gnat2022 -gnata`, `gnatprove 15.1.0`):

- `overriding function Optional return Option_Arity is abstract;` (and the same for `Any_Count`
  and `At_Most`) on an **untagged** derived type in the same package spec is **legal**. A call
  where `Option_Arity` is expected is rejected at compile time with GNAT's message "expected
  type "Option_Arity" / found type "Option_Arity"" (confusing, §8 R2). A positional factory
  still accepts `Optional` / `Any_Count`. **Superseded 2026-10-02:** declaring the three
  constructors after the derivation (not inherited) gives "found type "Arity"".
- `In_Range (0, 2)` as an `Option_Arity`, and `Option_Arity (Arity'(Optional))`: run-time
  `Assertion_Error` (predicate). A delimiter on `Exactly (1)` fails the precondition.
- **Default-discriminant interaction:** `X : Option_Arity;` compiles and is **not**
  predicate-checked: it holds `Zero_Or_One`. Hence the rule of §3.1.
- **Placement:** with `Option_Arity` placed after the queries (inherited), the call
  `Minimum_Required (Exactly (2))` is ambiguous (both the `Arity` and the inherited
  `Option_Arity` chains match). Placed right after the constructors, it is not ambiguous, but
  then `Maximum_Allowed (Option_Arity_Value)` needs a conversion and FUNC-PARSE-024 is not met.
  `Exactly (1) = Exactly (1)` is ambiguous in both placements.
- An inherited query whose body is `SPARK_Mode => Off` (`Describe_Arity`) works through the
  derived type.
- **GNATprove** (`--level=1`): the package with the derived type, the predicate and the abstract
  overrides is accepted. `Single : constant Option_Arity := Exactly (1)` is proved **only when**
  `Minimum_Required` is visible to the prover (expression function or `Post`). With the current
  body-only function, the predicate check is "medium: might fail". `In_Range (0, 2)` is flagged,
  as expected.

### 5.2 Rules

- `Aclida.CLI.Arity` stays `SPARK_Mode`. `Minimum_Required` and `Maximum_Allowed` become
  expression functions, and `Required`, `One_Plus` and `At_Least` get `Post` contracts. Then
  every library-level `Option_Arity` constant (`Single_Value_Arity`, factory defaults) proves
  its predicate. `Split_Delimited` is `SPARK_Mode => Off`; `Field_Count_Up_To` has a SPARK profile and a `SPARK_Mode => Off` body (wide-string decoding,
  as `Assign_Locations`), with SPARK-visible profiles and a `Positive` result for the count.
- Parser and AST stay SPARK. The new `Option_Def` components are plain data. The variadic loop
  calls `Field_Count_Up_To` (the profile is in SPARK, the result is `Positive`). Its
  termination argument is unchanged: the token index increases.
- The binder, help, IR, completion and generic bodies are outside SPARK, as today.
- `gnatprove -P aclida_cli.gpr` must not regress on `Arity`, `Parsing.*` and `Command`.

## 6. Dependencies

No new crate. `From_Wide_Wide_String` / `To_Wide_Wide_String` are available on every anystrings
backend (verified in `anystring/src/strings/*/string_types.ads`). No change to
`config/*_config.*`.

## 7. Error Handling, Tests, Migration

### 7.1 Diagnostics

| Situation | Behaviour |
|---|---|
| Delimiters on a maximum-1 arity; `Variadic` without delimiters; optional value with maximum > 1 and no delimiters; implicit values violating the arity; `Required` + hint | Factory precondition (`Assertion_Error` with assertions on), as for `Required` + `Default` |
| Same, created through `Set_Arity` / `Set_Required` after the factory | `Add_Option` precondition (`Has_Consistent_Value_Surface`) |
| `--port 80,x` | Existing `invalid-value`, primary span on the field `x`, no handler |
| `--pair a,b,c`, `APP_PAIR=a,b:c` | Existing arity diagnostic (Step 7.6 / `Validate_Source_Arity` + source note) |
| `--color=` (enumeration) | `invalid-value` on `""` (conversion decides, FUNC-PARSE-030) |
| `--color never` (no positional) | `unexpected argument 'never'` |
| `-m ""` | Binds `""`; no "requires a value" error |

The framework raises no exception: conversion exceptions are caught as today.

### 7.2 Mechanical migration (compile breakage inventory)

- **Option arity sites** (16, all tests): `aclida_option_arity_tests.adb` (`New_Opt` helper
  parameter `Ari.Arity` → `Ari.Option_Arity`, line 87; the AC2 test at 398-434 is rewritten:
  `Optional` / `Any_Count` / `At_Most` no longer compile, so AC2 becomes `In_Range (0, 2)` →
  predicate `Assertion_Error`, plus a "positional still accepts Optional/Any_Count" assertion),
  `aclida_occurrence_help_ir_tests.adb` (`Opt_With` helper, line 179; 348, 376, 405, 411, 560:
  unchanged text, new type), `aclida_occurrence_policy_tests.adb` (286, 507, 600),
  `aclida_env_prefix_runtime_tests.adb:778`, `aclida_declaration_checks_tests.adb:48`,
  `aclida_help_pipeline_tests.adb:824`. Literal constructor calls keep compiling; only the
  helper formals need the new type.
- **Ambiguous `Query (Constructor (...))`** (29): `aclida_arity_tests.adb` 413-454 and 647;
  `aclida_i18n_tests.adb` 1048-1149. Qualify with `Ari.Arity'(...)`.
- `Set_List_Delimiter`: `aclida_parse_diagnostics_tests.adb` (`Test_Surplus_After_List_Option`,
  ~193): declare `Delimiters => ","` and arity `One_Plus`.
- `Lexer.Split_Value`: no test references it. Its lexer-test coverage, if any, is deleted with
  it.
- `Make_Multi_Option`: `aclida_command_options_tests.adb` (a default or a min ≥ 1 arity
  compiles unchanged).
- `Lexer_Option_Def` aggregates: unchanged (the type is unchanged).
- No example passes an option arity; `libs/docgen` changes as §4.12.

### 7.3 Test plan by requirement (`libs/cli/tests/src`, AUnit; e2e bbt)

| Requirement | Unit tests (file: new **N** / extended **E**) | e2e |
|---|---|---|
| FUNC-PARSE-024 (amended) | E `aclida_option_arity_tests`: AC2 rewritten, AC12 (`One_Plus`, `In_Range (2, 4)` unqualified), AC13, AC14; E `aclida_arity_tests`: `Option_Arity` constants, predicate | — |
| FUNC-PARSE-015 | **N `aclida_option_delimiter_tests`**: AC1-AC11, field spans, non-ASCII delimiter (`·`), `Split_Delimited` / `Field_Count_Up_To` unit cases (`""`, `a,`, `,`, `a,,b`) | `options_demo` (`--include`, `--tag`) |
| FUNC-PARSE-023 (amended) | E `aclida_parse_diagnostics_tests`: AC16-AC19, note omission | `aclida_doc.md` scenario updated |
| FUNC-PARSE-029 | **N `aclida_optional_value_tests`**: AC1-AC12, string and enumeration generics, `Last_Wins` / `Repeatable` / `Required`, spelling-shape conflict, same-element rule | `ls_like` (`--color`) |
| FUNC-PARSE-030 | E `aclida_cli_parsing_lexer_tests` (empty element token, `-m=` / `-c=never` stripping), E `aclida_cli_parsing_parser_tests` (`Has_Value`), E `aclida_option_arity_tests` (AC2-AC6) | `git_like_app` (`commit -m ""`) |
| FUNC-HELP-020 | E `aclida_help_pipeline_tests` (AC1, AC2, AC6, env section), E `aclida_option_arity_tests` (AC4 precondition) | `aclida_doc.md` (`--help`) |
| FUNC-HELP-021 | E `aclida_help_pipeline_tests` (AC1-AC3, AC5 byte-identity of the existing goldens), E `aclida_i18n_tests` (AC4 msgid / ctxt / params, joining msgids) | `ls_like --help`, `options_demo --help` |
| FUNC-SHELL-002-H / 003-F | E `aclida_env_prefix_runtime_tests` (002-H AC4-AC7), E `aclida_value_providers_tests` (003-F AC1-AC3) | — |
| FUNC-SHELL-020 | E `aclida_completion_tests` (AC1-AC5, three word shapes), E `aclida_completion_runtime_tests` (`__complete` with `ACLIDA_COMPLETE_SHELL=bash` / `zsh`) | `completion_demo` |
| REQ-IRJSON-018 | E `aclida_command_serialization_tests` (AC1-AC4, env entity hint, real holder minimum) | `doc_producer_demo __dump-registry` |
| REQ-MAN-010 / REQ-MKDN-007 | E `aclida_docgen_json_reader_tests` (members, the one-character rule), E `aclida_docgen_renderer_tests`, E `aclida_docgen_markdown_renderer_tests` (escaped hint); goldens re-pinned from the regenerated `doc_producer_demo.json` (`scripts/regen_fixtures.sh --force`, reviewed) | — |
| REQ-MAN-011 | E `aclida_docgen_options_tests` (no-section split by the framework; AC3 computed `.TH` fields) | `aclida_doc.md`: AC1 help text, AC2 three forms, AC4 own dump |

The new test units are registered in the suite. Validation: CLI suite on `standard` and
`tools/run_e2e.sh` while working. String handling is touched (splitter, completion prefixes,
quoting), so also `run-all-backends.sh uxstring wide_wide_string`; at session close, all
backends and `run_e2e.sh --all-backends`. Test literals passed to `Index` / `Contains` are
qualified (`String'(...)`, lessons learned).

### 7.4 Examples (`/example-update`)

| Example | Showcase |
|---|---|
| `ls_like` | `--color[=WHEN]`, enumeration `(always, auto, never)`, `Implicit_Value => Always`, `Default => Auto` (GNU ls). `ls_like --color never scratch` lists `never` as a directory operand (no greedy capture) |
| `options_demo` | `--include` becomes `Arity_In => One_Plus, Delimiters => ",", Occurrences => Repeatable` (`One_Word`); new `--tag` with `Delimiters => ",;", Word_Capture => Args.Variadic`; new integer `--workers` with `Default_Hint => "number of CPUs"` |
| `git_like_app` | `commit -m ""`: the handler distinguishes "not given" (`error: no commit message provided`) from empty (`Aborting commit due to empty commit message.`) |
| `doc_producer_demo` | The docgen golden producer: an optional-value option, `--exclude` with `Delimiters => ",;"`, a `Default_Hint` option. `doc_producer_demo.json` and its man/Markdown goldens are regenerated |
| `completion_demo` | A delimited option with allowed values and an optional-value enumeration for the `__complete` scenarios |

### 7.5 Implementation increments (each one builds and passes its tests)

1. `Arity`: `Option_Arity`, `Word_Capture_Mode`, expression functions, `Split_Delimited`, `Field_Count_Up_To`.
   `Single_Value_Arity` retyped; the 18 `Create_Option` overloads and `Make_Multi_Option` take
   `Option_Arity`; test migration (§7.2). gnatprove on `Arity`.
2. Empty values: lexer (empty token, `=` stripping), `Make_Option.Has_Value`. FUNC-PARSE-030
   tests, `git_like_app`.
3. Delimiters: `Arguments` fields and accessors, `Create_Option` parameters, parser
   field-counting loop, Step 4 defs, Step 7.4 split, `Bind_Source_Elements`, FUNC-PARSE-023
   hint; removal of `Set_List_Delimiter` and `Split_Value`.
4. Optional values: `Create_Optional_Value_Option` ×4 ×6, parser bare occurrence and
   same-element rule, `Bind_Implicit_Values`, spelling shape, `Add_Option` precondition.
5. `Default_Hint`: fields, factory parameters (options and env entities),
   `Get_Default_Display`.
6. Help (left column, `Annot_Delimiters`, hint), msgids, `.pot`, i18n inventory.
7. IR holder facets and env hint.
8. Completion.
9. docgen reader, model, man, Markdown; aclida-doc declarations (KI-012); fixtures regenerated.
10. Examples and e2e scenarios; all-backend validation.

## 8. Risks and Open Questions

**Risks**

- **R1. Ambiguity from inherited queries.** Any client code of the form `Minimum_Required
  (Exactly (2))` or `Exactly (1) = Exactly (1)` stops compiling. This is the price of
  FUNC-PARSE-024's "every query inherited". 29 sites, all in tests.
- **R2. Diagnostic quality.** GNAT reported `Arity_In => Optional` as "expected type
  Option_Arity, found type Option_Arity" (resolved 2026-10-02: "found type Arity"). The constructor docs and the
  `docs/guides` option page must say that `Optional` / `Any_Count` / `At_Most` are
  positional-only.
- **R3. Default-initialised `Option_Arity` is not checked** (§3.1, §5.1). Mitigation: the type is
  only used for constants and defaulted `in` parameters; a review checklist item.
- **R4. `-o=value` behaviour change** for required-value short options (`=value` → `value`). It
  aligns with clap and makes FUNC-PARSE-029/030 consistent, but changes observable behaviour.
- **R5. bash `COMP_WORDBREAKS` contains `:`**. An option that declares `:` as a delimiter (the
  pivot showcase `--tag` does) completes poorly under bash: the word is split by bash before
  Aclida sees it. Only `=` is normalised (§4.10). Documented limitation.
- **R6. `Is_Variadic` is overloaded in meaning**: `Args.Is_Variadic` (maximum > 1, display and
  env) versus `Option_Def.Is_Variadic` (captures words). The `Option_Def` comment must say so.
- **R7. The man / Markdown default part** becomes escaped (§4.11). Pinned goldens whose default
  holds a Markdown special character change. None of the three pinned dumps has one today; to
  re-check when regenerating.

**Open questions — resolved 2026-10-01 (orchestrator, within ADR-0031)**

Q1: after the queries, all inherited, 29 test qualifications; ADR-0031 §1 corrected. Q2: no
dedicated note. Q3: no (possible follow-up). Q4: the long-name placeholder (`COLOR`) is kept, and
`Value_Name` is out of scope. Q5: `-c[=<VALUE>]` accepted. Q6: the join is kept; aligning
`x-aclida-default` on multiple defaults is a follow-up. R4 (`-o=value` strips `=`, as in clap)
is accepted.

The original wording of the questions follows:

- **Q1.** Placement of `Option_Arity`. This spec keeps the requirement: placed after the
  queries, all inherited, 29 test qualifications. The alternative is to place it right after the
  constructors (no ambiguity, clearer GNAT message "no visible interpretation of Optional
  matches expected type Option_Arity", but `Arity (X)` conversions in the 42 option factory
  preconditions). That would need an amendment of FUNC-PARSE-024 and ADR-0031 §1. Either way,
  ADR-0031 §1 should be corrected: "right after the constructors" and "every other primitive is
  inherited" cannot both hold.
- **Q2.** The FUNC-PARSE-023 note is omitted for delimited `One_Word` and attached occurrences
  (§4.7.4). Is a dedicated note "option {0} takes one word per occurrence" wanted instead? That
  would be one more msgid.
- **Q3.** Should `--color never` (bare optional value followed by a surplus that is a valid
  value) get a help line `use '--color=never'`? This spec says no (not required, new msgid).
- **Q4.** No value-name facility exists: the requirement examples' `--color[=<WHEN>]` renders
  `--color[=<COLOR>]`. A `Value_Name` declaration (clap `value_name`, picocli `paramLabel`)
  would be a separate feature.
- **Q5.** Short-only optional-value placeholder `-c[=<VALUE>]` (§4.8): accept the fixed `VALUE`?
- **Q6.** `x-aclida-implicit-value` for several implicit values is the canonical-delimiter join
  (`a,b`). `x-aclida-default` emits only the first default. Should defaults be aligned later
  (separate KI)?

## 9. Framework Survey

The ADR's survey (clap 4, picocli, pflag, click, commander.js, with file:line) is authoritative.
Implementation-relevant points, re-checked in `existing/frameworks/`:

- **clap: optional value via `require_equals`**
  (`clap/clap_builder/src/parser/parser.rs:1027-1046`). With `require_equals` and no `=`, a
  `min_vals == 0` argument "reacts" at once with zero values, source `CommandLine`, and the next
  word is not consumed. For a short cluster (`-xvf`) clap returns `AttachedValueNotConsumed`
  and goes on parsing the cluster as flags (`parser.rs:965-979`). **Aclida differs on purpose**:
  getopt rule, the rest of the cluster is the value (`-cv` gives `v`, FUNC-PARSE-029 AC5).
- **clap strips `=` after a short option** (`parser.rs:972`, `strip_prefix("=")`), for every
  value-taking option. Aclida adopts this (§4.4, R4).
- **clap delimiters**: one `char`, split in `react` without escaping. `num_args` counts words
  before the split (`parser.rs:1153-1189`); Aclida counts fields (ADR-0029). Environment values
  are split as well (`parser.rs:1406-1430`), like FUNC-SHELL-002-H's second stage.
- **clap_complete delimiter prefix** (`clap/clap_complete/src/engine/complete.rs:337-338`,
  `rsplit_delimiter` at `:416-425`): `rfind` the delimiter, keep the prefix including the
  delimiter, complete the remainder, prepend the prefix. Attached long values are emitted with a
  `--flag=` prefix (`complete.rs:277`, `:313`). Aclida does the same, with a character **set**
  (last occurrence of any declared character) and an explicit bash re-spelling (§4.10).
- **picocli**: `split` is a regex with quote awareness (`CommandLine.java:9318-9365`) and
  `arity = "0..1"` is greedy. Both were rejected by ADR-0031 (B4, C1 with no escaping).
  `PARAM[,PARAM...]` synopsis: Aclida keeps the placeholder and adds an annotation instead.
- **pflag `NoOptDefVal`**: attached-only, same model as Aclida's optional value; the implicit
  value is substituted at parse time with no separate source, as in Aclida (source CLI).
- **click `show_default="text"`, commander.js `.default(value, description)`**: display-only
  default texts, the precedent for `Default_Hint`. Neither binds anything from the text.
- **cobra, optparse-applicative**: no optional-value or delimiter facility beyond pflag (cobra);
  optparse-applicative builds lists from repeated options (`many`). Nothing to adopt.
