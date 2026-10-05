-------------------------------------------------------------------------------
--  Aclida.Reflow Tab Expansion Tests — Body
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-REFLOW-060) @relation(FUNC-REFLOW-061) @relation(FUNC-REFLOW-062)

with AUnit.Test_Cases;
with AUnit.Assertions;           use AUnit.Assertions;
with String_Types;               use String_Types;
with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Tabs_Tests is

   use type String_Types.String_Type;

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.
   function "&" (L, R : String_Types.String_Type) return String_Types.String_Type renames String_Types."&";

   package Reflow renames Aclida.Reflow;

   --  TAB byte constant (U+0009)
   TAB : constant String_Type := To_String_Type ([1 => Character'Val (16#09#)]);

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Tabs_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Tabs_Test_Access is access all Tabs_Test;

   overriding
   function Name (T : Tabs_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Tabs_Test);

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   --  Count the number of U+0009 (TAB) bytes in a String.
   function Count_Tabs (S : String) return Natural is
      N : Natural := 0;
   begin
      for Ch of S loop
         if Ch = Character'Val (16#09#) then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count_Tabs;

   --  Count the number of U+0020 (SPACE) bytes in a String.
   function Count_Spaces (S : String) return Natural is
      N : Natural := 0;
   begin
      for Ch of S loop
         if Ch = ' ' then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count_Spaces;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_At_Column_Zero_Expands_To_Tab_Width_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_At_Mid_Column_Expands_To_Correct_Padding (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_Width_Four_At_Column_Zero (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_Width_Four_At_Column_Three (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-061)
   procedure Test_No_Tab_Byte_In_Output (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-061)
   procedure Test_Multiple_Tabs_All_Removed_From_Output (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-062)
   procedure Test_Tab_Width_Default_Is_Eight (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-062)
   procedure Test_Tab_Width_One_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-REFLOW-062)
   procedure Test_Tab_Width_Large_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Tabs_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Reflow Tab Expansion Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Tabs_Test) is
   begin
      --  FUNC-REFLOW-060
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_At_Column_Zero_Expands_To_Tab_Width_Spaces'Access,
          AUnit.Format ("Tabs-060: tab at column 0 with Tab_Width=8 expands to 8 spaces")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_At_Mid_Column_Expands_To_Correct_Padding'Access,
          AUnit.Format ("Tabs-060: tab at column 3 with Tab_Width=8 expands to 5 spaces")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_Width_Four_At_Column_Zero'Access,
          AUnit.Format ("Tabs-060: tab at column 0 with Tab_Width=4 expands to 4 spaces")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_Width_Four_At_Column_Three'Access,
          AUnit.Format ("Tabs-060: tab at column 3 with Tab_Width=4 expands to 1 space")));

      --  FUNC-REFLOW-061
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_No_Tab_Byte_In_Output'Access, AUnit.Format ("Tabs-061: output must contain no U+0009 byte after Wrap")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Multiple_Tabs_All_Removed_From_Output'Access,
          AUnit.Format ("Tabs-061: multiple tabs in input are all removed from output")));

      --  FUNC-REFLOW-062
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_Width_Default_Is_Eight'Access,
          AUnit.Format ("Tabs-062: default Tab_Width=8 (tab at col 0 produces 8 spaces)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_Width_One_Accepted'Access,
          AUnit.Format ("Tabs-062: Tab_Width=1 is a valid Positive value and must be accepted")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Tab_Width_Large_Accepted'Access,
          AUnit.Format ("Tabs-062: Tab_Width=100 is a valid Positive value and must be accepted")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_At_Column_Zero_Expands_To_Tab_Width_Spaces (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.1
      pragma Unreferenced (T);
      --  Input: TAB only (col 0, Tab_Width=8 default) => 8 spaces.
      --  Width=80 so wrapping never triggers.
      Input    : constant String_Type := TAB;
      Opts     : constant Reflow.Wrap_Options := (Width => 80, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("        ");  --  8 spaces
   begin
      Assert_Equal (Result, Expected, "Tabs-060: TAB at col 0, Tab_Width=8 must produce exactly 8 spaces");
   end Test_Tab_At_Column_Zero_Expands_To_Tab_Width_Spaces;

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_At_Mid_Column_Expands_To_Correct_Padding (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.1
      pragma Unreferenced (T);
      --  "ABC" (3 chars = col 3) then TAB with Tab_Width=8.
      --  Next tab stop = 8 => 8 - (3 mod 8) = 5 spaces.
      Input    : constant String_Type := Make_String ("ABC") & TAB;
      Opts     : constant Reflow.Wrap_Options := (Width => 80, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      --  Expected: "ABC" + 5 spaces = "ABC     "
      Expected : constant String_Type := Make_String ("ABC     ");  --  3 + 5 spaces
   begin
      Assert_Equal (Result, Expected, "Tabs-060: TAB at col 3, Tab_Width=8 must produce 5 spaces (col 3 -> col 8)");
   end Test_Tab_At_Mid_Column_Expands_To_Correct_Padding;

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_Width_Four_At_Column_Zero (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.1
      pragma Unreferenced (T);
      --  TAB at col 0 with Tab_Width=4 => 4 spaces.
      Input    : constant String_Type := TAB;
      Opts     : constant Reflow.Wrap_Options := (Width => 80, Tab_Width => 4, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("    ");  --  4 spaces
   begin
      Assert_Equal (Result, Expected, "Tabs-060: TAB at col 0, Tab_Width=4 must produce exactly 4 spaces");
   end Test_Tab_Width_Four_At_Column_Zero;

   --  @relation(FUNC-REFLOW-060)
   procedure Test_Tab_Width_Four_At_Column_Three (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.1
      pragma Unreferenced (T);
      --  "ABC" (col 3) + TAB with Tab_Width=4.
      --  Next stop at 4 => 4 - (3 mod 4) = 1 space.
      Input    : constant String_Type := Make_String ("ABC") & TAB;
      Opts     : constant Reflow.Wrap_Options := (Width => 80, Tab_Width => 4, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String ("ABC ");  --  3 chars + 1 space
   begin
      Assert_Equal (Result, Expected, "Tabs-060: TAB at col 3, Tab_Width=4 must produce 1 space (col 3 -> col 4)");
   end Test_Tab_Width_Four_At_Column_Three;

   --  @relation(FUNC-REFLOW-061)
   procedure Test_No_Tab_Byte_In_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.2
      pragma Unreferenced (T);
      --  Any input with a TAB must produce output with zero TAB bytes.
      Input  : constant String_Type := Make_String ("A") & TAB & Make_String ("B");
      Opts   : constant Reflow.Wrap_Options := (Width => 80, others => <>);
      Result : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw    : constant String := To_Latin_1 (Result);
   begin
      Assert (Count_Tabs (Raw) = 0, "Tabs-061: output of Wrap must contain no U+0009 tab bytes");
   end Test_No_Tab_Byte_In_Output;

   --  @relation(FUNC-REFLOW-061)
   procedure Test_Multiple_Tabs_All_Removed_From_Output (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.2
      pragma Unreferenced (T);
      --  Input with three TABs must produce output with zero TABs.
      Input  : constant String_Type := TAB & Make_String ("A") & TAB & Make_String ("B") & TAB;
      Opts   : constant Reflow.Wrap_Options := (Width => 80, others => <>);
      Result : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw    : constant String := To_Latin_1 (Result);
   begin
      Assert (Count_Tabs (Raw) = 0, "Tabs-061: all tab bytes must be removed from output (expanded to spaces)");
   end Test_Multiple_Tabs_All_Removed_From_Output;

   --  @relation(FUNC-REFLOW-062)
   procedure Test_Tab_Width_Default_Is_Eight (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.3
      pragma Unreferenced (T);
      --  Wrap with Default_Wrap_Options (Tab_Width=8 default).
      --  TAB at col 0 should produce 8 spaces — same as explicit Tab_Width=8.
      Input      : constant String_Type := TAB;
      Result_Def : constant String_Type := Reflow.Wrap (Input, Reflow.Default_Wrap_Options);
      Opts_8     : constant Reflow.Wrap_Options := (Width => 80, Tab_Width => 8, others => <>);
      Result_8   : constant String_Type := Reflow.Wrap (Input, Opts_8);
      Raw_Def    : constant String := To_Latin_1 (Result_Def);
   begin
      --  Both must have exactly 8 spaces and no tabs.
      Assert (Count_Tabs (Raw_Def) = 0, "Tabs-062: default Tab_Width=8 must not emit any tab bytes");
      Assert (Count_Spaces (Raw_Def) = 8, "Tabs-062: default Tab_Width=8 must emit exactly 8 spaces for TAB at col 0");
      Assert_Equal
        (Result_Def, Result_8, "Tabs-062: default Wrap_Options and explicit Tab_Width=8 must produce identical output");
   end Test_Tab_Width_Default_Is_Eight;

   --  @relation(FUNC-REFLOW-062)
   procedure Test_Tab_Width_One_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.3
      pragma Unreferenced (T);
      --  Tab_Width=1 is the minimum Positive; TAB at col 0 => 1 space.
      Input    : constant String_Type := TAB;
      Opts     : constant Reflow.Wrap_Options := (Width => 80, Tab_Width => 1, others => <>);
      Result   : constant String_Type := Reflow.Wrap (Input, Opts);
      Expected : constant String_Type := Make_String (" ");  --  1 space
   begin
      Assert_Equal (Result, Expected, "Tabs-062: Tab_Width=1 (minimum Positive) must be accepted; TAB -> 1 space");
   end Test_Tab_Width_One_Accepted;

   --  @relation(FUNC-REFLOW-062)
   procedure Test_Tab_Width_Large_Accepted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_38_reflow_tabs.3
      pragma Unreferenced (T);
      --  Tab_Width=100 is a valid Positive value; must not raise.
      --  TAB at col 0 => 100 spaces.
      Input  : constant String_Type := TAB;
      Opts   : constant Reflow.Wrap_Options := (Width => 200, Tab_Width => 100, others => <>);
      Result : constant String_Type := Reflow.Wrap (Input, Opts);
      Raw    : constant String := To_Latin_1 (Result);
   begin
      Assert (Count_Tabs (Raw) = 0, "Tabs-062: Tab_Width=100 must produce no tab bytes in output");
      Assert (Count_Spaces (Raw) = 100, "Tabs-062: Tab_Width=100 must produce exactly 100 spaces for TAB at col 0");
   end Test_Tab_Width_Large_Accepted;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Tabs_Test_Access := new Tabs_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Tabs_Tests;
