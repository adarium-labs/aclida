-------------------------------------------------------------------------------
--  ANSI Strip and Visible Width Example — Aclida.Style
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements covered:
--    @relation(FUNC-STYLE-040)  Strip_Ansi removes all recognised ANSI sequences
--    @relation(FUNC-STYLE-041)  Strip_Ansi recognises CSI sequences (ESC [ ... final)
--    @relation(FUNC-STYLE-042)  Strip_Ansi recognises OSC sequences (ESC ] ... BEL/ESC-\)
--    @relation(FUNC-STYLE-043)  Strip_Ansi recognises DCS/SOS/PM/APC sequences
--    @relation(FUNC-STYLE-044)  Strip_Ansi recognises single-char ESC sequences
--    @relation(FUNC-STYLE-045)  Strip_Ansi tolerant of malformed / lone ESC bytes
--    @relation(FUNC-STYLE-046)  Strip_Ansi is idempotent
--    @relation(FUNC-STYLE-050)  Visible_Width returns terminal column count
--    @relation(FUNC-STYLE-051)  Visible_Width delegates to umwi for Unicode width
--    @relation(FUNC-STYLE-052)  Visible_Width (Render (S, T, C)) = Visible_Width (T)
--
--  Usage:
--    alr build
--    ./bin/ansi_and_width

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

procedure Ansi_And_Width is

   ---------------------------------------------------------------------------
   --  Deterministic True-color terminal snapshot.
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

   ---------------------------------------------------------------------------
   --  Helper: print a labelled line comparing original, stripped, and width.
   ---------------------------------------------------------------------------

   procedure Show_Strip (Description : String; Input : String_Type) is
      Stripped : constant String_Type := Strip_Ansi (Input);
      Width    : constant Natural := Visible_Width (Input);
   begin
      Ada.Text_IO.Put_Line (Description);
      Ada.Text_IO.Put_Line ("  Input  : " & To_Latin_1 (Input));
      Ada.Text_IO.Put_Line ("  Stripped: " & To_Latin_1 (Stripped));
      Ada.Text_IO.Put_Line ("  Width  : " & Width'Image);
   end Show_Strip;

begin
   ---------------------------------------------------------------------------
   --  1. Strip_Ansi on a pre-built SGR string (CSI sequence) — FUNC-STYLE-041
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Strip_Ansi: CSI (SGR) sequence ===");
   declare
      Raw_SGR : constant String_Type := To_String_Type (ASCII.ESC & "[1;31mHello, World!" & ASCII.ESC & "[0m");
   begin
      Show_Strip ("CSI SGR bold-red", Raw_SGR);
   end;
   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  2. Strip_Ansi via Render round-trip — FUNC-STYLE-027, FUNC-STYLE-040
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Strip_Ansi round-trip via Render ===");
   declare
      Plain_Text  : constant String_Type := To_String_Type ("Ada 2022");
      Style_Value : constant Style_Type :=
        New_Style.With_Foreground (Termicap.Downsampling.RGB'(Red => 0, Green => 128, Blue => 255)).With_Bold;
      Rendered    : constant String_Type := Render (Style_Value, Plain_Text, True_Color_Caps);
      After_Strip : constant String_Type := Strip_Ansi (Rendered);
   begin
      Ada.Text_IO.Put_Line ("  Plain    : " & To_Latin_1 (Plain_Text));
      Ada.Text_IO.Put_Line ("  Rendered : " & To_Latin_1 (Rendered));
      Ada.Text_IO.Put_Line ("  Stripped : " & To_Latin_1 (After_Strip));
      Ada.Text_IO.Put_Line ("  Round-trip equal: " & Boolean'Image (After_Strip = Plain_Text));
   end;
   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  3. Strip_Ansi idempotency — FUNC-STYLE-046
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Strip_Ansi idempotency ===");
   declare
      Raw   : constant String_Type := To_String_Type (ASCII.ESC & "[32mGreen" & ASCII.ESC & "[0m");
      Once  : constant String_Type := Strip_Ansi (Raw);
      Twice : constant String_Type := Strip_Ansi (Once);
   begin
      Ada.Text_IO.Put_Line ("  Idempotent: " & Boolean'Image (Once = Twice));
   end;
   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  4. Strip_Ansi tolerant of malformed lone ESC — FUNC-STYLE-045
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Strip_Ansi: malformed / lone ESC ===");
   declare
      Malformed : constant String_Type := To_String_Type ("before" & ASCII.ESC & "after");
   begin
      Show_Strip ("Lone ESC between words", Malformed);
   end;
   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  5. Visible_Width on plain ASCII — FUNC-STYLE-050
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Visible_Width: plain ASCII ===");
   declare
      Plain : constant String_Type := To_String_Type ("Hello!");
   begin
      Ada.Text_IO.Put_Line ("  """ & To_Latin_1 (Plain) & """ → width " & Visible_Width (Plain)'Image);
   end;
   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  6. Visible_Width on CJK + emoji — FUNC-STYLE-051
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Visible_Width: CJK + emoji (umwi delegation) ===");
   declare
      --  The source text is UTF-8: decode it (To_String_Type would read the
      --  bytes as Latin-1) and write it back with To_UTF_8.
      function Decoded (UTF_8 : String) return String_Type
      is (Get_Value_Or (From_UTF_8 (UTF_8), Empty_String));

      --  "日本語" — three CJK ideographs, each 2 columns wide → width 6
      CJK_Text   : constant String_Type := Decoded ("日本語");
      --  U+1F600 GRINNING FACE — typically 2 columns wide → width 2
      Emoji_Text : constant String_Type := Decoded ("😀");
      Mixed_Text : constant String_Type := Decoded ("Hi日本語😀");
      CJK_Str    : constant String := To_UTF_8 (CJK_Text);
      Emoji_Str  : constant String := To_UTF_8 (Emoji_Text);
      Mixed_Str  : constant String := To_UTF_8 (Mixed_Text);
   begin
      Ada.Text_IO.Put_Line ("  CJK   : """ & CJK_Str & """ → width " & Visible_Width (CJK_Text)'Image);
      Ada.Text_IO.Put_Line ("  Emoji : """ & Emoji_Str & """ → width " & Visible_Width (Emoji_Text)'Image);
      Ada.Text_IO.Put_Line ("  Mixed : """ & Mixed_Str & """ → width " & Visible_Width (Mixed_Text)'Image);
   end;
   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  7. Visible_Width invariant: Visible_Width(Render(S,T,C)) = Visible_Width(T)
   --     FUNC-STYLE-052
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Visible_Width invariant across Render ===");
   declare
      Plain_Text   : constant String_Type := To_String_Type ("Styled text");
      Style_Value  : constant Style_Type :=
        New_Style.With_Foreground (Magenta).With_Background
          (Termicap.Downsampling.RGB'(Red => 20, Green => 20, Blue => 80))
          .With_Underline;
      Rendered     : constant String_Type := Render (Style_Value, Plain_Text, True_Color_Caps);
      Width_Plain  : constant Natural := Visible_Width (Plain_Text);
      Width_Styled : constant Natural := Visible_Width (Rendered);
   begin
      Ada.Text_IO.Put_Line ("  Plain width  : " & Width_Plain'Image);
      Ada.Text_IO.Put_Line ("  Styled width : " & Width_Styled'Image);
      Ada.Text_IO.Put_Line ("  Invariant holds: " & Boolean'Image (Width_Plain = Width_Styled));
   end;
end Ansi_And_Width;
