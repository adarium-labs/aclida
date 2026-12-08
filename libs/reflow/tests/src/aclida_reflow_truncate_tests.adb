-------------------------------------------------------------------------------
--  Aclida.Reflow Truncate Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-030) @relation(FUNC-REFLOW-031) @relation(FUNC-REFLOW-032)
--    @relation(FUNC-REFLOW-033) @relation(FUNC-REFLOW-034)

with AUnit.Test_Cases;
with AUnit.Assertions;           use AUnit.Assertions;

with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Truncate_Tests is

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Unicode helpers (byte-by-byte construction)
   ---------------------------------------------------------------------------

   --  U+1F30D EARTH GLOBE EUROPE-AFRICA (single grapheme cluster, width 2).
   --  UTF-8 bytes: 0xF0 0x9F 0x8C 0x8D.
   function Earth_Globe return String is
   begin
      return
         ([Character'Val (16#F0#), Character'Val (16#9F#), Character'Val (16#8C#), Character'Val (16#8D#)]);
   end Earth_Globe;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Truncate_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Truncate_Test_Access is access all Truncate_Test;

   overriding
   function Name (T : Truncate_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Truncate_Test);

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Text_Fits_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Exact_Width_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-033)
   procedure Test_Truncate_Default_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-033)
   procedure Test_Truncate_Custom_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-032)
   procedure Test_Truncate_Ellipsis_Larger_Than_Width (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-034)
   procedure Test_Truncate_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Width_One_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-031)
   procedure Test_Truncate_Cut_Inside_Styled_Text (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Emoji_At_Cut_Point_Dropped (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Emoji_Kept_Whole_When_Fits (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-031)
   procedure Test_Truncate_Styled_Emoji_Roundtrip (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Non_ASCII_Counts_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Truncate_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Truncate Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Truncate_Test) is
   begin
      --  FUNC-REFLOW-030
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Text_Fits_Unchanged'Access,
          AUnit.Format ("Truncate: text shorter than width returned unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Exact_Width_Unchanged'Access,
          AUnit.Format ("Truncate: text exactly equal to width returned unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Width_One_Does_Not_Raise'Access, AUnit.Format ("Truncate: Width=1 does not raise")));

      --  FUNC-REFLOW-033
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Default_Ellipsis'Access,
          AUnit.Format ("Truncate: default ellipsis U+2026 appended on truncation")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Custom_Ellipsis'Access,
          AUnit.Format ("Truncate: custom ellipsis string appended on truncation")));

      --  FUNC-REFLOW-032
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Ellipsis_Larger_Than_Width'Access,
          AUnit.Format ("Truncate: ellipsis wider than Width returns longest fitting prefix of ellipsis")));

      --  FUNC-REFLOW-034
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Empty_Input'Access, AUnit.Format ("Truncate: empty input returns empty output")));

      --  FUNC-REFLOW-031
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Cut_Inside_Styled_Text'Access,
          AUnit.Format ("Truncate: cut inside active style emits ESC[0m after ellipsis")));

      --  Phase D8 extras: umwi grapheme-cluster atomicity at the cut point.
      --  FUNC-REFLOW-030
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Emoji_At_Cut_Point_Dropped'Access,
          AUnit.Format ("Truncate: emoji whose width exceeds the remaining budget is dropped entirely")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Emoji_Kept_Whole_When_Fits'Access,
          AUnit.Format ("Truncate: emoji that fits in the remaining budget is kept whole, no partial cluster")));
      --  FUNC-REFLOW-031
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Styled_Emoji_Roundtrip'Access,
          AUnit.Format ("Truncate: styled emoji + ellipsis preserves ANSI and cluster atomicity")));
      --  U4 regression: the octets of U+00E9 and U+2192 are fed to umwi unchanged.
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Truncate_Non_ASCII_Counts_One_Column'Access,
          AUnit.Format ("Truncate: U+00E9 and U+2192 count one column each")));
   end Register_Tests;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Non_ASCII_Counts_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.1
      pragma Unreferenced (T);
      --  U+00E9 is C3 A9 and U+2192 is E2 86 92: one column each.  Five U+00E9
      --  cut to Width=3 keep two and the one-column default ellipsis.
      E_Acute : constant String := [Character'Val (16#C3#), Character'Val (16#A9#)];
      Arrow   : constant String := [Character'Val (16#E2#), Character'Val (16#86#), Character'Val (16#92#)];
   begin
      Assert_Equal
        (Reflow.Truncate (E_Acute & E_Acute & E_Acute & E_Acute & E_Acute, 3),
         E_Acute & E_Acute & Reflow.Default_Ellipsis,
         "Truncate: U+00E9 must count one column");
      Assert_Equal
        (Reflow.Truncate ("a" & Arrow & "b" & Arrow & "c", 4),
         "a" & Arrow & "b" & Reflow.Default_Ellipsis,
         "Truncate: U+2192 must count one column");
   end Test_Truncate_Non_ASCII_Counts_One_Column;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Text_Fits_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.1
      pragma Unreferenced (T);
      Input  : constant String := ("Hello");
      Result : constant String := Reflow.Truncate (Input, 80);
   begin
      Assert_Equal (Result, Input, "Truncate: text with visible width < Width must be returned unchanged");
   end Test_Truncate_Text_Fits_Unchanged;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Exact_Width_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.1
      pragma Unreferenced (T);
      --  "Hello" is 5 visible columns; Width => 5 => returned unchanged.
      Input  : constant String := ("Hello");
      Result : constant String := Reflow.Truncate (Input, 5);
   begin
      Assert_Equal (Result, Input, "Truncate: text with visible width = Width must be returned unchanged");
   end Test_Truncate_Exact_Width_Unchanged;

   --  @relation(FUNC-REFLOW-033)
   procedure Test_Truncate_Default_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.4
      pragma Unreferenced (T);
      --  "Hello" (5 cols) truncated to Width => 4: keep "Hel" + U+2026 (1 col) = 4.
      --  U+2026 encoded as UTF-8: 0xE2 0x80 0xA6.
      Input    : constant String := ("Hello");
      Result   : constant String := Reflow.Truncate (Input, 4);
      Expected : constant String := ("Hel") & Reflow.Default_Ellipsis;
   begin
      Assert_Equal (Result, Expected, "Truncate: truncated text must end with default ellipsis U+2026");
   end Test_Truncate_Default_Ellipsis;

   --  @relation(FUNC-REFLOW-033)
   procedure Test_Truncate_Custom_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.4
      pragma Unreferenced (T);
      --  "Hello" (5 cols) truncated to Width => 4 with "..." (3 cols) => "H..."
      Input    : constant String := ("Hello");
      Ellipsis : constant String := ("...");
      Result   : constant String := Reflow.Truncate (Input, 4, Ellipsis);
      Expected : constant String := ("H") & Ellipsis;
   begin
      Assert_Equal (Result, Expected, "Truncate: truncated text must end with the custom ellipsis");
   end Test_Truncate_Custom_Ellipsis;

   --  @relation(FUNC-REFLOW-032)
   procedure Test_Truncate_Ellipsis_Larger_Than_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.3
      pragma Unreferenced (T);
      --  Width => 2, Ellipsis = "..." (3 cols) — ellipsis does not fit.
      --  Per spec: return longest visible-width prefix of ellipsis that fits = ".."
      Input    : constant String := ("Hello");
      Ellipsis : constant String := ("...");
      Result   : constant String := Reflow.Truncate (Input, 2, Ellipsis);
      Expected : constant String := ("..");
   begin
      Assert_Equal
        (Result, Expected, "Truncate: when ellipsis exceeds Width, return longest fitting prefix of ellipsis");
   end Test_Truncate_Ellipsis_Larger_Than_Width;

   --  @relation(FUNC-REFLOW-034)
   procedure Test_Truncate_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.5
      pragma Unreferenced (T);
      Result : constant String := Reflow.Truncate ("", 80);
   begin
      Assert_Equal (Result, "", "Truncate: empty input must return empty output regardless of Width");
   end Test_Truncate_Empty_Input;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Width_One_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.1
      pragma Unreferenced (T);
      Input  : constant String := ("Hi");
      Result : constant String := Reflow.Truncate (Input, 1);
   begin
      Assert (True, "Truncate with Width=1 must not raise");
      pragma Unreferenced (Result);
   end Test_Truncate_Width_One_Does_Not_Raise;

   --  @relation(FUNC-REFLOW-031)
   procedure Test_Truncate_Cut_Inside_Styled_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.2
      pragma Unreferenced (T);
      --  Per tech-spec §11.11: "\x1b[31mABCDEFGHIJ\x1b[0m" truncated to Width=5
      --  with default ellipsis produces "\x1b[31mABCD…\x1b[0m".
      --  ESC [ 3 1 m = SGR red; the cut falls inside the styled region.
      --  After the ellipsis the active-style stack is non-empty → emit ESC[0m.
      Sgr_Red  : constant String := ESC & ("[31m");
      Input    : constant String := Sgr_Red & ("ABCDEFGHIJ") & RESET_SEQ;
      --  "ABCD" (4 cols) + ellipsis (1 col) = 5 cols.
      Expected : constant String := Sgr_Red & ("ABCD") & Reflow.Default_Ellipsis & RESET_SEQ;
      Result   : constant String := Reflow.Truncate (Input, 5);
   begin
      Assert_Equal (Result, Expected, "Truncate: cut inside active style must append ellipsis then ESC[0m");
   end Test_Truncate_Cut_Inside_Styled_Text;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Emoji_At_Cut_Point_Dropped (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.1
      pragma Unreferenced (T);
      --  Phase D8: cluster atomicity at the cut point.
      --  "ab🌍c" = width 1+1+2+1 = 5; Width=4, default ellipsis (1 col).
      --  Content budget = Width - Ellipsis_Width = 3.
      --  Cluster walk: a(1), b(2), 🌍(2+2=4 > 3, stop).  Keep "ab".
      --  The emoji is dropped entirely — never partially kept.
      Input    : constant String := ("ab") & Earth_Globe & ("c");
      Result   : constant String := Reflow.Truncate (Input, 4);
      Expected : constant String := ("ab") & Reflow.Default_Ellipsis;
   begin
      Assert_Equal
        (Result, Expected, "Truncate: an emoji at the cut point must be dropped entirely, not partially kept");
   end Test_Truncate_Emoji_At_Cut_Point_Dropped;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Emoji_Kept_Whole_When_Fits (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.1
      pragma Unreferenced (T);
      --  Phase D8: the converse of the previous test.
      --  "ab🌍cd" = width 1+1+2+1+1 = 6; Width=5, default ellipsis (1 col).
      --  Content budget = 4.  Cluster walk: a(1), b(2), 🌍(4), c(4+1=5 > 4, stop).
      --  Keep "ab🌍" (6 UTF-8 bytes); the emoji fits exactly and is kept whole.
      Input    : constant String := ("ab") & Earth_Globe & ("cd");
      Result   : constant String := Reflow.Truncate (Input, 5);
      Expected : constant String := ("ab") & Earth_Globe & Reflow.Default_Ellipsis;
   begin
      Assert_Equal (Result, Expected, "Truncate: an emoji fitting exactly the remaining budget must be kept whole");
   end Test_Truncate_Emoji_Kept_Whole_When_Fits;

   --  @relation(FUNC-REFLOW-031)
   procedure Test_Truncate_Styled_Emoji_Roundtrip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_35_reflow_truncate.2
      pragma Unreferenced (T);
      --  Phase D8: styled cluster atomicity round-trip.
      --  ESC[31m + "ab🌍cd" + ESC[0m, Width=5, default ellipsis.
      --  Same cluster walk as the previous test: budget 4 → keep "ab🌍" (W=4).
      --  Active style stack at the cut point = [red], so the implementation
      --  must emit Red + "ab🌍" + ellipsis + ESC[0m to preserve style on the
      --  ellipsis and restore the default state after it.
      Sgr_Red  : constant String := ESC & ("[31m");
      Input    : constant String := Sgr_Red & ("ab") & Earth_Globe & ("cd") & RESET_SEQ;
      Expected : constant String :=
        Sgr_Red & ("ab") & Earth_Globe & Reflow.Default_Ellipsis & RESET_SEQ;
      Result   : constant String := Reflow.Truncate (Input, 5);
   begin
      Assert_Equal
        (Result,
         Expected,
         "Truncate: styled emoji must round-trip with ANSI prefix preserved and ESC[0m appended after ellipsis");
   end Test_Truncate_Styled_Emoji_Roundtrip;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Truncate_Test_Access := new Truncate_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Truncate_Tests;
