-------------------------------------------------------------------------------
--  Aclida_Docgen_Markdown_Escape_Tests - Unit Tests for Markdown_Escape
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida_Docgen.Markdown_Escape;

package body Aclida_Docgen_Markdown_Escape_Tests is

   use AUnit.Test_Cases.Registration;
   use Aclida_Docgen.Markdown_Escape;
   NL : constant Character := ASCII.LF;

   --  Local substring helper (named distinctly so no anystrings-style
   --  Contains helper can shadow or clash).
   function Text_Contains (Text : String; Fragment : String) return Boolean
   is (Text'Length >= Fragment'Length
       and then (for some I in Text'First .. Text'Last - Fragment'Length + 1 =>
                   Text (I .. I + Fragment'Length - 1) = Fragment));

   --  True when no byte of Text is an LF.
   function Has_No_LF (Text : String) return Boolean
   is (for all Char_C of Text => Char_C /= ASCII.LF);

   ---------------------------------------------------------------------------
   --  Test case group: Code_Span (token fields)
   ---------------------------------------------------------------------------

   type Code_Span_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Code_Span_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Code_Span_Test_Case);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Code_Span_Default_Fence (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Code_Span_Backtick_Runs (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Code_Span_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Code_Span: inline-code wrapping and backtick runs");
   end Name;

   overriding
   procedure Register_Tests (T : in out Code_Span_Test_Case) is
   begin
      Register_Routine
        (T, Test_Code_Span_Default_Fence'Access, "A backtick-free token wraps in a single-backtick span");
      Register_Routine
        (T, Test_Code_Span_Backtick_Runs'Access, "A token with backtick runs uses a fence one longer than the run");
   end Register_Tests;

   procedure Test_Code_Span_Default_Fence (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Code_Span ("abc") = "`abc`", "the default fence is one backtick");
      Assert (Code_Span ("--config, -c") = "`--config, -c`", "option spellings are emitted inside one code span");
      Assert
        (Code_Span ("myapp install") = "`myapp install`", "qualified command names are emitted inside one code span");
      Assert (Code_Span ("") = "``", "an empty token still yields a valid two-backtick span");
   end Test_Code_Span_Default_Fence;

   procedure Test_Code_Span_Backtick_Runs (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      Single : constant String := Code_Span ("a`b");
      Double : constant String := Code_Span ("a``b");
   begin
      Assert
        (Single'Length >= 4
         and then Single (Single'First) = '`'
         and then Single (Single'First + 1) = '`'
         and then Single (Single'Last) = '`'
         and then Single (Single'Last - 1) = '`',
         "one internal backtick forces a two-backtick fence");
      Assert
        (Text_Contains (Single, "a`b"), "the token content (with its backtick) is preserved inside the longer fence");
      Assert
        (Double'Length >= 6
         and then Double (Double'First) = '`'
         and then Double (Double'First + 1) = '`'
         and then Double (Double'First + 2) = '`'
         and then Double (Double'Last) = '`'
         and then Double (Double'Last - 1) = '`'
         and then Double (Double'Last - 2) = '`',
         "a two-backtick run forces a three-backtick fence");
      Assert (Text_Contains (Double, "a``b"), "the two-backtick run is preserved inside the longer fence");
   end Test_Code_Span_Backtick_Runs;

   ---------------------------------------------------------------------------
   --  Test case group: Escape_Text inline metacharacters
   ---------------------------------------------------------------------------

   type Inline_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Inline_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Inline_Test_Case);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Inline_Metacharacters_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Backslash_Escaped_First (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-017)
   procedure Test_Non_Ascii_Untouched (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Inline_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Escape_Text: inline metacharacter escaping (section 3.6)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Inline_Test_Case) is
   begin
      Register_Routine (T, Test_Inline_Metacharacters_Escaped'Access, "| < > ` * _ [ ] are backslash-escaped");
      Register_Routine
        (T, Test_Backslash_Escaped_First'Access, "A literal backslash becomes \\ and is escaped before the rest");
      Register_Routine (T, Test_Non_Ascii_Untouched'Access, "UTF-8 bytes are never decoded, re-encoded, or altered");
   end Register_Tests;

   procedure Test_Inline_Metacharacters_Escaped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Text ("plain text") = "plain text", "text without metacharacters is unchanged");
      Assert (Escape_Text ("a|b") = "a\|b", "a pipe is escaped (table structure, FUNC-MKDN-016)");
      Assert (Escape_Text ("a<b") = "a\<b", "a less-than is escaped (raw HTML)");
      Assert (Escape_Text ("a>b") = "a\>b", "a greater-than is escaped (raw HTML)");
      Assert (Escape_Text ("a`b") = "a\`b", "a backtick is escaped (code span)");
      Assert (Escape_Text ("a*b") = "a\*b", "an asterisk is escaped (emphasis)");
      Assert (Escape_Text ("a_b") = "a\_b", "an underscore is escaped (emphasis)");
      Assert (Escape_Text ("a[b]c") = "a\[b\]c", "brackets are escaped (links)");
   end Test_Inline_Metacharacters_Escaped;

   procedure Test_Backslash_Escaped_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Text ("a\b") = "a\\b", "a literal backslash becomes a doubled backslash");
      Assert
        (Escape_Text ("a\*b") = "a\\\*b", "backslash first: the inserted backslash is never re-scanned (exactly-once)");
   end Test_Backslash_Escaped_First;

   procedure Test_Non_Ascii_Untouched (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
      E_Acute  : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);
      Grinning : constant String :=
        Character'Val (16#F0#) & Character'Val (16#9F#) & Character'Val (16#98#) & Character'Val (16#80#);
   begin
      Assert (Escape_Text (E_Acute) = E_Acute, "a 2-byte UTF-8 scalar passes through verbatim");
      Assert
        (Escape_Text ("caf" & E_Acute & " " & Grinning) = "caf" & E_Acute & " " & Grinning,
         "mixed UTF-8 content is lossless (FUNC-MKDN-017)");
   end Test_Non_Ascii_Untouched;

   ---------------------------------------------------------------------------
   --  Test case group: Escape_Text block line-start guard
   ---------------------------------------------------------------------------

   type Block_Guard_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Block_Guard_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Block_Guard_Test_Case);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Block_Guard_Characters (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Block_Guard_Ordered_Lists (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Block_Guard_Only_At_Line_Start (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Block_Guard_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Escape_Text: block line-start guard (section 3.6)");
   end Name;

   overriding
   procedure Register_Tests (T : in out Block_Guard_Test_Case) is
   begin
      Register_Routine (T, Test_Block_Guard_Characters'Access, "# > - + * ` ~ line starts are neutralised");
      Register_Routine (T, Test_Block_Guard_Ordered_Lists'Access, "digit runs followed by '.'/')' are neutralised");
      Register_Routine
        (T,
         Test_Block_Guard_Only_At_Line_Start'Access,
         "The guard applies at a line start only, indentation preserved");
   end Register_Tests;

   procedure Test_Block_Guard_Characters (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Text ("# heading") = "\# heading", "an ATX heading start is escaped");
      Assert (Escape_Text ("> quote") = "\> quote", "a blockquote start is escaped");
      Assert (Escape_Text ("- item") = "\- item", "a bullet start is escaped");
      Assert (Escape_Text ("+ item") = "\+ item", "a plus bullet start is escaped");
      Assert (Escape_Text ("* item") = "\* item", "an asterisk bullet start is escaped");
      Assert (Escape_Text ("` code") = "\` code", "a code-fence start is escaped");
      Assert (Escape_Text ("~~~ fence") = "\~~~ fence", "a tilde-fence start is escaped");
   end Test_Block_Guard_Characters;

   procedure Test_Block_Guard_Ordered_Lists (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Text ("1. item") = "1\. item", "the ordered-list marker period is escaped (CommonMark)");
      Assert (Escape_Text ("12) item") = "12\) item", "the ordered-list marker paren is escaped (CommonMark)");
   end Test_Block_Guard_Ordered_Lists;

   procedure Test_Block_Guard_Only_At_Line_Start (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Text ("not # a heading") = "not # a heading", "a mid-line hash needs no guard");
      Assert
        (Escape_Text ("  # indented heading") = "  \# indented heading",
         "indentation is preserved; the first non-space character is escaped");
      Assert
        (Escape_Text ("ok" & NL & "- item") = "ok" & NL & "\- item",
         "the guard applies at each line start (LF preserved by Escape_Text)");
      Assert (Escape_Text ("") = "", "the empty string escapes to itself");
   end Test_Block_Guard_Only_At_Line_Start;

   ---------------------------------------------------------------------------
   --  Test case group: Escape_Table_Cell (single-line table cells)
   ---------------------------------------------------------------------------

   type Table_Cell_Test_Case is new AUnit.Test_Cases.Test_Case with null record;

   overriding
   function Name (T : Table_Cell_Test_Case) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Table_Cell_Test_Case);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Table_Cell_Collapses_LF (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-MKDN-016)
   procedure Test_Table_Cell_Keeps_Pipe_Escaping (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (T : Table_Cell_Test_Case) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Escape_Table_Cell: single-line collapse + pipe escaping");
   end Name;

   overriding
   procedure Register_Tests (T : in out Table_Cell_Test_Case) is
   begin
      Register_Routine
        (T,
         Test_Table_Cell_Collapses_LF'Access,
         "Internal LF and blank-line runs collapse to a single space (no LF survives)");
      Register_Routine
        (T, Test_Table_Cell_Keeps_Pipe_Escaping'Access, "The single-line guarantee keeps the pipe escaping intact");
   end Register_Tests;

   procedure Test_Table_Cell_Collapses_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Table_Cell ("single line") = "single line", "a plain cell is unchanged");
      Assert (Escape_Table_Cell ("a" & NL & "b") = "a b", "an internal LF becomes a single space");
      Assert (Escape_Table_Cell ("a" & NL & NL & NL & "b") = "a b", "a blank-line run collapses to one space");
      Assert
        (Has_No_LF (Escape_Table_Cell ("line1" & NL & "line2" & NL & "line3")),
         "no LF survives in a table cell (the GFM single-line contract)");
   end Test_Table_Cell_Collapses_LF;

   procedure Test_Table_Cell_Keeps_Pipe_Escaping (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: TAG-GAP, no requirement cited by the legacy test
      pragma Unreferenced (T);
   begin
      Assert (Escape_Table_Cell ("a|b") = "a\|b", "a pipe in a cell is escaped (FUNC-MKDN-016's mandated \|)");
      Assert (Escape_Table_Cell ("a|b" & NL & "c|d") = "a\|b c\|d", "pipes on collapsed lines are all escaped");
   end Test_Table_Cell_Keeps_Pipe_Escaping;

   ---------------------------------------------------------------------------
   --  Suite Construction
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Result : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
   begin
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Code_Span_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Inline_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Block_Guard_Test_Case));
      Result.Add_Test (AUnit.Test_Cases.Test_Case_Access'(new Table_Cell_Test_Case));
      return Result;
   end Suite;

end Aclida_Docgen_Markdown_Escape_Tests;
