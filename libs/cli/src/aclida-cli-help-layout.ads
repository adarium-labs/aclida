-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Layout - SPARK Layout Primitives for Help Rendering
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Layout
--
--  Purpose:
--    Pure, allocation-free layout primitives used by Help.Renderer to
--    format definition lists (option tables, argument tables, subcommand
--    tables) and wrap free-text sections.
--
--  Responsibilities:
--    * Measure the natural left-column width for a definition list
--    * Render a two-pass definition list (measure, then render)
--    * Word-wrap a String_Type with configurable indent
--    * Right-pad a String_Type to a fixed width
--
--  Design Notes:
--    All four functions are pure and operate within bounded loops.  They
--    accept and return String_Type (anystrings) per ADR-0006.  They are
--    the primary SPARK verification candidates for this phase: postconditions
--    are stated for Pad_Right (exact length) and Measure_Definition_Width
--    (<= Width).
--
--    These primitives replace the hardcoded column widths (24 for options,
--    18 for commands) from the old Generate_Help_Internal monolith.
--
--  External Effects: None (pure functions)
--  Thread Safety: Not applicable (pure functions)
--  SPARK Status: SPARK_Mode => On; Gold target for Pad_Right and
--    Measure_Definition_Width; Silver / Bronze target for Word_Wrap and
--    Render_Definition_List depending on anystrings SPARK ergonomics.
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

package Aclida.CLI.Help.Layout
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Measure Definition Width  @relation(FUNC-HELP-001)
   --
   --  Compute the natural maximum left-column width for the given definition
   --  list, capped at Width * 40 / 100 to avoid pathological cases.
   --
   --  @param Entries  The definition list to measure
   --  @param Width    Target rendering width (total)
   --  @return         Natural left-column width (<= Width)
   ---------------------------------------------------------------------------

   function Measure_Definition_Width (Entries : Aclida.CLI.Help.Definition_List; Width : Positive) return Natural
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
     (Entries : Aclida.CLI.Help.Definition_List; Left_Width : Natural; Total_Width : Positive; Indent : Natural := 2)
      return String_Type;
   --  @relation(FUNC-HELP-005) @relation(FUNC-HELP-006)
   --  @relation(FUNC-HELP-007) @relation(FUNC-HELP-008)

   ---------------------------------------------------------------------------
   --  Word Wrap  @relation(FUNC-HELP-001)
   --
   --  Word-wrap Text to fit within Width columns, preserving explicit LF
   --  characters.  Lines that exceed Width are broken at word boundaries.
   --  Each continuation line is indented by Indent spaces.
   --
   --  @param Text    The text to wrap (String_Type per ADR-0006)
   --  @param Width   Maximum line length
   --  @param Indent  Continuation-line indent (default 0)
   --  @return        Wrapped text as String_Type
   ---------------------------------------------------------------------------

   function Word_Wrap (Text : String_Type; Width : Positive; Indent : Natural := 0) return String_Type;
   --  @relation(FUNC-HELP-001)

   ---------------------------------------------------------------------------
   --  Pad Right  @relation(FUNC-HELP-001)
   --
   --  Right-pad Text with spaces to exactly Width characters.
   --
   --  Precondition:  Length (Text) <= Width
   --  Postcondition: Length (Pad_Right'Result) = Width
   --
   --  @param Text   The text to pad (must be <= Width long)
   --  @param Width  Target output width
   --  @return       Text padded to exactly Width characters
   ---------------------------------------------------------------------------

   function Pad_Right (Text : String_Type; Width : Positive) return String_Type
   with Pre => Length (Text) <= Width, Post => Length (Pad_Right'Result) = Width;
   --  @relation(FUNC-HELP-001)

end Aclida.CLI.Help.Layout;
