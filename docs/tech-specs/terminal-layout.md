# Technical Specification: Terminal Layout (`aclida_layout`)

**Requirements:** 73 `FUNC-LAYOUT-*` UIDs from `docs/requirements/02-functional/layout/` (alignment, borders, box, joins, padding_margin, tables, width_arithmetic)
**Date:** 2026-05-14
**Status:** Draft (Revision 2 — overrides applied)

---

## Revision History

| Rev | Date       | Author         | Summary |
|-----|------------|----------------|---------|
| 1   | 2026-05-13 | Phase 2 agent  | Initial draft — single flat package, materialise-at-join joins, total-only API, framework survey from canonical spec. |
| 2   | 2026-05-14 | Phase 2 agent  | **Major rewrite.** Split into 5 public packages + 3 internal child packages (A1). Replaced materialise-at-join with recursive arena `Box_Type` tree using `SPARK.Containers.Formal.Vectors` (A2, Oracle Option A3). Added configurable `Overflow_Policy` enum `(Fold, Crop, Ellipsis)` at table + column level (A3). Reintroduced selective `Try_*` API with `Layout_Error` enum via `Aclida.Results` (A4). Locked private container choice to `SPARK.Containers.Formal.Vectors` (A5). Added §12 Future Work and renumbered §13 Framework Files Consulted (A6). Rewrote §11 Framework Survey from local source clones (lipgloss, ratatui, rich, spectre.console, blessed-contrib) with file:line citations. Fixed spec bugs C1–C4: removed materialise inconsistency, defined zero-width / multi-column glyph behaviour, separated border emission from header/footer presence, softened FUNC-LAYOUT-077 narrative for Fold case. |

---

## 1. Overview

`aclida_layout` is the terminal layout crate of the Aclida framework. It composes styled text into bordered boxes, joins boxes horizontally or vertically, and renders tables of cells. It sits one layer above `aclida_style` (which handles SGR colour/attribute rendering) and one layer above `aclida_reflow` (which handles soft-wrap and width-aware truncation), and below any application that wants to assemble multi-line CLI output.

**Architectural pillars (locked by overrides A1–A5):**

1. **Five public packages, hierarchical by concept.** `Aclida.Layout` exposes the entry-point `Render` and the top-level types; `Aclida.Layout.Borders`, `Aclida.Layout.Boxes`, `Aclida.Layout.Joins`, and `Aclida.Layout.Tables` group features by their own concern. Three internal child packages (`Aclida.Layout.Internal.Tabs`, `Aclida.Layout.Internal.Width`, `Aclida.Layout.Internal.Render`) hold body-only helpers and are not part of the public API. They are not Ada "private child" packages — they are simply not `with`-ed by any public consumer.

2. **`Box_Type` is a recursive tree, represented as a private arena.** A `Box_Type` value carries a `Root_Id : Natural` plus a private `SPARK.Containers.Formal.Vectors` of nodes; each node is either a **leaf** (carrying content lines + the full set of styling / border / alignment / padding / margin / width / height / capabilities fields) or a **join inner node** (carrying a kind = `Join_H` or `Join_V`, a position, and a list of child `Node_Id`s). `Make_Box` creates a single-leaf arena. `Join_Horizontal` / `Join_Vertical` merge caller arenas and append one new join node. `Render` traverses from `Root_Id` once. **No access type is exposed in any `.ads` file** — the arena is fully encapsulated in the package body.

3. **Configurable column overflow.** Tables expose `Overflow_Policy` with three values — `Fold`, `Crop`, `Ellipsis` — borrowed directly from Rich and Spectre.Console (which agree on these three names). The default is `Fold`. The previously-considered fourth value `Wrap_Hard` is deliberately **excluded from v1**: `aclida_reflow.Long_Word_Mode => Break_Anywhere` currently falls back to `Overflow` (verified against `docs/tech-specs/text-reflow.md` §4.1 step 6 and §7 OQ-1). Advertising `Wrap_Hard` would be a false promise. It is recorded in §12 Future Work.

4. **Selective `Try_*` opt-in.** The default public API is total (each function always returns a value of the declared type). For a small set of operations that perform real validation — border glyph well-formedness, table column/row arity — parallel `Try_*` forms return `Aclida.Results.Result` instantiated with a `Layout_Error` enum. Callers who want explicit failures use the `Try_*` form; callers who want defaults use the total form. This matches the `Hyperlink` / `Try_Hyperlink` precedent in `libs/style/src/aclida-style.ads:387` (FUNC-STYLE-037).

5. **SPARK level `none`.** Roadmap entry `TERMINAL-LAYOUT` pins `spark_level = "none"`. No `Pre`, `Post`, `Global`, `Depends`, or `SPARK_Mode` aspects appear in the public API. The absence of `SPARK_Mode` is sufficient — explicit `SPARK_Mode => Off` is not required.

6. **No direct ANSI emission.** All SGR sequences are produced exclusively by `Aclida.Style.Render`. `aclida_layout` never writes `ESC[…m` literals.

7. **All public text is `String_Type` from `anystrings`.** Built-in `String` does not appear in any public spec. Built-in `String` may appear only inside the package body, and only when interfacing with byte-level libraries (Umwi width measurement, ANSI scanning) via documented `String_Type → UTF-8 → String` conversions at the boundary.

8. **Value semantics throughout.** No access types, no controlled types, no hidden mutation. All `With_*` setters are immutable builders.

---

## 2. Affected Packages

The split follows the user override A1: "split concerns by their own concept". Five public packages, three internal child packages, all in flat `libs/layout/src/` with dash-encoded filenames.

### Public packages (flat `libs/layout/src/`)

| Package | File | Contents |
|---|---|---|
| `Aclida.Layout` | `aclida-layout.ads` | Top-level types: `Box_Type` (private), `Box_Array`, `Alignment`, `Vertical_Alignment`, `Horizontal_Position`, `Vertical_Position`. The two `Render` entry points (one for `Box_Type`, one for `Table_Type`). `Layout_Error` enum and the `Aclida.Results` instantiations. |
| `Aclida.Layout.Borders` | `aclida-layout-borders.ads` | `Border_Style` 13-field record (FUNC-LAYOUT-010), the five named border constants (`Normal_Border`, `Rounded_Border`, `Thick_Border`, `Double_Border`, `ASCII_Border` — FUNC-LAYOUT-011..015), the total custom-border helper `Make_Custom_Border`, and the diagnostic form `Try_Make_Custom_Border`. |
| `Aclida.Layout.Boxes` | `aclida-layout-boxes.ads` | `Make_Box` constructor (FUNC-LAYOUT-031). All `With_*` builders: `With_Width`, `With_Height`, `With_Padding`, `With_Margin`, `With_Border`, `With_Alignment`, `With_Style`, `With_Border_Style` (FUNC-LAYOUT-032..037D). Diagnostic forms `Try_With_Border` (validates glyph widths). |
| `Aclida.Layout.Joins` | `aclida-layout-joins.ads` | `Join_Horizontal`, `Join_Vertical` (FUNC-LAYOUT-051..056). These produce new `Box_Type` values whose private representation is a tree node referencing the input boxes' arenas (see §3.2 / §3.3). |
| `Aclida.Layout.Tables` | `aclida-layout-tables.ads` | `Table_Type` (private), `Column_Type` (private), `Column_Array`, `Row_Type` (alias for `String_Array`), the `Overflow_Policy` enum, `Make_Table` (FUNC-LAYOUT-062), all `With_*` builders (FUNC-LAYOUT-063..068C), and the table-level `Try_*` form `Try_Make_Table`. The `Render` for tables is re-exported from `Aclida.Layout` (the canonical entry point); `Aclida.Layout.Tables` does not declare its own `Render`. |

### Internal child packages (body-only consumers; not part of public API)

These are regular Ada child packages whose specs exist for compilation but are not advertised in the documentation as user-callable. Public consumers (`aclida_cli`, examples, tests) `with` only the five packages above.

| Package | File | Contents |
|---|---|---|
| `Aclida.Layout.Internal.Tabs` | `aclida-layout-internal-tabs.ads` / `.adb` | Tab-expansion helper (FUNC-LAYOUT-078): `Expand_Tabs (S : String_Type; Tab_Width : Positive := 8) return String_Type`. Replaces U+0009 with the appropriate number of U+0020 to advance to the next column multiple of `Tab_Width`. Used at Step 0 of both Box and Table pipelines. |
| `Aclida.Layout.Internal.Width` | `aclida-layout-internal-width.ads` / `.adb` | Width arithmetic helpers wrapping `Aclida.Style.Visible_Width` and `Umwi.Count`. Provides `Visible_Width_Of_Line (Line : String_Type) return Natural` and helpers that subtract/add over column allotments while respecting wide glyphs. |
| `Aclida.Layout.Internal.Render` | `aclida-layout-internal-render.ads` / `.adb` | The Box and Table rendering pipelines. Holds the arena traversal function `Render_Tree (Root : Node_Id; Arena : Node_Arena; Caps : Terminal_Capabilities) return String_Type`. Holds the table assembly function. Holds the Border emission helpers (top/middle/bottom rows, edge fills). |

### Body-internal types (no spec file)

The following types live entirely in `aclida-layout.adb` (or in `aclida-layout-internal-render.adb`) and are visible to no other compilation unit:

- `Node_Kind = (Leaf, Join_H, Join_V)`
- `Node_Id` (subtype `Positive`)
- `Node_Arena` (instance of `SPARK.Containers.Formal.Vectors` with `Element_Type => Node_Record`)
- `Node_Record` (variant-on-`Node_Kind` style record). For leaves: content + border + padding + margin + width + height + alignment + style + border-style + capabilities. For joins: kind + position + child-id list.

These types **never appear in any `.ads` file.**

### Reverse dependencies (downstream)

`aclida_layout` is depended on by application code and possibly future `aclida_cli` help generators. `aclida_layout` does **not** depend on `aclida_cli`; the crate compiles standalone.

### Dependency direction

```
Application
   |
   v
Aclida.Layout / .Borders / .Boxes / .Joins / .Tables   <-- this crate
   |
   +--> Aclida.Style          (SGR rendering, Visible_Width, Strip_Ansi)
   +--> Aclida.Reflow         (Wrap, Truncate, Wrap_Options)
   +--> Anystrings            (String_Type)
   +--> Umwi                  (column width, grapheme width)
   +--> Termicap              (Terminal_Capabilities — opaque)
   +--> Aclida.Results        (generic Result wrapper)
   +--> SPARK.Containers.Formal.Vectors  (private arena)
```

---

## 3. Type Design

### 3.1 Public types

All in `Aclida.Layout` unless noted.

```ada
--  Top-level types (Aclida.Layout)
type Alignment is (Left, Center, Right);                          -- FUNC-LAYOUT-020
type Vertical_Alignment is (Top, Middle, Bottom);                 -- FUNC-LAYOUT-021
type Horizontal_Position is (Left, Center, Right);                -- alias used by Join_Vertical (FUNC-LAYOUT-055)
type Vertical_Position is (Top, Middle, Bottom);                  -- alias used by Join_Horizontal (FUNC-LAYOUT-052)

type Box_Type is private;                                         -- FUNC-LAYOUT-030
type Box_Array is array (Positive range <>) of Box_Type;          -- FUNC-LAYOUT-050

--  Tables (Aclida.Layout.Tables)
type Overflow_Policy is (Fold, Crop, Ellipsis);                   -- A3, Rich/Spectre convergence
type Column_Type is private;
type Column_Array is array (Positive range <>) of Column_Type;
type String_Array is array (Positive range <>) of String_Type;    -- FUNC-LAYOUT-061
subtype Row_Type is String_Array;
type Table_Type is private;                                       -- FUNC-LAYOUT-060

--  Borders (Aclida.Layout.Borders)
type Border_Style is record                                       -- FUNC-LAYOUT-010
   Top_Left, Top, Top_Right       : String_Type;
   Left, Right                    : String_Type;
   Bottom_Left, Bottom, Bottom_Right : String_Type;
   Middle_Left, Middle, Middle_Right : String_Type;
   Middle_Top, Middle_Bottom      : String_Type;
end record;

--  Error enum (Aclida.Layout)
type Layout_Error is
  (Zero_Width_Border_Glyph,
   Mixed_Width_Border_Glyphs,
   Border_Glyph_Truncation,
   Table_Row_Cell_Overflow,
   Custom_Border_Incomplete);
```

### 3.2 Private representation (recursive arena — Oracle Option A3)

`Box_Type` is opaque to clients. Internally:

```ada
--  In aclida-layout.adb (or aclida-layout-internal-render.adb):

type Node_Kind is (Leaf, Join_H, Join_V);
subtype Node_Id is Positive;

type Node_Record (Kind : Node_Kind := Leaf) is record
   case Kind is
      when Leaf =>
         Content        : String_Type;       -- raw, tab-expanded, with ANSI permitted
         Width          : Natural;           -- 0 = unspecified
         Height         : Natural;           -- 0 = unspecified
         Padding_T, Padding_R, Padding_B, Padding_L : Natural;
         Margin_T,  Margin_R,  Margin_B,  Margin_L  : Natural;
         Has_Border     : Boolean;
         Border         : Border_Style;      -- valid iff Has_Border
         Has_Border_Style : Boolean;
         Border_Style_Value : Style_Type;
         H_Align        : Alignment := Left;
         V_Align        : Vertical_Alignment := Top;
         Has_Style      : Boolean;
         Content_Style  : Style_Type;
      when Join_H =>
         Children_H     : Child_Id_Vector;   -- private Formal.Vectors of Node_Id
         V_Pos_H        : Vertical_Position;
      when Join_V =>
         Children_V     : Child_Id_Vector;
         H_Pos_V        : Horizontal_Position;
   end case;
end record;

package Node_Vectors is new SPARK.Containers.Formal.Vectors
  (Index_Type => Positive, Element_Type => Node_Record, "=" => Nodes_Equal);

type Box_Type is record
   Root_Id : Node_Id;
   Arena   : Node_Vectors.Vector;
end record;
```

**Justification for `SPARK.Containers.Formal.Vectors` over `Functional.Vectors`:**
- `Formal.Vectors` is the precedent in `libs/cli/src/aclida-cli-command.ads:110, 124, 341, 429` and `libs/cli/src/aclida-cli-parsing-tokens.ads:180`.
- `Formal.Vectors` accepts `String_Type` as element with a custom equality (proven by `Alias_Vectors`, line 110 of `aclida-cli-command.ads`), so the arena can hold variant records containing `String_Type` fields without indefinite-element fuss.
- The arena needs bounded capacity (no proven need for purely functional updates beyond what value-semantic copy provides).
- `Functional.Vectors` is reserved for proof contexts; we are not proving anything in v1.

**Invariant (textual):** For any `Box_Type` value `B`, `B.Root_Id` is a valid index into `B.Arena`. For any `Join_H` / `Join_V` node, every `Node_Id` in its child list is a valid index into the **same arena**. (Cross-arena indices are impossible because join operations merge arenas — see §3.3.)

### 3.3 Arena merge semantics for `Join_*`

When `Join_Horizontal (Boxes : Box_Array; Position : Vertical_Position := Top)` is called:

1. **Empty array (FUNC-LAYOUT-053):** Return `Make_Box (Empty_String)` (a fresh single-leaf arena, all defaults). No exception.
2. **Non-empty array:** Create a fresh `Result : Box_Type` whose `Arena` is initially empty.
3. For each `Boxes (k)`:
   - Append every node of `Boxes (k).Arena` to `Result.Arena`, recording the offset `Offset_k` = `Length (Result.Arena) - Length (Boxes (k).Arena)` before each append batch.
   - The remapped root of `Boxes (k)` becomes `Boxes (k).Root_Id + Offset_k`.
   - Join inner nodes copied from `Boxes (k).Arena` have each child-id translated by adding `Offset_k`.
4. Append one new `Join_H` node to `Result.Arena` whose children are the remapped roots from step 3 and whose `V_Pos_H = Position`. Set `Result.Root_Id` to this new node's index.
5. Return `Result`.

`Join_Vertical` is identical except the new node is `Join_V` with `H_Pos_V := Position`.

**Complexity:** `O(sum_k N_k)` where `N_k` is `Boxes (k).Arena` length. Arena copy is bounded by the total node count of all inputs plus one. Rendering is `O(N_total + L_total)` where `L_total` is the sum of all leaf content sizes.

**No access types are visible anywhere in the public API.** The arena and `Node_Record` are body-internal. Public `Box_Type` is a record with two fields: `Root_Id` (a `Positive`) and `Arena` (a private `Node_Vectors.Vector` value).

### 3.4 `Column_Type` private representation

```ada
type Column_Type is record
   Header     : String_Type;                           -- may be empty if no headers
   H_Align    : Alignment := Left;                     -- FUNC-LAYOUT-065
   Width      : Natural := 0;                          -- 0 = auto; >0 = pinned (FUNC-LAYOUT-066)
   Min_Width  : Natural := 0;
   Has_Overflow : Boolean := False;                    -- True if column overrides table default
   Overflow   : Overflow_Policy := Fold;               -- effective only if Has_Overflow
end record;
```

### 3.5 `Table_Type` private representation

```ada
type Table_Type is record
   Columns           : Column_Vector;                  -- private Formal.Vectors of Column_Type
   Rows              : Row_Vector;                     -- private Formal.Vectors of Row_Storage
   Has_Headers       : Boolean := False;
   Has_Border        : Boolean := False;
   Border            : Border_Style;
   Has_Header_Style  : Boolean := False;
   Header_Style      : Style_Type;
   Has_Default_Overflow : Boolean := False;
   Default_Overflow  : Overflow_Policy := Fold;        -- A3 default
   --  Row_Styles is sparse: stored as Row_Style_Vector mapping row-index → style.
   Row_Styles        : Row_Style_Vector;
end record;
```

`Row_Storage` is body-internal:
```ada
type Row_Storage is record
   Cells : Cell_Vector;   -- Formal.Vectors of String_Type
end record;
```

Confirmed feasible: `aclida-cli-command.ads:110` proves `Formal.Vectors` accepts `String_Type` as element with custom equality.

### 3.6 Boundary contract (FUNC-LAYOUT-075B)

All public functions accept and return `String_Type`. UTF-8 byte-level operations happen only in package bodies and only at well-defined boundaries: width measurement (calling Umwi which operates on UTF-8 byte slices) and ANSI byte detection (calling `Aclida.Style.Strip_Ansi` or `Aclida.Style.Visible_Width`). The conversions `String_Types.To_UTF_8` / `From_UTF_8` are invoked exactly twice per leaf rendering: once to enter byte space for measurement/scan, once to return.

---

## 4. Interface Design

This section sketches signatures package-by-package. **No `.ads` is being written** — these are design references for Phase 3.

### 4.1 `Aclida.Layout.Borders`

```ada
package Aclida.Layout.Borders is

   --  FUNC-LAYOUT-010 / 011..015 — the 13-field record and 5 named borders.
   Normal_Border  : constant Border_Style;   -- FUNC-LAYOUT-012
   Rounded_Border : constant Border_Style;   -- FUNC-LAYOUT-011
   Thick_Border   : constant Border_Style;   -- FUNC-LAYOUT-013
   Double_Border  : constant Border_Style;   -- FUNC-LAYOUT-014
   ASCII_Border   : constant Border_Style;   -- FUNC-LAYOUT-015

   --  Total constructor — silently substitutes a space for any zero-width glyph
   --  (see §7 Error Handling for the rationale).
   --  FUNC-LAYOUT-016
   function Make_Custom_Border
     (Top_Left, Top, Top_Right       : String_Type;
      Left, Right                    : String_Type;
      Bottom_Left, Bottom, Bottom_Right : String_Type;
      Middle_Left, Middle_Right      : String_Type;
      Middle, Middle_Top, Middle_Bottom : String_Type)
      return Border_Style;

   --  Diagnostic form (A4): rejects malformed glyph widths.
   package Border_Results is new Aclida.Results
     (Success_Type => Border_Style, Error_Type => Layout_Error);
   subtype Border_Result is Border_Results.Result;

   --  Returns Err (Zero_Width_Border_Glyph) if any glyph has Umwi width = 0,
   --  Err (Mixed_Width_Border_Glyphs) if edge glyphs disagree on column width,
   --  Err (Custom_Border_Incomplete) if a required field is empty.
   --  FUNC-LAYOUT-016
   function Try_Make_Custom_Border
     (Top_Left, Top, Top_Right       : String_Type;
      Left, Right                    : String_Type;
      Bottom_Left, Bottom, Bottom_Right : String_Type;
      Middle_Left, Middle_Right      : String_Type;
      Middle, Middle_Top, Middle_Bottom : String_Type)
      return Border_Result;

end Aclida.Layout.Borders;
```

The five named border constants are computed at elaboration from string literals using `String_Types.From_UTF_8`. All glyphs in `Normal_Border`, `Rounded_Border`, `Thick_Border`, `Double_Border` are single-column Box-Drawing characters (U+2500..U+257F) — Umwi width = 1. `ASCII_Border` uses `+`, `-`, `|` exclusively — also width 1. No auto-fallback based on `Terminal_Capabilities` in v1 (see §12 Future Work).

### 4.2 `Aclida.Layout` (top-level)

```ada
package Aclida.Layout is

   type Alignment is (Left, Center, Right);                       -- FUNC-LAYOUT-020
   type Vertical_Alignment is (Top, Middle, Bottom);              -- FUNC-LAYOUT-021
   type Horizontal_Position is (Left, Center, Right);
   type Vertical_Position   is (Top, Middle, Bottom);

   type Box_Type is private;                                      -- FUNC-LAYOUT-030
   type Box_Array is array (Positive range <>) of Box_Type;       -- FUNC-LAYOUT-050

   type Layout_Error is
     (Zero_Width_Border_Glyph,
      Mixed_Width_Border_Glyphs,
      Border_Glyph_Truncation,
      Table_Row_Cell_Overflow,
      Custom_Border_Incomplete);

   --  Result instantiations re-exported for sibling packages.
   package Box_Results is new Aclida.Results
     (Success_Type => Box_Type, Error_Type => Layout_Error);
   subtype Box_Result is Box_Results.Result;

   package String_Results is new Aclida.Results
     (Success_Type => String_Type, Error_Type => Layout_Error);
   subtype String_Type_Result is String_Results.Result;

   --  Box rendering entry point — FUNC-LAYOUT-037D.
   function Render
     (B    : Box_Type;
      Caps : Termicap.Capabilities.Terminal_Capabilities :=
                Termicap.Capabilities.Get)
      return String_Type;

   --  Table rendering entry point — FUNC-LAYOUT-068C.
   function Render
     (T    : Aclida.Layout.Tables.Table_Type;
      Caps : Termicap.Capabilities.Terminal_Capabilities :=
                Termicap.Capabilities.Get)
      return String_Type;

private
   --  Body-internal arena types (see §3.2). Not visible to clients.
end Aclida.Layout;
```

### 4.3 `Aclida.Layout.Boxes`

```ada
package Aclida.Layout.Boxes is

   --  FUNC-LAYOUT-031 — total constructor; defaults per FUNC-LAYOUT-022, 044, 048.
   function Make_Box (Content : String_Type) return Box_Type;

   --  FUNC-LAYOUT-032..037D — all immutable builders.
   function With_Width        (B : Box_Type; Width  : Natural) return Box_Type;
   function With_Height       (B : Box_Type; Height : Natural) return Box_Type;
   function With_Padding      (B : Box_Type; Top, Right, Bottom, Left : Natural := 0) return Box_Type;  -- TRBL order, FUNC-LAYOUT-040
   function With_Margin       (B : Box_Type; Top, Right, Bottom, Left : Natural := 0) return Box_Type;
   function With_Border       (B : Box_Type; Border : Border_Style) return Box_Type;
   function With_Alignment    (B : Box_Type; H : Alignment := Left; V : Vertical_Alignment := Top) return Box_Type;
   function With_Style        (B : Box_Type; S : Aclida.Style.Style_Type) return Box_Type;
   function With_Border_Style (B : Box_Type; S : Aclida.Style.Style_Type) return Box_Type;

   --  Diagnostic builder (A4) — validates border glyph widths before installing.
   --  Returns Err (Zero_Width_Border_Glyph) on a zero-width glyph,
   --          Err (Mixed_Width_Border_Glyphs) on inconsistent edge widths.
   --  FUNC-LAYOUT-036, FUNC-LAYOUT-017
   function Try_With_Border
     (B : Box_Type; Border : Border_Style) return Box_Result;

end Aclida.Layout.Boxes;
```

### 4.4 `Aclida.Layout.Joins`

```ada
package Aclida.Layout.Joins is

   --  FUNC-LAYOUT-051, 052, 053
   function Join_Horizontal
     (Boxes    : Box_Array;
      Position : Vertical_Position := Top)
      return Box_Type;

   --  FUNC-LAYOUT-054, 055, 056
   function Join_Vertical
     (Boxes    : Box_Array;
      Position : Horizontal_Position := Left)
      return Box_Type;

end Aclida.Layout.Joins;
```

Both return a fresh `Box_Type` whose arena is the merged result described in §3.3. Empty arrays return `Make_Box (Empty_String)`. Neither raises an exception. The returned box can be further composed (e.g. `With_Border` around a join result) using the standard builders.

### 4.5 `Aclida.Layout.Tables`

```ada
package Aclida.Layout.Tables is

   type Column_Type is private;
   type Column_Array is array (Positive range <>) of Column_Type;
   type String_Array is array (Positive range <>) of String_Type;     -- FUNC-LAYOUT-061
   subtype Row_Type is String_Array;
   type Row_Array  is array (Positive range <>) of Row_Type;          -- argument to Try_Make_Table
   type Table_Type is private;                                        -- FUNC-LAYOUT-060

   type Overflow_Policy is (Fold, Crop, Ellipsis);

   --  Column constructors (helper API).
   function Make_Column
     (Header  : String_Type;
      H_Align : Alignment := Left;
      Width   : Natural := 0)
      return Column_Type;

   --  Total table constructor — silently truncates over-long rows (OQ-2).
   --  FUNC-LAYOUT-062
   function Make_Table (Columns : Column_Array) return Table_Type;

   --  FUNC-LAYOUT-063..068B builders (immutable).
   function With_Headers
     (T : Table_Type; Headers : String_Array) return Table_Type;
   function Append_Row
     (T : Table_Type; Row : Row_Type) return Table_Type;
   function With_Column_Alignment
     (T : Table_Type; Column_Index : Positive; H : Alignment) return Table_Type;
   function With_Column_Width
     (T : Table_Type; Column_Index : Positive; Width : Natural) return Table_Type;
   function With_Border
     (T : Table_Type; Border : Border_Style) return Table_Type;
   function With_Header_Style
     (T : Table_Type; S : Aclida.Style.Style_Type) return Table_Type;
   function With_Row_Style
     (T : Table_Type; Row_Index : Positive; S : Aclida.Style.Style_Type) return Table_Type;

   --  Overflow configuration (A3).
   function With_Overflow_Policy
     (T : Table_Type; Policy : Overflow_Policy) return Table_Type;
   function With_Column_Overflow_Policy
     (T : Table_Type; Column_Index : Positive; Policy : Overflow_Policy) return Table_Type;

   --  Diagnostic constructor (A4) — surfaces row/column arity mismatch.
   --  Returns Err (Table_Row_Cell_Overflow) when any row's cell count > Columns'Length.
   --  Contrast with the total Make_Table which silently truncates per OQ-2.
   --  FUNC-LAYOUT-074
   package Table_Results is new Aclida.Results
     (Success_Type => Table_Type, Error_Type => Layout_Error);
   subtype Table_Result is Table_Results.Result;

   function Try_Make_Table
     (Columns : Column_Array; Rows : Row_Array) return Table_Result;

end Aclida.Layout.Tables;
```

### 4.6 Box rendering pipeline (10 steps, executed in order)

Executed by `Aclida.Layout.Internal.Render.Render_Tree` after dispatching on `Node_Kind`. For a **leaf** node the steps are:

**Step 0 — Tab expansion (FUNC-LAYOUT-078).** Replace U+0009 in `Content` with U+0020 padding to the next tab stop (tab width = 8). Helper: `Aclida.Layout.Internal.Tabs.Expand_Tabs`.

**Step 1 — Tokenise lines.** Split tab-expanded content on U+000A. Trailing empty line preserved iff the input ended with U+000A.

**Step 2 — Apply width constraint (FUNC-LAYOUT-032).** If `Width > 0`, call `Aclida.Reflow.Wrap (Lines, Wrap_Options'(Width => Width, others => Default))`. Width is measured via `Aclida.Style.Visible_Width` (FUNC-LAYOUT-071B) so ANSI-bearing content is treated correctly.

**Step 3 — Apply height constraint (FUNC-LAYOUT-033).** If `Height > 0` and current line count < Height, pad with blank lines per `V_Align`. If current > Height, truncate (drop trailing lines for `V_Align = Top`, leading for `Bottom`, balanced for `Middle`).

**Step 4 — Horizontal alignment (FUNC-LAYOUT-023..026).** Compute target width = `Width` if pinned, otherwise `max` over lines of `Visible_Width`. Pad each shorter line with U+0020 per `H_Align`: trailing for `Left`, leading for `Right`, split for `Center` (floor left / ceiling right).

**Step 5 — Vertical alignment (FUNC-LAYOUT-027).** Already handled in step 3 if `Height` was pinned; otherwise no-op for leaves.

**Step 6 — Padding (FUNC-LAYOUT-041..044).** Apply `Padding_T` blank lines (full-width), then on each content line prepend `Padding_L` spaces and append `Padding_R` spaces, then append `Padding_B` blank lines. Padding contributes to box width.

**Step 7 — Border (FUNC-LAYOUT-017, 036, R-4, C2 fix).** If `Has_Border`:
- Measure each glyph's Umwi column width.
- **Zero-width handling (C2):** Substitute a single U+0020 for any glyph whose Umwi width = 0. (`Try_With_Border` would have rejected this earlier; total `With_Border` is silent here.)
- Top row: `Top_Left ++ repeat(Top, target_columns) ++ Top_Right` where `target_columns` is the inner content width (after padding) divided by the column width of `Top`. **Multi-column glyph budgeting (C2):** if the column allotment for an edge cannot fit a whole `Top` glyph, **pad with U+0020 spaces**, do NOT truncate mid-grapheme.
- Middle rows: `Left ++ content_line ++ Right`.
- Bottom row: `Bottom_Left ++ repeat(Bottom, target_columns) ++ Bottom_Right`.
- If `Has_Border_Style`: each emitted border glyph is wrapped via `Aclida.Style.Render (Border_Style_Value, glyph, Caps)` before assembly.

**Step 8 — Margin (FUNC-LAYOUT-045..048).** Apply `Margin_T` blank empty lines (no spaces), then on each line prepend `Margin_L` spaces (no trailing — FUNC-LAYOUT-047), then append `Margin_B` blank empty lines.

**Step 9 — Content style application (FUNC-LAYOUT-037B, 039B).** If `Has_Style`, wrap each post-margin line via `Aclida.Style.Render (Content_Style, line, Caps)`. ANSI is transparent to all earlier visible-width measurements (FUNC-LAYOUT-073B).

**Result:** A `String_Type` with U+000A separators.

For a **join inner node**, the pipeline differs — see §4.8.

### 4.7 Table rendering pipeline (7 steps)

For a `Table_Type` value rendered via `Aclida.Layout.Render (T, Caps)`:

**Step 0 — Tab expansion.** Every header cell and every body-row cell is tab-expanded (FUNC-LAYOUT-078).

**Step 1 — Column count (FUNC-LAYOUT-070).** `N := Columns'Length`. Rows wider than `N` are truncated to first `N` cells; rows narrower are right-padded with empty `String_Type` cells. (`Try_Make_Table` rejects width mismatch earlier per A4.)

**Step 2 — Column width inference (FUNC-LAYOUT-071, 072B, R-4).** For each column `c`:
- If `Columns (c).Width > 0`, that is the pinned column width.
- Otherwise, `width(c) := max(Visible_Width(header(c)), max over rows of Visible_Width(cell(c, r)))`. CJK wide glyphs and emoji count their full column width via `Umwi.Count`.

**Step 3 — Header row (FUNC-LAYOUT-072).** Emit one row composed of header cells, each padded to its column width per `Columns (c).H_Align`. If `Has_Header_Style`, the entire header row is wrapped via `Aclida.Style.Render`.

**Step 4 — Header separator (FUNC-LAYOUT-073).** If `Has_Border`, emit a row of `Middle_Top` / `Middle` / `Middle_Bottom` glyphs (or the simpler `Middle` middle-edge for non-table-aware borders).

**Step 5 — Body rows (FUNC-LAYOUT-074, A3 overflow handling).** For each row, for each cell:
- Determine the effective `Overflow_Policy`: `Columns (c).Overflow` if `Has_Overflow`, otherwise `T.Default_Overflow`.
- Apply per policy:
  - **`Fold`**: call `Aclida.Reflow.Wrap (cell, Wrap_Options'(Width => width(c), Long_Word_Policy => Overflow, others => Default))`. Result is a possibly multi-line cell.
  - **`Crop`**: call `Aclida.Reflow.Truncate (cell, width(c))` with `Ellipsis_Marker => Empty_String`. (See §6 for the Truncate signature contract.)
  - **`Ellipsis`**: call `Aclida.Reflow.Truncate (cell, width(c))` with `Ellipsis_Marker => "…"` (or `"..."` if `Caps` indicates lack of UTF-8 — that substitution is `Aclida.Style`'s responsibility, not layout's, but the call uses the single canonical literal).
- **Row height with Fold (A3):** `row_height(r) := max over c of line_count_after_policy(cell(c, r))`. Shorter cells are **top-aligned**, padded with blank lines up to `row_height(r)`. Each blank line is space-filled to the column width so adjacent column edges align.
- Emit `row_height(r)` physical lines per logical row.
- If `Row_Styles` contains an entry for `r`, the entire row is wrapped via `Aclida.Style.Render`.

**Step 6 — Bottom border (FUNC-LAYOUT-075, C3 fix).** If `Has_Border`, emit the bottom row: `Bottom_Left ++ repeat(Bottom, width(c) per c, interleaved with Middle_Bottom) ++ Bottom_Right`.

**C3 — Headerless / footerless bordered tables.** If `Has_Border` is True, the **top** border is emitted whether or not `Has_Headers` is True. Symmetrically, the **bottom** border is emitted regardless of whether the table has footer rows (v1 has no separate footer concept — every body row is uniform). The earlier draft incorrectly gated top-border emission on the header branch; this is removed.

### 4.8 Join node rendering

When `Render_Tree` encounters a `Join_H` node (similarly `Join_V`):

1. Recursively render each child node into its own `String_Type` block via `Render_Tree`.
2. Compute `Target_Height` (for `Join_H`) := `max over k of line_count(child_k)`. Pad each shorter child with blank lines of width = that child's visible width, per `V_Pos_H`: `Top` appends, `Bottom` prepends, `Middle` splits floor-top / ceiling-bottom.
3. Compute `Target_Width` (for `Join_V`) := `max over k of max line width`. Pad each shorter line per `H_Pos_V`.
4. **Concatenate lines positionally.** For `Join_H`: for each line index `i`, emit the concatenation of `child_k.line(i)` over all children, separated by no characters. For `Join_V`: emit child blocks sequentially, separated by U+000A.

**No `Content` mutation, no string materialisation cached on the node.** The join node holds only `Children_*` indices and the position. Rendering is a single traversal computed from the arena (Oracle Option A3).

**Complexity:** For an arena of `N` nodes and total leaf content size `L`, `Render_Tree` is `O(N + L)`. The earlier "materialise at join time" approach has been removed entirely (see C1 fix in §8).

### 4.9 String_Type boundary contract (FUNC-LAYOUT-075B)

Same as v1: all public surfaces accept and return `String_Type`. Internal width / scan operations convert to UTF-8 via `String_Types.To_UTF_8`, call Umwi or `Aclida.Style.Visible_Width`, and convert back. No public function accepts a built-in `String`.

### 4.10 Capabilities forwarding (FUNC-LAYOUT-076)

Both `Render` overloads accept a `Terminal_Capabilities := Get`. The capabilities are threaded down to `Aclida.Style.Render` at every styled emission point (Step 7 border style, Step 9 content style, table header style, row styles). Layout itself does not query specific capability bits except as forwarded to Style.

---

## 5. SPARK Strategy

Roadmap entry `TERMINAL-LAYOUT` pins `spark_level = "none"`. No SPARK contracts (`Pre`, `Post`, `Global`, `Depends`) appear in any `.ads`. `SPARK_Mode` aspect is not applied — absence is sufficient and matches the `aclida_style` precedent. Termicap, Umwi, Anystrings, and `aclida_reflow` are used without proof. Phase 2 deliberately surfaces no proof obligations.

When `aclida_layout` is later escalated to a higher SPARK level (post-v1), the candidate invariants are:
- `Box_Type`'s `Root_Id` is a valid index into `Arena`.
- All child `Node_Id`s in any join node are valid indices into the same arena.
- `Visible_Width (Render (B, Caps))` is bounded by the box's outermost effective width.

These are recorded for future reference but not committed to in v1.

---

## 6. Dependencies

### Runtime

- **`anystrings`** — generic `String_Type` and conversions. ADR-0006.
- **`umwi`** — Unicode column width (`Umwi.Count`).
- **`aclida_style`** — `Style_Type`, `Render`, `Visible_Width`, `Strip_Ansi`.
- **`aclida_reflow`** — `Wrap`, `Truncate`, `Wrap_Options`, `Long_Word_Mode`. See `docs/tech-specs/text-reflow.md` for the `Truncate` signature contract.
- **`termicap`** — `Terminal_Capabilities` (opaque, forwarded).
- **`Aclida.Results`** — generic Result wrapper (`libs/common/src/aclida-results.ads`). Used for `Box_Results`, `String_Results`, `Border_Results`, `Table_Results`.
- **`SPARK.Containers.Formal.Vectors`** — private arena. Precedent: `libs/cli/src/aclida-cli-command.ads:47, 110, 124, 341, 429` and `libs/cli/src/aclida-cli-parsing-tokens.ads:38, 180`.

### Build-time

- GNAT (Ada 2022), GPRbuild via Alire (`alr build`).

### Explicit non-dependencies

- **`aclida_cli` is NOT a dependency.** `aclida_layout` compiles standalone.

### Reverse dependencies (downstream)

- Application code, and future `aclida_cli` help text generation (which will `with Aclida.Layout`).

---

## 7. Error Handling

### 7.1 Total API is the default

Every public constructor and builder returns a value of its declared type. Validation failures degrade silently to documented defaults:

| Operation | Failure mode | Silent default |
|---|---|---|
| `Make_Box (Empty_String)` | n/a | A box whose content is empty. |
| `Make_Custom_Border` with zero-width glyph | malformed glyph | Substitute U+0020 for that field. |
| `Make_Custom_Border` with empty mandatory field | missing glyph | Substitute U+0020. |
| `Make_Table` with row wider than columns | extra cells | **Silently truncate to `Columns'Length` (OQ-2)**. |
| `Make_Table` with row narrower than columns | missing cells | Right-pad with empty `String_Type`. |
| `With_Column_Width` with `Width = 0` | n/a | Auto-infer per Step 2 of pipeline. |
| `With_Border` with zero-width glyph | malformed | Substitute U+0020 (per Step 7). |
| `With_Row_Style` with out-of-range index | invalid index | Ignored; returned table unchanged (R-7). |

### 7.2 `Try_*` opt-in for explicit validation (A4)

Where validation is real and silent degradation would mask a developer error, a parallel `Try_*` form is provided. The shape follows the `Try_Hyperlink` precedent in `libs/style/src/aclida-style.ads:387` exactly: a generic instantiation of `Aclida.Results` with a domain-specific success type and the `Layout_Error` enum as the error type.

**Required `Try_*` set:**

| Function | Returns | Errors surfaced |
|---|---|---|
| `Try_Make_Custom_Border` | `Border_Result` | `Zero_Width_Border_Glyph`, `Mixed_Width_Border_Glyphs`, `Custom_Border_Incomplete` |
| `Try_With_Border` | `Box_Result` | `Zero_Width_Border_Glyph`, `Mixed_Width_Border_Glyphs` |
| `Try_Make_Table` | `Table_Result` | `Table_Row_Cell_Overflow` when any row has more cells than columns |

**`Try_Render` is NOT provided.** `Render` has no real failure path: every input `Box_Type` / `Table_Type` is well-formed by construction (the arena invariant is established at construction time and preserved by every builder), and `Aclida.Style.Render` itself never fails (it returns plain text on capability mismatch per FUNC-STYLE-026). Adding `Try_Render` would be ceremony with nothing to report.

### 7.3 `Layout_Error` enum

```ada
type Layout_Error is
  (Zero_Width_Border_Glyph,
   Mixed_Width_Border_Glyphs,
   Border_Glyph_Truncation,        -- reserved for future Box_Result returns; not raised in v1
   Table_Row_Cell_Overflow,
   Custom_Border_Incomplete);
```

`Border_Glyph_Truncation` is declared but not emitted in v1. It is reserved for a v2 case where a width-pinned box has an inner content area too narrow to fit even a single border glyph; in v1 such a box renders best-effort with truncated borders (Step 7) and no error is raised.

### 7.4 Contrast: total vs Try (the `Make_Table` case)

The user's override A4 explicitly notes this contrast. The total `Make_Table` follows OQ-2 (silent truncate of over-long rows). The `Try_Make_Table` form treats the same condition as `Table_Row_Cell_Overflow`. Phase 3 documentation must call this out at both signatures: callers who want the truncation default use `Make_Table`; callers who want explicit failure use `Try_Make_Table`.

### 7.5 No exceptions

Per ADR-0010, this crate raises no exceptions for control flow. All failures are either silent defaults (total API) or `Layout_Error` values inside `Result.Err` (`Try_*` API).

---

## 8. Risks and Open Questions

### R-1: Tab expansion order interacts with reflow's own tab handling
`aclida_reflow.Wrap` accepts a `Tab_Width` option that itself expands tabs. We expand tabs at Step 0 of both pipelines (before reflow runs at Step 2). The second pass inside reflow is then a no-op. If reflow's tab behaviour ever changes (e.g. tabs become significant for some new option), Step 0 may need revisiting. Documented; low risk.

### R-2: Visible width of styled content
ANSI byte sequences must be skipped by width measurement. We use `Aclida.Style.Visible_Width`, which is the project-wide authoritative measurement. Risk is bounded by Style's correctness; not a layout-specific risk.

### R-3: SPARK level `none` precludes early formal verification
The arena invariant (cross-arena indices are impossible after `Join_*`) is informally documented but not proved. A bug in arena merging would manifest as a `Constraint_Error` on `Arena.Get (id)` inside `Render_Tree`. Mitigation: dense AUnit coverage of `Join_*` permutations in Phase 6 (test phase).

### R-4: Border glyph multi-column width
Box-Drawing characters are universally single-column, but a user-provided custom border could legally contain wide glyphs. Step 7's budget-then-pad policy (C2 fix) prevents mid-grapheme truncation, but the rendered visible width of a box with such a border may exceed the nominal width by up to one column. Documented.

### R-5: Arena copy cost on `Join_*`
**New in revision 2.** Each `Join_*` call appends every node of every input box's arena into the result arena. For deeply-joined boxes (joins of joins of joins), the total node count grows linearly per nesting level, and each `Join_*` copies all prior nodes. Total cost across a chain of `K` joins is `O(K × N_avg)` which is `O(K²)` in the worst case (deeply chained left-association). Mitigation: callers that build large joined structures should prefer single-call `Join_*` with all children at once (`O(N)` total). Documented; the API encourages this pattern by accepting `Box_Array`.

The previous R-5 (materialise-at-join risk) is removed entirely — that approach is no longer in this design.

### R-6: No automatic capability-driven ASCII fallback
`ASCII_Border` exists but the user must select it explicitly. A future "auto-fallback to ASCII when Caps lacks UTF-8" feature is in §12 Future Work. Low risk because terminal capabilities are well-detected by `termicap` today and box-drawing characters are universally supported on modern terminals.

### R-7: `With_Row_Style` index validity
The total `With_Row_Style` accepts any `Positive` index. Indices out of range of the current row count are silently ignored. Phase 3 `.ads` documentation must state this explicitly to prevent silent style loss.

### R-8: `String_Type'Length` vs `Aclida.Style.Visible_Width`
Layout code must never use `'Length` for column-width arithmetic. Reviewer / Phase 3 author must verify every width-arithmetic site uses `Visible_Width`. This is a discipline risk, not a design risk.

### R-9: Functional vs Formal vector trade-off
**New in revision 2.** `SPARK.Containers.Functional.Vectors` would offer purely functional updates (no mutation, free aliasing). We chose `Formal.Vectors` for two reasons: (a) project precedent in `aclida_cli` (5 instantiations), and (b) `Functional.Vectors` is heavier and is reserved for proof contexts we are not entering in v1. If future SPARK escalation prefers `Functional.Vectors`, the change is local to the body. Documented.

### R-10: Multi-line cell row-height interaction with Box `Height`
**New in revision 2.** A `Box_Type` with `Height > 0` constraints the box's vertical extent, but a join of multi-line cells (e.g. a table rendered through a Box with pinned height) may produce content taller than `Height`. The pipeline truncates per `V_Align` at Step 3. Callers may be surprised that table content gets cut. Documented; the pipeline order (Step 2 width / Step 3 height) is unchanged from v1.

### Open questions for the Phase 2 reviewer

- **OQ-D (new):** The recursive arena holds all leaves of all input boxes after `Join_*`. For very large input boxes (e.g. 10⁴ leaves), the resulting `Box_Type` value is large to copy by value. Should we expose a hint in the API ("for large compositions, prefer single-call `Join_*` with `Box_Array`")? Or is the documentation in R-5 sufficient?
- **OQ-E (new):** Should `Ellipsis` policy's literal ellipsis character be locale-configurable, or is `"…"` (with ASCII fallback `"..."`) sufficient for v1? Rich hardcodes `"…"`; Spectre.Console hardcodes the same.
- **OQ-F (new):** `Try_Make_Table` rejects overflow but the total `Make_Table` truncates. Should `Make_Table` log a warning on truncation, or remain entirely silent? Recommendation: silent, to match OQ-2 verbatim.

---

## 9. Architecture Decisions

This section is a brief summary of design decisions formalised by overrides A1–A6.

| Decision | Choice | Rationale |
|---|---|---|
| D-1 (revised) | Selective `Try_*` API | Total API as default + Try_* for real validation. Follows `Hyperlink`/`Try_Hyperlink` precedent. |
| D-2 (revised) | 5 public packages + 3 internal | Split by concern (borders, boxes, joins, tables) per user override A1. |
| D-3 (revised) | Recursive arena tree (Oracle A3) | `Box_Type` is opaque; arena via `SPARK.Containers.Formal.Vectors`; no access types in spec. |
| D-4 (new) | Configurable `Overflow_Policy` | Rich + Spectre.Console convergence on `Fold` / `Crop` / `Ellipsis`. Default `Fold`. Per-column override. |
| D-5 (new) | Drop `Wrap_Hard` from v1 | Reflow's `Break_Anywhere` falls back to `Overflow` (verified). False promise avoided. Moved to §12. |

---

## 10. Traceability Matrix

All 73 `FUNC-LAYOUT-*` UIDs are addressed by this spec.

| Requirement | Title (abbreviated) | Spec section(s) |
|---|---|---|
| FUNC-LAYOUT-010 | `Border_Style` 13-field record | §3.1, §4.1 |
| FUNC-LAYOUT-011 | `Rounded_Border` constant | §4.1 |
| FUNC-LAYOUT-012 | `Normal_Border` constant | §4.1 |
| FUNC-LAYOUT-013 | `Thick_Border` constant | §4.1 |
| FUNC-LAYOUT-014 | `Double_Border` constant | §4.1 |
| FUNC-LAYOUT-015 | `ASCII_Border` constant | §4.1, §8 R-6, §12 |
| FUNC-LAYOUT-016 | Custom border (total + Try) | §3.1, §4.1, §7.2 |
| FUNC-LAYOUT-017 | Border glyph column budgeting via Umwi | §4.6 Step 7, §8 R-4 |
| FUNC-LAYOUT-020 | `Alignment` enum | §3.1, §4.2 |
| FUNC-LAYOUT-021 | `Vertical_Alignment` enum | §3.1, §4.2 |
| FUNC-LAYOUT-022 | Default alignment values | §3.2, §4.2 |
| FUNC-LAYOUT-023 | Alignment uses terminal columns | §4.6 Step 4 |
| FUNC-LAYOUT-024 | Left alignment — trailing pad | §4.6 Step 4 |
| FUNC-LAYOUT-025 | Right alignment — leading pad | §4.6 Step 4 |
| FUNC-LAYOUT-026 | Center alignment — split pad | §4.6 Step 4 |
| FUNC-LAYOUT-027 | Vertical alignment fills blank lines | §4.6 Step 3, Step 5 |
| FUNC-LAYOUT-030 | `Box_Type` is private | §3.1, §3.2 |
| FUNC-LAYOUT-031 | `Make_Box` constructor | §3.2, §4.3, §7.1 |
| FUNC-LAYOUT-032 | `With_Width` setter | §3.2, §4.3, §4.6 Step 2 |
| FUNC-LAYOUT-033 | `With_Height` setter | §3.2, §4.3, §4.6 Step 3 |
| FUNC-LAYOUT-034 | `With_Padding` setter | §4.3 |
| FUNC-LAYOUT-035 | `With_Margin` setter | §4.3 |
| FUNC-LAYOUT-036 | `With_Border` (Box) setter | §4.3, §7.2 |
| FUNC-LAYOUT-037 | `With_Alignment` setter | §4.3 |
| FUNC-LAYOUT-037B | `With_Style` setter | §4.3 |
| FUNC-LAYOUT-037C | `With_Border_Style` setter | §4.3 |
| FUNC-LAYOUT-037D | Box `Render` signature | §4.2, §4.6 final paragraph |
| FUNC-LAYOUT-038 | Box pipeline Steps 1–2 (tokenise + constraints) | §4.6 Steps 1 & 2 |
| FUNC-LAYOUT-039 | Box pipeline Steps 3–5 (width, H-align, V-align) | §4.6 Steps 3, 4, 5 |
| FUNC-LAYOUT-039A | Box pipeline Steps 6–8 (padding, border, margin) | §4.6 Steps 6, 7, 8 |
| FUNC-LAYOUT-039B | Box pipeline Step 9 (style application) | §4.6 Step 9 |
| FUNC-LAYOUT-040 | TRBL parameter order | §4.3 |
| FUNC-LAYOUT-041 | Padding is inner | §4.6 Steps 6 & 7 |
| FUNC-LAYOUT-042 | Vertical padding inserts blank lines | §4.6 Step 6 |
| FUNC-LAYOUT-043 | Horizontal padding inserts prefix/suffix spaces | §4.6 Step 6 |
| FUNC-LAYOUT-044 | Default padding is zero | §3.2 |
| FUNC-LAYOUT-045 | Margin is outer | §4.6 Step 8 |
| FUNC-LAYOUT-046 | Vertical margin inserts blank lines (no spaces) | §4.6 Step 8 |
| FUNC-LAYOUT-047 | Horizontal margin — leading spaces only | §4.6 Step 8 |
| FUNC-LAYOUT-048 | Default margin is zero | §3.2 |
| FUNC-LAYOUT-050 | `Box_Array` unconstrained array | §3.1 |
| FUNC-LAYOUT-051 | `Join_Horizontal` signature | §4.4, §3.3 |
| FUNC-LAYOUT-052 | `Join_Horizontal` height-mismatch padding | §3.3, §4.8 |
| FUNC-LAYOUT-053 | `Join_Horizontal` empty array → empty Box | §3.3, §4.4, §7.1 |
| FUNC-LAYOUT-054 | `Join_Vertical` signature | §4.4, §3.3 |
| FUNC-LAYOUT-055 | `Join_Vertical` width-mismatch padding | §3.3, §4.8 |
| FUNC-LAYOUT-056 | `Join_Vertical` empty array → empty Box | §3.3, §4.4, §7.1 |
| FUNC-LAYOUT-060 | `Table_Type` is private | §3.5, §4.5 |
| FUNC-LAYOUT-061 | `String_Array` type | §3.1, §4.5 |
| FUNC-LAYOUT-062 | `Make_Table` constructor | §3.5, §4.5, §7.1 |
| FUNC-LAYOUT-063 | `With_Headers` setter | §3.5, §4.5 |
| FUNC-LAYOUT-064 | `Append_Row` setter | §3.5, §4.5 |
| FUNC-LAYOUT-065 | `With_Column_Alignment` setter | §4.5 |
| FUNC-LAYOUT-066 | `With_Column_Width` setter | §4.5, §4.7 Step 2, §7.1 |
| FUNC-LAYOUT-067 | `With_Border` (Table) setter | §4.5 |
| FUNC-LAYOUT-068 | `With_Header_Style` setter | §4.5 |
| FUNC-LAYOUT-068B | `With_Row_Style` setter | §4.5, §7.1, §8 R-7 |
| FUNC-LAYOUT-068C | Table `Render` signature | §4.2, §4.7 final paragraph |
| FUNC-LAYOUT-070 | Table Step 1 — column count | §4.7 Step 1 |
| FUNC-LAYOUT-071 | Table Step 2 — column width inference | §4.7 Step 2 |
| FUNC-LAYOUT-072 | Table Step 3 — header row | §4.7 Step 3 |
| FUNC-LAYOUT-073 | Table Step 4 — header separator | §4.7 Step 4 |
| FUNC-LAYOUT-074 | Table Step 5 — body rows + overflow/underflow | §3.5, §4.5, §4.7 Step 5, §7.1, §7.2 |
| FUNC-LAYOUT-075 | Table Step 6 — bottom border | §4.7 Step 6, C3 fix |
| FUNC-LAYOUT-070B | Width measurement uses Umwi | §1, §4.9, §8 R-8 |
| FUNC-LAYOUT-071B | Styled-content width via `Aclida.Style.Visible_Width` | §4.6 Step 2 / Step 4, §4.7 Step 2, §8 R-2 |
| FUNC-LAYOUT-072B | CJK wide characters count as 2 columns | §1, §4.7 Step 2, §8 R-4 |
| FUNC-LAYOUT-073B | ANSI sequences are opaque | §1, §4.6 Step 9, §4.8 |
| FUNC-LAYOUT-074B | No direct ANSI emission | §1, §4.6 Step 9, §6 |
| FUNC-LAYOUT-075B | All public text is `String_Type`; UTF-8 only at boundaries | §3.1, §3.6, §4.9 |
| FUNC-LAYOUT-076 | `Terminal_Capabilities` accepted and forwarded | §4.2, §4.10 |
| FUNC-LAYOUT-077 | Performance is O(rows × cols) / O(lines) | §2 (arena bounds), §3.3 (join complexity), §4.6/§4.7 (linear-pass). **Narrative softening:** with `Fold` in play, complexity widens to `O(total cell text size + rows × cols)` — still linear, but the simple `O(rows × cols)` claim assumes no wrapping. |
| FUNC-LAYOUT-078 | Tab pre-expansion to spaces at tab-width 8 | §1, §4.6 Step 0, §4.7 Step 0, §8 R-1 |

**Coverage check:** 73 unique `FUNC-LAYOUT-*` UIDs in the seven sdoc files. All 73 appear in this table.

---

## 11. Framework Survey

This section is rewritten from local source clones at `existing/layout-frameworks/`. Each subsection cites at least three file:line references read directly. Verdicts are explicit: **Adopt** (we use this design), **Adapt** (we use a modified form), **Reject** (we deliberately diverge).

### 11.1 Lipgloss (Go) — `existing/layout-frameworks/lipgloss/`

**Architecture.** Single flat `Style` struct (`style.go:141`) containing all props, colours, attributes, dimensions, and link metadata. Composition happens by **materialisation** — `Style.Render` flattens to a `string`; no nested struct tree.

**Border model.** `Border` is a 13-field struct of **strings** (not runes), enabling multi-character glyphs (`borders.go:14-23`). Five predefined borders as package-level vars (`borders.go:67-90` — `normalBorder`, `roundedBorder` immediately following). The 13 fields match our `Border_Style` exactly: corners, edges, T-junctions, and the inner `Middle` cross.

**Position model.** `type Position float64` (`position.go:10-20`) with constants `Top = 0.0`, `Bottom = 1.0`, `Center = 0.5`, etc. Fractional alignment is a Lipgloss innovation.

**Builder pattern.** Immutable-return-by-value (`style.go:208`-ish — all `Set*` methods take and return `Style` by value).

**Width measurement.** `displaywidth` package (CJK-aware), `uniseg` for grapheme clustering. Visible in `borders.go:1-7` imports.

**Verdicts:**
- **Adopt**: 13-field `Border_Style` of strings (not Wide_Character); 5 named borders as `constant` values; immutable builder pattern.
- **Adapt**: Border field shape mapped to Ada `String_Type` from Go `string`.
- **Reject**: Fractional `Position` — we use 3-value enums (`Top`/`Middle`/`Bottom`, `Left`/`Center`/`Right`) for v1 because the sdoc requirements name discrete enums (FUNC-LAYOUT-020, 021). Fractional `Position` is in §12 Future Work.

### 11.2 Ratatui (Rust) — `existing/layout-frameworks/ratatui/`

**Architecture.** Recursive tree model: **`Text` is a sequence of `Line`s; `Line` is a sequence of `Span`s; `Span` is styled text** (`ratatui-core/src/text/`: `text.rs`, `line.rs:1-20`, `span.rs`, `grapheme.rs`). Each level carries its own `Style`. This is the **strongest precedent for our recursive `Box_Type`** — Ratatui demonstrates that a tree of styled fragments can be rendered with a single pass.

**Border model.** Bitflags (`ratatui-widgets/src/borders.rs:8-23`): `Borders::TOP | Borders::LEFT` for per-side selection. Distinct from glyph choice (`BorderType` is a separate enum).

**Layout engine.** Constraint solver (`Min`, `Max`, `Length`, `Percentage`, `Ratio`, `Fill`). Distinct from join — Ratatui's `Layout` is a screen-tiling primitive, not a box-joining one.

**Table cells.** Each cell is a `Text<'a>` — itself a tree. No explicit overflow enum in `Table`; rendering silently clips to cell width.

**Width measurement.** `unicode-width` crate (visible in `text/line.rs:10` import `use unicode_width::UnicodeWidthStr;`).

**Verdicts:**
- **Adopt**: Recursive tree model — our `Node_Record` with `Leaf` / `Join_H` / `Join_V` variants parallels Ratatui's `Text` / `Line` / `Span` hierarchy.
- **Reject**: Bitflag per-side border selector — sdoc requirements (FUNC-LAYOUT-010..016) define the border as a whole record, not a per-side selector. Moved to §12 Future Work (bitflag-style border-sides selector).
- **Reject**: Constraint solver `Layout` — v1 has only `Join_*`. The `Layout`/`Splitter` primitive is in §12 Future Work.
- **Reject**: Silent table clipping — we adopt Rich's explicit `Overflow_Policy` enum instead.

### 11.3 Rich (Python) — `existing/layout-frameworks/rich/` (PRIMARY OVERFLOW PRECEDENT)

**Architecture.** Tree of `Renderable`s via the `__rich_console__` protocol (`rich/console.py:256`-ish — `RenderResult` is `Iterable[Union[Segment, RenderableType]]`). Nested renderables compose by yielding segments to the parent; the parent does not flatten them prematurely.

**Column overflow enum.** `Column.overflow: "fold" | "crop" | "ellipsis"` (`rich/table.py:90-91`). Default is `"ellipsis"` in Rich; we choose `Fold` as default because our context is help text rather than data tables. The three names are **adopted exactly**.

**Column-width algorithm.** Measure → flex → collapse → expand (`rich/table.py:523`-ish — see `_calculate_column_widths`). Our v1 is simpler (max-of-cell-widths, no auto-flex), but the multi-phase approach is referenced for §12 Future Work.

**Box / panel nesting.** Inner Panel rendering yields segments preserved by outer Panel (no string flattening). Visible in `rich/panel.py` `__rich_console__` implementation.

**Width measurement.** Internal `_unicode_data` tables (`rich/cells.py:1-30`) — `_SINGLE_CELL_UNICODE_RANGES` lists exact codepoint ranges for 1-column characters. Cell width via `get_character_cell_size`.

**Box styles.** 19 box styles enumerated in `rich/box.py:186`-ish (HEAVY_HEAD, ROUNDED, etc.). Substitution maps `ascii_only` / `legacy_windows` (`rich/box.py:60-80`) — exactly the auto-fallback feature we move to §12 Future Work.

**Padding.** CSS 1/2/4-tuple normalisation.

**Verdicts:**
- **Adopt**: `Overflow_Policy = (Fold, Crop, Ellipsis)` — names verbatim.
- **Adopt**: Tree of renderables — parallel to our recursive arena.
- **Adapt**: Default `Overflow_Policy => Fold` (Rich defaults to Ellipsis; we prefer Fold for help text).
- **Reject (v1)**: Multi-phase column-width auto-flex — v1 uses simple max-of-widths. Moved to §12 Future Work.
- **Reject (v1)**: Box-style auto-substitution by capability — moved to §12 Future Work (capability-aware ASCII fallback).

### 11.4 Spectre.Console (.NET) — `existing/layout-frameworks/spectre.console/` (PRIMARY ARCHITECTURE PRECEDENT)

**Architecture.** `IRenderable` interface (`src/Spectre.Console/Rendering/IRenderable.cs:6-23`) with two methods:
- `Measurement Measure(RenderOptions options, int maxWidth)` — returns `(Min, Max)` width.
- `IEnumerable<Segment> Render(RenderOptions options, int maxWidth)` — returns a stream of styled segments.

This **two-phase Measure+Render** model is the cleanest precedent for a recursive tree. Segments are pre-styled fragments; merging happens via `Segment.Merge` (visible in the same file, line ~52).

**Overflow enum.** `enum Overflow { Fold = 0, Crop = 1, Ellipsis = 2 }` (`src/Spectre.Console/Overflow.cs:6-22`) — **identical to Rich's three names**, confirming the cross-framework convergence. We adopt these names verbatim.

**Border model.** `abstract class BoxBorder` (`src/Spectre.Console/BoxBorder.cs:6-19`) with virtual `SafeBorder` property and abstract `GetPart(BoxBorderPart)`. Concrete subclasses for each named border. `SafeBorder` is the auto-fallback to ASCII when the terminal can't render the full glyph set.

**Panel nesting.** Inner Panel preserves nested Panel borders via segment-stream weaving (`src/Spectre.Console/Widgets/Panel.cs:147`-ish — `((IRenderable)child).Render(options with { Height = height }, innerWidth)` then split-and-emit per-line). Critical insight: render the inner first, then weave outer border around it.

**Width measurement.** `UnicodeCalculator.GetWidth` (`src/Spectre.Console/Internal/Cell.cs:26`-ish).

**Verdicts:**
- **Adopt**: Two-phase Measure-then-Render model — adapted to our pipeline as "Step 2 computes target width (measure), Step 3+ renders".
- **Adopt**: `Overflow = (Fold, Crop, Ellipsis)` — three-name convergence confirmed.
- **Adapt**: `BoxBorder` abstract class → `Border_Style` record (we use records rather than tagged types because v1 has only 5 concrete borders + user-defined ones; the polymorphism is overkill).
- **Reject (v1)**: `SafeBorder` property — moved to §12 Future Work (auto-`ASCII_Border` fallback based on Termicap UTF-8 capability).
- **Reject (v1)**: `IRenderable` user-defined renderables — we have a closed tree (`Leaf` / `Join_H` / `Join_V`). Moved to §12 Future Work (Renderable protocol generalisation).

### 11.5 Blessed-contrib (Node) — `existing/layout-frameworks/blessed-contrib/`

**Architecture.** Not a meaningful precedent. 12-column Bootstrap-style grid (`lib/layout/grid.js`) for dashboard widgets, single-line truncation in Table (`lib/widget/table.js:86`-ish), no nested rendering protocol.

**Verdict:** **Reject in full.** Documented here for completeness; no design influence.

### 11.6 Summary table

| Precedent | What we adopt | What we reject |
|---|---|---|
| Lipgloss | 13-field Border, 5 named constants, immutable builders | Fractional Position, single flat Style |
| Ratatui | Recursive tree (Leaf / Join_H / Join_V) | Bitflag border-sides, constraint-solver Layout |
| Rich | `Fold`/`Crop`/`Ellipsis` names, tree of renderables | Auto-flex column widths, auto box-style substitution |
| Spectre.Console | Measure-then-Render two-phase, `Overflow` enum exact | `IRenderable` user-protocol, `SafeBorder` auto-fallback |
| Blessed-contrib | (nothing) | Grid system, single-line cells |

---

## 12. Future Work (Post-v1)

These items are deliberately excluded from v1 with explicit rationale. Each cites a framework precedent where applicable.

| Item | Rationale | Precedent |
|---|---|---|
| **`Wrap_Hard` overflow policy** | Requires `aclida_reflow.Long_Word_Mode => Break_Anywhere` to actually break at grapheme boundaries. Per `docs/tech-specs/text-reflow.md` §4.1 step 6, current reflow falls back to `Overflow`. Advertising `Wrap_Hard` in v1 would be a false promise. | n/a (project-internal blocker) |
| **Per-Box configurable `tab_width`** | Currently fixed at 8 (FUNC-LAYOUT-078). Some terminals or callers may prefer 4 or 2. Add `With_Tab_Width (B, N)` builder. | n/a |
| **Margin background fill** | Currently margin is transparent (OQ-3). Lipgloss supports `MarginBackground`. | Lipgloss `style.go` background fields |
| **Auto-`ASCII_Border` fallback** | Currently always user-chosen (OQ-6). When `Caps` indicates no UTF-8, automatically substitute `ASCII_Border` glyph-by-glyph. | Spectre.Console `BoxBorder.SafeBorder`; Rich `Box.substitute(safe=True)` (`rich/box.py:67`) |
| **Runtime style mutation after `Make_Box`** | Currently disallowed; builder pattern is immutable. v2 could expose `Update_Style (B, fn)`. | Lipgloss style-by-value mutation pattern |
| **Layout / Splitter primitive** | Ratio-based screen tiling (`Min`, `Max`, `Percentage`, `Ratio`, `Fill`) — distinct from `Join_*`. Useful for dashboard CLIs. | Ratatui `Layout` (`ratatui-core/src/layout/`); Spectre.Console `Layout` widget |
| **Bitflag-style border-sides selector** | Currently a border is either fully on or fully off. `Borders::TOP \| Borders::LEFT` would allow per-side suppression for callers wanting half-borders. | Ratatui `Borders` bitflags (`ratatui-widgets/src/borders.rs:12-23`) |
| **Custom user-provided border glyph sets with capability-aware fallback** | Pairs naturally with auto-ASCII fallback above. User provides primary + fallback border styles; layout picks based on `Caps`. | Spectre.Console `BoxBorder` virtual `SafeBorder` |
| **Border gradient colours per side** | Lipgloss supports `borderTopFgColor`, `borderBottomFgColor`, etc. Requires expanding `With_Border_Style` to a 4-tuple or a record. | Lipgloss `style.go` border-colour fields |
| **Fractional `Position` (0.0–1.0)** | Continuous alignment vs. 3-value enum. Sdoc requirements fix the 3-value enum for v1 (FUNC-LAYOUT-020, 021). | Lipgloss `position.go:10` `type Position float64` |
| **`I_Renderable` interface for user-defined renderables** | A tagged interface allowing user types to participate in `Join_*` and table cells. Trade-off: tagged types complicate SPARK escalation. Only if SPARK level escalates and the tradeoff becomes acceptable. | Spectre.Console `IRenderable` (`Rendering/IRenderable.cs:6`); Rich `__rich_console__` protocol |
| **Multi-phase auto-flex column widths** | Rich's measure/flex/collapse/expand. Useful when tables exceed terminal width. v1 uses simple max-of-widths. | Rich `rich/table.py:523` `_calculate_column_widths` |
| **Sparse border rendering (rounded corner styles per corner)** | Currently corner glyphs come from a single `Border_Style` record. v2 could allow per-corner override (e.g. rounded top, square bottom). | n/a (extension) |

---

## 13. Framework Files Consulted

The following files were read during this revision and are cited above. All are inside the `existing/layout-frameworks/` shallow clones; none were modified.

| Framework | Files (file:line ranges read) |
|---|---|
| Lipgloss | `borders.go:10-30`, `borders.go:60-90`, `position.go:1-30`, `style.go:138-160` |
| Ratatui | `ratatui-core/src/text/line.rs:1-20`, `ratatui-widgets/src/borders.rs:1-30`, directory listing of `ratatui-core/src/text/` |
| Rich | `rich/table.py:38-130`, `rich/box.py:60-80`, `rich/cells.py:1-30` |
| Spectre.Console | `src/Spectre.Console/Overflow.cs:1-24` (full file), `src/Spectre.Console/Rendering/IRenderable.cs:1-55`, `src/Spectre.Console/BoxBorder.cs:1-30`, `src/Spectre.Console/Widgets/Panel.cs:140-160` |
| Blessed-contrib | directory listing of `lib/layout/` only — verdict: not a precedent |

Additional project-internal precedent files read:

| Project file | Purpose |
|---|---|
| `libs/common/src/aclida-results.ads` (full) | Confirm `Aclida.Results` generic signature: `Success_Type`, `Error_Type`. |
| `libs/style/src/aclida-style.ads:65-175, 320-395` | Confirm `Try_Hyperlink` shape: `package Hyperlink_Results is new Aclida.Results (...)`, `subtype Hyperlink_Result is ...`, function returns `Hyperlink_Result`. |
| `libs/cli/src/aclida-cli-command.ads:47, 110, 124, 341, 429` | Confirm `SPARK.Containers.Formal.Vectors` accepts `String_Type` and custom `=`. |
| `libs/cli/src/aclida-cli-parsing-tokens.ads:38, 180` | Second confirmation of `Formal.Vectors` precedent. |
| `docs/tech-specs/text-reflow.md` lines 40-50, 117-173, 346-362 | Confirm `Long_Word_Mode = (Overflow, Break_Anywhere)`, default `Overflow`, and that `Break_Anywhere` falls back to `Overflow` in v1 (OQ-1 in reflow). Justifies excluding `Wrap_Hard`. |

---

## 14. Phase 3 Acceptance Criteria

Phase 3 (`spec-to-ads`) is complete when:

1. Five public `.ads` files exist with package names matching §2: `aclida-layout.ads`, `aclida-layout-borders.ads`, `aclida-layout-boxes.ads`, `aclida-layout-joins.ads`, `aclida-layout-tables.ads`.
2. Three internal `.ads` files exist matching §2 internal child packages.
3. No public spec contains an access type, a SPARK aspect (`Pre`/`Post`/`Global`/`Depends`/`SPARK_Mode`), or a built-in `String` in any public profile.
4. `Box_Type` and `Table_Type` are `private` records with body-only completion.
5. `Layout_Error` enum has exactly the five values in §3.1.
6. `Overflow_Policy` has exactly three values: `Fold`, `Crop`, `Ellipsis`. `Wrap_Hard` is **absent**.
7. The three `Try_*` functions of §7.2 exist; no other `Try_*` is added.
8. Every public function has a documentation comment per `existing/CODING_STYLE.md` with `@relation(FUNC-LAYOUT-NNN)` for at least one UID, and the union of all `@relation` annotations covers all 73 UIDs.
9. The body uses `SPARK.Containers.Formal.Vectors` for the arena.
10. Alire crate `aclida_layout` declares dependencies per §6 and compiles standalone via `alr build` (no dependency on `aclida_cli`).
