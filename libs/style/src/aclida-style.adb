--------------------------------------------------------------------------------
--  Aclida.Style - Styled Output Companion Crate for Aclida
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--------------------------------------------------------------------------------

--  Package body: Aclida.Style
--
--  SPARK Status: Off (Phase 6 implementation)

with Ada.Characters.Latin_1;
with Termicap.Color;      use Termicap.Color;
with Termicap.Hyperlinks; use Termicap.Hyperlinks;

package body Aclida.Style is

   ---------------------------------------------------------------------------
   --  Internal helpers
   ---------------------------------------------------------------------------

   ESC : constant Character := Ada.Characters.Latin_1.ESC;

   --  Append the decimal image of N to the Latin-1 accumulator Buf.
   procedure Append_Natural (Buf : in out String; Last : in out Natural; N : Natural) is
      Image : constant String := N'Image;
   begin
      --  'Image always has a leading space for non-negative; strip it.
      for I in Image'First + 1 .. Image'Last loop
         Last := Last + 1;
         Buf (Last) := Image (I);
      end loop;
   end Append_Natural;

   --  Append a single character to accumulator.
   procedure Append_Char (Buf : in out String; Last : in out Natural; C : Character) is
   begin
      Last := Last + 1;
      Buf (Last) := C;
   end Append_Char;

   ---------------------------------------------------------------------------
   --  SGR code mapping for Attribute values
   ---------------------------------------------------------------------------

   function SGR_Code (Attr : Attribute) return Natural is
   begin
      case Attr is
         when Bold          =>
            return 1;

         when Dim           =>
            return 2;

         when Italic        =>
            return 3;

         when Underline     =>
            return 4;

         when Blink         =>
            return 5;

         when Reverse_Video =>
            return 7;

         when Strikethrough =>
            return 9;
      end case;
   end SGR_Code;

   ---------------------------------------------------------------------------
   --  New_Style
   --  @relation(FUNC-STYLE-011)
   ---------------------------------------------------------------------------

   function New_Style return Style_Type is
   begin
      return Default_Style;
   end New_Style;

   ---------------------------------------------------------------------------
   --  With_Foreground — RGB overload
   --  @relation(FUNC-STYLE-012)
   ---------------------------------------------------------------------------

   function With_Foreground (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Has_Foreground := True;
      Result.Foreground_Color := (Level => Termicap.Color.True_Color, RGB_Value => Color_Value);
      return Result;
   end With_Foreground;

   ---------------------------------------------------------------------------
   --  With_Foreground — Color_Index_256 overload
   --  @relation(FUNC-STYLE-012)
   ---------------------------------------------------------------------------

   function With_Foreground
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type
   is
      Result : Style_Type := Style_Value;
   begin
      Result.Has_Foreground := True;
      if Color_Value in Termicap.Downsampling.Color_Index_16 then
         Result.Foreground_Color := (Level => Termicap.Color.Basic_16, Index_16 => Color_Value);
      else
         Result.Foreground_Color := (Level => Termicap.Color.Extended_256, Index_256 => Color_Value);
      end if;
      return Result;
   end With_Foreground;

   ---------------------------------------------------------------------------
   --  With_Background — RGB overload
   --  @relation(FUNC-STYLE-013)
   ---------------------------------------------------------------------------

   function With_Background (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.RGB) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Has_Background := True;
      Result.Background_Color := (Level => Termicap.Color.True_Color, RGB_Value => Color_Value);
      return Result;
   end With_Background;

   ---------------------------------------------------------------------------
   --  With_Background — Color_Index_256 overload
   --  @relation(FUNC-STYLE-013)
   ---------------------------------------------------------------------------

   function With_Background
     (Style_Value : Style_Type; Color_Value : Termicap.Downsampling.Color_Index_256) return Style_Type
   is
      Result : Style_Type := Style_Value;
   begin
      Result.Has_Background := True;
      if Color_Value in Termicap.Downsampling.Color_Index_16 then
         Result.Background_Color := (Level => Termicap.Color.Basic_16, Index_16 => Color_Value);
      else
         Result.Background_Color := (Level => Termicap.Color.Extended_256, Index_256 => Color_Value);
      end if;
      return Result;
   end With_Background;

   ---------------------------------------------------------------------------
   --  With_Attribute
   --  @relation(FUNC-STYLE-015)
   ---------------------------------------------------------------------------

   function With_Attribute (Style_Value : Style_Type; Attribute_Value : Attribute) return Style_Type is
      Result : Style_Type := Style_Value;
   begin
      Result.Attributes (Attribute_Value) := True;
      return Result;
   end With_Attribute;

   function With_Bold (Style_Value : Style_Type) return Style_Type is
   begin
      return With_Attribute (Style_Value, Bold);
   end With_Bold;

   function With_Italic (Style_Value : Style_Type) return Style_Type is
   begin
      return With_Attribute (Style_Value, Italic);
   end With_Italic;

   function With_Underline (Style_Value : Style_Type) return Style_Type is
   begin
      return With_Attribute (Style_Value, Underline);
   end With_Underline;

   ---------------------------------------------------------------------------
   --  Merge
   --  @relation(FUNC-STYLE-016)
   ---------------------------------------------------------------------------

   function Merge (Parent_Style : Style_Type; Child_Style : Style_Type) return Style_Type is
      Result : Style_Type := Parent_Style;
   begin
      --  (a) Foreground: child overrides if it has one
      if Child_Style.Has_Foreground then
         Result.Has_Foreground := True;
         Result.Foreground_Color := Child_Style.Foreground_Color;
      end if;

      --  (b) Background: child overrides if it has one
      if Child_Style.Has_Background then
         Result.Has_Background := True;
         Result.Background_Color := Child_Style.Background_Color;
      end if;

      --  (c) Attributes: element-wise OR
      for Attr in Attribute loop
         Result.Attributes (Attr) := Parent_Style.Attributes (Attr) or else Child_Style.Attributes (Attr);
      end loop;

      return Result;
   end Merge;

   ---------------------------------------------------------------------------
   --  Render
   --  @relation(FUNC-STYLE-020)
   --  @relation(FUNC-STYLE-021)
   --  @relation(FUNC-STYLE-022)
   --  @relation(FUNC-STYLE-023)
   --  @relation(FUNC-STYLE-024)
   --  @relation(FUNC-STYLE-025)
   --  @relation(FUNC-STYLE-026)
   --  @relation(FUNC-STYLE-027)
   --  @relation(FUNC-STYLE-028)
   ---------------------------------------------------------------------------

   function Render
     (Style_Value  : Style_Type;
      Text         : String_Type;
      Capabilities : Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get) return String_Type
   is
      Color_Level  : constant Termicap.Color.Color_Level := Capabilities.Color;
      Has_FG       : constant Boolean := Style_Value.Has_Foreground;
      Has_BG       : constant Boolean := Style_Value.Has_Background;
      Has_Any_Attr : Boolean := False;
   begin
      --  FUNC-STYLE-026: Color=None → return Text unchanged regardless.
      if Color_Level = Termicap.Color.None then
         return Text;
      end if;

      for Attr in Attribute loop
         if Style_Value.Attributes (Attr) then
            Has_Any_Attr := True;
         end if;
      end loop;

      --  If nothing to emit, return text unchanged.
      if not Has_Any_Attr and then not Has_FG and then not Has_BG then
         return Text;
      end if;

      --  Build the SGR open sequence in a local Latin-1 buffer.
      --  Max params: 7 attributes (each up to 2 digits + ';') +
      --  FG 38;2;RRR;GGG;BBB (up to 17 chars) +
      --  BG 48;2;RRR;GGG;BBB (up to 17 chars) + ESC [ ... m
      --  Generous bound: 200 chars is more than enough.
      declare
         Sgr_Buf   : String (1 .. 200);
         Sgr_Last  : Natural := 2;
         First     : Boolean := True;
         Sgr_Reset : constant String := [ESC, '[', '0', 'm'];
      begin
         Sgr_Buf (1) := ESC;
         Sgr_Buf (2) := '[';

         --  Attributes first, in ascending Attribute'Pos order
         for Attr in Attribute loop
            if Style_Value.Attributes (Attr) then
               if not First then
                  Append_Char (Sgr_Buf, Sgr_Last, ';');
               end if;
               Append_Natural (Sgr_Buf, Sgr_Last, SGR_Code (Attr));
               First := False;
            end if;
         end loop;

         --  Foreground color (FUNC-STYLE-022: Color_Index_16 stays at Basic_16)
         if Has_FG then
            declare
               DC : Termicap.Downsampling.Downsampled_Color;
            begin
               if Style_Value.Foreground_Color.Level = Termicap.Color.Basic_16 then
                  DC := Style_Value.Foreground_Color;
               elsif Style_Value.Foreground_Color.Level = Termicap.Color.Extended_256 then
                  DC := Termicap.Downsampling.Downsample (Style_Value.Foreground_Color.Index_256, Color_Level);
               else
                  DC := Termicap.Downsampling.Downsample (Style_Value.Foreground_Color.RGB_Value, Color_Level);
               end if;

               case DC.Level is
                  when Termicap.Color.None         =>
                     null;

                  when Termicap.Color.Basic_16     =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     if DC.Index_16 < 8 then
                        Append_Natural (Sgr_Buf, Sgr_Last, 30 + Natural (DC.Index_16));
                     else
                        Append_Natural (Sgr_Buf, Sgr_Last, 90 + Natural (DC.Index_16) - 8);
                     end if;
                     First := False;

                  when Termicap.Color.Extended_256 =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 38);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 5);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.Index_256));
                     First := False;

                  when Termicap.Color.True_Color   =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 38);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 2);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Red));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Green));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Blue));
                     First := False;
               end case;
            end;
         end if;

         --  Background color
         if Has_BG then
            declare
               DC : Termicap.Downsampling.Downsampled_Color;
            begin
               if Style_Value.Background_Color.Level = Termicap.Color.Basic_16 then
                  DC := Style_Value.Background_Color;
               elsif Style_Value.Background_Color.Level = Termicap.Color.Extended_256 then
                  DC := Termicap.Downsampling.Downsample (Style_Value.Background_Color.Index_256, Color_Level);
               else
                  DC := Termicap.Downsampling.Downsample (Style_Value.Background_Color.RGB_Value, Color_Level);
               end if;

               case DC.Level is
                  when Termicap.Color.None         =>
                     null;

                  when Termicap.Color.Basic_16     =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     if DC.Index_16 < 8 then
                        Append_Natural (Sgr_Buf, Sgr_Last, 40 + Natural (DC.Index_16));
                     else
                        Append_Natural (Sgr_Buf, Sgr_Last, 100 + Natural (DC.Index_16) - 8);
                     end if;
                     First := False;

                  when Termicap.Color.Extended_256 =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 48);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 5);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.Index_256));
                     First := False;

                  when Termicap.Color.True_Color   =>
                     if not First then
                        Append_Char (Sgr_Buf, Sgr_Last, ';');
                     end if;
                     Append_Natural (Sgr_Buf, Sgr_Last, 48);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, 2);
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Red));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Green));
                     Append_Char (Sgr_Buf, Sgr_Last, ';');
                     Append_Natural (Sgr_Buf, Sgr_Last, Natural (DC.RGB_Value.Blue));
                     First := False;
               end case;
            end;
         end if;

         Append_Char (Sgr_Buf, Sgr_Last, 'm');

         --  If nothing was actually added (all colors downsampled to None), return Text.
         if Sgr_Last <= 3 then
            --  Only ESC + '[' + 'm' — nothing meaningful
            return Text;
         end if;

         return To_String_Type (Sgr_Buf (1 .. Sgr_Last)) & Text & To_String_Type (Sgr_Reset);
      end;
   end Render;

   ---------------------------------------------------------------------------
   --  Internal URL validation helper
   --  Returns True if the URL is valid; on failure sets Kind and Index.
   ---------------------------------------------------------------------------

   function Validate_URL
     (Url_Text : String_Type; Kind : out Hyperlink_Error_Kind; Bad_Index : out Natural) return Boolean
   is
      Raw : constant String := To_Latin_1 (Url_Text);
   begin
      Kind := Url_Contains_Control_Char;
      Bad_Index := 0;

      --  Check for ESC \ (0x1B 0x5C) two-byte sequence
      for I in Raw'First .. Raw'Last - 1 loop
         if Raw (I) = ESC and then Raw (I + 1) = '\' then
            Kind := Url_Contains_ST_Sequence;
            Bad_Index := I - Raw'First + 1;
            return False;
         end if;
      end loop;

      --  Check for control characters U+0000..U+001F and U+007F
      for I in Raw'Range loop
         declare
            Code : constant Natural := Character'Pos (Raw (I));
         begin
            if Code <= 16#1F# or else Code = 16#7F# then
               Kind := Url_Contains_Control_Char;
               Bad_Index := I - Raw'First + 1;
               return False;
            end if;
         end;
      end loop;

      return True;
   end Validate_URL;

   ---------------------------------------------------------------------------
   --  Internal OSC 8 sequence builder
   ---------------------------------------------------------------------------

   function Build_OSC8 (Url_Text : String_Type; Label_Text : String_Type) return String_Type is
      BEL       : constant Character := Ada.Characters.Latin_1.BEL;
      ST        : constant String := [ESC, '\'];
      --  OSC 8 ; params ; URL ST  label  OSC 8 ; ; ST
      --  Simplest form: params is empty, ST terminator used.
      Osc_Open  : constant String := [ESC, ']'] & "8;;" & To_Latin_1 (Url_Text) & ST;
      Osc_Close : constant String := [ESC, ']'] & "8;;" & ST;
      pragma Unreferenced (BEL);
   begin
      return To_String_Type (Osc_Open) & Label_Text & To_String_Type (Osc_Close);
   end Build_OSC8;

   ---------------------------------------------------------------------------
   --  Hyperlink — Total Form
   --  @relation(FUNC-STYLE-031)
   --  @relation(FUNC-STYLE-032)
   --  @relation(FUNC-STYLE-033)
   --  @relation(FUNC-STYLE-034)
   --  @relation(FUNC-STYLE-035)
   --  @relation(FUNC-STYLE-036)
   ---------------------------------------------------------------------------

   function Hyperlink
     (Url_Text        : String_Type;
      Label_Text      : String_Type;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text) return String_Type
   is
      Support   : constant Termicap.Hyperlinks.Hyperlinks_Support := Capabilities.Hyperlinks.Support;
      Emit_OSC8 : constant Boolean :=
        Support = Termicap.Hyperlinks.Supported or else Support = Termicap.Hyperlinks.Likely_Supported;

      Kind      : Hyperlink_Error_Kind;
      Bad_Index : Natural;
      Url_OK    : constant Boolean := Validate_URL (Url_Text, Kind, Bad_Index);
      pragma Unreferenced (Kind, Bad_Index);
   begin
      if Emit_OSC8 and then Url_OK then
         return Build_OSC8 (Url_Text, Label_Text);
      end if;

      --  Fallback
      case Fallback_Policy is
         when Plain_Text    =>
            return Label_Text;

         when Text_Then_URL =>
            return Label_Text & To_String_Type (" (") & Url_Text & To_String_Type (")");
      end case;
   end Hyperlink;

   ---------------------------------------------------------------------------
   --  Try_Hyperlink — Diagnostic Result Form
   --  @relation(FUNC-STYLE-037)
   ---------------------------------------------------------------------------

   function Try_Hyperlink
     (Url_Text        : String_Type;
      Label_Text      : String_Type;
      Capabilities    : Termicap.Capabilities.Terminal_Capabilities;
      Fallback_Policy : Hyperlink_Fallback := Plain_Text) return Hyperlink_Result
   is
      Support   : constant Termicap.Hyperlinks.Hyperlinks_Support := Capabilities.Hyperlinks.Support;
      Emit_OSC8 : constant Boolean :=
        Support = Termicap.Hyperlinks.Supported or else Support = Termicap.Hyperlinks.Likely_Supported;

      Kind      : Hyperlink_Error_Kind;
      Bad_Index : Natural;
      Url_OK    : constant Boolean := Validate_URL (Url_Text, Kind, Bad_Index);
   begin
      --  Error path: URL validation failed
      if not Url_OK then
         return Hyperlink_Results.Err ((Kind => Kind, Offending_Index => Bad_Index));
      end if;

      --  Happy path: emit OSC 8
      if Emit_OSC8 then
         return Hyperlink_Results.Ok (Build_OSC8 (Url_Text, Label_Text));
      end if;

      --  Fallback path: no OSC 8 capability
      case Fallback_Policy is
         when Plain_Text    =>
            return Hyperlink_Results.Ok (Label_Text);

         when Text_Then_URL =>
            return Hyperlink_Results.Ok (Label_Text & To_String_Type (" (") & Url_Text & To_String_Type (")"));
      end case;
   end Try_Hyperlink;

   ---------------------------------------------------------------------------
   --  Strip_Ansi
   --  @relation(FUNC-STYLE-040)
   --  @relation(FUNC-STYLE-041)
   --  @relation(FUNC-STYLE-042)
   --  @relation(FUNC-STYLE-043)
   --  @relation(FUNC-STYLE-044)
   --  @relation(FUNC-STYLE-045)
   --  @relation(FUNC-STYLE-046)
   ---------------------------------------------------------------------------

   function Strip_Ansi (Input_Text : String_Type) return String_Type is
      Raw    : constant String := To_Latin_1 (Input_Text);
      --  Output buffer — at most as long as input.
      Buf    : String (1 .. Raw'Length);
      B_Last : Natural := 0;
      I      : Positive := Raw'First;

      procedure Emit (C : Character) is
      begin
         B_Last := B_Last + 1;
         Buf (B_Last) := C;
      end Emit;
   begin
      while I <= Raw'Last loop
         if Raw (I) = ESC then
            --  Lone ESC at end — drop it (FUNC-STYLE-045)
            if I = Raw'Last then
               I := I + 1;

            else
               declare
                  Next : constant Character := Raw (I + 1);
               begin
                  --  CSI: ESC [ ... final-byte (0x40..0x7E)
                  --  @relation(FUNC-STYLE-041)
                  if Next = '[' then
                     I := I + 2;
                     while I <= Raw'Last
                       and then (Character'Pos (Raw (I)) < 16#40# or else Character'Pos (Raw (I)) > 16#7E#)
                     loop
                        I := I + 1;
                     end loop;
                     if I <= Raw'Last then
                        I := I + 1;  --  consume final byte

                     end if;

                  --  OSC: ESC ] ... BEL or ESC \
                  --  @relation(FUNC-STYLE-042)
                  elsif Next = ']' then
                     I := I + 2;
                     loop
                        exit when I > Raw'Last;
                        if Raw (I) = Ada.Characters.Latin_1.BEL then
                           I := I + 1;
                           exit;
                        elsif Raw (I) = ESC and then I + 1 <= Raw'Last and then Raw (I + 1) = '\' then
                           I := I + 2;
                           exit;
                        else
                           I := I + 1;
                        end if;
                     end loop;

                  --  DCS, SOS, PM, APC: ESC P/X/^/_ ... ESC \
                  --  @relation(FUNC-STYLE-043)
                  elsif Next = 'P' or else Next = 'X' or else Next = '^' or else Next = '_' then
                     I := I + 2;
                     loop
                        exit when I > Raw'Last;
                        if Raw (I) = ESC and then I + 1 <= Raw'Last and then Raw (I + 1) = '\' then
                           I := I + 2;
                           exit;
                        else
                           I := I + 1;
                        end if;
                     end loop;

                  --  Single-char ESC: ESC followed by 0x40..0x5F
                  --  @relation(FUNC-STYLE-044)
                  elsif Character'Pos (Next) >= 16#40# and then Character'Pos (Next) <= 16#5F# then
                     I := I + 2;

                  else
                     --  Unrecognised: drop ESC byte, rescan next (FUNC-STYLE-045)
                     I := I + 1;
                  end if;
               end;
            end if;
         else
            Emit (Raw (I));
            I := I + 1;
         end if;
      end loop;

      declare
         Result_Str : constant String := Buf (1 .. B_Last);
         R          : constant UTF_8_Decode_Result := From_UTF_8 (Result_Str);
      begin
         if Is_Ok (R) then
            return Get_Value (R);
         else
            return To_String_Type (Result_Str);
         end if;
      end;
   end Strip_Ansi;

   ---------------------------------------------------------------------------
   --  Visible_Width
   --  @relation(FUNC-STYLE-050)
   --  @relation(FUNC-STYLE-051)
   --  @relation(FUNC-STYLE-052)
   ---------------------------------------------------------------------------

   function Visible_Width (Input_Text : String_Type; Width_Config : Umwi.Configuration := Umwi.Default) return Natural
   is
      Stripped : constant String_Type := Strip_Ansi (Input_Text);
      Raw      : constant String := To_Latin_1 (Stripped);
      Counts   : constant Umwi.Counts := Umwi.Count (Umwi.UTF8_String (Raw), Width_Config);
   begin
      return Counts.Width;
   end Visible_Width;

   ---------------------------------------------------------------------------
   --  Hex
   --  @relation(FUNC-STYLE-005)
   ---------------------------------------------------------------------------

   function Hex (Hex_String : String_Type) return Hex_Result is
      Raw : constant String := To_Latin_1 (Hex_String);

      function Hex_Digit (C : Character; Pos : Positive) return Integer is
      begin
         if C in '0' .. '9' then
            return Character'Pos (C) - Character'Pos ('0');
         elsif C in 'a' .. 'f' then
            return Character'Pos (C) - Character'Pos ('a') + 10;
         elsif C in 'A' .. 'F' then
            return Character'Pos (C) - Character'Pos ('A') + 10;
         else
            --  Signal bad digit via returning -1; caller checks.
            pragma Unreferenced (Pos);
            return -1;
         end if;
      end Hex_Digit;

   begin
      --  Check '#' prefix
      if Raw'Length = 0 or else Raw (Raw'First) /= '#' then
         return Hex_Results.Err (Aclida.Errors.Make_Error ("missing # prefix"));
      end if;

      --  Length check: must be 4 (#RGB) or 7 (#RRGGBB)
      if Raw'Length /= 4 and then Raw'Length /= 7 then
         return Hex_Results.Err (Aclida.Errors.Make_Error ("length must be 4 or 7 characters"));
      end if;

      if Raw'Length = 4 then
         --  #RGB — expand each nibble
         declare
            R_Nibble : constant Integer := Hex_Digit (Raw (Raw'First + 1), 2);
            G_Nibble : constant Integer := Hex_Digit (Raw (Raw'First + 2), 3);
            B_Nibble : constant Integer := Hex_Digit (Raw (Raw'First + 3), 4);
         begin
            if R_Nibble < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 2"));
            end if;
            if G_Nibble < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 3"));
            end if;
            if B_Nibble < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 4"));
            end if;
            return
              Hex_Results.Ok
                ((Red   => Termicap.Downsampling.Color_Component (R_Nibble * 16 + R_Nibble),
                  Green => Termicap.Downsampling.Color_Component (G_Nibble * 16 + G_Nibble),
                  Blue  => Termicap.Downsampling.Color_Component (B_Nibble * 16 + B_Nibble)));
         end;
      else
         --  #RRGGBB
         declare
            R1 : constant Integer := Hex_Digit (Raw (Raw'First + 1), 2);
            R2 : constant Integer := Hex_Digit (Raw (Raw'First + 2), 3);
            G1 : constant Integer := Hex_Digit (Raw (Raw'First + 3), 4);
            G2 : constant Integer := Hex_Digit (Raw (Raw'First + 4), 5);
            B1 : constant Integer := Hex_Digit (Raw (Raw'First + 5), 6);
            B2 : constant Integer := Hex_Digit (Raw (Raw'First + 6), 7);
         begin
            if R1 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 2"));
            end if;
            if R2 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 3"));
            end if;
            if G1 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 4"));
            end if;
            if G2 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 5"));
            end if;
            if B1 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 6"));
            end if;
            if B2 < 0 then
               return Hex_Results.Err (Aclida.Errors.Make_Error ("invalid hex digit at position 7"));
            end if;
            return
              Hex_Results.Ok
                ((Red   => Termicap.Downsampling.Color_Component (R1 * 16 + R2),
                  Green => Termicap.Downsampling.Color_Component (G1 * 16 + G2),
                  Blue  => Termicap.Downsampling.Color_Component (B1 * 16 + B2)));
         end;
      end if;
   end Hex;

end Aclida.Style;
