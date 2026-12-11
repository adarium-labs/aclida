--------------------------------------------------------------------------------
--  Aclida.Reflow - Text Reflow Companion Crate for Aclida
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package: Aclida.Reflow
--
--  Purpose:
--     Single public package of the aclida_reflow crate.  Transforms a UTF-8
--     UTF_8_String containing optional ANSI escape sequences into a wrapped,
--     indented, filled, or truncated UTF_8_String suitable for terminal emission.
--     Width is measured in display columns via umwi; ANSI sequences are
--     tokenised and preserved across line breaks but never participate in
--     visible-width accounting.
--
--  Responsibilities:
--     * Long_Word_Mode enum and Wrap_Options record with eight configuration
--       fields and Default_Wrap_Options constant (FUNC-REFLOW-005..009).
--     * Wrap: single-paragraph greedy word-wrap with indent, ANSI preservation,
--       and long-word policy (FUNC-REFLOW-010..017).
--     * Fill: multi-paragraph wrap preserving blank-line run counts
--       (FUNC-REFLOW-020..024).
--     * Indent: prepend a prefix string to every non-empty line
--       (FUNC-REFLOW-025).
--     * Dedent: strip the longest common leading whitespace from all lines
--       (FUNC-REFLOW-026..029).
--     * Truncate: cluster-walk to a target column with styled-ellipsis support
--       (FUNC-REFLOW-030..034).
--     * ANSI preservation across wrap points (FUNC-REFLOW-040..046).
--     * Umwi-driven visible-width policy (FUNC-REFLOW-050..054).
--     * Tab expansion at tokenisation time (FUNC-REFLOW-060..062).
--
--  Design Notes:
--     All five public functions return UTF_8_String directly (no Result wrapper)
--     because every code path produces a well-defined output for all inputs:
--     degenerate cases return empty UTF_8_String, malformed UTF-8 is forwarded
--     verbatim, and malformed ANSI sequences are dropped.  The only exception
--     that may cross the package boundary is Constraint_Error raised by Ada's
--     own subtype check when Width = 0 is passed (Positive forbids 0).
--
--     Width is measured by umwi on the original UTF-8 octets (never on a Latin-1
--     re-encoding): the sum of the Umwi.Clusters (Umwi.UTF8_String (Text), Config) widths.
--     where Config.Context is (if Ambiguous_Wide then Umwi.Wide else Umwi.Narrow).
--     No hand-rolled column tallies; no String'Length.
--
--     Internal helpers (tokeniser, greedy wrapper, ANSI classifier) live in the
--     package body as nested packages.  They are NOT separate .ads/.adb files.
--
--     Break_On_Hyphens is accepted in the API for forward compatibility but is
--     a no-op in v1 (see tech-spec §8 OQ-4).  Long_Word_Mode => Break_Anywhere
--     falls back to Overflow in v1 because umwi exposes no public cluster
--     iterator (see tech-spec §8 OQ-1).
--
--     aclida_style is a compile-time dependency (prevents version skew with
--     aclida_layout) but no Aclida.Style subprogram is called at runtime in v1
--     (see tech-spec §6 OQ-6 and alire.toml comment).
--
--  External Effects: None (all operations are pure functions of their arguments)
--  Thread Safety: All operations are stateless; thread-safe by construction
--  SPARK Status: Spec On; body Off (Phase 3).  Spec declarations are compatible
--                with SPARK; body promotion deferred per tech-spec §5.

with Aclida.UTF_8;
private with Aclida.UTF_8_Storage;

package Aclida.Reflow is

   ---------------------------------------------------------------------------
   --  Long_Word_Mode Enumeration (FUNC-REFLOW-005)
   ---------------------------------------------------------------------------

   --  Controls how Wrap handles a single word whose visible width exceeds the
   --  available line budget (Options.Width minus the indent for that line).
   --
   --  Overflow:
   --     The word is placed alone on its own line; the line's visible width
   --     will exceed Options.Width (documented overflow, never an error).
   --
   --  Break_Anywhere:
   --     Splits a single word that exceeds the available line budget at
   --     grapheme cluster boundaries (via Umwi.Clusters), so every emitted
   --     line stays within Options.Width.  Falls back to Overflow only for
   --     a single cluster wider than Options.Width (which cannot be split
   --     without breaking a user-perceived character).
   --
   --  @relation(FUNC-REFLOW-005)
   type Long_Word_Mode is (Overflow, Break_Anywhere);

   ---------------------------------------------------------------------------
   --  Wrap_Options Record (FUNC-REFLOW-005..009, FUNC-REFLOW-041, FUNC-REFLOW-051)
   ---------------------------------------------------------------------------

   --  Configuration record for Wrap and Fill.  All fields have default values
   --  so that callers may override only the fields they care about:
   --
   --     Wrap (Text, (Width => 60, others => <>))
   --
   --  Field order is fixed by FUNC-REFLOW-006 and Phase 1 lock-in; do not
   --  reorder without a breaking-change ADR.
   --
   --  Initial_Indent and Subsequent_Indent are UTF_8_String (set via Make_Wrap_Options).
   --
   --  Width             Terminal column budget per line (>= 1 enforced by Positive).
   --  Initial_Indent    String prepended to the first output line of Wrap, and to
   --                    the first output line of the first paragraph of Fill.
   --  Subsequent_Indent String prepended to every output line except the first line
   --                    of Wrap; for Fill, to the first line of every paragraph
   --                    after the first and to all subsequent lines of every
   --                    paragraph.
   --  Tab_Width         Columns per tab stop (>= 1 enforced by Positive).  Tabs are
   --                    expanded to spaces at tokenisation time; no U+0009 appears
   --                    in the output (FUNC-REFLOW-060..062).
   --  Break_On_Hyphens  Reserved for future hyphen-split support.  v1: accepted but
   --                    no-op regardless of value (tech-spec §8 OQ-4).
   --  Preserve_Ansi     When True, ANSI CSI/Fe escape sequences are tokenised,
   --                    given width 0, and replayed at each line break to maintain
   --                    active-style continuity (FUNC-REFLOW-041..046).
   --  Ambiguous_Wide    When True, Unicode East-Asian-Width-Ambiguous code points
   --                    are measured as 2 columns (Wide); when False, as 1 column
   --                    (Narrow, matching wcwidth default).  Translates to
   --                    Umwi.Configuration.Context at every measurement site
   --                    (FUNC-REFLOW-051..052).
   --  Long_Word_Policy  Selects the long-word handling strategy; see Long_Word_Mode.
   --
   --  @relation(FUNC-REFLOW-005)
   --  @relation(FUNC-REFLOW-006)
   --  @relation(FUNC-REFLOW-007)
   --  @relation(FUNC-REFLOW-008)
   --  @relation(FUNC-REFLOW-009)
   --  @relation(FUNC-REFLOW-041)
   --  @relation(FUNC-REFLOW-051)
   --  Wrap_Options is private: its indents are UTF-8 text held in the private
   --  Stored_String, so every value is built by Make_Wrap_Options, whose
   --  Initial_Indent and Subsequent_Indent are UTF_8_String (ADR-0045).
   --  The components are read through the accessors below.
   type Wrap_Options is private;

   --  Baseline options (see Make_Wrap_Options for each default).
   Default_Wrap_Options : constant Wrap_Options;

   --  Builds a Wrap_Options value. Every parameter has the default of the
   --  matching component: Width 80, indents empty, Tab_Width 8,
   --  Break_On_Hyphens True, Preserve_Ansi True, Ambiguous_Wide False,
   --  Long_Word_Policy Overflow.  Width is Positive (>= 1 by type).
   --  Initial_Indent and Subsequent_Indent are UTF-8 (UTF_8_String predicate).
   --  @relation(FUNC-REFLOW-005)
   --  @relation(FUNC-REFLOW-006)
   --  @relation(FUNC-REFLOW-007)
   --  @relation(FUNC-REFLOW-008)
   --  @relation(FUNC-REFLOW-009)
   --  @relation(FUNC-REFLOW-041)
   --  @relation(FUNC-REFLOW-051)
   function Make_Wrap_Options
     (Width             : Positive := 80;
      Initial_Indent    : Aclida.UTF_8.UTF_8_String := "";
      Subsequent_Indent : Aclida.UTF_8.UTF_8_String := "";
      Tab_Width         : Positive := 8;
      Break_On_Hyphens  : Boolean := True;
      Preserve_Ansi     : Boolean := True;
      Ambiguous_Wide    : Boolean := False;
      Long_Word_Policy  : Long_Word_Mode := Overflow) return Wrap_Options;

   --  Read accessors: one per component, named after it.
   function Width (Options : Wrap_Options) return Positive;
   function Initial_Indent (Options : Wrap_Options) return Aclida.UTF_8.UTF_8_String;
   function Subsequent_Indent (Options : Wrap_Options) return Aclida.UTF_8.UTF_8_String;
   function Tab_Width (Options : Wrap_Options) return Positive;
   function Break_On_Hyphens (Options : Wrap_Options) return Boolean;
   function Preserve_Ansi (Options : Wrap_Options) return Boolean;
   function Ambiguous_Wide (Options : Wrap_Options) return Boolean;
   function Long_Word_Policy (Options : Wrap_Options) return Long_Word_Mode;

   ---------------------------------------------------------------------------
   --  Wrap — Single-Paragraph Word Wrap (FUNC-REFLOW-010..017)
   ---------------------------------------------------------------------------

   --  Wraps Text into multiple lines whose visible width is <= Options.Width,
   --  treating the entire input as a single paragraph (embedded newlines are
   --  collapsed to a single space before tokenisation).
   --
   --  Algorithm:
   --  1. Collapse all U+000A and U+000D U+000A runs in Text to a single U+0020
   --     (FUNC-REFLOW-010).
   --  2. Tokenise into Word / Whitespace_Run / Ansi_Escape tokens; expand tabs
   --     per Options.Tab_Width (FUNC-REFLOW-060..062).
   --  3. Greedy fit: accumulate tokens per line; emit Options.Initial_Indent
   --     before the first line and Options.Subsequent_Indent before every later
   --     line (FUNC-REFLOW-011, 012).
   --  4. When Options.Preserve_Ansi is True and the active-style stack is
   --     non-empty at a line break: emit ESC[0m at end-of-line and replay the
   --     active styles after the indent on the next line (FUNC-REFLOW-042..043).
   --  5. Long words: dispatch on Options.Long_Word_Policy (FUNC-REFLOW-015).
   --  6. Lines are separated by U+000A; no trailing newline (FUNC-REFLOW-013).
   --  7. Empty Text => empty output (FUNC-REFLOW-017).
   --
   --  Referentially transparent with respect to (Text, Options).
   --
   --  @param Text     Input UTF_8_String to wrap.
   --  @param Options  Wrap configuration; defaults to Default_Wrap_Options.
   --  @return Wrapped UTF_8_String with lines separated by U+000A.
   --  @relation(FUNC-REFLOW-010)
   --  @relation(FUNC-REFLOW-011)
   --  @relation(FUNC-REFLOW-012)
   --  @relation(FUNC-REFLOW-013)
   --  @relation(FUNC-REFLOW-014)
   --  @relation(FUNC-REFLOW-015)
   --  @relation(FUNC-REFLOW-016)
   --  @relation(FUNC-REFLOW-017)
   --  Wrap_Fits holds exactly when Wrap_Bytes (Text, Options) <= Natural'Last.
   --  Wrap_Bytes is the length that Wrap returns for the same arguments,
   --  measured by the same traversal without allocating the result (B5).
   --  @relation(FUNC-REFLOW-010)
   function Wrap_Fits (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Boolean;

   function Wrap_Bytes (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Natural
   with Pre => Wrap_Fits (Text, Options);

   function Wrap
     (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options := Make_Wrap_Options) return Aclida.UTF_8.UTF_8_String
   with
     Pre  => Width (Options) >= 1 and then Wrap_Fits (Text, Options),
     Post => Wrap'Result'Length = Wrap_Bytes (Text, Options);

   ---------------------------------------------------------------------------
   --  Fill — Multi-Paragraph Wrap (FUNC-REFLOW-020..024)
   ---------------------------------------------------------------------------

   --  Extends Wrap to multi-paragraph input.  Paragraphs are separated by runs
   --  of blank lines (lines containing only whitespace or zero characters).
   --  The exact blank-line run count is preserved between paragraphs in the
   --  output (FUNC-REFLOW-021).
   --
   --  Algorithm:
   --  1. Split Text into paragraph regions and blank-line-run regions by
   --     scanning for blank lines (FUNC-REFLOW-021).
   --  2. Apply Wrap to each non-blank paragraph with Options, except that
   --     Options.Initial_Indent applies only to the first line of the FIRST
   --     paragraph; all subsequent paragraphs use Options.Subsequent_Indent
   --     for their first line (FUNC-REFLOW-022).
   --  3. Preserve blank-line runs verbatim between wrapped paragraphs
   --     (FUNC-REFLOW-021).
   --  4. Empty Text => empty output (FUNC-REFLOW-024); no trailing newline.
   --
   --  Embedded newlines within a paragraph are normalised per Wrap step 1
   --  (FUNC-REFLOW-023).
   --
   --  @param Text     Input UTF_8_String with paragraphs separated by
   --                  blank lines.
   --  @param Options  Wrap configuration; defaults to Default_Wrap_Options.
   --  @return Wrapped UTF_8_String with paragraphs joined by U+000A runs.
   --  @relation(FUNC-REFLOW-020)
   --  @relation(FUNC-REFLOW-021)
   --  @relation(FUNC-REFLOW-022)
   --  @relation(FUNC-REFLOW-023)
   --  @relation(FUNC-REFLOW-024)
   --  Fill_Fits holds exactly when Fill_Bytes (Text, Options) <= Natural'Last.
   --  Fill_Bytes is the length that Fill returns for the same arguments,
   --  measured by the same traversal without allocating the result (B5).
   --  @relation(FUNC-REFLOW-020)
   function Fill_Fits (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Boolean;

   function Fill_Bytes (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options) return Natural
   with Pre => Fill_Fits (Text, Options);

   function Fill
     (Text : Aclida.UTF_8.UTF_8_String; Options : Wrap_Options := Make_Wrap_Options) return Aclida.UTF_8.UTF_8_String
   with
     Pre  => Width (Options) >= 1 and then Fill_Fits (Text, Options),
     Post => Fill'Result'Length = Fill_Bytes (Text, Options);

   ---------------------------------------------------------------------------
   --  Indent — Prepend Prefix to Every Non-Empty Line (FUNC-REFLOW-025)
   ---------------------------------------------------------------------------

   --  Splits Text on U+000A, prepends Prefix to every non-empty line (a line
   --  whose stripped content is non-empty), and rejoins with U+000A.  Empty
   --  lines pass through unchanged (matching Python textwrap.indent with the
   --  default predicate).
   --
   --  No width logic; no Wrap_Options parameter.
   --  ANSI sequences in line content are pass-through bytes.
   --
   --  Compositional: Indent (Indent (T, P), P) = Indent (T, P & P).
   --
   --  @param Text    Input UTF_8_String to indent.
   --  @param Prefix  UTF_8_String to prepend to each non-empty line.
   --  @return Indented UTF_8_String.
   --  @relation(FUNC-REFLOW-025)
   --  Nonblank_Count: number of line feed delimited lines of Text that contain
   --  a character other than space, horizontal tab or carriage return (B5).
   function Nonblank_Count (Text : Aclida.UTF_8.UTF_8_String) return Natural;

   --  Length of the result: Text'Length + Nonblank_Count (Text) * Prefix'Length.
   --  The precondition keeps that sum within Natural'Last (B5, llr_34.5).
   function Indent
     (Text : Aclida.UTF_8.UTF_8_String; Prefix : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String
   with
     Pre  =>
       Prefix'Length = 0 or else Nonblank_Count (Text) <= (Natural'Last - Text'Length) / Prefix'Length,
     Post => Indent'Result'Length = Text'Length + Nonblank_Count (Text) * Prefix'Length;

   ---------------------------------------------------------------------------
   --  Dedent — Strip Common Leading Whitespace (FUNC-REFLOW-026..029)
   ---------------------------------------------------------------------------

   --  Computes the longest common leading whitespace run (sequence of U+0020 /
   --  U+0009 bytes) across all non-empty lines; strips that exact prefix from
   --  every line.  Empty lines are ignored when computing the common prefix and
   --  pass through unchanged (FUNC-REFLOW-027).  If the common prefix is empty
   --  (no shared whitespace), Text is returned unchanged (FUNC-REFLOW-028).
   --
   --  ANSI sequences in line content are pass-through bytes (FUNC-REFLOW-029).
   --  Idempotent: Dedent (Dedent (T)) = Dedent (T).
   --
   --  @param Text  Input UTF_8_String to dedent.
   --  @return Dedented UTF_8_String.
   --  @relation(FUNC-REFLOW-027)
   --  @relation(FUNC-REFLOW-028)
   --  @relation(FUNC-REFLOW-029)
   function Dedent (Text : Aclida.UTF_8.UTF_8_String) return Aclida.UTF_8.UTF_8_String;

   ---------------------------------------------------------------------------
   --  Default_Ellipsis Constant (FUNC-REFLOW-033)
   ---------------------------------------------------------------------------

   --  U+2026 HORIZONTAL ELLIPSIS encoded as UTF-8 (three bytes: 0xE2 0x80 0xA6).
   --  Used as the default Ellipsis parameter of Truncate.
   --  Declared as a constant so that a UTF_8_String default expression can
   --  reference it without embedding a non-ASCII literal directly.
   --  No fallback: the octets are always well-formed UTF-8.
   --  @relation(FUNC-REFLOW-033)
   Default_Ellipsis : constant Aclida.UTF_8.UTF_8_String :=
     Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);

   ---------------------------------------------------------------------------
   --  Truncate — Cluster-Walk Truncation with Styled Ellipsis
   --  (FUNC-REFLOW-030..034)
   ---------------------------------------------------------------------------

   --  If the visible width of Text is <= Width, returns Text unchanged
   --  (FUNC-REFLOW-030).  Otherwise truncates Text to Width columns, appending
   --  Ellipsis to the result.
   --
   --  Algorithm:
   --  1. Measure W := Visible_Width (Text) using Umwi.Default (Narrow context).
   --     If W <= Width, return Text (FUNC-REFLOW-030).
   --  2. Measure E := Visible_Width (Ellipsis).  If E >= Width, return the
   --     longest visible-width prefix of Ellipsis that fits in Width columns
   --     (FUNC-REFLOW-032).
   --  3. Walk clusters of Text from the start, accumulating a byte-prefix whose
   --     visible width is <= Width - E.  Stop at the last cluster boundary that
   --     fits.  Implementation uses incremental Umwi.Count calls (O(N^2); see
   --     tech-spec §8 OQ-1 and §12).
   --  4. ANSI preservation: if the active-style stack is non-empty at the cut
   --     point, emit <kept prefix> & Ellipsis & ESC[0m, so the ellipsis inherits
   --     the active style (FUNC-REFLOW-031).
   --  5. Empty Text => empty output regardless of Width (FUNC-REFLOW-034).
   --
   --  Note: Truncate does NOT consult Wrap_Options.Ambiguous_Wide; it always
   --  uses Umwi.Default (Narrow) for measurement.  See tech-spec §4.4 and §8
   --  OQ-3.  Callers needing wide-ambiguous truncation should pre-measure via
   --  Aclida.Style.Visible_Width with a custom Umwi.Configuration.
   --
   --  @param Text      Input UTF_8_String to truncate.
   --  @param Width     Maximum visible-column budget (>= 1 enforced by Positive).
   --  @param Ellipsis  Marker appended when truncation occurs; default is the
   --                   single code point U+2026 HORIZONTAL ELLIPSIS (one display
   --                   column) (FUNC-REFLOW-033).
   --  @return Truncated UTF_8_String, or Text unchanged if it already fits.
   --  @relation(FUNC-REFLOW-030)
   --  @relation(FUNC-REFLOW-031)
   --  @relation(FUNC-REFLOW-032)
   --  @relation(FUNC-REFLOW-033)
   --  @relation(FUNC-REFLOW-034)
   function Truncate
     (Text : Aclida.UTF_8.UTF_8_String; Width : Positive; Ellipsis : Aclida.UTF_8.UTF_8_String := Default_Ellipsis)
      return Aclida.UTF_8.UTF_8_String
   with Pre => Width >= 1;

private

   --  Full view of Wrap_Options: the indents are octets held in Stored_String.
   type Wrap_Options is record
      Width             : Positive := 80;
      Initial_Indent    : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored ("");
      Subsequent_Indent : Aclida.UTF_8_Storage.Stored_String := Aclida.UTF_8_Storage.To_Stored ("");
      Tab_Width         : Positive := 8;
      Break_On_Hyphens  : Boolean := True;
      Preserve_Ansi     : Boolean := True;
      Ambiguous_Wide    : Boolean := False;
      Long_Word_Policy  : Long_Word_Mode := Overflow;
   end record;

   Default_Wrap_Options : constant Wrap_Options := (others => <>);

end Aclida.Reflow;
