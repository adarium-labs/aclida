-------------------------------------------------------------------------------
--  Aclida.Reflow Umwi Width Boundary Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-050) @relation(FUNC-REFLOW-051) @relation(FUNC-REFLOW-052)
--    @relation(FUNC-REFLOW-053) @relation(FUNC-REFLOW-054)

with AUnit.Test_Cases;
with AUnit.Assertions;           use AUnit.Assertions;
with String_Types;               use String_Types;
with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Width_Tests is

   use type String_Types.String_Type;

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.
   function "&" (L, R : String_Types.String_Type) return String_Types.String_Type renames String_Types."&";

   --  Disambiguate "=" for String_Type from Ada.Strings.Unbounded."=".
   function "=" (L, R : String_Types.String_Type) return Boolean renames String_Types."=";

   package Reflow renames Aclida.Reflow;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Width_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Width_Test_Access is access all Width_Test;

   overriding
   function Name (T : Width_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Width_Test);

   ---------------------------------------------------------------------------
   --  Unicode helpers (byte-by-byte construction)
   ---------------------------------------------------------------------------

   --  U+00A1 INVERTED EXCLAMATION MARK — East_Asian_Width = Ambiguous.
   --  UTF-8: 0xC2 0xA1 (2 bytes, 1 or 2 display columns depending on context).
   function Ambiguous_Char return String_Type is
   begin
      return To_String_Type ([Character'Val (16#C2#), Character'Val (16#A1#)]);
   end Ambiguous_Char;

   --  U+4E2D CJK UNIFIED IDEOGRAPH (中) — East_Asian_Width = Wide (2 columns).
   --  UTF-8: 0xE4 0xB8 0xAD
   function Cjk_Char return String_Type is
   begin
      return To_String_Type ([Character'Val (16#E4#), Character'Val (16#B8#), Character'Val (16#AD#)]);
   end Cjk_Char;

   --  U+6587 CJK UNIFIED IDEOGRAPH (文) — East_Asian_Width = Wide (2 columns).
   --  UTF-8: 0xE6 0x96 0x87
   function Cjk_Char_2 return String_Type is
   begin
      return To_String_Type ([Character'Val (16#E6#), Character'Val (16#96#), Character'Val (16#87#)]);
   end Cjk_Char_2;

   --  U+5B57 CJK UNIFIED IDEOGRAPH (字) — East_Asian_Width = Wide (2 columns).
   --  UTF-8: 0xE5 0xAD 0x97
   function Cjk_Char_3 return String_Type is
   begin
      return To_String_Type ([Character'Val (16#E5#), Character'Val (16#AD#), Character'Val (16#97#)]);
   end Cjk_Char_3;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-050)
   procedure Test_Width_Via_Umwi_Ascii_Column_Count (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-051)
   procedure Test_Ambiguous_Wide_False_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-051)
   procedure Test_Ambiguous_Wide_True_Two_Columns (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-051)
   procedure Test_Ambiguous_Wide_Flag_Affects_Break_Points (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-052)
   procedure Test_Cjk_Adjacent_Wide_Cluster_Break (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-052)
   procedure Test_Cjk_Fits_Without_Break (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-052)
   procedure Test_Cjk_Paragraph_Cluster_Driven_Wrap (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-053)
   procedure Test_Latin_Breaks_At_Whitespace_Only (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-053)
   procedure Test_Latin_No_Mid_Word_Break_Without_Hyphen (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-054)
   procedure Test_Mixed_Script_Does_Not_Crash (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-054)
   procedure Test_Mixed_Script_Output_Is_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Width_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Umwi Width Boundary Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Width_Test) is
   begin
      --  FUNC-REFLOW-050
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Width_Via_Umwi_Ascii_Column_Count'Access,
          AUnit.Format ("Width-050: ASCII column count via Umwi agrees with character count")));

      --  FUNC-REFLOW-051
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ambiguous_Wide_False_One_Column'Access,
          AUnit.Format ("Width-051: Ambiguous_Wide=False measures U+00A1 as 1 column")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ambiguous_Wide_True_Two_Columns'Access,
          AUnit.Format ("Width-051: Ambiguous_Wide=True measures U+00A1 as 2 columns")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Ambiguous_Wide_Flag_Affects_Break_Points'Access,
          AUnit.Format ("Width-051: Ambiguous_Wide flag produces different output on ambiguous input")));

      --  FUNC-REFLOW-052
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cjk_Adjacent_Wide_Cluster_Break'Access,
          AUnit.Format ("Width-052: CJK adjacent wide-cluster word is broken across lines at Width=4")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cjk_Fits_Without_Break'Access,
          AUnit.Format ("Width-052: CJK word fits on one line when total width <= budget")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Cjk_Paragraph_Cluster_Driven_Wrap'Access,
          AUnit.Format ("Width-052: 5-CJK paragraph wraps as 2+2/2+2/2 via cluster-driven width path")));

      --  FUNC-REFLOW-053
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Latin_Breaks_At_Whitespace_Only'Access,
          AUnit.Format ("Width-053: Latin text breaks at whitespace tokens only")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Latin_No_Mid_Word_Break_Without_Hyphen'Access,
          AUnit.Format ("Width-053: Latin word without hyphen is never split mid-word")));

      --  FUNC-REFLOW-054
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Mixed_Script_Does_Not_Crash'Access,
          AUnit.Format ("Width-054: mixed Latin+CJK input does not raise any exception")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Mixed_Script_Output_Is_Non_Empty'Access,
          AUnit.Format ("Width-054: mixed Latin+CJK input produces non-empty non-malformed output")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-050)
   procedure Test_Width_Via_Umwi_Ascii_Column_Count (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.1
      pragma Unreferenced (T);
      --  5 ASCII chars = 5 columns; Width=5 => fits on one line (no LF).
      Input    : constant String_Type := Make_String ("Hello");
      Opts     : constant Reflow.Wrap_Options := (Width => 5, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw      : constant String := To_Latin_1 (Result);
      Lf_Count : Natural := 0;
   begin
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert
        (Lf_Count = 0, "Width-050: 5-char ASCII at Width=5 must fit on one line (Umwi width = char count for ASCII)");
   end Test_Width_Via_Umwi_Ascii_Column_Count;

   --  @relation(FUNC-REFLOW-051)
   procedure Test_Ambiguous_Wide_False_One_Column (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.2
      pragma Unreferenced (T);
      --  U+00A1 (Ambiguous) + 4 ASCII = 5 cols when Ambiguous_Wide=False (narrow=1).
      --  Width=5 => fits on one line.
      Input    : constant String_Type := Ambiguous_Char & Make_String ("ABCD");
      Opts     : constant Reflow.Wrap_Options := (Width => 5, Ambiguous_Wide => False, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw      : constant String := To_Latin_1 (Result);
      Lf_Count : Natural := 0;
   begin
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert (Lf_Count = 0, "Width-051: U+00A1 + 4 ASCII at Width=5 with Ambiguous_Wide=False must fit (narrow=1 col)");
   end Test_Ambiguous_Wide_False_One_Column;

   --  @relation(FUNC-REFLOW-051)
   procedure Test_Ambiguous_Wide_True_Two_Columns (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.2
      pragma Unreferenced (T);
      --  U+00A1 (Ambiguous) + 4 ASCII = 6 cols when Ambiguous_Wide=True (wide=2).
      --  Width=5 => does NOT fit; a line break must appear.
      Input    : constant String_Type := Ambiguous_Char & Make_String ("ABCD");
      Opts     : constant Reflow.Wrap_Options := (Width => 5, Ambiguous_Wide => True, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw      : constant String := To_Latin_1 (Result);
      Lf_Count : Natural := 0;
   begin
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert (Lf_Count >= 1, "Width-051: U+00A1 + 4 ASCII at Width=5 with Ambiguous_Wide=True must wrap (wide=2 cols)");
   end Test_Ambiguous_Wide_True_Two_Columns;

   --  @relation(FUNC-REFLOW-051)
   procedure Test_Ambiguous_Wide_Flag_Affects_Break_Points (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.2
      pragma Unreferenced (T);
      --  Same input; different Ambiguous_Wide flag must produce DIFFERENT output.
      Input         : constant String_Type := Ambiguous_Char & Make_String ("ABCD");
      Opts_Narrow   : constant Reflow.Wrap_Options := (Width => 5, Ambiguous_Wide => False, others => <>);
      Opts_Wide     : constant Reflow.Wrap_Options := (Width => 5, Ambiguous_Wide => True, others => <>);
      Result_Narrow : constant String_Type := Reflow.Wrap (Input, Opts_Narrow);
      Result_Wide   : constant String_Type := Reflow.Wrap (Input, Opts_Wide);
   begin
      Assert
        (Result_Narrow /= Result_Wide,
         "Width-051: Ambiguous_Wide=False and =True must produce different output for U+00A1 input");
   end Test_Ambiguous_Wide_Flag_Affects_Break_Points;

   --  @relation(FUNC-REFLOW-052)
   procedure Test_Cjk_Adjacent_Wide_Cluster_Break (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.3
      pragma Unreferenced (T);
      --  Three CJK chars = 6 display cols, Width=4.
      --  v1 CJK break rule: break between adjacent wide clusters when needed.
      --  Line 1: 2 CJK chars (4 cols), Line 2: 1 CJK char (2 cols).
      Input    : constant String_Type := Cjk_Char & Cjk_Char_2 & Cjk_Char_3;
      Opts     : constant Reflow.Wrap_Options := (Width => 4, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw      : constant String := To_Latin_1 (Result);
      Lf_Count : Natural := 0;
   begin
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert (Lf_Count >= 1, "Width-052: 3 CJK chars (6 cols) at Width=4 must be broken across lines");
   end Test_Cjk_Adjacent_Wide_Cluster_Break;

   --  @relation(FUNC-REFLOW-052)
   procedure Test_Cjk_Fits_Without_Break (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.3
      pragma Unreferenced (T);
      --  Two CJK chars = 4 display cols, Width=4 => fits exactly on one line.
      Input    : constant String_Type := Cjk_Char & Cjk_Char_2;
      Opts     : constant Reflow.Wrap_Options := (Width => 4, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw      : constant String := To_Latin_1 (Result);
      Lf_Count : Natural := 0;
   begin
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert (Lf_Count = 0, "Width-052: 2 CJK chars (4 cols) at Width=4 must fit on one line (no break)");
   end Test_Cjk_Fits_Without_Break;

   --  @relation(FUNC-REFLOW-053)
   procedure Test_Latin_Breaks_At_Whitespace_Only (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.4
      pragma Unreferenced (T);
      --  "Hello World" at Width=7.
      --  "Hello" (5) fits line 1; "World" (5) goes to line 2.
      --  Break MUST occur at the whitespace, not mid-word.
      Input    : constant String_Type := Make_String ("Hello World");
      Opts     : constant Reflow.Wrap_Options := (Width => 7, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("Hello") & LF & Make_String ("World");
   begin
      Assert_Equal (Result, Expected, "Width-053: Latin text must break only at whitespace boundary");
   end Test_Latin_Breaks_At_Whitespace_Only;

   --  @relation(FUNC-REFLOW-053)
   procedure Test_Latin_No_Mid_Word_Break_Without_Hyphen (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.4
      pragma Unreferenced (T);
      --  "Supercalifragilistic" (20 chars) at Width=10, Long_Word_Policy=Overflow.
      --  A single long word must overflow its line rather than split mid-word.
      Input    : constant String_Type := Make_String ("Supercalifragilistic");
      Opts     : constant Reflow.Wrap_Options := (Width => 10, Long_Word_Policy => Reflow.Overflow, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw      : constant String := To_Latin_1 (Result);
      Lf_Count : Natural := 0;
   begin
      --  The word is alone; it overflows on ONE line only (no internal LF).
      for Ch of Raw loop
         if Ch = Character'Val (16#0A#) then
            Lf_Count := Lf_Count + 1;
         end if;
      end loop;
      Assert (Lf_Count = 0, "Width-053: single long Latin word with Overflow policy must not be split mid-word");
   end Test_Latin_No_Mid_Word_Break_Without_Hyphen;

   --  @relation(FUNC-REFLOW-054)
   procedure Test_Mixed_Script_Does_Not_Crash (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.5
      pragma Unreferenced (T);
      --  "Hello " + CJK_Char + " World" — Latin adjacent to CJK.
      Input  : constant String_Type := Make_String ("Hello ") & Cjk_Char & Make_String (" World");
      Opts   : constant Reflow.Wrap_Options := (Width => 8, others => <>);
      Result : constant String_Type := Reflow.Wrap (Input, Opts);
      pragma Unreferenced (Result);
   begin
      --  Reaching here without exception satisfies the requirement.
      Assert (True, "Width-054: mixed Latin+CJK must not raise any exception");
   end Test_Mixed_Script_Does_Not_Crash;

   --  @relation(FUNC-REFLOW-054)
   procedure Test_Mixed_Script_Output_Is_Non_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.5
      pragma Unreferenced (T);
      --  Mixed input must produce non-empty output (no loss of all content).
      Input  : constant String_Type := Make_String ("Hello ") & Cjk_Char & Make_String (" World");
      Opts   : constant Reflow.Wrap_Options := (Width => 8, others => <>);
      Result : constant String_Type := Reflow.Wrap (Input, Opts);
   begin
      Assert (Result /= Empty_String, "Width-054: mixed Latin+CJK input must produce non-empty output");
   end Test_Mixed_Script_Output_Is_Non_Empty;

   --  @relation(FUNC-REFLOW-052)
   procedure Test_Cjk_Paragraph_Cluster_Driven_Wrap (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_37_reflow_width.3
      pragma Unreferenced (T);
      --  Phase D8: exercise the cluster-driven width path across many wide
      --  clusters in a row.  Each CJK character tokenises as its own Tk_Word
      --  (the tokeniser splits at every wide cluster boundary), so 5 CJK chars
      --  at Width=4 must wrap as 2+2 / 2+2 / 2 — three lines.
      --
      --  Greedy fit trace at Avail=4:
      --    * 中 (W=2)         line_width 0 -> 2
      --    * 文 (W=2)         line_width 2 -> 4  (fits exactly)
      --    * 字 (W=2)         4+2 = 6 > 4 -> Break_Line, line2 = "字"
      --    * 中 (W=2)         2+2 = 4   -> line2 = "字中"
      --    * 文 (W=2)         4+2 = 6 > 4 -> Break_Line, line3 = "文"
      --
      --  Verifies that Visible_Width correctly sums wide-cluster widths via
      --  Umwi.Clusters across the entire greedy-fit accumulator.
      Input    : constant String_Type := Cjk_Char & Cjk_Char_2 & Cjk_Char_3 & Cjk_Char & Cjk_Char_2;
      Opts     : constant Reflow.Wrap_Options := (Width => 4, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Cjk_Char & Cjk_Char_2 & LF & Cjk_Char_3 & Cjk_Char & LF & Cjk_Char_2;
   begin
      Assert_Equal
        (Result, Expected, "Width-052: 5 CJK chars at Width=4 must wrap as 2+2/2+2/2 via cluster-driven width path");
   end Test_Cjk_Paragraph_Cluster_Driven_Wrap;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Width_Test_Access := new Width_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Width_Tests;
