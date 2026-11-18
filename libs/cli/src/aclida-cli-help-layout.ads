-------------------------------------------------------------------------------
--  Aclida.CLI.Help.Layout - SPARK Layout Primitives for Help Rendering
--
--  Copyright (c) 2025 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Help.Layout
--
--  Purpose:
--    Public String_Type wrapping and padding primitives used by
--    Help.Renderer and available to custom section renderers.
--
--  Responsibilities:
--    * Compute a percentage of a width (Percent_Of)
--    * Word-wrap a String_Type with configurable indent (Word_Wrap)
--    * Word-wrap a cell starting at a given column (Hanging_Wrap)
--    * Wrap free text line by line (Wrap_Lines)
--    * Right-pad a String_Type to a fixed width (Pad_Right)
--
--  Design Notes:
--    All five functions are pure and operate within bounded loops.  They
--    accept and return String_Type (anystrings) per ADR-0006.  They are
--    SPARK-visible contracts: Pad_Right states its exact length in code
--    points.
--
--    The definition-list primitives (Measure_Definition_Width,
--    Render_Definition_List) moved to the private child package
--    Aclida.CLI.Help.List_Layout by the help extension contract v2
--    (ADR-0036, design-gate answer A2, llr_12_help.28): they take a 47-121 KB
--    Definition_List, which must not stay on the public surface.  This
--    package keeps only the String_Type primitives an application may use.
--
--  External Effects: None (pure functions)
--  Thread Safety: Not applicable (pure functions)
--  SPARK Status: spec SPARK_Mode => On, body SPARK_Mode => Off.  Pad_Right
--    states its length contract in code points; it is checked at run time
--    (no proof is claimed).  The wrapping functions are not proof targets.
--
--  Requirements Coverage:
--    @relation(FUNC-HELP-001)
--
--  ADR References:
--    ADR-0003: SPARK Gold target for core
--    ADR-0006: Generic string abstraction (String_Type mandate)
--    ADR-0036: Help extension contract as a pull facade over the owning handle

package Aclida.CLI.Help.Layout
  with SPARK_Mode
is

   ---------------------------------------------------------------------------
   --  Percent Of  @relation(FUNC-HELP-001)
   --
   --  Compute Percent percent of Width without overflowing for any legal
   --  Positive Width.  The naive Width * Percent / 100 overflows for Width
   --  near Positive'Last; dividing first and adding the remainder's share
   --  keeps every intermediate inside Natural.
   --
   --  @param Width    The base value (any Positive)
   --  @param Percent  The percentage, 0 .. 100
   --  @return         floor (Width * Percent / 100)
   ---------------------------------------------------------------------------

   function Percent_Of (Width : Positive; Percent : Natural) return Natural
   with Pre => Percent <= 100;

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
   --  @relation(FUNC-HELP-001) @relation(FUNC-HELP-016)

   ---------------------------------------------------------------------------
   --  Hanging Wrap  @relation(FUNC-HELP-016)
   --
   --  Word-wrap Text for a cell that starts at column Indent of a Width-wide
   --  line: the first line (written after Indent columns already emitted by
   --  the caller) and every continuation line fit in Width - Indent display
   --  columns, and every continuation line starts with Indent spaces.  Blank
   --  lines stay empty (no trailing spaces).  No trailing LF.
   --
   --  @param Text    The text to wrap
   --  @param Width   Total line width
   --  @param Indent  Column where the cell starts (the continuation indent)
   --  @return        Wrapped text as String_Type
   ---------------------------------------------------------------------------

   function Hanging_Wrap (Text : String_Type; Width : Positive; Indent : Natural) return String_Type;
   --  @relation(FUNC-HELP-016)

   ---------------------------------------------------------------------------
   --  Wrap Lines  @relation(FUNC-HELP-016)
   --
   --  Wrap free text (header, description, epilogue) line by line: a source
   --  line that fits in Width display columns is kept verbatim; a longer
   --  line is wrapped at word boundaries, its continuation lines indented by
   --  the line's own leading spaces.  Blank lines are kept.  No trailing LF
   --  is added.
   --
   --  @param Text   The text to wrap
   --  @param Width  Maximum line width in display columns
   --  @return       Wrapped text as String_Type
   ---------------------------------------------------------------------------

   function Wrap_Lines (Text : String_Type; Width : Positive) return String_Type;
   --  @relation(FUNC-HELP-016)

   ---------------------------------------------------------------------------
   --  Pad Right  @relation(FUNC-HELP-001)
   --
   --  Right-pad Text with spaces to exactly Width Unicode code points.  The
   --  unit is the code point on every back end (KI-046 H, 2026-11-18), not
   --  the storage unit: "é" is one code point, two bytes on standard.  It is
   --  not a terminal-column count; Style.Visible_Width measures columns.
   --
   --  Precondition:  Code_Point_Length (Text) <= Width
   --  Postcondition: Code_Point_Length (Pad_Right'Result) = Width
   --
   --  The body is SPARK_Mode => Off, so the postcondition is checked at run
   --  time and not discharged by GNATprove: anystrings states no lemma
   --  relating Code_Point_Length to concatenation or Head.
   --
   --  @param Text   The text to pad (must be <= Width code points long)
   --  @param Width  Target output width in code points
   --  @return       Text padded to exactly Width code points
   ---------------------------------------------------------------------------

   function Pad_Right (Text : String_Type; Width : Positive) return String_Type
   with Pre => Code_Point_Length (Text) <= Width, Post => Code_Point_Length (Pad_Right'Result) = Width;
   --  @relation(FUNC-HELP-001)

end Aclida.CLI.Help.Layout;
