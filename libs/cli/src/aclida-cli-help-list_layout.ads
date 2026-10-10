-------------------------------------------------------------------------------
--  Aclida.CLI.Help.List_Layout - Private Definition-List Layout Primitives
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.List_Layout
--
--  Purpose:
--    Definition-list layout primitives over the private Definition_List,
--    reachable only by the help subsystem and the test seams (ADR-0036,
--    design-gate answer A2, llr_12_help.28).
--
--  Responsibilities:
--    * Measure the natural left-column width for a definition list
--    * Render a two-pass definition list (measure, then render)
--
--  Design Notes:
--    This is a PRIVATE child of Aclida.CLI.Help: its visible part names the
--    parent's private Definition_List (RM 10.1.1(12), RM 7.3.1(3)), so an
--    application cannot `with` this unit, and the 47-121 KB list type stays
--    off the public surface.  Help.Renderer's body and the test-project seam
--    `with` it; the tests that used to build a Definition_List by hand go
--    through the seam's layout fixture.
--
--    Both functions are pure and operate within bounded loops.  They accept
--    and return String_Type (anystrings) per ADR-0006.
--
--  External Effects: None (pure functions)
--  Thread Safety: Not applicable (pure functions)
--  SPARK Status: SPARK_Mode => On (spec and body), Silver target per the
--    ADR-0003 ladder; proof debt under KI-039.
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--    @relation(FUNC-HELP-005)
--    @relation(FUNC-HELP-006)
--    @relation(FUNC-HELP-007)
--    @relation(FUNC-HELP-008)
--
--  ADR References:
--    ADR-0003: SPARK Gold target for core
--    ADR-0006: Generic string abstraction (String_Type mandate)
--    ADR-0036: Help extension contract as a pull facade over the owning handle

private package Aclida.CLI.Help.List_Layout
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Measure Definition Width  @relation(FUNC-HELP-001)
   --
   --  Compute the natural maximum left-column width for the given definition
   --  list, capped at Percent_Of (Width, 40) to avoid pathological cases.
   --
   --  @param Entries  The definition list to measure
   --  @param Width    Target rendering width (total)
   --  @return         Natural left-column width (<= Width)
   ---------------------------------------------------------------------------

   function Measure_Definition_Width (Entries : Definition_List; Width : Positive) return Natural
   with Post => Measure_Definition_Width'Result <= Width;
   --  @relation(FUNC-HELP-001)

   ---------------------------------------------------------------------------
   --  Render Definition List  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --                          @relation(FUNC-HELP-007) @relation(FUNC-HELP-008)
   --
   --  Two-pass renderer:
   --    Pass 1: measure column width via Measure_Definition_Width.
   --    Pass 2: for each entry, render Left_Column padded to Left_Width
   --            (or wrapped to next line indented by Left_Width if it
   --            overflows), then Right_Column word-wrapped to the
   --            remaining width, then annotations on following lines.
   --
   --  Hidden entries (Is_Hidden = True) are omitted from output.
   --
   --  @param Entries     The definition list to render
   --  @param Left_Width  Measured left-column width (from Measure_Definition_Width)
   --  @param Total_Width Target total rendering width
   --  @param Indent      Leading indent spaces (default 2)
   --  @return            Rendered text as String_Type (includes trailing LF)
   ---------------------------------------------------------------------------

   function Render_Definition_List
     (Entries : Definition_List; Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
      return String_Type;
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008)

end Aclida.CLI.Help.List_Layout;
