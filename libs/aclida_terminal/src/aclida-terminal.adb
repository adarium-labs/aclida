--  Aclida.Terminal - Terminal Output Abstraction (Body)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Body implementation per ADR-0019 ("Terminal Output Abstraction with
--  Deferred-Style Buffer"). All sink writes go through
--  String_Types.Text_IO -- the anystrings backend's Text_IO. This body
--  must never `with Ada.Text_IO`. ANSI escape bytes are produced via
--  Aclida.Style.Prefix_For / Suffix_For and pushed through the same
--  Text_IO entry point as plain content; they never enter a
--  user-composed Terminal_Buffer.Text.

with Ada.Characters.Latin_1;
with Ada.Environment_Variables;
with String_Types.Text_IO;
with Termicap.Color;

package body Aclida.Terminal
  with SPARK_Mode => Off
is

   --  Local aliases for readability.

   use String_Types;
   package STIO renames String_Types.Text_IO;
   use type Termicap.Color.Color_Level;

   ---------------------------------------------------------------------------
   --  Internal helpers
   ---------------------------------------------------------------------------

   LF_CT : constant String_Types.Character_Type :=
     String_Types.Character_Type'Val (Character'Pos (Ada.Characters.Latin_1.LF));

   LF_S : constant String_Types.String_Type := String_Types.From_Character (LF_CT);

   Space_CT : constant String_Types.Character_Type := String_Types.Character_Type'Val (Character'Pos (' '));

   --  Build a String_Type containing N ASCII space code points.
   function Spaces (N : Natural) return String_Types.String_Type
   is (String_Types.Head (String_Types.Empty_String, N, Space_CT));

   --  Read NO_COLOR per the spec at https://no-color.org/ (presence with
   --  a non-empty value disables color). ADR-0019 adopts the "non-empty"
   --  variant so callers can effectively unset NO_COLOR via NO_COLOR=.
   function NO_COLOR_Disabled return Boolean is
   begin
      if Ada.Environment_Variables.Exists ("NO_COLOR") then
         return Ada.Environment_Variables.Value ("NO_COLOR")'Length > 0;
      end if;
      return False;
   end NO_COLOR_Disabled;

   --  Resolve the effective Color_Enabled flag for a sink kind given the
   --  user-supplied policy and the Termicap snapshot. See ADR-0019
   --  "Capability Handling".
   function Resolve_Color_Enabled
     (Kind : Sink_Kind; Color : Color_Mode; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean is
   begin
      if NO_COLOR_Disabled then
         return False;
      end if;
      case Color is
         when Never  =>
            return False;

         when Always =>
            return True;

         when Auto   =>
            --  Capture sinks are never TTYs and resolve to off under Auto.
            if Kind = Capture then
               return False;
            end if;
            --  Termicap.Capabilities.Get inspects isatty + COLORTERM /
            --  TERM, so a non-TTY sink already gives Caps.Color = None.
            --  Using that as the gate avoids duplicating Termicap's logic.
            return Caps.Color /= Termicap.Color.None;
      end case;
   end Resolve_Color_Enabled;

   --  Single-point sink write. Routes Item to stdout, stderr, or the
   --  Capture buffer based on T.Kind. Never calls Ada.Text_IO -- see
   --  ADR-0019 anti-pattern #7.
   procedure Put_To_Sink (T : in out Terminal; Item : String_Types.String_Type) is

      procedure Put_Run (Run : String_Types.String_Type) is
      begin
         if T.Kind = Stdout then
            STIO.Put (STIO.Standard_Output, Run);
         else
            STIO.Put (STIO.Standard_Error, Run);
         end if;
      end Put_Run;

      procedure Put_LF is
      begin
         if T.Kind = Stdout then
            STIO.New_Line (STIO.Standard_Output);
         else
            STIO.New_Line (STIO.Standard_Error);
         end if;
      end Put_LF;

      --  Embedded line feeds go out through New_Line: Text_IO tracks the
      --  column and would otherwise terminate the "unfinished" last line
      --  once more when the stream is closed at program end, so a stream
      --  would get one byte more than a Capture sink (FUNC-CMD-022).
      procedure Put_Lines is
         Rest : String_Types.String_Type := Item;
         Pos  : Natural;
      begin
         loop
            Pos := String_Types.Index (Rest, LF_S);
            exit when Pos = 0;
            if Pos > 1 then
               Put_Run (String_Types.Slice (Rest, 1, Pos - 1));
            end if;
            Put_LF;
            Rest := String_Types.Slice (Rest, Pos + 1, String_Types.Length (Rest));
         end loop;
         if String_Types.Length (Rest) > 0 then
            Put_Run (Rest);
         end if;
      end Put_Lines;

   begin
      if String_Types.Length (Item) = 0 then
         return;
      end if;
      case T.Kind is
         when Stdout | Stderr =>
            Put_Lines;

         when Capture         =>
            T.Buffer := T.Buffer & Item;
      end case;
   end Put_To_Sink;

   ---------------------------------------------------------------------------
   --  Pure constructors and combinators
   ---------------------------------------------------------------------------

   function Plain (S : String_Types.String_Type) return Terminal_Buffer is
   begin
      return (Text => S, Spans => Style_Span_Vectors.Empty_Vector);
   end Plain;

   function Styled (Style : Aclida.Style.Style_Type; Text : String_Types.String_Type) return Terminal_Buffer is
      Result   : Terminal_Buffer := (Text => Text, Spans => Style_Span_Vectors.Empty_Vector);
      Text_Len : constant Natural := String_Types.Length (Text);
   begin
      if Text_Len > 0 then
         Style_Span_Vectors.Append (Result.Spans, Style_Span'(Start_Offset => 1, Length => Text_Len, Style => Style));
      end if;
      return Result;
   end Styled;

   function Concat (L, R : Terminal_Buffer) return Terminal_Buffer is
      L_Len   : constant Natural := String_Types.Length (L.Text);
      R_Count : constant Natural := Natural (Style_Span_Vectors.Length (R.Spans));
      Result  : Terminal_Buffer := (Text => L.Text & R.Text, Spans => L.Spans);
   begin
      for I in 1 .. R_Count loop
         declare
            Span : Style_Span := Style_Span_Vectors.Element (R.Spans, I);
         begin
            Span.Start_Offset := Span.Start_Offset + L_Len;
            Style_Span_Vectors.Append (Result.Spans, Span);
         end;
      end loop;
      return Result;
   end Concat;

   function Append_Newline (B : Terminal_Buffer) return Terminal_Buffer is
   begin
      return (Text => B.Text & LF_S, Spans => B.Spans);
   end Append_Newline;

   --  Indent: prepend By spaces, insert By spaces after every internal LF.
   --  Spans are shifted to compensate for the inserted spaces. Inserted
   --  spaces carry no style.
   function Indent (B : Terminal_Buffer; By : Natural) return Terminal_Buffer is
      Text_Len : constant Natural := String_Types.Length (B.Text);
      Indent_S : constant String_Types.String_Type := Spaces (By);
   begin
      if By = 0 then
         return B;
      end if;
      if Text_Len = 0 then
         --  Empty buffer becomes a single indent.
         return (Text => Indent_S, Spans => Style_Span_Vectors.Empty_Vector);
      end if;

      --  Two-pass: first compute the per-position offset map (how many
      --  spaces of indent precede the original code point at index i in
      --  the new text). Second, build the new text and shift spans.
      declare
         Inserted_Before : array (1 .. Text_Len) of Natural := [others => 0];
         Cumulative      : Natural := By;
      begin
         for I in 1 .. Text_Len loop
            Inserted_Before (I) := Cumulative;
            if String_Types.Element (B.Text, I) = LF_CT and then I < Text_Len then
               Cumulative := Cumulative + By;
            end if;
         end loop;

         declare
            New_Text   : String_Types.String_Type := Indent_S;
            New_Spans  : Style_Span_Vectors.Vector := Style_Span_Vectors.Empty_Vector;
            Span_Count : constant Natural := Natural (Style_Span_Vectors.Length (B.Spans));
         begin
            for I in 1 .. Text_Len loop
               New_Text := New_Text & String_Types.From_Character (String_Types.Element (B.Text, I));
               if String_Types.Element (B.Text, I) = LF_CT and then I < Text_Len then
                  New_Text := New_Text & Indent_S;
               end if;
            end loop;

            for I in 1 .. Span_Count loop
               declare
                  Span  : Style_Span := Style_Span_Vectors.Element (B.Spans, I);
                  Shift : constant Natural := Inserted_Before (Span.Start_Offset);
               begin
                  Span.Start_Offset := Span.Start_Offset + Shift;
                  Style_Span_Vectors.Append (New_Spans, Span);
               end;
            end loop;

            return (Text => New_Text, Spans => New_Spans);
         end;
      end;
   end Indent;

   function Repeat_Plain (C : String_Types.Character_Type; N : Natural) return Terminal_Buffer is
   begin
      if N = 0 then
         return Empty_Buffer;
      end if;
      return (Text => String_Types.Head (String_Types.Empty_String, N, C), Spans => Style_Span_Vectors.Empty_Vector);
   end Repeat_Plain;

   ---------------------------------------------------------------------------
   --  Width measurement (v1: code-point count via String_Types.Length)
   ---------------------------------------------------------------------------

   function Display_Width (B : Terminal_Buffer) return Natural is
   begin
      return String_Types.Length (B.Text);
   end Display_Width;

   function Display_Width (S : String_Types.String_Type) return Natural is
   begin
      return String_Types.Length (S);
   end Display_Width;

   ---------------------------------------------------------------------------
   --  Sink construction and accessors
   ---------------------------------------------------------------------------

   function Open (Kind : Sink_Kind; Color : Color_Mode := Auto) return Terminal is
      Caps_Snap : constant Termicap.Capabilities.Terminal_Capabilities := Termicap.Capabilities.Get;
      Color_On  : constant Boolean := Resolve_Color_Enabled (Kind, Color, Caps_Snap);
   begin
      case Kind is
         when Stdout  =>
            return
              Terminal'(Kind => Stdout, Caps_Snapshot => Caps_Snap, Color_Enabled => Color_On, Width_Snapshot => 80);

         when Stderr  =>
            return
              Terminal'(Kind => Stderr, Caps_Snapshot => Caps_Snap, Color_Enabled => Color_On, Width_Snapshot => 80);

         when Capture =>
            return
              Terminal'
                (Kind           => Capture,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Buffer         => String_Types.Empty_String);
      end case;
   end Open;

   function Kind_Of (T : Terminal) return Sink_Kind is
   begin
      return T.Kind;
   end Kind_Of;

   function Caps (T : Terminal) return Termicap.Capabilities.Terminal_Capabilities is
   begin
      return T.Caps_Snapshot;
   end Caps;

   function Width (T : Terminal) return Positive is
   begin
      return T.Width_Snapshot;
   end Width;

   function Captured (T : Terminal) return String_Types.String_Type is
   begin
      return T.Buffer;
   end Captured;

   ---------------------------------------------------------------------------
   --  Emit -- the encoding boundary
   ---------------------------------------------------------------------------

   --  Shared walker for Emit and Render_To_String_Type. Iterates B.Text +
   --  B.Spans in order, invoking Write_Run for each plain run, then the
   --  span's prefix (when colored), span content, and the span's suffix.
   --  The callback shape lets both the I/O sink path (Emit) and the pure
   --  concatenation path (Render_To_String_Type) share the walking logic
   --  without duplication.
   --  Background is the resolved background mode (Resolve_Background_Mode):
   --  the walk itself never consults the detection cache.
   procedure Walk_Buffer
     (B             : Terminal_Buffer;
      Caps_Snap     : Termicap.Capabilities.Terminal_Capabilities;
      Color_Enabled : Boolean;
      Background    : Aclida.Style.Background_Mode;
      Write_Run     : not null access procedure (Content : String_Types.String_Type))
   is
      Text_Len   : constant Natural := String_Types.Length (B.Text);
      Span_Count : constant Natural := Natural (Style_Span_Vectors.Length (B.Spans));
      Cursor     : Positive := 1;
   begin
      for I in 1 .. Span_Count loop
         declare
            Span     : constant Style_Span := Style_Span_Vectors.Element (B.Spans, I);
            Span_End : constant Natural := Span.Start_Offset + Span.Length - 1;
         begin
            if Cursor < Span.Start_Offset then
               Write_Run (String_Types.Slice (B.Text, Cursor, Span.Start_Offset - 1));
            end if;
            if Span.Length > 0 then
               if Color_Enabled then
                  Write_Run (Aclida.Style.Prefix_For (Span.Style, Caps_Snap, Background));
               end if;
               Write_Run (String_Types.Slice (B.Text, Span.Start_Offset, Span_End));
               if Color_Enabled then
                  Write_Run (Aclida.Style.Suffix_For (Span.Style, Caps_Snap, Background));
               end if;
               Cursor := Span_End + 1;
            end if;
         end;
      end loop;
      if Cursor <= Text_Len then
         Write_Run (String_Types.Slice (B.Text, Cursor, Text_Len));
      end if;
   end Walk_Buffer;

   procedure Emit (T : in out Terminal; B : Terminal_Buffer) is

      procedure Write_To_Sink (Content : String_Types.String_Type) is
      begin
         Put_To_Sink (T, Content);
      end Write_To_Sink;

      --  Resolved once per Emit, and only when an adaptive span is emitted
      --  in color (no detection otherwise).
      Background : Aclida.Style.Background_Mode := Aclida.Style.Unknown;
   begin
      if T.Color_Enabled then
         Background := Resolve_Background_Mode (B, T.Caps_Snapshot);
      end if;
      Walk_Buffer
        (B             => B,
         Caps_Snap     => T.Caps_Snapshot,
         Color_Enabled => T.Color_Enabled,
         Background    => Background,
         Write_Run     => Write_To_Sink'Access);
   end Emit;

   procedure Emit_Line (T : in out Terminal; B : Terminal_Buffer) is
   begin
      Emit (T, B);
      New_Line (T, 1);
   end Emit_Line;

   procedure New_Line (T : in out Terminal; Count : Positive := 1) is
   begin
      for I in 1 .. Count loop
         case T.Kind is
            when Stdout  =>
               STIO.New_Line (STIO.Standard_Output);

            when Stderr  =>
               STIO.New_Line (STIO.Standard_Error);

            when Capture =>
               T.Buffer := T.Buffer & LF_S;
         end case;
      end loop;
   end New_Line;

   procedure Flush (T : in out Terminal) is
      pragma Unreferenced (T);
   begin
      --  v1: no-op. String_Types.Text_IO does not expose Flush in any
      --  backend. Stdout/Stderr are typically line-buffered for TTYs;
      --  Capture sinks have nothing to flush. Stream-level flush behaviour
      --  is implementation-defined and out of scope for v1.
      null;
   end Flush;

   ---------------------------------------------------------------------------
   --  Test-only pure render
   ---------------------------------------------------------------------------

   function Render_To_String_Type
     (B          : Terminal_Buffer;
      Caps       : Termicap.Capabilities.Terminal_Capabilities;
      Background : Aclida.Style.Background_Mode) return String_Types.String_Type
   is
      Color_Enabled : constant Boolean := Caps.Color /= Termicap.Color.None;
      Result        : String_Types.String_Type := String_Types.Empty_String;

      procedure Append_To_Result (Content : String_Types.String_Type) is
      begin
         Result := Result & Content;
      end Append_To_Result;

   begin
      Walk_Buffer
        (B             => B,
         Caps_Snap     => Caps,
         Color_Enabled => Color_Enabled,
         Background    => Background,
         Write_Run     => Append_To_Result'Access);
      return Result;
   end Render_To_String_Type;

   function Needs_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Boolean is
   begin
      for I in 1 .. Natural (Style_Span_Vectors.Length (B.Spans)) loop
         declare
            Span : constant Style_Span := Style_Span_Vectors.Element (B.Spans, I);
         begin
            if Span.Length > 0 and then Aclida.Style.Needs_Background_Mode (Span.Style, Caps) then
               return True;
            end if;
         end;
      end loop;
      return False;
   end Needs_Background_Mode;

   function Resolve_Background_Mode
     (B : Terminal_Buffer; Caps : Termicap.Capabilities.Terminal_Capabilities) return Aclida.Style.Background_Mode is
   begin
      if Needs_Background_Mode (B, Caps) then
         return Aclida.Style.Current_Background_Mode;
      end if;
      return Aclida.Style.Unknown;
   end Resolve_Background_Mode;

end Aclida.Terminal;
