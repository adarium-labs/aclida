# Technical Specification: Terminal Layout (`aclida_layout`)

**Requirements:** `FUNC-LAYOUT-*` (Redefined)
**Date:** 2026-05-15
**Status:** Draft (Revision 3 — Modernized Architecture)

---

## Revision History

| Rev | Date       | Author         | Summary |
|-----|------------|----------------|---------|
| 3   | 2026-05-15 | Gemini 3.1 Pro | **Complete Architectural Pivot.** Replaced recursive arena Box model with a 2-pass Declarative Constraint Solver (Ratatui-inspired). Separated Geometry (Rects) from Decoration (Borders/Padding). Introduced Explicit Composition Operators (Split, Place, Overlay) and Border Join Algebra for seam collapsing. |

---

## 1. Overview

`aclida_layout` is pivoted from a procedural string-concatenation engine to a **declarative geometry engine**. It separates the "negotiation of space" (Geometry) from the "filling of space" (Decoration/Painting).

### 1.1 Architectural Pillars
1. **Separation of Concerns:** 
   - **Geometry Layer:** Purely mathematical 2D coordinate system (`Rect_Type`).
   - **Decoration Layer:** Styling, Borders, Padding, and Margins applied *into* a solved Rect.
2. **Declarative Constraint Solver:** Layout is defined by a list of prioritized `Constraint_Type` variants (`Length`, `Min`, `Max`, `Percentage`, `Fill`).
3. **Explicit Composition:** Replaced `Join` with `Split` (partitioning), `Place` (alignment), and `Overlay` (z-stacking).
4. **Border Join Algebra:** Shared edges between adjacent Rects are collapsed into single-cell semantic junctions (e.g., `├`, `┼`) rather than double-borders.
5. **SPARK-First Design:** Geometry resolution is purely functional and naturally suited for SPARK formal verification.

---

## 2. Core Primitives

### 2.1 Geometry: `Rect_Type`
Represents a 2D region on the terminal grid.
```ada
type Rect_Type is record
   X, Y          : Natural;
   Width, Height : Natural;
end record;
```

### 2.2 Constraints: `Constraint_Type`
Declarative rules for space allocation.
```ada
type Constraint_Type is record (Kind : Constraint_Kind)
   case Kind is
      when Length     => Value : Positive;
      when Percentage => Percent : Unit_Interval; -- 0.0 .. 1.0
      when Min | Max  => Bound : Positive;
      when Fill       => Weight : Positive := 1;
   end case;
end record;
```

---

## 3. The Layout Solver (`Aclida.Layout.Solver`)

The solver replaces the recursive arena. It performs a top-down subdivision of a "Root Rect" (usually the terminal size) into a collection of child Rects.

### 3.1 `Split` Operator
Partitions a `Rect` into segments along an axis.
```ada
function Split 
  (Area        : Rect_Type; 
   Direction   : Direction_Type; -- Horizontal | Vertical
   Constraints : Constraint_Array;
   Flex        : Flex_Mode := Start) 
   return Rect_Array;
```
**Algorithm:**
1. Calculate fixed-size constraints (`Length`).
2. Allocate proportional constraints (`Percentage`).
3. Distribute remaining space to `Fill` constraints weighted by their values.
4. Respect `Min`/`Max` bounds during distribution.
5. Apply `Flex` (e.g., `Space_Between`) to the remaining slack.

---

## 4. The Decoration Layer (`Aclida.Layout.Block`)

A `Block` is an "Area Transformer". It takes a `Rect` allocated by the solver and subtracts space for decorations to yield an inner `Content_Rect`.

### 4.1 The Box Model
- **Outer Rect:** The total area allocated by the solver.
- **Margin:** Transparent gap outside the border.
- **Border:** The frame line.
- **Padding:** Gap between border and content.
- **Inner Rect:** The remaining area for actual text rendering.

### 4.2 Border Join Algebra (Seam Collapsing)
To avoid double-borders when two blocks are adjacent:
- The `Layout_Canvas` maintains a map of "Seams".
- When a `Split` creates adjacent Rects, the shared boundary is marked.
- The renderer uses a lookup table of Unicode Box-Drawing characters to resolve the junction (e.g., if a vertical split meets a horizontal border, emit `┬`).

---

## 5. Composition Operators

### 5.1 `Place` (Alignment)
Positions a child of intrinsic size `(w, h)` within a larger `Rect`.
```ada
function Place
  (Container : Rect_Type;
   Size      : Size_Type;
   H_Align   : Alignment := Center;
   V_Align   : Alignment := Center)
   return Rect_Type;
```

### 5.2 `Overlay` (Z-Axis)
Allows drawing a Rect on top of existing content. Used for tooltips, modals, and popovers.

---

## 6. Unified Table Engine

Tables are no longer a separate 7-step engine. A Table is a **Layout Template**:
1. **Measure:** Determine intrinsic width of columns based on content.
2. **Solve:** Pass widths as `Constraints` to a `Split` operator.
3. **Repeat:** Apply the resulting horizontal `Rect_Array` to every row.
4. **Render:** Fill the Rects with cell content.

---

## 7. Future Proofing & SPARK

By moving to a pure-functional `Rect` transformer model:
1. **Responsive UI:** Re-solving the layout on terminal resize is trivial and fast.
2. **Verification:** Proving that `Split` segments never overlap and always fit within the parent `Rect` is a high-value SPARK target.
3. **Caching:** Solved layouts can be cached by `(Rect, Constraints)` signature.

---

## 8. Summary of Requirement Changes

| Old Concept | New Concept | Benefit |
| :--- | :--- | :--- |
| `Box_Type` Arena | `Layout_Tree` of `Rects` | Decoupled geometry; no arena copying. |
| `Join_Horizontal` | `Split(Horizontal, ...)` | Declarative space negotiation. |
| Padding-based sizing | `Constraint_Type` | Explicit, predictable distribution. |
| Procedural Table | Grid-based Layout | Unified architectural pattern. |
| Double Borders | Border Join Algebra | Professional, seamless UI. |
