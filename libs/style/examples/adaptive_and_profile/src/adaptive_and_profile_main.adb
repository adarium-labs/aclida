-------------------------------------------------------------------------------
--  Adaptive And Profile Example — Aclida.Style v2
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements covered:
--    @relation(FUNC-STYLE-060)  Background_Mode native ternary enumeration
--    @relation(FUNC-STYLE-061)  Background detection cache + strategy mutators
--    @relation(FUNC-STYLE-063)  Current_Background_Mode lazy accessor
--    @relation(FUNC-STYLE-070)  Color_Profile value type
--    @relation(FUNC-STYLE-071)  Empty_Color_Profile constant
--    @relation(FUNC-STYLE-072)  With_True_Color (Profile, Color_Value : RGB)
--    @relation(FUNC-STYLE-073)  With_True_Color (Profile, Hex_String) + Color_Profile_Result
--    @relation(FUNC-STYLE-074)  With_Color_256 slot setter
--    @relation(FUNC-STYLE-077)  With_Foreground (Style_Type, Color_Profile)
--    @relation(FUNC-STYLE-080)  Adaptive_Color value type
--    @relation(FUNC-STYLE-082)  Adaptive_Color_For (Light => ..., Dark => ...)
--    @relation(FUNC-STYLE-084)  With_Foreground (Style_Type, Adaptive_Color)
--    @relation(FUNC-STYLE-086)  Adaptive render picks profile from Background_Mode
--    @relation(FUNC-STYLE-087)  Unknown-mode fallback to Light/Dark profile
--    @relation(FUNC-STYLE-091)  With_Unknown_Background_Fallback builder
--
--  Scenario:
--    A "Warning" message whose foreground color adapts to the terminal's
--    background theme.
--
--    Light background → dark amber (#B8860B, xterm-256 index 136) — readable
--                       on pale backgrounds.
--    Dark  background → bright gold (RGB 255,215,0; xterm-256 index 220).
--
--    Three capability levels are demonstrated: True_Color, Extended_256, and
--    the host terminal (via the default Capabilities parameter of Render).
--
--  NOTE — Phase 5 state of adaptive rendering:
--    Color_Profile and Adaptive_Color values are stored in Channel_Profile /
--    Channel_Adaptive channels and reach Render correctly.  The body-level
--    background-detection cache (tech-spec §4.4) is completed in Phase 6.
--    Until Phase 6 lands, Render resolves adaptive channels via the Unknown
--    path, falling back to the Light profile per With_Unknown_Background_Fallback.
--    Re-run after Phase 6 to observe genuine dark/light profile selection.
--
--  Usage:
--    alr build
--    ./bin/adaptive_and_profile_main

with Ada.Text_IO;
with Ada.Strings.Unbounded;

with String_Types; use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.DA1;
with Termicap.Downsampling;
with Termicap.Terminal_Id;
with Termicap.Unicode;

with Aclida.Style; use Aclida.Style;

procedure Adaptive_And_Profile_Main is

   ---------------------------------------------------------------------------
   --  Deterministic capability snapshots — no OS I/O, stable output.
   ---------------------------------------------------------------------------

   True_Color_Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
     Termicap.Capabilities.Assemble
       (TTY_Stdin  => False,
        TTY_Stdout => True,
        TTY_Stderr => True,
        Color      => Termicap.Color.True_Color,
        Size       => (Rows => 24, Columns => 80, Pixel_Width => 0, Pixel_Height => 0),
        Unicode    => Termicap.Unicode.Extended,
        Identity   =>
          (Kind            => Termicap.Terminal_Id.Unknown,
           Program_Name    => Ada.Strings.Unbounded.Null_Unbounded_String,
           Program_Version => Ada.Strings.Unbounded.Null_Unbounded_String,
           Term_Value      => Ada.Strings.Unbounded.Null_Unbounded_String,
           Is_Multiplexer  => False),
        DA1        => (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]));

   Color_256_Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
     Termicap.Capabilities.Assemble
       (TTY_Stdin  => False,
        TTY_Stdout => True,
        TTY_Stderr => True,
        Color      => Termicap.Color.Extended_256,
        Size       => (Rows => 24, Columns => 80, Pixel_Width => 0, Pixel_Height => 0),
        Unicode    => Termicap.Unicode.Extended,
        Identity   =>
          (Kind            => Termicap.Terminal_Id.Unknown,
           Program_Name    => Ada.Strings.Unbounded.Null_Unbounded_String,
           Program_Version => Ada.Strings.Unbounded.Null_Unbounded_String,
           Term_Value      => Ada.Strings.Unbounded.Null_Unbounded_String,
           Is_Multiplexer  => False),
        DA1        => (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]));

   ---------------------------------------------------------------------------
   --  Feature B — Color_Profile slot setters
   --  @relation(FUNC-STYLE-070)  @relation(FUNC-STYLE-071)
   ---------------------------------------------------------------------------

   --  Dark-terminal profile: bright gold.
   --  Step 1 — With_True_Color (RGB struct): sets True_Color slot.
   --  Step 2 — With_Color_256: adds a 256-color fallback (xterm index 220).
   --  @relation(FUNC-STYLE-072)
   --  @relation(FUNC-STYLE-074)
   Dark_Profile : constant Color_Profile := 
     With_Color_256
       (With_True_Color (Empty_Color_Profile, Termicap.Downsampling.RGB'(Red => 255, Green => 215, Blue => 0)), 220);

   --  Light-terminal profile: dark amber — parsed from a hex string.
   --  With_True_Color (hex) returns Color_Profile_Result; check Is_Ok first.
   --  @relation(FUNC-STYLE-073)
   Amber_Hex_Result : constant Color_Profile_Result :=
     With_True_Color (Empty_Color_Profile, To_String_Type ("#B8860B"));

   --  "#B8860B" is a well-formed 6-digit hex literal so Is_Ok is always True.
   --  The else branch uses Empty_Color_Profile as a safe no-op default.
   Light_Profile_Base : constant Color_Profile :=
     (if Is_Ok (Amber_Hex_Result) then Get_Profile (Amber_Hex_Result) else Empty_Color_Profile);

   --  Add a 256-color fallback (xterm dark-goldenrod index 136).
   --  @relation(FUNC-STYLE-074)
   Light_Profile : constant Color_Profile := With_Color_256 (Light_Profile_Base, 136);

   ---------------------------------------------------------------------------
   --  Feature C — Adaptive_Color pairing Light and Dark profiles
   --  @relation(FUNC-STYLE-082)
   ---------------------------------------------------------------------------

   Warning_Adaptive : constant Adaptive_Color := Adaptive_Color_For (Light => Light_Profile, Dark => Dark_Profile);

   ---------------------------------------------------------------------------
   --  Style_Type — adaptive foreground + Unknown-mode fallback + Bold
   --  @relation(FUNC-STYLE-084)  With_Foreground (Adaptive_Color)
   --  @relation(FUNC-STYLE-091)  With_Unknown_Background_Fallback
   ---------------------------------------------------------------------------

   Warning_Style : constant Style_Type :=
     New_Style.With_Foreground (Warning_Adaptive).With_Unknown_Background_Fallback (Light).With_Bold;

   --  A style that pins the Dark_Profile directly — no adaptive selection.
   --  @relation(FUNC-STYLE-077)  With_Foreground (Color_Profile)
   Gold_Profile_Style : constant Style_Type := New_Style.With_Foreground (Dark_Profile).With_Italic;

begin
   Ada.Text_IO.Put_Line ("=== Color_Profile construction ===");
   Ada.Text_IO.Put_Line ("Hex parse ok (""#B8860B""): " & Boolean'Image (Is_Ok (Amber_Hex_Result)));
   Ada.Text_IO.New_Line;

   Ada.Text_IO.Put_Line ("=== Background detection cache API ===");
   --  @relation(FUNC-STYLE-063)
   Ada.Text_IO.Put_Line ("Current_Background_Mode (lazy detect): " & Background_Mode'Image (Current_Background_Mode));
   Ada.Text_IO.Put_Line
     ("Current strategy: " & Background_Detection_Strategy'Image (Current_Background_Detection_Strategy));

   --  @relation(FUNC-STYLE-061)
   Set_Background_Detection_Strategy (Always_Check);
   Ada.Text_IO.Put_Line
     ("After Set_Background_Detection_Strategy (Always_Check): "
      & Background_Detection_Strategy'Image (Current_Background_Detection_Strategy));

   Refresh_Background_Cache;
   Ada.Text_IO.Put_Line ("After Refresh_Background_Cache, mode: " & Background_Mode'Image (Current_Background_Mode));

   Set_Background_Detection_Strategy (Cached_With_Auto_Invalidation);
   Ada.Text_IO.New_Line;

   Ada.Text_IO.Put_Line ("=== Render — True_Color capabilities ===");
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Warning_Style, To_String_Type ("! Warning (adaptive)"), True_Color_Caps)));
   Ada.Text_IO.Put_Line
     (To_Latin_1 (Render (Gold_Profile_Style, To_String_Type ("! Warning (profile direct)"), True_Color_Caps)));
   Ada.Text_IO.New_Line;

   Ada.Text_IO.Put_Line ("=== Render — Extended_256 capabilities ===");
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Warning_Style, To_String_Type ("! Warning (adaptive)"), Color_256_Caps)));
   Ada.Text_IO.Put_Line
     (To_Latin_1 (Render (Gold_Profile_Style, To_String_Type ("! Warning (profile direct)"), Color_256_Caps)));
   Ada.Text_IO.New_Line;

   Ada.Text_IO.Put_Line ("=== Render — host terminal capabilities ===");
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Warning_Style, To_String_Type ("! Warning (adaptive)"))));
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Gold_Profile_Style, To_String_Type ("! Warning (profile direct)"))));

end Adaptive_And_Profile_Main;
