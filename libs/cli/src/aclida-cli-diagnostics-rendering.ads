-------------------------------------------------------------------------------
--  Aclida.CLI.Diagnostics.Rendering - Terminal Rendering of Diagnostics
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Package: Aclida.CLI.Diagnostics.Rendering
--
--  Purpose: Turn a diagnostic value into a styled terminal block in the
--  rustc / miette layout (ADR-0030, FUNC-DIAG-002):
--
--    error: option '--section' cannot be used more than once
--      |
--      | aclida-doc --output-dir out --section 3 --section 5
--      |                             ---------   ^^^^^^^^^ second occurrence
--      |                             |
--      |                             first occurrence
--      = help: remove one of them
--
--  Responsibilities:
--    * Re-quote the argv tokens in minimal POSIX quoting (FUNC-DIAG-003).
--    * Fit the command line to the width (FUNC-DIAG-004): elide the gaps
--      between the spans with U+2026, then show a window centred on the
--      primary span; a secondary span outside the window becomes a note.
--    * Draw `^` (primary) and `-` (secondary) markers, always; the
--      rightmost label inline, the others hanging below (rustc).
--    * Style the pieces (the sink decides whether color is emitted).
--
--  Design Notes:
--    * Pure: the result is a Terminal_Buffer; Aclida.Terminal.Emit applies
--      the color decision of the sink (NO_COLOR, non-TTY, Capture/Never).
--    * Columns are code points (Aclida.Terminal v1 width).
--    * The severity words (error, warning, help, note) are translated here
--      (msgctxt "severity"); the value keeps the untranslated severity.
--    * Text in, text out: the argv tokens, the labels and the highlighted
--      texts are UTF-8 and are decoded to code points (one Wide_Wide_Character
--      per scalar value, Aclida.UTF_8.Case_Mapping.Decode_Run); the rendered
--      block is a Terminal_Buffer.
--    * Geometry (A86, A89), mixed and kept byte for byte:
--        - the column where a kept token starts, the gaps, and the columns of
--          a span inside a token (its First .. Last) are terminal cells
--          (Umwi.Count per code point: a combining mark takes none, a wide
--          character two, an escape its printed width);
--        - the whole-token span (First = Last = 0) and the length of the
--          quoted token (QL) are code points, as are the label lengths;
--        - a redacted token is shown as the fixed marker in both its raw
--          and its quoted form, so the carets follow the marker.
--
--  External Effects: None beyond the translation seam consultation.
--  Thread Safety:   Inherits the process-wide seam posture of I18n.
--  SPARK Status:    SPARK_Mode Off.
--
--  Requirements Coverage:
--    - FUNC-DIAG-002: layout and styles  @relation(FUNC-DIAG-002)
--    - FUNC-DIAG-003: re-quoting         @relation(FUNC-DIAG-003)
--    - FUNC-DIAG-004: long lines         @relation(FUNC-DIAG-004)
--
--  Architecture:
--    - ADR-0030 (primary), ADR-0019 (Aclida.Terminal)

with Aclida.Terminal;
with Aclida.UTF_8;
with Termicap.Dimensions;

package Aclida.CLI.Diagnostics.Rendering
  with SPARK_Mode => Off
is

   --  Columns taken by the "  | " prefix of a command-line row.
   GUTTER_WIDTH : constant := 4;

   --  The smallest width used for the command line (narrow terminals).
   MIN_LINE_WIDTH : constant := 20;

   --  Minimal POSIX quoting of one argv token (FUNC-DIAG-003): the token
   --  as is when it holds only letters, digits, -_./:=,+@%^ or non-ASCII
   --  printable characters; '' when empty; otherwise between single
   --  quotes with ' written '\'' and a control character written \xNN.
   --  @relation(FUNC-DIAG-003)
   function Quote_Token (Token : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   --  One diagnostic block, ending with a line feed.
   --  @relation(FUNC-DIAG-002) @relation(FUNC-DIAG-004)
   function Render
     (D : Diagnostic; Width : Positive := Termicap.Dimensions.DEFAULT_COLUMNS) return Aclida.Terminal.Terminal_Buffer;

   --  Every diagnostic of List in order, blocks separated by one empty line.
   --  @relation(FUNC-DIAG-002) @relation(FUNC-DIAG-006)
   function Render_All
     (List : Diagnostic_List; Width : Positive := Termicap.Dimensions.DEFAULT_COLUMNS)
      return Aclida.Terminal.Terminal_Buffer;

   --  Render D on the standard error of the process, outside a run, at the
   --  resolved terminal width (ADR-0016); the sink applies the color
   --  decision (NO_COLOR, non-TTY).  For the own checks of an application
   --  that run before or after Root_Command.Run.  @relation(FUNC-DIAG-002)
   procedure Emit_On_Stderr (D : Diagnostic);

end Aclida.CLI.Diagnostics.Rendering;
