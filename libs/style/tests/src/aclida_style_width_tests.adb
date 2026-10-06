-------------------------------------------------------------------------------
--  Aclida.Style Visible Width Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-050) @relation(FUNC-STYLE-051) @relation(FUNC-STYLE-052)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Umwi;
with Termicap.Capabilities;
with Termicap.Color;
with Aclida_Style_Test_Support;
with Aclida.Style;

package body Aclida_Style_Width_Tests is

   package Style renames Aclida.Style;
   use type String_Types.String_Type;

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
   --  Helpers
   ---------------------------------------------------------------------------

   ESC : constant Character := Character'Val (16#1B#);

   function S (Raw : String) return String_Type is
   begin
      return To_String_Type (Raw);
   end S;

   --  Terminal capabilities with True_Color (used for render-equivalence tests).
   function Make_True_Color_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return Aclida_Style_Test_Support.Make_Caps (Termicap.Color.True_Color);
   end Make_True_Color_Caps;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  FUNC-STYLE-050
   procedure Test_Width_ASCII_Plain (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Ignores_SGR (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Ignores_OSC (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Wide_Chars (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Width_Default_Config_Param (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-051
   procedure Test_Width_Accepts_Umwi_Config (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  FUNC-STYLE-052
   procedure Test_Render_Width_Equals_Plain_Width_Bold (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Width_Equals_Plain_Width_Colored (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Width_Equals_Plain_Width_No_Caps (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Width_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Visible Width Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Width_Test) is
   begin
      --  FUNC-STYLE-050
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Width_ASCII_Plain'Access, AUnit.Format ("Visible_Width: ASCII plain text returns character count")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Width_Empty_String'Access, AUnit.Format ("Visible_Width: empty string returns 0")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Width_Ignores_SGR'Access, AUnit.Format ("Visible_Width: SGR sequences are ignored in width")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Width_Ignores_OSC'Access, AUnit.Format ("Visible_Width: OSC sequences are ignored in width")));
      AUnit.Test_Cases.Add_Routine
        (T, (Test_Width_Wide_Chars'Access, AUnit.Format ("Visible_Width: CJK wide chars count as 2 columns each")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Width_Default_Config_Param'Access,
          AUnit.Format ("Visible_Width: explicit Umwi.Default equals omitted default")));

      --  FUNC-STYLE-051
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Width_Accepts_Umwi_Config'Access,
          AUnit.Format ("Visible_Width: accepts Umwi.Configuration type from umwi crate")));

      --  FUNC-STYLE-052
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Width_Equals_Plain_Width_Bold'Access,
          AUnit.Format ("Render-equivalence: Bold render width = plain text width")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Width_Equals_Plain_Width_Colored'Access,
          AUnit.Format ("Render-equivalence: Colored render width = plain text width")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Width_Equals_Plain_Width_No_Caps'Access,
          AUnit.Format ("Render-equivalence: holds when Color=None (no SGR emitted)")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-050)
   procedure Test_Width_ASCII_Plain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.1
      pragma Unreferenced (T);
      Input : constant String_Type := S ("Hello");
      Width : constant Natural := Style.Visible_Width (Input);
   begin
      Assert (Width = 5, "Visible_Width of ""Hello"" must be 5");
   end Test_Width_ASCII_Plain;

   --  @relation(FUNC-STYLE-050)
   procedure Test_Width_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.1
      pragma Unreferenced (T);
      Input : constant String_Type := S ("");
      Width : constant Natural := Style.Visible_Width (Input);
   begin
      Assert (Width = 0, "Visible_Width of empty string must be 0");
   end Test_Width_Empty_String;

   --  @relation(FUNC-STYLE-050)
   procedure Test_Width_Ignores_SGR (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.1
      pragma Unreferenced (T);
      --  "Hi" wrapped in SGR Bold / Reset — visible width is still 2.
      Input : constant String_Type := S (ESC & "[1mHi" & ESC & "[0m");
      Width : constant Natural := Style.Visible_Width (Input);
   begin
      Assert (Width = 2, "Visible_Width must ignore SGR sequences; ""Hi"" with SGR => 2");
   end Test_Width_Ignores_SGR;

   --  @relation(FUNC-STYLE-050)
   procedure Test_Width_Ignores_OSC (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.1
      pragma Unreferenced (T);
      --  OSC 8 hyperlink wrapping "ok" — visible width is 2.
      BEL   : constant Character := Character'Val (16#07#);
      Input : constant String_Type := S (ESC & "]8;;https://x.com" & BEL & "ok" & ESC & "]8;;" & BEL);
      Width : constant Natural := Style.Visible_Width (Input);
   begin
      Assert (Width = 2, "Visible_Width must ignore OSC 8 hyperlink sequences; label ""ok"" => 2");
   end Test_Width_Ignores_OSC;

   --  @relation(FUNC-STYLE-050)
   procedure Test_Width_Wide_Chars (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.1
      pragma Unreferenced (T);
      --  U+4E2D (中) and U+6587 (文) are CJK wide characters — 2 columns each.
      --  UTF-8: 中 = E4 B8 AD, 文 = E6 96 87
      --  Decoded through From_UTF_8 so that the String_Type holds the two code
      --  points on every backend (To_String_Type reads the bytes as Latin-1 on
      --  the wide backends).
      CJK_1   : constant String := [Character'Val (16#E4#), Character'Val (16#B8#), Character'Val (16#AD#)];
      CJK_2   : constant String := [Character'Val (16#E6#), Character'Val (16#96#), Character'Val (16#87#)];
      Decoded : constant UTF_8_Decode_Result := From_UTF_8 (CJK_1 & CJK_2);
   begin
      Assert (Is_Ok (Decoded), "CJK UTF-8 input must decode on every backend");
      Assert
        (Style.Visible_Width (Get_Value (Decoded)) = 4,
         "Visible_Width of two CJK wide chars must be 4 (2 columns each)");
   end Test_Width_Wide_Chars;

   --  @relation(FUNC-STYLE-050)
   procedure Test_Width_Default_Config_Param (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.1
      pragma Unreferenced (T);
      Input    : constant String_Type := S ("ABC");
      Default  : constant Natural := Style.Visible_Width (Input);
      Explicit : constant Natural := Style.Visible_Width (Input, Umwi.Default);
   begin
      Assert (Default = Explicit, "Visible_Width with explicit Umwi.Default must equal call with omitted default");
   end Test_Width_Default_Config_Param;

   --  @relation(FUNC-STYLE-051)
   procedure Test_Width_Accepts_Umwi_Config (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.2
      pragma Unreferenced (T);
      --  Structural test: Umwi.Configuration is accepted as Width_Config parameter.
      --  Use the Wide context configuration from umwi.Defaults.
      Config : constant Umwi.Configuration := Umwi.Defaults.Strict;
      Input  : constant String_Type := S ("ABC");
      Width  : constant Natural := Style.Visible_Width (Input, Config);
   begin
      Assert (Width = 3, "Visible_Width with explicit Umwi.Configuration must compile and return 3 for ABC");
   end Test_Width_Accepts_Umwi_Config;

   --  @relation(FUNC-STYLE-052)
   procedure Test_Render_Width_Equals_Plain_Width_Bold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.3
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      St       : constant Style.Style_Type := Style.New_Style.With_Bold;
      Text     : constant String_Type := S ("Hello");
      Rendered : constant String_Type := Style.Render (St, Text, Caps);
   begin
      Assert
        (Style.Visible_Width (Rendered) = Style.Visible_Width (Text),
         "Render-equivalence: Bold render visible width must equal plain text width");
   end Test_Render_Width_Equals_Plain_Width_Bold;

   --  @relation(FUNC-STYLE-052)
   procedure Test_Render_Width_Equals_Plain_Width_Colored (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.3
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      St       : constant Style.Style_Type := Style.New_Style.With_Foreground (Style.Red).With_Bold.With_Italic;
      Text     : constant String_Type := S ("Ada");
      Rendered : constant String_Type := Style.Render (St, Text, Caps);
   begin
      Assert
        (Style.Visible_Width (Rendered) = Style.Visible_Width (Text),
         "Render-equivalence: Colored + Bold + Italic render width must equal plain width");
   end Test_Render_Width_Equals_Plain_Width_Colored;

   --  @relation(FUNC-STYLE-052)
   procedure Test_Render_Width_Equals_Plain_Width_No_Caps (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_29_style_width.3
      pragma Unreferenced (T);
      --  Color=None caps — Render returns plain text (no SGR). Invariant trivially holds.
      No_Caps  : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Style_Test_Support.Make_Caps (Termicap.Color.None);
      St       : constant Style.Style_Type := Style.New_Style.With_Bold;
      Text     : constant String_Type := S ("test");
      Rendered : constant String_Type := Style.Render (St, Text, No_Caps);
   begin
      Assert
        (Style.Visible_Width (Rendered) = Style.Visible_Width (Text),
         "Render-equivalence: Color=None render width must equal plain width");
   end Test_Render_Width_Equals_Plain_Width_No_Caps;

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

end Aclida_Style_Width_Tests;
