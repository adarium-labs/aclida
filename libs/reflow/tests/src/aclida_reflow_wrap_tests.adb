-------------------------------------------------------------------------------
--  Aclida.Reflow Wrap Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-010) @relation(FUNC-REFLOW-011) @relation(FUNC-REFLOW-012)
--    @relation(FUNC-REFLOW-013) @relation(FUNC-REFLOW-014) @relation(FUNC-REFLOW-015)
--    @relation(FUNC-REFLOW-016) @relation(FUNC-REFLOW-017)

with AUnit.Test_Cases;
with AUnit.Assertions;           use AUnit.Assertions;

with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Wrap_Tests is

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.

   --  Disambiguate "=" for String from Ada.Strings.Unbounded."=".

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Wrap_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Wrap_Test_Access is access all Wrap_Test;

   overriding
   function Name (T : Wrap_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Wrap_Test);

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-017)
   procedure Test_Wrap_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Single_Short_Word (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Multi_Word_Fits_One_Line (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Multi_Word_Overflow_Wraps (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-012)
   procedure Test_Wrap_Initial_Indent_First_Line_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-011)
   procedure Test_Wrap_Subsequent_Indent_All_But_First (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Embedded_LF_Collapsed (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Embedded_CRLF_Collapsed (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Long_Word_Overflow_Policy (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Long_Word_Break_Anywhere_Equals_Overflow_V1 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-016)
   procedure Test_Wrap_Width_One_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-013)
   procedure Test_Wrap_No_Trailing_Newline (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-013)
   procedure Test_Wrap_Lines_Separated_By_LF (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Break_Anywhere_Wide_Cluster_Overflow_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Break_Anywhere_Zwj_Flag_Cluster_Atomic (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Non_ASCII_Counts_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-011)
   procedure Test_Wrap_Non_ASCII_Initial_Indent_Octets (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Wrap_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Wrap Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Wrap_Test) is
   begin
      --  FUNC-REFLOW-017
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Empty_Input'Access, AUnit.Format ("Wrap: empty input returns empty output")));

      --  FUNC-REFLOW-014
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Single_Short_Word'Access, AUnit.Format ("Wrap: single word shorter than width is unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Multi_Word_Fits_One_Line'Access,
          AUnit.Format ("Wrap: multi-word that fits in one line is unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Multi_Word_Overflow_Wraps'Access,
          AUnit.Format ("Wrap: multi-word that overflows is wrapped to next line")));

      --  FUNC-REFLOW-012
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Initial_Indent_First_Line_Only'Access,
          AUnit.Format ("Wrap: Initial_Indent applied only to first output line")));

      --  FUNC-REFLOW-011
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Subsequent_Indent_All_But_First'Access,
          AUnit.Format ("Wrap: Subsequent_Indent applied to all lines except first")));

      --  FUNC-REFLOW-010
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Embedded_LF_Collapsed'Access, AUnit.Format ("Wrap: embedded LF collapsed to single space")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Embedded_CRLF_Collapsed'Access, AUnit.Format ("Wrap: embedded CRLF collapsed to single space")));

      --  FUNC-REFLOW-015
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Long_Word_Overflow_Policy'Access,
          AUnit.Format ("Wrap: long word with Overflow policy placed on own line")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Long_Word_Break_Anywhere_Equals_Overflow_V1'Access,
          AUnit.Format ("Wrap: v1 Break_Anywhere falls back to Overflow -- byte-equal output")));

      --  FUNC-REFLOW-016
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Width_One_Does_Not_Raise'Access, AUnit.Format ("Wrap: Width=1 does not raise an exception")));

      --  FUNC-REFLOW-013
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_No_Trailing_Newline'Access, AUnit.Format ("Wrap: output has no trailing newline")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Wrap_Lines_Separated_By_LF'Access, AUnit.Format ("Wrap: multiple output lines separated by U+000A")));

      --  FUNC-REFLOW-015 (Phase D8 extras — umwi cluster atomicity)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Break_Anywhere_Wide_Cluster_Overflow_Fallback'Access,
          AUnit.Format ("Wrap: Break_Anywhere force-takes a single wide cluster wider than the budget")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Break_Anywhere_Zwj_Flag_Cluster_Atomic'Access,
          AUnit.Format ("Wrap: Break_Anywhere keeps a regional-indicator flag cluster atomic (8 UTF-8 bytes)")));
      --  U4 regression: the octets of U+00E9 and U+2192 are fed to umwi unchanged.
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Non_ASCII_Counts_One_Column'Access,
          AUnit.Format ("Wrap: U+00E9 counts one column; greedy fit uses the octets")));
      --  U4 (B1): a non-ASCII indent is kept as its UTF-8 octets and measured by umwi.
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Wrap_Non_ASCII_Initial_Indent_Octets'Access,
          AUnit.Format ("Wrap: non-ASCII Initial_Indent (U+2192) emitted as its octets")));
   end Register_Tests;

   --  @relation(FUNC-REFLOW-011)
   procedure Test_Wrap_Non_ASCII_Initial_Indent_Octets (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.3
      pragma Unreferenced (T);
      --  U+2192 is E2 86 92 and one column, so the indent U+2192 & " " is 2
      --  columns: "one" fits the 4-column budget (Width 6) of the first line and
      --  "two" moves to the next one.
      Arrow  : constant String := [Character'Val (16#E2#), Character'Val (16#86#), Character'Val (16#92#)];
      Opts   : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 6, Initial_Indent => Arrow & " ");
      Result : constant String := Reflow.Wrap ("one two", Opts);
   begin
      Assert_Equal
        (Result, Arrow & " one" & LF & "two", "Wrap: the non-ASCII Initial_Indent must be emitted as its octets");
   end Test_Wrap_Non_ASCII_Initial_Indent_Octets;

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Non_ASCII_Counts_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      --  Three words of one U+00E9 each, Width=3: "e e" fills the first line.
      E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Input    : constant String := E_Acute & " " & E_Acute & " " & E_Acute;
      Expected : constant String := E_Acute & " " & E_Acute & LF & E_Acute;
   begin
      Assert_Equal
        (Reflow.Wrap (Input, Reflow.Make_Wrap_Options (Width => 3)), Expected,
         "Wrap: U+00E9 must count one column");
   end Test_Wrap_Non_ASCII_Counts_One_Column;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Make_Opts_Width (W : Positive) return Reflow.Wrap_Options is
   begin
      return Reflow.Make_Wrap_Options (Width => W);
   end Make_Opts_Width;

   --  U+1F30D EARTH GLOBE EUROPE-AFRICA (single grapheme cluster, width 2).
   --  UTF-8 bytes: 0xF0 0x9F 0x8C 0x8D.
   function Earth_Globe return String is
   begin
      return
         ([Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#8C#), Character'Val (16#8D#)]);
   end Earth_Globe;

   --  Regional Indicator Sequence US (U+1F1FA + U+1F1F8): single grapheme
   --  cluster of width 2, encoded as 8 UTF-8 bytes:
   --  F0 9F 87 BA F0 9F 87 B8.
   function Flag_Us return String is
   begin
      return
         ([Character'Val (16#F0#),
            Character'Val (16#9F#),
            Character'Val (16#87#),
            Character'Val (16#BA#),
            Character'Val (16#F0#),
            Character'Val (16#9F#),
            Character'Val (16#87#),
            Character'Val (16#B8#)]);
   end Flag_Us;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-017)
   procedure Test_Wrap_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.8
      pragma Unreferenced (T);
      Result : constant String := Reflow.Wrap ("");
   begin
      Assert_Equal (Result, "", "Wrap of empty input must return empty String");
   end Test_Wrap_Empty_Input;

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Single_Short_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      Input  : constant String := ("Hello");
      Result : constant String := Reflow.Wrap (Input, Make_Opts_Width (80));
   begin
      Assert_Equal (Result, Input, "Wrap of a single word shorter than width must equal input");
   end Test_Wrap_Single_Short_Word;

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Multi_Word_Fits_One_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      --  "Hello World" = 11 chars, fits in Width => 80.
      Input  : constant String := ("Hello World");
      Result : constant String := Reflow.Wrap (Input, Make_Opts_Width (80));
   begin
      Assert_Equal (Result, Input, "Wrap of text that fits on one line must equal input");
   end Test_Wrap_Multi_Word_Fits_One_Line;

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Multi_Word_Overflow_Wraps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      --  "Hello World" with Width=8: "Hello" (5) fits, " World" (6 more) doesn't.
      --  Expected output: "Hello" LF "World"
      Input    : constant String := ("Hello World");
      Result   : constant String := Reflow.Wrap (Input, Make_Opts_Width (8));
      Expected : constant String := ("Hello") & LF & ("World");
   begin
      Assert_Equal (Result, Expected, "Wrap with Width=8: 'Hello World' must wrap to 'Hello\nWorld'");
   end Test_Wrap_Multi_Word_Overflow_Wraps;

   --  @relation(FUNC-REFLOW-012)
   procedure Test_Wrap_Initial_Indent_First_Line_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.3
      pragma Unreferenced (T);
      --  "one two" with Width=10 and Initial_Indent=">> "
      --  ">> one" (6) fits, "two" spills to next line with Subsequent_Indent (empty).
      --  Note: ">> one two" = 10, fits; so use Width=9 to force wrap.
      --  ">> one" = 6 cols; "two" on next line with no Subsequent_Indent.
      Opts     : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 9, Initial_Indent => ">> ", Subsequent_Indent => "");
      Input    : constant String := ("one two");
      Result   : constant String := Reflow.Wrap (Input, Opts);
      Expected : constant String := (">> one") & LF & ("two");
   begin
      Assert_Equal (Result, Expected, "Wrap: Initial_Indent '>> ' must appear on first line only");
   end Test_Wrap_Initial_Indent_First_Line_Only;

   --  @relation(FUNC-REFLOW-011)
   procedure Test_Wrap_Subsequent_Indent_All_But_First (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.2
      pragma Unreferenced (T);
      --  "one two" with Width=10, Subsequent_Indent="  " (2 spaces).
      --  First line: "one" (3); second line: "  two" (5 with indent).
      Opts     : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 6, Initial_Indent => "", Subsequent_Indent => "  ");
      Input    : constant String := ("one two");
      Result   : constant String := Reflow.Wrap (Input, Opts);
      Expected : constant String := ("one") & LF & ("  two");
   begin
      Assert_Equal (Result, Expected, "Wrap: Subsequent_Indent '  ' must appear on every line except first");
   end Test_Wrap_Subsequent_Indent_All_But_First;

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Embedded_LF_Collapsed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.1
      pragma Unreferenced (T);
      --  "Hello\nWorld" with Width=80 — LF is collapsed to space.
      Input    : constant String := ("Hello") & LF & ("World");
      Result   : constant String := Reflow.Wrap (Input, Make_Opts_Width (80));
      Expected : constant String := ("Hello World");
   begin
      Assert_Equal (Result, Expected, "Wrap: embedded LF within input must be collapsed to a single space");
   end Test_Wrap_Embedded_LF_Collapsed;

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Embedded_CRLF_Collapsed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.1
      pragma Unreferenced (T);
      --  "Hello\r\nWorld" with Width=80 — CRLF is collapsed to space.
      Input    : constant String :=
        ("Hello")
        & ([Character'Val (16#0D#), Character'Val (16#0A#)])
        & ("World");
      Result   : constant String := Reflow.Wrap (Input, Make_Opts_Width (80));
      Expected : constant String := ("Hello World");
   begin
      Assert_Equal (Result, Expected, "Wrap: embedded CRLF within input must be collapsed to a single space");
   end Test_Wrap_Embedded_CRLF_Collapsed;

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Long_Word_Overflow_Policy (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.6
      pragma Unreferenced (T);
      --  "short VeryLongWordThatExceedsWidth end" with Width=10.
      --  "short" fits line 1; "VeryLongWordThatExceedsWidth" overflows onto line 2
      --  by itself; "end" on line 3.
      Opts     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 10,
          Long_Word_Policy => Reflow.Overflow);
      Input    : constant String := ("short VeryLongWordThatExceedsWidth end");
      Result   : constant String := Reflow.Wrap (Input, Opts);
      --  Expected: "short" LF "VeryLongWordThatExceedsWidth" LF "end"
      Expected : constant String :=
        ("short") & LF & ("VeryLongWordThatExceedsWidth") & LF & ("end");
   begin
      Assert_Equal (Result, Expected, "Wrap Overflow policy: long word placed alone on its own line");
   end Test_Wrap_Long_Word_Overflow_Policy;

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Long_Word_Break_Anywhere_Equals_Overflow_V1 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.6
      pragma Unreferenced (T);
      --  Phase B: Break_Anywhere now splits long words at grapheme cluster
      --  boundaries (umwi fork added Clusters/Next_Cluster).  Output must
      --  therefore DIFFER from Overflow when a word exceeds Width, and the
      --  long word must be split into chunks whose width <= Width.
      Base_Opts    : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 10,
          Long_Word_Policy => Reflow.Overflow);
      Break_Opts   : constant Reflow.Wrap_Options :=
        Reflow.Make_Wrap_Options (Width => 10, Long_Word_Policy => Reflow.Break_Anywhere);
      Input        : constant String := ("short VeryLongWordThatExceedsWidth end");
      Overflow_Out : constant String := Reflow.Wrap (Input, Base_Opts);
      Break_Out    : constant String := Reflow.Wrap (Input, Break_Opts);
      Expected     : constant String :=
        ("short Very")
        & LF
        & ("LongWordTh")
        & LF
        & ("atExceedsW")
        & LF
        & ("idth end");
   begin
      Assert (Break_Out /= Overflow_Out, "Break_Anywhere must now differ from Overflow on long words (Phase B).");
      Assert_Equal
        (Break_Out, Expected, "Break_Anywhere must split the long word at cluster boundaries fitting Width=10.");
   end Test_Wrap_Long_Word_Break_Anywhere_Equals_Overflow_V1;

   --  @relation(FUNC-REFLOW-016)
   procedure Test_Wrap_Width_One_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.7
      pragma Unreferenced (T);
      Opts   : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 1);
      Input  : constant String := ("Hi");
      Result : constant String := Reflow.Wrap (Input, Opts);
   begin
      --  No assertion on content — only that it does not raise.
      Assert (True, "Wrap with Width=1 must not raise Constraint_Error");
      pragma Unreferenced (Result);
   end Test_Wrap_Width_One_Does_Not_Raise;

   --  @relation(FUNC-REFLOW-013)
   procedure Test_Wrap_No_Trailing_Newline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.4
      pragma Unreferenced (T);
      Input  : constant String := ("Hello World");
      Result : constant String := Reflow.Wrap (Input, Make_Opts_Width (5));
      --  Result should be "Hello\nWorld" — last char must NOT be LF.
      Raw    : constant String := (Result);
   begin
      Assert (Raw'Length > 0, "Wrap must produce non-empty output for non-empty input");
      Assert (Raw (Raw'Last) /= Character'Val (16#0A#), "Wrap output must not end with a trailing newline (U+000A)");
   end Test_Wrap_No_Trailing_Newline;

   --  @relation(FUNC-REFLOW-013)
   procedure Test_Wrap_Lines_Separated_By_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.4
      pragma Unreferenced (T);
      Input    : constant String := ("Hello World");
      Result   : constant String := Reflow.Wrap (Input, Make_Opts_Width (5));
      Expected : constant String := ("Hello") & LF & ("World");
   begin
      Assert_Equal (Result, Expected, "Wrap: lines in output must be separated by U+000A (0x0A)");
   end Test_Wrap_Lines_Separated_By_LF;

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Break_Anywhere_Wide_Cluster_Overflow_Fallback (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.6
      pragma Unreferenced (T);
      --  Phase D8: a single wide cluster wider than the available budget
      --  cannot be split without breaking a user-perceived character.  The
      --  Break_Anywhere implementation must force-take the entire cluster on
      --  its own line (documented overflow fallback).
      --
      --  Input: "x" + U+1F30D EARTH GLOBE (width 2), Width=1, Break_Anywhere.
      --  Trace:
      --    * "x" (W=1) fits on line 1.
      --    * EARTH GLOBE (W=2) does not fit (1+2 > 1) and is wider than Avail.
      --    * Break_Anywhere branch: Cluster_Split returns First-1 (no cluster
      --      fits in budget 0), the force-take path emits the whole 4-byte
      --      cluster on a fresh line via Umwi.Next_Cluster.
      Input    : constant String := ("x") & Earth_Globe;
      Opts     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 1,
          Long_Word_Policy => Reflow.Break_Anywhere);
      Result   : constant String := Reflow.Wrap (Input, Opts);
      Expected : constant String := ("x") & LF & Earth_Globe;
   begin
      Assert_Equal
        (Result,
         Expected,
         "Break_Anywhere: a single cluster wider than the budget must be emitted whole on a fresh line");
   end Test_Wrap_Break_Anywhere_Wide_Cluster_Overflow_Fallback;

   --  @relation(FUNC-REFLOW-015)
   procedure Test_Wrap_Break_Anywhere_Zwj_Flag_Cluster_Atomic (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.6
      pragma Unreferenced (T);
      --  Phase D8: a regional-indicator-sequence flag (U+1F1FA U+1F1F8) is a
      --  SINGLE grapheme cluster encoded as 8 UTF-8 bytes.  Break_Anywhere must
      --  never cut between the two regional-indicator code points.
      --
      --  Input: "x" + 🇺🇸 (W=2 cluster, 8 bytes), Width=1, Break_Anywhere.
      --  Same force-take path as the wide-emoji case, but the cluster is
      --  multi-codepoint — proves cluster atomicity regardless of byte length.
      Input    : constant String := ("x") & Flag_Us;
      Opts     : constant Reflow.Wrap_Options := Reflow.Make_Wrap_Options (Width => 1,
          Long_Word_Policy => Reflow.Break_Anywhere);
      Result   : constant String := Reflow.Wrap (Input, Opts);
      Expected : constant String := ("x") & LF & Flag_Us;
   begin
      Assert_Equal
        (Result, Expected, "Break_Anywhere: a multi-codepoint flag cluster must remain atomic across the line break");
   end Test_Wrap_Break_Anywhere_Zwj_Flag_Cluster_Atomic;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Wrap_Test_Access := new Wrap_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Wrap_Tests;
