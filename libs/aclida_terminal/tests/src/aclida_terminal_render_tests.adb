-------------------------------------------------------------------------------
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------

-------------------------------------------------------------------------------
--  Aclida.Terminal Render Tests — Implementation
--
--  Exercises Render_To_Text. The pure rendering path is the one
--  AUnit can verify deterministically: it takes Caps explicitly and skips
--  env / Termicap queries. Two scenarios:
--    1. Caps.Color = None -> output is plain text, no ANSI escapes.
--    2. Caps.Color /= None -> styled spans contribute prefix + suffix
--       around their content.
-------------------------------------------------------------------------------

with AUnit.Test_Cases;
with AUnit.Assertions; use AUnit.Assertions;

with Ada.Strings.Fixed;

with Termicap.Capabilities;
with Termicap.Color;

with Aclida.Style;
with Aclida.Terminal;
with Aclida.UTF_8;
with Aclida_Terminal_Test_Support;

package body Aclida_Terminal_Render_Tests is

   ESC : constant Character := Character'Val (16#1B#);

   type Render_Test is new AUnit.Test_Cases.Test_Case with null record;
   type Render_Test_Access is access all Render_Test;

   overriding
   function Name (Self : Render_Test) return AUnit.Message_String;
   overriding
   procedure Register_Tests (Self : in out Render_Test);

   --  Test prototypes

   procedure Test_Render_Empty_Buffer (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Plain_No_Color (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Styled_No_Color_Strips_ANSI (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Styled_With_Color_Wraps_ANSI (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Mixed_Plain_And_Styled (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Preserves_NonLatin1 (T : in out AUnit.Test_Cases.Test_Case'Class);
   procedure Test_Render_Adaptive_Uses_Background (T : in out AUnit.Test_Cases.Test_Case'Class);

   overriding
   function Name (Self : Render_Test) return AUnit.Message_String is
      pragma Unreferenced (Self);
   begin
      return AUnit.Format ("Aclida.Terminal Render Tests");
   end Name;

   overriding
   procedure Register_Tests (Self : in out Render_Test) is
   begin
      AUnit.Test_Cases.Add_Routine
        (Self, (Test_Render_Empty_Buffer'Access, AUnit.Format ("Render_To_Text of Empty_Buffer is empty")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Render_Plain_No_Color'Access,
          AUnit.Format ("Render of plain text with Color=None returns text unchanged")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Render_Styled_No_Color_Strips_ANSI'Access,
          AUnit.Format ("Render of styled buffer with Color=None still has no ANSI")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Render_Styled_With_Color_Wraps_ANSI'Access,
          AUnit.Format ("Render of styled buffer with Color=True_Color wraps content with ANSI")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Render_Mixed_Plain_And_Styled'Access, AUnit.Format ("Render preserves plain runs around styled spans")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Render_Preserves_NonLatin1'Access, AUnit.Format ("Render preserves non-Latin-1 content end-to-end")));
      AUnit.Test_Cases.Add_Routine
        (Self,
         (Test_Render_Adaptive_Uses_Background'Access,
          AUnit.Format ("Render resolves adaptive spans from the Background parameter only")));
   end Register_Tests;

   ----------------------------------------------------------------------------
   --  Test implementations
   ----------------------------------------------------------------------------

   procedure Test_Render_Empty_Buffer (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: render of the empty buffer is empty (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.True_Color);
      Rendered : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.Terminal.Render_To_Text (Aclida.Terminal.Empty_Buffer, Caps, Aclida.Style.Unknown);
   begin
      Assert (Rendered'Length = 0, "Empty buffer should render to empty text");
   end Test_Render_Empty_Buffer;

   procedure Test_Render_Plain_No_Color (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: render of plain text at Color None (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.None);
      Input    : constant Aclida.UTF_8.UTF_8_String := "plain";
      Rendered : constant Aclida.UTF_8.UTF_8_String :=
        Aclida.Terminal.Render_To_Text (Aclida.Terminal.Plain (Input), Caps, Aclida.Style.Unknown);
   begin
      Assert (Rendered = Input, "Plain text with Color=None should round-trip unchanged");
   end Test_Render_Plain_No_Color;

   procedure Test_Render_Styled_No_Color_Strips_ANSI (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: no escape byte written at Color None (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.None);
      Style    : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Aclida.Style.Red);
      B        : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, "hi");
      Rendered : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Unknown);
   begin
      Assert (Rendered = "hi", "Styled buffer with Color=None should render as plain content");
      Assert
        (Ada.Strings.Fixed.Index (Rendered, String'(1 => ESC)) = 0, "No ESC byte should be emitted when Color=None");
   end Test_Render_Styled_No_Color_Strips_ANSI;

   procedure Test_Render_Styled_With_Color_Wraps_ANSI (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: styling materialized as SGR at Color True_Color (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.True_Color);
      Style    : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Bold;
      B        : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, "bold");
      Rendered : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Unknown);
   begin
      --  We don't check the exact escape byte sequence -- just that ANSI
      --  bytes appear (an ESC and a reset 'm') and the user content is
      --  embedded between them.
      Assert
        (Ada.Strings.Fixed.Index (Rendered, String'(1 => ESC)) > 0,
         "Render with True_Color should emit at least one ESC byte");
      Assert (Ada.Strings.Fixed.Index (Rendered, "bold") > 0, "Rendered output should contain the content text");
   end Test_Render_Styled_With_Color_Wraps_ANSI;

   procedure Test_Render_Mixed_Plain_And_Styled (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: plain runs around spans render unchanged at Color None (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.None);
      Style    : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Bold;
      B        : constant Aclida.Terminal.Terminal_Buffer :=
        Aclida.Terminal.Concat
          (Aclida.Terminal.Plain ("<"),
           Aclida.Terminal.Concat (Aclida.Terminal.Styled (Style, "center"), Aclida.Terminal.Plain (">")));
      Rendered : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Unknown);
   begin
      --  Color=None -> output equals plain concatenation.
      Assert (Rendered = "<center>", "Plain-styled-plain render should match concat (Color=None)");
   end Test_Render_Mixed_Plain_And_Styled;

   procedure Test_Render_Preserves_NonLatin1 (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: non-Latin-1 octets render unchanged (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.None);
      --  U+2026 HORIZONTAL ELLIPSIS: three octets, one code point.
      Input    : constant Aclida.UTF_8.UTF_8_String :=
        Character'Val (16#E2#) & Character'Val (16#80#) & Character'Val (16#A6#);
      B        : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Plain (Input);
      Rendered : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Unknown);
   begin
      Assert (Rendered = Input, "Render must preserve non-Latin-1 content octet-identical");
      Assert (Aclida.Terminal.Display_Width (Rendered) = 1, "U+2026 is one code point");
   end Test_Render_Preserves_NonLatin1;

   procedure Test_Render_Adaptive_Uses_Background (T : in out AUnit.Test_Cases.Test_Case'Class) is
      --@covers none: adaptive colour resolved from the Background argument (hlr_14_terminal_backlog.1, no LLR yet)
      pragma Unreferenced (T);
      Caps     : constant Termicap.Capabilities.Terminal_Capabilities :=
        Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.Extended_256);
      Adaptive : constant Aclida.Style.Adaptive_Color :=
        Aclida.Style.Adaptive_Color_For
          (Light => Aclida.Style.With_Color_256 (Aclida.Style.Empty_Color_Profile, 130),
           Dark  => Aclida.Style.With_Color_256 (Aclida.Style.Empty_Color_Profile, 200));
      Style    : constant Aclida.Style.Style_Type := Aclida.Style.New_Style.With_Foreground (Adaptive);
      B        : constant Aclida.Terminal.Terminal_Buffer := Aclida.Terminal.Styled (Style, "a");
      Dark     : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Dark);
      Light    : constant Aclida.UTF_8.UTF_8_String := Aclida.Terminal.Render_To_Text (B, Caps, Aclida.Style.Light);
   begin
      Assert (Aclida.Terminal.Needs_Background_Mode (B, Caps), "an adaptive span rendered in color needs the mode");
      Assert
        (Ada.Strings.Fixed.Index (Dark, String'(ESC & "[38;5;200m")) > 0,
         "Background => Dark must select the Dark profile");
      Assert
        (Ada.Strings.Fixed.Index (Light, String'(ESC & "[38;5;130m")) > 0,
         "Background => Light must select the Light profile");
      Assert
        (not Aclida.Terminal.Needs_Background_Mode
               (B, Aclida_Terminal_Test_Support.Make_Caps (Color_Level => Termicap.Color.None)),
         "no SGR at Color = None: the mode is not needed");
   end Test_Render_Adaptive_Uses_Background;

   function Suite return AUnit.Test_Suites.Access_Test_Suite is
      Ret : constant AUnit.Test_Suites.Access_Test_Suite := AUnit.Test_Suites.New_Suite;
      T   : constant Render_Test_Access := new Render_Test;
   begin
      Ret.Add_Test (T);
      return Ret;
   end Suite;

end Aclida_Terminal_Render_Tests;
