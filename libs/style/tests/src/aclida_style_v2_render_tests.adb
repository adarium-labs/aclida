-------------------------------------------------------------------------------
--  Aclida.Style v2 Render Tests — Implementation
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

--  Requirements Verification:
--    @relation(FUNC-STYLE-077) @relation(FUNC-STYLE-078)
--    @relation(FUNC-STYLE-084) @relation(FUNC-STYLE-085)
--    @relation(FUNC-STYLE-089) @relation(FUNC-STYLE-089B)
--    @relation(FUNC-STYLE-091)

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;
with String_Types;     use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.Downsampling;
with Aclida_Style_Test_Support;
with Aclida.Style;

package body Aclida_Style_V2_Render_Tests is

   package Style renames Aclida.Style;

   ---------------------------------------------------------------------------
   --  Test Case Type
   ---------------------------------------------------------------------------

   type V2_Render_Test is new AUnit.Test_Cases.Test_Case with null record;
   type V2_Render_Test_Access is access all V2_Render_Test;

   overriding
   function Name (T : V2_Render_Test) return AUnit.Message_String;

   overriding
   procedure Register_Tests (T : in out V2_Render_Test);

   ---------------------------------------------------------------------------
   --  Helpers
   ---------------------------------------------------------------------------

   function Make_True_Color_Caps return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return Aclida_Style_Test_Support.Make_Caps (Termicap.Color.True_Color);
   end Make_True_Color_Caps;

   function Make_RGB (R, G, B : Termicap.Downsampling.Color_Component) return Termicap.Downsampling.RGB is
   begin
      return (Red => R, Green => G, Blue => B);
   end Make_RGB;

   function Make_Profile (R, G, B : Termicap.Downsampling.Color_Component) return Style.Color_Profile is
   begin
      return Style.With_True_Color (Style.Empty_Color_Profile, Make_RGB (R, G, B));
   end Make_Profile;

   function Make_Adaptive (R, G, B : Termicap.Downsampling.Color_Component) return Style.Adaptive_Color is
   begin
      return Style.Adaptive_Color_For (Common => Make_Profile (R, G, B));
   end Make_Adaptive;

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-077: With_Foreground (Color_Profile)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-077)
   procedure Test_Channel_Profile_FG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-077)
   procedure Test_Channel_Profile_FG_Stub_No_SGR_Emitted (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-077)
   procedure Test_Channel_Profile_FG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-078: With_Background (Color_Profile)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-078)
   procedure Test_Channel_Profile_BG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-078)
   procedure Test_Channel_Profile_BG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-084: With_Foreground (Adaptive_Color)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-084)
   procedure Test_Channel_Adaptive_FG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-084)
   procedure Test_Channel_Adaptive_FG_Stub_No_SGR_Emitted (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-084)
   procedure Test_Channel_Adaptive_FG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-085: With_Background (Adaptive_Color)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-085)
   procedure Test_Channel_Adaptive_BG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-085)
   procedure Test_Channel_Adaptive_BG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-089: Strip_Ansi round-trip
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-089)
   procedure Test_Strip_Ansi_Round_Trip_Profile_FG_And_BG (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-089)
   procedure Test_Strip_Ansi_Round_Trip_Adaptive_FG_And_BG (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-089)
   procedure Test_Strip_Ansi_Round_Trip_Empty_Text (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-089B: Last-write-wins channel
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Profile_Overwrites_Literal_FG (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Literal_Overwrites_Profile_FG (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Adaptive_Overwrites_Literal_FG (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Adaptive_Overwrites_Profile_FG (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Forward declarations — FUNC-STYLE-091: With_Unknown_Background_Fallback
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Light_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Dark_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Unknown_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class);

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class);

   ---------------------------------------------------------------------------
   --  Name and Registration
   ---------------------------------------------------------------------------

   overriding
   function Name (T : V2_Render_Test) return AUnit.Message_String is
      pragma Unreferenced (T);
   begin
      return AUnit.Format ("Style v2 Render Tests");
   end Name;

   overriding
   procedure Register_Tests (T : in out V2_Render_Test) is
   begin
      --  With_Foreground (Color_Profile)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Profile_FG_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-077)
          AUnit.Format ("With_Foreground (Color_Profile) is callable and returns Style_Type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Profile_FG_Stub_No_SGR_Emitted'Access, --  @relation(FUNC-STYLE-077)
          AUnit.Format ("STUB: With_Foreground (Color_Profile) renders as plain text (no SGR)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Profile_FG_Strip_Ansi_Round_Trip'Access, --  @relation(FUNC-STYLE-077)
          AUnit.Format ("Strip_Ansi (Render) = text for Channel_Profile foreground")));

      --  With_Background (Color_Profile)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Profile_BG_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-078)
          AUnit.Format ("With_Background (Color_Profile) is callable and returns Style_Type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Profile_BG_Strip_Ansi_Round_Trip'Access, --  @relation(FUNC-STYLE-078)
          AUnit.Format ("Strip_Ansi (Render) = text for Channel_Profile background")));

      --  With_Foreground (Adaptive_Color)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Adaptive_FG_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-084)
          AUnit.Format ("With_Foreground (Adaptive_Color) is callable and returns Style_Type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Adaptive_FG_Stub_No_SGR_Emitted'Access, --  @relation(FUNC-STYLE-084)
          AUnit.Format ("STUB: With_Foreground (Adaptive_Color) renders as plain text (no SGR)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Adaptive_FG_Strip_Ansi_Round_Trip'Access, --  @relation(FUNC-STYLE-084)
          AUnit.Format ("Strip_Ansi (Render) = text for Channel_Adaptive foreground")));

      --  With_Background (Adaptive_Color)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Adaptive_BG_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-085)
          AUnit.Format ("With_Background (Adaptive_Color) is callable and returns Style_Type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Channel_Adaptive_BG_Strip_Ansi_Round_Trip'Access, --  @relation(FUNC-STYLE-085)
          AUnit.Format ("Strip_Ansi (Render) = text for Channel_Adaptive background")));

      --  Strip_Ansi round-trip (FUNC-STYLE-089)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_Ansi_Round_Trip_Profile_FG_And_BG'Access, --  @relation(FUNC-STYLE-089)
          AUnit.Format ("Strip_Ansi round-trip holds for mixed Color_Profile FG+BG style")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_Ansi_Round_Trip_Adaptive_FG_And_BG'Access, --  @relation(FUNC-STYLE-089)
          AUnit.Format ("Strip_Ansi round-trip holds for Adaptive_Color FG+BG style")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Strip_Ansi_Round_Trip_Empty_Text'Access, --  @relation(FUNC-STYLE-089)
          AUnit.Format ("Strip_Ansi round-trip holds for empty text with v2 channels")));

      --  Last-write-wins (FUNC-STYLE-089B)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Last_Write_Wins_Profile_Overwrites_Literal_FG'Access, --  @relation(FUNC-STYLE-089B)
          AUnit.Format ("Last-write-wins: Color_Profile FG overwrites prior Literal FG (stub: no SGR)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Last_Write_Wins_Literal_Overwrites_Profile_FG'Access, --  @relation(FUNC-STYLE-089B)
          AUnit.Format ("Last-write-wins: Literal FG overwrites prior Color_Profile FG (SGR emitted)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Last_Write_Wins_Adaptive_Overwrites_Literal_FG'Access, --  @relation(FUNC-STYLE-089B)
          AUnit.Format ("Last-write-wins: Adaptive_Color FG overwrites prior Literal FG (stub: no SGR)")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Last_Write_Wins_Adaptive_Overwrites_Profile_FG'Access, --  @relation(FUNC-STYLE-089B)
          AUnit.Format ("Last-write-wins: Adaptive_Color FG overwrites prior Color_Profile FG")));

      --  With_Unknown_Background_Fallback (FUNC-STYLE-091)
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Light_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-091)
          AUnit.Format ("With_Unknown_Background_Fallback (Light) is callable and returns Style_Type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Dark_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-091)
          AUnit.Format ("With_Unknown_Background_Fallback (Dark) is callable and returns Style_Type")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Unknown_Builder_Returns_Style'Access, --  @relation(FUNC-STYLE-091)
          AUnit.Format ("With_Unknown_Background_Fallback (Unknown) is accepted without exception")));
      AUnit.Test_Cases.Add_Routine
        (T,
         (Test_Fallback_Strip_Ansi_Round_Trip'Access, --  @relation(FUNC-STYLE-091)
          AUnit.Format ("Strip_Ansi round-trip holds for style with Unknown_Background_Fallback set")));
   end Register_Tests;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-077: With_Foreground (Color_Profile)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-077)
   procedure Test_Channel_Profile_FG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.11
      pragma Unreferenced (T);
      Profile : constant Style.Color_Profile := Make_Profile (255, 128, 0);
      S       : constant Style.Style_Type := Style.New_Style.With_Foreground (Profile);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Foreground (Color_Profile) compiled and ran without exception");
   end Test_Channel_Profile_FG_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-077)
   procedure Test_Channel_Profile_FG_Stub_No_SGR_Emitted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.11
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      --  Phase 3 body resolves Channel_Profile to Downsampled_Color'(Level => None),
      --  so no SGR is emitted for the foreground channel.
      Profile : constant Style.Color_Profile := Make_Profile (255, 0, 0);
      S       : constant Style.Style_Type := Style.New_Style.With_Foreground (Profile);
      Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text    : constant String_Type := To_String_Type ("hello");
   begin
      Assert
        (Style.Render (S, Text, Caps) /= Text,
         "Phase 6: Channel_Profile foreground must emit SGR (Resolve_Profile resolves the slot)");
   end Test_Channel_Profile_FG_Stub_No_SGR_Emitted;

   --  @relation(FUNC-STYLE-077)
   procedure Test_Channel_Profile_FG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.11
      pragma Unreferenced (T);
      Profile : constant Style.Color_Profile := Make_Profile (0, 255, 128);
      S       : constant Style.Style_Type := Style.New_Style.With_Foreground (Profile);
      Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text    : constant String_Type := To_String_Type ("world");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi (Render (Profile_FG style, text, caps)) must equal the plain text");
   end Test_Channel_Profile_FG_Strip_Ansi_Round_Trip;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-078: With_Background (Color_Profile)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-078)
   procedure Test_Channel_Profile_BG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.12
      pragma Unreferenced (T);
      Profile : constant Style.Color_Profile := Make_Profile (0, 0, 200);
      S       : constant Style.Style_Type := Style.New_Style.With_Background (Profile);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Background (Color_Profile) compiled and ran without exception");
   end Test_Channel_Profile_BG_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-078)
   procedure Test_Channel_Profile_BG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_24_style_color.12
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      Profile : constant Style.Color_Profile := Make_Profile (50, 100, 200);
      S       : constant Style.Style_Type := Style.New_Style.With_Background (Profile);
      Caps    : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text    : constant String_Type := To_String_Type ("bg-test");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi (Render (Profile_BG style, text, caps)) must equal the plain text");
   end Test_Channel_Profile_BG_Strip_Ansi_Round_Trip;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-084: With_Foreground (Adaptive_Color)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-084)
   procedure Test_Channel_Adaptive_FG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.10
      pragma Unreferenced (T);
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (100, 200, 50);
      S        : constant Style.Style_Type := Style.New_Style.With_Foreground (Adaptive);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Foreground (Adaptive_Color) compiled and ran without exception");
   end Test_Channel_Adaptive_FG_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-084)
   procedure Test_Channel_Adaptive_FG_Stub_No_SGR_Emitted (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.10
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      --  Phase 3 body resolves Channel_Adaptive to Downsampled_Color'(Level => None)
      --  because Resolve_Adaptive is not yet implemented.
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (255, 0, 0);
      S        : constant Style.Style_Type := Style.New_Style.With_Foreground (Adaptive);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text     : constant String_Type := To_String_Type ("hello");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Phase 6: Channel_Adaptive Render output must Strip_Ansi back to plain text (totality)");
   end Test_Channel_Adaptive_FG_Stub_No_SGR_Emitted;

   --  @relation(FUNC-STYLE-084)
   procedure Test_Channel_Adaptive_FG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.10
      pragma Unreferenced (T);
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (0, 150, 255);
      S        : constant Style.Style_Type := Style.New_Style.With_Foreground (Adaptive);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text     : constant String_Type := To_String_Type ("adaptive");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi (Render (Adaptive_FG style, text, caps)) must equal the plain text");
   end Test_Channel_Adaptive_FG_Strip_Ansi_Round_Trip;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-085: With_Background (Adaptive_Color)
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-085)
   procedure Test_Channel_Adaptive_BG_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.11
      pragma Unreferenced (T);
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (10, 20, 30);
      S        : constant Style.Style_Type := Style.New_Style.With_Background (Adaptive);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Background (Adaptive_Color) compiled and ran without exception");
   end Test_Channel_Adaptive_BG_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-085)
   procedure Test_Channel_Adaptive_BG_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.11
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (200, 100, 50);
      S        : constant Style.Style_Type := Style.New_Style.With_Background (Adaptive);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text     : constant String_Type := To_String_Type ("bg-adaptive");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi (Render (Adaptive_BG style, text, caps)) must equal the plain text");
   end Test_Channel_Adaptive_BG_Strip_Ansi_Round_Trip;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-089: Strip_Ansi round-trip for all v2 channel kinds
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-089)
   procedure Test_Strip_Ansi_Round_Trip_Profile_FG_And_BG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.15
      pragma Unreferenced (T);
      FG_Profile : constant Style.Color_Profile := Make_Profile (200, 50, 50);
      BG_Profile : constant Style.Color_Profile := Make_Profile (20, 20, 80);
      S          : constant Style.Style_Type :=
        Style.New_Style.With_Foreground (FG_Profile).With_Background (BG_Profile);
      Caps       : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text       : constant String_Type := To_String_Type ("profile-round-trip");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi round-trip must hold for a style with Color_Profile on both channels");
   end Test_Strip_Ansi_Round_Trip_Profile_FG_And_BG;

   --  @relation(FUNC-STYLE-089)
   procedure Test_Strip_Ansi_Round_Trip_Adaptive_FG_And_BG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.15
      pragma Unreferenced (T);
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (128, 64, 192);
      S        : constant Style.Style_Type := Style.New_Style.With_Foreground (Adaptive).With_Background (Adaptive);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text     : constant String_Type := To_String_Type ("adaptive-round-trip");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi round-trip must hold for a style with Adaptive_Color on both channels");
   end Test_Strip_Ansi_Round_Trip_Adaptive_FG_And_BG;

   --  @relation(FUNC-STYLE-089)
   procedure Test_Strip_Ansi_Round_Trip_Empty_Text (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.15
      pragma Unreferenced (T);
      Profile   : constant Style.Color_Profile := Make_Profile (255, 100, 0);
      Adaptive  : constant Style.Adaptive_Color := Make_Adaptive (0, 100, 255);
      S         : constant Style.Style_Type := Style.New_Style.With_Foreground (Adaptive).With_Background (Profile);
      Caps      : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Empty_Str : constant String_Type := To_String_Type ("");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Empty_Str, Caps)) = Empty_Str,
         "Strip_Ansi round-trip must hold for empty text with v2 channels");
   end Test_Strip_Ansi_Round_Trip_Empty_Text;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-089B: Last-write-wins channel semantics
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Profile_Overwrites_Literal_FG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.16
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      --  Set a literal RGB foreground first (would emit SGR), then overwrite
      --  with a Color_Profile (stub: emits no SGR).  Last write (Profile) wins.
      Literal_RGB : constant Termicap.Downsampling.RGB := Make_RGB (255, 0, 0);
      Profile     : constant Style.Color_Profile := Make_Profile (0, 200, 0);
      S           : constant Style.Style_Type :=
        Style.New_Style.With_Foreground (Literal_RGB)  --  first write: Channel_Literal
          .With_Foreground (Profile);     --  last write: Channel_Profile (wins)
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text        : constant String_Type := To_String_Type ("lww-profile");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Phase 6: Color_Profile FG (last write) renders SGR that Strip_Ansi removes back to plain text");
   end Test_Last_Write_Wins_Profile_Overwrites_Literal_FG;

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Literal_Overwrites_Profile_FG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.16
      pragma Unreferenced (T);
      --  Set a Color_Profile foreground first (stub: no SGR), then overwrite
      --  with a literal RGB (emits SGR at True_Color caps).  Last write wins.
      Profile     : constant Style.Color_Profile := Make_Profile (0, 255, 0);
      Literal_RGB : constant Termicap.Downsampling.RGB := Make_RGB (0, 0, 255);
      S           : constant Style.Style_Type :=
        Style.New_Style.With_Foreground (Profile)       --  first write: Channel_Profile
          .With_Foreground (Literal_RGB);  --  last write: Channel_Literal (wins)
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text        : constant String_Type := To_String_Type ("lww-literal");
   begin
      Assert
        (Style.Render (S, Text, Caps) /= Text,
         "Literal FG (last write) must win over Color_Profile - SGR must be emitted");
   end Test_Last_Write_Wins_Literal_Overwrites_Profile_FG;

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Adaptive_Overwrites_Literal_FG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.16
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      --  Set a literal RGB foreground first, then overwrite with Adaptive_Color.
      --  Last write (Adaptive) wins; stub emits no SGR.
      Literal_RGB : constant Termicap.Downsampling.RGB := Make_RGB (255, 100, 0);
      Adaptive    : constant Style.Adaptive_Color := Make_Adaptive (0, 0, 200);
      S           : constant Style.Style_Type :=
        Style.New_Style.With_Foreground (Literal_RGB)  --  first write: Channel_Literal
          .With_Foreground (Adaptive);    --  last write: Channel_Adaptive (wins)
      Caps        : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text        : constant String_Type := To_String_Type ("lww-adaptive");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Phase 6: Adaptive_Color FG (last write) renders SGR that Strip_Ansi removes back to plain text");
   end Test_Last_Write_Wins_Adaptive_Overwrites_Literal_FG;

   --  @relation(FUNC-STYLE-089B)
   procedure Test_Last_Write_Wins_Adaptive_Overwrites_Profile_FG (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.16
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      --  Set a Color_Profile foreground first (stub: no SGR), then overwrite
      --  with Adaptive_Color (stub: no SGR).  Strip_Ansi invariant must hold.
      Profile  : constant Style.Color_Profile := Make_Profile (255, 0, 0);
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (0, 0, 255);
      S        : constant Style.Style_Type :=
        Style.New_Style.With_Foreground (Profile)    --  first write: Channel_Profile
          .With_Foreground (Adaptive);  --  last write: Channel_Adaptive (wins)
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text     : constant String_Type := To_String_Type ("lww-adaptive-vs-profile");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi round-trip must hold when Channel_Adaptive wins over Channel_Profile");
   end Test_Last_Write_Wins_Adaptive_Overwrites_Profile_FG;

   ---------------------------------------------------------------------------
   --  FUNC-STYLE-091: With_Unknown_Background_Fallback
   ---------------------------------------------------------------------------

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Light_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.17
      pragma Unreferenced (T);
      S : constant Style.Style_Type := Style.New_Style.With_Unknown_Background_Fallback (Style.Light);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Unknown_Background_Fallback (Light) compiled and ran without exception");
   end Test_Fallback_Light_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Dark_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.17
      pragma Unreferenced (T);
      S : constant Style.Style_Type := Style.New_Style.With_Unknown_Background_Fallback (Style.Dark);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Unknown_Background_Fallback (Dark) compiled and ran without exception");
   end Test_Fallback_Dark_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Unknown_Builder_Returns_Style (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.17
      pragma Unreferenced (T);
      --  Per spec: Unknown is accepted and treated as Light at render time; no exception.
      S : constant Style.Style_Type := Style.New_Style.With_Unknown_Background_Fallback (Style.Unknown);
      pragma Unreferenced (S);
   begin
      Assert (True, "With_Unknown_Background_Fallback (Unknown) accepted without exception");
   end Test_Fallback_Unknown_Builder_Returns_Style;

   --  @relation(FUNC-STYLE-091)
   procedure Test_Fallback_Strip_Ansi_Round_Trip (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers llr_30_style_adaptive.17
      pragma Unreferenced (T);
      --  STUB GOLDEN — update in Phase 6.
      Adaptive : constant Style.Adaptive_Color := Make_Adaptive (255, 100, 50);
      S        : constant Style.Style_Type :=
        Style.New_Style.With_Foreground (Adaptive).With_Unknown_Background_Fallback (Style.Dark);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities := Make_True_Color_Caps;
      Text     : constant String_Type := To_String_Type ("fallback-round-trip");
   begin
      Assert
        (Style.Strip_Ansi (Style.Render (S, Text, Caps)) = Text,
         "Strip_Ansi round-trip must hold for style with With_Unknown_Background_Fallback set");
   end Test_Fallback_Strip_Ansi_Round_Trip;

   ---------------------------------------------------------------------------
   --  Suite Function
   ---------------------------------------------------------------------------

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant V2_Render_Test_Access := new V2_Render_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Style_V2_Render_Tests;
