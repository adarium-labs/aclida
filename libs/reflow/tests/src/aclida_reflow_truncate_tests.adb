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
with AUnit.Assertions;          use AUnit.Assertions;
with String_Types;              use String_Types;
with Aclida.Reflow;
with Aclida_Reflow_Test_Support; use Aclida_Reflow_Test_Support;

package body Aclida_Reflow_Truncate_Tests is

   use type String_Types.String_Type;

   --  Disambiguate "&" from Ada.Strings.Unbounded."&" which is also visible.
   function "&" (L, R : String_Types.String_Type) return String_Types.String_Type
     renames String_Types."&";

   package Reflow renames Aclida.Reflow;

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
        (T, (Test_Truncate_Text_Fits_Unchanged'Access,
             AUnit.Format ("Truncate: text shorter than width returned unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Exact_Width_Unchanged'Access,
             AUnit.Format ("Truncate: text exactly equal to width returned unchanged")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Width_One_Does_Not_Raise'Access,
             AUnit.Format ("Truncate: Width=1 does not raise")));

      --  FUNC-REFLOW-033
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Default_Ellipsis'Access,
             AUnit.Format ("Truncate: default ellipsis U+2026 appended on truncation")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Custom_Ellipsis'Access,
             AUnit.Format ("Truncate: custom ellipsis string appended on truncation")));

      --  FUNC-REFLOW-032
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Ellipsis_Larger_Than_Width'Access,
             AUnit.Format ("Truncate: ellipsis wider than Width returns longest fitting prefix of ellipsis")));

      --  FUNC-REFLOW-034
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Empty_Input'Access,
             AUnit.Format ("Truncate: empty input returns empty output")));

      --  FUNC-REFLOW-031
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Truncate_Cut_Inside_Styled_Text'Access,
             AUnit.Format ("Truncate: cut inside active style emits ESC[0m after ellipsis")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Text_Fits_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Input  : constant String_Type := Make_String ("Hello");
      Result : constant String_Type := Reflow.Truncate (Input, 80);
   begin
      Assert_Equal (Result, Input, "Truncate: text with visible width < Width must be returned unchanged");
   end Test_Truncate_Text_Fits_Unchanged;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Exact_Width_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  "Hello" is 5 visible columns; Width => 5 => returned unchanged.
      Input  : constant String_Type := Make_String ("Hello");
      Result : constant String_Type := Reflow.Truncate (Input, 5);
   begin
      Assert_Equal (Result, Input,
                    "Truncate: text with visible width = Width must be returned unchanged");
   end Test_Truncate_Exact_Width_Unchanged;

   --  @relation(FUNC-REFLOW-033)
   procedure Test_Truncate_Default_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  "Hello" (5 cols) truncated to Width => 4: keep "Hel" + U+2026 (1 col) = 4.
      --  U+2026 encoded as UTF-8: 0xE2 0x80 0xA6.
      Input    : constant String_Type := Make_String ("Hello");
      Result   : constant String_Type := Reflow.Truncate (Input, 4);
      Expected : constant String_Type :=
        Make_String ("Hel") & Reflow.Default_Ellipsis;
   begin
      Assert_Equal (Result, Expected,
                    "Truncate: truncated text must end with default ellipsis U+2026");
   end Test_Truncate_Default_Ellipsis;

   --  @relation(FUNC-REFLOW-033)
   procedure Test_Truncate_Custom_Ellipsis (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  "Hello" (5 cols) truncated to Width => 4 with "..." (3 cols) => "H..."
      Input    : constant String_Type := Make_String ("Hello");
      Ellipsis : constant String_Type := Make_String ("...");
      Result   : constant String_Type := Reflow.Truncate (Input, 4, Ellipsis);
      Expected : constant String_Type := Make_String ("H") & Ellipsis;
   begin
      Assert_Equal (Result, Expected,
                    "Truncate: truncated text must end with the custom ellipsis");
   end Test_Truncate_Custom_Ellipsis;

   --  @relation(FUNC-REFLOW-032)
   procedure Test_Truncate_Ellipsis_Larger_Than_Width (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Width => 2, Ellipsis = "..." (3 cols) — ellipsis does not fit.
      --  Per spec: return longest visible-width prefix of ellipsis that fits = ".."
      Input    : constant String_Type := Make_String ("Hello");
      Ellipsis : constant String_Type := Make_String ("...");
      Result   : constant String_Type := Reflow.Truncate (Input, 2, Ellipsis);
      Expected : constant String_Type := Make_String ("..");
   begin
      Assert_Equal (Result, Expected,
                    "Truncate: when ellipsis exceeds Width, return longest fitting prefix of ellipsis");
   end Test_Truncate_Ellipsis_Larger_Than_Width;

   --  @relation(FUNC-REFLOW-034)
   procedure Test_Truncate_Empty_Input (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Result : constant String_Type := Reflow.Truncate (Empty_String, 80);
   begin
      Assert_Equal (Result, Empty_String,
                    "Truncate: empty input must return empty output regardless of Width");
   end Test_Truncate_Empty_Input;

   --  @relation(FUNC-REFLOW-030)
   procedure Test_Truncate_Width_One_Does_Not_Raise (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      Input  : constant String_Type := Make_String ("Hi");
      Result : constant String_Type := Reflow.Truncate (Input, 1);
   begin
      Assert (True, "Truncate with Width=1 must not raise");
      pragma Unreferenced (Result);
   end Test_Truncate_Width_One_Does_Not_Raise;

   --  @relation(FUNC-REFLOW-031)
   procedure Test_Truncate_Cut_Inside_Styled_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      pragma Unreferenced (T);
      --  Per tech-spec §11.11: "\x1b[31mABCDEFGHIJ\x1b[0m" truncated to Width=5
      --  with default ellipsis produces "\x1b[31mABCD…\x1b[0m".
      --  ESC [ 3 1 m = SGR red; the cut falls inside the styled region.
      --  After the ellipsis the active-style stack is non-empty → emit ESC[0m.
      Sgr_Red : constant String_Type :=
        ESC & Make_String ("[31m");
      Input : constant String_Type :=
        Sgr_Red & Make_String ("ABCDEFGHIJ") & RESET_SEQ;
      --  "ABCD" (4 cols) + ellipsis (1 col) = 5 cols.
      Expected : constant String_Type :=
        Sgr_Red & Make_String ("ABCD") & Reflow.Default_Ellipsis & RESET_SEQ;
      Result : constant String_Type :=
        Reflow.Truncate (Input, 5);
   begin
      Assert_Equal (Result, Expected,
                    "Truncate: cut inside active style must append ellipsis then ESC[0m");
   end Test_Truncate_Cut_Inside_Styled_Text;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Truncate_Test_Access                := new Truncate_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Reflow_Truncate_Tests;
