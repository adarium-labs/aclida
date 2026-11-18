--  Aclida.Terminal - Terminal Output Abstraction (Body)
--  Copyright (c) 2026 Aclida Contributors
--  SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
--
--  Body implementation per ADR-0019 ("Terminal Output Abstraction with
--  Deferred-Style Buffer"). The standard streams are written by
--  Aclida.Terminal.Platform (a C helper), the Capture sink to memory; this
--  body never uses Ada.Text_IO nor String_Types.Text_IO, so no output sits in
--  an Ada buffer where a failed write could not report itself. ANSI escape
--  bytes are produced via Aclida.Style.Prefix_For / Suffix_For and reach the
--  sink as ordinary content; they never enter a user-composed
--  Terminal_Buffer.Text.

with Ada.Characters.Latin_1;
with Ada.Environment_Variables;
with Termicap.Color;

with Aclida.Terminal.Platform;

package body Aclida.Terminal
  with SPARK_Mode => Off
is

   --  Local aliases for readability.

   use String_Types;
   use type Termicap.Color.Color_Level;

   --  The sinks this package owns are the process's standard streams (plus
   --  the in-memory Capture buffer). A failed write to a standard stream has
   --  two very different meanings (llr_39_nfr.8, .9):
   --    * EPIPE: the reader is gone (`prog | head -1`). Unix convention: stop
   --      quietly, no diagnostic, and let the run report 128 + SIGPIPE.
   --    * any other errno (ENOSPC on `prog > out.json`, EIO, EBADF, ...): the
   --      output was NOT delivered and the user must be told, so the handle
   --      records the failure and the caller turns it into a diagnostic plus
   --      the failure status.
   --  Standard Ada cannot tell them apart, so the write itself goes through
   --  Aclida.Terminal.Platform, whose single C call performs the write and
   --  captures the errno before returning.
   --
   --  No exception is raised on either path (AoRTE). The Capture sink writes
   --  to memory and cannot fail.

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

   --  Record a real (non-EPIPE) write failure together with the facts the
   --  C writer captured inside the failing call: the number and the text are
   --  already saved there, so nothing here depends on the live errno.
   procedure Capture_Write_Failure (T : in out Terminal) is
      Text : constant String := Platform.OS_Text;
   begin
      T.Write_Failure := True;
      T.Error_Number := Platform.OS_Error;
      T.Error_Length := Natural'Min (Text'Length, T.Error_Text'Length);
      --  An empty slice assignment is a no-op: no guard for "no text".
      T.Error_Text (1 .. T.Error_Length) := Text (Text'First .. Text'First + T.Error_Length - 1);
   end Capture_Write_Failure;

   --  Write already-encoded bytes to the handle's stream through the platform
   --  writer, which performs the write and captures the errno in the SAME C
   --  call (see Aclida.Terminal.Platform). Returns True when the stream is
   --  still usable.
   --
   --  A flush that lost application bytes is only benign if the stream is
   --  gone: then the write fails with EPIPE and nothing needs reporting. When
   --  the write succeeds despite it, those bytes were dropped on a live
   --  stream and the loss is recorded for the run to report (llr_39_nfr.9).
   function Write_Bytes (T : in out Terminal; Bytes : String) return Boolean is
      Fd : constant Platform.Stream_Fd :=
        (if T.Kind = Stdout then Platform.Stream_Fd'First else Platform.Stream_Fd'Last);
      use type Platform.Write_Outcome, Platform.Flush_Outcome;
   begin
      case Platform.Write_All (Fd, Bytes) is
         when Platform.Write_Ok          =>
            --  The stream still works, so the output goes on whole; the
            --  application's lost bytes are reported by the run.
            if Platform.Flush_Result (Fd) = Platform.Flush_Lost_Bytes then
               T.Flush_Lost := True;
            end if;
            return True;

         when Platform.Write_Lost_Reader =>
            T.Lost_Reader := True;
            return False;

         when Platform.Write_Error       =>
            Capture_Write_Failure (T);
            return False;
      end case;
   end Write_Bytes;

   --  Upper bound on one write() to a standard stream. Small enough that a
   --  large value is not copied whole into a second buffer and that a
   --  vanished reader is noticed promptly, large enough to stay cheap.
   Write_Chunk_Size : constant := 4096;

   --  Single-point sink write. Routes Item to stdout, stderr, or the
   --  Capture buffer based on T.Kind.
   --
   --  The standard streams go through the platform writer: the bytes are
   --  encoded first (String_Types.To_UTF_8, byte-identical to what
   --  String_Types.Text_IO emits on every backend -- verified for ASCII,
   --  2-, 3- and 4-byte sequences on all five), then written by one C call
   --  that captures the errno of a failure before returning. Nothing else
   --  holds buffered standard-stream output, so the ordering between stdout
   --  and stderr and between the framework and the application is preserved.
   --  There is no Ada.Text_IO buffering on this path at all.
   --
   --  EPIPE stops the stream quietly (llr_39_nfr.8); any other errno records
   --  a real write failure (llr_39_nfr.9). Both stop this call, and later
   --  writes on a failed handle return at once.
   procedure Put_To_Sink (T : in out Terminal; Item : String_Types.String_Type) is
   begin
      --  No test for an empty Item: the standard-stream loop below writes
      --  nothing for it and a Capture append is a no-op.
      if T.Lost_Reader or else T.Write_Failure then
         return;
      end if;
      case T.Kind is
         when Stdout | Stderr =>
            --  The buffer is already the exact byte sequence to emit
            --  (embedded LFs included), so it is written as one sequence, in
            --  bounded chunks: a dump larger than the pipe buffer must reach
            --  the OS in several writes so a reader that stops early is
            --  noticed (and so memory is not copied twice for a huge value).
            --  Chunking keeps the byte order, which is what the goldens and
            --  the interleaving with other streams depend on.
            declare
               Bytes : constant String := String_Types.To_UTF_8 (Item);
               First : Natural := Bytes'First;
               Done  : Boolean := False;
            begin
               --  The writes read the result of the flush Emit / New_Line ran
               --  before this call; chunking does not flush again.
               while not Done and then First <= Bytes'Last loop
                  declare
                     Last  : constant Natural := Natural'Min (First + Write_Chunk_Size - 1, Bytes'Last);
                     Alive : constant Boolean := Write_Bytes (T, Bytes (First .. Last));
                  begin
                     Done := not Alive;
                     First := Last + 1;
                  end;
               end loop;
            end;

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
   --  Width measurement (v1: code-point count via String_Types.Code_Point_Length;
   --  Length counts storage units on the standard and wide_string back ends,
   --  KI-046 H, 2026-11-18)
   ---------------------------------------------------------------------------

   function Display_Width (B : Terminal_Buffer) return Natural is
   begin
      return String_Types.Code_Point_Length (B.Text);
   end Display_Width;

   function Display_Width (S : String_Types.String_Type) return Natural is
   begin
      return String_Types.Code_Point_Length (S);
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
              Terminal'
                (Kind           => Stdout,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Lost_Reader    => False,
                 Write_Failure  => False,
                 Flush_Lost     => False,
                 Error_Number   => 0,
                 Error_Length   => 0,
                 Error_Text     => [others => ' ']);

         when Stderr  =>
            return
              Terminal'
                (Kind           => Stderr,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Lost_Reader    => False,
                 Write_Failure  => False,
                 Flush_Lost     => False,
                 Error_Number   => 0,
                 Error_Length   => 0,
                 Error_Text     => [others => ' ']);

         when Capture =>
            return
              Terminal'
                (Kind           => Capture,
                 Caps_Snapshot  => Caps_Snap,
                 Color_Enabled  => Color_On,
                 Width_Snapshot => 80,
                 Lost_Reader    => False,
                 Write_Failure  => False,
                 Flush_Lost     => False,
                 Error_Number   => 0,
                 Error_Length   => 0,
                 Error_Text     => [others => ' '],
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
      --  ONE flush per Emit, before its first write: the ordering guarantee
      --  is about the boundary between the application's buffers and the
      --  framework's raw writes, which neither chunking nor the styled runs
      --  of Walk_Buffer change. Nothing flushes again until the next Emit.
      if T.Kind /= Capture and then not T.Lost_Reader and then not T.Write_Failure then
         Platform.Flush_Application_Streams;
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
         exit when T.Lost_Reader or else T.Write_Failure;
         case T.Kind is
            when Stdout | Stderr =>
               declare
                  Alive : Boolean;
               begin
                  --  New_Line can loop: flush once, on the first iteration.
                  if I = 1 then
                     Platform.Flush_Application_Streams;
                  end if;
                  Alive := Write_Bytes (T, String'(1 => Ada.Characters.Latin_1.LF));
                  exit when not Alive;
               end;

            when Capture         =>
               T.Buffer := T.Buffer & LF_S;
         end case;
      end loop;
   end New_Line;

   --  Whether a sink write on T hit a closed pipe (llr_39_nfr.8). The run
   --  turns that into a quiet early exit instead of an error.
   function Broken_Pipe (T : Terminal) return Boolean is
   begin
      return T.Lost_Reader;
   end Broken_Pipe;

   --  Whether a sink write on T failed for an OS reason other than EPIPE
   --  (llr_39_nfr.9): the output was not delivered, so the run reports it.
   function Write_Failed (T : Terminal) return Boolean is
   begin
      return T.Write_Failure;
   end Write_Failed;

   --  The OS text of that failure ("No space left on device"), empty when
   --  the OS did not describe it or no failure was recorded. Read it as soon
   --  as Write_Failed is true: it describes the errno of the last failure,
   --  and any further library call may replace it.
   function Buffered_Output_Lost (T : Terminal) return Boolean is
   begin
      return T.Flush_Lost;
   end Buffered_Output_Lost;

   function Write_Failure_Message (T : Terminal) return String is
   begin
      return T.Error_Text (1 .. T.Error_Length);
   end Write_Failure_Message;

   function Write_Failure_Number (T : Terminal) return Integer is
   begin
      return T.Error_Number;
   end Write_Failure_Number;

   procedure Reset_Failures (T : in out Terminal) is
   begin
      T.Lost_Reader := False;
      T.Write_Failure := False;
      T.Flush_Lost := False;
      T.Error_Number := 0;
      T.Error_Length := 0;
   end Reset_Failures;

   procedure Flush (T : in out Terminal) is
      pragma Unreferenced (T);
   begin
      --  This package writes with write(), so it has nothing of its own to
      --  flush. What can still be buffered is the APPLICATION's output
      --  (Ada.Text_IO and its wide variants), so Flush pumps those to the OS:
      --  a caller that wants its own writes on screen before returning gets
      --  exactly that. The same flush runs before every framework write, so
      --  ordering never depends on the caller remembering this call.
      Platform.Flush_Application_Streams;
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
