-------------------------------------------------------------------------------
--  Aclida.Style Color_Profile Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-071) @relation(FUNC-STYLE-072)
--    @relation(FUNC-STYLE-073) @relation(FUNC-STYLE-074)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Termicap.Downsampling;
with Aclida.Style;

package body Aclida_Style_Color_Profile_Tests is

   package Style renames Aclida.Style;
   use type Style.Color_Profile;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type Color_Profile_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Color_Profile_Test_Access is access all Color_Profile_Test;

   overriding
   function Name (T : Color_Profile_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out Color_Profile_Test);

   ---------------------------------------------------------------------------
   --  Helper
   ---------------------------------------------------------------------------

   function Make_RGB (R, G, B : Termicap.Downsampling.Color_Component) return Termicap.Downsampling.RGB is
   begin
      return (Red => R, Green => G, Blue => B);
   end Make_RGB;

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-071: Empty_Color_Profile
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-071)
   procedure Test_Empty_Color_Profile_Equal_To_Itself (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-071)
   procedure Test_Empty_Color_Profile_Differs_From_Nonempty (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-072: With_True_Color (RGB overload)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_RGB_Returns_Nonempty_Profile (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_RGB_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_RGB_Different_Values_Unequal (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_Replaces_Existing_True_Color_Slot (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-072: With_True_Color (R, G, B overload)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_Component_Overload_Matches_RGB (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-073: Hex builder / Color_Profile_Result
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Ok_For_Valid_RRGGBB (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Ok_For_Valid_Short_RGB (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Err_For_Invalid_Hex_String (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Err_For_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Ok_Profile_Matches_RGB_Profile (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-074: With_Color_256
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_Above_15_Returns_Nonempty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_In_16_Range_Returns_Nonempty (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_Above_15_Differs_From_In_16_Range (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — §4.1 Transition table: input (F,F,F) — no slots
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_Transition_No_Slots_Add_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_No_Slots_Add_Color_256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_No_Slots_Add_Color_16 (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — §4.1 Transition table: input (T,F,F) — TC only
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_Transition_True_Color_Only_Replace_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_True_Color_Only_Add_Color_256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_True_Color_Only_Add_Color_16 (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — §4.1 Transition table: input (F,T,F) — 256 only
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_Transition_Color_256_Only_Add_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_Color_256_Only_Replace_Color_256 (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — slot commutativity
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072) @relation(FUNC-STYLE-074)
   procedure Test_Add_True_Color_And_Color_256_Commutes (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : Color_Profile_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style Color_Profile Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out Color_Profile_Test) is
   begin
      --  Empty_Color_Profile
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Color_Profile_Equal_To_Itself'Access,
          AUnit.Format ("Empty_Color_Profile is reflexively equal to itself"))); --  @relation(FUNC-STYLE-071)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Empty_Color_Profile_Differs_From_Nonempty'Access,
          AUnit.Format ("Empty_Color_Profile differs from a profile with a slot"))); --  @relation(FUNC-STYLE-071)

      --  With_True_Color RGB overload
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_True_Color_RGB_Returns_Nonempty_Profile'Access,
          AUnit.Format ("With_True_Color RGB returns profile != Empty"))); --  @relation(FUNC-STYLE-072)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_True_Color_RGB_Reflexivity'Access,
          AUnit.Format ("With_True_Color same RGB input yields equal profiles"))); --  @relation(FUNC-STYLE-072)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_True_Color_RGB_Different_Values_Unequal'Access,
          AUnit.Format ("With_True_Color different RGB values yield unequal profiles"))); --  @relation(FUNC-STYLE-072)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_True_Color_Replaces_Existing_True_Color_Slot'Access,
          AUnit.Format ("With_True_Color replaces an existing True_Color slot"))); --  @relation(FUNC-STYLE-072)

      --  With_True_Color R, G, B overload
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_True_Color_Component_Overload_Matches_RGB'Access,
          AUnit.Format
            ("With_True_Color R,G,B overload matches RGB aggregate overload"))); --  @relation(FUNC-STYLE-072)

      --  Hex builder / Color_Profile_Result
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Builder_Ok_For_Valid_RRGGBB'Access,
          AUnit.Format ("With_True_Color hex #RRGGBB: Is_Ok returns True"))); --  @relation(FUNC-STYLE-073)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Builder_Ok_For_Valid_Short_RGB'Access,
          AUnit.Format ("With_True_Color hex #RGB short form: Is_Ok returns True"))); --  @relation(FUNC-STYLE-073)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Builder_Err_For_Invalid_Hex_String'Access,
          AUnit.Format ("With_True_Color invalid hex string: Is_Ok returns False"))); --  @relation(FUNC-STYLE-073)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Builder_Err_For_Empty_String'Access,
          AUnit.Format ("With_True_Color empty string: Is_Ok returns False"))); --  @relation(FUNC-STYLE-073)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Hex_Builder_Ok_Profile_Matches_RGB_Profile'Access,
          AUnit.Format ("Hex #FF0000 profile equals RGB (255,0,0) profile"))); --  @relation(FUNC-STYLE-073)

      --  With_Color_256
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Color_256_Above_15_Returns_Nonempty'Access,
          AUnit.Format ("With_Color_256 value=200 (>15) returns non-Empty profile"))); --  @relation(FUNC-STYLE-074)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Color_256_In_16_Range_Returns_Nonempty'Access,
          AUnit.Format
            ("With_Color_256 value=5 (<=15, 16-slot) returns non-Empty profile"))); --  @relation(FUNC-STYLE-074)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Color_256_Above_15_Differs_From_In_16_Range'Access,
          AUnit.Format ("With_Color_256 above-15 differs from With_Color_256 <=15"))); --  @relation(FUNC-STYLE-074)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_With_Color_256_Reflexivity'Access,
          AUnit.Format ("With_Color_256 same index twice yields equal profiles"))); --  @relation(FUNC-STYLE-074)

      --  §4.1 Transition table — no slots
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_No_Slots_Add_True_Color'Access,
          AUnit.Format ("Transition (F,F,F)+TC: result != Empty and != 256-only"))); --  @relation(FUNC-STYLE-072)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_No_Slots_Add_Color_256'Access,
          AUnit.Format ("Transition (F,F,F)+256: result != Empty and != TC-only"))); --  @relation(FUNC-STYLE-074)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_No_Slots_Add_Color_16'Access,
          AUnit.Format
            ("Transition (F,F,F)+16: result != Empty, !=TC-only, !=256-only"))); --  @relation(FUNC-STYLE-074)

      --  §4.1 Transition table — True_Color slot only
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_True_Color_Only_Replace_True_Color'Access,
          AUnit.Format ("Transition (T,F,F)+TC2: replaces slot, equals TC2-from-Empty"))); --  @relation(FUNC-STYLE-072)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_True_Color_Only_Add_Color_256'Access,
          AUnit.Format
            ("Transition (T,F,F)+256: has both slots, != TC-only, != 256-only"))); --  @relation(FUNC-STYLE-074)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_True_Color_Only_Add_Color_16'Access,
          AUnit.Format
            ("Transition (T,F,F)+16: has both slots, != TC-only, != 16-only"))); --  @relation(FUNC-STYLE-074)

      --  §4.1 Transition table — Color_256 slot only
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_Color_256_Only_Add_True_Color'Access,
          AUnit.Format
            ("Transition (F,T,F)+TC: has both slots, != 256-only, != TC-only"))); --  @relation(FUNC-STYLE-072)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Transition_Color_256_Only_Replace_Color_256'Access,
          AUnit.Format
            ("Transition (F,T,F)+256_B: replaces slot, equals 256_B-from-Empty"))); --  @relation(FUNC-STYLE-074)

      --  Slot commutativity
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Add_True_Color_And_Color_256_Commutes'Access,
          AUnit.Format
            ("Adding True_Color then Color_256 equals Color_256 then True_Color"))); --  @relation(FUNC-STYLE-072) @relation(FUNC-STYLE-074)
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-071: Empty_Color_Profile
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-071)
   procedure Test_Empty_Color_Profile_Equal_To_Itself (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.5
      pragma Unreferenced (T);
   begin
      Assert
        (Style.Empty_Color_Profile = Style.Empty_Color_Profile,
         "Empty_Color_Profile must be reflexively equal to itself");
   end Test_Empty_Color_Profile_Equal_To_Itself;

   --  @relation(FUNC-STYLE-071)
   procedure Test_Empty_Color_Profile_Differs_From_Nonempty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.5
      pragma Unreferenced (T);
      Nonempty : constant Style.Color_Profile :=
        Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (10, 20, 30));
   begin
      Assert
        (Style.Empty_Color_Profile /= Nonempty,
         "Empty_Color_Profile must differ from a profile with a True_Color slot set");
   end Test_Empty_Color_Profile_Differs_From_Nonempty;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-072: With_True_Color — RGB overload
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_RGB_Returns_Nonempty_Profile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0));
   begin
      Assert
        (Result /= Style.Empty_Color_Profile,
         "With_True_Color RGB must return a profile that differs from Empty_Color_Profile");
   end Test_With_True_Color_RGB_Returns_Nonempty_Profile;

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_RGB_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      RGB : constant Termicap.Downsampling.RGB := Make_RGB (100, 150, 200);
      P1  : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, RGB);
      P2  : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, RGB);
   begin
      Assert (P1 = P2, "With_True_Color identical RGB values must yield structurally equal profiles");
   end Test_With_True_Color_RGB_Reflexivity;

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_RGB_Different_Values_Unequal (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      P1 : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0));
      P2 : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (0, 255, 0));
   begin
      Assert (P1 /= P2, "With_True_Color different RGB values must yield unequal profiles");
   end Test_With_True_Color_RGB_Different_Values_Unequal;

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_Replaces_Existing_True_Color_Slot (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      Rgb1      : constant Termicap.Downsampling.RGB := Make_RGB (255, 0, 0);
      Rgb2      : constant Termicap.Downsampling.RGB := Make_RGB (0, 0, 255);
      P_First   : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Rgb1);
      P_Second  : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Rgb2);
      P_Replace : constant Style.Color_Profile := Style.With_True_Color (P_First, Rgb2);
   begin
      Assert
        (P_Replace = P_Second,
         "With_True_Color on a profile that already has TC slot must replace it: " & "result equals TC2-from-Empty");
      Assert (P_Replace /= P_First, "With_True_Color replacing TC slot must differ from the original profile");
   end Test_With_True_Color_Replaces_Existing_True_Color_Slot;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-072: With_True_Color — R, G, B component overload
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_With_True_Color_Component_Overload_Matches_RGB (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      R_Val  : constant Termicap.Downsampling.Color_Component := 128;
      G_Val  : constant Termicap.Downsampling.Color_Component := 64;
      B_Val  : constant Termicap.Downsampling.Color_Component := 192;
      P_RGB  : constant Style.Color_Profile :=
        Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (R_Val, G_Val, B_Val));
      P_Comp : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, R_Val, G_Val, B_Val);
   begin
      Assert (P_Comp = P_RGB, "With_True_Color R,G,B overload must yield same profile as RGB aggregate overload");
   end Test_With_True_Color_Component_Overload_Matches_RGB;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-073: Hex builder / Color_Profile_Result
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Ok_For_Valid_RRGGBB (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.7
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile_Result :=
        Style.With_True_Color (Style.Empty_Color_Profile, To_String_Type ("#FF0000"));
   begin
      Assert (Style.Is_Ok (Result), "With_True_Color hex '#FF0000' must return an Ok Color_Profile_Result");
   end Test_Hex_Builder_Ok_For_Valid_RRGGBB;

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Ok_For_Valid_Short_RGB (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.7
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile_Result :=
        Style.With_True_Color (Style.Empty_Color_Profile, To_String_Type ("#F00"));
   begin
      Assert (Style.Is_Ok (Result), "With_True_Color hex '#F00' short form must return an Ok Color_Profile_Result");
   end Test_Hex_Builder_Ok_For_Valid_Short_RGB;

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Err_For_Invalid_Hex_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.7
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile_Result :=
        Style.With_True_Color (Style.Empty_Color_Profile, To_String_Type ("not-a-hex-color"));
   begin
      Assert (not Style.Is_Ok (Result), "With_True_Color invalid hex string must return an Err Color_Profile_Result");
   end Test_Hex_Builder_Err_For_Invalid_Hex_String;

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Err_For_Empty_String (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.7
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile_Result :=
        Style.With_True_Color (Style.Empty_Color_Profile, To_String_Type (""));
   begin
      Assert (not Style.Is_Ok (Result), "With_True_Color empty string must return an Err Color_Profile_Result");
   end Test_Hex_Builder_Err_For_Empty_String;

   --  @relation(FUNC-STYLE-073)
   procedure Test_Hex_Builder_Ok_Profile_Matches_RGB_Profile (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.7
      pragma Unreferenced (T);
      --  "#FF0000" parses to RGB (255, 0, 0).
      Hex_Result  : constant Style.Color_Profile_Result :=
        Style.With_True_Color (Style.Empty_Color_Profile, To_String_Type ("#FF0000"));
      Rgb_Profile : constant Style.Color_Profile :=
        Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0));
   begin
      Assert (Style.Is_Ok (Hex_Result), "Prerequisite: '#FF0000' must parse as Ok");
      Assert
        (Style.Get_Profile (Hex_Result) = Rgb_Profile, "Hex '#FF0000' profile must equal the RGB (255,0,0) profile");
   end Test_Hex_Builder_Ok_Profile_Matches_RGB_Profile;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-074: With_Color_256
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_Above_15_Returns_Nonempty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 200);
   begin
      Assert
        (Result /= Style.Empty_Color_Profile,
         "With_Color_256 value=200 (>15, Color_256 slot) must differ from Empty_Color_Profile");
   end Test_With_Color_256_Above_15_Returns_Nonempty;

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_In_16_Range_Returns_Nonempty (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 5);
   begin
      Assert
        (Result /= Style.Empty_Color_Profile,
         "With_Color_256 value=5 (<=15, Color_16 slot) must differ from Empty_Color_Profile");
   end Test_With_Color_256_In_16_Range_Returns_Nonempty;

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_Above_15_Differs_From_In_16_Range (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      P_256_Slot : constant Style.Color_Profile :=
        Style.With_Color_256 (Style.Empty_Color_Profile, 200);  --  >15 → Color_256 slot
      P_16_Slot  : constant Style.Color_Profile :=
        Style.With_Color_256 (Style.Empty_Color_Profile, 5);    --  <=15 → Color_16 slot
   begin
      Assert
        (P_256_Slot /= P_16_Slot,
         "With_Color_256 above-15 (Color_256 slot) must differ from With_Color_256 <=15 (Color_16 slot)");
   end Test_With_Color_256_Above_15_Differs_From_In_16_Range;

   --  @relation(FUNC-STYLE-074)
   procedure Test_With_Color_256_Reflexivity (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      P1 : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 100);
      P2 : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 100);
   begin
      Assert (P1 = P2, "With_Color_256 same index applied twice must yield structurally equal profiles");
   end Test_With_Color_256_Reflexivity;

   ---------------------------------------------------------------------------
   --  §4.1 Transition table: input (F,F,F) — no slots
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_Transition_No_Slots_Add_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile :=
        Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 128, 0));
   begin
      --  (F,F,F)+TC → (T,F,F)
      Assert (Result /= Style.Empty_Color_Profile, "(F,F,F)+TC must differ from Empty");
      Assert
        (Result /= Style.With_Color_256 (Style.Empty_Color_Profile, 100),
         "(F,F,F)+TC must differ from a Color_256-only profile");
   end Test_Transition_No_Slots_Add_True_Color;

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_No_Slots_Add_Color_256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 200);
   begin
      --  (F,F,F)+256 → (F,T,F)
      Assert (Result /= Style.Empty_Color_Profile, "(F,F,F)+256 must differ from Empty");
      Assert
        (Result /= Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0)),
         "(F,F,F)+256 must differ from a True_Color-only profile");
      Assert
        (Result /= Style.With_Color_256 (Style.Empty_Color_Profile, 5),
         "(F,F,F)+256 must differ from a Color_16-only profile (different slot)");
   end Test_Transition_No_Slots_Add_Color_256;

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_No_Slots_Add_Color_16 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      Result : constant Style.Color_Profile :=
        Style.With_Color_256 (Style.Empty_Color_Profile, 3);  --  <=15 → Color_16 slot
   begin
      --  (F,F,F)+16 → (F,F,T)
      Assert (Result /= Style.Empty_Color_Profile, "(F,F,F)+16 must differ from Empty");
      Assert
        (Result /= Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0)),
         "(F,F,F)+16 must differ from a True_Color-only profile");
      Assert
        (Result /= Style.With_Color_256 (Style.Empty_Color_Profile, 200),
         "(F,F,F)+16 must differ from a Color_256-only profile");
   end Test_Transition_No_Slots_Add_Color_16;

   ---------------------------------------------------------------------------
   --  §4.1 Transition table: input (T,F,F) — True_Color slot only
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_Transition_True_Color_Only_Replace_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      Rgb1      : constant Termicap.Downsampling.RGB := Make_RGB (255, 0, 0);
      Rgb2      : constant Termicap.Downsampling.RGB := Make_RGB (0, 0, 255);
      P_First   : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Rgb1);
      P_Second  : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Rgb2);
      P_Replace : constant Style.Color_Profile := Style.With_True_Color (P_First, Rgb2);
   begin
      --  (T,F,F)+TC2 → (T,F,F) with TC2 in the slot
      Assert (P_Replace = P_Second, "(T,F,F)+TC2 must equal the TC2-from-Empty profile (slot replaced)");
      Assert (P_Replace /= P_First, "(T,F,F)+TC2 must differ from the original TC1 profile");
   end Test_Transition_True_Color_Only_Replace_True_Color;

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_True_Color_Only_Add_Color_256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      P_TC     : constant Style.Color_Profile :=
        Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0));
      P_TC_256 : constant Style.Color_Profile := Style.With_Color_256 (P_TC, 200);
   begin
      --  (T,F,F)+256 → (T,T,F): both TC and 256 slots present
      Assert (P_TC_256 /= P_TC, "(T,F,F)+256 must differ from the original TC-only profile");
      Assert
        (P_TC_256 /= Style.With_Color_256 (Style.Empty_Color_Profile, 200),
         "(T,F,F)+256 must differ from a 256-only profile (TC slot is also present)");
   end Test_Transition_True_Color_Only_Add_Color_256;

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_True_Color_Only_Add_Color_16 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      P_TC    : constant Style.Color_Profile := Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0));
      P_TC_16 : constant Style.Color_Profile := Style.With_Color_256 (P_TC, 7);  --  <=15 → Color_16 slot
   begin
      --  (T,F,F)+16 → (T,F,T): both TC and 16 slots present
      Assert (P_TC_16 /= P_TC, "(T,F,F)+16 must differ from the original TC-only profile");
      Assert
        (P_TC_16 /= Style.With_Color_256 (Style.Empty_Color_Profile, 7),
         "(T,F,F)+16 must differ from a 16-only profile (TC slot is also present)");
   end Test_Transition_True_Color_Only_Add_Color_16;

   ---------------------------------------------------------------------------
   --  §4.1 Transition table: input (F,T,F) — Color_256 slot only
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072)
   procedure Test_Transition_Color_256_Only_Add_True_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6
      pragma Unreferenced (T);
      P_256    : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 200);
      P_TC_256 : constant Style.Color_Profile := Style.With_True_Color (P_256, Make_RGB (255, 0, 0));
   begin
      --  (F,T,F)+TC → (T,T,F): both TC and 256 slots present
      Assert (P_TC_256 /= P_256, "(F,T,F)+TC must differ from the original 256-only profile");
      Assert
        (P_TC_256 /= Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (255, 0, 0)),
         "(F,T,F)+TC must differ from a TC-only profile (256 slot is also present)");
   end Test_Transition_Color_256_Only_Add_True_Color;

   --  @relation(FUNC-STYLE-074)
   procedure Test_Transition_Color_256_Only_Replace_Color_256 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.8
      pragma Unreferenced (T);
      P_256_A   : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 100);
      P_256_B   : constant Style.Color_Profile := Style.With_Color_256 (Style.Empty_Color_Profile, 200);
      P_Replace : constant Style.Color_Profile := Style.With_Color_256 (P_256_A, 200);
   begin
      --  (F,T,F)+256_B → (F,T,F) with new 256 value
      Assert (P_Replace = P_256_B, "(F,T,F)+256_B must equal the 256_B-from-Empty profile (slot replaced)");
      Assert (P_Replace /= P_256_A, "(F,T,F)+256_B must differ from the original 256_A profile");
   end Test_Transition_Color_256_Only_Replace_Color_256;

   ---------------------------------------------------------------------------
   --  Slot commutativity
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-072) @relation(FUNC-STYLE-074)
   procedure Test_Add_True_Color_And_Color_256_Commutes (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.6 llr_24_style_color.8
      pragma Unreferenced (T);
      Rgb_Val     : constant Termicap.Downsampling.RGB := Make_RGB (255, 100, 0);
      Idx_Val     : constant Termicap.Downsampling.Color_Index_256 := 160;
      --  Path 1: set TC slot first, then 256 slot
      P_TC_First  : constant Style.Color_Profile :=
        Style.With_Color_256 (Style.With_True_Color (Style.Empty_Color_Profile, Rgb_Val), Idx_Val);
      --  Path 2: set 256 slot first, then TC slot
      P_256_First : constant Style.Color_Profile :=
        Style.With_True_Color (Style.With_Color_256 (Style.Empty_Color_Profile, Idx_Val), Rgb_Val);
   begin
      --  Independent slots must commute: TC-then-256 = 256-then-TC
      Assert
        (P_TC_First = P_256_First,
         "Adding True_Color then Color_256 must yield the same profile as Color_256 then True_Color");
   end Test_Add_True_Color_And_Color_256_Commutes;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Color_Profile_Test_Access := new Color_Profile_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_Color_Profile_Tests;
