-------------------------------------------------------------------------------
--  Basic Fluent Example — Aclida.Style
--
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
-------------------------------------------------------------------------------
--
--  Requirements covered:
--    @relation(FUNC-STYLE-010)  Style_Type tagged private record
--    @relation(FUNC-STYLE-011)  New_Style constructor and Default_Style constant
--    @relation(FUNC-STYLE-015)  With_Bold, With_Italic, With_Underline shortcuts
--    @relation(FUNC-STYLE-016)  Merge parent/child style composition
--    @relation(FUNC-STYLE-020)  Render wraps text in SGR sequence
--
--  This example shows the "fluent chain" idiom: start from New_Style (or
--  Default_Style), then call With_* functions to derive new Style_Type values.
--  None of the With_* calls mutate anything; each returns a fresh record.
--
--  Usage:
--    alr build
--    ./bin/basic_fluent

with Ada.Text_IO;
with Ada.Strings.Unbounded;

with String_Types; use String_Types;
with Termicap.Capabilities;
with Termicap.Color;
with Termicap.DA1;
with Termicap.Dimensions;
with Termicap.Downsampling;
with Termicap.Hyperlinks;
with Termicap.Terminal_Id;
with Termicap.Unicode;

with Aclida.Style; use Aclida.Style;

procedure Basic_Fluent is

   ---------------------------------------------------------------------------
   --  Build a deterministic Terminal_Capabilities snapshot.
   --  We use Assemble so that no OS I/O occurs — the example is fully
   --  self-contained and produces stable output regardless of the host
   --  terminal.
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

   No_Color_Caps : constant Termicap.Capabilities.Terminal_Capabilities :=
     Termicap.Capabilities.Assemble
       (TTY_Stdin  => False,
        TTY_Stdout => False,
        TTY_Stderr => False,
        Color      => Termicap.Color.None,
        Size       => (Rows => 24, Columns => 80, Pixel_Width => 0, Pixel_Height => 0),
        Unicode    => Termicap.Unicode.Basic,
        Identity   =>
          (Kind            => Termicap.Terminal_Id.Unknown,
           Program_Name    => Ada.Strings.Unbounded.Null_Unbounded_String,
           Program_Version => Ada.Strings.Unbounded.Null_Unbounded_String,
           Term_Value      => Ada.Strings.Unbounded.Null_Unbounded_String,
           Is_Multiplexer  => False),
        DA1        => (Supported => False, Level => Termicap.DA1.Unknown, Flags => [others => False]));

   ---------------------------------------------------------------------------
   --  Style definitions — FUNC-STYLE-010, FUNC-STYLE-011, FUNC-STYLE-015
   ---------------------------------------------------------------------------

   --  Header: red-ish foreground on dark-gray background, bold + italic.
   --  @relation(FUNC-STYLE-011)  New_Style starts the chain.
   --  @relation(FUNC-STYLE-012)  With_Foreground sets foreground RGB.
   --  @relation(FUNC-STYLE-013)  With_Background sets background via 16-color index.
   --  @relation(FUNC-STYLE-015)  With_Bold and With_Italic apply attributes.
   Header_Style : constant Style_Type :=
     New_Style.With_Foreground (Termicap.Downsampling.RGB'(Red => 255, Green => 80, Blue => 80)).With_Background
       (Bright_Black)
       .With_Bold
       .With_Italic;

   --  Body text: cyan foreground, underlined.
   --  Starts from Default_Style to show the constant is also a valid origin.
   --  @relation(FUNC-STYLE-011)  Default_Style as alternative start.
   Body_Style : constant Style_Type := Default_Style.With_Foreground (Cyan).With_Underline;

   --  Merge example — child foreground + italic inherits parent bold.
   --  @relation(FUNC-STYLE-016)
   Parent_Style : constant Style_Type := New_Style.With_Bold;
   Child_Style  : constant Style_Type :=
     New_Style.With_Foreground (Termicap.Downsampling.RGB'(Red => 100, Green => 200, Blue => 100)).With_Italic;
   Merged_Style : constant Style_Type := Merge (Parent_Style, Child_Style);

begin
   Ada.Text_IO.Put_Line ("=== True-color output ===");
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Header_Style, To_String_Type ("Section Header"), True_Color_Caps)));
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Body_Style, To_String_Type ("Body paragraph text."), True_Color_Caps)));
   Ada.Text_IO.Put_Line
     ("Merging "
      & To_Latin_1 (Parent_Style.Render (To_String_Type ("bold"), True_Color_Caps))
      & " and "
      & To_Latin_1 (Child_Style.Render (To_String_Type ("Italic+Green"), True_Color_Caps))
      & " = "
      & To_Latin_1 (Render (Merged_Style, To_String_Type ("Bold+Italic+Green"), True_Color_Caps)));

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line ("=== No-color output (plain text fallback) ===");
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Header_Style, To_String_Type ("Section Header"), No_Color_Caps)));
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Body_Style, To_String_Type ("Body paragraph text."), No_Color_Caps)));
   Ada.Text_IO.Put_Line
     ("Merging "
      & To_Latin_1 (Parent_Style.Render (To_String_Type ("bold"), No_Color_Caps))
      & " and "
      & To_Latin_1 (Child_Style.Render (To_String_Type ("Italic+Green"), No_Color_Caps))
      & " = "
      & To_Latin_1 (Render (Merged_Style, To_String_Type ("Bold+Italic+Green"), No_Color_Caps)));

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line ("=== Default (this terminal capability) output ===");
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Header_Style, To_String_Type ("Section Header"))));
   Ada.Text_IO.Put_Line (To_Latin_1 (Render (Body_Style, To_String_Type ("Body paragraph text."))));
   Ada.Text_IO.Put_Line
     ("Merging "
      & To_Latin_1 (Parent_Style.Render (To_String_Type ("bold")))
      & " and "
      & To_Latin_1 (Child_Style.Render (To_String_Type ("Italic+Green")))
      & " = "
      & To_Latin_1 (Render (Merged_Style, To_String_Type ("Bold+Italic+Green"))));

   Ada.Text_IO.New_Line;
   Ada.Text_IO.Put_Line ("=== With_Attribute generic form ===");
   declare
      Strikethrough_Style : constant Style_Type := New_Style.With_Attribute (Strikethrough).With_Foreground (Yellow);
   begin
      Ada.Text_IO.Put_Line
        (To_Latin_1 (Render (Strikethrough_Style, To_String_Type ("Deprecated API"), True_Color_Caps)));
   end;
end Basic_Fluent;
