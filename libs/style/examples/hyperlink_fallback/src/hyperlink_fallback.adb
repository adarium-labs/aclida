-------------------------------------------------------------------------------
--  Hyperlink Fallback Example — Aclida.Style
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements covered:
--    @relation(FUNC-STYLE-030)  Hyperlink_Fallback enumeration
--    @relation(FUNC-STYLE-031)  Hyperlink (total form — never raises)
--    @relation(FUNC-STYLE-032)  Four-state Hyperlinks_Support policy
--    @relation(FUNC-STYLE-033)  OSC 8 emission for Supported on a TTY destination
--    @relation(FUNC-STYLE-034)  Plain_Text fallback
--    @relation(FUNC-STYLE-035)  Text_Then_URL fallback
--    @relation(FUNC-STYLE-036)  URL validation rejects control chars / ESC-backslash
--    @relation(FUNC-STYLE-037)  Try_Hyperlink returns Hyperlink_Result with Err detail
--
--  Usage:
--    alr build
--    ./bin/hyperlink_fallback

with Ada.Text_IO;
with Ada.Strings.Unbounded;

with String_Types;        use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.DA1;
with Termicap.Hyperlinks; use Termicap.Hyperlinks;
with Termicap.Terminal_Id;
with Termicap.Unicode;

with Aclida.Style; use Aclida.Style;

procedure Hyperlink_Fallback is

   ---------------------------------------------------------------------------
   --  Helper: build a deterministic Terminal_Capabilities with a given
   --  Hyperlinks_Support value.
   ---------------------------------------------------------------------------

   function Make_Caps
     (Support    : Termicap.Hyperlinks.Hyperlinks_Support;
      TTY_Stdout : Boolean := True) return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => False,
           TTY_Stdout => TTY_Stdout,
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
           DA1        => (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]),
           Hyperlinks =>
             (Support => Support, Provenance => Termicap.Hyperlinks.Env_Unknown, Terminal_Version_Known => False));
   end Make_Caps;

   Caps_Supported         : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Supported);
   Caps_Supported_Non_TTY : constant Termicap.Capabilities.Terminal_Capabilities :=
     Make_Caps (Supported, TTY_Stdout => False);
   Caps_Likely_Supported  : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Likely_Supported);
   Caps_Unknown           : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Unknown);
   Caps_Unsupported       : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Unsupported);

   URL   : constant String_Type := To_String_Type ("https://ada-lang.io/");
   Label : constant String_Type := To_String_Type ("Ada Language Association");

   ---------------------------------------------------------------------------
   --  Helper to print one Hyperlink result.
   ---------------------------------------------------------------------------

   procedure Show (Description : String; Output : String_Type) is
   begin
      Ada.Text_IO.Put_Line (Description & ": " & To_Latin_1 (Output));
   end Show;

   ---------------------------------------------------------------------------
   --  Helper: Text with every C0 control character except ESC written as a
   --  visible \xNN escape, so a fallback that carries an invalid URL never
   --  puts a raw control byte (here NUL) on standard output.
   ---------------------------------------------------------------------------

   function Escaped (Text : String) return String is
      Hex : constant String := "0123456789ABCDEF";
   begin
      for I in Text'Range loop
         if Character'Pos (Text (I)) < 32 and then Text (I) /= ASCII.ESC then
            return
              Text (Text'First .. I - 1)
              & "\x"
              & Hex (Character'Pos (Text (I)) / 16 + 1)
              & Hex (Character'Pos (Text (I)) mod 16 + 1)
              & Escaped (Text (I + 1 .. Text'Last));
         end if;
      end loop;
      return Text;
   end Escaped;

begin
   ---------------------------------------------------------------------------
   --  1. Hyperlink — total form (FUNC-STYLE-031)
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Hyperlink (total form) ===");

   --  Supported on a TTY → emit OSC 8 sequence (FUNC-STYLE-032/033)
   Show ("Supported    Plain_Text", Hyperlink (URL, Label, Caps_Supported, Plain_Text));

   --  Supported but no TTY destination → plain fallback (FUNC-STYLE-032)
   Show ("Supported-NoTTY Plain_Text", Hyperlink (URL, Label, Caps_Supported_Non_TTY, Plain_Text));

   --  Likely_Supported → passive heuristic only, plain fallback (FUNC-STYLE-032)
   Show ("LikelySupp   Plain_Text", Hyperlink (URL, Label, Caps_Likely_Supported, Plain_Text));

   --  Unknown → treated as Unsupported → Plain_Text fallback (FUNC-STYLE-034)
   Show ("Unknown      Plain_Text", Hyperlink (URL, Label, Caps_Unknown, Plain_Text));

   --  Unsupported + Text_Then_URL fallback (FUNC-STYLE-035)
   Show ("Unsupported  Text_Then_URL", Hyperlink (URL, Label, Caps_Unsupported, Text_Then_URL));

   Ada.Text_IO.New_Line;

   ---------------------------------------------------------------------------
   --  2. Try_Hyperlink — Result form (FUNC-STYLE-037)
   ---------------------------------------------------------------------------

   Ada.Text_IO.Put_Line ("=== Try_Hyperlink (Result form) ===");

   --  Happy path: valid URL + Supported → Ok with OSC 8 output
   declare
      R : constant Hyperlink_Result := Try_Hyperlink (URL, Label, Caps_Supported, Plain_Text);
   begin
      if Hyperlink_Results.Is_Ok (R) then
         Ada.Text_IO.Put_Line ("Valid URL + Supported -> Ok: " & To_Latin_1 (Hyperlink_Results.Unwrap (R)));
      end if;
   end;

   --  Fallback path: valid URL + Unknown → Ok with fallback string
   declare
      R : constant Hyperlink_Result := Try_Hyperlink (URL, Label, Caps_Unknown, Text_Then_URL);
   begin
      if Hyperlink_Results.Is_Ok (R) then
         Ada.Text_IO.Put_Line ("Valid URL + Unknown -> Ok (fallback): " & To_Latin_1 (Hyperlink_Results.Unwrap (R)));
      end if;
   end;

   --  Error path: URL with embedded control character → Err (FUNC-STYLE-036)
   declare
      Bad_URL : constant String_Type := To_String_Type ("https://example.com/" & ASCII.NUL & "bad");
      R       : constant Hyperlink_Result := Try_Hyperlink (Bad_URL, Label, Caps_Supported, Plain_Text);
   begin
      if Hyperlink_Results.Is_Err (R) then
         declare
            Err : constant Hyperlink_Error_Record := Hyperlink_Results.Unwrap_Err (R);
         begin
            Ada.Text_IO.Put_Line
              ("Control-char URL -> Err, Kind = " & Err.Kind'Image & ", Index =" & Err.Offending_Index'Image);
         end;
      end if;
   end;

   --  Hyperlink (total) swallows the same error silently, applying fallback
   declare
      Bad_URL  : constant String_Type := To_String_Type ("https://example.com/" & ASCII.NUL & "bad");
      Fallback : constant String_Type := Hyperlink (Bad_URL, Label, Caps_Supported, Text_Then_URL);
   begin
      Ada.Text_IO.Put_Line
        ("Control-char URL via Hyperlink (total), Text_Then_URL: " & Escaped (To_Latin_1 (Fallback)));
   end;
end Hyperlink_Fallback;
