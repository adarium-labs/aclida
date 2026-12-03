-------------------------------------------------------------------------------
--  Colors and Downsampling Example — Aclida.Style
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements covered:
--    @relation(FUNC-STYLE-005)  Hex "#RRGGBB" / "#RGB" parsing to RGB
--    @relation(FUNC-STYLE-006)  Named 16-color convenience constructors
--    @relation(FUNC-STYLE-007)  No local color model; types from Termicap.Downsampling
--    @relation(FUNC-STYLE-022)  Basic_16 colors kept at Basic_16 level when color != None
--    @relation(FUNC-STYLE-028)  Color downsampling delegated to Termicap.Downsampling
--
--  This example parses several hex color strings, passes them to With_Foreground,
--  then renders the same style at three different Color_Level values to show
--  how Render automatically downsamples.
--
--  Usage:
--    alr build
--    ./bin/colors_and_downsampling

with Ada.Text_IO;
with Ada.Strings.Unbounded;

with String_Types; use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.DA1;
with Termicap.Downsampling;
with Termicap.Terminal_Id;
with Termicap.Unicode;

with Aclida.Errors;
with Aclida.Style; use Aclida.Style;

procedure Colors_And_Downsampling is

   ---------------------------------------------------------------------------
   --  Helper: build a deterministic Terminal_Capabilities at a given level.
   ---------------------------------------------------------------------------

   function Make_Caps (Level : Termicap.Color.Color_Level) return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return
        Termicap.Capabilities.Assemble
          (TTY_Stdin  => False,
           TTY_Stdout => True,
           TTY_Stderr => True,
           Color      => Level,
           Size       => (Rows => 24, Columns => 80, Pixel_Width => 0, Pixel_Height => 0),
           Unicode    => Termicap.Unicode.Basic,
           Identity   =>
             (Kind            => Termicap.Terminal_Id.Unknown,
              Program_Name    => Ada.Strings.Unbounded.Null_Unbounded_String,
              Program_Version => Ada.Strings.Unbounded.Null_Unbounded_String,
              Term_Value      => Ada.Strings.Unbounded.Null_Unbounded_String,
              Is_Multiplexer  => False),
           DA1        => (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]));
   end Make_Caps;

   Caps_True : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.True_Color);
   Caps_256  : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Extended_256);
   Caps_16   : constant Termicap.Capabilities.Terminal_Capabilities := Make_Caps (Termicap.Color.Basic_16);

   ---------------------------------------------------------------------------
   --  Hex parsing (FUNC-STYLE-005)
   ---------------------------------------------------------------------------

   procedure Demo_Hex (Hex_Str : String) is
      Result : constant Hex_Result := Hex (To_String_Type (Hex_Str));
   begin
      if Hex_Results.Is_Ok (Result) then
         declare
            Color_Value : constant Termicap.Downsampling.RGB := Hex_Results.Unwrap (Result);
            Style_Value : constant Style_Type := New_Style.With_Foreground (Color_Value).With_Bold;
            Sample_Text : constant String_Type := To_String_Type ("Hello from " & Hex_Str);
         begin
            Ada.Text_IO.Put_Line
              ("Hex "
               & Hex_Str
               & " parsed OK → R="
               & Color_Value.Red'Image
               & " G="
               & Color_Value.Green'Image
               & " B="
               & Color_Value.Blue'Image);
            --  Render at each color level to show downsampling (FUNC-STYLE-028)
            Ada.Text_IO.Put_Line ("  TrueColor : " & To_Latin_1 (Render (Style_Value, Sample_Text, Caps_True)));
            Ada.Text_IO.Put_Line ("  256-color : " & To_Latin_1 (Render (Style_Value, Sample_Text, Caps_256)));
            Ada.Text_IO.Put_Line ("  16-color  : " & To_Latin_1 (Render (Style_Value, Sample_Text, Caps_16)));
         end;
      else
         declare
            Err : constant Aclida.Errors.String_Error := Hex_Results.Unwrap_Err (Result);
         begin
            Ada.Text_IO.Put_Line
              ("Hex " & Hex_Str & " rejected: " & To_Latin_1 (To_String_Type (Aclida.Errors.Get_Message (Err))));
         end;
      end if;
   end Demo_Hex;

begin
   --  --- Valid 6-digit hex color ---
   Ada.Text_IO.Put_Line ("=== #RRGGBB parsing ===");
   Demo_Hex ("#ff5733");   --  Vivid orange-red
   Ada.Text_IO.New_Line;

   --  --- Valid 3-digit shorthand hex color (FUNC-STYLE-005 §OQ-2) ---
   Ada.Text_IO.Put_Line ("=== #RGB shorthand (digit duplication) ===");
   Demo_Hex ("#f80");      --  Expands to #ff8800 — amber
   Demo_Hex ("#ada");      --  Expands to #aabbcc — slate blue
   Ada.Text_IO.New_Line;

   --  --- Invalid hex inputs demonstrating Err path ---
   Ada.Text_IO.Put_Line ("=== Invalid hex inputs ===");
   Demo_Hex ("ff5733");    --  missing # prefix
   Demo_Hex ("#gg0000");   --  invalid hex digit
   Demo_Hex ("#12345");    --  wrong length
   Ada.Text_IO.New_Line;

   --  --- Named 16-color helpers (FUNC-STYLE-006) used with 16-color terminal ---
   Ada.Text_IO.Put_Line ("=== Named 16-color helpers ===");
   declare
      Named_Style : constant Style_Type :=
        New_Style.With_Foreground (Bright_Yellow)    --  index 11
          .With_Background (Blue)             --  index 4
          .With_Bold;
   begin
      --  At Basic_16 level the 16-color index is passed directly (FUNC-STYLE-022)
      Ada.Text_IO.Put_Line (To_Latin_1 (Render (Named_Style, To_String_Type ("Bright Yellow on Blue"), Caps_16)));
      --  At True_Color the same index is also kept as Basic_16 (FUNC-STYLE-022)
      Ada.Text_IO.Put_Line
        (To_Latin_1 (Render (Named_Style, To_String_Type ("Same style at True_Color caps"), Caps_True)));
   end;
end Colors_And_Downsampling;
