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
with String_Types;               use String_Types;
with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Wrap_Tests is

   use type String_Types.String_Type;

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.
   function "&" (L, R : String_Types.String_Type) return String_Types.String_Type renames String_Types."&";

   --  Disambiguate "=" for String_Type from Ada.Strings.Unbounded."=".
   function "=" (L, R : String_Types.String_Type) return Boolean renames String_Types."=";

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
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Make_Opts_Width (W : Positive) return Reflow.Wrap_Options is
   begin
      return (Width => W, others => <>);
   end Make_Opts_Width;

   --  U+1F30D EARTH GLOBE EUROPE-AFRICA (single grapheme cluster, width 2).
   --  UTF-8 bytes: 0xF0 0x9F 0x8C 0x8D.
   function Earth_Globe return String_Type is
   begin
      return
        To_String_Type
          ([Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#8C#), Character'Val (16#8D#)]);
   end Earth_Globe;

   --  Regional Indicator Sequence US (U+1F1FA + U+1F1F8): single grapheme
   --  cluster of width 2, encoded as 8 UTF-8 bytes:
   --  F0 9F 87 BA F0 9F 87 B8.
   function Flag_Us return String_Type is
   begin
      return
        To_String_Type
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
      Result : constant String_Type := Reflow.Wrap (Empty_String);
   begin
      Assert_Equal (Result, Empty_String, "Wrap of empty input must return empty String_Type");
   end Test_Wrap_Empty_Input;

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Single_Short_Word (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      Input  : constant String_Type := Make_String ("Hello");
      Result : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (80));
   begin
      Assert_Equal (Result, Input, "Wrap of a single word shorter than width must equal input");
   end Test_Wrap_Single_Short_Word;

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Multi_Word_Fits_One_Line (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      --  "Hello World" = 11 chars, fits in Width => 80.
      Input  : constant String_Type := Make_String ("Hello World");
      Result : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (80));
   begin
      Assert_Equal (Result, Input, "Wrap of text that fits on one line must equal input");
   end Test_Wrap_Multi_Word_Fits_One_Line;

   --  @relation(FUNC-REFLOW-014)
   procedure Test_Wrap_Multi_Word_Overflow_Wraps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.5
      pragma Unreferenced (T);
      --  "Hello World" with Width=8: "Hello" (5) fits, " World" (6 more) doesn't.
      --  Expected output: "Hello" LF "World"
      Input    : constant String_Type := Make_String ("Hello World");
      Result   : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (8));
      Expected : constant String_Type := Make_String ("Hello") & LF & Make_String ("World");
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
        (Width => 9, Initial_Indent => Make_String (">> "), Subsequent_Indent => Empty_String, others => <>);
      Input    : constant String_Type := Make_String ("one two");
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String (">> one") & LF & Make_String ("two");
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
        (Width => 6, Initial_Indent => Empty_String, Subsequent_Indent => Make_String ("  "), others => <>);
      Input    : constant String_Type := Make_String ("one two");
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("one") & LF & Make_String ("  two");
   begin
      Assert_Equal (Result, Expected, "Wrap: Subsequent_Indent '  ' must appear on every line except first");
   end Test_Wrap_Subsequent_Indent_All_But_First;

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Embedded_LF_Collapsed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.1
      pragma Unreferenced (T);
      --  "Hello\nWorld" with Width=80 — LF is collapsed to space.
      Input    : constant String_Type := Make_String ("Hello") & LF & Make_String ("World");
      Result   : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (80));
      Expected : constant String_Type := Make_String ("Hello World");
   begin
      Assert_Equal (Result, Expected, "Wrap: embedded LF within input must be collapsed to a single space");
   end Test_Wrap_Embedded_LF_Collapsed;

   --  @relation(FUNC-REFLOW-010)
   procedure Test_Wrap_Embedded_CRLF_Collapsed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.1
      pragma Unreferenced (T);
      --  "Hello\r\nWorld" with Width=80 — CRLF is collapsed to space.
      Input    : constant String_Type :=
        Make_String ("Hello")
        & To_String_Type ([Character'Val (16#0D#), Character'Val (16#0A#)])
        & Make_String ("World");
      Result   : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (80));
      Expected : constant String_Type := Make_String ("Hello World");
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
      Opts     : constant Reflow.Wrap_Options := (Width => 10, Long_Word_Policy => Reflow.Overflow, others => <>);
      Input    : constant String_Type := Make_String ("short VeryLongWordThatExceedsWidth end");
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      --  Expected: "short" LF "VeryLongWordThatExceedsWidth" LF "end"
      Expected : constant String_Type :=
        Make_String ("short") & LF & Make_String ("VeryLongWordThatExceedsWidth") & LF & Make_String ("end");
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
      Base_Opts    : constant Reflow.Wrap_Options := (Width => 10, Long_Word_Policy => Reflow.Overflow, others => <>);
      Break_Opts   : constant Reflow.Wrap_Options :=
        (Width => 10, Long_Word_Policy => Reflow.Break_Anywhere, others => <>);
      Input        : constant String_Type := Make_String ("short VeryLongWordThatExceedsWidth end");
      Overflow_Out : constant String_Type := Reflow.Wrap (Input, Base_Opts);
      Break_Out    : constant String_Type := Reflow.Wrap (Input, Break_Opts);
      Expected     : constant String_Type :=
        Make_String ("short Very")
        & LF
        & Make_String ("LongWordTh")
        & LF
        & Make_String ("atExceedsW")
        & LF
        & Make_String ("idth end");
   begin
      Assert (Break_Out /= Overflow_Out, "Break_Anywhere must now differ from Overflow on long words (Phase B).");
      Assert_Equal
        (Break_Out, Expected, "Break_Anywhere must split the long word at cluster boundaries fitting Width=10.");
   end Test_Wrap_Long_Word_Break_Anywhere_Equals_Overflow_V1;

   --  @relation(FUNC-REFLOW-016)
   procedure Test_Wrap_Width_One_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.7
      pragma Unreferenced (T);
      Opts   : constant Reflow.Wrap_Options := (Width => 1, others => <>);
      Input  : constant String_Type := Make_String ("Hi");
      Result : constant String_Type := Reflow.Wrap (Input, Opts);
   begin
      --  No assertion on content — only that it does not raise.
      Assert (True, "Wrap with Width=1 must not raise Constraint_Error");
      pragma Unreferenced (Result);
   end Test_Wrap_Width_One_Does_Not_Raise;

   --  @relation(FUNC-REFLOW-013)
   procedure Test_Wrap_No_Trailing_Newline (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.4
      pragma Unreferenced (T);
      Input  : constant String_Type := Make_String ("Hello World");
      Result : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (5));
      --  Result should be "Hello\nWorld" — last char must NOT be LF.
      Raw    : constant String := To_Latin_1 (Result);
   begin
      Assert (Raw'Length > 0, "Wrap must produce non-empty output for non-empty input");
      Assert (Raw (Raw'Last) /= Character'Val (16#0A#), "Wrap output must not end with a trailing newline (U+000A)");
   end Test_Wrap_No_Trailing_Newline;

   --  @relation(FUNC-REFLOW-013)
   procedure Test_Wrap_Lines_Separated_By_LF (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_32_reflow_wrap.4
      pragma Unreferenced (T);
      Input    : constant String_Type := Make_String ("Hello World");
      Result   : constant String_Type := Reflow.Wrap (Input, Make_Opts_Width (5));
      Expected : constant String_Type := Make_String ("Hello") & LF & Make_String ("World");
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
      Input    : constant String_Type := Make_String ("x") & Earth_Globe;
      Opts     : constant Reflow.Wrap_Options := (Width => 1, Long_Word_Policy => Reflow.Break_Anywhere, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("x") & LF & Earth_Globe;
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
      Input    : constant String_Type := Make_String ("x") & Flag_Us;
      Opts     : constant Reflow.Wrap_Options := (Width => 1, Long_Word_Policy => Reflow.Break_Anywhere, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("x") & LF & Flag_Us;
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
