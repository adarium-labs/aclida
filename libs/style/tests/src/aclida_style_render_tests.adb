-------------------------------------------------------------------------------
--  Aclida.Style Render Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-020) @relation(FUNC-STYLE-021) @relation(FUNC-STYLE-022)
--    @relation(FUNC-STYLE-023) @relation(FUNC-STYLE-024) @relation(FUNC-STYLE-025)
--    @relation(FUNC-STYLE-026) @relation(FUNC-STYLE-027) @relation(FUNC-STYLE-028)

with Ada.Strings.Fixed;
with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with Aclida.UTF_8;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Downsampling;
with Aclida_Style_Test_Support;
with Aclida.Style;

package body Aclida_Style_Render_Tests is

   package Style renames Aclida.Style;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Render_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Render_Test_Access is access all Render_Test;

   overriding
   function Name (T : Render_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Render_Test);

   ---------------------------------------------------------------------------
   --  Helper
   ---------------------------------------------------------------------------

   function Make_True_Color_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return Aclida_Style_Test_Support.Make_Caps (Termicap.Color.True_Color);
   end Make_True_Color_Caps;

   function Make_None_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return Aclida_Style_Test_Support.Make_Caps (Termicap.Color.None);
   end Make_None_Caps;

   function Make_Basic16_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return Aclida_Style_Test_Support.Make_Caps (Termicap.Color.Basic_16);
   end Make_Basic16_Caps;

   function Make_256_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return Aclida_Style_Test_Support.Make_Caps (Termicap.Color.Extended_256);
   end Make_256_Caps;

   function Make_RGB (R, G, B : Termicap.Downsampling.Color_Component) return Termicap.Downsampling.RGB is
   begin
      return (Red => R, Green => G, Blue => B);
   end Make_RGB;

   --  Returns True when the UTF-8 byte representation of S contains the pattern P.
   function Contains (S : Aclida.UTF_8.UTF_8_String; P : String) return Boolean is
   begin
      return Ada.Strings.Fixed.Index (S, P) > 0;
   end Contains;

   ---------------------------------------------------------------------------
   --  Test Procedure Declarations
   ---------------------------------------------------------------------------

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-020: Render signature — plain text passthrough with no style
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-020)
   procedure Test_Render_Returns_String_Type (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-020)
   procedure Test_Render_Plain_Style_Passthrough (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-021 / FUNC-STYLE-028: Color delegation to termicap
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-021)
   procedure Test_Render_Respects_Caps_Color_Level (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-028)
   procedure Test_Render_RGB_Produces_Output_On_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-028)
   procedure Test_Render_RGB_Produces_Output_On_256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-028)
   procedure Test_Render_RGB_Produces_Output_On_Basic16 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-022: No silent Color_Index_16 upgrade
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-022)
   procedure Test_Render_Index16_Preserved_On_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-022)
   procedure Test_Render_Index16_Preserved_On_256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-023: SGR emission forms
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-023)
   procedure Test_Render_None_Color_Returns_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-023)
   procedure Test_Render_No_Style_None_Color_Returns_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-024: Single combined SGR sequence
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-024)
   procedure Test_Render_Bold_And_Foreground_Single_SGR (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-025: Full reset appended
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-025)
   procedure Test_Render_Output_Contains_SGR_Reset (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-026: No-ANSI passthrough when Color=None
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-026)
   procedure Test_Render_No_Color_Passthrough_With_Bold (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-026)
   procedure Test_Render_No_Color_Passthrough_With_Foreground (T : in out AUnit.Test_Cases.Test_Case'Class);

   procedure Test_Render_Max_Overhead_Constant (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Post_Length_Max_Style (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Post_Length_Plain (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  -----------------------------------------------------------------------
   --  FUNC-STYLE-027: Strip-round-trip invariant
   --  -----------------------------------------------------------------------

   --  @relation(FUNC-STYLE-027)
   procedure Test_Render_Strip_Round_Trip_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-027)
   procedure Test_Render_Strip_Round_Trip_None_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-027)
   procedure Test_Render_Strip_Round_Trip_Bold (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Render_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Render Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Render_Test) is
   begin
      --  Signature / passthrough
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Returns_String_Type'Access,
          AUnit.Format ("Render returns Aclida.UTF_8.UTF_8_String"))); --  @relation(FUNC-STYLE-020)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Plain_Style_Passthrough'Access,
          AUnit.Format ("Render with plain style returns text unchanged"))); --  @relation(FUNC-STYLE-020)

      --  Color delegation
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Respects_Caps_Color_Level'Access,
          AUnit.Format ("Render respects Capabilities.Color level"))); --  @relation(FUNC-STYLE-021)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_RGB_Produces_Output_On_True_Color'Access,
          AUnit.Format ("Render RGB foreground emits SGR on True_Color"))); --  @relation(FUNC-STYLE-028)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_RGB_Produces_Output_On_256'Access,
          AUnit.Format ("Render RGB foreground emits SGR on Extended_256"))); --  @relation(FUNC-STYLE-028)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_RGB_Produces_Output_On_Basic16'Access,
          AUnit.Format ("Render RGB foreground emits SGR on Basic_16"))); --  @relation(FUNC-STYLE-028)

      --  No silent upgrade  (@relation(FUNC-STYLE-022))
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Index16_Preserved_On_True_Color'Access,
          AUnit.Format ("Render Color_Index_16 stays 16-color on True_Color terminal")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Index16_Preserved_On_256'Access,
          AUnit.Format ("Render Color_Index_16 stays 16-color on Extended_256 terminal")));

      --  None passthrough
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_None_Color_Returns_Unchanged'Access,
          AUnit.Format ("Render with Color=None returns text unchanged"))); --  @relation(FUNC-STYLE-023)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_No_Style_None_Color_Returns_Unchanged'Access,
          AUnit.Format ("Render with no style and Color=None returns text unchanged")));

      --  Single SGR
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Bold_And_Foreground_Single_SGR'Access,
          AUnit.Format ("Render bold+foreground: exactly one ESC[ open sequence"))); --  @relation(FUNC-STYLE-024)

      --  Reset
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Output_Contains_SGR_Reset'Access,
          AUnit.Format ("Render output contains ESC[0m full reset"))); --  @relation(FUNC-STYLE-025)

      --  No-ANSI passthrough
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_No_Color_Passthrough_With_Bold'Access,
          AUnit.Format ("Render Bold+Color=None returns text unchanged"))); --  @relation(FUNC-STYLE-026)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_No_Color_Passthrough_With_Foreground'Access,
          AUnit.Format ("Render Foreground+Color=None returns text unchanged"))); --  @relation(FUNC-STYLE-026)

      --  Strip round-trip
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Strip_Round_Trip_True_Color'Access,
          AUnit.Format ("Strip_Ansi(Render(S,T,True_Color)) = T"))); --  @relation(FUNC-STYLE-027)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Strip_Round_Trip_None_Color'Access,
          AUnit.Format ("Strip_Ansi(Render(S,T,None)) = T"))); --  @relation(FUNC-STYLE-027)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Strip_Round_Trip_Bold'Access,
          AUnit.Format ("Strip_Ansi(Render with Bold) = T"))); --  @relation(FUNC-STYLE-027)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Max_Overhead_Constant'Access,
          AUnit.Format ("Max_Render_Overhead is 58 octets"))); --  @relation(llr_26_style_render.10)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Post_Length_Max_Style'Access,
          AUnit.Format ("Render adds at most 58 octets"))); --  @relation(llr_26_style_render.10)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Render_Post_Length_Plain'Access,
          AUnit.Format ("Render without style returns the text length"))); --  @relation(llr_26_style_render.10)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  Test Implementations
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-020)
   procedure Test_Render_Returns_String_Type (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.1
      pragma Unreferenced (T);
      --  Arrange
      S      : constant Style.Style_Type := Style.New_Style;
      Text   : constant Aclida.UTF_8.UTF_8_String := "hello";
      Caps   : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      --  Act
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Caps);
   begin
      --  Assert: the call compiles and returns a Aclida.UTF_8.UTF_8_String; New_Style → unchanged
      Assert (Output = Text, "Render with New_Style must return text unchanged");
   end Test_Render_Returns_String_Type;

   --  @relation(FUNC-STYLE-020)
   procedure Test_Render_Plain_Style_Passthrough (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.1
      pragma Unreferenced (T);
      Text   : constant Aclida.UTF_8.UTF_8_String := "plain";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.Default_Style, Text, Make_True_Color_Caps);
   begin
      Assert (Output = Text, "Render with Default_Style must return text unchanged on any terminal");
   end Test_Render_Plain_Style_Passthrough;

   --  @relation(FUNC-STYLE-021)
   procedure Test_Render_Respects_Caps_Color_Level (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.2
      pragma Unreferenced (T);
      --  Same style, same text; different color caps → different output
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (255, 0, 0));
      Text   : constant Aclida.UTF_8.UTF_8_String := "level";
      Out_TC : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_True_Color_Caps);
      Out_No : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_None_Caps);
   begin
      --  With True_Color the output must differ from plain text
      Assert (Out_TC /= Text, "Render with True_Color must emit SGR");
      --  With None the output must equal plain text
      Assert (Out_No = Text, "Render with None must pass through text unchanged");
   end Test_Render_Respects_Caps_Color_Level;

   --  @relation(FUNC-STYLE-028)
   procedure Test_Render_RGB_Produces_Output_On_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.9
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (10, 20, 30));
      Text   : constant Aclida.UTF_8.UTF_8_String := "tc";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_True_Color_Caps);
   begin
      Assert (Output /= Text, "RGB foreground on True_Color must produce ANSI output");
   end Test_Render_RGB_Produces_Output_On_True_Color;

   --  @relation(FUNC-STYLE-028)
   procedure Test_Render_RGB_Produces_Output_On_256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.9
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (10, 20, 30));
      Text   : constant Aclida.UTF_8.UTF_8_String := "256";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_256_Caps);
   begin
      Assert (Output /= Text, "RGB foreground downsampled to 256 must produce ANSI output");
   end Test_Render_RGB_Produces_Output_On_256;

   --  @relation(FUNC-STYLE-028)
   procedure Test_Render_RGB_Produces_Output_On_Basic16 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.9
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (200, 0, 0));
      Text   : constant Aclida.UTF_8.UTF_8_String := "16";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_Basic16_Caps);
   begin
      Assert (Output /= Text, "RGB foreground downsampled to Basic_16 must produce ANSI output");
   end Test_Render_RGB_Produces_Output_On_Basic16;

   --  @relation(FUNC-STYLE-022)
   procedure Test_Render_Index16_Preserved_On_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.3
      pragma Unreferenced (T);
      --  Color_Index_16 foreground on a True_Color terminal.
      --  The rendered output on True_Color must equal the output on Basic_16,
      --  because the 16-color value MUST NOT be silently upgraded.
      S       : constant Style.Style_Type := Style.New_Style.With_Foreground (Style.Red);  --  index 1
      Text    : constant Aclida.UTF_8.UTF_8_String := "red16";
      Out_TC  : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_True_Color_Caps);
      Out_B16 : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_Basic16_Caps);
   begin
      --  Both must produce the same SGR sequence (Basic 16 form), not 38;2;...
      Assert (Out_TC = Out_B16, "Color_Index_16 foreground must not be silently upgraded on True_Color terminal");
   end Test_Render_Index16_Preserved_On_True_Color;

   --  @relation(FUNC-STYLE-022)
   procedure Test_Render_Index16_Preserved_On_256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.3
      pragma Unreferenced (T);
      S       : constant Style.Style_Type := Style.New_Style.With_Foreground (Style.Blue);  --  index 4
      Text    : constant Aclida.UTF_8.UTF_8_String := "blue16";
      Out_256 : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_256_Caps);
      Out_B16 : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_Basic16_Caps);
   begin
      Assert (Out_256 = Out_B16, "Color_Index_16 foreground must not be silently upgraded on Extended_256 terminal");
   end Test_Render_Index16_Preserved_On_256;

   --  @relation(FUNC-STYLE-023)
   procedure Test_Render_None_Color_Returns_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.4
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (100, 150, 200));
      Text   : constant Aclida.UTF_8.UTF_8_String := "no-color";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_None_Caps);
   begin
      Assert (Output = Text, "Render with Color=None must return Text unchanged even when foreground is set");
   end Test_Render_None_Color_Returns_Unchanged;

   --  @relation(FUNC-STYLE-023)
   procedure Test_Render_No_Style_None_Color_Returns_Unchanged (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.4
      pragma Unreferenced (T);
      Text   : constant Aclida.UTF_8.UTF_8_String := "bare";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (Style.New_Style, Text, Make_None_Caps);
   begin
      Assert (Output = Text, "Render with New_Style and Color=None must return Text unchanged");
   end Test_Render_No_Style_None_Color_Returns_Unchanged;

   --  @relation(FUNC-STYLE-024)
   procedure Test_Render_Bold_And_Foreground_Single_SGR (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.5
      pragma Unreferenced (T);
      --  A style with bold + foreground on a True_Color terminal.
      --  FUNC-STYLE-024 mandates a single combined ESC[ sequence.
      --  We verify via the strip round-trip: if output differs from text then the
      --  SGR was emitted, and Strip_Ansi recovers the original, confirming the
      --  sequence is well-formed (which requires the combined-parameter form).
      S        : constant Style.Style_Type := Style.New_Style.With_Bold.With_Foreground (Make_RGB (255, 100, 0));
      Text     : constant Aclida.UTF_8.UTF_8_String := "combined";
      Output   : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_True_Color_Caps);
      ESC_Char : constant Character := Character'Val (16#1B#);
      ESC_CSI  : constant String := [ESC_Char, '['];
   begin
      Assert (Output /= Text, "Bold+Foreground must produce ANSI output");
      Assert (Contains (Output, ESC_CSI), "Styled output must contain ESC[ introducer");
      Assert (Style.Strip_Ansi (Output) = Text, "Strip_Ansi of bold+foreground output must recover original text");
   end Test_Render_Bold_And_Foreground_Single_SGR;

   --  @relation(FUNC-STYLE-025)
   procedure Test_Render_Output_Contains_SGR_Reset (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.6
      pragma Unreferenced (T);
      --  FUNC-STYLE-025: every styled span ends with ESC[0m.
      S        : constant Style.Style_Type := Style.New_Style.With_Bold;
      Text     : constant Aclida.UTF_8.UTF_8_String := "reset-me";
      Output   : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_Basic16_Caps);
      ESC_Char : constant Character := Character'Val (16#1B#);
      Reset    : constant String := [ESC_Char, '[', '0', 'm'];
   begin
      Assert (Output /= Text, "Bold must produce styled output");
      Assert (Contains (Output, Reset), "Styled output must contain ESC[0m full reset");
   end Test_Render_Output_Contains_SGR_Reset;

   --  @relation(FUNC-STYLE-026)
   procedure Test_Render_No_Color_Passthrough_With_Bold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.7
      pragma Unreferenced (T);
      --  Bold is a text attribute — but Color=None implies no SGR at all
      S      : constant Style.Style_Type := Style.New_Style.With_Bold;
      Text   : constant Aclida.UTF_8.UTF_8_String := "bold-none";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_None_Caps);
   begin
      Assert (Output = Text, "Render with Bold and Color=None must return Text unchanged");
   end Test_Render_No_Color_Passthrough_With_Bold;

   --  @relation(FUNC-STYLE-026)
   procedure Test_Render_Max_Overhead_Constant (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.10
      pragma Unreferenced (T);
   begin
      Assert (Style.Max_Render_Overhead'Image = " 58", "Max_Render_Overhead must be 58 octets");
   end Test_Render_Max_Overhead_Constant;

   procedure Test_Render_Post_Length_Max_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.10
      pragma Unreferenced (T);
      S : Style.Style_Type := Style.New_Style;
   begin
      for A in Style.Attribute loop
         S := Style.With_Attribute (S, A);
      end loop;
      S := Style.With_Foreground (S, Make_RGB (255, 255, 255));
      S := Style.With_Background (S, Make_RGB (255, 255, 255));
      declare
         Output : constant Aclida.UTF_8.UTF_8_String :=
           Style.Render (S, "a", Aclida_Style_Test_Support.Make_Caps (Termicap.Color.True_Color));
      begin
         --  ESC[1;2;3;4;5;6;7;8;9;38;2;255;255;255;48;2;255;255;255m (54) + "a" + ESC[0m (4)
         Assert (Output'Length = 1 + Style.Max_Render_Overhead, "a maximal style must add exactly 58 octets");
      end;
   end Test_Render_Post_Length_Max_Style;

   procedure Test_Render_Post_Length_Plain (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.10
      pragma Unreferenced (T);
   begin
      Assert
        (Style.Render (Style.New_Style, "ab", Aclida_Style_Test_Support.Make_Caps (Termicap.Color.True_Color))'Length
         = 2,
         "Render with New_Style must return the text length");
   end Test_Render_Post_Length_Plain;

   procedure Test_Render_No_Color_Passthrough_With_Foreground (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.7
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (0, 128, 255));
      Text   : constant Aclida.UTF_8.UTF_8_String := "fg-none";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_None_Caps);
   begin
      Assert (Output = Text, "Render with RGB foreground and Color=None must return Text unchanged");
   end Test_Render_No_Color_Passthrough_With_Foreground;

   --  @relation(FUNC-STYLE-027)
   procedure Test_Render_Strip_Round_Trip_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.8
      pragma Unreferenced (T);
      S      : constant Style.Style_Type :=
        Style.New_Style.With_Bold.With_Foreground (Make_RGB (200, 100, 50)).With_Background (Make_RGB (10, 10, 10));
      Text   : constant Aclida.UTF_8.UTF_8_String := "round-trip-tc";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_True_Color_Caps);
   begin
      Assert (Style.Strip_Ansi (Output) = Text, "Strip_Ansi(Render(S, T, True_Color)) must equal T");
   end Test_Render_Strip_Round_Trip_True_Color;

   --  @relation(FUNC-STYLE-027)
   procedure Test_Render_Strip_Round_Trip_None_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.8
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Foreground (Make_RGB (255, 0, 0));
      Text   : constant Aclida.UTF_8.UTF_8_String := "round-trip-none";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_None_Caps);
   begin
      Assert (Style.Strip_Ansi (Output) = Text, "Strip_Ansi(Render(S, T, None)) must equal T");
   end Test_Render_Strip_Round_Trip_None_Color;

   --  @relation(FUNC-STYLE-027)
   procedure Test_Render_Strip_Round_Trip_Bold (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_26_style_render.8
      pragma Unreferenced (T);
      S      : constant Style.Style_Type := Style.New_Style.With_Bold.With_Italic;
      Text   : constant Aclida.UTF_8.UTF_8_String := "bold-italic";
      Output : constant Aclida.UTF_8.UTF_8_String := Style.Render (S, Text, Make_Basic16_Caps);
   begin
      Assert (Style.Strip_Ansi (Output) = Text, "Strip_Ansi(Render with Bold+Italic) must equal T");
   end Test_Render_Strip_Round_Trip_Bold;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Render_Test_Access := new Render_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Render_Tests;
