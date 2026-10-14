# Technical Specification: Terminal Layout (`aclida_layout`)

**Roadmap ID:** TERMINAL-LAYOUT (tier 4, pending)
**Crate:** `libs/layout` (`aclida_layout` 0.1.0-dev)
**Status:** Not implemented. The crate is a skeleton; the design below is a
proposal that no requirement or code implements yet.
**Date:** 2026-10-14 (Rev 4, merge of Rev 2 and Rev 3)

---

## Revision History

| Rev | Date | Summary |
|-----|------|---------|
| 1 | 2026-05-13 | First draft: one flat package, joins materialised at join time, total-only API. |
| 2 | 2026-05-14 | Rewrite: five public packages and three internal ones, a recursive arena `Box_Type`, configurable table `Overflow_Policy`, selective `Try_*` API, framework survey. Draft, never implemented. |
| 3 | 2026-05-15 | Architectural pivot, published as the separate `v3-terminal-layout.md`: a declarative constraint solver (Ratatui-like) with `Rect_Type`, `Constraint_Type`, `Split` / `Place` / `Overlay`, and border join algebra. Draft, never implemented. |
| 4 | 2026-10-14 | Track 2 W5: Rev 2 and Rev 3 merged into this one document, which states what `libs/layout/src` implements; `v3-terminal-layout.md` deleted. Rev 3 is the latest proposal; Rev 2 is kept as the earlier alternative. |

---

## 1. As Implemented (at `28b7624`)

`libs/layout/src` holds one unit:

```ada
package Aclida.Layout is

end Aclida.Layout;
```

- The package is empty: no type, no subprogram, no `SPARK_Mode` aspect.
- The test project (`libs/layout/tests`) builds an AUnit runner with an empty
  suite. The examples project (`libs/layout/examples`) has no program.
- `libs/layout/alire.toml` depends on `anystrings`, `gnatprove`, `sparklib`
  and `aclida_style` (path pins on `../../../anystring` and `../style`).
- No crate of the repository depends on `aclida_layout` (the meta package
  `meta/aclida/alire.toml` lists it commented out).
- No requirement covers the crate: `requirements/` has no layout statement,
  and the 73 legacy `FUNC-LAYOUT-*` UIDs cited by Rev 2 are not in the
  repository any more.

Building a layout feature starts with the feature workflow
(`engine/workflow/`): requirements first, then this specification is
rewritten from them.

---

## 2. Not Implemented / Future

Everything in this section is design proposal only. None of the packages,
types or subprograms named below exists.

### 2.1 Common Ground of the Two Proposals

Both drafts agree on these constraints, which follow the project rules:

- All public text is `String_Type` from `anystrings` (ADR-0006).
- No ANSI escape is written by the layout crate; styling goes through
  `Aclida.Style` (and terminal output through `Aclida.Terminal`, ADR-0019).
- Widths are display widths (wide glyphs and grapheme clusters count by
  column), measured with the existing width helpers (`Aclida.Style`, Umwi),
  and text is wrapped or truncated by `aclida_reflow`.
- Value semantics, no access types in the public specifications, errors as
  `Aclida.Results` values, never exceptions.
- The crate does not depend on `aclida_cli`.

### 2.2 Rev 3 Proposal: Declarative Geometry Engine (latest)

Rev 3 separates the negotiation of space (geometry) from the filling of space
(decoration):

1. **Geometry.** A pure 2-D region type and declarative constraints:

   ```ada
   type Rect_Type is record
      X, Y          : Natural;
      Width, Height : Natural;
   end record;

   type Constraint_Type (Kind : Constraint_Kind) is record
      case Kind is
         when Length     => Value   : Positive;
         when Percentage => Percent : Unit_Interval;   --  0.0 .. 1.0
         when Min | Max  => Bound   : Positive;
         when Fill       => Weight  : Positive := 1;
      end case;
   end record;
   ```

2. **Solver** (`Aclida.Layout.Solver`). `Split (Area, Direction,
   Constraints, Flex) return Rect_Array` partitions a rectangle along one
   axis: fixed lengths first, then percentages, then the remaining space to
   `Fill` constraints by weight, within the `Min` / `Max` bounds; the
   `Flex` mode places the slack.
3. **Decoration** (`Aclida.Layout.Block`). A block takes a solved
   rectangle and subtracts margin, border and padding to give the content
   rectangle.
4. **Border join algebra.** Adjacent blocks share one border cell; the
   renderer resolves the junction glyph (`├`, `┬`, `┼`, ...) instead of
   drawing double borders.
5. **Composition.** `Place (Container, Size, H_Align, V_Align) return
   Rect_Type` aligns a child of intrinsic size; `Overlay` draws on top of
   existing content (tooltips, pop-ups).
6. **Tables as a layout template.** Measure the column widths, solve them
   with one `Split`, apply the column rectangles to every row, fill the cells.
7. **SPARK target.** `Split` is a pure function; "segments never overlap and
   always fit in the parent" is the candidate proof.

### 2.3 Rev 2 Proposal: Box Tree and Table Engine (earlier alternative)

Rev 2 composes styled text into bordered boxes, joins and tables:

- **Packages.** Public `Aclida.Layout` (types, `Render`), `.Borders`
  (13-glyph `Border_Style`, the `Normal`, `Rounded`, `Thick`, `Double` and
  `ASCII` borders, `Make_Custom_Border`), `.Boxes` (`Make_Box` and immutable
  `With_*` builders: width, height, padding, margin, border, alignment,
  style), `.Joins` (`Join_Horizontal`, `Join_Vertical`) and `.Tables`
  (`Make_Table`, columns, `Overflow_Policy`); internal `.Internal.Tabs`,
  `.Internal.Width`, `.Internal.Render`.
- **Representation.** `Box_Type` is a private recursive tree held in an
  arena (`SPARK.Containers.Formal.Vectors` of leaf and join nodes); joins
  merge the arenas of their inputs; `Render` walks the tree once.
- **Rendering.** A 10-step box pipeline (tab expansion first) and a 7-step
  table pipeline.
- **Tables.** `Overflow_Policy is (Fold, Crop, Ellipsis)` per table and per
  column, default `Fold` (the Rich / Spectre.Console names). `Wrap_Hard` was
  excluded because `aclida_reflow` did not break inside words at the time.
- **Errors.** A total API by default, plus `Try_*` forms
  (`Try_Make_Custom_Border`, `Try_With_Border`, `Try_Make_Table`) returning
  an `Aclida.Results` instance over a `Layout_Error` enumeration, after the
  `Hyperlink` / `Try_Hyperlink` precedent of `Aclida.Style`.
- **SPARK.** Level `none` for v1; candidate invariants for later: the root
  and every child id of the arena are valid indices, and the rendered width
  is bounded by the outer width of the box.

Rev 2 risks that remain relevant to any design: tab expansion versus reflow's
own tab handling; visible width of styled content; multi-column border
glyphs; the cost of copying large compositions by value; no automatic ASCII
fallback when the terminal cannot show box-drawing glyphs; multi-line cells
versus a fixed box height.

### 2.4 Framework Survey (from Rev 2)

| Precedent | Adopted by Rev 2 | Rejected by Rev 2 |
|---|---|---|
| Lipgloss (Go) | 13-field border, named border constants, immutable builders | fractional position, single flat style |
| Ratatui (Rust) | recursive tree (leaf / horizontal join / vertical join) | bit-flag border sides, constraint-solver layout (later adopted by Rev 3) |
| Rich (Python) | `Fold` / `Crop` / `Ellipsis`, tree of renderables | automatic column flex, automatic box-style substitution |
| Spectre.Console (.NET) | measure-then-render, the `Overflow` enumeration | `IRenderable` user protocol, `SafeBorder` automatic fallback |
| blessed-contrib (Node) | nothing | grid system, single-line cells |

The reference clones live under `existing/` (local, not in git).

### 2.5 Deferred Ideas (from Rev 2)

`Wrap_Hard` overflow (needs in-word breaking in `aclida_reflow`), a per-box
tab width, margin background, automatic ASCII border fallback from the
terminal capabilities, per-side borders and border colours, fractional
alignment, a user renderable interface, multi-phase automatic column widths,
and per-corner border glyphs.

### 2.6 Open Questions

- Which proposal (Rev 3 solver, Rev 2 box tree, or a mix such as Rev 3
  geometry with Rev 2 tables) does TERMINAL-LAYOUT implement?
- Which requirements (CONOPS leaf, HLR, LLR) does the feature trace to? None
  exist today.
- Does the crate keep its own `anystrings ~0.1.0` constraint while
  `aclida_cli` uses `~0.3.0`?
