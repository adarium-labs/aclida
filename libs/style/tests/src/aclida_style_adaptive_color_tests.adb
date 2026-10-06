-------------------------------------------------------------------------------
--  Aclida.Style Adaptive_Color Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-081) @relation(FUNC-STYLE-082)
--    @relation(FUNC-STYLE-088)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Downsampling;
with Aclida.Style;
with Aclida_Style_Test_Support;

package body Aclida_Style_Adaptive_Color_Tests is

   package Style renames Aclida.Style;
   use type Style.Color_Profile;
   use type Style.Adaptive_Color;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Adaptive_Color_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Adaptive_Color_Test_Access is access all Adaptive_Color_Test;

   overriding
   function Name (T : Adaptive_Color_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Adaptive_Color_Test);

   ---------------------------------------------------------------------------
   --  Helper
   ---------------------------------------------------------------------------

   function Make_RGB (R, G, B : Termicap.Downsampling.Color_Component) return Termicap.Downsampling.RGB is
   begin
      return (Red => R, Green => G, Blue => B);
   end Make_RGB;

   function Make_Profile (R, G, B : Termicap.Downsampling.Color_Component) return Style.Color_Profile is
   begin
      return Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (R, G, B));
   end Make_Profile;

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-088: Empty_Adaptive_Color
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-088)
   procedure Test_Empty_Adaptive_Color_Equal_To_Itself (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-088)
   procedure Test_Empty_Adaptive_Color_Equals_Common_Empty_Profile (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-088)
   procedure Test_Empty_Adaptive_Color_Equals_Light_Dark_Both_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-081: Adaptive_Color_For (Common)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-081)
   procedure Test_Adaptive_Color_For_Common_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-081)
   procedure Test_Adaptive_Color_For_Common_Equals_Light_Dark_Same_Profile
     (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-081)
   procedure Test_Adaptive_Color_For_Common_Differs_From_Empty (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-082: Adaptive_Color_For (Light, Dark)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-082)
   procedure Test_Adaptive_Color_For_Light_Dark_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-082)
   procedure Test_Adaptive_Color_For_Light_Dark_Differs_From_Common (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-082)
   procedure Test_Adaptive_Color_For_Light_Dark_Swap_Yields_Unequal (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — OQ-V2-5: structural equality
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-088)
   procedure Test_Structural_Equality_Same_Builders_Equal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-088)
   procedure Test_Structural_Equality_Different_Profiles_Unequal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-088)
   procedure Test_Structural_Equality_Symmetry (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — pure render path (explicit Background_Mode)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-086) @relation(FUNC-STYLE-087)
   procedure Test_Pure_Render_Picks_Profile_From_Background (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-086)
   procedure Test_Needs_Background_Mode (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-086)
   procedure Test_Resolve_Background_Mode_Unknown_When_Not_Needed (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Adaptive_Color_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Adaptive_Color Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Adaptive_Color_Test) is
   begin
      --  Empty_Adaptive_Color
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Adaptive_Color_Equal_To_Itself'Access,
          AUnit.Format ("Empty_Adaptive_Color is reflexively equal to itself"))); --  @relation(FUNC-STYLE-088)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Adaptive_Color_Equals_Common_Empty_Profile'Access,
          AUnit.Format ("Empty_Adaptive_Color equals Adaptive_Color_For (Empty)"))); --  @relation(FUNC-STYLE-088)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Adaptive_Color_Equals_Light_Dark_Both_Empty'Access,
          AUnit.Format ("Empty_Adaptive_Color equals Light=>Empty, Dark=>Empty"))); --  @relation(FUNC-STYLE-088)

      --  Adaptive_Color_For (Common)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adaptive_Color_For_Common_Reflexivity'Access,
          AUnit.Format ("Adaptive_Color_For same Common input yields equal values"))); --  @relation(FUNC-STYLE-081)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adaptive_Color_For_Common_Equals_Light_Dark_Same_Profile'Access,
          AUnit.Format
            ("Adaptive_Color_For Common equals Light=>P, Dark=>P for same P"))); --  @relation(FUNC-STYLE-081)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adaptive_Color_For_Common_Differs_From_Empty'Access,
          AUnit.Format
            ("Adaptive_Color_For non-empty Common differs from Empty_Adaptive_Color"))); --  @relation(FUNC-STYLE-081)

      --  Adaptive_Color_For (Light, Dark)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adaptive_Color_For_Light_Dark_Reflexivity'Access,
          AUnit.Format
            ("Adaptive_Color_For same Light/Dark inputs yields equal values"))); --  @relation(FUNC-STYLE-082)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adaptive_Color_For_Light_Dark_Differs_From_Common'Access,
          AUnit.Format ("Adaptive_Color_For distinct Light/Dark differs from Common"))); --  @relation(FUNC-STYLE-082)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Adaptive_Color_For_Light_Dark_Swap_Yields_Unequal'Access,
          AUnit.Format
            ("Adaptive_Color_For (L,D) != Adaptive_Color_For (D,L) when L!=D"))); --  @relation(FUNC-STYLE-082)

      --  OQ-V2-5 structural equality
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Structural_Equality_Same_Builders_Equal'Access,
          AUnit.Format
            ("Two identical builder chains yield equal Adaptive_Color values"))); --  @relation(FUNC-STYLE-088)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Structural_Equality_Different_Profiles_Unequal'Access,
          AUnit.Format ("Adaptive_Color values with different profiles are unequal"))); --  @relation(FUNC-STYLE-088)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Structural_Equality_Symmetry'Access,
          AUnit.Format ("Adaptive_Color equality is symmetric: A=B implies B=A"))); --  @relation(FUNC-STYLE-088)

      --  Pure render path
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Pure_Render_Picks_Profile_From_Background'Access,
          AUnit.Format ("Pure Render/Prefix_For/Suffix_For take the profile from the Background parameter")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Needs_Background_Mode'Access,
          AUnit.Format ("Needs_Background_Mode iff an adaptive channel is rendered in color")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Resolve_Background_Mode_Unknown_When_Not_Needed'Access,
          AUnit.Format ("Resolve_Background_Mode is Unknown when no adaptive channel is rendered")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-088: Empty_Adaptive_Color
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-088)
   procedure Test_Empty_Adaptive_Color_Equal_To_Itself (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.14
      pragma Unreferenced (T);
   begin
      Assert
        (Style.Empty_Adaptive_Color = Style.Empty_Adaptive_Color,
         "Empty_Adaptive_Color must be reflexively equal to itself");
   end Test_Empty_Adaptive_Color_Equal_To_Itself;

   --  @relation(FUNC-STYLE-088)
   procedure Test_Empty_Adaptive_Color_Equals_Common_Empty_Profile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.14
      pragma Unreferenced (T);
      --  Adaptive_Color_For (Common => Empty_Color_Profile) must equal the
      --  constant Empty_Adaptive_Color because both Light and Dark profiles
      --  are Empty_Color_Profile.
      From_Common : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Style.Empty_Color_Profile);
   begin
      Assert
        (Style.Empty_Adaptive_Color = From_Common,
         "Empty_Adaptive_Color must equal Adaptive_Color_For (Common => Empty_Color_Profile)");
   end Test_Empty_Adaptive_Color_Equals_Common_Empty_Profile;

   --  @relation(FUNC-STYLE-088)
   procedure Test_Empty_Adaptive_Color_Equals_Light_Dark_Both_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.14
      pragma Unreferenced (T);
      From_Light_Dark : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Style.Empty_Color_Profile, Dark => Style.Empty_Color_Profile);
   begin
      Assert
        (Style.Empty_Adaptive_Color = From_Light_Dark,
         "Empty_Adaptive_Color must equal Adaptive_Color_For " & "(Light => Empty, Dark => Empty)");
   end Test_Empty_Adaptive_Color_Equals_Light_Dark_Both_Empty;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-081: Adaptive_Color_For (Common)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-081)
   procedure Test_Adaptive_Color_For_Common_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.7
      pragma Unreferenced (T);
      Profile : constant Style.Color_Profile := Make_Profile (100, 150, 200);
      A1      : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile);
      A2      : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile);
   begin
      Assert (A1 = A2, "Adaptive_Color_For same Common profile twice must yield equal Adaptive_Color values");
   end Test_Adaptive_Color_For_Common_Reflexivity;

   --  @relation(FUNC-STYLE-081)
   procedure Test_Adaptive_Color_For_Common_Equals_Light_Dark_Same_Profile (T : in out AUnit.Test_Cases.Test_Case'Class)
   is
      --@covers llr_30_style_adaptive.7
      pragma Unreferenced (T);
      Profile     : constant Style.Color_Profile := Make_Profile (255, 128, 0);
      From_Common : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile);
      From_Both   : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Light => Profile, Dark => Profile);
   begin
      --  FUNC-STYLE-081: Common stores the profile in both Light and Dark slots.
      Assert
        (From_Common = From_Both,
         "Adaptive_Color_For (Common => P) must equal " & "Adaptive_Color_For (Light => P, Dark => P)");
   end Test_Adaptive_Color_For_Common_Equals_Light_Dark_Same_Profile;

   --  @relation(FUNC-STYLE-081)
   procedure Test_Adaptive_Color_For_Common_Differs_From_Empty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.7
      pragma Unreferenced (T);
      Profile     : constant Style.Color_Profile := Make_Profile (0, 200, 50);
      From_Common : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile);
   begin
      Assert
        (From_Common /= Style.Empty_Adaptive_Color,
         "Adaptive_Color_For a non-empty Common profile must differ from Empty_Adaptive_Color");
   end Test_Adaptive_Color_For_Common_Differs_From_Empty;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-082: Adaptive_Color_For (Light, Dark)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-082)
   procedure Test_Adaptive_Color_For_Light_Dark_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.8
      pragma Unreferenced (T);
      Light_Profile : constant Style.Color_Profile := Make_Profile (10, 10, 10);
      Dark_Profile  : constant Style.Color_Profile := Make_Profile (220, 220, 220);
      A1            : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);
      A2            : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);
   begin
      Assert (A1 = A2, "Adaptive_Color_For same Light/Dark profiles twice must yield equal values");
   end Test_Adaptive_Color_For_Light_Dark_Reflexivity;

   --  @relation(FUNC-STYLE-082)
   procedure Test_Adaptive_Color_For_Light_Dark_Differs_From_Common (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.8
      pragma Unreferenced (T);
      Light_Profile   : constant Style.Color_Profile := Make_Profile (10, 10, 10);
      Dark_Profile    : constant Style.Color_Profile := Make_Profile (220, 220, 220);
      From_Light_Dark : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);
      From_Common_L   : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Light_Profile);
      From_Common_D   : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Dark_Profile);
   begin
      --  Distinct Light and Dark profiles yield a value different from either
      --  Common-constructed variant.
      Assert (From_Light_Dark /= From_Common_L, "Adaptive_Color_For distinct Light/Dark must differ from Common=Light");
      Assert (From_Light_Dark /= From_Common_D, "Adaptive_Color_For distinct Light/Dark must differ from Common=Dark");
   end Test_Adaptive_Color_For_Light_Dark_Differs_From_Common;

   --  @relation(FUNC-STYLE-082)
   procedure Test_Adaptive_Color_For_Light_Dark_Swap_Yields_Unequal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.8
      pragma Unreferenced (T);
      Light_Profile : constant Style.Color_Profile := Make_Profile (10, 10, 10);
      Dark_Profile  : constant Style.Color_Profile := Make_Profile (220, 220, 220);
      A_Light_Dark  : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);
      A_Dark_Light  : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Dark_Profile, Dark => Light_Profile);
   begin
      --  Swapping Light and Dark when the profiles differ must produce unequal values.
      Assert (Light_Profile /= Dark_Profile, "Prerequisite: Light and Dark profiles must differ");
      Assert
        (A_Light_Dark /= A_Dark_Light,
         "Adaptive_Color_For (L, D) must differ from Adaptive_Color_For (D, L) when L /= D");
   end Test_Adaptive_Color_For_Light_Dark_Swap_Yields_Unequal;

   ---------------------------------------------------------------------------
   --  OQ-V2-5: Structural equality
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-088)
   procedure Test_Structural_Equality_Same_Builders_Equal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.14
      pragma Unreferenced (T);
      Light_Profile : constant Style.Color_Profile := Make_Profile (50, 100, 150);
      Dark_Profile  : constant Style.Color_Profile := Make_Profile (200, 150, 100);
      A1            : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);
      A2            : constant Style.Adaptive_Color :=
        Style.Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);
   begin
      Assert (A1 = A2, "Two identical Adaptive_Color_For builder chains must yield equal values (OQ-V2-5 round-trip)");
   end Test_Structural_Equality_Same_Builders_Equal;

   --  @relation(FUNC-STYLE-088)
   procedure Test_Structural_Equality_Different_Profiles_Unequal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.14
      pragma Unreferenced (T);
      Profile_A : constant Style.Color_Profile := Make_Profile (255, 0, 0);
      Profile_B : constant Style.Color_Profile := Make_Profile (0, 255, 0);
      A1        : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile_A);
      A2        : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile_B);
   begin
      Assert (A1 /= A2, "Adaptive_Color values built from different profiles must be unequal (OQ-V2-5 negative)");
   end Test_Structural_Equality_Different_Profiles_Unequal;

   --  @relation(FUNC-STYLE-088)
   procedure Test_Structural_Equality_Symmetry (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.14
      pragma Unreferenced (T);
      Profile    : constant Style.Color_Profile := Make_Profile (128, 64, 32);
      A          : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile);
      B          : constant Style.Adaptive_Color := Style.Adaptive_Color_For (Common => Profile);
      A_Equals_B : constant Boolean := A = B;
      B_Equals_A : constant Boolean := B = A;
   begin
      Assert
        (A_Equals_B = B_Equals_A, "Adaptive_Color equality must be symmetric: A=B must imply B=A (OQ-V2-5 symmetry)");
   end Test_Structural_Equality_Symmetry;

   ---------------------------------------------------------------------------
   --  Pure render path (explicit Background_Mode)
   ---------------------------------------------------------------------------

   --  Light => RGB (1,2,3), Dark => RGB (4,5,6); fallback Light by default.
   function Adaptive_Style return Style.Style_Type
   is (Style.With_Foreground
         (Style.New_Style, Style.Adaptive_Color_For (Light => Make_Profile (1, 2, 3), Dark => Make_Profile (4, 5, 6))));

   --  @relation(FUNC-STYLE-086) @relation(FUNC-STYLE-087)
   procedure Test_Pure_Render_Picks_Profile_From_Background (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.12 llr_30_style_adaptive.13
      pragma Unreferenced (T);
      Caps       : constant Termicap.Capabilities.Terminal_Capabilities := Aclida_Style_Test_Support.Make_Caps;
      Text       : constant String_Type := To_String_Type ("x");
      ESC        : constant Character := Character'Val (27);
      Dark_Open  : constant String := ESC & "[38;2;4;5;6m";
      Light_Open : constant String := ESC & "[38;2;1;2;3m";
      Reset      : constant String := ESC & "[0m";
   begin
      Assert
        (To_Latin_1 (Style.Render (Adaptive_Style, Text, Caps, Style.Dark)) = Dark_Open & "x" & Reset,
         "Background => Dark must select the Dark profile");
      Assert
        (To_Latin_1 (Style.Render (Adaptive_Style, Text, Caps, Style.Light)) = Light_Open & "x" & Reset,
         "Background => Light must select the Light profile");
      Assert
        (To_Latin_1 (Style.Render (Adaptive_Style, Text, Caps, Style.Unknown)) = Light_Open & "x" & Reset,
         "Background => Unknown must use the Unknown_Background_Fallback (Light)");
      Assert
        (To_Latin_1 (Style.Prefix_For (Adaptive_Style, Caps, Style.Dark)) = Dark_Open,
         "Prefix_For with Background => Dark must open with the Dark profile");
      Assert
        (To_Latin_1 (Style.Suffix_For (Adaptive_Style, Caps, Style.Dark)) = Reset,
         "Suffix_For must close with the SGR reset");
   end Test_Pure_Render_Picks_Profile_From_Background;

   --  @relation(FUNC-STYLE-086)
   procedure Test_Needs_Background_Mode (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.12
      pragma Unreferenced (T);
      Color_Caps : constant Termicap.Capabilities.Terminal_Capabilities := Aclida_Style_Test_Support.Make_Caps;
      Plain_Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Style_Test_Support.Make_Caps (Color_Level => Termicap.Color.None);
      Literal    : constant Style.Style_Type := Style.With_Foreground (Style.New_Style, Make_RGB (1, 2, 3));
   begin
      Assert (Style.Needs_Background_Mode (Adaptive_Style, Color_Caps), "adaptive channel in color needs the mode");
      Assert (not Style.Needs_Background_Mode (Adaptive_Style, Plain_Caps), "no SGR at Color = None: mode unused");
      Assert (not Style.Needs_Background_Mode (Literal, Color_Caps), "literal channel does not need the mode");
   end Test_Needs_Background_Mode;

   --  @relation(FUNC-STYLE-086)
   procedure Test_Resolve_Background_Mode_Unknown_When_Not_Needed (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.12
      use type Style.Background_Mode;
      pragma Unreferenced (T);
      Literal : constant Style.Style_Type := Style.With_Foreground (Style.New_Style, Make_RGB (1, 2, 3));
      Mode    : constant Style.Background_Mode :=
        Style.Resolve_Background_Mode (Literal, Aclida_Style_Test_Support.Make_Caps);
   begin
      Assert (Mode = Style.Unknown, "no adaptive channel: Resolve_Background_Mode must not detect (Unknown)");
   end Test_Resolve_Background_Mode_Unknown_When_Not_Needed;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Adaptive_Color_Test_Access := new Adaptive_Color_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Adaptive_Color_Tests;
